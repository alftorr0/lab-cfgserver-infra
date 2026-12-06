# -----------------------------------------------------------------------------
# Resumen: base compartida del laboratorio: repos de ECR, cluster de ECS,
#          namespaces de Service Connect y log groups.
# Propósito: tener dónde publicar las imágenes y dónde correrlas antes de
#            desplegar cualquier servicio. Cambia casi nunca.
# Cómo encaja: la aplica tu máquina con tu perfil AWS (crea los roles OIDC que el
#              pipeline usa después). Las capas 02 a 04 encuentran estos recursos
#              por nombre con data sources (std-terraform-structure R11).
# Referencias: README del laboratorio, sección 6.2, capa 01-platform.
# -----------------------------------------------------------------------------

data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition
}

# Un repo de ECR por componente. El nombre corto cfgserver/<componente> es el que usan
# los workflows y las task definitions (std-terraform-structure R17).
resource "aws_ecr_repository" "main" {
  for_each = var.code_repositories

  name = "cfgserver/${each.key}"
  # Tags inmutables: un SHA o un vX.Y.Z siempre apunta a la misma imagen. image-promote
  # agrega vX.Y.Z al mismo digest, lo que la inmutabilidad permite (std-git-repo-structure R18).
  image_tag_mutability = "IMMUTABLE"
  # Laboratorio: permite el destroy de T24 aunque queden imágenes.
  force_delete = true

  image_scanning_configuration {
    scan_on_push = true
  }

  # Cifrado AES256 administrado por AWS; KMS propio queda fuera del laboratorio.
  #trivy:ignore:AVD-AWS-0033
  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name    = "cfgserver-ecr-image-${each.key}-sbx-01"
    context = each.key
  }
}

# Conserva las 10 imágenes más recientes: suficiente para volver atrás sin acumular costo.
resource "aws_ecr_lifecycle_policy" "main" {
  for_each = aws_ecr_repository.main

  repository = each.value.name
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Conservar las 10 imagenes mas recientes"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = { type = "expire" }
    }]
  })
}

# Container Insights apagado: cuesta por métrica y el laboratorio se observa con los logs.
#trivy:ignore:AVD-AWS-0034
resource "aws_ecs_cluster" "main" {
  name = "cfgserver-ecs-clust-main-sbx-01"

  setting {
    name  = "containerInsights"
    value = "disabled"
  }

  tags = {
    Name    = "cfgserver-ecs-clust-main-sbx-01"
    context = "main"
  }
}

# Un namespace por escenario: el mismo nombre (config-server, product-service) resuelve
# a servicios distintos en pub y en priv, sin tocar la configuración de la aplicación.
resource "aws_service_discovery_http_namespace" "main" {
  for_each = toset(["pub", "priv"])

  name        = "cfgserver-${each.key}"
  description = "Service Connect del escenario ${each.key} del laboratorio cfgserver."

  tags = {
    Name    = "cfgserver-ecs-task-namespace${each.key}-sbx-01"
    context = "namespace-${each.key}"
  }
}

# Un log group por componente; cada escenario escribe con su propio prefijo de stream.
# Cifrado por defecto de CloudWatch; KMS propio queda fuera del laboratorio.
#trivy:ignore:AVD-AWS-0017
resource "aws_cloudwatch_log_group" "main" {
  for_each = var.code_repositories

  name              = "/cfgserver/ecs/${each.key}"
  retention_in_days = var.log_retention_days

  tags = {
    Name    = "cfgserver-cwtch-loggr-${each.key}-sbx-01"
    context = each.key
  }
}
