output "service_names" {
  description = "Services de ECS desplegados en el escenario."
  value       = { for name, svc in module.service : name => svc.service_name }
}

output "task_definition_arns" {
  description = "Task definition revision vigente de cada servicio: cambia con cada image_tag nuevo."
  value       = { for name, svc in module.service : name => svc.task_definition_arn }
}
