# 00-bootstrap

Crea el bucket S3 del estado de Terraform (`cfgserver-tfstate-<cuenta>`): versionado, SSE-S3, sin acceso público, sin ACL, solo TLS y con `prevent_destroy`.

**Depende de:** nada. **Se aplica:** una vez, desde tu máquina, en dos pasos (std-terraform-structure R09): primero con estado local; después renombras `backend.tf.example` a `backend.tf` y migras con `terraform init -migrate-state`.
