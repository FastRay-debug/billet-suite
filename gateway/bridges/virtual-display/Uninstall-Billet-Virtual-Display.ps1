# Uninstall-Billet-Virtual-Display.ps1 - Billet MCP Suite Setup v1.3.5
# Removes the Virtual Display Driver installed by
# Install-Billet-Virtual-Display.ps1, cleanly and best-effort:
#   1. Removes the Root\MttVDD device node (vdd_device.exe remove,
#      compiled on the spot with in-box csc.exe; devcon fallback).
#   2. Deletes the driver package from the driver store
#      (pnputil /delete-driver oemNN.inf /uninstall, found via
#      pnputil /enum-drivers - only the MttVDD package, nothing else).
#   3. Removes the staged driver files in C:\VirtualDisplayDriver
#      ONLY if that folder holds nothing but our staged driver files
#      and settings - if the user installed Virtual Driver Control
#      there, it is left alone and the log says so.
#   4. Leaves the SignPath cert in TrustedPublisher alone (removing
#      a trusted-publisher cert can break other SignPath-signed
#      software) - the log says so plainly.
# Your real monitor, GPU driver and projects are never touched.
# Exit 0 = removed (or was not there), 1 = partial (see log),
# 5 = not admin. PS 5.1 compatible, ASCII only.
param(
    [string]$LogPath = '',
    [switch]$NonInteractive
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)

$ErrorActionPreference = 'Continue'
$script:LogFile = $LogPath
if (-not $script:LogFile) {
    $base = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { [System.IO.Path]::GetTempPath() }
    $logDir = Join-Path $base 'Billet Audio Works\MCP\logs'
    try { New-Item -ItemType Directory -Path $logDir -Force | Out-Null } catch { }
    $script:LogFile = Join-Path $logDir ("virtual-display-uninstall-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
}
function Write-VdLog  { param([string]$Text) $line = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $Text; Write-Host $line; try { Add-Content -Path $script:LogFile -Value $line -Encoding Ascii -ErrorAction SilentlyContinue } catch { } }
function Write-VdOk   { param([string]$Text) Write-VdLog "[OK] $Text" }
function Write-VdWarn { param([string]$Text) Write-VdLog "[WARN] $Text" }
function Write-VdInfo { param([string]$Text) Write-VdLog "[INFO] $Text" }

Write-VdLog 'Billet virtual display uninstaller - removing the Virtual Display Driver.'
Write-VdLog "Log: $($script:LogFile)"
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { Write-VdWarn 'Not running as administrator - the driver cannot be removed without admin.'; exit 5 }
$partial = $false
$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ('Billet-VDD-Uninstall-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
try { New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null } catch { }

# 1. Remove the device node.
$helperSrc = Join-Path $PSScriptRoot 'vdd_device.cs'
if (-not (Test-Path $helperSrc)) {
    $alt = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\mcp\bridges\virtual-display\vdd_device.cs'
    if (Test-Path $alt) { $helperSrc = $alt }
}
$removed = $false
$csc = $null
foreach ($cand in @("$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\csc.exe", "$env:SystemRoot\Microsoft.NET\Framework\v4.0.30319\csc.exe")) {
    if (Test-Path $cand) { $csc = $cand; break }
}
if ($csc -and (Test-Path $helperSrc)) {
    $helperExe = Join-Path $tmpDir 'vdd_device.exe'
    & $csc /nologo /out:$helperExe $helperSrc 2>&1 | Out-Null
    if (Test-Path $helperExe) {
        $hOut = & $helperExe remove 2>&1
        Write-VdInfo "vdd_device: $hOut"
        if ($LASTEXITCODE -eq 0) { $removed = $true }
    }
}
if (-not $removed) {
    try {
        $devs = Get-PnpDevice -Class Display -ErrorAction SilentlyContinue | Where-Object { "$($_.FriendlyName) $($_.InstanceId)" -match 'MttVDD|Virtual Display Driver' }
        foreach ($d in $devs) {
            try { $d | Remove-PnpDevice -Confirm:$false -ErrorAction Stop; Write-VdInfo "Removed device $($d.FriendlyName) via Remove-PnpDevice."; $removed = $true } catch { Write-VdWarn "Remove-PnpDevice failed for $($d.FriendlyName): $($_.Exception.Message)" }
        }
    } catch { }
}
if (-not $removed) { Write-VdWarn 'No Virtual Display Driver device node was found to remove (it may already be gone).' } else { Write-VdOk 'Virtual display device node removed.' }

# 2. Delete the driver package from the driver store (MttVDD only).
try {
    $enum = & pnputil.exe /enum-drivers 2>&1
    $oem = $null
    $lines = @($enum)
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match 'Published Name\s*:\s*(oem\d+\.inf)') { $cur = $Matches[1] }
        if ($lines[$i] -match 'Original Name\s*:\s*MttVDD\.inf') { $oem = $cur }
    }
    if ($oem) {
        $del = & pnputil.exe /delete-driver $oem /uninstall 2>&1
        Write-VdInfo "pnputil /delete-driver $oem : $del"
        if ($LASTEXITCODE -eq 0) { Write-VdOk "Driver package $oem removed from the driver store." } else { Write-VdWarn "Could not delete driver package $oem (exit $LASTEXITCODE) - it may still be in use; reboot and re-run this script."; $partial = $true }
    } else {
        Write-VdInfo 'No MttVDD driver package found in the driver store (already removed, or installed another way).'
    }
} catch {
    Write-VdWarn "pnputil /enum-drivers failed: $($_.Exception.Message)"; $partial = $true
}

# 3. Staged files: remove C:\VirtualDisplayDriver only if it holds
# nothing but our staged driver + settings. Virtual Driver Control
# (if the user installed it there) is left alone, and the log says so.
$stageDir = 'C:\VirtualDisplayDriver'
if (Test-Path $stageDir) {
    $children = @(Get-ChildItem -Path $stageDir -ErrorAction SilentlyContinue)
    $names = @($children | ForEach-Object { $_.Name })
    $foreign = @($names | Where-Object { $_ -notin @('MttVDD.inf', 'MttVDD.dll', 'mttvdd.cat', 'vdd_settings.xml', 'vdd_device.cs') })
    if ($foreign.Count -eq 0) {
        try { Remove-Item -Path $stageDir -Recurse -Force -ErrorAction Stop; Write-VdOk "Removed staged driver folder $stageDir." } catch { Write-VdWarn "Could not remove $stageDir : $($_.Exception.Message)"; $partial = $true }
    } else {
        Write-VdInfo "$stageDir also holds $($foreign -join ', ') - left alone (probably Virtual Driver Control). Remove it by hand if you want it gone."
    }
}
Write-VdInfo 'The SignPath signer cert was left in TrustedPublisher on purpose - removing it can break other SignPath-signed software.'
if ($partial) { Write-VdWarn 'Uninstall finished PARTIALLY - see the warnings above.'; exit 1 }
Write-VdOk 'Virtual Display Driver removed. Remote Control screenshots will go black again when the monitor is off, until a virtual display (or a real monitor) is back.'
exit 0
