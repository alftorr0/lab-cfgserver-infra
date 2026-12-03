output "service_name" {
  description = "Nombre del service de ECS (<componente>-<escenario>)."
  value       = aws_ecs_service.main.name
}

output "task_definition_arn" {
  description = "ARN de la task definition revision vigente."
  value       = aws_ecs_task_definition.main.arn
}

output "task_role_arn" {
  description = "ARN del task role del servicio."
  value       = aws_iam_role.task.arn
}
