# Start-After-Install.ps1 - Billet MCP Suite Setup v1.3.5
# v1.3.5 GATEWAY START (2026-12-10, Fast: "so fix it!" - the gateway on 8001 was never running): the gateway start now POLLS port 8001 for up to 60 s (Python startup is slow - the old single check after 2 s cried failure on a healthy start) and, on a real failure, logs the REAL reason from the gateway error log instead of "not answering yet". Same poll for Remote Control on 8002 (30 s). Get-AntivirusHint is top-level now (it used to be defined INSIDE Ensure-GatewayToken, so calling it first would fail). Start-HiddenPs prefers 64-bit PowerShell via Sysnative.
# v1.3.5: bridge port is read from the registry / bridge-port.txt (default 8000) and used for the bridge start check + log.
# TOP RULE (2026-12-10, Fast, voice call): this software must NEVER get stuck, die, or do anything weird.
# It should ALWAYS be able to continue, and just work. Every step gets a timeout, logs the real reason,
# and continues with the rest - never hang forever, never exit 1 on a first failure, never grey out Cancel,
# never die silently, never pretend success. Every service that dies gets a watchdog / restart attempt +
# a clear tray status + log. If something fails, say why plainly and keep going / offer a way forward.
# v1.3.1: -Silent switch (silent installs call this from NSI StartAfterInstallSilent). The token here is
# the SHARED Billet MCP Suite / Remote Control token: generated once if missing, so Remote Control works
# STANDALONE with no gateway installed, and shares the token when the gateway IS installed.
# Called by the finish page of Billet-MCP-Suite-Setup.exe, ONLY when the
# matching box was ticked (both boxes are CHECKED by default, untick to skip).
#   -StartRemote: starts Billet MCP Suite Remote Control (port 8002).
#   -StartServer: starts Billet MCP Gateway (port 8001) AND the
#   Billet MCP Suite bridge (configured port, default 8000) if installed.
# Never fails the install: every step is try/catch, everything is logged
# to logs\finish-start.log, and this script always exits 0. Never shows
# a pop-up, never waits for input, never logs a token value. If the
# gateway token does not exist yet, it is generated once here (same
# method as Start-Billet-MCP.ps1) before anything starts.
# ASCII only, PowerShell 5.1 compatible. No host app needs to be open.
param(
    [switch]$StartRemote,
    [switch]$StartServer,
    [switch]$NonInteractive,
    [switch]$Silent
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Continue'
$installDir = $PSScriptRoot
if (-not $installDir) { $installDir = Split-Path -Parent $MyInvocation.MyCommand.Path }
$logDir = $null
if ($env:LOCALAPPDATA) { $logDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\logs' }
if (-not $logDir) { $logDir = $env:TEMP }
if (-not $logDir) { $logDir = [System.IO.Path]::GetTempPath() }
try { New-Item -ItemType Directory -Force -Path $logDir | Out-Null } catch { }
$logFile = Join-Path $logDir 'finish-start.log'
function Log($m) {
    $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $m"
    try { Add-Content -Path $logFile -Value $line -Encoding ascii -ErrorAction Stop } catch { }
    Write-Host $line
}
# v1.3.5 BRIDGE PORT: the tray starts the bridge on the configured port
# (registry, then bridge-port.txt, else default 8000). An invalid /
# reserved stored value is ignored and 8000 is used - never an abort.
function Get-BridgePort {
    $reserved = @(8001, 8002, 8188, 9877, 9878, 4455, 31416, 4718, 8790, 38452, 80, 443)
    try {
        $v = (Get-ItemProperty -Path 'HKCU:\Software\Billet Audio Works\Billet Pro' -Name 'BridgePort' -ErrorAction SilentlyContinue).BridgePort
        if ($v -and ("$v" -match '^\d+$')) {
            $port = [int]"$v"
            if ($port -ge 1024 -and $port -le 65535 -and $reserved -notcontains $port) { return $port }
            Log "Stored bridge port $port is invalid or reserved - using the default 8000."
        }
    } catch { }
    $f = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\bridge-port.txt'
    if (Test-Path $f) {
        $raw = (Get-Content -Path $f -Raw -ErrorAction SilentlyContinue)
        if ($raw) {
            $raw = $raw.Trim()
            if ($raw -match '^\d+$') {
                $port = [int]$raw
                if ($port -ge 1024 -and $port -le 65535 -and $reserved -notcontains $port) { return $port }
                Log "Stored bridge port $port is invalid or reserved - using the default 8000."
            }
        }
    }
    return 8000
}
$script:BridgePort = Get-BridgePort
Log "Bridge port: $($script:BridgePort) (default 8000 - Muse connects on http://127.0.0.1:$($script:BridgePort)/mcp)"
# AV FUNCTIONS (v1.3.6 live-test fix, 2026-12-10): moved before their call - PowerShell runs top-down and
# the call at the old line 72 ran before these functions were defined (line ~117+), so it died
# 'not recognized'. The call is also guarded now, so an AV failure can never stop the finish step.
function Get-BilletAntivirusExclusionFolders {
    # The two folders Windows Defender must leave alone. A folder
    # exclusion is recursive, so excluding 'Billet Audio Works' covers
    # the Editor, the tray, the gateway and Remote Control inside it.
    $folders = @()
    if ($env:LOCALAPPDATA) {
        $folders += (Join-Path $env:LOCALAPPDATA 'davinci-resolve-mcp')
        $folders += (Join-Path $env:LOCALAPPDATA 'Billet Audio Works')
    }
    return $folders
}
function Get-BilletAntivirusExclusionSteps {
    # Plain manual steps, for when the automatic add below cannot run
    # (not admin, Defender off, another antivirus in charge). The tray
    # dialog (right-click tray icon > Antivirus exclusions...) shows
    # these same folders with Open folder / Copy path buttons, so the
    # user pastes the path instead of typing it.
    $folders = Get-BilletAntivirusExclusionFolders
    return 'To whitelist the Billet folders yourself: open Windows Security > Virus and threat protection > Manage settings > Exclusions > Add an exclusion > Folder, and add these two folders: ' + ($folders -join ' and ') + '. (Tip: right-click the Billet tray icon > Antivirus exclusions... > Copy path, then paste it straight into the exclusion dialog - no typing.) Then restart Billet MCP Suite Remote Control from the tray, or re-run Billet-MCP-Suite-Setup.exe.'
}
function Test-BilletIsAdmin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $p = New-Object Security.Principal.WindowsPrincipal($id)
        return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $false }
}
function Add-BilletAntivirusExclusions {
    # AUTOMATIC EXCLUSIONS (v1.3.5, Fast: "do it automatically").
    # Best effort, never throws, never fails the install. Tries
    # Add-MpPreference -ExclusionPath for both Billet folders. Needs
    # admin rights and Windows Defender on - if either is missing it
    # says so plainly and the user does it by hand with the steps
    # above. Returns a short plain result, never a stack trace.
    try {
        if (-not (Get-Command Add-MpPreference -ErrorAction SilentlyContinue)) { return 'Defender not available (Add-MpPreference is missing - Defender may be off or another antivirus is in charge)' }
        if (-not (Test-BilletIsAdmin)) { return 'not admin (run Setup / the tray as administrator to add exclusions automatically, or add them by hand - see the steps in the tray: Antivirus exclusions...)' }
        $folders = Get-BilletAntivirusExclusionFolders
        if ($folders.Count -eq 0) { return 'failed: LOCALAPPDATA is missing, so the folder paths are unknown' }
        try { Add-MpPreference -ExclusionPath $folders -ErrorAction Stop } catch { return ('failed: ' + $_.Exception.Message) }
        $have = @()
        try { $have = @((Get-MpPreference -ErrorAction SilentlyContinue).ExclusionPath) } catch { }
        $missing = @($folders | Where-Object { $have -notcontains $_ })
        if ($missing.Count -eq 0) { try { New-Item -Path 'HKCU:\Software\Billet Audio Works' -Force -ErrorAction SilentlyContinue | Out-Null; Set-ItemProperty -Path 'HKCU:\Software\Billet Audio Works' -Name 'DefenderExclusions' -Value 1 -ErrorAction SilentlyContinue } catch { }; return 'added' }
        return ('added, but Defender does not list these yet: ' + ($missing -join ', '))
    } catch { return ('failed: ' + $_.Exception.Message) }
}


