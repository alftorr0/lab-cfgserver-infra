output "products_table_name" {
  description = "Tabla de productos. scripts/sembrar-datos.ps1 la carga desde seeds/products.json."
  value       = aws_dynamodb_table.products.name
}

output "quotations_table_name" {
  description = "Tabla de cotizaciones (solo escenario público)."
  value       = var.journey_data_enabled ? aws_dynamodb_table.quotations[0].name : null
}

output "data_bucket_name" {
  description = "Bucket de datos de referencia (solo escenario público). Se carga desde seeds/risk y seeds/pricing."
  value       = var.journey_data_enabled ? aws_s3_bucket.data[0].id : null
}

output "queue_url" {
  description = "URL de la cola quotation-issued (solo escenario público)."
  value       = var.journey_data_enabled ? aws_sqs_queue.quotation_issued[0].url : null
}
