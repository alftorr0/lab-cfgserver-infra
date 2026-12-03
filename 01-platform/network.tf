# -----------------------------------------------------------------------------
# Resumen: los tres security groups del laboratorio y sus reglas.
# Propósito: que solo tú llegues al punto de entrada, que solo el punto de entrada
#            llegue a los servicios internos y que solo los servicios lleguen al
#            Config Server.
# Cómo encaja: las tasks usan la VPC por defecto y subnets públicas con IP pública,
#              para no pagar NAT Gateway (D2). Las capas 02 y 04 buscan estos
#              security groups por nombre.
# Referencias: README del laboratorio, sección 6.2 (entrada, servicios y config-server).
# -----------------------------------------------------------------------------

data "aws_vpc" "default" {
  default = true
}

locals {
  security_groups = {
    ingress       = "Punto de entrada (quotation-service): 8080 solo desde admin_cidr."
    services      = "Servicios internos (product, risk, pricing): 8080 solo desde el punto de entrada."
    config_server = "Config Server: 8888 solo desde el punto de entrada y los servicios internos."
  }
}

resource "aws_security_group" "main" {
  for_each = local.security_groups

  name        = "cfgserver-vpc-eni-${replace(each.key, "_", "")}-sbx-01"
  description = each.value
  vpc_id      = data.aws_vpc.default.id

  tags = {
    Name    = "cfgserver-vpc-eni-${replace(each.key, "_", "")}-sbx-01"
    context = replace(each.key, "_", "")
  }
}

resource "aws_vpc_security_group_ingress_rule" "ingress_from_admin" {
  security_group_id = aws_security_group.main["ingress"].id
  description       = "Llamadas al journey desde tu IP."
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080
  cidr_ipv4         = var.admin_cidr
}

resource "aws_vpc_security_group_ingress_rule" "services_from_ingress" {
  security_group_id            = aws_security_group.main["services"].id
  description                  = "quotation-service llama a product, risk y pricing."
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
  referenced_security_group_id = aws_security_group.main["ingress"].id
}

resource "aws_vpc_security_group_ingress_rule" "config_server_from_clients" {
  for_each = toset(["ingress", "services"])

  security_group_id            = aws_security_group.main["config_server"].id
  description                  = "Los microservicios piden su configuración al Config Server."
  ip_protocol                  = "tcp"
  from_port                    = 8888
  to_port                      = 8888
  referenced_security_group_id = aws_security_group.main[each.key].id
}

# Salida HTTPS a Internet: sin NAT ni VPC endpoints (D2), las tasks llegan por su IP
# pública a ECR, CloudWatch Logs, SSM, Secrets Manager, DynamoDB, S3, SQS y GitHub.
# Es la excepción documentada del laboratorio; en un ambiente real va por VPC endpoints.
#trivy:ignore:AVD-AWS-0104
resource "aws_vpc_security_group_egress_rule" "https_to_internet" {
  for_each = aws_security_group.main

  security_group_id = each.value.id
  description       = "HTTPS hacia las APIs de AWS y GitHub."
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "ingress_to_services" {
  security_group_id            = aws_security_group.main["ingress"].id
  description                  = "quotation-service hacia los servicios internos."
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
  referenced_security_group_id = aws_security_group.main["services"].id
}

resource "aws_vpc_security_group_egress_rule" "clients_to_config_server" {
  for_each = toset(["ingress", "services"])

  security_group_id            = aws_security_group.main[each.key].id
  description                  = "Consulta de configuración al Config Server."
  ip_protocol                  = "tcp"
  from_port                    = 8888
  to_port                      = 8888
  referenced_security_group_id = aws_security_group.main["config_server"].id
}
