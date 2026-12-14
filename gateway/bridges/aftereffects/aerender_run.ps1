# aerender_run.ps1
# ============================================================================
# Billet Audio Works - aerender wrapper for After Effects headless renders.
#
# Finds aerender.exe GENERALLY (never one hard-coded path), then renders a
# comp from a .aep project without opening the After Effects UI.
#
# Usage:
#   .\aerender_run.ps1 -Project "C:\Rap Tyght\MyProject.aep" `
#                      -Comp "My Comp" `
#                      -Output "C:\Rap Tyght\exports\MyComp.mov"
#
# Optional:
#   -AerenderPath   exact aerender.exe (manual fallback if detection misses)
#   -StartFrame / -EndFrame   frame range (default: whole comp)
#   -LogDir         where the numbered log goes
#                   (default %LOCALAPPDATA%\Billet Audio Works\MCP\logs)
#
# Detection order (first hit wins, every check is logged):
#   1. -AerenderPath, if given and it exists
#   2. Registry HKLM\SOFTWARE\Adobe\After Effects (both 64-bit and 32-bit
#      views) - InstallPath / ApplicationPath values, 2019-2026
#   3. C:\Program Files\Adobe\Adobe After Effects 2019..2026\Support Files\
#      (plus "Adobe After Effects CC 2019" - the tower's install, 2026-12-09)
#   4. C:\Program Files (x86)\Adobe\Adobe After Effects *\Support Files\
#   5. Any aerender.exe under C:\Program Files\Adobe\Adobe After Effects *
#      (Get-ChildItem scan, newest version first)
#   6. aerender on PATH
#
# If nothing is found it prints every path that was checked and exits 1 -
# it never pretends the render worked.
# ============================================================================
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Project,
    [Parameter(Mandatory = $true)][string]$Comp,
    [Parameter(Mandatory = $true)][string]$Output,
    [string]$AerenderPath = "",
    [int]$StartFrame = -1,
    [int]$EndFrame = -1,
    [string]$LogDir = ""
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)

$ErrorActionPreference = "Stop"
$script:Checked = @()
$script:Step = 0

function Write-Step {
    param([string]$Message)
    $script:Step++
    $line = "aerender-{0:D3} {1}" -f $script:Step, $Message
    Write-Host $line
    if ($script:LogFile) { Add-Content -LiteralPath $script:LogFile -Value $line }
}

# --- Log setup ---------------------------------------------------------------
if ([string]::IsNullOrWhiteSpace($LogDir)) {
    $LogDir = Join-Path $env:LOCALAPPDATA "Billet Audio Works\MCP\logs"
}
if (-not (Test-Path -LiteralPath $LogDir)) {
    New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
}
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$script:LogFile = Join-Path $LogDir ("aerender-{0}.log" -f $stamp)

