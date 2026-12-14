# Install-Billet-FL-Bridge.ps1 - Billet Audio Works
# Installs the FL Studio bridge (device script + PianoRoll script) on the tower.
# Run by Billet-MCP-Suite-Setup.exe when "FL Studio" is ticked.
# Can also be run by hand from the bridge folder:
#   powershell -ExecutionPolicy Bypass -File Install-Billet-FL-Bridge.ps1
#
# What it does:
#   1. Finds FL Studio generally (FL Studio 2026/2025/2024/21, plus a
#      glob over C:\Program Files\Image-Line\FL Studio * - never one
#      hard-coded path). FL Studio is NEVER downloaded.
#   2. Finds FL's user-data folder (Documents\Image-Line\FL Studio,
#      OneDrive Documents variant, else creates the default) and copies
#      device_BilletMCPGateway.py into
#      Settings\Hardware\BilletMCPGateway\device_BilletMCPGateway.py and
#      Billet_PianoRoll.pyscript into
#      Settings\Piano roll scripts\Billet_PianoRoll.pyscript, then
#      verifies both copies (file hash).
#   3. Tries to install loopMIDI (winget, official package
#      TobiasErichsen.loopMIDI) if it is not already installed.
#      loopMIDI is the free virtual MIDI port the device script needs.
#      If winget cannot install it, the script WARNS with the official
#      download link instead of failing - the bridge files are still
#      installed; loopMIDI is a separate one-time download.
#
# Exit code: 0 = bridge files copied and verified. 1 = copy failed or
# FL Studio not found - the installer shows a visible warning with the
# log path and never claims it worked.
# Log: $env:LOCALAPPDATA\Billet Audio Works\MCP\logs\install-fl-*.log

param(
    [string]$SourceDir = $PSScriptRoot
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)

$ErrorActionPreference = "Stop"
$logDir = Join-Path $env:LOCALAPPDATA "Billet Audio Works\MCP\logs"
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$logFile = Join-Path $logDir "install-fl-$stamp.log"
$latestFile = Join-Path $logDir "install-fl-latest.txt"
$logFile | Out-File -FilePath $latestFile -Encoding utf8

function Log($msg) {
    $line = "$(Get-Date -Format 'HH:mm:ss') $msg"
    $line | Tee-Object -FilePath $logFile -Append | Out-Null
    Write-Host $line
}

Log "Billet FL Studio bridge install - source: $SourceDir"
$ok = $true

# --- 1. Find FL Studio (generally) ---
$checked = @()
$flExe = $null
foreach ($cand in @(
    "C:\Program Files\Image-Line\FL Studio 2026\FL64.exe",
    "C:\Program Files\Image-Line\FL Studio 2025\FL64.exe",
    "C:\Program Files\Image-Line\FL Studio 2024\FL64.exe",
    "C:\Program Files\Image-Line\FL Studio 21\FL64.exe",
    "C:\Program Files (x86)\Image-Line\FL Studio 21\FL64.exe",
    "$env:LOCALAPPDATA\Image-Line\FL Studio 2026\FL64.exe"
)) {
    $checked += $cand
    if (-not $flExe -and (Test-Path $cand)) { $flExe = $cand }
}
if (-not $flExe) {
    # General fallback: any FL64.exe under C:\Program Files\Image-Line.
    try {
        $found = Get-ChildItem -Path "C:\Program Files\Image-Line" -Recurse -Filter "FL64.exe" -ErrorAction Stop |
            Select-Object -First 1
        if ($found) { $flExe = $found.FullName }
    } catch { }
}
if ($flExe) { Log "OK: FL Studio found at $flExe" }
else {
    Log "NOT FOUND: FL Studio was not found. Checked:"
    $checked | ForEach-Object { Log "  - $_" }
    Log "Install FL Studio first (the Billet installer never downloads it), then re-run setup with FL Studio ticked."
    $ok = $false
}

