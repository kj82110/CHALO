@echo off
title CHALO Mobility Platform Launcher
echo ========================================================
echo               CHALO CARPOOLING PLATFORM
echo ========================================================
echo.
echo [1/2] Starting FastAPI Backend on http://127.0.0.1:8000 ...
start "CHALO Backend" cmd /k ".\backend\venv\Scripts\python.exe -m uvicorn backend.app.main:app --host 0.0.0.0 --port 8000 --reload"

echo [2/2] Starting Flutter Frontend in Chrome Web ...
start "CHALO Frontend" cmd /k "cd frontend && C:\src\flutter\bin\flutter.bat run -d chrome"

echo.
echo ========================================================
echo Backend and Frontend have been launched in separate windows!
echo - API Interactive Documentation: http://127.0.0.1:8000/docs
echo - Backend Health: http://127.0.0.1:8000/health
echo ========================================================
pause
