# CHALO Test Runner
Write-Host "=============================================" -ForegroundColor Green
Write-Host "Executing CHALO Automated Test Suite" -ForegroundColor Green
Write-Host "=============================================" -ForegroundColor Green

& ".\backend\venv\Scripts\python.exe" backend\run_tests.py
$exitCode = $LASTEXITCODE

if ($exitCode -eq 0) {
    Write-Host "`nAll CHALO backend tests passed with 100% success!" -ForegroundColor Green
} else {
    Write-Host "`nSome tests failed. Check output logs above." -ForegroundColor Red
}

exit $exitCode
