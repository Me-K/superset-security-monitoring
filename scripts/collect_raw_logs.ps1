param(
  [string]$OutputDir = "dataset/raw"
)

$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $false

$projectRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$targetDir = Join-Path $projectRoot $OutputDir
New-Item -ItemType Directory -Path $targetDir -Force | Out-Null

$files = @(
  @{ Service = "proxy"; Source = "/var/log/nginx/superset_access.json"; Dest = "nginx_access.json" },
  @{ Service = "proxy"; Source = "/var/log/nginx/superset_error.log"; Dest = "nginx_error.log" },
  @{ Service = "superset"; Source = "/var/log/superset/access.log"; Dest = "superset_access.log" },
  @{ Service = "superset"; Source = "/var/log/superset/error.log"; Dest = "superset_error.log" },
  @{ Service = "superset"; Source = "/var/log/superset/app.log"; Dest = "superset_app.log" }
)

Push-Location $projectRoot
try {
  foreach ($file in $files) {
    $destination = Join-Path $targetDir $file.Dest
    $source = "$($file.Service):$($file.Source)"
    docker compose cp $source $destination
    if ($LASTEXITCODE -ne 0) {
      Write-Warning "Impossible de copier $source"
    }
  }
} finally {
  Pop-Location
}
