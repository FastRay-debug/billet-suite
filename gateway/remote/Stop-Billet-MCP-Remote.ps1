# Stop-Billet-MCP-Remote.ps1 - Billet MCP Suite Remote Control stopper (tower)
# Stops the Billet MCP Suite Remote Control server (port 8002) only.
# It never touches Billet MCP Suite (port 8000), the Billet MCP Gateway
# (port 8001), Studio, or any project. For a full stop of everything,
# use the Billet Kill Switch instead.

if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Continue'
$LogDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP\logs'
$pidFile = Join-Path $LogDir 'remote.pid'
$stopped = @()
if (Test-Path $pidFile) {
    $pid = (Get-Content $pidFile -Raw).Trim()
    if ($pid -match '^\d+$') {
        $p = Get-Process -Id ([int]$pid) -ErrorAction SilentlyContinue
        if ($p) { Stop-Process -Id $p.Id -Force; $stopped += $p.Id }
    }
    Remove-Item $pidFile -Force -ErrorAction SilentlyContinue
}
# Fallback: any python running billet_remote_server.py
foreach ($p in (Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -and $_.CommandLine -like '*billet_remote_server.py*' })) {
    Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue
    $stopped += $p.ProcessId
}
if ($stopped) {
    try {
        $state = @{ product = 'Billet MCP Suite Remote Control'; status = 'off'; by = 'Fast'; via = 'stop-script'; at = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') } | ConvertTo-Json -Compress
        Set-Content -Path (Join-Path $LogDir 'remote-state.json') -Value $state -Encoding ascii
    } catch { }
    Write-Host "Billet MCP Suite Remote Control stopped (PID $($stopped -join ', ')). Billet MCP Suite and the gateway were NOT touched."
}
else { Write-Host 'Billet MCP Suite Remote Control was not running.' }
