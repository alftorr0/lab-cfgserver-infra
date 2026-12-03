# -----------------------------------------------------------------------------
# Resumen: el Config Server de un escenario y los parámetros de plataforma que
#          leen los microservicios.
# Propósito: poner en marcha a quien sirve la configuración antes que a los
#            servicios. En el escenario privado también crea el contenedor del
#            token de Git, sin valor: el valor lo cargas tú (T20).
# Cómo encaja: se aplica después de 01-platform y antes de 03-data y 04-services.
#              Un estado por escenario: 02-config-server/<escenario>/terraform.tfstate.
# Referencias: README del laboratorio, sección 6.2; matriz-parametros, PS-01 a PS-04,
#              TD-11, TD-12, S-01 y CS-04.
# -----------------------------------------------------------------------------

data "aws_ecr_repository" "config_server" {
  name = "cfgserver/config-server"
}

# PS-01 a PS-04: compartidos por todos los servicios del escenario y administrados por
# plataforma (árbol de decisión, P5). PS-05 vive en 03-data, junto al bucket que nombra.
resource "aws_ssm_parameter" "platform" {
  for_each = {
    "config-import"     = "optional:configserver:http://config-server:8888"
    "profile"           = var.spring_profile
    "environment-label" = "lab-${var.scenario}"
    "region"            = var.region
  }

  name        = "${local.parameter_prefix}/${each.key}"
  description = "Parámetro de plataforma del escenario ${var.scenario} (matriz-parametros, sección 3.6)."
  type        = "String"
  value       = each.value

  tags = {
    Name    = "cfgserver-ssm-param-${each.key}-sbx-01"
    context = "param-${var.scenario}"
  }
}

# S-01: solo el contenedor del secreto. Terraform nunca crea su versión, porque todo
# valor que maneja queda en el estado (std-terraform-structure R18).
# Cifrado con la llave administrada por AWS; KMS propio queda fuera del laboratorio.
#trivy:ignore:AVD-AWS-0098
resource "aws_secretsmanager_secret" "git_token" {
  count = var.private_repo ? 1 : 0

  name                    = "cfgserver/${var.scenario}/git-token"
  description             = "Token de solo lectura del repo de propiedades privado. El valor se carga por CLI (T20)."
  recovery_window_in_days = 0 # Laboratorio: el destroy de T24 lo borra sin espera.

  tags = {
    Name    = "cfgserver-smgr-secre-gittoken-sbx-01"
    context = "cfgsv-${var.scenario}"
  }
}

module "config_server" {
  source = "../modules/ecs-service"

  name           = "config-server"
  scenario       = var.scenario
  context_tag    = "cfgsv-${var.scenario}"
  image          = "${data.aws_ecr_repository.config_server.repository_url}:${var.config_server_image_tag}"
  container_port = 8888
  # El Config Server no expone readiness como grupo propio; basta el health general.
  health_check_path = "/actuator/health"

  # TD-11 y TD-12: qué repo lee y, en el escenario privado, con qué usuario.
  environment = merge(
    { SPRING_CLOUD_CONFIG_SERVER_GIT_URI = var.properties_repo_url },
    var.private_repo ? { SPRING_CLOUD_CONFIG_SERVER_GIT_USERNAME = var.git_username } : {},
  )
  # CS-05: el token llega por secrets de la task definition, nunca por environment.
  secrets = var.private_repo ? {
    SPRING_CLOUD_CONFIG_SERVER_GIT_PASSWORD = aws_secretsmanager_secret.git_token[0].arn
  } : {}

  # El Config Server no llama a ninguna API de AWS: su task role no tiene permisos.
  task_policy_json = null

  permissions_boundary_arn      = data.aws_iam_policy.task_boundary.arn
  execution_role_arn            = data.aws_iam_role.ecs_execution.arn
  cluster_arn                   = data.aws_ecs_cluster.main.arn
  subnet_ids                    = data.aws_subnets.public.ids
  security_group_ids            = [data.aws_security_group.main["configserver"].id]
  service_connect_namespace_arn = data.aws_service_discovery_http_namespace.scenario.arn
  log_group_name                = "/cfgserver/ecs/config-server"
  region                        = var.region
  desired_count                 = var.config_server_desired_count
  enable_execute_command        = var.enable_execute_command
}
