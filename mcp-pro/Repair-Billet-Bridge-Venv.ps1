# Repair-Billet-Bridge-Venv.ps1
# 2026-12-12: probe -c code now double-quoted (PS 5.1 Start-Process does not quote args; the old probe always failed).
# One-click repair for the Billet MCP Suite bridge (port 8000) when the server
# dies at once with: ModuleNotFoundError: No module named 'anyio'
# (exit code 1, tray: "Server process exited straight away").
#
# ROOT CAUSE (2026-12-11, Fast's tower): the bridge venv existed but its
# site-packages held ONLY pip - no mcp, no anyio, nothing - so server.py
# died at import. The installer used to skip setup whenever server.py +
# venv Python existed, so the bare venv was never repaired (fixed in
# installer v1.3.11 + tray v1.0.19, which probe and repair automatically).
# This script is the same repair, standalone: double-click it and it
# installs the missing packages into the existing venv, verifies the
# import, and tells you plainly what happened. No files are deleted,
# nothing is reinstalled, the token is never touched or shown.
#
# What it runs (upstream install.py's own dependencies):
#   <venv>\Scripts\pip.exe install "mcp[cli]>=1.30,<2"
#   <venv>\Scripts\pip.exe install -r <bridge>\requirements.txt   (if present)
# Needs internet. Takes a few minutes the first time.
# Run it: double-click, or right-click > Run with PowerShell.
# After it says REPAIRED, start the server from the Billet tray
# (right-click tray icon > Start Server) or double-click the
# Start-Billet-MCP-Pro.bat on the Desktop.

if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Stop'

function Write-Line { param([string]$Text, [string]$Color = 'Gray') Write-Host $Text -ForegroundColor $Color }

Write-Line 'Billet MCP Suite - bridge venv repair' 'Cyan'
Write-Line 'Fixes the server dying at once with: ModuleNotFoundError: No module named ''anyio''' 'Gray'
Write-Line 'This takes a few minutes - leave this window open. It needs internet.' 'Gray'
Write-Host ''

# --- Find the bridge install (general: any Windows machine, any user) ---
$bridgeRoot = $null
$searched = @()
$candidates = @()
if ($env:LOCALAPPDATA) { $candidates += (Join-Path $env:LOCALAPPDATA 'davinci-resolve-mcp') }
foreach ($drive in @(Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | Where-Object { $_.Free -gt 0 })) {
    $usersDir = Join-Path ($drive.Root) 'Users'
    if (Test-Path $usersDir) {
        foreach ($userDir in @(Get-ChildItem $usersDir -Directory -ErrorAction SilentlyContinue)) {
            $candidates += (Join-Path $userDir.FullName 'AppData\Local\davinci-resolve-mcp')
        }
    }
}
foreach ($c in $candidates) {
    $searched += $c
    if ((Test-Path (Join-Path $c 'src\server.py')) -and (Test-Path (Join-Path $c 'venv\Scripts\python.exe'))) { $bridgeRoot = $c; break }
}
if (-not $bridgeRoot) {
    Write-Line 'Could not find the bridge install (looked for davinci-resolve-mcp with src\server.py + venv\Scripts\python.exe):' 'Red'
    foreach ($s in $searched) { Write-Line "  - $s" 'DarkGray' }
    Write-Line 'Run Billet-MCP-Suite-Setup.exe to install the bridge first.' 'Yellow'
    Write-Host ''
    Write-Host 'Press any key to close...'
    [void][System.Console]::ReadKey($true)
    exit 1
}

$venvPython = Join-Path $bridgeRoot 'venv\Scripts\python.exe'
$reqFile = Join-Path $bridgeRoot 'requirements.txt'
$logDir = Join-Path $bridgeRoot 'logs'
$logFile = Join-Path $logDir 'bridge-venv-repair.log'
try { New-Item -ItemType Directory -Force -Path $logDir | Out-Null } catch { }
function Write-RepairLog { param([string]$Text) try { "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Text" | Out-File -FilePath $logFile -Append -Encoding Ascii -ErrorAction SilentlyContinue } catch { } }

Write-Line "Bridge found: $bridgeRoot" 'Green'
Write-RepairLog "Repair started. Bridge: $bridgeRoot"

# --- Step 1: probe the import (is the venv actually broken?) ---
Write-Line 'Step 1: checking whether the venv can import its packages...' 'Gray'
$probe = Start-Process -FilePath $venvPython -ArgumentList '-c', '"import mcp.server.fastmcp, anyio"' -NoNewWindow -Wait -PassThru -ErrorAction SilentlyContinue
if ($probe -and ($probe.ExitCode -eq 0)) {
    Write-Line 'The venv is HEALTHY - the packages are already there. Nothing to repair.' 'Green'
    Write-Line 'If the server still dies on start, the cause is something else - check the error log the tray names (logs\server-error.log).' 'Yellow'
    Write-RepairLog 'Probe passed - venv already healthy, nothing repaired.'
    Write-Host ''
    Write-Host 'Press any key to close...'
    [void][System.Console]::ReadKey($true)
    exit 0
}
Write-Line 'The venv is BROKEN - the import fails. Repairing it now...' 'Yellow'
Write-RepairLog 'Probe failed - venv is broken, repairing.'

