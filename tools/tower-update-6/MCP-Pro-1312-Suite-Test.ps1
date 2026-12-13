# MCP-Pro-1312-Ship-Test.ps1 - tests Billet MCP Pro Setup v1.3.12 on this tower before it ships:
# backup, script syntax check, Clean Up scan-only, silent install (/S), then MCP + health checks. Never logs a token.
$ErrorActionPreference = 'Continue'
$here   = Split-Path -Parent $MyInvocation.MyCommand.Path
$report = Join-Path $here 'MCP-Pro-1312-Suite-Test-report.txt'
"" | Set-Content -Path $report -Encoding UTF8
function Write-Rpt { param([string]$t) Add-Content -Path $report -Value "$(Get-Date -Format 'HH:mm:ss') $t" -Encoding UTF8 }
$la = $env:LOCALAPPDATA
$baw = Join-Path $la 'Billet Audio Works'
$tokFile = Join-Path $la 'davinci-resolve-mcp\.mcp-token'
$setup = Join-Path $here 'Billet-MCP-Pro-Setup.exe'

function Test-Mcp { param([string]$Url)
    $tok = (Get-Content $tokFile -Raw -ErrorAction SilentlyContinue); if (-not $tok) { return 'FAIL (no token file)' }; $tok = $tok.Trim()
    $body = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"billet-suite-test","version":"1.0"}}}'
    try { $r = Invoke-WebRequest -Uri $Url -Method Post -Headers @{ Authorization = "Bearer $tok"; Accept = 'application/json, text/event-stream' } -ContentType 'application/json' -Body $body -UseBasicParsing -TimeoutSec 30
        $sid = $r.Headers['mcp-session-id']; if ($sid) { try { $null = Invoke-WebRequest -Uri $Url -Method Delete -Headers @{ Authorization = "Bearer $tok"; 'mcp-session-id' = $sid } -UseBasicParsing -TimeoutSec 10 } catch { } }
        $tok = $null
        if ("$($r.Content)" -match '"serverInfo"') { $v = ''; if ("$($r.Content)" -match '"serverInfo"\s*:\s*\{[^}]*?"version"\s*:\s*"([^"]+)"') { $v = $Matches[1] }; return "PASS $([int]$r.StatusCode) version=$v" }
        return "FAIL $([int]$r.StatusCode) no serverInfo" }
    catch { $tok = $null; $resp = $_.Exception.Response; if ($resp) { return "FAIL $([int]$resp.StatusCode)" } else { return "FAIL $($_.Exception.Message)" } }
}
function Test-GatewayStudio {
    # Same check as billet-suite tools/tower-update-5: a Studio call THROUGH the gateway (offline help topics, Studio untouched).
    $tf = Join-Path $baw 'MCP\.billet-mcp-token'
    $tok = (Get-Content $tf -Raw -ErrorAction SilentlyContinue); if (-not $tok) { return 'SKIPPED (no gateway token file)' }; $tok = $tok.Trim()
    $body = '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"resolve_passthrough","arguments":{"tool":"knowledge","arguments":{"action":"topics"}}}}'
    try { $r = Invoke-WebRequest -Uri 'http://127.0.0.1:8001/mcp' -Method Post -Headers @{ Authorization = "Bearer $tok" } -ContentType 'application/json' -Body $body -UseBasicParsing -TimeoutSec 90
        $raw = "$($r.Content)"; $tok = $null
        if ($raw -match 'Missing session') { return 'FAIL (Studio bridge refused: Missing session ID)' }
        if ($raw -match 'topics' -and $raw -match 'success') { return 'PASS (Studio answered through the gateway)' }
        return "FAIL other answer: $($raw.Substring(0, [Math]::Min(200, $raw.Length)))" }
    catch { $tok = $null; $resp = $_.Exception.Response; if ($resp) { return "FAIL $([int]$resp.StatusCode)" } else { return "FAIL $($_.Exception.Message)" } }
}
function Get-Ver { param([int]$Port) try { return (Invoke-RestMethod -Uri "http://127.0.0.1:$Port/health" -TimeoutSec 10).version } catch { return 'DOWN' } }
function Get-ControlLevel {
    $l = Get-ChildItem (Join-Path $baw 'MCP\logs') -Filter 'billet-mcp-server*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 2
    foreach ($f in $l) { $m = Get-Content $f.FullName -Tail 400 -ErrorAction SilentlyContinue | Where-Object { $_ -match 'Agent control level' } | Select-Object -Last 1; if ($m) { return $m.Trim() } }
    return '(no control-level line found in the gateway log)'
}
function Health-All { param([string]$Label)
    Write-Rpt "--- health ($Label)"
    Write-Rpt "  8000 MCP local : $(Test-Mcp 'http://127.0.0.1:8000/mcp')"
    Write-Rpt "  8000 MCP serve : $(Test-Mcp 'https://ryzen9tower.tailf1d39e.ts.net:10000/mcp')"
    Write-Rpt "  Studio via gateway 8001 : $(Test-GatewayStudio)"
    Write-Rpt "  versions: gateway $(Get-Ver 8001)  remote $(Get-Ver 8002)"
    Write-Rpt "  gateway: $(Get-ControlLevel)"
    foreach ($u in 'http://127.0.0.1:8001/health', 'http://127.0.0.1:8002/health', 'https://ryzen9tower.tailf1d39e.ts.net/health', 'https://ryzen9tower.tailf1d39e.ts.net:8443/health') {
        try { $r = Invoke-WebRequest -Uri $u -UseBasicParsing -TimeoutSec 15; Write-Rpt "  $u -> $([int]$r.StatusCode) $((("$($r.Content)" -split ',') | Select-Object -First 3) -join ',')" }
        catch { $resp = $_.Exception.Response; if ($resp) { Write-Rpt "  $u -> $([int]$resp.StatusCode)" } else { Write-Rpt "  $u -> NO RESPONSE" } }
    }
}

