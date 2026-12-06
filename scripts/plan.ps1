<#
.SYNOPSIS
  Genera el plan de una capa y escenario y muestra su resumen. No cambia AWS.
.DESCRIPTION
  Arma la llave del estado a partir de la capa y el escenario (std-terraform-structure
  R07 y R08), inicializa el backend y guarda el plan en plan.tfplan para que
  aplicar.ps1 ejecute exactamente lo revisado (R25). Solo después de H1.
.EXAMPLE
  ./scripts/plan.ps1 -Layer 04-services -Scenario pub
#>
param(
    [Parameter(Mandatory)][ValidateSet('01-platform', '02-config-server', '03-data', '04-services')][string]$Layer,
    [ValidateSet('pub', 'priv')][string]$Scenario
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$dir = Join-Path $root $Layer
$env_ = Join-Path $root 'environments'

if ($Layer -eq '01-platform') {
    if ($Scenario) { throw '01-platform es compartida: no lleva escenario.' }
    if (-not $env:TF_VAR_admin_cidr) { throw 'Define $env:TF_VAR_admin_cidr con tu IP pública /32.' }
    $key = '01-platform/terraform.tfstate'
    $varFiles = @("-var-file=$env_/lab.tfvars", "-var-file=$env_/platform.tfvars")
} else {
    if (-not $Scenario) { throw "$Layer necesita -Scenario pub o priv." }
    $key = "$Layer/$Scenario/terraform.tfstate"
    $varFiles = @("-var-file=$env_/lab.tfvars", "-var-file=$env_/$Scenario.tfvars")
}

terraform -chdir="$dir" init -input=false -reconfigure "-backend-config=$env_/lab.tfbackend" "-backend-config=key=$key"
if ($LASTEXITCODE -ne 0) { throw 'init falló.' }
terraform -chdir="$dir" plan -input=false -out=plan.tfplan @varFiles
if ($LASTEXITCODE -ne 0) { throw 'plan falló.' }
terraform -chdir="$dir" show -no-color plan.tfplan | Select-String -Pattern '^\s+# |Plan:'
