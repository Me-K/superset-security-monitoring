param(
  [string]$IndexPattern = "superset-mitre-car-*",
  [string]$OutputDir = "dataset/transformed",
  [string]$AnnotationDir = "dataset/annotations",
  [int]$MaxDocs = 10000,
  [string]$TestRunId = "",
  [string]$ElasticUser = "elastic",
  [Parameter(Mandatory = $true)][string]$ElasticPassword
)

$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $true

$projectRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$outDir = Join-Path $projectRoot $OutputDir
$annDir = Join-Path $projectRoot $AnnotationDir
New-Item -ItemType Directory -Path $outDir -Force | Out-Null
New-Item -ItemType Directory -Path $annDir -Force | Out-Null

$query = @{ match_all = @{} }
if (-not [string]::IsNullOrWhiteSpace($TestRunId)) {
  $query = @{
    term = @{
      "mitre_car.test_run_id" = $TestRunId
    }
  }
}

$searchBody = @{
  size = [Math]::Min($MaxDocs, 10000)
  sort = @(
    @{ "@timestamp" = @{ order = "asc" } }
  )
  query = $query
}

$elasticToken = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("${ElasticUser}:${ElasticPassword}"))
$elasticHeaders = @{
  Authorization = "Basic $elasticToken"
}

$response = Invoke-RestMethod `
  -Method Post `
  -Uri "http://localhost:9200/$IndexPattern/_search" `
  -Headers $elasticHeaders `
  -Body ($searchBody | ConvertTo-Json -Depth 20) `
  -ContentType "application/json"

$hits = @($response.hits.hits)
if ($hits.Count -eq 0) {
  Write-Warning "Aucun document trouve dans $IndexPattern"
  exit 0
}

$documents = $hits | ForEach-Object { $_._source }

$jsonPath = Join-Path $outDir "superset_mitre_car_dataset.json"
$ndjsonPath = Join-Path $outDir "superset_mitre_car_dataset.ndjson"

$documents | ConvertTo-Json -Depth 25 | Set-Content -Path $jsonPath -Encoding utf8
$documents | ForEach-Object { $_ | ConvertTo-Json -Depth 25 -Compress } | Set-Content -Path $ndjsonPath -Encoding utf8

$normalDocs = @($documents | Where-Object { $_.labels -and $_.labels.ground_truth -eq "normal" })
$attackDocs = @($documents | Where-Object { $_.labels -and $_.labels.ground_truth -eq "attack" })

$normalPath = Join-Path $outDir "superset_mitre_car_normal.ndjson"
$attackPath = Join-Path $outDir "superset_mitre_car_attack.ndjson"

$normalDocs | ForEach-Object { $_ | ConvertTo-Json -Depth 25 -Compress } | Set-Content -Path $normalPath -Encoding utf8
$attackDocs | ForEach-Object { $_ | ConvertTo-Json -Depth 25 -Compress } | Set-Content -Path $attackPath -Encoding utf8

$annotations = $documents | Where-Object { $_.mitre_car -and $_.mitre_car.attack_id } | ForEach-Object {
  [PSCustomObject]@{
    timestamp = $_.'@timestamp'
    source_ip = if ($_.source) { $_.source.ip } else { $null }
    method = if ($_.http -and $_.http.request) { $_.http.request.method } else { $null }
    path = if ($_.url) { $_.url.path } else { $null }
    status_code = if ($_.http -and $_.http.response) { $_.http.response.status_code } else { $null }
    scenario_id = $_.mitre_car.scenario_id
    attack_id = $_.mitre_car.attack_id
    technique_id = $_.mitre_car.technique_id
    test_run_id = $_.mitre_car.test_run_id
    ground_truth = if ($_.labels) { $_.labels.ground_truth } else { $null }
  }
}

$annotationCsvPath = Join-Path $annDir "superset_attack_annotations.csv"
$annotationJsonPath = Join-Path $annDir "superset_attack_annotations.json"

$annotations | Export-Csv -Path $annotationCsvPath -NoTypeInformation -Encoding UTF8
$annotations | ConvertTo-Json -Depth 10 | Set-Content -Path $annotationJsonPath -Encoding utf8

$manifest = [PSCustomObject]@{
  exported_at = (Get-Date).ToString("o")
  index_pattern = $IndexPattern
  test_run_id = if ([string]::IsNullOrWhiteSpace($TestRunId)) { $null } else { $TestRunId }
  total_documents = $documents.Count
  normal_documents = $normalDocs.Count
  attack_documents = $attackDocs.Count
  annotation_rows = @($annotations).Count
}

$manifest | ConvertTo-Json -Depth 5 | Set-Content -Path (Join-Path $outDir "dataset_manifest.json") -Encoding utf8

Write-Host "Export termine."
Write-Host "Total: $($documents.Count) | normal: $($normalDocs.Count) | attack: $($attackDocs.Count)"
Write-Host "Fichiers:"
Write-Host "- $jsonPath"
Write-Host "- $ndjsonPath"
Write-Host "- $normalPath"
Write-Host "- $attackPath"
Write-Host "- $annotationCsvPath"
Write-Host "- $annotationJsonPath"
