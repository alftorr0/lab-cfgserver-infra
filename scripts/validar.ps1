<#
.SYNOPSIS
  Valida todas las capas y el módulo sin tocar AWS: fmt, init sin backend, validate,
  tflint y trivy config.
.DESCRIPTION
  Es la verificación de T05 y la misma que corre terraform-validate en cada PR.
  tflint y trivy corren desde su imagen oficial (D17); Docker Desktop debe estar activo.
  Referencias: std-terraform-structure, sección 6.
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$targets = '00-bootstrap', '01-platform', '02-config-server', '03-data', '04-services', 'modules/ecs-service'

# Imágenes fijadas por versión y digest (D17): el digest garantiza que se corre
# exactamente el contenido revisado. Renovate las actualiza con un PR (renovate.json).
$tflintImage = 'ghcr.io/terraform-linters/tflint:v0.66.0@sha256:65b9944a9274c4989492c1d79998c2801664bf8a55fddb4bd3a9e6d73a006ddc'
$trivyImage = 'aquasec/trivy:0.77.0@sha256:6c905f47039ccead7e05e9c452b9a880e02d5a410d7eb6b70fa71fd9f7f54a36'

terraform -chdir="$root" fmt -check -recursive
if ($LASTEXITCODE -ne 0) { throw 'terraform fmt encontró archivos sin formato.' }

foreach ($t in $targets) {
    Write-Host "== $t"
    terraform -chdir="$root/$t" init -backend=false -input=false | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "init falló en $t" }
    terraform -chdir="$root/$t" validate
    if ($LASTEXITCODE -ne 0) { throw "validate falló en $t" }
}

docker run --rm -v "${root}:/data" -w /data --entrypoint sh $tflintImage -c 'tflint --init && tflint --recursive --config /data/.tflint.hcl'
if ($LASTEXITCODE -ne 0) { throw 'tflint encontró problemas.' }

# Falla con CRITICAL y muestra HIGH como advertencia (std-github-actions, S04).
docker run --rm -v "${root}:/data" $trivyImage config --exit-code 1 --severity CRITICAL /data
if ($LASTEXITCODE -ne 0) { throw 'trivy config encontró hallazgos CRITICAL.' }
docker run --rm -v "${root}:/data" $trivyImage config --severity HIGH /data

Write-Host 'Validación completa sin errores.'
