@echo off
REM *** DO NOT USE THIS FILE AS THE INSTALLER ***
REM The installer is Billet-MCP-Suite-Setup.exe. Run that, not this file.
REM This .bat only exists for advanced / manual re-runs of the PowerShell
REM installer, and it now ALWAYS pauses at the end so the window cannot
REM flash and disappear with no error visible (the v1.0.0 bug Fast hit).
echo.
echo NOTE: The installer is Billet-MCP-Suite-Setup.exe - run that instead.
echo This file only re-runs the PowerShell installer directly.
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install-Billet-MCP-Pro.ps1"
set "INSTALL_EXIT=%ERRORLEVEL%"
echo.
if not "%INSTALL_EXIT%"=="0" (
  echo The installer stopped with an error (exit code %INSTALL_EXIT%).
  echo Read the messages above. The full log is at:
  echo   %LOCALAPPDATA%\Billet Audio Works\Billet Pro\logs\install-latest.txt
  echo   (that names the newest numbered install-NNN.log)
) else (
  echo Installer finished. The tray icon should be by the clock.
)
echo.
echo Press any key to close this window.
pause >nul
exit /b %INSTALL_EXIT%
