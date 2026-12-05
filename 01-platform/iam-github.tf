# -----------------------------------------------------------------------------
# Resumen: proveedor OIDC de GitHub y los cuatro roles que asumen los workflows.
# Propósito: que GitHub Actions entre a AWS con credenciales temporales, sin
#            access keys, y que cada workflow tenga solo el permiso de su trabajo:
#              - ecr-push: image-build e image-promote publican imágenes.
#              - tf-plan:  terraform-deploy, job plan. Solo lectura, salvo el lock.
#              - tf-apply: terraform-deploy, job apply. Escribe solo recursos del
#                          laboratorio de las capas 02 a 04, y crea task roles solo
#                          con el permissions boundary obligatorio.
#              - seed:     terraform-deploy, job seed. Carga los datos de ejemplo
#                          después del apply de 03-data. Separado de tf-apply para
#                          que el rol que cambia infraestructura no escriba datos.
# Cómo encaja: esta capa la aplica tu máquina, porque estos roles todavía no existen
#              cuando arranca el laboratorio. Ningún rol de aquí puede modificarse a
#              sí mismo: viven en /cfgserver-cicd/, fuera del alcance del rol de apply.
# Referencias: std-github-actions R04 y R15, std-terraform-structure R19 y R20,
#              decisión del 01/12/2026 (permisos acotados más boundary).
# -----------------------------------------------------------------------------

locals {
  cicd_iam_path      = "/cfgserver-cicd/"
  state_bucket_arn   = "arn:${local.partition}:s3:::cfgserver-tfstate-${local.account_id}"
  pipeline_layers    = ["02-config-server", "03-data", "04-services"]
  data_bucket_arn    = "arn:${local.partition}:s3:::cfgserver-s3-buckt-data*"
  cluster_name       = aws_ecs_cluster.main.name
  oidc_host          = "token.actions.githubusercontent.com"
  infra_repo_subject = "repo:${var.github_owner}/${var.infra_repository}"

  # Un sub por repo de código y rama: ref:refs/heads/develop y ref:refs/heads/main.
  ecr_push_subjects = flatten([
    for repo in values(var.code_repositories) : [
      for branch in var.image_push_branches : "repo:${var.github_owner}/${repo}:ref:refs/heads/${branch}"
    ]
  ])
}

# Desde la versión 5 del provider la huella (thumbprint) es opcional: AWS valida el
# certificado de GitHub con sus propias CA de confianza.
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://${local.oidc_host}"
  client_id_list = ["sts.amazonaws.com"]

  tags = {
    Name    = "cfgserver-iam-sts-githuboidc-sbx-01"
    context = "githuboidc"
  }
}

# Trust policy común: audiencia fija y sub exacto, sin comodines (std-terraform-structure R20).
data "aws_iam_policy_document" "github_trust" {
  for_each = {
    ecr_push = local.ecr_push_subjects
    tf_plan  = ["${local.infra_repo_subject}:ref:refs/heads/develop"]
    tf_apply = ["${local.infra_repo_subject}:environment:${var.deploy_environment}"]
    seed     = ["${local.infra_repo_subject}:environment:${var.deploy_environment}"]
  }

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:sub"
      values   = each.value
    }
  }
}

# ---------------------------------------------------------------- ecr-push

data "aws_iam_policy_document" "ecr_push" {
  statement {
    sid = "GetRegistryToken"
    # La API de ECR exige Resource "*" para obtener el token de login (R19).
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "PushAndTagImages"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:DescribeImages",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
    resources = [for repo in aws_ecr_repository.main : repo.arn]
  }
}

resource "aws_iam_role" "github" {
  for_each = {
    ecr_push = "Publica imágenes en ECR desde develop y main de los repos de código."
    tf_plan  = "terraform-deploy, job plan: solo lectura del laboratorio y del estado, más el lock."
    tf_apply = "terraform-deploy, job apply: capas 02 a 04, solo desde el environment de GitHub con revisores."
    seed     = "terraform-deploy, job seed: carga los datos de ejemplo de 03-data, solo desde el environment de GitHub con revisores."
  }

  name               = "cfgserver-iam-role-gh${replace(each.key, "_", "")}-sbx-01"
  path               = local.cicd_iam_path
  description        = each.value
  assume_role_policy = data.aws_iam_policy_document.github_trust[each.key].json
  # Una hora alcanza para cualquier job del laboratorio.
  max_session_duration = 3600

  tags = {
    Name    = "cfgserver-iam-role-gh${replace(each.key, "_", "")}-sbx-01"
    context = "gh${replace(each.key, "_", "")}"
  }
}

