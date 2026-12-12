@echo off
rem Billet Suite 0.5.0 + gateway 0.6.10 + Remote Control 0.6.4, with checks and automatic roll-back.
rem Writes report.txt next to this file.
setlocal
cd /d "%~dp0"
echo Billet Suite update 3 started %date% %time% > "%~dp0report.txt"
rem The setup file travels in parts (each under the transfer limit) and is joined and checked here.
if not exist "%~dp0Billet-Suite-Setup.exe" copy /b /y "%~dp0Billet-Suite-Setup.part0"+"%~dp0Billet-Suite-Setup.part1"+"%~dp0Billet-Suite-Setup.part2" "%~dp0Billet-Suite-Setup.exe" >nul
for /f "usebackq delims=" %%h in (`powershell -NoProfile -WindowStyle Hidden -Command "(Get-FileHash -Algorithm SHA256 -LiteralPath '%~dp0Billet-Suite-Setup.exe').Hash.ToLower()"`) do set "GOT=%%h"
set /p WANT=<"%~dp0setup.sha256"
if /i not "%GOT%"=="%WANT%" (
  echo FAIL  the joined setup file is damaged: hash %GOT% >> "%~dp0report.txt"
  echo DONE >> "%~dp0report.txt"
  exit /b 1
)
echo Setup file checked: SHA-256 matches >> "%~dp0report.txt"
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
echo. >> "%~dp0report.txt"
echo === WINDOWS POWERSHELL PARSE CHECK (nothing is run) === >> "%~dp0report.txt"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0parse_ps.ps1" -Dir "%~dp0ps-check" >> "%~dp0report.txt" 2>&1
echo. >> "%~dp0report.txt"
echo === REAL FOOTAGE, EFFECTS, 4K, WINDOW LOCK, SCALING === >> "%~dp0report.txt"
"%PY%" "%~dp0extra_checks.py" >> "%~dp0report.txt" 2>&1
echo DONE >> "%~dp0report.txt"
endlocal
