<#
.SYNOPSIS
  AtyaDB Sight installer for Windows (Docker Desktop).

.DESCRIPTION
  Online install:   .\install.ps1 install
  Offline install:  .\install.ps1 install -Offline atyadb-sight-bundle-6.9.0.tgz
  Make a bundle:    .\install.ps1 bundle          (run on an internet-connected machine)

  The bundle is the offline equivalent of a package repository: a tarball holding the hub's Docker
  image (docker save) plus the run files, which you copy to an air-gapped server and import with
  'install -Offline'. No internet is needed on the target.
#>
[CmdletBinding()]
param(
  [Parameter(Position = 0)][ValidateSet('install', 'bundle', 'uninstall', 'help')][string]$Command = 'help',
  [Parameter(Position = 1)][string]$BundleOut,
  [string]$Offline,
  [int]$Port = $(if ($env:ATYADB_PORT) { [int]$env:ATYADB_PORT } else { 8080 }),
  [string]$Tag = $(if ($env:ATYADB_TAG) { $env:ATYADB_TAG } else { '6.9.0' }),
  [string]$Image = $(if ($env:ATYADB_IMAGE) { $env:ATYADB_IMAGE } else { 'atyadb-sight' }),
  [string]$Name = $(if ($env:ATYADB_NAME) { $env:ATYADB_NAME } else { 'atyadb-sight' }),
  [string]$Volume = $(if ($env:ATYADB_VOLUME) { $env:ATYADB_VOLUME } else { 'atyadb-sight-data' }),
  [string]$Registry = $(if ($env:ATYADB_REGISTRY) { $env:ATYADB_REGISTRY } else { 'atyadb' })
)

$ErrorActionPreference = 'Stop'
function Say($m) { Write-Host "==> $m" -ForegroundColor Cyan }
function Die($m) { Write-Host "error: $m" -ForegroundColor Red; exit 1 }
function Ref { if ($Registry) { "$Registry/$Image`:$Tag" } else { "$Image`:$Tag" } }

function Need-Docker {
  # Prerequisite 1: Docker Desktop must be installed.
  if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Die "Docker Desktop is required but is not installed. Install it first, then re-run this installer:`n       https://docs.docker.com/desktop/install/windows-install/"
  }
  # Prerequisite 2: the Docker engine must be running (not just installed).
  & { $ErrorActionPreference = 'SilentlyContinue'; docker info 2>&1 | Out-Null }
  if ($LASTEXITCODE -ne 0) {
    Die "Docker Desktop is installed but not running. Start Docker Desktop, wait until it reports 'Running', then re-run this installer."
  }
}

function Assert-PortValid($p) {
  # Checked first, before anything is downloaded or an existing container is removed.
  if ($p -lt 1 -or $p -gt 65535) {
    Die "Port must be between 1 and 65535, but it is $p. For example:`n       .\install.ps1 install -Port 9000"
  }
}

function Assert-PortFree($p) {
  # Prerequisite 3: the host port must be free. Name the Docker container holding it (e.g. a
  # legacy 'dbpulse-hub' container from before the rename) so the fix is obvious.
  $busy = (docker ps --filter "publish=$p" --format '{{.Names}}' 2>$null | Select-Object -First 1)
  if ($busy) {
    Die "Port $p is already used by Docker container '$busy'. Either stop it (docker rm -f $busy) or pick another port:`n       .\install.ps1 install -Port <N>"
  }
  try {
    if (Get-NetTCPConnection -LocalPort $p -State Listen -ErrorAction SilentlyContinue) {
      Die "Port $p is already in use on this machine. Pick another port:`n       .\install.ps1 install -Port <N>"
    }
  }
  catch { }
}

function Show-Usage {
  @"
AtyaDB Sight installer (Windows)

Usage:
  .\install.ps1 install [-Offline FILE] [-Port N] [-Tag T] [-Registry R] [-Name N]
  .\install.ps1 bundle  [out.tgz]
  .\install.ps1 uninstall

Environment overrides: ATYADB_IMAGE, ATYADB_TAG, ATYADB_PORT, ATYADB_NAME, ATYADB_VOLUME, ATYADB_REGISTRY
"@ | Write-Host
}

