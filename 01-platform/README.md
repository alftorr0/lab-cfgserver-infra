# 01-platform

Base compartida: cinco repos de ECR, cluster de ECS, namespaces `cfgserver-pub` y `cfgserver-priv`, log groups, tres security groups, execution role, permissions boundary de los task roles, proveedor OIDC de GitHub y los roles `ghecrpush`, `ghtfplan`, `ghtfapply` y `ghseed`.

**Depende de:** 00-bootstrap. **Se aplica:** desde tu máquina con `scripts/plan.ps1 -Layer 01-platform` y `TF_VAR_admin_cidr`, porque crea los roles que el pipeline usa. Los recursos IAM de esta capa viven en `/cfgserver-platform/` y `/cfgserver-cicd/`, fuera del alcance del rol de apply.