# --- Find aerender.exe -------------------------------------------------------
function Find-Aerender {
    param([string]$ManualPath)

    if ($ManualPath -and (Test-Path -LiteralPath $ManualPath)) {
        Write-Step "Manual path given and exists: $ManualPath"
        return $ManualPath
    }
    if ($ManualPath) {
        $script:Checked += "manual path (missing): $ManualPath"
    }

    # Registry, both views, 2019-2026.
    $regRoots = @(
        "HKLM:\SOFTWARE\Adobe\After Effects",
        "HKLM:\SOFTWARE\WOW6432Node\Adobe\After Effects"
    )
    foreach ($root in $regRoots) {
        if (-not (Test-Path $root)) { $script:Checked += "registry (absent): $root"; continue }
        $versions = Get-ChildItem $root -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending
        foreach ($ver in $versions) {
            foreach ($prop in @("InstallPath", "ApplicationPath")) {
                $val = (Get-ItemProperty -LiteralPath $ver.PSPath -Name $prop -ErrorAction SilentlyContinue).$prop
                if ($val) {
                    $cand = Join-Path $val "aerender.exe"
                    if (Test-Path -LiteralPath $cand) {
                        Write-Step "Found via registry $root\$($ver.PSChildName) ($prop): $cand"
                        return $cand
                    }
                    $script:Checked += "registry $root\$($ver.PSChildName) ($prop): $cand (missing)"
                }
            }
        }
    }

    # Program Files candidates, newest first. "CC 2019" is the folder name
    # for After Effects CC 2019 (the tower's install, 2026-12-09) - it does
    # not follow the "Adobe After Effects YYYY" pattern.
    $names = @("Adobe After Effects 2026", "Adobe After Effects 2025",
               "Adobe After Effects 2024", "Adobe After Effects 2023",
               "Adobe After Effects 2022", "Adobe After Effects 2021",
               "Adobe After Effects 2020", "Adobe After Effects CC 2019")
    $pfRoots = @($env:ProgramFiles, ${env:ProgramFiles(x86)})
    foreach ($pf in $pfRoots) {
        if (-not $pf) { continue }
        foreach ($n in $names) {
            $cand = Join-Path $pf ("Adobe\$n\Support Files\aerender.exe")
            if (Test-Path -LiteralPath $cand) {
                Write-Step "Found via Program Files: $cand"
                return $cand
            }
            $script:Checked += $cand
        }
        # Any other version folder under Adobe After Effects *.
        $found = Get-ChildItem -Path (Join-Path $pf "Adobe") -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like "Adobe After Effects *" } |
            Sort-Object Name -Descending |
            ForEach-Object { Join-Path $_.FullName "Support Files\aerender.exe" } |
            Where-Object { Test-Path -LiteralPath $_ } |
            Select-Object -First 1
        if ($found) {
            Write-Step "Found via Program Files scan: $found"
            return $found
        }
    }

    # PATH.
    $onPath = (Get-Command aerender.exe -ErrorAction SilentlyContinue).Source
    if ($onPath) {
        Write-Step "Found on PATH: $onPath"
        return $onPath
    }
    $script:Checked += "aerender.exe on PATH (not found)"

    return $null
}

Write-Step "Billet aerender run - project='$Project' comp='$Comp' output='$Output'"

if (-not (Test-Path -LiteralPath $Project)) {
    Write-Step "ERROR: project file not found: $Project"
    exit 1
}

$aerender = Find-Aerender -ManualPath $AerenderPath
if (-not $aerender) {
    Write-Step "ERROR: aerender.exe not found. Everything checked:"
    foreach ($c in $script:Checked) { Write-Step "  checked: $c" }
    Write-Step "Fix: install After Effects 2019-2026, or pass -AerenderPath with the exact exe."
    exit 1
}

# --- Build the aerender command (argv, no shell string) ----------------------
$args = @("-project", $Project, "-comp", $Comp, "-output", $Output)
if ($StartFrame -ge 0) { $args += @("-s", "$StartFrame") }
if ($EndFrame -ge 0) { $args += @("-e", "$EndFrame") }
$args += @("-sound", "OFF")

$outDir = Split-Path -Parent $Output
if ($outDir -and -not (Test-Path -LiteralPath $outDir)) {
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
}

Write-Step "Running: `"$aerender`" $($args -join ' ')"
$proc = Start-Process -FilePath $aerender -ArgumentList $args `
    -NoNewWindow -Wait -PassThru -RedirectStandardOutput (Join-Path $LogDir ("aerender-out-{0}.log" -f $stamp)) `
    -RedirectStandardError (Join-Path $LogDir ("aerender-err-{0}.log" -f $stamp))

if ($proc.ExitCode -eq 0 -and (Test-Path -LiteralPath $Output)) {
    $size = (Get-Item -LiteralPath $Output).Length
    Write-Step "DONE: rendered '$Output' ($size bytes), aerender exit 0. Log: $script:LogFile"
    exit 0
}
else {
    Write-Step ("ERROR: aerender exit code {0}. Output file present: {1}. " -f $proc.ExitCode, (Test-Path -LiteralPath $Output)) +
        "See aerender-out/err logs in $LogDir"
    exit $proc.ExitCode
}
