# lab-cfgserver-infra

**Repo público con valores ficticios.** Es parte de un laboratorio personal; no contiene secretos ni datos reales.

## Qué es y para qué sirve

Este repo describe con Terraform toda la infraestructura de AWS del laboratorio del Config Server: dónde se publican las imágenes, el cluster donde corren, el Config Server, los datos del journey de cotización y los cuatro microservicios.

Está separado del código de los servicios a propósito: un cambio de infraestructura no dispara un build, y un cambio de código no toca la infraestructura (std-git-repo-structure R03). Desplegar una versión nueva de un servicio es cambiar un número en este repo (el `image_tag`) y aplicar el plan revisado.

## Cómo está organizado

Las carpetas numeradas son **capas**: cada una agrupa recursos que cambian al mismo ritmo y tiene su propio estado de Terraform. Se aplican en orden y se destruyen en orden inverso.

| Carpeta | Qué crea | Quién la aplica | Cambia |
|---|---|---|---|
| `00-bootstrap/` | El bucket S3 del estado de Terraform | Tú, desde tu máquina, una sola vez | Nunca |
| `01-platform/` | Repos de ECR, cluster de ECS, namespaces de Service Connect, log groups, security groups, execution role, permissions boundary, proveedor OIDC de GitHub y los cuatro roles del pipeline | Tú, desde tu máquina: crea los roles que el pipeline necesita | Casi nunca |
| `02-config-server/` | El Config Server del escenario y los parámetros de plataforma PS-01 a PS-04; en `priv`, el secreto vacío del token | `terraform-deploy` (desde T17) | Versión nueva del Config Server |
| `03-data/` | Tablas de DynamoDB, bucket de datos, cola SQS y PS-05 | `terraform-deploy` | Rara vez: guardan datos |
| `04-services/` | Los microservicios del escenario, cada uno con su task role | `terraform-deploy` | Cada versión nueva de un servicio |
| `modules/ecs-service/` | Un servicio de ECS completo: task role, task definition y service | Lo usan 02 y 04 | Con el estándar |
| `environments/` | `lab.tfbackend` (bucket del estado), `lab.tfvars` (comunes), `platform.tfvars` (capa 01) y `pub.tfvars` / `priv.tfvars` (escenarios) | | Toda diferencia entre escenarios está aquí |
| `seeds/` | Datos de ejemplo: catálogo de productos, lista restrictiva y tabla de factores | `scripts/sembrar-datos.ps1` | Con los experimentos |
| `scripts/` | `validar.ps1`, `plan.ps1`, `aplicar.ps1` y `sembrar-datos.ps1` | | |

## Cómo se valida

Sin credenciales de AWS y sin tocar nada. Necesitas Terraform 1.14 y Docker Desktop activo (tflint y trivy corren desde su imagen oficial):

```powershell
./scripts/validar.ps1
```

Ejecuta `terraform fmt -check`, `terraform init -backend=false`, `terraform validate`, `tflint` y `trivy config` (falla con hallazgos CRITICAL).

## Configuración

| Valor | Dónde vive | Por qué ahí |
|---|---|---|
| Región y fecha de caducidad (`expdate`) | `environments/lab.tfvars` | Igual para todas las capas |
| Repos de GitHub, ramas que publican imágenes, environment del apply | `environments/platform.tfvars` | Acotan las trust policies de OIDC |
| Tu IP para llamar al punto de entrada | Variable de entorno `TF_VAR_admin_cidr` | El repo es público: no se versiona |
| Escenario, repo de propiedades, servicios y tags de imagen | `environments/pub.tfvars` y `priv.tfvars` | Comparar los dos archivos muestra toda la diferencia |
| Bucket del estado | `environments/lab.tfbackend` | El bloque `backend` no admite variables |
| Token del repo privado | Secrets Manager, cargado por ti con la CLI | Ningún secreto pasa por Terraform: quedaría en el estado |

Las tags comunes (`env`, `provisioner`, `assetid`, `owner`, `createdby`, `expdate`) llegan por `default_tags`; `Name` y `context` van en cada recurso.

## Cómo se despliega

Nada se aplica sin plan revisado y sin confirmación (std-terraform-structure R25).

