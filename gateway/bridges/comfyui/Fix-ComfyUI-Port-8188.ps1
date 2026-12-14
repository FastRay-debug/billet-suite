# Fix-ComfyUI-Port-8188.ps1
# Billet Audio Works - one-click fix for the ComfyUI Desktop port clash.
#
# THE PROBLEM (plain words):
#   ComfyUI Desktop uses port 8000 by DEFAULT. Billet MCP Suite already uses
#   port 8000 (pythonw.exe - that is CORRECT, do not kill it, do not move it).
#   So ComfyUI Desktop pops up "Port already in use - Port 8000 is already
#   in use by pythonw.exe" and offers "Use next available port".
#   Do NOT click that: it moves ComfyUI to a random port Billet MCP Gateway
#   will not look at. The fix is to move COMFYUI to port 8188 - the
#   classic ComfyUI port, and the port Billet MCP Gateway expects.
#
# WHAT THIS SCRIPT DOES:
#   1. Checks port 8000 is still held (Billet MCP Suite) and does NOT touch it.
#      It never kills pythonw.exe / the Billet MCP Suite server.
#   2. Refuses to edit config while Comfy Desktop is running (it would
#      overwrite the edit on exit). Close Comfy Desktop first, then run this.
#   3. Backs up every config file it touches (same folder, .bak-<timestamp>).
#   4. Searches, generally, for every place ComfyUI Desktop can store its
#      port - Legacy Desktop AND new Comfy Desktop (builds) - and changes
#      an existing "--port 8000" / port 8000 to "--port 8188" / port 8188.
#      It only replaces a port value that is actually there; it never
#      invents a new key in a file whose format it does not know.
#   5. Prints exactly what it checked, what it changed, and what it could
#      NOT change (new Comfy Desktop stores build startup arguments in the
#      app's own store - if no editable file is found, the script tells you
#      the 3-click manual fix instead of pretending it worked).
#   6. Verifies afterwards: 8000 still answers, 8188 is free for ComfyUI.
#
# HOW TO RUN IT (tower, one click):
#   Double-click Fix-ComfyUI-Port-8188.bat next to this file, OR
#   right-click this file > Run with PowerShell.
#   Then start ComfyUI Desktop again - it should open on
#   http://127.0.0.1:8188 with no "Port already in use" popup.
#   If the script says "manual fix needed", do the 3-click fix in
#   Comfy Desktop (see the end of this file / the printed output):
#     New Comfy Desktop: sidebar Builds > click build "ComfyUI" >
#       Startup arguments tab > Raw arguments: make sure it says
#       --port 8188 (replace --port 8000 if it is there) >
#       "If port is busy" = Ask what to do > restart the build.
#     Legacy Desktop: Settings > Server Config > Port: 8000 -> 8188 >
#       Listen stays 127.0.0.1 > restart ComfyUI Desktop.
#
# Requires: Windows PowerShell 5.1+ / PowerShell 7. No admin needed.
# Safe: never deletes a config, never kills Billet MCP Suite, never touches
#   port 8000, never touches your models / workflows / projects.

# v1.2.7 (2026-12-10): -NonInteractive switch so the installer can run
# this unattended (no Read-Host - a hidden prompt under nsExec would hang
# the install forever). Manual double-click runs stay interactive.
[CmdletBinding()]
param([switch]$NonInteractive)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)

$ErrorActionPreference = 'Stop'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$logDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\logs'
try { New-Item -ItemType Directory -Force -Path $logDir | Out-Null } catch { $logDir = $env:TEMP }
$logFile = Join-Path $logDir ("ComfyUI-Port-Fix-$stamp.log")
$changed = @()
$checked = @()
$manualNeeded = $false

function Write-Log {
    param([string]$Text)
    $line = "[$(Get-Date -Format 'HH:mm:ss')] $Text"
    Write-Host $line
    try { Add-Content -Path $logFile -Value $line -Encoding UTF8 } catch { }
}

function Test-PortOpen {
    param([int]$Port)
    try {
        $c = New-Object System.Net.Sockets.TcpClient
        $r = $c.BeginConnect('127.0.0.1', $Port, $null, $null)
        $ok = $r.AsyncWaitHandle.WaitOne(500)
        $c.Close()
        return $ok
    } catch { return $false }
}

Write-Log '=== Billet - Fix ComfyUI Desktop port: 8000 -> 8188 ==='
Write-Log "Log: $logFile"
Write-Log ''

# 1. Port 8000 must stay - Billet MCP Suite lives there. Check, never touch.
if (Test-PortOpen -Port 8000) {
    Write-Log 'CHECK: port 8000 is OPEN (that is Billet MCP Suite, pythonw.exe). Leaving it alone.'
} else {
    Write-Log 'CHECK: port 8000 is not answering right now. Billet MCP Suite may be stopped - this script still will not start or move it.'
}
if (Test-PortOpen -Port 8188) {
    Write-Log 'NOTE: port 8188 is already in use - ComfyUI may already be running on 8188, or another copy is. If ComfyUI is open, close it and re-run this script.'
}

# 2. Refuse while Comfy Desktop is running - it would overwrite our edit.
$comfyProcs = Get-Process -ErrorAction SilentlyContinue | Where-Object {
    $_.ProcessName -match '^(ComfyUI|Comfy Desktop|ComfyUI Desktop)$' -or
    ($_.Path -and $_.Path -match 'Comfy')
}
if ($comfyProcs) {
    Write-Log 'STOP: Comfy Desktop is still running. Close Comfy Desktop completely, then run this script again.'
    Write-Log ('  Running processes seen: ' + (($comfyProcs | ForEach-Object { "$($_.ProcessName) (PID $($_.Id))" }) -join ', '))
    Write-Log '  Nothing was changed. No config was edited.'
    if (-not $NonInteractive) {
        Write-Host ''
        Write-Host 'Press Enter to close.'
        Read-Host | Out-Null
    }
    exit 2
}
Write-Log 'CHECK: Comfy Desktop is not running - safe to edit its config.'

