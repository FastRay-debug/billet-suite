# Install-Billet-AE-Bridge.ps1
# ============================================================================
# Billet Audio Works - install the After Effects bridge on the tower.
#
# Run by the Billet MCP Suite installer (After Effects component ticked), or by
# hand from the mcp\bridges\aftereffects folder. It:
#   1. Finds AfterFX.exe GENERALLY (registry both views, Program Files
#      2019-2026 + CC 2019, PATH, manual -AfterFXPath) - never one path.
#   2. Copies billet_ae_bridge.jsx + run_ae_bridge.ps1 + aerender_run.ps1
#      to %LOCALAPPDATA%\Billet Audio Works\MCP\scripts\aftereffects\
#      (a gateway allowlist dir).
#   3. Verifies the copies exist and prints the ONE step Fast must do in
#      the app (Preferences > Scripting & Expressions > Allow Scripts to
#      Write Files and Access Network).
#
# Exit 0 = bridge files installed. Exit 1 = not installed, with every
# path checked printed. It never pretends the bridge is installed.
# Adobe apps are NEVER downloaded by this script - install After Effects
# from Creative Cloud first.
#
# Log: %LOCALAPPDATA%\Billet Audio Works\MCP\logs\install-ae-<stamp>.log,
# falling back to %TEMP%\Billet-AE-install-<stamp>.log if that folder
# cannot be written, so there is always a log even on failure.
# ============================================================================
[CmdletBinding()]
param(
    [string]$SourceDir = $PSScriptRoot,
    [string]$AfterFXPath = ""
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
    $script:LogFile = Join-Path $logDir ("install-ae-{0}.log" -f (Get-Date -Format "yyyyMMdd-HHmmss"))
    "" | Out-File -LiteralPath $script:LogFile -Encoding utf8
} catch {
    $logDir = $env:TEMP
    $script:LogFile = Join-Path $logDir ("Billet-AE-install-{0}.log" -f (Get-Date -Format "yyyyMMdd-HHmmss"))
}

function Write-Step {
    param([string]$Message)
    $script:Step++
    $line = "ae-install-{0:D3} {1}" -f $script:Step, $Message
    Write-Host $line
    try { Add-Content -LiteralPath $script:LogFile -Value $line } catch {}
}

Write-Step "Billet After Effects bridge install - source: $SourceDir - log: $($script:LogFile)"

function Find-AfterFX {
    param([string]$ManualPath)
    if ($ManualPath -and (Test-Path -LiteralPath $ManualPath)) {
        Write-Step "Manual path given and exists: $ManualPath"
        return $ManualPath
    }
    if ($ManualPath) { $script:Checked += "manual path (missing): $ManualPath" }
    foreach ($root in @("HKLM:\SOFTWARE\Adobe\After Effects", "HKLM:\SOFTWARE\WOW6432Node\Adobe\After Effects")) {
        if (-not (Test-Path $root)) { $script:Checked += "registry (absent): $root"; continue }
        foreach ($ver in (Get-ChildItem $root -ErrorAction SilentlyContinue | Sort-Object Name -Descending)) {
            foreach ($prop in @("InstallPath", "ApplicationPath")) {
                $val = (Get-ItemProperty -LiteralPath $ver.PSPath -Name $prop -ErrorAction SilentlyContinue).$prop
                if ($val) {
                    $cand = Join-Path $val "AfterFX.exe"
                    if (Test-Path -LiteralPath $cand) {
                        Write-Step "Found via registry $root\$($ver.PSChildName) ($prop): $cand"
                        return $cand
                    }
                    $script:Checked += "registry $root\$($ver.PSChildName) ($prop): $cand (missing)"
                }
            }
        }
    }
    $names = @("Adobe After Effects 2026", "Adobe After Effects 2025", "Adobe After Effects 2024",
               "Adobe After Effects 2023", "Adobe After Effects 2022", "Adobe After Effects 2021",
               "Adobe After Effects 2020", "Adobe After Effects CC 2019")
    foreach ($pf in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if (-not $pf) { continue }
        foreach ($n in $names) {
            $cand = Join-Path $pf ("Adobe\$n\Support Files\AfterFX.exe")
            if (Test-Path -LiteralPath $cand) {
                Write-Step "Found via Program Files: $cand"
                return $cand
            }
            $script:Checked += $cand
        }
        $found = Get-ChildItem -Path (Join-Path $pf "Adobe") -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like "Adobe After Effects *" } |
            Sort-Object Name -Descending |
            ForEach-Object { Join-Path $_.FullName "Support Files\AfterFX.exe" } |
            Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
        if ($found) {
            Write-Step "Found via Program Files scan: $found"
            return $found
        }
    }
    $onPath = (Get-Command AfterFX.exe -ErrorAction SilentlyContinue).Source
    if ($onPath) {
        Write-Step "Found on PATH: $onPath"
        return $onPath
    }
    $script:Checked += "AfterFX.exe on PATH (not found)"
    return $null
}

$afterFX = Find-AfterFX -ManualPath $AfterFXPath
if (-not $afterFX) {
    Write-Step "ERROR: AfterFX.exe not found. Everything checked:"
    foreach ($c in $script:Checked) { Write-Step "  checked: $c" }
    Write-Step "Fix: install After Effects (Creative Cloud - this installer never downloads Adobe apps), or pass -AfterFXPath with the exact exe."
    exit 1
}
Write-Step "After Effects found: $afterFX"

$dest = Join-Path $env:LOCALAPPDATA "Billet Audio Works\MCP\scripts\aftereffects"
if (-not (Test-Path -LiteralPath $dest)) {
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
}
$copied = @()
foreach ($file in @("billet_ae_bridge.jsx", "run_ae_bridge.ps1", "aerender_run.ps1")) {
    $src = Join-Path $SourceDir $file
    if (-not (Test-Path -LiteralPath $src)) {
        Write-Step "ERROR: bridge file missing from the installer: $src"
        Write-Step "Fix: re-run Billet-MCP-Suite-Setup.exe with the After Effects component ticked - the bridge files ship with it."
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

Write-Step "DONE: After Effects bridge installed ($($copied -join ', '))."
Write-Step "ONE STEP LEFT, IN AFTER EFFECTS (do this once): Edit > Preferences > Scripting & Expressions > turn ON 'Allow Scripts to Write Files and Access Network'. Without it the bridge cannot read its job file or write its result file, and every tool will say so instead of pretending it worked."
Write-Step "Then open After Effects with a project and try aftereffects_project_info - it must list your real comps."
exit 0
