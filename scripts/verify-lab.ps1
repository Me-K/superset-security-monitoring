param([int]$TimeoutSeconds = 120)

$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot '..'
$settings = ConvertFrom-StringData -StringData (Get-Content -Raw -LiteralPath (Join-Path $root '.env'))
$password = $env:ELASTIC_PASSWORD
if (-not $password) { $password = $settings.ELASTIC_PASSWORD }
$basic = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("elastic:${password}"))
$headers = @{ Authorization = "Basic $basic" }
$id = [Guid]::NewGuid().ToString('N')
$cases = @(
    @{ Query = "verification=$id"; Truth = 'unknown'; Headers = @{}; Signal = $false },
    @{ Query = "verification=$id&name=Anne%27s"; Truth = 'normal'; Headers = @{ 'X-Traffic-Type' = 'normal' }; Signal = $true },
    @{ Query = "verification=$id&fixture=annotated"; Truth = 'attack'; Headers = @{ 'X-Traffic-Type' = 'malicious' }; Signal = $false }
)

foreach ($case in $cases) {
    Invoke-WebRequest "http://127.0.0.1:8088/health?$($case.Query)" -Headers $case.Headers -UseBasicParsing | Out-Null
}

$body = @{
    size = 10
    query = @{ bool = @{ filter = @(
        @{ term = @{ 'event.dataset' = 'superset.nginx_access' } },
        @{ terms = @{ 'url.query' = @($cases | ForEach-Object { $_.Query }) } }
    ) } }
} | ConvertTo-Json -Depth 10 -Compress

$deadline = (Get-Date).AddSeconds($TimeoutSeconds)
do {
    $documents = @()
    try {
        $result = Invoke-RestMethod 'http://127.0.0.1:9200/superset-mitre-car-*/_search' -Method Post `
            -Headers $headers -ContentType 'application/json' -Body $body -TimeoutSec 5
        $documents = @($result.hits.hits | ForEach-Object { $_._source })
        $kibana = Invoke-RestMethod 'http://127.0.0.1:5601/api/status' -Headers $headers -TimeoutSec 5
        if ($documents.Count -eq $cases.Count -and $kibana.status.overall.level -eq 'available') { break }
    } catch {
        Write-Verbose $_
    }
    Start-Sleep -Seconds 2
} while ((Get-Date) -lt $deadline)

if ($kibana.status.overall.level -ne 'available') { throw 'Kibana is not available.' }
foreach ($case in $cases) {
    $matching = @($documents | Where-Object { $_.url.query -ceq $case.Query })
    if ($matching.Count -ne 1) { throw "Expected one indexed event for $($case.Truth)." }
    $event = $matching[0]
    if ($event.labels.ground_truth -isnot [string] -or $event.labels.ground_truth -cne $case.Truth -or
        $event.url.path -cne '/health' -or $event.http.response.status_code -ne 200 -or
        [bool]$event.security.suspicious_query -ne $case.Signal) {
        throw "Unexpected normalized event for $($case.Truth)."
    }
}
Write-Output 'Superset, Nginx, Logstash, Elasticsearch and Kibana verified.'
