output "state_bucket_name" {
  description = "Nombre del bucket del estado. Debe coincidir con el bucket de environments/lab.tfbackend."
  value       = aws_s3_bucket.main.id
}

output "state_bucket_arn" {
  description = "ARN del bucket del estado. Lo usan las políticas de los roles de Terraform en 01-platform."
  value       = aws_s3_bucket.main.arn
}
