# Install-Billet-Ableton-Bridge.ps1 - Billet Audio Works
# Installs the Ableton Live Remote Script (BilletMCPGateway) on the tower.
# Run by Billet-MCP-Suite-Setup.exe when "Ableton Live" is ticked.
# Can also be run by hand from the bridge folder:
#   powershell -ExecutionPolicy Bypass -File Install-Billet-Ableton-Bridge.ps1
#
# What it does:
#   1. Finds Ableton Live generally (usual install folders for Live
#      11/12 Suite/Standard, plus a glob over C:\Program Files\Ableton
#      - never one hard-coded path). Live is NEVER downloaded.
#   2. Finds the Ableton User Library (Documents\Ableton\User Library,
#      OneDrive Documents variant, else creates the default) and copies
#      device_BilletMCPGateway.py into
#      Remote Scripts\BilletMCPGateway\device_BilletMCPGateway.py, then verifies
#      the copy (file hash).
#
# Exit code: 0 = script copied and verified. 1 = copy failed or Live
# not found - the installer shows a visible warning with the log path
# and never claims it worked.
# Log: $env:LOCALAPPDATA\Billet Audio Works\MCP\logs\install-ableton-*.log

param(
    [string]$SourceDir = $PSScriptRoot
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)

$ErrorActionPreference = "Stop"
$logDir = Join-Path $env:LOCALAPPDATA "Billet Audio Works\MCP\logs"
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$logFile = Join-Path $logDir "install-ableton-$stamp.log"
$latestFile = Join-Path $logDir "install-ableton-latest.txt"
$logFile | Out-File -FilePath $latestFile -Encoding utf8

function Log($msg) {
    $line = "$(Get-Date -Format 'HH:mm:ss') $msg"
    $line | Tee-Object -FilePath $logFile -Append | Out-Null
    Write-Host $line
}

Log "Billet Ableton Live bridge install - source: $SourceDir"
$ok = $true

# --- 1. Find Ableton Live (generally) ---
$checked = @()
$liveExe = $null
foreach ($cand in @(
    "C:\Program Files\Ableton\Live 12 Suite\Program\Ableton Live 12 Suite.exe",
    "C:\Program Files\Ableton\Live 12 Standard\Program\Ableton Live 12 Standard.exe",
    "C:\Program Files\Ableton\Live 11 Suite\Program\Ableton Live 11 Suite.exe",
    "C:\Program Files\Ableton\Live 11 Standard\Program\Ableton Live 11 Standard.exe",
    "$env:LOCALAPPDATA\Ableton\Live 12 Suite\Program\Ableton Live 12 Suite.exe",
    "$env:LOCALAPPDATA\Ableton\Live 11 Suite\Program\Ableton Live 11 Suite.exe"
)) {
    $checked += $cand
    if (-not $liveExe -and (Test-Path $cand)) { $liveExe = $cand }
}
if (-not $liveExe) {
    # General fallback: any Live under C:\Program Files\Ableton.
    try {
        $found = Get-ChildItem -Path "C:\Program Files\Ableton" -Recurse -Filter "Ableton Live *.exe" -ErrorAction Stop |
            Where-Object { $_.FullName -match "\\Program\\Ableton Live .*\.exe$" } |
            Select-Object -First 1
        if ($found) { $liveExe = $found.FullName }
    } catch { }
}
if ($liveExe) { Log "OK: Ableton Live found at $liveExe" }
else {
    Log "NOT FOUND: Ableton Live was not found. Checked:"
    $checked | ForEach-Object { Log "  - $_" }
    Log "Install Ableton Live first (the Billet installer never downloads it), then re-run setup with Ableton Live ticked."
    $ok = $false
}

# --- 2. Copy the Remote Script into the User Library ---
$src = Join-Path $SourceDir "device_BilletMCPGateway.py"
if (-not (Test-Path $src)) { Log "MISSING: $src"; $ok = $false }
else {
    $userLib = $null
    foreach ($cand in @(
        "$env:USERPROFILE\Documents\Ableton\User Library",
        "$env:USERPROFILE\OneDrive\Documents\Ableton\User Library"
    )) {
        if (Test-Path $cand) { $userLib = $cand; break }
    }
    if (-not $userLib) {
        $userLib = "$env:USERPROFILE\Documents\Ableton\User Library"
        Log "NOTE: no existing User Library found - creating the default at $userLib"
        Log "If your User Library lives elsewhere, Live > Preferences > Library shows where - copy the BilletMCPGateway folder there instead."
    }
    $destDir = Join-Path $userLib "Remote Scripts\BilletMCPGateway"
    $dest = Join-Path $destDir "device_BilletMCPGateway.py"
    try {
        New-Item -ItemType Directory -Force -Path $destDir | Out-Null
        Copy-Item -Path $src -Destination $dest -Force
        $h1 = (([BitConverter]::ToString([System.Security.Cryptography.SHA256]::Create().ComputeHash([System.IO.File]::ReadAllBytes($src)))) -replace '-','')
        $h2 = (([BitConverter]::ToString([System.Security.Cryptography.SHA256]::Create().ComputeHash([System.IO.File]::ReadAllBytes($dest)))) -replace '-','')
        if ($h1 -eq $h2) { Log "OK: Remote Script installed and verified: $dest" }
        else { Log "MISMATCH: copied file hash does not match the source."; $ok = $false }
    } catch {
        Log "COPY FAILED: $($_.Exception.Message)"
        $ok = $false
    }
}

# --- One step left ---
Log "----"
Log "ONE STEP LEFT (Fast, once, in Ableton Live): Preferences > Link, Tempo & MIDI > Control Surface > pick BilletMCPGateway (Input/Output: None), then restart Live. The script then listens on 127.0.0.1:9878."
Log "Test from the gateway folder: run ableton_ping - expect ok:true alive:true. Full steps: mcp\bridges\ableton\ABLETON_SETUP.md."
Log "Log: $logFile"
if ($ok) { Log "RESULT: Ableton Live bridge installed."; exit 0 }
Log "RESULT: Ableton Live bridge NOT fully installed - see above."
exit 1
