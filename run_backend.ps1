# CHALO Backend Runner (FastAPI + Uvicorn)
Write-Host "=============================================" -ForegroundColor Green
Write-Host "Starting CHALO FastAPI Backend" -ForegroundColor Green
Write-Host "=============================================" -ForegroundColor Green

# Find Local Wi-Fi / LAN IP for phone testing
$localIP = (Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias "Wi-Fi*", "Ethernet*" -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike "127.*" -and $_.IPAddress -notlike "169.254.*" } | Select-Object -First 1).IPAddress
if (!$localIP) { $localIP = "127.0.0.1" }

Write-Host "Local Host URL:    http://127.0.0.1:8000" -ForegroundColor Cyan
Write-Host "Swagger Docs:      http://127.0.0.1:8000/docs" -ForegroundColor Cyan
Write-Host "Physical Phone URL: http://${localIP}:8000" -ForegroundColor Yellow
Write-Host "Binding to 0.0.0.0:8000 for LAN & mobile access...`n" -ForegroundColor Green

& ".\backend\venv\Scripts\uvicorn.exe" backend.app.main:app --host 0.0.0.0 --port 8000 --reload
