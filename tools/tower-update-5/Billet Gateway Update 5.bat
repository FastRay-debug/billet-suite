@echo off
rem Billet MCP Gateway 0.6.11 -> 0.6.12 (Studio session and token fix), with checks and automatic roll-back.
rem Writes report.txt next to this file. Hidden; nothing is clicked or typed.
setlocal
cd /d "%~dp0"
echo Billet Gateway update 5 started %date% %time% > "%~dp0report.txt"
set "PY=%LOCALAPPDATA%\Billet Audio Works\Billet Suite\python\python.exe"
if not exist "%PY%" (
  echo FAIL  Billet Suite Python not found at "%PY%" >> "%~dp0report.txt"
  echo DONE >> "%~dp0report.txt"
  exit /b 1
)
"%PY%" "%~dp0services_update.py" >> "%~dp0report.txt" 2>&1
echo Update step finished with exit code %errorlevel% >> "%~dp0report.txt"
echo DONE >> "%~dp0report.txt"
endlocal
