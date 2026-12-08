param(
  [string]$ServiceName = "superset",
  [int]$Limit = 200,
  [string]$OutputFile = "dataset/transformed/jaeger_traces.json"
)

$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $true

$projectRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$outPath = Join-Path $projectRoot $OutputFile
$outDir = Split-Path -Path $outPath -Parent
New-Item -ItemType Directory -Path $outDir -Force | Out-Null

$servicesResponse = Invoke-RestMethod -Method Get -Uri "http://localhost:16686/api/services"
$services = @($servicesResponse.data)

if ($services -notcontains $ServiceName) {
  Write-Warning "Service '$ServiceName' absent de Jaeger. Services disponibles: $($services -join ', ')"
}

$traceUri = "http://localhost:16686/api/traces?service=$ServiceName&limit=$Limit"
$tracesResponse = Invoke-RestMethod -Method Get -Uri $traceUri

$tracesResponse | ConvertTo-Json -Depth 40 | Set-Content -Path $outPath

Write-Host "Traces exportées: $outPath"
