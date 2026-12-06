output "config_server_service_name" {
  description = "Nombre del service del Config Server en este escenario."
  value       = module.config_server.service_name
}

output "platform_parameter_names" {
  description = "Parámetros de plataforma creados (PS-01 a PS-04)."
  value       = [for p in aws_ssm_parameter.platform : p.name]
}
