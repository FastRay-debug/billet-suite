@echo off
rem MCP Pro 1312 Suite Test - backup, syntax check, Clean Up scan, silent install of the billet-suite Setup v1.3.12 (gateway 0.8.0), gateway checks with rollback. Report: MCP-Pro-1312-Suite-Test-report.txt
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0MCP-Pro-1312-Suite-Test.ps1"
