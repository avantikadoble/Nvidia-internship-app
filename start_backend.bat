
@echo off
title TB Cough Detection Backend

echo Checking backend status...

powershell -NoProfile -Command "try { Invoke-RestMethod -Uri 'http://127.0.0.1:8000/health' -TimeoutSec 3 | Out-Null; exit 0 } catch { exit 1 }"

if %errorlevel%==0 (
    echo Backend is already running!
    echo Cough model and TB model are available.
    exit /b
)

echo Starting TB Cough Detection Backend...

cd /d C:\FlutterProjects\tb_cough_detection_app\backend

call venv\Scripts\activate.bat

python -m uvicorn main:app --host 0.0.0.0 --port 8000