try { $script:avExclusionResult = Add-BilletAntivirusExclusions } catch { $script:avExclusionResult = 'failed: ' + $_.Exception.Message; Log "Antivirus exclusions could not run ($($_.Exception.Message)) - continuing. Add the folders by hand from the tray: Antivirus exclusions..." }
Log "Antivirus exclusions: $script:avExclusionResult"
if ($script:avExclusionResult -ne 'added') { Log "Antivirus exclusions not added automatically: $(Get-BilletAntivirusExclusionSteps)" }
function Test-Port($port) {
    try {
        $c = New-Object System.Net.Sockets.TcpClient
        $ar = $c.BeginConnect('127.0.0.1', $port, $null, $null)
        if (-not $ar.AsyncWaitHandle.WaitOne(2000)) { $c.Close(); return $false }
        $c.EndConnect($ar); $c.Close(); return $true
    } catch { return $false }
}
function Get-AntivirusHint {
    # ANTIVIRUS (v1.3.5): Add-BilletAntivirusExclusions below TRIES to
    # add both Billet folders as Defender exclusions automatically
    # (admin + Defender on, best effort, never throws). Get-AntivirusHint
    # still DETECTS it plainly when that could not run. Same checks as
    # the installer / tray, kept small here because this helper must
    # never throw or hang (it always exits 0).
    $bridgeRoot = $null
    if ($env:LOCALAPPDATA) { $bridgeRoot = Join-Path $env:LOCALAPPDATA 'davinci-resolve-mcp' }
    if (-not $bridgeRoot) { return '' }
    $why = @()
    if ((Test-Path (Join-Path $bridgeRoot 'src\server.py')) -and (-not (Test-Path (Join-Path $bridgeRoot 'venv\Scripts\python.exe'))) -and (-not (Test-Path (Join-Path $bridgeRoot 'venv\Scripts\pythonw.exe')))) { $why += 'bridge Python (venv) is gone but server.py is still there' }
    try {
        if (Get-Command Get-MpThreatDetection -ErrorAction SilentlyContinue) {
            $hits = @(Get-MpThreatDetection -ErrorAction SilentlyContinue | Where-Object { ($_.Resources -join ' ') -match 'davinci-resolve-mcp|Billet|python' })
            if ($hits.Count -gt 0) { $why += "Windows Defender recorded $($hits.Count) detection(s) for a Billet / Python path" }
        }
    } catch { }
    if ($why.Count -eq 0) { return '' }
    return 'ANTIVIRUS SUSPECTED: ' + ($why -join '; ') + '. False positive - whitelist ' + $bridgeRoot + ' and ' + (Join-Path $env:LOCALAPPDATA 'Billet Audio Works') + ' in Windows Security > Virus and threat protection > Exclusions, then run Billet-MCP-Suite-Setup.exe again (or restore from Protection history > Quarantine).'
}