Write-Rpt "Setup under test: $setup  bytes=$((Get-Item $setup).Length)  sha256=$((Get-FileHash $setup).Hash.Substring(0,16))"
Write-Rpt "Installed version before: $((Get-ItemProperty 'HKCU:\Software\Billet Audio Works\Billet Pro' -ErrorAction SilentlyContinue).Version)"

# 1 backup
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$bk = Join-Path $env:USERPROFILE "Billet-pro-backup-$ts"
foreach ($d in 'Billet Pro', 'MCP') {
    $rc = Start-Process -FilePath "$env:SystemRoot\System32\robocopy.exe" -ArgumentList "`"$(Join-Path $baw $d)`" `"$(Join-Path $bk $d)`" /E /R:1 /W:1 /XD logs __pycache__ /NFL /NDL /NP /NJH /NJS" -WindowStyle Hidden -PassThru
    $null = $rc.Handle; $rc.WaitForExit()
    Write-Rpt "backup $d -> exit $($rc.ExitCode) (0-7 ok)"
    if ($rc.ExitCode -ge 8) { Write-Rpt 'STOPPED: backup failed'; Write-Rpt 'DONE'; exit 1 }
}
Write-Rpt "BACKUP: $bk"

# 2 syntax check
Write-Rpt ""; Write-Rpt "===== syntax check ====="
$bad = 0
Get-ChildItem (Join-Path $here 'parse') -Filter *.ps1 | ForEach-Object {
    $t = $null; $e = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($_.FullName, [ref]$t, [ref]$e)
    Write-Rpt "$($_.Name): $(@($e).Count) parse error(s)"
    foreach ($x in $e) { Write-Rpt "   line $($x.Extent.StartLineNumber): $($x.Message)"; $bad++ }
}
if ($bad) { Write-Rpt 'STOPPED: parse errors - not installing'; Write-Rpt 'DONE'; exit 1 }

# 3 Clean Up scan only
Write-Rpt ""; Write-Rpt "===== Clean Up (scan only, nothing removed) ====="
$cl = & powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File (Join-Path $here 'Billet-Cleanup.ps1') -ScanOnly 2>&1
$clLog = "$($cl | Select-Object -Last 1)".Trim()
Write-Rpt "exit=$LASTEXITCODE log=$clLog"
if ($clLog -and (Test-Path $clLog)) { Get-Content $clLog | ForEach-Object { Write-Rpt "  | $_" } } else { Write-Rpt "  output: $($cl -join ' | ')" }

# 4 before
Write-Rpt ""; Health-All 'before install'

