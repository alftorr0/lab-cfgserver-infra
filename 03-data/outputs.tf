output "products_table_name" {
  description = "Tabla de productos. scripts/sembrar-datos.ps1 la carga desde seeds/products.json."
  value       = aws_dynamodb_table.products.name
}

output "quotations_table_name" {
  description = "Tabla de cotizaciones."
  value       = aws_dynamodb_table.quotations.name
}

output "data_bucket_name" {
  description = "Bucket de datos de referencia. Se carga desde seeds/risk y seeds/pricing."
  value       = aws_s3_bucket.data.id
}

output "queue_url" {
  description = "URL de la cola quotation-issued."
  value       = aws_sqs_queue.quotation_issued.url
}
