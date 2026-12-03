# Configuración parcial del backend: el bucket, la región y el bloqueo llegan desde
# environments/lab.tfbackend, y la llave (key) la arma scripts/plan.ps1 según la capa
# y el escenario. El bloque backend no admite variables (std-terraform-structure R08).
terraform {
  backend "s3" {}
}
