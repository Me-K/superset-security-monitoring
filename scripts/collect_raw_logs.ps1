param(
  [string]$OutputDir = "dataset/raw"
)

$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $false

$projectRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$targetDir = Join-Path $projectRoot $OutputDir
New-Item -ItemType Directory -Path $targetDir -Force | Out-Null

$files = @(
  @{ Container = "superset-proxy"; Source = "/var/log/nginx/superset_access.json"; Dest = "nginx_access.json" },
  @{ Container = "superset-proxy"; Source = "/var/log/nginx/superset_error.log"; Dest = "nginx_error.log" },
  @{ Container = "superset-app"; Source = "/var/log/superset/access.log"; Dest = "superset_access.log" },
  @{ Container = "superset-app"; Source = "/var/log/superset/error.log"; Dest = "superset_error.log" },
  @{ Container = "superset-app"; Source = "/var/log/superset/app.log"; Dest = "superset_app.log" }
)

foreach ($file in $files) {
  $destination = Join-Path $targetDir $file.Dest
  $source = "$($file.Container):$($file.Source)"
  $cmd = "docker cp `"$source`" `"$destination`""
  cmd /c "$cmd >nul 2>nul"
  if ($LASTEXITCODE -eq 0) {
    Write-Host "[OK] Copie: $destination"
  } else {
    Write-Warning "Impossible de copier $($file.Container):$($file.Source)"
    $global:LASTEXITCODE = 0
  }
}