resource "aws_iam_role_policy" "ecr_push" {
  name   = "push-cfgserver-images"
  role   = aws_iam_role.github["ecr_push"].id
  policy = data.aws_iam_policy_document.ecr_push.json
}

# ---------------------------------------------------------------- lectura (plan y apply)

# Lo que Terraform necesita leer para refrescar el estado de las capas 02 a 04.
# Las acciones Describe y List de ECS, EC2, Cloud Map y Logs no admiten un recurso
# concreto; por eso esas van con "*". Ninguna lee datos (objetos de S3, ítems de
# DynamoDB, mensajes de SQS ni valores de secretos).
data "aws_iam_policy_document" "terraform_read" {
  statement {
    sid = "DescribeWithoutResourceScope"
    actions = [
      "ec2:DescribeSecurityGroups",
      "ec2:DescribeSubnets",
      "ec2:DescribeVpcs",
      "ecs:DescribeClusters",
      "ecs:DescribeServices",
      "ecs:DescribeTaskDefinition",
      "ecs:ListTagsForResource",
      # data "aws_iam_policy" busca el boundary por nombre con ListPolicies.
      "iam:ListPolicies",
      "logs:DescribeLogGroups",
      "servicediscovery:GetNamespace",
      "servicediscovery:GetService",
      "servicediscovery:ListNamespaces",
      "servicediscovery:ListServices",
      "servicediscovery:ListTagsForResource",
      "ssm:DescribeParameters",
    ]
    resources = ["*"]
  }

  statement {
    sid = "ReadLabIam"
    actions = [
      "iam:GetPolicy",
      "iam:GetPolicyVersion",
      "iam:GetRole",
      "iam:GetRolePolicy",
      "iam:ListAttachedRolePolicies",
      "iam:ListRolePolicies",
    ]
    resources = [
      "arn:${local.partition}:iam::${local.account_id}:role${local.task_role_path}*",
      "arn:${local.partition}:iam::${local.account_id}:role/cfgserver-platform/*",
      "arn:${local.partition}:iam::${local.account_id}:policy/cfgserver-platform/*",
    ]
  }

  statement {
    sid       = "ReadLabEcrRepositories"
    actions   = ["ecr:DescribeRepositories", "ecr:ListTagsForResource"]
    resources = [for repo in aws_ecr_repository.main : repo.arn]
  }

  statement {
    sid       = "ReadLabParameters"
    actions   = ["ssm:GetParameter", "ssm:GetParameters", "ssm:ListTagsForResource"]
    resources = ["arn:${local.partition}:ssm:${var.region}:${local.account_id}:parameter/cfgserver/*"]
  }

  statement {
    sid       = "DescribeLabSecrets"
    actions   = ["secretsmanager:DescribeSecret", "secretsmanager:GetResourcePolicy"]
    resources = ["arn:${local.partition}:secretsmanager:${var.region}:${local.account_id}:secret:cfgserver/*"]
  }

  statement {
    sid = "DescribeLabTables"
    actions = [
      "dynamodb:DescribeContinuousBackups",
      "dynamodb:DescribeTable",
      "dynamodb:DescribeTimeToLive",
      "dynamodb:ListTagsOfResource",
    ]
    resources = ["arn:${local.partition}:dynamodb:${var.region}:${local.account_id}:table/cfgserver-*"]
  }

  # Configuración del bucket de datos, no sus objetos: el recurso es el bucket, sin /*.
  statement {
    sid = "ReadLabDataBucketConfig"
    actions = [
      "s3:GetAccelerateConfiguration",
      "s3:GetBucket*",
      "s3:GetEncryptionConfiguration",
      "s3:GetLifecycleConfiguration",
      "s3:GetReplicationConfiguration",
      "s3:ListBucket",
    ]
    resources = [local.data_bucket_arn]
  }

  statement {
    sid       = "ReadLabQueues"
    actions   = ["sqs:GetQueueAttributes", "sqs:GetQueueUrl", "sqs:ListQueueTags"]
    resources = ["arn:${local.partition}:sqs:${var.region}:${local.account_id}:cfgserver-*"]
  }

  # Estado: lee todas las capas (data sources por nombre no lo necesitan, pero el
  # init lista el bucket) y escribe solo el .tflock de las capas del pipeline.
  statement {
    sid       = "ListStateBucket"
    actions   = ["s3:ListBucket"]
    resources = [local.state_bucket_arn]
  }

  statement {
    sid       = "ReadPipelineState"
    actions   = ["s3:GetObject"]
    resources = [for layer in local.pipeline_layers : "${local.state_bucket_arn}/${layer}/*"]
  }

  statement {
    sid       = "StateLockFile"
    actions   = ["s3:PutObject", "s3:DeleteObject"]
    resources = [for layer in local.pipeline_layers : "${local.state_bucket_arn}/${layer}/*.tflock"]
  }
}

