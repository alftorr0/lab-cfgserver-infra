# Escenario A: repo de propiedades público. Comparar con priv.tfvars muestra toda la
# diferencia entre escenarios (std-terraform-structure R13).
scenario           = "pub"
availability_zones = ["us-east-1a", "us-east-1b"]
spring_profile     = "dev"

# 02-config-server
properties_repo_url         = "https://github.com/alftorr0/lab-cfgserver-properties-pub.git"
private_repo                = false
config_server_desired_count = 1
# TODO(alfonso): reemplazar por el SHA que publique el primer image-build (T16).
config_server_image_tag = "pending-t16"

# 03-data
journey_data_enabled = true

# 04-services. El tag de cada servicio es su versión: cambiarlo es desplegar (D6).
# TODO(alfonso): reemplazar los tags por los SHA que publique el primer image-build (T16).
services = {
  "quotation-service" = { image_tag = "pending-t16" }
  "product-service"   = { image_tag = "pending-t16" }
  "risk-service"      = { image_tag = "pending-t16" }
  "pricing-service"   = { image_tag = "pending-t16" }
}
