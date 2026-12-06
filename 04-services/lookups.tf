# -----------------------------------------------------------------------------
# Resumen: busca por nombre lo que creó 01-platform.
# Propósito: conectar esta capa con la base compartida sin leer su estado
#            (std-terraform-structure R11): si 01-platform cambia por dentro, esta
#            capa no se entera mientras los nombres se mantengan.
# Referencias: 01-platform (main.tf, network.tf, iam-ecs.tf).
# -----------------------------------------------------------------------------

data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

data "aws_ecs_cluster" "main" {
  cluster_name = "cfgserver-ecs-clust-main-sbx-01"
}

data "aws_service_discovery_http_namespace" "scenario" {
  name = "cfgserver-${var.scenario}"
}

data "aws_iam_role" "ecs_execution" {
  name = "cfgserver-iam-role-ecsexecution-sbx-01"
}

data "aws_iam_policy" "task_boundary" {
  name        = "cfgserver-iam-polic-taskboundary-sbx-01"
  path_prefix = "/cfgserver-platform/"
}

data "aws_security_group" "main" {
  for_each = toset(["ingress", "services", "configserver"])

  name = "cfgserver-vpc-eni-${each.key}-sbx-01"
}

data "aws_vpc" "default" {
  default = true
}

# Subnets públicas por defecto de la VPC, solo en las zonas elegidas.
data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }

  filter {
    name   = "default-for-az"
    values = ["true"]
  }

  filter {
    name   = "availability-zone"
    values = var.availability_zones
  }
}

locals {
  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition
  # Prefijo de los parámetros de plataforma del escenario (PS-01 a PS-05).
  parameter_prefix = "/cfgserver/${var.scenario}/platform"
}
