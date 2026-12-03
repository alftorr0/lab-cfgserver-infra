# -----------------------------------------------------------------------------
# Resumen: los datos del journey: tablas de DynamoDB, bucket de S3 y cola de SQS.
# Propósito: que los servicios tengan dónde leer el catálogo, la lista restrictiva
#            y la tabla de factores, y dónde guardar y anunciar cada cotización.
#            Van en su propia capa porque guardan datos: no se reemplazan como se
#            reemplaza un servicio.
# Cómo encaja: se aplica después de 02-config-server. Los datos de ejemplo se cargan
#              con scripts/sembrar-datos.ps1 desde seeds/. 04-services busca estos
#              recursos por nombre.
# Referencias: README del laboratorio, sección 6.2; matriz-parametros, secciones 3.6
#              (PS-05) y 3.9.
# -----------------------------------------------------------------------------

locals {
  # Nombres según el estándar COE; 04-services los arma igual para encontrarlos.
  products_table   = "cfgserver-dynam-table-products-${var.scenario}-sbx-01"
  quotations_table = "cfgserver-dynam-table-quotations-${var.scenario}-sbx-01"
  data_bucket      = "cfgserver-s3-buckt-data-${var.scenario}-sbx-01"
  queue_name       = "cfgserver-sqs-queue-quotation-issued-${var.scenario}-sbx-01"
}

# Catálogo de productos: lo lee product-service, en los dos escenarios.
# Laboratorio: sin PITR ni KMS propio; los datos son de ejemplo y se recargan desde seeds/.
#trivy:ignore:AVD-AWS-0024
#trivy:ignore:AVD-AWS-0025
resource "aws_dynamodb_table" "products" {
  name         = local.products_table
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "code"

  attribute {
    name = "code"
    type = "S"
  }

  server_side_encryption {
    enabled = true
  }

  tags = {
    Name    = local.products_table
    context = "produ-${var.scenario}"
  }
}

# Cotizaciones: las escribe quotation-service. El TTL borra las vencidas, pero el borrado
# no es inmediato: el servicio compara la vigencia al leer (matriz-parametros, 3.9).
#trivy:ignore:AVD-AWS-0024
#trivy:ignore:AVD-AWS-0025
resource "aws_dynamodb_table" "quotations" {
  count = var.journey_data_enabled ? 1 : 0

  name         = local.quotations_table
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "number"

  attribute {
    name = "number"
    type = "S"
  }

  ttl {
    attribute_name = "expiresAt"
    enabled        = true
  }

  server_side_encryption {
    enabled = true
  }

  tags = {
    Name    = local.quotations_table
    context = "cotiz-${var.scenario}"
  }
}

# Bucket de datos de referencia: prefijos risk/ (lista restrictiva) y pricing/ (factores).
# Sin logging de acceso ni versionado: los archivos se versionan por nombre (-v1, -v2),
# que es justo lo que prueba E13.
#trivy:ignore:AVD-AWS-0089
#trivy:ignore:AVD-AWS-0090
#trivy:ignore:AVD-AWS-0132
resource "aws_s3_bucket" "data" {
  count = var.journey_data_enabled ? 1 : 0

  bucket        = local.data_bucket
  force_destroy = true # Laboratorio: el destroy de T24 lo vacía.

  tags = {
    Name    = local.data_bucket
    context = "data-${var.scenario}"
  }
}

resource "aws_s3_bucket_public_access_block" "data" {
  count = var.journey_data_enabled ? 1 : 0

  bucket                  = aws_s3_bucket.data[0].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "data" {
  count = var.journey_data_enabled ? 1 : 0

  bucket = aws_s3_bucket.data[0].id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

#trivy:ignore:AVD-AWS-0132
resource "aws_s3_bucket_server_side_encryption_configuration" "data" {
  count = var.journey_data_enabled ? 1 : 0

  bucket = aws_s3_bucket.data[0].id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

data "aws_iam_policy_document" "data_tls_only" {
  count = var.journey_data_enabled ? 1 : 0

  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.data[0].arn, "${aws_s3_bucket.data[0].arn}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "data" {
  count = var.journey_data_enabled ? 1 : 0

  bucket     = aws_s3_bucket.data[0].id
  policy     = data.aws_iam_policy_document.data_tls_only[0].json
  depends_on = [aws_s3_bucket_public_access_block.data]
}

# Cola quotation-issued: la publica quotation-service. No tiene consumidor: los mensajes
# se revisan desde la consola o la CLI. Cifrado administrado por SQS, sin costo.
#trivy:ignore:AVD-AWS-0135
resource "aws_sqs_queue" "quotation_issued" {
  count = var.journey_data_enabled ? 1 : 0

  name                    = local.queue_name
  sqs_managed_sse_enabled = true

  tags = {
    Name    = local.queue_name
    context = "cotiz-${var.scenario}"
  }
}

# PS-05: nombre del bucket de datos, que leen risk-service y pricing-service. Vive aquí,
# junto al bucket, para que el parámetro y el recurso nazcan y mueran juntos.
resource "aws_ssm_parameter" "data_bucket" {
  count = var.journey_data_enabled ? 1 : 0

  name        = "/cfgserver/${var.scenario}/platform/data-bucket"
  description = "PS-05: bucket de datos de referencia del escenario ${var.scenario}."
  type        = "String"
  value       = aws_s3_bucket.data[0].id

  tags = {
    Name    = "cfgserver-ssm-param-data-bucket-sbx-01"
    context = "param-${var.scenario}"
  }
}
