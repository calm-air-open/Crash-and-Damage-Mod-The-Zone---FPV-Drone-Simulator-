@echo off
setlocal
cd /d "%~dp0"
py -3 --version >nul 2>&1
if not errorlevel 1 (
  py -3 installer.py
) else (
  python --version >nul 2>&1
  if errorlevel 1 (
    echo Python 3.9 or newer is required. Install Python, then run this again.
  ) else (
    python installer.py
  )
)
pause
