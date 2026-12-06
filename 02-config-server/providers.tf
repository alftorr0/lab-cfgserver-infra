# -----------------------------------------------------------------------------
# Resumen: configura el provider de AWS y las tags comunes de la capa.
# Propósito: que todo recurso lleve las tags de D13 sin repetirlas; Name y
#            context se ponen en cada recurso porque cambian por recurso.
# Referencias: std-terraform-structure R16, README del laboratorio, sección 6.3.
# -----------------------------------------------------------------------------
provider "aws" {
  region = var.region

  default_tags {
    tags = {
      env         = "sbx"
      provisioner = "terraform"
      assetid     = "cfgserver"
      owner       = "alfonso"
      createdby   = "alfonso"
      expdate     = var.expiration_date
    }
  }
}
