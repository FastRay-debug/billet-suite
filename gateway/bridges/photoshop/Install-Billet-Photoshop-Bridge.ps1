# Install-Billet-Photoshop-Bridge.ps1
# ============================================================================
# Billet Audio Works - install the Photoshop bridges on the tower.
#
# Run by the Billet MCP Suite installer (Photoshop component ticked), or by hand
# from the mcp\bridges\photoshop folder. It:
#   1. Finds Photoshop.exe GENERALLY (registry both views, Program Files
#      2022-2026, PATH, manual -PhotoshopPath) - never one path.
#   2. Copies billet_photoshop_bridge.jsx + run_photoshop_bridge.ps1 +
#      billet_photoshop_uxp.psjs to
#      %LOCALAPPDATA%\Billet Audio Works\MCP\scripts\photoshop\
#      (a gateway allowlist dir).
#   3. Verifies the copies exist and prints the ONE step Fast must do in
#      the app for the UXP bridge (load the .psjs in the UXP Developer
#      Tool - a .psjs does NOT run from File > Scripts). The ExtendScript
#      bridge needs no in-app step: Photoshop just has to be open.
#
# Exit 0 = bridge files installed. Exit 1 = not installed, with every
# path checked printed. It never pretends the bridge is installed.
# Adobe apps are NEVER downloaded by this script - install Photoshop
# from Creative Cloud first.
#
# Log: %LOCALAPPDATA%\Billet Audio Works\MCP\logs\install-photoshop-<stamp>.log,
# falling back to %TEMP%\Billet-Photoshop-install-<stamp>.log if that
# folder cannot be written, so there is always a log even on failure.
# ============================================================================
[CmdletBinding()]
param(
    [string]$SourceDir = $PSScriptRoot,
    [string]$PhotoshopPath = ""
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)

$ErrorActionPreference = "Stop"
$script:Checked = @()
$script:Step = 0

$logDir = Join-Path $env:LOCALAPPDATA "Billet Audio Works\MCP\logs"
try {
    if (-not (Test-Path -LiteralPath $logDir)) {
        New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    }
    $script:LogFile = Join-Path $logDir ("install-photoshop-{0}.log" -f (Get-Date -Format "yyyyMMdd-HHmmss"))
    "" | Out-File -LiteralPath $script:LogFile -Encoding utf8
} catch {
    $logDir = $env:TEMP
    $script:LogFile = Join-Path $logDir ("Billet-Photoshop-install-{0}.log" -f (Get-Date -Format "yyyyMMdd-HHmmss"))
}

function Write-Step {
    param([string]$Message)
    $script:Step++
    $line = "photoshop-install-{0:D3} {1}" -f $script:Step, $Message
    Write-Host $line
    try { Add-Content -LiteralPath $script:LogFile -Value $line } catch {}
}

Write-Step "Billet Photoshop bridge install - source: $SourceDir - log: $($script:LogFile)"

function Find-Photoshop {
    param([string]$ManualPath)
    if ($ManualPath -and (Test-Path -LiteralPath $ManualPath)) {
        Write-Step "Manual path given and exists: $ManualPath"
        return $ManualPath
    }
    if ($ManualPath) { $script:Checked += "manual path (missing): $ManualPath" }
    foreach ($root in @("HKLM:\SOFTWARE\Adobe\Photoshop", "HKLM:\SOFTWARE\WOW6432Node\Adobe\Photoshop")) {
        if (-not (Test-Path $root)) { $script:Checked += "registry (absent): $root"; continue }
        foreach ($ver in (Get-ChildItem $root -ErrorAction SilentlyContinue | Sort-Object Name -Descending)) {
            foreach ($prop in @("ApplicationPath", "InstallPath")) {
                $val = (Get-ItemProperty -LiteralPath $ver.PSPath -Name $prop -ErrorAction SilentlyContinue).$prop
                if ($val) {
                    $cand = Join-Path $val "Photoshop.exe"
                    if (Test-Path -LiteralPath $cand) {
                        Write-Step "Found via registry $root\$($ver.PSChildName) ($prop): $cand"
                        return $cand
                    }
                    $script:Checked += "registry $root\$($ver.PSChildName) ($prop): $cand (missing)"
                }
            }
        }
    }
    $names = @("Adobe Photoshop 2026", "Adobe Photoshop 2025", "Adobe Photoshop 2024",
               "Adobe Photoshop 2023", "Adobe Photoshop 2022")
    foreach ($pf in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if (-not $pf) { continue }
        foreach ($n in $names) {
            $cand = Join-Path $pf ("Adobe\$n\Photoshop.exe")
            if (Test-Path -LiteralPath $cand) {
                Write-Step "Found via Program Files: $cand"
                return $cand
            }
            $script:Checked += $cand
        }
        $found = Get-ChildItem -Path (Join-Path $pf "Adobe") -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like "Adobe Photoshop *" } |
            Sort-Object Name -Descending |
            ForEach-Object { Join-Path $_.FullName "Photoshop.exe" } |
            Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
        if ($found) {
            Write-Step "Found via Program Files scan: $found"
            return $found
        }
    }
    $onPath = (Get-Command Photoshop.exe -ErrorAction SilentlyContinue).Source
    if ($onPath) {
        Write-Step "Found on PATH: $onPath"
        return $onPath
    }
    $script:Checked += "Photoshop.exe on PATH (not found)"
    return $null
}

$photoshop = Find-Photoshop -ManualPath $PhotoshopPath
if (-not $photoshop) {
    Write-Step "ERROR: Photoshop.exe not found. Everything checked:"
    foreach ($c in $script:Checked) { Write-Step "  checked: $c" }
    Write-Step "Fix: install Photoshop (Creative Cloud - this installer never downloads Adobe apps), or pass -PhotoshopPath with the exact exe."
    exit 1
}
Write-Step "Photoshop found: $photoshop"

$dest = Join-Path $env:LOCALAPPDATA "Billet Audio Works\MCP\scripts\photoshop"
if (-not (Test-Path -LiteralPath $dest)) {
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
}
$copied = @()
foreach ($file in @("billet_photoshop_bridge.jsx", "run_photoshop_bridge.ps1", "billet_photoshop_uxp.psjs")) {
    $src = Join-Path $SourceDir $file
    if (-not (Test-Path -LiteralPath $src)) {
        Write-Step "ERROR: bridge file missing from the installer: $src"
        Write-Step "Fix: re-run Billet-MCP-Suite-Setup.exe with the Photoshop component ticked - the bridge files ship with it."
        exit 1
    }
    Copy-Item -LiteralPath $src -Destination (Join-Path $dest $file) -Force
    $ok = Test-Path -LiteralPath (Join-Path $dest $file)
    Write-Step "Copied $file -> $dest (verified present: $ok)"
    if (-not $ok) {
        Write-Step "ERROR: copy of $file did not land in $dest"
        exit 1
    }
    $copied += $file
}

Write-Step "DONE: Photoshop bridges installed ($($copied -join ', '))."
Write-Step "ExtendScript bridge: no in-app step - just open Photoshop and try photoshop_document_info (open a document first)."
Write-Step "ONE STEP LEFT, FOR GENERATIVE FILL ONLY (UXP bridge): in Photoshop, open the UXP Developer Tool and load billet_photoshop_uxp.psjs from $dest. A .psjs does NOT run from File > Scripts. Generative Fill also needs Creative Cloud sign-in and Firefly credits - it spends credits on every use."
exit 0
