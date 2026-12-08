$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    if (-not (Test-Path -LiteralPath '.env')) {
        $keys = @(
            'POSTGRES_PASSWORD', 'SUPERSET_SECRET_KEY', 'SUPERSET_ADMIN_PASSWORD',
            'ELASTIC_PASSWORD', 'KIBANA_SYSTEM_PASSWORD', 'KIBANA_ENCRYPTION_KEY'
        )
        $random = [System.Security.Cryptography.RandomNumberGenerator]::Create()
        try {
            $settings = foreach ($key in $keys) {
                $bytes = New-Object byte[] 32
                $random.GetBytes($bytes)
                $value = [BitConverter]::ToString($bytes).Replace('-', '').ToLowerInvariant()
                "$key=$value"
            }
            $settings | Set-Content -LiteralPath '.env' -Encoding ascii
        } finally {
            $random.Dispose()
        }
    }

    $settings = ConvertFrom-StringData -StringData (Get-Content -Raw -LiteralPath '.env')
    docker compose up -d --wait elasticsearch
    if ($LASTEXITCODE -ne 0) { throw 'Elasticsearch failed to start.' }

    $elasticPassword = $env:ELASTIC_PASSWORD
    if (-not $elasticPassword) { $elasticPassword = $settings.ELASTIC_PASSWORD }
    $kibanaPassword = $env:KIBANA_SYSTEM_PASSWORD
    if (-not $kibanaPassword) { $kibanaPassword = $settings.KIBANA_SYSTEM_PASSWORD }
    $basic = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("elastic:${elasticPassword}"))
    $body = @{ password = $kibanaPassword } | ConvertTo-Json -Compress
    Invoke-RestMethod -Uri 'http://127.0.0.1:9200/_security/user/kibana_system/_password' `
        -Method Post -Headers @{ Authorization = "Basic $basic" } `
        -ContentType 'application/json' -Body $body | Out-Null

    docker compose up -d --build
    if ($LASTEXITCODE -ne 0) { throw 'The monitoring lab failed to start.' }
} finally {
    Pop-Location
}
