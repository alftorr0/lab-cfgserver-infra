# Valores de 01-platform. admin_cidr no está aquí: el repo es público y es tu IP.
# Pásalo al ejecutar: $env:TF_VAR_admin_cidr = "<tu IP>/32"
github_owner     = "alftorr0"
infra_repository = "lab-cfgserver-infra"

# Componente => repo de código. Cada uno tiene un repo de ECR y un log group.
code_repositories = {
  "config-server"     = "lab-cfgserver-config-server"
  "quotation-service" = "lab-cfgserver-quotation-service"
  "product-service"   = "lab-cfgserver-product-service"
  "risk-service"      = "lab-cfgserver-risk-service"
  "pricing-service"   = "lab-cfgserver-pricing-service"
}

# develop publica la imagen con tag = SHA; main le agrega vX.Y.Z (std-git-repo-structure R18).
image_push_branches = ["develop", "main"]

# Environment de GitHub con revisores obligatorios del que depende el rol de apply (R15).
deploy_environment = "dev"

log_retention_days = 7
