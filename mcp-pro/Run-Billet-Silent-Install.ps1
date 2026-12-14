# Run-Billet-Silent-Install.ps1 - Billet Audio Works
# REMOTE-TEST ENTRY POINT (v1.2.6 Pro / v1.0.11 Editor, 2026-12-10, Fast:
# "build that and you can use it to test and control things after that?").
#
# Runs Billet-MCP-Suite-Setup.exe or Billet-Editor-Setup.exe SILENTLY (/S) and
# returns the result as JSON: exit code, install log path, log tail,
# skipped steps and failed steps. No GUI, no pop-ups, no clicks.
#
# HOW MUSE RUNS IT (the Studio bridge cannot execute caller code, so
# there are two honest routes - neither fakes a remote launch):
#   1. Billet MCP Gateway (port 8001), once it is installed and
#      reachable: app_launch / app_open the runner, or run it through
#      the gateway. That is the route that lets Muse drive it directly.
#   2. Studio script: Billet-Test-Silent-Install.py (shipped in the
#      Billet MCP Suite installer) - Muse installs it via the bridge
#      script_plugin, Fast clicks Workspace > Scripts > Utility >
#      Billet-Test-Silent-Install once in Studio, and it launches this
#      runner detached. Muse then reads silent-result.json.
#   3. Any PowerShell session on the tower can also run it directly:
#      powershell -NoProfile -ExecutionPolicy Bypass -File
#      Run-Billet-Silent-Install.ps1 -Product Pro
#
# SILENT MEANS SILENT: Setup.exe /S shows no pages and no pop-ups.
# Failed steps do NOT abort and do NOT exit 1 on a first failure -
# they log the real error + official download link, auto-continue
# with a warning, and are listed [SKIPPED] in the summary and here.
# Exit code is 0 when the installer finishes (even with skipped
# steps); non-zero only if the user chose Abort (impossible in
# silent mode) or PowerShell could not be launched at all.
# ASCII only, PowerShell 5.1 compatible. No token values ever printed.
param(
    [ValidateSet('Pro', 'Editor')]
    [string]$Product = 'Pro',
    [string]$SetupExe,
    [int]$TimeoutMinutes = 30,
    [switch]$NoStart,
    [switch]$StartRemote,
    [switch]$StartServer,
    # v1.3.5 BRIDGE PORT: -BridgePort NNN sets the Billet MCP Suite bridge
    # port for a silent install (default 8000; invalid / reserved is
    # warned about in the install log and 8000 is kept, never an abort).
    [int]$BridgePort = 0
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Stop'

$products = @{
    # v1.3.12: LogsFolder is the real install folder name (was Get-BilletLogsDir -ProductName 'Pro',
    # which looked in 'Billet Audio Works\Pro\logs' - a folder that never exists - so no log was ever found).
    Pro    = @{ SetupName = 'Billet-MCP-Suite-Setup.exe'; Version = '1.3.14'; LogsFolder = 'Billet Pro' }
    Editor = @{ SetupName = 'Billet-Quick-Editor-Setup.exe'; Version = '1.0.27'; LogsFolder = 'Editor' }
}
$info = $products[$Product]
function Get-BilletLogsDir {
    # Join-Path throws on a null path, so never build the logs dir
    # from $env:LOCALAPPDATA at load time - fall back to
    # USERPROFILE\AppData\Local, then %TEMP%, so a missing env var
    # is a clear error later, not a crash before anything runs.
    param([string]$ProductName)
    $base = $env:LOCALAPPDATA
    if (-not $base -and $env:USERPROFILE) { $base = Join-Path $env:USERPROFILE 'AppData\Local' }
    if (-not $base) { $base = $env:TEMP }
    if (-not $base) { $base = [System.IO.Path]::GetTempPath() }
    return (Join-Path $base "Billet Audio Works\$ProductName\logs")
}
$info.LogsDir = Get-BilletLogsDir -ProductName $info.LogsFolder

function Find-SetupExe {
    param([string]$Wanted, [string]$Given)
    if ($Given -and (Test-Path $Given)) { return (Resolve-Path $Given).Path }
    if ($Given) { throw "Setup.exe not found at the path given: $Given" }
    # Join-Path throws on a null path, so build the search list only
    # from env vars that are actually set - a missing env var must be a
    # clear 'not found' error, not a crash before anything runs.
    $places = @($PSScriptRoot)
    if ($env:USERPROFILE) { $places += (Join-Path $env:USERPROFILE 'Downloads'); $places += (Join-Path $env:USERPROFILE 'Desktop') }
    if ($env:LOCALAPPDATA) { $places += (Join-Path $env:LOCALAPPDATA 'Billet Audio Works') }
    foreach ($dir in $places) {
        if (-not $dir -or -not (Test-Path $dir)) { continue }
        $found = @(Get-ChildItem -Path $dir -Filter $Wanted -Recurse -Depth 2 -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1)
        if ($found.Count -gt 0) { return $found[0].FullName }
    }
    throw "Setup.exe not found: looked for $Wanted in Downloads, Desktop, the script folder and Billet Audio Works. Download the approved build first, then run this script again."
}

function Get-LogPath {
    param([string]$LogsDir)
    for ($i = 0; $i -lt 12; $i++) {
        $pointer = Join-Path $LogsDir 'install-latest.txt'
        if (Test-Path $pointer) {
            $name = (Get-Content $pointer -Raw -ErrorAction SilentlyContinue).Trim()
            if ($name) {
                $p = Join-Path $LogsDir $name
                if (Test-Path $p) { return $p }
            }
        }
        Start-Sleep -Seconds 5
    }
    return $null
}

$setupPath = Find-SetupExe -Wanted $info.SetupName -Given $SetupExe
Write-Host "SILENT TEST: $Product v$($info.Version) - running $setupPath /S (timeout ${TimeoutMinutes}m, no pop-ups, no clicks)."
$setupArgs = @('/S')
if ($NoStart) { $setupArgs += '/NoStart' }
if ($BridgePort -ne 0) { $setupArgs += "/BridgePort=$BridgePort" }
if ($StartRemote) { $setupArgs += '/StartRemote' }
if ($StartServer) { $setupArgs += '/StartServer' }
Write-Host "SILENT ARGS: $($setupArgs -join ' ') (default: Remote Control + server start, unless -NoStart)"
$proc = Start-Process -FilePath $setupPath -ArgumentList $setupArgs -PassThru -ErrorAction Stop
$null = $proc.Handle  # v1.3.12: cache the handle, or ExitCode comes back blank on PS 5.1
$finished = $proc.WaitForExit($TimeoutMinutes * 60 * 1000)
$exitCode = $null
$timedOut = $false
if ($finished) { $exitCode = $proc.ExitCode } else { $timedOut = $true }

$logPath = Get-LogPath -LogsDir $info.LogsDir
$tail = @()
$skipped = @()
$failed = @()
if ($logPath) {
    $lines = @(Get-Content $logPath -ErrorAction SilentlyContinue)
    $tail = @($lines | Select-Object -Last 40 | ForEach-Object { $_ -replace '[^\x00-\x7F]', '?' })
    foreach ($line in $lines) {
        if ($line -match '\[SKIPPED\] ([^\r\n]+)') { $skipped += $Matches[1].Trim() }
        elseif ($line -match '\[ASK\] You chose: Continue \(([^)]+)\)') { $skipped += $Matches[1].Trim() }
        if ($line -match '\[FAIL\]') { $failed += $line.Trim() }
    }
    $skipped = @($skipped | Select-Object -Unique)
    $failed = @($failed | Select-Object -Last 10)
}

$finishLog = $null
$finishTail = @()
$startedRemote = $null
$startedServer = $null
$startedBridge = $null
$bridgePort = 8000
$finishPath = Join-Path $info.LogsDir 'finish-start.log'
if (Test-Path $finishPath) {
    $finishLog = $finishPath
    $flines = @(Get-Content $finishPath -ErrorAction SilentlyContinue)
    $finishTail = @($flines | Select-Object -Last 20 | ForEach-Object { $_ -replace '[^\x00-\x7F]', '?' })
    $ftext = $flines -join "`n"
    if ($ftext -match 'Remote Control: answering on port 8002') { $startedRemote = $true }
    elseif ($ftext -match 'Remote Control: (not installed|not ticked|start skipped)') { $startedRemote = $false }
    if ($ftext -match 'Gateway: answering on port 8001') { $startedServer = $true }
    elseif ($ftext -match 'Gateway: not installed') { $startedServer = $false }
    if ($ftext -match 'Bridge: already answering on port (\d+)') { $startedBridge = $true; $bridgePort = [int]$Matches[1] }
}
$result = [ordered]@{
    product     = $Product
    version     = $info.Version
    silent_mode = $true
    setup_exe   = $setupPath
    exit_code   = $exitCode
    timed_out   = $timedOut
    success     = ($finished -and ($exitCode -eq 0))
    log_path    = $logPath
    skipped_steps = $skipped
    failed_steps  = $failed
    log_tail    = $tail
    silent_started_remote = $startedRemote
    silent_started_server = $startedServer
    silent_started_bridge = $startedBridge
    bridge_port = $bridgePort
    finish_start_log = $finishLog
    finish_start_tail = $finishTail
    timestamp_utc = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
}
$json = $result | ConvertTo-Json -Depth 3
if ($logPath) {
    $resultPath = Join-Path (Split-Path -Parent $logPath) 'silent-result.json'
    $json | Out-File -FilePath $resultPath -Encoding ascii -ErrorAction SilentlyContinue
    Write-Host "SILENT RESULT written to: $resultPath"
}
Write-Host "SILENT RESULT: product=$Product exit_code=$exitCode success=$($result.success) timed_out=$timedOut log=$logPath"
if ($skipped.Count -gt 0) { Write-Host ("SILENT RESULT skipped steps: " + ($skipped -join ', ')) }
if ($failed.Count -gt 0) { Write-Host ("SILENT RESULT failed steps: " + ($failed -join ' | ')) }
Write-Output $json
if ($timedOut) { exit 2 }
if ($null -eq $exitCode) { exit 2 }
exit $exitCode
