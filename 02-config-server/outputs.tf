output "config_server_service_name" {
  description = "Nombre del service del Config Server en este escenario."
  value       = module.config_server.service_name
}

output "git_token_secret_name" {
  description = "Nombre del secreto vacío del token (solo escenario privado). El valor se carga con aws secretsmanager put-secret-value."
  value       = var.private_repo ? aws_secretsmanager_secret.git_token[0].name : null
}

output "platform_parameter_names" {
  description = "Parámetros de plataforma creados (PS-01 a PS-04)."
  value       = [for p in aws_ssm_parameter.platform : p.name]
}
