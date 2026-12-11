@echo off
rem Installs Billet Suite silently for this user and checks that it really works here.
rem Writes report.txt next to this file. Touches nothing of Billet MCP Pro, the gateway or Muse's files.
setlocal
cd /d "%~dp0"
echo Billet Suite install test started %date% %time% > "%~dp0report.txt"
start "" /wait "%~dp0Billet-Suite-Setup.exe" /S
echo Setup finished with exit code %errorlevel% >> "%~dp0report.txt"
set "PY=%LOCALAPPDATA%\Billet Audio Works\Billet Suite\python\python.exe"
if not exist "%PY%" (
  echo FAIL  Setup did not install Python at "%PY%" >> "%~dp0report.txt"
  echo DONE >> "%~dp0report.txt"
  exit /b 1
)
"%PY%" "%~dp0tower_check.py" >> "%~dp0report.txt" 2>&1
echo Check finished with exit code %errorlevel% >> "%~dp0report.txt"
echo DONE >> "%~dp0report.txt"
endlocal
