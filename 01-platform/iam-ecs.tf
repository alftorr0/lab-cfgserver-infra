# -----------------------------------------------------------------------------
# Resumen: execution role compartido de ECS y permissions boundary de los task roles.
# Propósito: el execution role lo usa ECS para arrancar una task (descargar la
#            imagen, leer parámetros y secretos, escribir logs). El boundary es el
#            techo de permisos de todo task role que cree el pipeline: aunque una
#            política diga más, el rol nunca puede salir de él.
# Cómo encaja: las capas 02 y 04 usan el execution role por nombre y crean sus task
#              roles con este boundary obligatorio (el rol de apply no puede crear
#              roles sin él; ver iam-github.tf).
# Referencias: std-terraform-structure R19, R20 y R24; decisión del 01/12/2026
#              (permisos acotados más boundary para el rol de apply).
# -----------------------------------------------------------------------------

locals {
  # Ruta IAM de los task roles que crea el pipeline: el rol de apply solo puede tocar
  # roles bajo ella. Lo que crea esta capa va en otra ruta, fuera de su alcance.
  task_role_path    = "/cfgserver/"
  platform_iam_path = "/cfgserver-platform/"
}

data "aws_iam_policy_document" "ecs_tasks_trust" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }

    # Solo tasks de esta cuenta pueden asumir el rol (problema del confused deputy).
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    }
  }
}

resource "aws_iam_role" "ecs_execution" {
  name               = "cfgserver-iam-role-ecsexecution-sbx-01"
  path               = local.platform_iam_path
  description        = "Execution role compartido de ECS: imagen, logs, parámetros /cfgserver/* y secretos cfgserver/*."
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_trust.json

  tags = {
    Name    = "cfgserver-iam-role-ecsexecution-sbx-01"
    context = "ecsexecution"
  }
}

# Política administrada por AWS: descargar de ECR y escribir en CloudWatch Logs.
resource "aws_iam_role_policy_attachment" "ecs_execution_managed" {
  role       = aws_iam_role.ecs_execution.name
  policy_arn = "arn:${local.partition}:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

data "aws_iam_policy_document" "ecs_execution_config" {
  statement {
    sid       = "ReadPlatformParameters"
    actions   = ["ssm:GetParameters"]
    resources = ["arn:${local.partition}:ssm:${var.region}:${local.account_id}:parameter/cfgserver/*"]
  }

  statement {
    sid       = "ReadLabSecrets"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = ["arn:${local.partition}:secretsmanager:${var.region}:${local.account_id}:secret:cfgserver/*"]
  }
}

resource "aws_iam_role_policy" "ecs_execution_config" {
  name   = "read-cfgserver-config"
  role   = aws_iam_role.ecs_execution.id
  policy = data.aws_iam_policy_document.ecs_execution_config.json
}

# Techo de permisos de los task roles: solo lo que los servicios del journey usan,
# y solo sobre recursos del laboratorio (matriz-parametros, sección 3.9).
data "aws_iam_policy_document" "task_boundary" {
  statement {
    sid = "LabDynamoDbTables"
    actions = [
      "dynamodb:GetItem",
      "dynamodb:PutItem",
    ]
    resources = ["arn:${local.partition}:dynamodb:${var.region}:${local.account_id}:table/cfgserver-*"]
  }

  statement {
    sid       = "LabDataBucketObjects"
    actions   = ["s3:GetObject"]
    resources = ["arn:${local.partition}:s3:::cfgserver-s3-buckt-data*/*"]
  }

  statement {
    sid       = "LabQueues"
    actions   = ["sqs:SendMessage"]
    resources = ["arn:${local.partition}:sqs:${var.region}:${local.account_id}:cfgserver-*"]
  }

  statement {
    sid       = "LabSecrets"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = ["arn:${local.partition}:secretsmanager:${var.region}:${local.account_id}:secret:cfgserver/*"]
  }

  # ECS Exec, solo si se activa enable_execute_command para depurar (std-terraform-structure R23).
  statement {
    sid = "EcsExecChannel"
    actions = [
      "ssmmessages:CreateControlChannel",
      "ssmmessages:CreateDataChannel",
      "ssmmessages:OpenControlChannel",
      "ssmmessages:OpenDataChannel",
    ]
    # La API de ssmmessages no admite permisos a nivel de recurso.
    resources = ["*"]
  }
}

resource "aws_iam_policy" "task_boundary" {
  name        = "cfgserver-iam-polic-taskboundary-sbx-01"
  path        = local.platform_iam_path
  description = "Permissions boundary obligatorio de los task roles que crea el pipeline."
  policy      = data.aws_iam_policy_document.task_boundary.json

  tags = {
    Name    = "cfgserver-iam-polic-taskboundary-sbx-01"
    context = "taskboundary"
  }
}
