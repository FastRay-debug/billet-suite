# Start-Billet-LUNA-Bridge.ps1 - Billet Audio Works
# Starts the Billet LUNA Bridge server (Node, 127.0.0.1:8790) so the
# Billet MCP Gateway can drive LUNA. LUNA must be open first.
# Single-instance: if 8790 already answers, it does NOT start a second copy.
# Logs: %LOCALAPPDATA%\Billet Audio Works\MCP\logs\luna-bridge-NNN.log
# Stop it with the Billet Kill Switch, or Ctrl+C in this window.
[CmdletBinding()]
param(
  [int]$Port = 8790,
  [switch]$Mock   # test mode only: MockEngine, no LUNA needed
)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)

$ErrorActionPreference = 'Stop'
$logDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP\logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$log = Join-Path $logDir ("luna-bridge-{0:yyyyMMdd-HHmmss}.log" -f (Get-Date))
function Log($msg) { $line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $msg"; Write-Host $line; Add-Content -Path $log -Value $line }

Log "Billet LUNA Bridge - starting on 127.0.0.1:$Port"

# 1. Node 22+ (the SDK needs it; the bridge server is Node).
$node = Get-Command node -ErrorAction SilentlyContinue
if (-not $node) { Log "FAIL: node is not on PATH. Install Node.js 22+ (the Billet MCP Suite installer downloads it if missing), then run this again."; exit 1 }
$nodeVer = (& node --version) -replace '^v',''
if ([version]$nodeVer -lt [version]'22.0.0') { Log "FAIL: node $nodeVer is too old - the LUNA Builder SDK needs Node 22+. Update Node, then run this again."; exit 1 }
Log "Node $nodeVer OK."

# 2. Already running? (port answers = bridge is up; never start a second copy)
try {
  $health = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/health" -TimeoutSec 3 -ErrorAction Stop
  if ($health.ok -or $health.service -eq 'Billet LUNA Bridge') {
    Log "Already running: bridge answers on 127.0.0.1:$Port (session: $($health.session)). Not starting a second copy."
    exit 0
  }
} catch { Log "Port $Port is free - starting the bridge." }

# 3. LUNA running? (warn, do not fail - the bridge can start first, LUNA after)
$luna = Get-Process -Name 'LUNA' -ErrorAction SilentlyContinue
if (-not $luna -and -not $Mock) {
  Log "WARNING: LUNA.exe is not running. The bridge will start, but luna_* tools will answer luna_not_running until you open LUNA 3.1.2+ and a session."
} else {
  Log "LUNA is running (PID $($luna.Id))."
}

$server = Join-Path $PSScriptRoot 'bridges\luna\server\luna-bridge-server.mjs'
if (-not (Test-Path $server)) { $server = Join-Path $PSScriptRoot 'luna-bridge-server.mjs' }
if (-not (Test-Path $server)) { Log "FAIL: bridge server not found. Checked $server. Re-run the Billet MCP Suite installer with the LUNA Bridge component ticked."; exit 1 }

$args = @($server, "--port=$Port")
if ($Mock) { $args += '--mock'; Log "MOCK MODE: MockEngine, no LUNA needed." }
Log "Starting: node $server --port=$Port"
& node @args 2>&1 | Tee-Object -FilePath $log -Append