1. **00-bootstrap**, una vez, desde tu máquina: `terraform init` y `terraform apply` con estado local; luego renombra `backend.tf.example` a `backend.tf` y ejecuta `terraform init -migrate-state` (ver el archivo).
2. **01-platform**, desde tu máquina: `$env:TF_VAR_admin_cidr = "<tu IP>/32"`, `./scripts/plan.ps1 -Layer 01-platform`, revisas el resumen y `./scripts/aplicar.ps1 -Layer 01-platform`. Con los ARN que imprime `github_role_arns`, crea en este repo las variables `AWS_ROLE_TF_PLAN`, `AWS_ROLE_TF_APPLY` y `AWS_ROLE_SEED` (no son secretos). Hasta entonces, `deploy.yml` se salta solo. El environment `dev` debe existir antes, con tu usuario como revisor obligatorio y solo la rama `develop` habilitada.
3. Primer `image-build` de los cinco repos de código (T16) y reemplazo de `pending-t16` por los SHA en `pub.tfvars`.
4. **02, 03 y 04**, por el pipeline: el merge en `develop` dispara `terraform-deploy`; el job `plan` usa el rol de solo lectura y el job `apply` espera tu aprobación en el environment `dev`. La capa 03 se lanza a mano (`workflow_dispatch` de `deploy.yml`, con la casilla de datos marcada) porque su código ya está en `develop`; después del `apply`, el job `seed` corre `scripts/sembrar-datos.ps1 -Scenario pub` con el rol `ghseed`.

Escenario B: lo mismo con `priv`. `02-config-server` arranca con `config_server_desired_count = 0`; cargas el token con `aws secretsmanager put-secret-value` y subes a 1.

### Los cuatro roles del pipeline

| Rol | Quién lo asume | Qué puede hacer |
|---|---|---|
| `ghecrpush` | `image-build` e `image-promote`, desde `develop` y `main` de los cinco repos de código | Publicar imágenes y agregar tags en los cinco repos de ECR |
| `ghtfplan` | `terraform-deploy`, job `plan`, desde `develop` de este repo | Leer los recursos del laboratorio y el estado; escribir solo el archivo de bloqueo |
| `ghtfapply` | `terraform-deploy`, job `apply`, solo desde el environment `dev` | Crear y cambiar recursos de las capas 02 a 04. Crea task roles solo con el permissions boundary obligatorio, y no puede tocar los roles de esta capa ni quitar el boundary |
| `ghseed` | `terraform-deploy`, job `seed`, solo desde el environment `dev` | Cargar los datos de ejemplo: `dynamodb:PutItem` en la tabla de productos y `s3:PutObject` en `risk/` y `pricing/` del bucket de datos. Separado de `ghtfapply` para que el rol que cambia infraestructura no escriba datos |

## Glosario

| Término | Qué es | En este repo | Desde Python |
|---|---|---|---|
| Capa | Carpeta con su propio estado y ritmo de cambio | `04-services` | Un módulo con una sola responsabilidad |
| Estado | Archivo donde Terraform anota qué creó | `04-services/pub/terraform.tfstate` en S3 | Un `pickle` con la foto de lo que existe |
| Escenario | Variante del laboratorio con su propio estado | `pub` y `priv` | El mismo script con otro archivo de configuración |
| Data source | Consulta de solo lectura a algo que ya existe | `data "aws_ecs_cluster" "main"` | Un `get()` a una API |
| Permissions boundary | Techo de permisos de un rol: aunque su política diga más, no puede salir de él | `cfgserver-iam-polic-taskboundary-sbx-01` | Un decorador que filtra lo que la función puede hacer |
| OIDC | GitHub entrega un token temporal que AWS cambia por credenciales de un rol | Los cuatro roles `gh*` | Un login que vence solo |
| `image_tag` | La versión de la imagen que corre un servicio | `pending-t16` hasta el primer build | El número de versión en `requirements.txt` |
| Task role y execution role | El primero lo usa el código; el segundo, ECS para arrancar la task | Uno por servicio; uno compartido | Credenciales de la aplicación frente a las del instalador |

## Cómo se contribuye

Ramas `feature/*` desde `develop`, PR hacia `develop` con squash, y de `develop` a `main` con merge commit (std-git-repo-structure). Cada PR pasa `terraform-validate`. Mensajes con Conventional Commits, por ejemplo `feat(04-services): desplegar quotation-service <sha>`.

## Responsables

Alfonso Torres (`alftorr0`).

## Enlaces

- Laboratorio y decisiones: README de `poc-config-server-ecs` (secciones 5, 6.2 y 6.3).
- Estándares: `std-terraform-structure`, `std-github-actions`, `std-git-repo-structure`.
- Diagrama del pipeline: `docs/architecture/pipeline-lab.drawio` del laboratorio.
