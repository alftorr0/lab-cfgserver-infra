variable "name" {
  description = "Nombre del componente, por ejemplo quotation-service. Es también el nombre de Service Connect que usan los demás servicios."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,30}$", var.name))
    error_message = "name debe ir en minúsculas con guiones, entre 3 y 31 caracteres."
  }
}

variable "scenario" {
  description = "Escenario del laboratorio (pub o priv). Va en el nombre del service, del task role y del prefijo de logs."
  type        = string

  validation {
    condition     = contains(["pub", "priv"], var.scenario)
    error_message = "scenario debe ser pub o priv."
  }
}

variable "context_tag" {
  description = "Valor de la tag context del componente y escenario, máximo 15 caracteres (specs/design.md del laboratorio, sección 4.3)."
  type        = string

  validation {
    condition     = length(var.context_tag) <= 15
    error_message = "context_tag no puede superar 15 caracteres."
  }
}

variable "image" {
  description = "Imagen completa con tag inmutable: <url de ECR>:<sha o vX.Y.Z>. Nunca latest (std-terraform-structure R22)."
  type        = string

  validation {
    condition     = !endswith(var.image, ":latest") && can(regex(":[^:/]+$", var.image))
    error_message = "image debe llevar un tag explícito distinto de latest."
  }
}

variable "container_port" {
  description = "Puerto del contenedor: 8080 en los microservicios, 8888 en el Config Server."
  type        = number
}

variable "cpu" {
  description = "CPU de la task en unidades de Fargate (512 = 0.5 vCPU)."
  type        = number
  default     = 512
}

variable "memory" {
  description = "Memoria de la task en MiB."
  type        = number
  default     = 1024
}

variable "health_check_path" {
  description = "Ruta del health check del contenedor, por ejemplo /actuator/health/readiness (TD-04)."
  type        = string
}

variable "environment" {
  description = "Variables de entorno no secretas del contenedor (TD-11 a TD-14)."
  type        = map(string)
  default     = {}
}

variable "secrets" {
  description = "Variables que ECS resuelve al arrancar desde Parameter Store o Secrets Manager: nombre de la variable => ARN (TD-08)."
  type        = map(string)
  default     = {}
}

variable "task_policy_json" {
  description = "Política de mínimo privilegio del task role, en JSON. null si el servicio no usa AWS (std-terraform-structure R19)."
  type        = string
  default     = null
}

variable "permissions_boundary_arn" {
  description = "ARN del permissions boundary obligatorio del task role (creado en 01-platform)."
  type        = string
}

variable "execution_role_arn" {
  description = "ARN del execution role compartido (01-platform)."
  type        = string
}

variable "cluster_arn" {
  description = "ARN del cluster de ECS."
  type        = string
}

variable "subnet_ids" {
  description = "Subnets públicas donde corren las tasks (D2: IP pública, sin NAT)."
  type        = list(string)
}

variable "security_group_ids" {
  description = "Security groups de las tasks."
  type        = list(string)
}

variable "service_connect_namespace_arn" {
  description = "ARN del namespace de Service Connect del escenario."
  type        = string
}

variable "log_group_name" {
  description = "Log group del componente (01-platform). El escenario va en el prefijo del stream."
  type        = string
}

variable "region" {
  description = "Región de AWS, para el driver awslogs."
  type        = string
}

variable "desired_count" {
  description = "Tasks deseadas. 1 por defecto; 0 en priv hasta cargar el token (std-terraform-structure R23)."
  type        = number
  default     = 1

  validation {
    condition     = var.desired_count >= 0 && var.desired_count <= 2
    error_message = "desired_count debe estar entre 0 y 2 en el laboratorio."
  }
}

variable "enable_execute_command" {
  description = "Abre una consola dentro del contenedor con ECS Exec. Solo para depurar, y se apaga al terminar (R23)."
  type        = bool
  default     = false
}
