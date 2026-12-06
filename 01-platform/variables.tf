# Variables que comparten todas las capas. Sus valores están en environments/lab.tfvars.

variable "region" {
  description = "Región de AWS donde se crean los recursos del laboratorio."
  type        = string

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-[0-9]$", var.region))
    error_message = "region debe tener el formato de una región de AWS, por ejemplo us-east-1."
  }
}

variable "expiration_date" {
  description = "Fecha de caducidad de los recursos temporales (tag expdate), con formato AAAA/MM/DD."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{4}/[0-9]{2}/[0-9]{2}$", var.expiration_date))
    error_message = "expiration_date debe tener el formato AAAA/MM/DD."
  }
}

variable "github_owner" {
  description = "Cuenta u organización de GitHub dueña de los repos del laboratorio. Acota las trust policies de OIDC."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9-]+$", var.github_owner))
    error_message = "github_owner solo admite letras, números y guiones."
  }
}

variable "code_repositories" {
  description = "Mapa de componente a repo de código. Cada componente tiene un repo de ECR y un log group; sus repos pueden publicar imágenes por OIDC."
  type        = map(string)

  validation {
    condition     = length(var.code_repositories) > 0
    error_message = "code_repositories debe tener al menos un componente."
  }
}

variable "infra_repository" {
  description = "Repo de Terraform cuyos workflows asumen los roles de plan y de apply."
  type        = string
}

variable "image_push_branches" {
  description = "Ramas desde las que los repos de código pueden publicar en ECR (std-git-repo-structure R17 y R18)."
  type        = list(string)
}

variable "deploy_environment" {
  description = "Environment de GitHub con revisores obligatorios en el que confía el rol de apply (std-github-actions R15)."
  type        = string
}

variable "admin_cidr" {
  description = "CIDR desde el que se llama al punto de entrada (quotation-service). Tu IP pública con /32; se pasa con TF_VAR_admin_cidr y no se versiona."
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && var.admin_cidr != "0.0.0.0/0"
    error_message = "admin_cidr debe ser un CIDR válido y distinto de 0.0.0.0/0."
  }
}

variable "log_retention_days" {
  description = "Días de retención de los logs de ECS. 7 en cuentas de prueba de concepto (std-iac-rules, FinOps)."
  type        = number

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30], var.log_retention_days)
    error_message = "log_retention_days debe ser 1, 3, 5, 7, 14 o 30."
  }
}
