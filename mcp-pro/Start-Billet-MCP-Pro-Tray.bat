@echo off
REM Starts the Billet MCP Suite tray app with NO console window at all.
REM v1.0.2: the old version used `start "" /min powershell ...`, which
REM still created a minimized console window per launch - those are the
REM "~20 Billet MCP Suite windows" Fast saw in Alt-Tab. Now this file hands
REM off to Start-Billet-MCP-Pro-Tray.vbs (wscript), which launches hidden
REM powershell.exe and returns immediately, so this .bat exits at once
REM and no console window stays open. The Desktop / Start Menu /
REM Startup shortcuts do not use this file at all any more - they launch
REM powershell.exe directly with -WindowStyle Hidden.
REM This file MUST sit next to Billet-MCP-Pro-Tray.ps1 - keep them together.
if not exist "%~dp0Billet-MCP-Pro-Tray.ps1" (
  echo.
  echo ERROR: Billet-MCP-Pro-Tray.ps1 is missing next to this file.
  echo Expected: %~dp0Billet-MCP-Pro-Tray.ps1
  echo.
  echo Run Billet-MCP-Suite-Setup.exe again - it is safe to re-run.
  echo.
  pause
  exit /b 1
)
if exist "%~dp0Start-Billet-MCP-Pro-Tray.vbs" (
  wscript "%~dp0Start-Billet-MCP-Pro-Tray.vbs"
  exit /b 0
)
REM Fallback if the .vbs is missing: start hidden powershell detached.
REM (No `start /min` - that leaves a minimized console in Alt-Tab.)
start "" powershell -STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0Billet-MCP-Pro-Tray.ps1"
exit /b 0
