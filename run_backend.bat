@echo off
title CHALO Backend Server
echo Starting CHALO FastAPI Backend on http://127.0.0.1:8000 ...
.\backend\venv\Scripts\python.exe -m uvicorn backend.app.main:app --host 0.0.0.0 --port 8000 --reload
pause
