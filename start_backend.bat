@echo off
title HiTech Backend Proxy Service
color 0B

echo ===============================================================
echo     H I T E C H   B A C K E N D   P R O X Y   S E R V I C E
echo ===============================================================
echo.
cd /d "%~dp0backend"

if not exist ".env" (
    echo [.env Notice] No backend/.env found. Creating from .env.example ...
    copy .env.example .env
    echo Created backend/.env. Please edit it with your GEMINI_API_KEY if using Google Gemini!
    echo.
)

echo Checking Python environment...
where python >nul 2>nul
if %errorlevel% neq 0 (
    echo [Notice] Python was not detected in PATH.
    echo If using Docker, run:
    echo   docker build -t hitech-backend .
    echo   docker run -p 8000:8000 --env-file .env hitech-backend
    echo.
    echo Or install Python 3.10+ from python.org and add to PATH.
    pause
    exit /b 1
)

if not exist "venv" (
    echo Creating Python virtual environment...
    python -m venv venv
    call venv\Scripts\activate.bat
    echo Installing dependencies from requirements.txt...
    pip install -r requirements.txt
) else (
    call venv\Scripts\activate.bat
)

echo Starting FastAPI Proxy Server on http://localhost:8000 ...
python -m uvicorn main:app --host 0.0.0.0 --port 8000 --reload

echo.
echo Server stopped.
pause
