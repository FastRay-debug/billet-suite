@echo off
rem Installs Billet Suite 0.4.0, checks it, then updates the gateway (0.6.9) and Remote Control (0.6.3)
rem with automatic roll-back. Writes report.txt next to this file.
setlocal
cd /d "%~dp0"
echo Billet Suite update 2 started %date% %time% > "%~dp0report.txt"
start "" /wait "%~dp0Billet-Suite-Setup.exe" /S
echo Setup finished with exit code %errorlevel% >> "%~dp0report.txt"
set "PY=%LOCALAPPDATA%\Billet Audio Works\Billet Suite\python\python.exe"
if not exist "%PY%" (
  echo FAIL  Setup did not install Python at "%PY%" >> "%~dp0report.txt"
  echo DONE >> "%~dp0report.txt"
  exit /b 1
)
echo. >> "%~dp0report.txt"
echo === BILLET SUITE CHECK === >> "%~dp0report.txt"
"%PY%" "%~dp0tower_check.py" >> "%~dp0report.txt" 2>&1
echo. >> "%~dp0report.txt"
echo === GATEWAY AND REMOTE CONTROL UPDATE === >> "%~dp0report.txt"
"%PY%" "%~dp0services_update.py" >> "%~dp0report.txt" 2>&1
echo Update step finished with exit code %errorlevel% >> "%~dp0report.txt"
echo DONE >> "%~dp0report.txt"
endlocal
