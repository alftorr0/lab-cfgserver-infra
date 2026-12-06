# Versión mínima del provider: la capa que llama al módulo decide la exacta (std-terraform-structure R05).
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0"
    }
  }
}
