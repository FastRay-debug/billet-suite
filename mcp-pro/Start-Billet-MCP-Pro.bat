@echo off
title Billet MCP Suite Server - leave this window open
REM One-click starter for the Billet MCP Suite bridge (any Windows machine).
REM Runs the already-installed Billet MCP Suite server directly with Python.
REM No npx, so it does NOT reinstall anything each time.
REM Keep Studio open with the project loaded, then double-click this file.
REM Bind to all interfaces so Muse can reach it over Tailscale - the --host flag alone was ignored and it only listened on 127.0.0.1.
REM Paths use %LOCALAPPDATA% so this works for any user, on any machine.
set DAVINCI_MCP_HOST=0.0.0.0
if exist "%LOCALAPPDATA%\davinci-resolve-mcp\.mcp-token" set /p DAVINCI_MCP_TOKEN=<"%LOCALAPPDATA%\davinci-resolve-mcp\.mcp-token"
REM v1.3.5 BRIDGE PORT: read the port at run time from bridge-port.txt (default 8000) so a port changed in the tray does not leave a stale port in this starter.
set BILLET_BRIDGE_PORT=8000
if exist "%LOCALAPPDATA%\Billet Audio Works\Billet Pro\bridge-port.txt" set /p BILLET_BRIDGE_PORT=<"%LOCALAPPDATA%\Billet Audio Works\Billet Pro\bridge-port.txt"
"%LOCALAPPDATA%\davinci-resolve-mcp\venv\Scripts\python.exe" "%LOCALAPPDATA%\davinci-resolve-mcp\src\server.py" --transport streamable-http --host 0.0.0.0 --port %BILLET_BRIDGE_PORT%
echo.
echo Server stopped. Press any key to close this window.
pause >nul
