@echo off
REM Billet Audio Works - Fix ComfyUI Desktop port 8000 -> 8188 (one click)
REM Double-click this file. It runs Fix-ComfyUI-Port-8188.ps1 next to it.
REM It never kills Billet MCP Suite (port 8000, pythonw.exe) and never moves port 8000.
REM Close Comfy Desktop first, then run this, then start ComfyUI again.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Fix-ComfyUI-Port-8188.ps1"
pause
