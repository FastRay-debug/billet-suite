# Install-Billet-Premiere-Bridge.ps1 - Billet Audio Works
# Installs the Premiere Pro CEP panel (Billet Premiere) on the tower.
# Run by Billet-MCP-Suite-Setup.exe when "Premiere Pro" is ticked.
# Can also be run by hand from the bridge folder:
#   powershell -ExecutionPolicy Bypass -File Install-Billet-Premiere-Bridge.ps1
#
# What it does:
#   1. Finds Premiere Pro generally (2026/2025/2024/2023, CC 2019,
#      CC 2018, plus a glob over C:\Program Files\Adobe\Adobe
#      Premiere Pro * - never one hard-coded path). Premiere is NEVER
#      downloaded.
#   2. Copies the CEP panel folder (BilletPremierePanel) to
#      %APPDATA%\Adobe\CEP\extensions\com.billetaudioworks.premiere\
#      and verifies CSXS\manifest.xml landed there.
#   3. Sets PlayerDebugMode for the unsigned panel under
#      HKCU\Software\Adobe\CSXS.9 through CSXS.13 (the CEP version
#      depends on the Premiere version; setting all five is harmless -
#      the key that matches the installed Premiere takes effect).
#      Verifies each key by reading it back.
#
# Exit code: 0 = panel copied and verified + PlayerDebugMode set.
# 1 = copy failed, Premiere not found, or a registry key could not be
# set - the installer shows a visible warning with the log path and
# never claims it worked.
# Log: $env:LOCALAPPDATA\Billet Audio Works\MCP\logs\install-premiere-*.log

param(
    [string]$SourceDir = $PSScriptRoot
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)

$ErrorActionPreference = "Stop"
$logDir = Join-Path $env:LOCALAPPDATA "Billet Audio Works\MCP\logs"
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$logFile = Join-Path $logDir "install-premiere-$stamp.log"
$latestFile = Join-Path $logDir "install-premiere-latest.txt"
$logFile | Out-File -FilePath $latestFile -Encoding utf8

function Log($msg) {
    $line = "$(Get-Date -Format 'HH:mm:ss') $msg"
    $line | Tee-Object -FilePath $logFile -Append | Out-Null
    Write-Host $line
}

Log "Billet Premiere Pro bridge install - source: $SourceDir"
$ok = $true

# --- 1. Find Premiere Pro (generally) ---
$checked = @()
$ppExe = $null
foreach ($cand in @(
    "C:\Program Files\Adobe\Adobe Premiere Pro 2026\Adobe Premiere Pro.exe",
    "C:\Program Files\Adobe\Adobe Premiere Pro 2025\Adobe Premiere Pro.exe",
    "C:\Program Files\Adobe\Adobe Premiere Pro 2024\Adobe Premiere Pro.exe",
    "C:\Program Files\Adobe\Adobe Premiere Pro 2023\Adobe Premiere Pro.exe",
    "C:\Program Files\Adobe\Adobe Premiere Pro CC 2019\Adobe Premiere Pro.exe",
    "C:\Program Files\Adobe\Adobe Premiere Pro CC 2018\Adobe Premiere Pro.exe"
)) {
    $checked += $cand
    if (-not $ppExe -and (Test-Path $cand)) { $ppExe = $cand }
}
if (-not $ppExe) {
    # General fallback: any Adobe Premiere Pro.exe under C:\Program Files\Adobe.
    try {
        $found = Get-ChildItem -Path "C:\Program Files\Adobe" -Recurse -Filter "Adobe Premiere Pro.exe" -ErrorAction Stop |
            Select-Object -First 1
        if ($found) { $ppExe = $found.FullName }
    } catch { }
}
if ($ppExe) { Log "OK: Premiere Pro found at $ppExe" }
else {
    Log "NOT FOUND: Premiere Pro was not found. Checked:"
    $checked | ForEach-Object { Log "  - $_" }
    Log "Install Premiere Pro first (the Billet installer never downloads Adobe apps), then re-run setup with Premiere Pro ticked."
    $ok = $false
}

# --- 2. Copy the CEP panel into the extensions folder ---
$panelSrc = Join-Path $SourceDir "BilletPremierePanel"
$panelDest = Join-Path $env:APPDATA "Adobe\CEP\extensions\com.billetaudioworks.premiere"
if (-not (Test-Path (Join-Path $panelSrc "CSXS\manifest.xml"))) {
    Log "MISSING: panel source not found at $panelSrc (expected CSXS\manifest.xml inside)."
    $ok = $false
} else {
    try {
        New-Item -ItemType Directory -Force -Path $panelDest | Out-Null
        Copy-Item -Path (Join-Path $panelSrc "*") -Destination $panelDest -Recurse -Force
        $manifest = Join-Path $panelDest "CSXS\manifest.xml"
        $panelJsx = Join-Path $panelDest "jsx\billet_premiere_bridge.jsx"
        if ((Test-Path $manifest) -and (Test-Path $panelJsx)) {
            Log "OK: CEP panel installed and verified: $panelDest"
            Log "OK: manifest + bridge .jsx present."
        } else {
            Log "MISSING after copy: manifest=$((Test-Path $manifest)), bridge jsx=$((Test-Path $panelJsx))."
            $ok = $false
        }
    } catch {
        Log "COPY FAILED: $($_.Exception.Message)"
        $ok = $false
    }
}

# --- 3. PlayerDebugMode (unsigned panel) ---
foreach ($v in 9, 10, 11, 12, 13) {
    $key = "HKCU:\Software\Adobe\CSXS.$v"
    try {
        New-Item -Path $key -Force | Out-Null
        Set-ItemProperty -Path $key -Name "PlayerDebugMode" -Value "1" -Type String -Force
        $back = (Get-ItemProperty -Path $key -Name "PlayerDebugMode" -ErrorAction Stop).PlayerDebugMode
        if ($back -eq "1") { Log "OK: PlayerDebugMode=1 under CSXS.$v" }
        else { Log "MISMATCH: CSXS.$v PlayerDebugMode read back as '$back'."; $ok = $false }
    } catch {
        Log "REGISTRY FAILED (CSXS.$v): $($_.Exception.Message)"
        Log "Set it by hand in PowerShell: reg add `"HKCU\Software\Adobe\CSXS.$v`" /v PlayerDebugMode /t REG_SZ /d 1 /f"
        $ok = $false
    }
}

# --- One step left ---
Log "----"
Log "ONE STEP LEFT (Fast, once, in Premiere Pro): restart Premiere, open a project, then Window > Extensions > Billet Premiere. The panel shows 'Ready - waiting for jobs'."
Log "Test from the gateway folder: run premiere_status (expect panel_alive: true), then premiere_project_info - expect the open project back. Full steps: mcp\bridges\premiere\CEP_INSTALL.md."
Log "Log: $logFile"
if ($ok) { Log "RESULT: Premiere Pro bridge installed."; exit 0 }
Log "RESULT: Premiere Pro bridge NOT fully installed - see above."
exit 1
