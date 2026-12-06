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
  description = "Escenario del laboratorio. Solo pub desde ADR-024: el valor se conserva en nombres y llaves de estado."
  type        = string

  validation {
    condition     = var.scenario == "pub"
    error_message = "scenario debe ser pub (el escenario priv se retiró, ADR-024)."
  }
}
