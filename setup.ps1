# CHALO Setup Script (Windows PowerShell)
Write-Host "=============================================" -ForegroundColor Green
Write-Host "Setting up CHALO Carpooling Platform" -ForegroundColor Green
Write-Host "=============================================" -ForegroundColor Green

# 1. Check Python
if (!(Get-Command python -ErrorAction SilentlyContinue)) {
    Write-Error "Python 3 is not installed or not in PATH."
    exit 1
}

# 2. Setup Virtual Environment
if (!(Test-Path "backend\venv")) {
    Write-Host "Creating Python virtual environment in backend\venv..." -ForegroundColor Cyan
    python -m venv backend\venv
}

# 3. Install Python Dependencies
Write-Host "Installing Python backend dependencies..." -ForegroundColor Cyan
& ".\backend\venv\Scripts\pip.exe" install -r backend\requirements.txt

# 4. Initialize Database & Migrations
Write-Host "Applying database migrations..." -ForegroundColor Cyan
& ".\backend\venv\Scripts\alembic.exe" upgrade head

# 5. Populate Seed Data
Write-Host "Populating initial development accounts and test rides..." -ForegroundColor Cyan
& ".\backend\venv\Scripts\python.exe" backend\seed_data.py

Write-Host "`nSetup Completed Successfully!" -ForegroundColor Green
Write-Host "Run .\run_backend.ps1 to start FastAPI server." -ForegroundColor Yellow
Write-Host "Run .\run_frontend.ps1 to start Flutter application." -ForegroundColor Yellow