function Invoke-Bundle {
  Need-Docker
  $out = if ($BundleOut) { $BundleOut } else { "atyadb-sight-bundle-$Tag.tgz" }
  $img = Ref
  docker image inspect $img *> $null
  if ($LASTEXITCODE -ne 0) { Say "Image $img not present locally; pulling it..."; docker pull $img; if ($LASTEXITCODE -ne 0) { Die "pull failed" } }
  $work = New-Item -ItemType Directory -Path (Join-Path $env:TEMP ("dbpbundle-" + [guid]::NewGuid().ToString('N')))
  Say "Saving image $img ..."
  docker save $img -o (Join-Path $work 'image.tar')
  if ($LASTEXITCODE -ne 0) { Die "docker save failed" }
  Set-Content -Path (Join-Path $work 'image.ref') -Value $img -Encoding ascii
  Copy-Item $PSCommandPath (Join-Path $work 'install.ps1') -ErrorAction SilentlyContinue
  if (Test-Path 'docker-compose.prod.yml') { Copy-Item 'docker-compose.prod.yml' $work }
  if (Test-Path 'deploy') { Copy-Item 'deploy' $work -Recurse }
  Say "Writing bundle $out ..."
  tar -C $work -czf $out .
  if ($LASTEXITCODE -ne 0) { Die "tar failed" }
  Remove-Item $work -Recurse -Force
  Say "Done. Copy $out to the air-gapped server and run:  .\install.ps1 install -Offline $out"
}

function Invoke-Install {
  Assert-PortValid $Port
  Need-Docker
  $img = Ref
  if ($Offline) {
    if (-not (Test-Path $Offline)) { Die "Bundle not found: $Offline" }
    Say "Importing image from $Offline ..."
    $work = New-Item -ItemType Directory -Path (Join-Path $env:TEMP ("dbpload-" + [guid]::NewGuid().ToString('N')))
    tar -C $work -xzf $Offline
    docker load -i (Join-Path $work 'image.tar')
    if ($LASTEXITCODE -ne 0) { Die "docker load failed" }
    $refFile = Join-Path $work 'image.ref'
    if (Test-Path $refFile) { $img = (Get-Content $refFile -Raw).Trim() }
    Remove-Item $work -Recurse -Force
  }
  else {
    Say "Pulling $img ..."
    docker pull $img
    if ($LASTEXITCODE -ne 0) { Die "pull failed" }
  }

  if ((docker ps -a --format '{{.Names}}') -contains $Name) {
    Say "Removing existing container $Name (the data volume $Volume is kept) ..."
    docker rm -f $Name *> $null
  }

  Assert-PortFree $Port

  Say "Starting the hub ..."
  docker run -d --name $Name -p "$($Port):8080" `
    -e ATYADB_AUTH=1 -e ATYADB_COOKIE_SECURE=auto `
    -v "$($Volume):/data" --restart unless-stopped $img *> $null
  if ($LASTEXITCODE -ne 0) { Die "docker run failed" }

  Say "Waiting for the hub to become healthy ..."
  foreach ($i in 1..30) {
    $h = (docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' $Name 2>$null)
    if ($h -eq 'healthy') { break }
    if ($h -eq 'none') {
      # image has no healthcheck; fall back to a quiet HTTP probe (2>$null so a
      # not-ready-yet traceback is not promoted to a fatal error under -EA Stop)
      docker exec $Name python -c "import urllib.request;urllib.request.urlopen('http://127.0.0.1:8080/api/health')" 2>$null | Out-Null
      if ($LASTEXITCODE -eq 0) { break }
    }
    Start-Sleep -Seconds 2
  }

  # The setup token is written during startup; read it with a short retry to avoid a race.
  $token = ""
  foreach ($j in 1..8) {
    $token = (docker exec $Name cat /data/first-admin-token.txt 2>$null)
    if ($token) { break }
    Start-Sleep -Seconds 1
  }
  Write-Host ""
  Say "AtyaDB Sight is running."
  Write-Host "   URL:          http://localhost:$Port/   (put it behind a TLS reverse proxy for production - see docs/DEPLOYMENT.md)"
  if ($token) {
    Write-Host "   Setup token:  $token"
    Write-Host "   Open the URL and paste this token to create the first admin."
  }
  else {
    Write-Host "   First admin may already exist. If not, run: docker exec $Name cat /data/first-admin-token.txt"
  }
  Write-Host "   Data volume:  $Volume  (back this up - it holds the store and the encryption key)"
}

function Invoke-Uninstall {
  Need-Docker
  docker rm -f $Name *> $null
  if ($LASTEXITCODE -eq 0) { Say "Removed container $Name. The data volume $Volume is kept (remove with: docker volume rm $Volume)." }
  else { Say "No container named $Name." }
}

switch ($Command) {
  'install' { Invoke-Install }
  'bundle' { Invoke-Bundle }
  'uninstall' { Invoke-Uninstall }
  default { Show-Usage }
}
