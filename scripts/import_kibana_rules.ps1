param(
  [string]$RulesFile = "elastic/kql/rules_catalog.json",
  [string]$IndexPattern = "superset-mitre-car-*",
  [string]$Interval = "5m",
  [string]$From = "now-10m",
  [int]$MaxSignals = 1000,
  [string]$KibanaUser = "elastic",
  [Parameter(Mandatory = $true)][string]$KibanaPassword
)

$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $true

$projectRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$rulesPath = Join-Path $projectRoot $RulesFile

if (-not (Test-Path $rulesPath)) {
  throw "Fichier introuvable: $rulesPath"
}

$rules = Get-Content -Raw $rulesPath | ConvertFrom-Json
$kibanaToken = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("${KibanaUser}:${KibanaPassword}"))
$headers = @{
  "kbn-xsrf" = "1"
  "Authorization" = "Basic $kibanaToken"
}

function Invoke-KibanaJson {
  param(
    [Parameter(Mandatory = $true)][string]$Method,
    [Parameter(Mandatory = $true)][string]$Uri,
    [Parameter(Mandatory = $true)]$BodyObject
  )
  $body = $BodyObject | ConvertTo-Json -Depth 30
  Invoke-RestMethod -Method $Method -Uri $Uri -Headers $headers -ContentType "application/json" -Body $body
}

foreach ($rule in $rules) {
  $severity = ($rule.severity | ForEach-Object { $_.ToLowerInvariant() })
  if ($severity -notin @("low", "medium", "high", "critical")) {
    $severity = "medium"
  }

  $riskScore = switch ($severity) {
    "low" { 21 }
    "medium" { 47 }
    "high" { 73 }
    "critical" { 99 }
    default { 47 }
  }

  $payload = @{
    name = $rule.name
    rule_id = $rule.rule_id
    description = "Imported from rules_catalog.json | scenario=$($rule.scenario_id) | technique=$($rule.mitre_attack_technique)"
    risk_score = $riskScore
    severity = $severity
    type = "query"
    query = $rule.kql
    language = "kuery"
    index = @($IndexPattern)
    from = $From
    interval = $Interval
    max_signals = $MaxSignals
    enabled = $true
    tags = @(
      "superset",
      "project-security",
      "scenario:$($rule.scenario_id)",
      "technique:$($rule.mitre_attack_technique)"
    )
    false_positives = @()
    references = @()
    actions = @()
    threat = @()
  }

  try {
    $created = Invoke-KibanaJson -Method "Post" -Uri "http://localhost:5601/api/detection_engine/rules" -BodyObject $payload
    Write-Host "[CREATED] $($created.rule_id)"
  } catch {
    if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 409) {
      $updated = Invoke-KibanaJson -Method "Put" -Uri "http://localhost:5601/api/detection_engine/rules" -BodyObject $payload
      Write-Host "[UPDATED] $($updated.rule_id)"
    } else {
      throw
    }
  }
}

$allRules = Invoke-RestMethod -Method Get -Uri "http://localhost:5601/api/detection_engine/rules/_find?per_page=200&page=1" -Headers $headers
Write-Host "Rules totales dans Kibana: $($allRules.total)"
