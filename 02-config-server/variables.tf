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

variable "config_server_image_tag" {
  description = "Tag de la imagen del Config Server en ECR: commit SHA en dev, vX.Y.Z en prd. Cambiarlo es el deployment de una versión nueva (D6)."
  type        = string

  validation {
    condition     = var.config_server_image_tag != "latest" && length(var.config_server_image_tag) > 0
    error_message = "config_server_image_tag debe ser un tag explícito distinto de latest."
  }
}

variable "properties_repo_url" {
  description = "URL HTTPS del repo de propiedades que sirve el Config Server en este escenario (TD-11)."
  type        = string

  validation {
    condition     = startswith(var.properties_repo_url, "https://github.com/")
    error_message = "properties_repo_url debe ser una URL https://github.com/..."
  }
}

variable "private_repo" {
  description = "true si el repo de propiedades es privado: crea el secreto vacío del token y lo inyecta en el contenedor (escenario B)."
  type        = bool
}

variable "git_username" {
  description = "Usuario de GitHub con el que el Config Server lee el repo privado (TD-12). null en el escenario público."
  type        = string
  default     = null
}

variable "config_server_desired_count" {
  description = "Tasks del Config Server. 0 en priv hasta cargar el token a mano; luego 1 (T20)."
  type        = number
}

variable "spring_profile" {
  description = "Perfil de Spring de todos los servicios del escenario (PS-02)."
  type        = string
}
