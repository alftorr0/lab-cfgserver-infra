<#
.SYNOPSIS
  Aplica el plan.tfplan revisado de una capa. Nunca sin plan ni con -auto-approve.
.DESCRIPTION
  Terraform pide confirmación al aplicar un archivo de plan solo si cambió el estado;
  por eso este script la pide siempre antes de ejecutar (std-terraform-structure R25).
.EXAMPLE
  ./scripts/aplicar.ps1 -Layer 04-services
#>
param(
    [Parameter(Mandatory)][ValidateSet('01-platform', '02-config-server', '03-data', '04-services')][string]$Layer
)
$ErrorActionPreference = 'Stop'
$dir = Join-Path (Split-Path -Parent $PSScriptRoot) $Layer
$plan = Join-Path $dir 'plan.tfplan'
if (-not (Test-Path $plan)) { throw "No hay plan revisado en $Layer. Ejecuta primero plan.ps1." }

terraform -chdir="$dir" show -no-color plan.tfplan | Select-String -Pattern 'Plan:'
$answer = Read-Host "Escribe 'aplicar' para ejecutar este plan en $Layer"
if ($answer -ne 'aplicar') { Write-Host 'Cancelado.'; exit 1 }

terraform -chdir="$dir" apply -input=false plan.tfplan
if ($LASTEXITCODE -ne 0) { throw 'apply falló.' }
Remove-Item $plan
