# Start-Editor-After-Install.ps1 - Billet Audio Works Quick Editor v1.0.14
# TOP RULE (2026-12-10, Fast, voice call): this software must NEVER get stuck, die, or do anything weird.
# It should ALWAYS be able to continue, and just work. Every step gets a timeout, logs the real reason,
# and continues with the rest - never hang forever, never exit 1 on a first failure, never grey out Cancel,
# never die silently, never pretend success.
# v1.0.14: NEW - same pattern as Billet MCP Suite Setup v1.3.1 Start-After-Install.ps1. Before this, the
# editor was started by Install-Billet-Editor.ps1 with a bare Start-Process (no PID, no verify, no log),
# the finish page had no start box, and Setup.exe /S /NoStart STILL opened the editor (NSIS never read
# /NoStart from the command line - SecStartNow is selected by default in /S runs). Now the start is
# owned here: finish-page box (checked by default) + silent path (same ON default, /NoStart to skip).
# Called by the finish page of Billet-Quick-Editor-Setup.exe, ONLY when the
# matching box was ticked (CHECKED by default, untick to skip), and by
# StartAfterInstallSilent in /S runs (same default: start, unless
# /NoStart was passed, or /StartEditor was passed to force it).
#   -StartEditor: starts Billet Quick Editor (BilletQuickEditor.ps1, hidden).
# Never fails the install: every step is try/catch, everything is logged
# to logs\finish-start.log, and this script always exits 0. Never shows
# a pop-up, never waits for input, never logs a token value (the Editor
# has no token of its own - the Billet MCP Gateway token lives in
# the gateway, not here). If the editor is already running, it is used
# as-is and no second copy is started. No host app needs to be open.
# ASCII only, PowerShell 5.1 compatible.
param(
    [switch]$StartEditor,
    [switch]$NonInteractive,
    [switch]$Silent
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Continue'
$installDir = $PSScriptRoot
if (-not $installDir) { $installDir = Split-Path -Parent $MyInvocation.MyCommand.Path }
$logDir = $null
if ($env:LOCALAPPDATA) { $logDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Editor\logs' }
if (-not $logDir) { $logDir = $env:TEMP }
if (-not $logDir) { $logDir = [System.IO.Path]::GetTempPath() }
try { New-Item -ItemType Directory -Force -Path $logDir | Out-Null } catch { }
$logFile = Join-Path $logDir 'finish-start.log'
function Log($m) {
    $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $m"
    try { Add-Content -Path $logFile -Value $line -Encoding ascii -ErrorAction Stop } catch { }
    Write-Host $line
}
function Test-EditorRunning {
    try {
        $procs = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
            Where-Object { $_.CommandLine -like '*BilletQuickEditor.ps1*' })
        if ($procs.Count -ge 1) { return $procs[0].ProcessId }
    } catch { }
    return $null
}
function Get-AntivirusHint {
    # ANTIVIRUS DETECTION (v1.0.14, same as Billet MCP Suite v1.3.1): cannot be fixed
    # in code - detect it plainly. Returns '' or a whitelist hint. Same
    # checks as the installer, kept small here because this helper must
    # never throw or hang (it always exits 0).
    $why = @()
    $editorPs1 = Join-Path $installDir 'BilletQuickEditor.ps1'
    $enginePy = Join-Path $installDir 'BilletQuickEditor-Engine.py'
    if ((Test-Path $editorPs1) -and (-not (Test-Path $enginePy))) { $why += 'editor GUI is there but the engine (BilletQuickEditor-Engine.py) is gone' }
    if ((Test-Path $enginePy) -and (-not (Test-Path $editorPs1))) { $why += 'engine is there but the editor GUI (BilletQuickEditor.ps1) is gone' }
    try {
        if (Get-Command Get-MpThreatDetection -ErrorAction SilentlyContinue) {
            $hits = @(Get-MpThreatDetection -ErrorAction SilentlyContinue | Where-Object { ($_.Resources -join ' ') -match 'Billet|python' })
            if ($hits.Count -gt 0) { $why += "Windows Defender recorded $($hits.Count) detection(s) for a Billet / Python path" }
        }
    } catch { }
    if ($why.Count -eq 0) { return '' }
    return 'ANTIVIRUS SUSPECTED: ' + ($why -join '; ') + '. False positive - whitelist ' + $installDir + ' and ' + (Join-Path $env:LOCALAPPDATA 'Billet Audio Works') + ' in Windows Security > Virus and threat protection > Exclusions, then run Billet-Quick-Editor-Setup.exe again (or restore from Protection history > Quarantine).'
}
Log '--- Start-Editor-After-Install v1.0.14 ---'
Log "StartEditor=$StartEditor Silent=$Silent InstallDir=$installDir"
if ($Silent) { Log 'Silent mode: finish page never showed, so this is the silent start (same ON default as interactive, /NoStart to skip).' }
if ($StartEditor) {
    $editorPs1 = Join-Path $installDir 'BilletQuickEditor.ps1'
    if (-not (Test-Path $editorPs1)) { Log 'Editor: not installed (BilletQuickEditor.ps1 missing) - skipped, nothing started.' }
    else {
        $alreadyPid = Test-EditorRunning
        if ($alreadyPid) { Log "Editor: already running (PID $alreadyPid) - using it, not starting a second copy." }
        else {
            try {
                $psi = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
                if (-not (Test-Path $psi)) { $psi = 'powershell.exe' }
                $p = Start-Process -FilePath $psi -ArgumentList @('-STA','-NoProfile','-WindowStyle','Hidden','-ExecutionPolicy','Bypass','-File',"`"$editorPs1`"") -WindowStyle Hidden -PassThru -ErrorAction Stop
                Log "Editor: started (PID $($p.Id))."
                Start-Sleep -Seconds 2
                $nowPid = Test-EditorRunning
                if ($nowPid) { Log "Editor: running after start (PID $nowPid)." }
                else {
                    Log 'Editor: started, but no BilletQuickEditor.ps1 process is running 2 seconds later - it may have closed at once. Check the install log, or start it from the Desktop / Start Menu shortcut.'
                    $avHint = Get-AntivirusHint
                    if ($avHint) { Log $avHint }
                }
            } catch {
                Log "Editor: FAILED to start: $($_.Exception.Message)"
                $avHint = Get-AntivirusHint
                if ($avHint) { Log $avHint }
            }
        }
    }
}
Log '--- Start-Editor-After-Install done (exit 0, never fails the install) ---'
exit 0
