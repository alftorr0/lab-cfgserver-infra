# Changelog

Formato: [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/). Versiones: [SemVer](https://semver.org/spec/v2.0.0.html).

## [Sin publicar]

### Eliminado

- 06/12/2026: escenario `priv` (ADR-024 del laboratorio): `priv.tfvars`, el secreto `cfgserver/priv/git-token`, las variables `private_repo`, `git_username` y `journey_data_enabled`, el namespace `cfgserver-priv` y la opción `priv` de `deploy.yml` y de los scripts. `scenario` solo admite `pub` y se conserva para no cambiar nombres ni llaves de estado.

### Agregado

- 01/12/2026: capas 00-bootstrap a 04-services, módulo ecs-service, escenarios pub y priv, datos de ejemplo y scripts de validación, plan, aplicación y carga de datos (T05). Solo validado en local; nada aplicado en AWS.
- 02/12/2026: `renovate.json` para el provider de AWS, el plugin de tflint y las imágenes de validación; `wait_for_steady_state` en el módulo ecs-service, para que el apply falle si el circuit breaker revierte.
- 05/12/2026: workflow `validate.yml`, que llama a `terraform-validate` v1.0.0 de lab-cfgserver-workflows en cada PR hacia develop y main.
- 05/12/2026: workflow `deploy.yml`, que llama a `terraform-deploy` v1.2.0 para las capas 02 a 04 al integrar en develop o a mano. Se salta mientras no existan las variables `AWS_ROLE_TF_PLAN`, `AWS_ROLE_TF_APPLY` y `AWS_ROLE_SEED` (antes de H1).

### Cambiado

- 06/12/2026: `renovate.json` hereda la configuración común de `lab-cfgserver-workflows` (`renovate/default.json`, R17). Aquí solo queda el grupo de herramientas de validación.
- 06/12/2026: `validate.yml` usa `terraform-validate` v1.6.1, en la que tflint descarga su plugin con el `GITHUB_TOKEN` del job y ya no falla por el límite de la API de GitHub.
- 05/12/2026: rol OIDC `ghseed` en 01-platform para que el job `seed` de `terraform-deploy` cargue los datos de ejemplo después de 03-data; antes se cargaban desde tu máquina. Solo escribe ítems en la tabla de productos y archivos en `risk/` y `pricing/` del bucket de datos.

- 02/12/2026: imágenes de tflint (v0.66.0) y trivy (0.77.0) fijadas por digest en `scripts/validar.ps1`.
