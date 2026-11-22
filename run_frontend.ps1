# CHALO Frontend Runner (Flutter Web / Android)
param(
    [string]$Target = "web"
)

Write-Host "=============================================" -ForegroundColor Green
Write-Host "Starting CHALO Flutter Frontend ($Target)" -ForegroundColor Green
Write-Host "=============================================" -ForegroundColor Green

Set-Location frontend

if ($Target -eq "web") {
    Write-Host "Starting Web app on http://localhost:8080..." -ForegroundColor Cyan
    Write-Host "For iPhone Safari testing over Wi-Fi, run with --web-hostname 0.0.0.0" -ForegroundColor Yellow
    flutter run -d chrome --web-port 8080 --web-hostname 0.0.0.0
} elseif ($Target -eq "android") {
    Write-Host "Starting on connected Android device..." -ForegroundColor Cyan
    flutter run -d android
} else {
    flutter run
}

Set-Location ..
