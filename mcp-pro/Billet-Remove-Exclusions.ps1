# Billet Audio Works - take the Windows Defender exclusions back out on uninstall.
# Runs from the uninstaller, hidden. Does nothing unless a Billet installer really added
# the exclusions (HKCU\Software\Billet Audio Works\DefenderExclusions = 1) and no other
# Billet product that relies on them is still installed. Removing them needs admin, so
# Windows asks once (UAC); if that is declined the folders are listed in the log instead.
param([string]$Uninstalling = '')
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Stop'
$key = 'HKCU:\Software\Billet Audio Works'
$log = Join-Path $env:TEMP 'billet-remove-exclusions.log'
function Log([string]$t) { try { Add-Content -LiteralPath $log -Value ((Get-Date -Format s) + '  ' + $t) -Encoding ascii } catch { } }
try {
    $flag = (Get-ItemProperty -Path $key -Name 'DefenderExclusions' -ErrorAction SilentlyContinue).DefenderExclusions
    if ($flag -ne 1) { Log 'No Billet Defender exclusions were recorded - nothing to do.'; exit 0 }
    $products = @{ 'ResolveMCPBridge' = 'Billet MCP Suite'; 'BilletEditor' = 'Billet Quick Editor' }
    $still = @()
    foreach ($k in $products.Keys) {
        if ($k -eq $Uninstalling) { continue }
        if (Test-Path ("HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\" + $k)) { $still += $products[$k] }
    }
    if ($still.Count) { Log ('Kept the exclusions: still installed - ' + ($still -join ', ')); exit 0 }
    $folders = @((Join-Path $env:LOCALAPPDATA 'davinci-resolve-mcp'), (Join-Path $env:LOCALAPPDATA 'Billet Audio Works'))
    $list = ($folders | ForEach-Object { "'" + $_.Replace("'", "''") + "'" }) -join ','
    $cmd = "Remove-MpPreference -ExclusionPath @($list) -ErrorAction SilentlyContinue"
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
    $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    try {
        $p = Start-Process -FilePath $ps -ArgumentList '-NoProfile', '-WindowStyle', 'Hidden', '-EncodedCommand', $enc -Verb RunAs -WindowStyle Hidden -PassThru
        if ($p.WaitForExit(120000) -and $p.ExitCode -eq 0) {
            Remove-ItemProperty -Path $key -Name 'DefenderExclusions' -ErrorAction SilentlyContinue
            Log ('Removed the Defender exclusions: ' + ($folders -join ' and '))
            exit 0
        }
        Log 'The removal did not finish (exit code or timeout).'
    } catch { Log ('Admin rights were declined or unavailable: ' + $_.Exception.Message) }
    Log ('Remove these by hand in Windows Security > Exclusions: ' + ($folders -join ' and '))
    exit 0
} catch { Log ('Could not run: ' + $_.Exception.Message); exit 0 }
