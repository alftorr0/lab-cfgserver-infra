# -----------------------------------------------------------------------------
# Resumen: fija la versión de Terraform y del provider de AWS de la capa.
# Propósito: que tu PC y el pipeline usen exactamente las mismas versiones;
#            el .terraform.lock.hcl fija además el hash del provider.
# Referencias: std-terraform-structure R05.
# -----------------------------------------------------------------------------
terraform {
  required_version = "~> 1.14"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
