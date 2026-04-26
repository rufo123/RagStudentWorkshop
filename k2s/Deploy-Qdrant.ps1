# Deploy Qdrant with Traefik on K2s
# This is the main orchestrator script that runs both:
#   1. Install-Qdrant.ps1  - Installs Qdrant in Kubernetes with persistent storage
#   2. Setup-Traefik.ps1   - Sets up Traefik as a gRPC ingress for Qdrant
#
# Usage:
#   .\Deploy-Qdrant.ps1
#

$ErrorActionPreference = "Stop"
$scriptDir = $PSScriptRoot

Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "  Qdrant + Traefik Deployment for K2s" -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "This script will:" -ForegroundColor White
Write-Host "  1. Install Qdrant in Kubernetes with persistent storage" -ForegroundColor White
Write-Host "  2. Setup Traefik as a gRPC ingress for Qdrant" -ForegroundColor White
Write-Host ""

# ?? Step 1: Install Qdrant ??????????????????????????????????????????
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "  STEP 1 / 2 : Install Qdrant" -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""

$installScript = Join-Path $scriptDir "Install-Qdrant.ps1"
if (-not (Test-Path $installScript)) {
    Write-Host "ERROR: Install-Qdrant.ps1 not found at: $installScript" -ForegroundColor Red
    exit 1
}

& $installScript
if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) {
    Write-Host ""
    Write-Host "Qdrant installation failed. Aborting." -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "Qdrant installation completed. Proceeding to Traefik setup..." -ForegroundColor Green
Write-Host ""

# ?? Step 2: Setup Traefik ???????????????????????????????????????????
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "  STEP 2 / 2 : Setup Traefik" -ForegroundColor Cyan
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""

$traefikScript = Join-Path $scriptDir "Setup-Traefik.ps1"
if (-not (Test-Path $traefikScript)) {
    Write-Host "ERROR: Setup-Traefik.ps1 not found at: $traefikScript" -ForegroundColor Red
    exit 1
}

& $traefikScript
if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) {
    Write-Host ""
    Write-Host "Traefik setup failed." -ForegroundColor Red
    exit 1
}

# ?? Done ????????????????????????????????????????????????????????????
Write-Host ""
Write-Host "=============================================" -ForegroundColor Green
Write-Host "  Deployment Complete!" -ForegroundColor Green
Write-Host "=============================================" -ForegroundColor Green
Write-Host ""
Write-Host "Qdrant is now running behind Traefik." -ForegroundColor White
Write-Host "Check the connection info printed above to configure your application." -ForegroundColor White
Write-Host ""
