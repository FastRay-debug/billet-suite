@echo off
rem Re-runs only the Remote Control window-lock check (nothing is clicked). Writes report.txt next to this file.
cd /d "%~dp0"
set "PY=%LOCALAPPDATA%\Billet Audio Works\Billet Suite\python\python.exe"
"%PY%" "%~dp0extra_checks.py" --scope-only > "%~dp0report.txt" 2>&1
echo DONE >> "%~dp0report.txt"
