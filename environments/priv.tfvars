# Escenario B: repo de propiedades privado, solo con product-service (specs/design.md del laboratorio, sección 2.1).
scenario           = "priv"
availability_zones = ["us-east-1a", "us-east-1b"]
spring_profile     = "dev"

# 02-config-server. Arranca en 0: primero se crea el secreto vacío, cargas el token por
# CLI y recién entonces se sube a 1 (T20).
properties_repo_url         = "https://github.com/alftorr0/lab-cfgserver-properties-priv.git"
private_repo                = true
git_username                = "alftorr0"
config_server_desired_count = 0
# TODO(alfonso): reemplazar por el SHA que publique el primer image-build (T16).
config_server_image_tag = "pending-t16"

# 03-data
journey_data_enabled = false

# 04-services
# TODO(alfonso): reemplazar por el SHA que publique el primer image-build (T16).
services = {
  "product-service" = { image_tag = "pending-t16" }
}
