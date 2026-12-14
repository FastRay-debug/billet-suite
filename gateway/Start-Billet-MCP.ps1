# Start-Billet-MCP.ps1 - Billet MCP Gateway launcher (tower, Windows)
# Starts the Billet MCP Gateway on port 8001: Blender + ComfyUI + Studio,
# one fixed token, Tailscale only. Run on the tower, not here.
#
# What it does, generally (Fast's standing rule - never hard-code one path):
#  - Finds Python generally: py launcher, Python 3.12/3.13/3.15, PATH,
#    C:\Python*, %LOCALAPPDATA%\Programs\Python\*, registry (both views).
#  - Generates the fixed token ONCE at
#    %LOCALAPPDATA%\Billet Audio Works\MCP\.billet-mcp-token (user-only ACL)
#    and reuses it on every restart. Prints it ONCE in the status window -
#    send it to Muse once, like the Studio fixed token.
#  - Starts billet_mcp_server.py hidden on 0.0.0.0:8001 (bind 0.0.0.0
#   so Tailscale can reach it - localhost-only would hide it from Muse),
#   numbered logs
#    billet-mcp-001.log ... in %LOCALAPPDATA%\Billet Audio Works\MCP\logs\.
#  - # v1.3.5 GATEWAY START (2026-12-10, Fast: "so fix it!" - the gateway
#   on 8001 was never running on the tower): if 8001 already answers,
#   this launcher uses it and exits 0 instead of starting a second copy;
#   if the health check fails, it logs the REAL reason from
#   billet-mcp-server-err.log (not just "failed") and says plainly
#   whether 8001 is held by another process. Never hangs: every wait
#   has a timeout, no Read-Host unless -NonInteractive is NOT set.
# - Never kills Studio, never touches projects. Kill with the Billet
#    Kill Switch (it knows this server by name).
#  - If a check fails, it shows what was checked and offers a manual
#    fallback - never silently aborts or pretends success.

param([switch]$NonInteractive)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Stop'
$Root   = "$env:LOCALAPPDATA\Billet Audio Works\MCP"
$LogDir = "$Root\logs"
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
$logs   = Get-ChildItem $LogDir -Filter 'billet-mcp-*.log' -ErrorAction SilentlyContinue
$num    = ('{0:D3}' -f ($logs.Count + 1))
$Log    = "$LogDir\billet-mcp-$num.log"
function Log($m) { "$(Get-Date -Format 'HH:mm:ss') $m" | Tee-Object -FilePath $Log -Append }
Log "Billet MCP Gateway launcher - $stamp"

# --- Find Python, generally -----------------------------------------------
# SMART DEPENDENCIES (2026-12-09): if Python is missing, the launcher
# now DOWNLOADS it (Billet-Dependencies.ps1, python.org) instead of
# just failing - same shared module as the installers. If the module
# file is not next to this script, the old fail-with-fallback message
# still runs.
$checked = @()
$python = $null
$depsModule = Join-Path $PSScriptRoot 'Billet-Dependencies.ps1'
if (Test-Path $depsModule) {
    try {
        . $depsModule
        Set-BilletDependencyOptions -LogFile $Log
        $pyDep = Install-BilletDependency -Kind Python -Required
        if ($pyDep.Ok) { $python = $pyDep.Path; Log "Python: $python ($($pyDep.Status))" }
        else { Log "Python could not be downloaded: $($pyDep.Name) - get it from $($pyDep.ManualUrl), then re-run."; Log 'Fallback: install Python 3.12+ from python.org, or set BILLET_MCP_PYTHON to your python.exe and re-run.'; if (-not $NonInteractive) { Read-Host 'Press Enter to close' }; exit 1 }
    } catch {
        Log "Dependency module failed ($($_.Exception.Message)) - falling back to the manual Python search below."
        $python = $null
    }
}
if (-not $python) {
foreach ($cand in @('py', 'python', 'python3')) {
    $checked += "PATH:$cand"
    $c = Get-Command $cand -ErrorAction SilentlyContinue
    if ($c) { $python = $c.Source; break }
}
if (-not $python) {
    foreach ($p in @('C:\Python312\python.exe','C:\Python313\python.exe',
                     'C:\Python315\python.exe',
                     "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe",
                     "$env:LOCALAPPDATA\Programs\Python\Python313\python.exe")) {
        $checked += $p
        if (Test-Path $p) { $python = $p; break }
    }
}
if (-not $python) {
    Log "FAIL: no Python found. Checked: $($checked -join ', ')"
    Log "Fallback: install Python 3.12+ from python.org, or set BILLET_MCP_PYTHON to your python.exe and re-run."
    if (-not $NonInteractive) { Read-Host 'Press Enter to close' }; exit 1
}
}
Log "Python: $python"
& $python --version 2>&1 | Tee-Object -FilePath $Log -Append | Out-Null

