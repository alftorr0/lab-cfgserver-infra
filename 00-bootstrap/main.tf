# -----------------------------------------------------------------------------
# Resumen: crea el bucket S3 donde Terraform guarda el estado de todas las capas.
# Propósito: que el estado no quede en tu PC, que tenga historial recuperable y
#            que nadie lo lea sin TLS ni lo exponga públicamente.
# Cómo encaja: se aplica una sola vez, primero con estado local y después se migra
#              al propio bucket (backend.tf.example). Las demás capas lo usan vía
#              environments/lab.tfbackend.
# Referencias: std-terraform-structure R06 y R09, README del laboratorio, sección 6.2.
# -----------------------------------------------------------------------------

data "aws_caller_identity" "current" {}

locals {
  # El número de cuenta hace único el nombre del bucket sin escribirlo en el código (R15).
  state_bucket_name = "cfgserver-tfstate-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket" "main" {
  bucket = local.state_bucket_name

  tags = {
    Name    = "cfgserver-s3-buckt-tfstate-sbx-01"
    context = "tfstate"
  }

  # Seguro contra un destroy accidental: el estado de todo el laboratorio vive aquí.
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id

  versioning_configuration {
    status = "Enabled"
  }
}

# SSE-S3 sin costo; KMS con llave propia queda fuera del laboratorio (std-terraform-structure R21).
#trivy:ignore:AVD-AWS-0132
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

data "aws_iam_policy_document" "tls_only" {
  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.main.arn,
      "${aws_s3_bucket.main.arn}/*",
    ]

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

resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id
  policy = data.aws_iam_policy_document.tls_only.json

  # La política se aplica después del bloqueo público para no chocar con él.
  depends_on = [aws_s3_bucket_public_access_block.main]
}

resource "aws_s3_bucket_lifecycle_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    id     = "expire-old-state-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  # El lifecycle sobre versiones necesita el versionado activo.
  depends_on = [aws_s3_bucket_versioning.main]
}