resource "aws_iam_policy" "terraform_read" {
  name        = "cfgserver-iam-polic-tfread-sbx-01"
  path        = local.cicd_iam_path
  description = "Lectura del laboratorio y del estado para terraform plan; escribe solo el archivo de bloqueo."
  policy      = data.aws_iam_policy_document.terraform_read.json

  tags = {
    Name    = "cfgserver-iam-polic-tfread-sbx-01"
    context = "tfread"
  }
}

resource "aws_iam_role_policy_attachment" "terraform_read" {
  for_each = toset(["tf_plan", "tf_apply"])

  role       = aws_iam_role.github[each.key].name
  policy_arn = aws_iam_policy.terraform_read.arn
}

# ---------------------------------------------------------------- escritura (solo apply)

data "aws_iam_policy_document" "terraform_write" {
  statement {
    sid       = "WritePipelineState"
    actions   = ["s3:PutObject"]
    resources = [for layer in local.pipeline_layers : "${local.state_bucket_arn}/${layer}/*"]
  }

  statement {
    sid = "TaskDefinitions"
    # RegisterTaskDefinition y DeregisterTaskDefinition no admiten un recurso concreto.
    actions   = ["ecs:DeregisterTaskDefinition", "ecs:RegisterTaskDefinition", "ecs:TagResource"]
    resources = ["*"]
  }

  statement {
    sid       = "LabServices"
    actions   = ["ecs:CreateService", "ecs:DeleteService", "ecs:TagResource", "ecs:UntagResource", "ecs:UpdateService"]
    resources = ["arn:${local.partition}:ecs:${var.region}:${local.account_id}:service/${local.cluster_name}/*"]
  }

  # Service Connect registra cada service en Cloud Map. Estas acciones no admiten un
  # recurso concreto al crear; se confirma en el primer apply (T17) si ECS las pide.
  statement {
    sid       = "ServiceConnectRegistration"
    actions   = ["servicediscovery:CreateService", "servicediscovery:DeleteService", "servicediscovery:TagResource"]
    resources = ["*"]
  }

  # Crear o cambiar un task role exige el boundary: sin él, IAM rechaza la llamada.
  statement {
    sid = "TaskRolesOnlyWithBoundary"
    actions = [
      "iam:AttachRolePolicy",
      "iam:CreateRole",
      "iam:DeleteRolePolicy",
      "iam:DetachRolePolicy",
      "iam:PutRolePermissionsBoundary",
      "iam:PutRolePolicy",
    ]
    resources = ["arn:${local.partition}:iam::${local.account_id}:role${local.task_role_path}*"]

    condition {
      test     = "StringEquals"
      variable = "iam:PermissionsBoundary"
      values   = [aws_iam_policy.task_boundary.arn]
    }
  }

  statement {
    sid = "TaskRolesMaintenance"
    actions = [
      "iam:DeleteRole",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:UpdateRoleDescription",
    ]
    resources = ["arn:${local.partition}:iam::${local.account_id}:role${local.task_role_path}*"]
  }

  # Nadie del pipeline puede quitar el boundary ni editar su política.
  statement {
    sid       = "DenyBoundaryRemoval"
    effect    = "Deny"
    actions   = ["iam:DeleteRolePermissionsBoundary"]
    resources = ["*"]
  }

  statement {
    sid     = "PassRolesToEcsTasksOnly"
    actions = ["iam:PassRole"]
    resources = [
      "arn:${local.partition}:iam::${local.account_id}:role${local.task_role_path}*",
      aws_iam_role.ecs_execution.arn,
    ]

    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["ecs-tasks.amazonaws.com"]
    }
  }

  statement {
    sid = "LabParameters"
    actions = [
      "ssm:AddTagsToResource",
      "ssm:DeleteParameter",
      "ssm:PutParameter",
      "ssm:RemoveTagsFromResource",
    ]
    resources = ["arn:${local.partition}:ssm:${var.region}:${local.account_id}:parameter/cfgserver/*"]
  }

  # El contenedor del secreto, nunca su valor (std-terraform-structure R18): sin
  # PutSecretValue ni GetSecretValue.
  statement {
    sid = "LabSecretContainers"
    actions = [
      "secretsmanager:CreateSecret",
      "secretsmanager:DeleteSecret",
      "secretsmanager:TagResource",
      "secretsmanager:UntagResource",
      "secretsmanager:UpdateSecret",
    ]
    resources = ["arn:${local.partition}:secretsmanager:${var.region}:${local.account_id}:secret:cfgserver/*"]
  }

  statement {
    sid = "LabTables"
    actions = [
      "dynamodb:CreateTable",
      "dynamodb:DeleteTable",
      "dynamodb:TagResource",
      "dynamodb:UntagResource",
      "dynamodb:UpdateContinuousBackups",
      "dynamodb:UpdateTable",
      "dynamodb:UpdateTimeToLive",
    ]
    resources = ["arn:${local.partition}:dynamodb:${var.region}:${local.account_id}:table/cfgserver-*"]
  }

  statement {
    sid = "LabDataBucket"
    actions = [
      "s3:CreateBucket",
      "s3:DeleteBucket",
      "s3:DeleteBucketPolicy",
      "s3:PutBucketOwnershipControls",
      "s3:PutBucketPolicy",
      "s3:PutBucketPublicAccessBlock",
      "s3:PutBucketTagging",
      "s3:PutBucketVersioning",
      "s3:PutEncryptionConfiguration",
      "s3:PutLifecycleConfiguration",
    ]
    resources = [local.data_bucket_arn]
  }

  statement {
    sid       = "LabQueues"
    actions   = ["sqs:CreateQueue", "sqs:DeleteQueue", "sqs:SetQueueAttributes", "sqs:TagQueue", "sqs:UntagQueue"]
    resources = ["arn:${local.partition}:sqs:${var.region}:${local.account_id}:cfgserver-*"]
  }
}