function Wait-ForPort {
    # Poll a port until it answers or the timeout runs out. Returns
    # $true when it answers. Python startup is slow (imports take
    # seconds), so a single check after 2 s is a false failure - the
    # old code cried "not answering yet" on a healthy gateway start.
    param([int]$Port, [int]$TimeoutSeconds = 60)
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        if (Test-Port $Port) { return $true }
        Start-Sleep -Seconds 2
    }
    return (Test-Port $Port)
}
function Get-GatewayFailureReason {
    # The REAL reason the gateway did not come up: last lines of the
    # server error log (a Python traceback / bind error lives there),
    # else the last lines of the newest numbered gateway log.
    $mcpRoot = $null
    if ($env:LOCALAPPDATA) { $mcpRoot = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP' }
    if (-not $mcpRoot) { return 'LOCALAPPDATA missing - cannot find the gateway logs.' }
    $logDir = Join-Path $mcpRoot 'logs'
    $errLog = Join-Path $logDir 'billet-mcp-server-err.log'
    $lines = @()
    if (Test-Path $errLog) { $lines = @(Get-Content $errLog -Tail 5 -ErrorAction SilentlyContinue | Where-Object { $_.Trim() -ne '' }) }
    if ($lines.Count -eq 0) {
        $latest = Get-ChildItem $logDir -Filter 'billet-mcp-*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($latest) { $lines = @(Get-Content $latest.FullName -Tail 5 -ErrorAction SilentlyContinue | Where-Object { $_.Trim() -ne '' }) }
    }
    if ($lines.Count -eq 0) { return "no error log lines found - see $errLog (or the newest billet-mcp-*.log in $logDir)" }
    return ($lines -join ' | ')
}

function Ensure-GatewayToken {
    # Billet MCP Suite fixed token, generated once, reused after that.
    $root = $null
    if ($env:LOCALAPPDATA) { $root = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP' }
    if (-not $root) { Log 'Token: LOCALAPPDATA missing, cannot check token file.'; return $false }
    $tokenFile = Join-Path $root '.billet-mcp-token'
    try {
        if (Test-Path $tokenFile) {
            $len = (Get-Item $tokenFile).Length
            if ($len -ge 20) { Log "Token: Billet MCP Suite fixed token already exists ($len chars) - reused, never regenerated, never logged."; return $true }
            Log "Token: existing token file is too short ($len chars) - regenerating it."
        }
        New-Item -ItemType Directory -Force -Path $root | Out-Null
        $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
        $bytes = New-Object byte[] 32; $rng.GetBytes($bytes); $rng.Dispose()
        $token = [Convert]::ToBase64String($bytes) -replace '[+/=]',''
        $token | Set-Content -Path $tokenFile -Encoding ascii -NoNewline
        try { icacls $tokenFile /inheritance:r /grant:r "$env:USERNAME:(R,W)" | Out-Null } catch { }
        Log 'Token: Billet MCP Suite fixed token GENERATED once (stored only in the token file, user-only). Send it to Muse once from the tray.'
        return $true
    } catch {
        Log "Token: FAILED to check/generate token: $($_.Exception.Message) - server/remote start will still be tried, it may fail without a token."
        return $false
    }
}
function Start-HiddenPs([string]$file, [string[]]$ExtraArgs) {
    # v1.3.12: was ($file, $args) with "@(...) + $args" written inside the Start-Process call -
    # $args is a reserved automatic variable and PowerShell read "+" as a stray positional
    # argument ("A positional parameter cannot be found that accepts argument +"), so this
    # function never started anything. The argument list is built first now.
    try {
        # 64-bit host via Sysnative when available (a 32-bit NSIS host
        # maps System32 to SysWOW64, the 32-bit PowerShell - same fix
        # as RunBridgeSetup). Fall back to System32, then PATH.
        $psi = "$env:SystemRoot\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
        if (-not (Test-Path $psi)) { $psi = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" }
        if (-not (Test-Path $psi)) { $psi = 'powershell.exe' }
        $argList = @('-STA','-NoProfile','-WindowStyle','Hidden','-ExecutionPolicy','Bypass','-File',"`"$file`"")
        if ($ExtraArgs) { $argList += $ExtraArgs }
        # v1.3.15: launch DETACHED via WMI Win32_Process.Create so the
        # service is not a child of the installer / SSH session and
        # survives both exiting (mini silent test 2026-12-16: async
        # start died, only Remote came up). Fall back to Start-Process.
        $cmd = '"' + $psi + '" ' + ($argList -join ' ')
        try {
            $r = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = $cmd } -ErrorAction Stop
            if ($r.ReturnValue -eq 0 -and $r.ProcessId) { Log "Started detached: $file (PID $($r.ProcessId))"; return $true }
            Log "Detached start returned $($r.ReturnValue) for $file - falling back to Start-Process."
        } catch { Log "Detached start failed for $file ($($_.Exception.Message)) - falling back to Start-Process." }
        $p = Start-Process -FilePath $psi -ArgumentList $argList -WindowStyle Hidden -PassThru -ErrorAction Stop
        Log "Started: $file (PID $($p.Id))"
        return $true
    } catch {
        Log "FAILED to start $file : $($_.Exception.Message)"
        return $false
    }
}
# v1.3.12 UPGRADE RESTART: an install over a running gateway / Remote Control used to keep the OLD
# process ("already answering - using it"), so the new files only took effect after a reboot. Now:
# if the running service reports a different version than the file just installed, and the process
# listening on the port really is that Billet server, stop it so the start below runs the new one.
# Anything else on the port is left alone. Never fatal.
function Restart-IfOutdated {
    param([int]$Port, [string]$ServerPy, [string]$Pattern, [string]$Name)
    try {
        $want = $null
        $m = Select-String -Path $ServerPy -Pattern '^VERSION = "([^"]+)"' -ErrorAction Stop | Select-Object -First 1
        if ($m) { $want = $m.Matches[0].Groups[1].Value }
        if (-not $want) { Log "$Name`: no VERSION line in $ServerPy - not checking."; return $false }
        $have = $null
        try { $have = (Invoke-RestMethod -Uri "http://127.0.0.1:$Port/health" -TimeoutSec 5 -ErrorAction Stop).version } catch { }
        if ($have -and $have -eq $want) { return $false }
        Log "$Name`: running '$have', installed $want - looking for the Billet process on port $Port."
        $pids = @(Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess -Unique)
        if ($pids.Count -eq 0) {
            # fallback: netstat (Get-NetTCPConnection can come back empty in a 32-bit host)
            foreach ($ln in @(netstat -ano -p tcp 2>$null)) { if ($ln -match (':' + $Port + '\s+\S+\s+LISTENING\s+(\d+)\s*$')) { $pids += [int]$Matches[1] } }
            $pids = @($pids | Select-Object -Unique)
        }
        $conn = $pids
        $stopped = $false
        foreach ($procId in $pids) {
            $w = Get-CimInstance Win32_Process -Filter "ProcessId=$procId" -ErrorAction SilentlyContinue
            if ($w -and "$($w.CommandLine)" -match $Pattern) {
                Log "$Name`: running version '$have' differs from the installed $want - restarting it on the new version (PID $procId)."
                Stop-Process -Id $procId -Force -ErrorAction SilentlyContinue
                $stopped = $true
            } elseif ($w) { Log "$Name`: port $Port is held by $($w.Name) (PID $procId), not by the Billet server - left alone." }
        }
        if ($conn.Count -eq 0) { Log "$Name`: no listening process found for port $Port - not restarting." }
        if ($stopped) { for ($i = 0; $i -lt 20 -and (Test-Port $Port); $i++) { Start-Sleep -Milliseconds 500 } }
        return ($stopped -and -not (Test-Port $Port))
    } catch { Log "$Name`: version check skipped ($($_.Exception.Message))."; return $false }
}
Log '--- Start-After-Install v1.3.15 ---'
Log "StartRemote=$StartRemote StartServer=$StartServer Silent=$Silent InstallDir=$installDir"
if ($Silent) { Log 'Silent mode: finish page never showed, so this is the silent start (same ON defaults as interactive, /NoStart to skip).' }
if ($StartRemote) {
    $remoteScript = Join-Path $installDir 'mcp\remote\Start-Billet-MCP-Remote.ps1'
    if (-not (Test-Path $remoteScript)) { Log 'Remote Control: not installed (mcp\remote\Start-Billet-MCP-Remote.ps1 missing) - skipped, nothing started.' }
    elseif ((Test-Port 8002) -and -not (Restart-IfOutdated -Port 8002 -ServerPy (Join-Path $installDir 'mcp\remote\billet_remote_server.py') -Pattern 'billet_remote_server\.py' -Name 'Remote Control')) { Log 'Remote Control: already answering on port 8002 (same version) - using it, not starting a second copy.' }
    else {
        Ensure-GatewayToken | Out-Null
        Start-HiddenPs $remoteScript @('-By','Installer','-NonInteractive') | Out-Null
        if (Wait-ForPort -Port 8002 -TimeoutSeconds 30) { Log 'Remote Control: answering on port 8002 after start.' } else { Log 'Remote Control: started, but port 8002 is NOT answering after 30 s - check mcp\logs\remote-*.log, or start it from the tray (tray menu > Billet MCP Suite Remote Control - Start).'; $avHint = Get-AntivirusHint; if ($avHint) { Log $avHint } }
    }
}
if ($StartServer) {
    $gatewayScript = Join-Path $installDir 'mcp\Start-Billet-MCP.ps1'
    $gatewayServer = Join-Path $installDir 'mcp\billet_mcp_server.py'
    if ((Test-Path $gatewayScript) -and (Test-Path $gatewayServer)) {
        if ((Test-Port 8001) -and -not (Restart-IfOutdated -Port 8001 -ServerPy $gatewayServer -Pattern 'billet_mcp_server\.py' -Name 'Gateway')) { Log 'Gateway: already answering on port 8001 (same version) - using it, not starting a second copy.' }
        else {
            Ensure-GatewayToken | Out-Null
            Start-HiddenPs $gatewayScript @('-NonInteractive') | Out-Null
            if (Wait-ForPort -Port 8001 -TimeoutSeconds 60) { Log 'Gateway: answering on port 8001 after start (Billet MCP Gateway is up - Blender / ComfyUI / LUNA / OBS go through it).' }
            else {
                $reason = Get-GatewayFailureReason
                Log "Gateway: FAILED to answer on port 8001 after 60 s. Real reason: $reason"
                Log 'Gateway: start it by hand to see the error live: mcp\Start-Billet-MCP.ps1 (it logs the reason), or tray menu > Billet MCP Suite Gateway - Start. If the reason mentions the port being in use, close the old black gateway window (or stop python.exe on port 8001 in Task Manager) and try again.'
                $avHint = Get-AntivirusHint; if ($avHint) { Log $avHint }
            }
        }
    } else { Log 'Gateway: not installed (mcp\Start-Billet-MCP.ps1 / billet_mcp_server.py missing) - skipped, nothing started for port 8001.' }
    $tray = Join-Path $installDir 'Billet-MCP-Pro-Tray.ps1'
    if (Test-Path $tray) {
        if (Test-Port $script:BridgePort) { Log "Bridge: already answering on port $($script:BridgePort) - using it, not starting a second copy." }
        else { Start-HiddenPs $tray @() | Out-Null; Log "Bridge: tray started (it starts the Billet MCP Suite server on port $($script:BridgePort) in the background)."; if (Wait-ForPort -Port $script:BridgePort -TimeoutSeconds 60) { Log "Bridge: answering on port $($script:BridgePort) after start." } else { Log "Bridge: tray started but port $($script:BridgePort) is NOT answering after 60 s - check the tray status window / tray-server.log." } }
    } else { Log "Bridge: tray not installed (Billet-MCP-Pro-Tray.ps1 missing) - skipped, nothing started for port $($script:BridgePort)." }
}
Log '--- Start-After-Install done (exit 0, never fails the install) ---'
exit 0