# --- 2. Copy the bridge files into FL's user-data folder ---
$deviceSrc = Join-Path $SourceDir "device_BilletMCPGateway.py"
$prSrc = Join-Path $SourceDir "Billet_PianoRoll.pyscript"
foreach ($f in @($deviceSrc, $prSrc)) {
    if (-not (Test-Path $f)) { Log "MISSING: $f"; $ok = $false }
}
if ($ok) {
    $userData = $null
    foreach ($cand in @(
        "$env:USERPROFILE\Documents\Image-Line\FL Studio",
        "$env:USERPROFILE\OneDrive\Documents\Image-Line\FL Studio"
    )) {
        if (Test-Path $cand) { $userData = $cand; break }
    }
    if (-not $userData) {
        $userData = "$env:USERPROFILE\Documents\Image-Line\FL Studio"
        Log "NOTE: no existing FL user-data folder found - creating the default at $userData"
        Log "If your FL user-data folder lives elsewhere, FL Studio > Options > File settings shows where - copy the two files there instead."
    }
    $copies = @(
        @{ Src = $deviceSrc; Dest = (Join-Path $userData "Settings\Hardware\BilletMCPGateway\device_BilletMCPGateway.py") },
        @{ Src = $prSrc; Dest = (Join-Path $userData "Settings\Piano roll scripts\Billet_PianoRoll.pyscript") }
    )
    foreach ($c in $copies) {
        try {
            New-Item -ItemType Directory -Force -Path (Split-Path $c.Dest -Parent) | Out-Null
            Copy-Item -Path $c.Src -Destination $c.Dest -Force
            $h1 = (([BitConverter]::ToString([System.Security.Cryptography.SHA256]::Create().ComputeHash([System.IO.File]::ReadAllBytes($c.Src)))) -replace '-','')
            $h2 = (([BitConverter]::ToString([System.Security.Cryptography.SHA256]::Create().ComputeHash([System.IO.File]::ReadAllBytes($c.Dest)))) -replace '-','')
            if ($h1 -eq $h2) { Log "OK: installed and verified: $($c.Dest)" }
            else { Log "MISMATCH: copied file hash does not match the source: $($c.Dest)"; $ok = $false }
        } catch {
            Log "COPY FAILED ($($c.Dest)): $($_.Exception.Message)"
            $ok = $false
        }
    }
}

# --- 3. loopMIDI (virtual MIDI port "FL MCP") ---
$loopExe = $null
foreach ($cand in @(
    "$env:ProgramFiles\loopMIDI\loopMIDI.exe",
    "${env:ProgramFiles(x86)}\loopMIDI\loopMIDI.exe",
    "$env:LOCALAPPDATA\Programs\loopMIDI\loopMIDI.exe"
)) {
    if (Test-Path $cand) { $loopExe = $cand; break }
}
if ($loopExe) {
    Log "OK: loopMIDI already installed at $loopExe"
} else {
    Log "loopMIDI not found - trying winget (official package TobiasErichsen.loopMIDI)..."
    try {
        winget install -e --id TobiasErichsen.loopMIDI --accept-source-agreements --accept-package-agreements --silent | Out-Null
        if ($LASTEXITCODE -eq 0) { Log "OK: loopMIDI installed via winget." }
        else { throw "winget exit code $LASTEXITCODE" }
    } catch {
        Log "WARNING: loopMIDI could not be installed automatically ($($_.Exception.Message))."
        Log "Install it by hand (free, 2 minutes): https://www.tobias-erichsen.de/software/loopmidi.html - download the zip, run loopMIDISetup.exe. Then open loopMIDI and create a port named 'FL MCP'. Full steps: mcp\bridges\flstudio\LOOPMIDI_SETUP.md."
        Log "The FL bridge files above are still installed - loopMIDI is a separate one-time download, not a failure of this install."
    }
}

# --- One step left ---
Log "----"
Log "ONE STEP LEFT (Fast, once, in FL Studio): open loopMIDI, create a port named 'FL MCP' and leave loopMIDI running; FL Studio > Options > MIDI settings - enable the 'FL MCP' port and set its Controller type to BilletMCPGateway; restart FL Studio."
Log "Test from the gateway folder: run flstudio_status, then flstudio_project_info - expect the open project back. Full steps: mcp\bridges\flstudio\LOOPMIDI_SETUP.md."
Log "Log: $logFile"
if ($ok) { Log "RESULT: FL Studio bridge installed."; exit 0 }
Log "RESULT: FL Studio bridge NOT fully installed - see above."
exit 1