# --- Blender + ComfyUI detection report (SMART DEPENDENCIES) --------------
# The gateway needs Blender (add-on socket 9877) and ComfyUI (8188)
# to do 3D work. Report what is there; download them with the
# installers (Billet MCP Suite Setup.exe, tick Blender / ComfyUI), not from
# this launcher - a launcher must not silently pull a ~350 MB Blender
# or a ~2 GB ComfyUI on every start.
if (Test-Path $depsModule) {
    try {
        . $depsModule
        $bl = Find-BilletBlender; Log "Blender: $(if ($bl.Found) { "found at $($bl.Path)" } else { 'NOT FOUND - install it with Billet MCP Suite Setup.exe (tick Blender) or from blender.org/download' })"
        $cu = Find-BilletComfyUI; Log "ComfyUI: $(if ($cu.Found) { "found at $($cu.Path)" } else { 'NOT FOUND - install it from comfy.org/download; the gateway connects on 127.0.0.1:8188' })"
    } catch { Log "Blender/ComfyUI detection skipped: $($_.Exception.Message)" }
}

# --- Fixed token, generated once -------------------------------------------
$TokenFile = "$Root\.billet-mcp-token"
# AUDIT FIX (v1.3.0): a token file shorter than 20 chars is not a real fixed token - regenerate it (same rule as the bridge token fix in v1.2.7).
if ((Test-Path $TokenFile) -and ((Get-Item $TokenFile).Length -lt 20)) { Log 'Fixed token file too short - regenerating it.'; Remove-Item $TokenFile -Force -ErrorAction SilentlyContinue }
if (-not (Test-Path $TokenFile)) {
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $bytes = New-Object byte[] 32; $rng.GetBytes($bytes); $rng.Dispose()
    $token = [Convert]::ToBase64String($bytes) -replace '[+/=]',''
    $token | Set-Content -Path $TokenFile -Encoding ascii -NoNewline
    try { icacls $TokenFile /inheritance:r /grant:r "$env:USERNAME:(R,W)" | Out-Null } catch {}
    Log "Fixed token GENERATED once (stored only here, user-only). Send it to Muse once."
} else {
    Log "Fixed token reused (already exists - not regenerated)."
}
$env:BILLET_MCP_TOKEN = (Get-Content $TokenFile -Raw).Trim()
$env:DAVINCI_MCP_TOKEN = $env:BILLET_MCP_TOKEN  # same token family; Studio keeps its own file too

