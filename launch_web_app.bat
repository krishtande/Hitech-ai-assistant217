@echo off
title HiTech - Sovereign Luxury AI Assistant
color 0E

echo ===============================================================
echo     H I T E C H  -  S O V E R E I G N   A I   A S S I S T A N T
echo ===============================================================
echo.

cd /d "%~dp0"

if not exist "backend\venv\Scripts\python.exe" (
    echo [Setup] First-time setup: Creating Python virtual environment in backend\venv...
    python -m venv backend\venv
    echo [Setup] Installing backend requirements...
    .\backend\venv\Scripts\pip.exe install -r backend\requirements.txt
)

if not exist "backend\.env" (
    if exist "backend\.env.example" (
        echo [Setup] Creating default backend\.env from template...
        copy "backend\.env.example" "backend\.env" >nul
    )
)

echo [1/3] Checking Backend Proxy Service (port 8000)...
netstat -ano | findstr ":8000" | findstr "LISTENING" >nul 2>nul
if %errorlevel% neq 0 (
    echo Starting Backend Proxy in background...
    start "HiTech Backend" /min powershell -ExecutionPolicy Bypass -Command ".\backend\venv\Scripts\python.exe -m uvicorn backend.main:app --port 8000 --host 0.0.0.0 --reload"
    timeout /t 2 /nobreak >nul
) else (
    echo Backend Proxy is already running on port 8000.
)

echo [2/3] Checking HiTech Web Server (port 8080)...
netstat -ano | findstr ":8080" | findstr "LISTENING" >nul 2>nul
if %errorlevel% neq 0 (
    echo Starting Web Server in background...
    start "HiTech Web Server" /min powershell -ExecutionPolicy Bypass -File .\serve_web.ps1
    timeout /t 2 /nobreak >nul
) else (
    echo Web Server is already running on port 8080.
)

echo.
echo [3/3] Opening HiTech in your browser: http://localhost:8080 ...
start http://localhost:8080

echo.
echo ===============================================================
echo   HiTech is active and running!
echo   Web Interface: http://localhost:8080
echo   Backend Proxy: http://localhost:8000
echo ===============================================================
echo.
echo Keep this window open or press any key to close.
pause
