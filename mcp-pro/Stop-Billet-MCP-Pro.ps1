# Stop-Billet-MCP-Pro.ps1
# Helper used by the Billet MCP Suite uninstaller (Billet Audio Works).
# Stops the MCP server on the configured bridge port (default 8000)
# and the tray app. Safe to run any time.
# It never touches your projects or timelines.
# v1.3.5 BRIDGE PORT: reads the port from the registry, then
# bridge-port.txt, else 8000 - so a server moved off 8000 still stops.

if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Continue'

$bridgePort = 8000
try {
    $v = (Get-ItemProperty -Path 'HKCU:\Software\Billet Audio Works\Billet Pro' -Name 'BridgePort' -ErrorAction SilentlyContinue).BridgePort
    if ($v -and ("$v" -match '^\d+$')) { $bridgePort = [int]"$v" }
} catch { }
if ($bridgePort -eq 8000) {
    $f = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\bridge-port.txt'
    if (Test-Path $f) {
        $raw = (Get-Content -Path $f -Raw -ErrorAction SilentlyContinue)
        if ($raw -and $raw.Trim() -match '^\d+$') { $bridgePort = [int]$raw.Trim() }
    }
}
if ($bridgePort -lt 1024 -or $bridgePort -gt 65535) { $bridgePort = 8000 }

# 1. Any Python process listening on the bridge port is the MCP server - stop it.
try {
    $connections = Get-NetTCPConnection -LocalPort $bridgePort -State Listen -ErrorAction SilentlyContinue
    foreach ($connection in $connections) {
        $proc = Get-Process -Id $connection.OwningProcess -ErrorAction SilentlyContinue
        if ($proc -and ($proc.ProcessName -match 'python')) {
            Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
        }
    }
} catch { }

# 2. The tray app itself (a PowerShell process running Billet-MCP-Pro-Tray.ps1).
try {
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -match 'Billet-MCP-Pro-Tray' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
} catch { }

Start-Sleep -Seconds 1

# 3. v1.3.14: the Billet MCP Gateway (8001) and Remote Control (8002) too - an uninstall left them running
#    (seen on a clean test machine: Remote Control still answering on 8002 after uninstall). The tray is
#    already stopped above, so nothing restarts them.
try {
    Get-CimInstance Win32_Process -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -and ($_.CommandLine -match 'billet_mcp_server\.py' -or $_.CommandLine -match 'billet_remote_server\.py' -or $_.CommandLine -match 'Start-Billet-MCP(-Remote)?\.ps1') -and $_.ProcessId -ne $PID } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
} catch { }
Start-Sleep -Seconds 1