# 5 silent install
Write-Rpt ""; Write-Rpt "===== silent install: Setup /S ====="
$sw = [Diagnostics.Stopwatch]::StartNew()
$p = Start-Process -FilePath $setup -ArgumentList '/S' -PassThru
$null = $p.Handle
if (-not $p.WaitForExit(1800000)) { Write-Rpt 'STOPPED: Setup still running after 30 min' } else { Write-Rpt "Setup exit code: $($p.ExitCode)  ($([int]$sw.Elapsed.TotalSeconds) s)" }
$logs = Join-Path $baw 'Billet Pro\logs'
$ptr = Join-Path $logs 'install-latest.txt'
$il = $null; if (Test-Path $ptr) { $n = (Get-Content $ptr -Raw).Trim(); if ($n) { $il = Join-Path $logs $n } }
if (-not $il -or -not (Test-Path $il)) { $il = (Get-ChildItem $logs -Filter 'install-*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1).FullName }
Write-Rpt "install log: $il"
if ($il) {
    $lines = @(Get-Content $il -ErrorAction SilentlyContinue)
    Write-Rpt "  [FAIL] lines: $(@($lines | Where-Object { $_ -match '\[FAIL\]' }).Count)   [SKIPPED] lines: $(@($lines | Where-Object { $_ -match '\[SKIPPED\]' }).Count)"
    $lines | Where-Object { $_ -match '\[FAIL\]|\[SKIPPED\]|\[WARN\]' -and $_ -notmatch '(?i)token' } | Select-Object -Last 15 | ForEach-Object { Write-Rpt "  ! $($_.Substring(0, [Math]::Min(260, $_.Length)))" }
    Write-Rpt "  --- last 25 lines"
    $lines | Where-Object { $_ -notmatch '(?i)token' } | Select-Object -Last 25 | ForEach-Object { Write-Rpt "  | $($_.Substring(0, [Math]::Min(260, $_.Length)))" }
}
Write-Rpt "Installed version after: $((Get-ItemProperty 'HKCU:\Software\Billet Audio Works\Billet Pro' -ErrorAction SilentlyContinue).Version)"
foreach ($f in (Join-Path $baw 'Billet Pro\Billet-MCP-Pro-Tray.ps1'), (Join-Path $baw 'Billet Pro\Billet-Cleanup.ps1'), (Join-Path $baw 'MCP\scripts\Repair-Billet-Bridge-Venv.ps1'), (Join-Path $baw 'Billet Pro\mcp\billet_mcp_server.py'), (Join-Path $baw 'Billet Pro\mcp\remote\billet_remote_server.py')) {
    if (Test-Path $f) {
        $v = (Select-String -Path $f -Pattern "TrayVersion = '([^']+)'|^VERSION = `"([^`"]+)`"" | Select-Object -First 1)
        $vv = ''; if ($v) { $vv = ($v.Matches[0].Groups[1].Value + $v.Matches[0].Groups[2].Value) }
        Write-Rpt "present: $f $vv"
    } else { Write-Rpt "MISSING: $f" }
}
$sm = Join-Path ([Environment]::GetFolderPath('Programs')) 'Billet Audio Works\Billet MCP Pro\Clean Up Billet MCP Pro.lnk'
Write-Rpt "Clean Up Start Menu shortcut: $(Test-Path $sm)"

# 6 after (give the starts time)
Start-Sleep -Seconds 45
Write-Rpt ""; Health-All 'after install'

# ---- verdict + rollback for gateway / Remote Control ----
$gw = Get-Ver 8001; $rc = Get-Ver 8002; $st = Test-GatewayStudio; $br = Test-Mcp 'http://127.0.0.1:8000/mcp'
$ok = ($gw -eq '0.8.0') -and ($rc -eq '0.8.0') -and ($st -like 'PASS*' -or $st -like 'SKIPPED*') -and ($br -like 'PASS*')
Write-Rpt ""; Write-Rpt "VERDICT: gateway=$gw remote=$rc studio-via-gateway=[$st] bridge=[$br] -> $(if ($ok) { 'PASS' } else { 'FAIL' })"
if (-not $ok -and ($gw -ne '0.8.0' -or $rc -ne '0.8.0' -or $st -like 'FAIL*')) {
    Write-Rpt "===== ROLLBACK: restoring Billet Pro\mcp from $bk and restarting gateway + Remote Control ====="
    $rr = Start-Process -FilePath "$env:SystemRoot\System32\robocopy.exe" -ArgumentList "`"$(Join-Path $bk 'Billet Pro\mcp')`" `"$(Join-Path $baw 'Billet Pro\mcp')`" /E /R:1 /W:1 /NFL /NDL /NP /NJH /NJS" -WindowStyle Hidden -PassThru
    $null = $rr.Handle; $rr.WaitForExit(); Write-Rpt "restore exit $($rr.ExitCode)"
    foreach ($pp in @(@(8001, 'billet_mcp_server\.py', 'mcp\Start-Billet-MCP.ps1'), @(8002, 'billet_remote_server\.py', 'mcp\remote\Start-Billet-MCP-Remote.ps1'))) {
        foreach ($c in @(Get-NetTCPConnection -LocalPort $pp[0] -State Listen -ErrorAction SilentlyContinue)) {
            $w = Get-CimInstance Win32_Process -Filter "ProcessId=$($c.OwningProcess)"; if ($w -and "$($w.CommandLine)" -match $pp[1]) { Stop-Process -Id $w.ProcessId -Force -ErrorAction SilentlyContinue }
        }
        Start-Sleep -Seconds 2
        $sargs = @('-NoProfile', '-WindowStyle', 'Hidden', '-ExecutionPolicy', 'Bypass', '-File', "`"$(Join-Path $baw ('Billet Pro\' + $pp[2]))`"")
        if ($pp[0] -eq 8002) { $sargs += @('-By', 'Installer', '-NonInteractive') } else { $sargs += '-NonInteractive' }
        Start-Process powershell.exe -ArgumentList $sargs -WindowStyle Hidden
    }
    Start-Sleep -Seconds 40
    Write-Rpt "after rollback: gateway $(Get-Ver 8001) remote $(Get-Ver 8002) studio-via-gateway [$(Test-GatewayStudio)]"
}
$tl = Join-Path $la 'davinci-resolve-mcp\logs\tray-server.log'
Write-Rpt "--- tray-server.log (last 12, no token lines)"
Get-Content $tl -Tail 40 -ErrorAction SilentlyContinue | Where-Object { $_ -notmatch '(?i)token|bearer' } | Select-Object -Last 12 | ForEach-Object { Write-Rpt "  | $($_.Substring(0, [Math]::Min(260, $_.Length)))" }
Write-Rpt "DONE"
