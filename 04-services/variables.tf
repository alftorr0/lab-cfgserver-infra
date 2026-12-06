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

variable "scenario" {
  description = "Escenario del laboratorio: pub (repo de propiedades público) o priv (privado)."
  type        = string

  validation {
    condition     = contains(["pub", "priv"], var.scenario)
    error_message = "scenario debe ser pub o priv."
  }
}

variable "availability_zones" {
  description = "Zonas donde corren las tasks. Dos zonas en subnets públicas (specs/design.md del laboratorio, sección 4.2)."
  type        = list(string)

  validation {
    condition     = length(var.availability_zones) >= 1
    error_message = "availability_zones debe tener al menos una zona."
  }
}

variable "enable_execute_command" {
  description = "Activa ECS Exec en los services de la capa. Solo para depurar (std-terraform-structure R23)."
  type        = bool
  default     = false
}

variable "services" {
  description = "Microservicios del escenario y su versión. El tag es el commit SHA en dev o vX.Y.Z en prd: cambiarlo es desplegar una versión nueva (D6). Cuatro en pub, uno en priv (R13)."
  type = map(object({
    image_tag     = string
    desired_count = optional(number, 1)
  }))

  validation {
    condition = alltrue([
      for name in keys(var.services) : contains(["quotation-service", "product-service", "risk-service", "pricing-service"], name)
    ])
    error_message = "services solo admite quotation-service, product-service, risk-service y pricing-service."
  }

  validation {
    condition     = alltrue([for s in values(var.services) : s.image_tag != "latest" && length(s.image_tag) > 0])
    error_message = "Cada image_tag debe ser un tag explícito distinto de latest."
  }
}