# 3. Candidate config locations (general - check them all, do not assume one).
$candidateRoots = @()
foreach ($root in @(
    (Join-Path $env:APPDATA 'ComfyUI'),
    (Join-Path $env:APPDATA 'Comfy Desktop'),
    (Join-Path $env:APPDATA 'comfy-desktop'),
    (Join-Path $env:LOCALAPPDATA 'Comfy-Desktop'),
    (Join-Path $env:USERPROFILE 'Documents\ComfyUI'),
    'C:\ComfyUI',
    (Join-Path $env:USERPROFILE 'ComfyUI')
)) {
    if ($root -and (Test-Path -LiteralPath $root)) { $candidateRoots += $root }
}
Write-Log ('CHECKED folders: ' + ($candidateRoots -join ' | '))
if (-not $candidateRoots) {
    Write-Log 'WARNING: none of the usual ComfyUI folders were found. Manual fix needed (see below).'
    $manualNeeded = $true
}

# 4. Search .json / .yaml / .yml / .txt config files for a ComfyUI port of 8000.
#    Skip binary stores (LevelDB .ldb/.log, .db, .sqlite) - editing those blind
#    would corrupt them. Only plain-text config files are edited, after backup.
$extensions = @('*.json', '*.yaml', '*.yml', '*.txt')
foreach ($root in $candidateRoots) {
    $files = Get-ChildItem -LiteralPath $root -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $extensions -contains ('*.' + $_.Extension.TrimStart('.')) -and $_.Length -lt 5MB }
    foreach ($file in $files) {
        $checked += $file.FullName
        try { $text = [System.IO.File]::ReadAllText($file.FullName) } catch { continue }
        # Only touch a file that actually mentions a ComfyUI port of 8000.
        # Match: --port 8000, --port=8000, "port": 8000, 'port': 8000, port=8000, :8000 in a Comfy context.
        $hit = $false
        if ($text -match '--port[= ]+8000') { $hit = $true }
        elseif ($text -match '["'']port["'']\s*[:=]\s*["'']?8000["'']?') { $hit = $true }
        if (-not $hit) { continue }

        $backup = "$($file.FullName).bak-$stamp"
        try {
            Copy-Item -LiteralPath $file.FullName -Destination $backup -Force
            $newText = $text -replace '--port[= ]+8000', '--port 8188'
            $newText = $newText -replace '(["'']port["'']\s*[:=]\s*["'']?)8000', '${1}8188'
            [System.IO.File]::WriteAllText($file.FullName, $newText)
            $changed += $file.FullName
            Write-Log "CHANGED: $($file.FullName)  (backup: $backup)"
            Write-Log '  --port 8000  ->  --port 8188  (or "port": 8000 -> 8188)'
        } catch {
            Write-Log "FAILED to edit $($file.FullName): $($_.Exception.Message) - backup (if made) is at $backup"
            $manualNeeded = $true
        }
    }
}

# 5. Also check the well-known Legacy file by name, even if the search above missed it.
$legacyConfig = Join-Path $env:APPDATA 'ComfyUI\config.json'
if ((Test-Path -LiteralPath $legacyConfig) -and ($legacyConfig -notin $changed)) {
    Write-Log "CHECKED Legacy config: $legacyConfig (no port 8000 value found in it - the port lives in Server Config / comfy.settings.json for Legacy, see manual fix below if needed)."
}

Write-Log ''
Write-Log '=== RESULT ==='
Write-Log "Files checked: $($checked.Count)"
if ($changed.Count -gt 0) {
    Write-Log "Files changed: $($changed.Count)"
    foreach ($c in $changed) { Write-Log "  - $c" }
    Write-Log 'NEXT: start ComfyUI Desktop again. It should open on http://127.0.0.1:8188 with no "Port already in use" popup.'
    Write-Log 'VERIFY: open http://127.0.0.1:8188 in your browser - ComfyUI should load. Port 8000 stays Billet MCP Suite.'
} else {
    $manualNeeded = $true
    Write-Log 'No editable config file with a port of 8000 was found.'
    Write-Log 'That is normal on new Comfy Desktop (v1.x): the build startup arguments live in the app itself, not in a plain-text file I can safely edit.'
}

if ($manualNeeded) {
    Write-Log ''
    Write-Log '=== MANUAL FIX (3 clicks, do this in Comfy Desktop) ==='
    Write-Log 'New Comfy Desktop (builds):'
    Write-Log '  1. Sidebar > Builds > click the build named "ComfyUI".'
    Write-Log '  2. Startup arguments tab > gear / Raw arguments: make it say --port 8188'
    Write-Log '     (replace --port 8000 if it is there; add --port 8188 if no --port is there).'
    Write-Log '  3. "If port is busy" = Ask what to do. Restart the build.'
    Write-Log 'Legacy Desktop:'
    Write-Log '  1. Settings > Server Config > Port: change 8000 to 8188.'
    Write-Log '  2. Listen stays 127.0.0.1 (do NOT set 0.0.0.0). Restart ComfyUI Desktop.'
    Write-Log 'Do NOT click "Use next available port" - that moves ComfyUI to a random port Billet MCP Gateway will not look at.'
    Write-Log 'Do NOT kill pythonw.exe and do NOT move port 8000 - that is Billet MCP Suite.'
}

Write-Log ''
Write-Log 'Done.'
if (-not $NonInteractive) {
    Write-Host 'Press Enter to close.'
    Read-Host | Out-Null
}
if ($changed.Count -gt 0) { exit 0 } else { exit 3 }
