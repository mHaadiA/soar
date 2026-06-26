###########################################
# CyberSOC Platform - Windows Deployment
# PowerShell Automation Script
###########################################

$ErrorActionPreference = "Stop"

# Configuration
$CyberSOCVersion = "1.0.0"
$InstallDir = "C:\CyberSOC"
$LogFile = "$InstallDir\install.log"

Write-Host "================================" -ForegroundColor Cyan
Write-Host "CyberSOC Platform Installer" -ForegroundColor Cyan
Write-Host "Version: $CyberSOCVersion" -ForegroundColor Cyan
Write-Host "================================`n" -ForegroundColor Cyan

# Check Administrator
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "[ERROR] Please run as Administrator" -ForegroundColor Red
    exit 1
}

# Create install directory
if (-not (Test-Path $InstallDir)) {
    New-Item -ItemType Directory -Path $InstallDir | Out-Null
}

Write-Host "[INFO] Installation directory: $InstallDir" -ForegroundColor Cyan

# Check Docker
if (Get-Command docker -ErrorAction SilentlyContinue) {
    Write-Host "[SUCCESS] Docker found: $(docker --version)" -ForegroundColor Green
} else {
    Write-Host "[WARNING] Docker not found. Please install Docker Desktop" -ForegroundColor Yellow
    Write-Host "Download from: https://desktop.docker.com/win/main/amd64/Docker%20Desktop%20Installer.exe" -ForegroundColor Yellow
    exit 1
}

# Copy project files
Write-Host "[INFO] Copying project files..." -ForegroundColor Cyan
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Copy-Item -Path "$ScriptDir\*" -Destination $InstallDir -Recurse -Force -ErrorAction SilentlyContinue

Write-Host "[INFO] Deploying with Docker Compose..." -ForegroundColor Cyan
Set-Location $InstallDir

if (Test-Path "docker-compose.production.yml") {
    docker compose -f docker-compose.production.yml up -d
    Write-Host "[SUCCESS] Services started!" -ForegroundColor Green
    Write-Host "`nAccess at: http://localhost" -ForegroundColor Cyan
} else {
    Write-Host "[ERROR] docker-compose.production.yml not found" -ForegroundColor Red
    exit 1
}

Write-Host "`n[SUCCESS] Deployment complete!" -ForegroundColor Green
