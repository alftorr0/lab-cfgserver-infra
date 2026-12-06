# -----------------------------------------------------------------------------
# Resumen: el Config Server de un escenario y los parámetros de plataforma que
#          leen los microservicios.
# Propósito: poner en marcha a quien sirve la configuración antes que a los
#            servicios.
# Cómo encaja: se aplica después de 01-platform y antes de 03-data y 04-services.
#              Un estado por escenario: 02-config-server/<escenario>/terraform.tfstate.
# Referencias: README del laboratorio, sección 6.2; matriz-parametros, PS-01 a PS-04,
#              TD-11 y CS-04.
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

module "config_server" {
  source = "../modules/ecs-service"

  name           = "config-server"
  scenario       = var.scenario
  context_tag    = "cfgsv-${var.scenario}"
  image          = "${data.aws_ecr_repository.config_server.repository_url}:${var.config_server_image_tag}"
  container_port = 8888
  # El Config Server no expone readiness como grupo propio; basta el health general.
  health_check_path = "/actuator/health"

  # TD-11: el repo de propiedades es público y se lee sin credenciales (ADR-024).
  environment = { SPRING_CLOUD_CONFIG_SERVER_GIT_URI = var.properties_repo_url }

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
