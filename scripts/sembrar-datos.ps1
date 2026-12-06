<#
.SYNOPSIS
  Carga los datos de ejemplo de seeds/ en la tabla de productos y en el bucket de datos.
.DESCRIPTION
  Se ejecuta después de aplicar 03-data (T17). Lo corre el job seed de
  terraform-deploy con el rol ghseed, que solo puede escribir estos datos: el rol
  de apply no escribe datos. Los valores son ficticios.
.EXAMPLE
  ./scripts/sembrar-datos.ps1 -Scenario pub
#>
param(
    [Parameter(Mandatory)][ValidateSet('pub', 'priv')][string]$Scenario
)
$ErrorActionPreference = 'Stop'
$seeds = Join-Path (Split-Path -Parent $PSScriptRoot) 'seeds'
$table = "cfgserver-dynam-table-products-$Scenario-sbx-01"

foreach ($p in (Get-Content -Raw "$seeds/products.json" | ConvertFrom-Json)) {
    # Formato de DynamoDB: cada atributo declara su tipo (S = texto, L = lista).
    $item = @{
        code      = @{ S = $p.code }
        name      = @{ S = $p.name }
        currency  = @{ S = $p.currency }
        coverages = @{ L = @($p.coverages | ForEach-Object { @{ S = $_ } }) }
    } | ConvertTo-Json -Depth 5 -Compress
    $tmp = New-TemporaryFile
    Set-Content -Path $tmp -Value $item -Encoding utf8NoBOM
    aws dynamodb put-item --table-name $table --item "file://$tmp"
    Remove-Item $tmp
    if ($LASTEXITCODE -ne 0) { throw "No se pudo cargar $($p.code)." }
    Write-Host "Producto $($p.code) cargado en $table"
}

if ($Scenario -eq 'pub') {
    $bucket = "cfgserver-s3-buckt-data-$Scenario-sbx-01"
    aws s3 cp "$seeds/risk" "s3://$bucket/risk/" --recursive
    aws s3 cp "$seeds/pricing" "s3://$bucket/pricing/" --recursive
    if ($LASTEXITCODE -ne 0) { throw 'No se pudieron subir los archivos de referencia.' }
}