# --- Step 2: install the packages ---
# 2026-12-13 (v1.3.13): pip runs as "<venv python> -m pip", not pip.exe - pip.exe has the
# venv's original python path baked in and dies after the venv is moved. A missing pip
# module is restored with ensurepip first.
# EAP is 'Stop' in this script; on PS 5.1 redirected native stderr becomes an error
# record and would THROW here instead of falling through to ensurepip - so relax it.
$eapSaved = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
$pipOk = $false
try {
    & $venvPython -m pip --version *> $null; $pipOk = ($LASTEXITCODE -eq 0)
    if (-not $pipOk) { & $venvPython -m ensurepip --upgrade *> $null; & $venvPython -m pip --version *> $null; $pipOk = ($LASTEXITCODE -eq 0) }
} catch { $pipOk = $false }
$ErrorActionPreference = $eapSaved
if (-not $pipOk) {
    Write-Line "pip is missing from the venv and ensurepip could not restore it - the venv itself is broken, not just empty." 'Red'
    Write-Line 'Fix: rename the davinci-resolve-mcp folder aside (to davinci-resolve-mcp.old), then run Billet-MCP-Suite-Setup.exe again so setup rebuilds it. Your old folder is NOT deleted.' 'Yellow'
    Write-RepairLog 'FAILED: pip missing from the venv, ensurepip could not restore it.'
    Write-Host ''
    Write-Host 'Press any key to close...'
    [void][System.Console]::ReadKey($true)
    exit 1
}
Write-Line 'Step 2: installing mcp[cli] (this downloads from PyPI - a few minutes)...' 'Gray'
& $venvPython -m pip install 'mcp[cli]>=1.30,<2'
if ($LASTEXITCODE -ne 0) {
    Write-Line "pip install mcp[cli] failed (exit code $LASTEXITCODE)." 'Red'
    Write-Line 'Check your internet connection and run this script again. If it keeps failing, the pip error above is the real reason.' 'Yellow'
    Write-RepairLog "FAILED: pip install mcp[cli] exit code $LASTEXITCODE."
    Write-Host ''
    Write-Host 'Press any key to close...'
    [void][System.Console]::ReadKey($true)
    exit 1
}
Write-Line 'mcp[cli] installed.' 'Green'
if (Test-Path $reqFile) {
    Write-Line 'Step 3: installing requirements.txt (pyaaf2 + the same mcp pin)...' 'Gray'
    & $venvPython -m pip install -r $reqFile
    if ($LASTEXITCODE -ne 0) {
        Write-Line "pip install -r requirements.txt failed (exit code $LASTEXITCODE)." 'Red'
        Write-Line 'Check your internet connection and run this script again.' 'Yellow'
        Write-RepairLog "FAILED: pip install -r requirements.txt exit code $LASTEXITCODE."
        Write-Host ''
        Write-Host 'Press any key to close...'
        [void][System.Console]::ReadKey($true)
        exit 1
    }
    Write-Line 'requirements.txt installed.' 'Green'
} else {
    Write-Line 'No requirements.txt in the bridge folder - skipping that step (mcp[cli] is the one server.py needs).' 'DarkGray'
}

# --- Step 4: verify the import now passes ---
Write-Line 'Step 4: verifying the repair...' 'Gray'
$probe2 = Start-Process -FilePath $venvPython -ArgumentList '-c', '"import mcp.server.fastmcp, anyio"' -NoNewWindow -Wait -PassThru -ErrorAction SilentlyContinue
if ($probe2 -and ($probe2.ExitCode -eq 0)) {
    Write-Line '' 'Gray'
    Write-Line 'REPAIRED - the venv can now import its packages.' 'Green'
    Write-Line 'Start the server from the Billet tray (right-click tray icon > Start Server) or double-click Start-Billet-MCP-Pro.bat on the Desktop.' 'Green'
    Write-RepairLog 'REPAIRED - import probe passes.'
} else {
    Write-Line 'pip reported success but the import STILL fails - the venv is still broken.' 'Red'
    Write-Line 'Fix: rename the davinci-resolve-mcp folder aside (to davinci-resolve-mcp.old), then run Billet-MCP-Suite-Setup.exe again so setup rebuilds it. Your old folder is NOT deleted.' 'Yellow'
    Write-RepairLog 'FAILED: pip succeeded but the import probe still fails.'
    Write-Host ''
    Write-Host 'Press any key to close...'
    [void][System.Console]::ReadKey($true)
    exit 1
}
Write-Host ''
Write-Host 'Press any key to close...'
[void][System.Console]::ReadKey($true)
exit 0