resource "aws_iam_role_policy" "terraform_write" {
  name   = "apply-cfgserver-layers"
  role   = aws_iam_role.github["tf_apply"].id
  policy = data.aws_iam_policy_document.terraform_write.json
}

# ---------------------------------------------------------------- carga de datos (solo seed)

# Lo mismo que hace scripts/sembrar-datos.ps1: escribe ítems en la tabla de productos
# y archivos en risk/ y pricing/ del bucket de datos. No lee, no borra y no toca la
# configuración de la tabla ni del bucket. El bucket usa SSE-S3, así que no hace
# falta permiso de KMS.
data "aws_iam_policy_document" "seed" {
  statement {
    sid       = "PutProducts"
    actions   = ["dynamodb:PutItem"]
    resources = ["arn:${local.partition}:dynamodb:${var.region}:${local.account_id}:table/cfgserver-dynam-table-products-*"]
  }

  statement {
    sid       = "PutReferenceFiles"
    actions   = ["s3:PutObject"]
    resources = ["${local.data_bucket_arn}/risk/*", "${local.data_bucket_arn}/pricing/*"]
  }
}

resource "aws_iam_role_policy" "seed" {
  name   = "seed-cfgserver-data"
  role   = aws_iam_role.github["seed"].id
  policy = data.aws_iam_policy_document.seed.json
}
