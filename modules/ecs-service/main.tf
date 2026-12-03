# -----------------------------------------------------------------------------
# Resumen: un servicio de ECS Fargate completo: task role, task definition y service.
# Propósito: que el Config Server y los cuatro microservicios se desplieguen igual,
#            con los mismos controles (imagen inmutable, raíz de solo lectura,
#            health check, circuit breaker y mínimo privilegio), sin copiar código.
# Cómo encaja: lo llaman 02-config-server (una vez) y 04-services (un for_each por
#              servicio). No configura providers ni busca recursos de otras capas:
#              todo lo recibe como variable (std-terraform-structure R14).
# Referencias: std-terraform-structure R19 y R22 a R24; matriz-parametros, TD-01 a TD-14.
# -----------------------------------------------------------------------------

data "aws_caller_identity" "current" {}

locals {
  full_name = "${var.name}-${var.scenario}"
}

data "aws_iam_policy_document" "trust" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

# Task role propio del servicio, bajo /cfgserver/ y con el boundary obligatorio:
# es lo único que el rol de apply del pipeline puede crear (01-platform, iam-github.tf).
resource "aws_iam_role" "task" {
  name                 = "cfgserver-iam-role-${var.context_tag}-sbx-01"
  path                 = "/cfgserver/"
  description          = "Task role de ${local.full_name}: solo los recursos que usa su código."
  assume_role_policy   = data.aws_iam_policy_document.trust.json
  permissions_boundary = var.permissions_boundary_arn

  tags = {
    Name    = "cfgserver-iam-role-${var.context_tag}-sbx-01"
    context = var.context_tag
  }
}

resource "aws_iam_role_policy" "task" {
  count = var.task_policy_json == null ? 0 : 1

  name   = "least-privilege"
  role   = aws_iam_role.task.id
  policy = var.task_policy_json
}

resource "aws_ecs_task_definition" "main" {
  family                   = local.full_name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = var.execution_role_arn
  task_role_arn            = aws_iam_role.task.arn

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  # Volumen efímero para /tmp: la raíz del contenedor es de solo lectura, pero Spring
  # Boot y el clon de Git del Config Server necesitan un lugar donde escribir.
  volume {
    name = "tmp"
  }

  container_definitions = jsonencode([{
    name      = var.name
    image     = var.image
    essential = true

    portMappings = [{
      name          = "http"
      containerPort = var.container_port
      protocol      = "tcp"
      appProtocol   = "http"
    }]

    environment = [for k, v in var.environment : { name = k, value = v }]
    secrets     = [for k, arn in var.secrets : { name = k, valueFrom = arn }]

    readonlyRootFilesystem = true
    mountPoints = [{
      sourceVolume  = "tmp"
      containerPath = "/tmp"
      readOnly      = false
    }]

    # TD-04: startPeriod largo porque Spring Boot tarda en arrancar y pedir su configuración.
    healthCheck = {
      command     = ["CMD-SHELL", "curl -f http://localhost:${var.container_port}${var.health_check_path} || exit 1"]
      interval    = 15
      timeout     = 5
      retries     = 3
      startPeriod = 90
    }

    # TD-05: mayor que los 25 s de apagado ordenado de Spring (A-03).
    stopTimeout = 35

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = var.log_group_name
        awslogs-region        = var.region
        awslogs-stream-prefix = var.scenario
      }
    }
  }])

  tags = {
    Name    = "cfgserver-ecs-task-${var.context_tag}-sbx-01"
    context = var.context_tag
  }
}

resource "aws_ecs_service" "main" {
  name                   = local.full_name
  cluster                = var.cluster_arn
  task_definition        = aws_ecs_task_definition.main.arn
  desired_count          = var.desired_count
  launch_type            = "FARGATE"
  platform_version       = "LATEST"
  propagate_tags         = "SERVICE"
  enable_execute_command = var.enable_execute_command

  network_configuration {
    subnets          = var.subnet_ids
    security_groups  = var.security_group_ids
    assign_public_ip = true # D2: sin NAT Gateway, la task sale a Internet por su IP pública.
  }

  # Si la versión nueva no arranca o no pasa el health check, ECS vuelve a la anterior.
  # El provider 6.x no expone un umbral configurable: se usa el de ECS.
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # El apply espera a que el despliegue termine: si el circuit breaker revierte, el apply
  # falla en vez de reportar éxito con una versión que no quedó corriendo.
  wait_for_steady_state = true

  # Cliente y servidor de Service Connect: los demás servicios lo llaman por var.name.
  service_connect_configuration {
    enabled   = true
    namespace = var.service_connect_namespace_arn

    service {
      port_name      = "http"
      discovery_name = var.name

      client_alias {
        port     = var.container_port
        dns_name = var.name
      }
    }
  }

  tags = {
    Name    = "cfgserver-ecs-task-${var.context_tag}svc-sbx-01"
    context = var.context_tag
  }
}
