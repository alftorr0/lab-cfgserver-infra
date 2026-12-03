# -----------------------------------------------------------------------------
# Resumen: los microservicios del journey de cotización de un escenario.
# Propósito: desplegar cada servicio con su imagen, su configuración de plataforma
#            y un task role que solo alcanza sus propios datos. Es la capa que más
#            cambia: cada versión nueva es un cambio de image_tag aquí (D6).
# Cómo encaja: se aplica al final, cuando ya existen el Config Server (02) y los
#              datos (03). Llama al módulo ecs-service una vez por servicio.
# Referencias: README del laboratorio, sección 6.2; matriz-parametros, TD-08,
#              TD-13, TD-14 y sección 3.9 (permisos).
# -----------------------------------------------------------------------------

locals {
  enabled = { for name in keys(var.services) : name => true }

  # Mismos nombres que arma 03-data.
  products_table   = "cfgserver-dynam-table-products-${var.scenario}-sbx-01"
  quotations_table = "cfgserver-dynam-table-quotations-${var.scenario}-sbx-01"
  data_bucket      = "cfgserver-s3-buckt-data-${var.scenario}-sbx-01"
  queue_name       = "cfgserver-sqs-queue-quotation-issued-${var.scenario}-sbx-01"

  parameter_arn_prefix = "arn:${local.partition}:ssm:${var.region}:${local.account_id}:parameter${local.parameter_prefix}"

  # TD-08: lo que todo servicio recibe de Parameter Store. ECS lo resuelve al arrancar
  # con el execution role, así que el valor no queda en la task definition ni en el estado.
  platform_secrets = {
    SPRING_CONFIG_IMPORT       = "${local.parameter_arn_prefix}/config-import"
    SPRING_PROFILES_ACTIVE     = "${local.parameter_arn_prefix}/profile"
    AWS_REGION                 = "${local.parameter_arn_prefix}/region"
    PLATFORM_ENVIRONMENT_LABEL = "${local.parameter_arn_prefix}/environment-label"
  }

  needs_bucket = lookup(local.enabled, "risk-service", false) || lookup(local.enabled, "pricing-service", false)
}

data "aws_ecr_repository" "service" {
  for_each = var.services

  name = "cfgserver/${each.key}"
}

data "aws_dynamodb_table" "products" {
  count = lookup(local.enabled, "product-service", false) ? 1 : 0

  name = local.products_table
}

data "aws_dynamodb_table" "quotations" {
  count = lookup(local.enabled, "quotation-service", false) ? 1 : 0

  name = local.quotations_table
}

data "aws_sqs_queue" "quotation_issued" {
  count = lookup(local.enabled, "quotation-service", false) ? 1 : 0

  name = local.queue_name
}

data "aws_s3_bucket" "data" {
  count = local.needs_bucket ? 1 : 0

  bucket = local.data_bucket
}

# Mínimo privilegio por servicio (std-terraform-structure R19; matriz-parametros, 3.9).
# Cada política se arma solo si su servicio está en el escenario.
data "aws_iam_policy_document" "quotation" {
  count = lookup(local.enabled, "quotation-service", false) ? 1 : 0

  statement {
    sid       = "SaveQuotation"
    actions   = ["dynamodb:PutItem"]
    resources = [data.aws_dynamodb_table.quotations[0].arn]
  }

  statement {
    sid       = "PublishQuotationIssued"
    actions   = ["sqs:SendMessage"]
    resources = [data.aws_sqs_queue.quotation_issued[0].arn]
  }
}

data "aws_iam_policy_document" "product" {
  count = lookup(local.enabled, "product-service", false) ? 1 : 0

  statement {
    sid       = "ReadCatalog"
    actions   = ["dynamodb:GetItem"]
    resources = [data.aws_dynamodb_table.products[0].arn]
  }
}

data "aws_iam_policy_document" "reference_data" {
  for_each = { for name, prefix in { "risk-service" = "risk", "pricing-service" = "pricing" } : name => prefix if lookup(local.enabled, name, false) }

  statement {
    sid       = "ReadReferenceData"
    actions   = ["s3:GetObject"]
    resources = ["${data.aws_s3_bucket.data[0].arn}/${each.value}/*"]
  }
}

locals {
  # Lo que distingue a cada servicio: security group, variables de datos (TD-13, TD-14),
  # el bucket por Parameter Store (PS-05) y su política.
  service_settings = {
    "quotation-service" = {
      context        = "cotiz"
      security_group = "ingress" # Único punto de entrada del journey.
      environment = lookup(local.enabled, "quotation-service", false) ? {
        DATA_DYNAMODB_TABLE = local.quotations_table
        DATA_SQS_QUEUE_URL  = data.aws_sqs_queue.quotation_issued[0].url
      } : {}
      extra_secrets = {}
      policy        = try(data.aws_iam_policy_document.quotation[0].json, null)
    }
    "product-service" = {
      context        = "produ"
      security_group = "services"
      environment    = { DATA_DYNAMODB_TABLE = local.products_table }
      extra_secrets  = {}
      policy         = try(data.aws_iam_policy_document.product[0].json, null)
    }
    "risk-service" = {
      context        = "riesg"
      security_group = "services"
      environment    = {}
      extra_secrets  = { DATA_S3_BUCKET = "${local.parameter_arn_prefix}/data-bucket" }
      policy         = try(data.aws_iam_policy_document.reference_data["risk-service"].json, null)
    }
    "pricing-service" = {
      context        = "tarif"
      security_group = "services"
      environment    = {}
      extra_secrets  = { DATA_S3_BUCKET = "${local.parameter_arn_prefix}/data-bucket" }
      policy         = try(data.aws_iam_policy_document.reference_data["pricing-service"].json, null)
    }
  }
}

module "service" {
  source   = "../modules/ecs-service"
  for_each = var.services

  name              = each.key
  scenario          = var.scenario
  context_tag       = "${local.service_settings[each.key].context}-${var.scenario}"
  image             = "${data.aws_ecr_repository.service[each.key].repository_url}:${each.value.image_tag}"
  container_port    = 8080
  health_check_path = "/actuator/health/readiness"

  environment      = local.service_settings[each.key].environment
  secrets          = merge(local.platform_secrets, local.service_settings[each.key].extra_secrets)
  task_policy_json = local.service_settings[each.key].policy

  permissions_boundary_arn      = data.aws_iam_policy.task_boundary.arn
  execution_role_arn            = data.aws_iam_role.ecs_execution.arn
  cluster_arn                   = data.aws_ecs_cluster.main.arn
  subnet_ids                    = data.aws_subnets.public.ids
  security_group_ids            = [data.aws_security_group.main[local.service_settings[each.key].security_group].id]
  service_connect_namespace_arn = data.aws_service_discovery_http_namespace.scenario.arn
  log_group_name                = "/cfgserver/ecs/${each.key}"
  region                        = var.region
  desired_count                 = each.value.desired_count
  enable_execute_command        = var.enable_execute_command
}
