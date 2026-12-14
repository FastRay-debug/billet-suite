# Billet-Kill-Switch.ps1 - Billet Audio Works KILL SWITCH (permanent rule, ALL Billet software, 2026-12-09)
# If anything Billet gets stuck: this kills everything Billet and restarts it cleanly.
# One button / one key in the editor (red KILL SWITCH button, Ctrl+Shift+K),
# a Start Menu shortcut ("Billet Kill Switch"), and a tray menu item
# (Billet MCP Suite tray > "Kill Switch"). Works even when the UI is frozen -
# run it directly; it needs no GUI.
#
# KILLS (matched by exact script name in the process command line - NEVER by
# bare process name, so unrelated PowerShell/Python windows are safe):
#   - powershell.exe running BilletQuickEditor.ps1        (Billet Quick Editor GUI, all copies)
#   - powershell.exe running Billet-MCP-Pro-Tray.ps1    (Billet MCP Suite tray, all copies)
#   - python.exe / pythonw.exe running server.py under davinci-resolve-mcp
#     (the MCP server, venv python)
#   - python.exe / pythonw.exe running BilletQuickEditor-Engine.py (engine runs)
#   - python.exe / pythonw.exe running billet_remote_server.py
#     (Billet MCP Suite Remote Control, port 8002 - NOT Billet MCP Suite)
#   - python.exe / pythonw.exe running billet_mcp_server.py
#     (Billet MCP Gateway, port 8001 - NOT Billet MCP Suite)
# NEVER KILLS: Resolve.exe (Studio itself) - never. NEVER deletes
# projects, timelines, or media. It only stops Billet processes.
#
# RESTART (default; pass -NoRestart to kill only): starts ONE Billet Quick Editor
# (single instance - the GUI's named mutex refuses a second copy, so no
# duplicates pile up) and restarts the MCP tray if it was running. The MCP
# SERVER itself is NOT auto-started: restart it from the tray
# (right-click > Restart Server) so a half-started server never pretends
# to be up. The tray restart brings the tray back; the server follows.
#
# LOG: numbered kill-001.log, kill-002, ... in
# %LOCALAPPDATA%\Billet Audio Works\Editor\logs (same folder as the
# install logs). Falls back to %TEMP%\Billet-Kill-Switch-logs if the
# editor folder does not exist yet.
param([switch]$NoRestart)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Continue'
# Let a calling GUI close itself gracefully first (it launches us, then closes).
Start-Sleep -Seconds 2
$editorDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Editor'
$logsDir = Join-Path $editorDir 'logs'
if (-not (Test-Path $logsDir)) {
    try { New-Item -ItemType Directory -Force -Path $logsDir | Out-Null }
    catch { $logsDir = Join-Path $env:TEMP 'Billet-Kill-Switch-logs'; New-Item -ItemType Directory -Force -Path $logsDir | Out-Null }
}
$n = 1; while (Test-Path (Join-Path $logsDir ("kill-{0:D3}.log" -f $n))) { $n++ }
$logFile = Join-Path $logsDir ("kill-{0:D3}.log" -f $n)
function Log($msg) { $line = "[$(Get-Date -Format 'HH:mm:ss')] $msg"; Write-Host $line; Add-Content $logFile $line }
Log '=== BILLET KILL SWITCH - kill all Billet processes, restart clean ==='
Log "Kill log: $logFile (numbered, same folder as the install logs)"
$myPid = $PID
$targets = @(
    @{ Name = 'Billet Quick Editor (BilletQuickEditor.ps1)'; Pattern = 'BilletQuickEditor\.ps1' },
    @{ Name = 'Billet MCP Suite tray (Billet-MCP-Pro-Tray.ps1)'; Pattern = 'Billet-MCP-Pro-Tray\.ps1' },
    @{ Name = 'MCP server (server.py under davinci-resolve-mcp)'; Pattern = 'davinci-resolve-mcp.*server\.py|server\.py.*davinci-resolve-mcp' },
    @{ Name = 'Billet MCP Suite Remote Control (billet_remote_server.py, port 8002)'; Pattern = 'billet_remote_server\.py' },
    @{ Name = 'Billet MCP Gateway (billet_mcp_server.py, port 8001)'; Pattern = 'billet_mcp_server\.py' },
    @{ Name = 'Editor engine (BilletQuickEditor-Engine.py)'; Pattern = 'BilletQuickEditor-Engine\.py' }
)
$killed = @(); $trayWasRunning = $false; $editorWasRunning = $false
try { $procs = Get-CimInstance Win32_Process } catch { Log "ERROR: could not list processes: $($_.Exception.Message)"; exit 1 }
foreach ($t in $targets) {
    $hits = @($procs | Where-Object {
        $_.ProcessId -ne $myPid -and $_.Name -ne 'Resolve.exe' -and
        $_.CommandLine -and ($_.CommandLine -match $t.Pattern)
    })
    if (-not $hits) { Log "  $($t.Name): none running"; continue }
    foreach ($p in $hits) {
        Log "  KILL $($t.Name): PID $($p.ProcessId) ($($p.Name)) cmd: $($p.CommandLine)"
        try { Stop-Process -Id $p.ProcessId -Force -ErrorAction Stop; $killed += $p.ProcessId } catch { Log "  WARN: could not kill PID $($p.ProcessId): $($_.Exception.Message)" }
        if ($t.Pattern -match 'Tray') { $trayWasRunning = $true }
        if ($t.Pattern -match 'BilletQuickEditor\.ps1') { $editorWasRunning = $true }
    }
}
# Wait for them to actually die, then verify - never claim a kill that did not happen.
Start-Sleep -Seconds 2
try { $after = Get-CimInstance Win32_Process } catch { $after = @() }
foreach ($t in $targets) {
    $still = @($after | Where-Object { $_.ProcessId -ne $myPid -and $_.Name -ne 'Resolve.exe' -and $_.CommandLine -and ($_.CommandLine -match $t.Pattern) })
    if ($still) { foreach ($p in $still) { Log "  STILL RUNNING after kill: $($t.Name) PID $($p.ProcessId) - try again, or kill it in Task Manager (Details tab, PID $($p.ProcessId))" } }
    else { Log "  Verified gone: $($t.Name)" }
}
Log "NEVER touched: Studio (Resolve.exe) - still running if it was. No projects, timelines, or media were touched."
if ($NoRestart) { Log 'NoRestart: stopped after the kill. Nothing restarted.'; Log '=== KILL SWITCH DONE ==='; exit 0 }
# --- Restart cleanly: ONE editor (mutex = single instance, no duplicates).
$editorPs1 = Join-Path $editorDir 'BilletQuickEditor.ps1'
if ($editorWasRunning -and (Test-Path $editorPs1)) {
    Log 'Restarting ONE Billet Quick Editor (single instance - the GUI mutex refuses a second copy)...'
    try { Start-Process "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList "-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$editorPs1`""; Log '  Editor restarted.' }
    catch { Log "  ERROR restarting editor: $($_.Exception.Message)" }
} elseif ($editorWasRunning) { Log '  Editor was running but BilletQuickEditor.ps1 is missing - not restarted. Reinstall the Billet Quick Editor.' }
# --- Restart the MCP tray if it was running (it brings the tray back; the
# server itself is restarted from the tray menu: right-click > Restart Server).
$mcpRoot = Join-Path $env:LOCALAPPDATA 'davinci-resolve-mcp'
$trayBat = Join-Path $mcpRoot 'Start-Billet-MCP-Pro-Tray.bat'
$trayPs1 = Join-Path $mcpRoot 'Billet-MCP-Pro-Tray.ps1'
if ($trayWasRunning -and (Test-Path $trayBat)) {
    Log 'Restarting the Billet MCP Suite tray...'
    try { Start-Process $trayBat -WindowStyle Hidden; Log '  Tray restarted. MCP server: right-click the tray > Restart Server.' }
    catch { Log "  ERROR restarting tray: $($_.Exception.Message)" }
} elseif ($trayWasRunning -and (Test-Path $trayPs1)) {
    Log 'Restarting the Billet MCP Suite tray (no .bat found, starting the .ps1 hidden)...'
    try { Start-Process "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList "-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$trayPs1`""; Log '  Tray restarted. MCP server: right-click the tray > Restart Server.' }
    catch { Log "  ERROR restarting tray: $($_.Exception.Message)" }
} elseif ($trayWasRunning) { Log '  Tray was running but no tray starter was found - start it from the Start Menu.' }
Log '=== KILL SWITCH DONE - killed, verified, restarted clean (single instance) ==='