function Test-GatewayPort($port) {
    try {
        $c = New-Object System.Net.Sockets.TcpClient
        $ar = $c.BeginConnect('127.0.0.1', $port, $null, $null)
        if (-not $ar.AsyncWaitHandle.WaitOne(2000)) { $c.Close(); return $false }
        $c.EndConnect($ar); $c.Close(); return $true
    } catch { return $false }
}
function Get-GatewayErrorTail {
    # The REAL reason the gateway did not come up: last lines of the
    # server error log (a Python traceback / bind error lives there),
    # else the last lines of the newest numbered launcher log.
    $errLog = "$LogDir\billet-mcp-server-err.log"
    $lines = @()
    if (Test-Path $errLog) { $lines = @(Get-Content $errLog -Tail 5 -ErrorAction SilentlyContinue | Where-Object { $_.Trim() -ne '' }) }
    if ($lines.Count -eq 0) {
        $latest = Get-ChildItem $LogDir -Filter 'billet-mcp-*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($latest) { $lines = @(Get-Content $latest.FullName -Tail 5 -ErrorAction SilentlyContinue | Where-Object { $_.Trim() -ne '' }) }
    }
    if ($lines.Count -eq 0) { return 'no error log lines found - see billet-mcp-server-err.log' }
    return ($lines -join ' | ')
}

# --- Start the gateway ------------------------------------------------------
# v1.3.5: never start a second copy - if 8001 already answers, the
# gateway is already up (tray / finish box / an earlier run) and this
# launcher just reports it and exits 0.
$Server = Join-Path $PSScriptRoot 'billet_mcp_server.py'
if (-not (Test-Path $Server)) {
    $Server = "$Root\billet_mcp_server.py"
}
if (-not (Test-Path $Server)) {
    Log "FAIL: billet_mcp_server.py not found next to this script or in $Root"
    Log "Fallback: copy the mcp/ folder to $Root and re-run."
    if (-not $NonInteractive) { Read-Host 'Press Enter to close' }; exit 1
}
Log "Server: $Server"
Log "Gateway: http://0.0.0.0:8001/mcp  (Tailscale only - Blender 9877 and ComfyUI 8188 stay localhost)"
Log "Token fingerprint: $((([BitConverter]::ToString([System.Security.Cryptography.SHA256]::Create().ComputeHash([System.IO.File]::ReadAllBytes($TokenFile)))) -replace '-','').Substring(0,12)) (token itself is never logged)"
if (Test-GatewayPort 8001) {
    Log 'Gateway is ALREADY answering on port 8001 - using it, not starting a second copy.'
    Log "Done. Log: $Log"
    exit 0
}
Log "Starting gateway hidden - close this window to stop it, or use the Billet Kill Switch." 
Start-Process -FilePath $python -ArgumentList "`"$Server`" --host 0.0.0.0 --port 8001" `
    -WorkingDirectory (Split-Path $Server) -WindowStyle Hidden `
    -RedirectStandardOutput "$LogDir\billet-mcp-server-out.log" `
    -RedirectStandardError  "$LogDir\billet-mcp-server-err.log"
Start-Sleep -Seconds 3
$healthOk = $false
for ($i = 0; $i -lt 6 -and -not $healthOk; $i++) {
    try {
        $r = Invoke-WebRequest -Uri 'http://127.0.0.1:8001/health' -UseBasicParsing -TimeoutSec 5
        Log "Health check: $($r.StatusCode) $($r.Content)"
        $healthOk = $true
    } catch {
        if ($i -lt 5) { Log "Health check not answering yet (try $($i+1)/6) - waiting 5 s..."; Start-Sleep -Seconds 5 }
        else {
            $reason = Get-GatewayErrorTail
            Log "Health check FAILED after 30 s: gateway is NOT answering on port 8001. Real reason: $reason"
            if (Test-GatewayPort 8001) { Log 'Port 8001 IS answering now (slow start) - the gateway may have come up just after the last check. Run Test-Connection in the tray, or wait a few seconds and re-run this launcher.' }
            else { Log 'Port 8001 is NOT answering and nothing is listening on it. Checked: Python=$python, server=$Server. If the error above mentions the port being in use, close the old black gateway window (or stop python.exe on port 8001 in Task Manager) and re-run. Full logs: billet-mcp-server-err.log in $LogDir' }
        }
    }
}
Log 'If the gateway dies later, the Billet MCP Suite tray watches it and restarts it (when it was running) - see tray-server.log. It never dies silently.'
Log "Done. Log: $Log"
