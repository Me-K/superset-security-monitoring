param(
  [string]$ServiceName = "superset",
  [ValidateRange(1, 10000)][int]$Limit = 200,
  [ValidateRange(1, 1440)][int]$LookbackMinutes = 60,
  [string]$OutputFile = "dataset/transformed/jaeger_traces.json"
)

$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $true

$projectRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$outPath = Join-Path $projectRoot $OutputFile
$outDir = Split-Path -Path $outPath -Parent
New-Item -ItemType Directory -Path $outDir -Force | Out-Null

$baseUrl = 'http://127.0.0.1:16686'
$servicesResponse = Invoke-RestMethod -Method Get -Uri "$baseUrl/api/v3/services" -TimeoutSec 10
$services = @($servicesResponse.services)

if ($services -notcontains $ServiceName) {
  Write-Warning "Service '$ServiceName' absent de Jaeger. Services disponibles: $($services -join ', ')"
}

$end = [DateTime]::UtcNow
$start = $end.AddMinutes(-$LookbackMinutes)
$query = @(
  "query.serviceName=$([Uri]::EscapeDataString($ServiceName))"
  "query.startTimeMin=$($start.ToString('o'))"
  "query.startTimeMax=$($end.ToString('o'))"
  "query.searchDepth=$Limit"
) -join '&'
$response = Invoke-WebRequest -Method Get -Uri "$baseUrl/api/v3/traces?$query" -UseBasicParsing -TimeoutSec 30
$resourceSpans = @(
  foreach ($line in ($response.Content -split '\r?\n')) {
    if ([string]::IsNullOrWhiteSpace($line)) { continue }
    $chunk = ConvertFrom-Json -InputObject $line
    if ($chunk.error) { throw "Jaeger trace export failed: $($chunk.error.message)" }
    if ($chunk.result.resourceSpans) { $chunk.result.resourceSpans }
  }
)

[IO.File]::WriteAllText($outPath, (ConvertTo-Json -InputObject @{ resourceSpans = $resourceSpans } -Depth 75))

Write-Host "Trace resources exported: $($resourceSpans.Count) ($outPath)"
