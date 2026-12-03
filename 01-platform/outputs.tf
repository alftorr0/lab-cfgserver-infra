output "cluster_name" {
  description = "Nombre del cluster de ECS. Las capas 02 y 04 lo buscan con data \"aws_ecs_cluster\"."
  value       = aws_ecs_cluster.main.name
}

output "ecr_repository_urls" {
  description = "URL de cada repo de ECR por componente: el destino de image-build."
  value       = { for k, repo in aws_ecr_repository.main : k => repo.repository_url }
}

output "github_role_arns" {
  description = "ARN de los roles que asumen los workflows: van en la configuración de cada workflow (no son secretos)."
  value       = { for k, role in aws_iam_role.github : k => role.arn }
}

output "ecs_execution_role_name" {
  description = "Nombre del execution role compartido de ECS."
  value       = aws_iam_role.ecs_execution.name
}

output "task_boundary_arn" {
  description = "ARN del permissions boundary que deben llevar todos los task roles."
  value       = aws_iam_policy.task_boundary.arn
}

output "security_group_names" {
  description = "Nombres de los security groups por rol: ingress, services y config_server."
  value       = { for k, sg in aws_security_group.main : k => sg.name }
}
