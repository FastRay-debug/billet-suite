# Billet-Cleanup.ps1 - Billet MCP Suite Setup "Clean Up" (v1.3.12).
# Finds and removes leftovers from earlier or failed Billet MCP Suite installs, or removes Billet MCP Suite completely.
# Only touches Billet MCP Suite's own files: Billet Suite, Quick Editor, AI Stems and anything else under
# %LOCALAPPDATA%\Billet Audio Works are left alone. Never prints a token. Log: %LOCALAPPDATA%\Billet Audio Works\Logs.
# Usage: powershell -STA -NoProfile -ExecutionPolicy Bypass -File Billet-Cleanup.ps1 [-Mode Leftovers|Everything] [-Yes] [-ScanOnly]
# -ScanOnly: list what would be removed (log only), remove nothing, show nothing.
param([ValidateSet('', 'Leftovers', 'Everything')][string]$Mode = '', [switch]$Yes, [switch]$ScanOnly)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$la      = $env:LOCALAPPDATA
$baw     = Join-Path $la 'Billet Audio Works'
$instDir = Join-Path $baw 'Billet Pro'
$mcpDir  = Join-Path $baw 'MCP'
$bridge  = Join-Path $la 'davinci-resolve-mcp'
$legacy  = Join-Path $baw 'Resolve MCP'
$desk    = [Environment]::GetFolderPath('Desktop')
$smp     = [Environment]::GetFolderPath('Programs')
$startup = [Environment]::GetFolderPath('Startup')
$logDir  = Join-Path $baw 'Logs'
New-Item -ItemType Directory -Force -Path $logDir -ErrorAction SilentlyContinue | Out-Null
$log = Join-Path $logDir ("cleanup-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
function Write-Log { param([string]$t) Add-Content -Path $log -Value "$(Get-Date -Format 'HH:mm:ss') $t" -Encoding UTF8 }
Write-Log "Billet MCP Suite Clean Up v1.3.12 - mode '$Mode'"

function Older { param($item, [double]$days) return ($item.LastWriteTime -lt (Get-Date).AddDays(-$days)) }
function Size-Of { param([string]$p)
    if (-not (Test-Path -LiteralPath $p)) { return 0 }
    $i = Get-Item -LiteralPath $p -Force
    if ($i.PSIsContainer) { return [long](Get-ChildItem -LiteralPath $p -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum }
    return [long]$i.Length
}

# ---------- leftover scan ----------
function Get-Leftovers {
    $found = New-Object System.Collections.Generic.List[object]
    function Add-Item { param([string]$Path, [string]$Why) if (Test-Path -LiteralPath $Path) { $found.Add([pscustomobject]@{ Path = $Path; Why = $Why; Kind = 'path' }) } }

    # temp files from installs and venv repairs
    foreach ($n in 'billet-venv-pip-out.log', 'billet-venv-pip-err.log', 'billet-install-venv-pip-out.log', 'billet-install-venv-pip-err.log', 'billet-mcp-constraints.txt') { Add-Item (Join-Path $env:TEMP $n) 'temp file from a venv repair' }
    Get-ChildItem $env:TEMP -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'Billet-MCP-Pro*' -or $_.Name -like 'billet-install-*' } | ForEach-Object { Add-Item $_.FullName 'temp leftover from an earlier install' }

    # dead sync scratch from interrupted bridge updates
    if (Test-Path $bridge) {
        Get-ChildItem $bridge -Force -ErrorAction SilentlyContinue | Where-Object { ($_.Name -like '.sync-staging-*' -or $_.Name -like '.sync-retired-*' -or $_.Name -like '.sync.lock*') -and (Older $_ 0.05) } | ForEach-Object { Add-Item $_.FullName 'interrupted bridge update' }
        $pidFile = Join-Path $bridge 'logs\tray.pid'
        if (Test-Path $pidFile) {
            $p = (Get-Content $pidFile -Raw -ErrorAction SilentlyContinue)
            $alive = $false; if ("$p".Trim() -match '^\d+$') { $alive = [bool](Get-Process -Id ([int]$p.Trim()) -ErrorAction SilentlyContinue) }
            if (-not $alive) { Add-Item $pidFile 'tray.pid of a tray that is no longer running' }
        }
        Get-ChildItem (Join-Path $bridge 'logs') -Force -File -ErrorAction SilentlyContinue | Where-Object { ($_.Name -match '^server-(direct-)?\d{8}-\d{6}(-error)?\.log$') -and (Older $_ 7) } | ForEach-Object { Add-Item $_.FullName 'old rotated server log (7+ days)' }
        Get-ChildItem $bridge -Force -File -Filter 'Billet-MCP-Pro-Tray.ps1.bak-*' -ErrorAction SilentlyContinue | Where-Object { Older $_ 30 } | ForEach-Object { Add-Item $_.FullName 'old tray backup (30+ days)' }
    }
    # failed / cancelled install markers and old install logs in the install folder
    if (Test-Path $instDir) {
        foreach ($n in 'install-cancelled.txt', 'install-progress.txt', 'manual-downloads.txt', 'logs\install-cancelled.txt', 'logs\install-progress.txt') { Add-Item (Join-Path $instDir $n) 'left by a cancelled or failed install' }
        Get-ChildItem (Join-Path $instDir 'logs') -Force -File -Filter 'install-*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -Skip 3 | Where-Object { Older $_ 14 } | ForEach-Object { Add-Item $_.FullName 'old install log (keeps the newest 3)' }
        Get-ChildItem $instDir -Force -File -Filter 'Billet-MCP-Pro-Tray.ps1.bak-*' -ErrorAction SilentlyContinue | Where-Object { Older $_ 30 } | ForEach-Object { Add-Item $_.FullName 'old tray backup (30+ days)' }
    }
    if (Test-Path (Join-Path $mcpDir 'scripts')) {
        Get-ChildItem (Join-Path $mcpDir 'scripts') -Force -File -Filter '*.bak-*' -ErrorAction SilentlyContinue | Where-Object { Older $_ 30 } | ForEach-Object { Add-Item $_.FullName 'old script backup (30+ days)' }
    }
    # pre-rename "Resolve MCP" install (files only - its uninstaller is NOT run, it would remove the shared bridge)
    if ((Test-Path $legacy) -and (Test-Path $instDir)) { Add-Item $legacy 'pre-rename Resolve MCP install folder (replaced by Billet Pro)' }

    # legacy and broken shortcuts
    $legacyLinks = @(
        (Join-Path $desk 'Billet Pro Tray.lnk'), (Join-Path $desk 'Billet Pro Installer.lnk'), (Join-Path $desk 'Resolve MCP Tray.lnk'), (Join-Path $desk 'Resolve MCP Installer.lnk'),
        (Join-Path $desk 'Start-Billet-Pro.bat'), (Join-Path $smp 'Billet Pro Tray.lnk'),
        (Join-Path $smp 'Billet Audio Works\Billet Pro\Billet Pro Tray.lnk'), (Join-Path $smp 'Billet Audio Works\Billet Pro\Billet Pro Installer.lnk'), (Join-Path $smp 'Billet Audio Works\Billet Pro\Uninstall Billet Pro.lnk'),
        (Join-Path $smp 'Billet Audio Works\Resolve MCP Bridge'), (Join-Path $startup 'Billet Pro Tray.lnk'))
    foreach ($l in $legacyLinks) { Add-Item $l 'old shortcut from before the rename' }
    $sh = New-Object -ComObject WScript.Shell
    foreach ($dir in $desk, (Join-Path $smp 'Billet Audio Works\Billet MCP Suite'), (Join-Path $smp 'Billet Audio Works\Billet MCP Pro'), $startup) {
        Get-ChildItem $dir -Force -Filter 'Billet MCP*.lnk' -ErrorAction SilentlyContinue | ForEach-Object {
            $lnk = $sh.CreateShortcut($_.FullName)
            if ("$($lnk.Arguments)" -match '-File\s+"([^"]+)"') { if (-not (Test-Path $Matches[1])) { Add-Item $_.FullName "shortcut points to a missing file ($($Matches[1]))" } }
            elseif ($lnk.TargetPath -and -not (Test-Path $lnk.TargetPath)) { Add-Item $_.FullName 'shortcut points to a missing file' }
        }
    }
    # orphaned uninstall entries (their uninstall.exe is gone)
    $uk = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall'
    Get-ChildItem $uk -ErrorAction SilentlyContinue | ForEach-Object {
        $v = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
        if ("$($v.DisplayName)" -match '^(Billet MCP Suite|Billet MCP Pro|Billet Pro|Resolve MCP)') {
            $exe = ("$($v.UninstallString)" -replace '^"([^"]+)".*$', '$1')
            if ($exe -and -not (Test-Path $exe)) { $found.Add([pscustomobject]@{ Path = $_.PSPath; Why = "orphaned uninstall entry '$($v.DisplayName)'"; Kind = 'reg' }) }
        }
    }
    return $found
}

function Remove-Items { param($items)
    $ok = 0; $fail = 0
    foreach ($i in $items) {
        try {
            if ($i.Kind -eq 'reg') { Remove-Item -Path $i.Path -Recurse -Force -ErrorAction Stop }
            else { Remove-Item -LiteralPath $i.Path -Recurse -Force -ErrorAction Stop }
            Write-Log "removed: $($i.Path)  ($($i.Why))"; $ok++
        } catch { Write-Log "could not remove: $($i.Path) - $($_.Exception.Message)"; $fail++ }
    }
    return @($ok, $fail)
}

function Backup-Tokens {
    $bk = Join-Path $env:USERPROFILE ("Billet-token-backup-{0}" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
    $n = 0
    foreach ($f in (Join-Path $bridge '.mcp-token'), (Join-Path $mcpDir '.billet-mcp-token'), (Join-Path $mcpDir 'billet_mcp_local.json')) {
        if (Test-Path $f) { New-Item -ItemType Directory -Force -Path $bk | Out-Null; Copy-Item -LiteralPath $f -Destination (Join-Path $bk ([IO.Path]::GetFileName($f))) -Force; $n++ }
    }
    if ($n) { Write-Log "token backup: $bk ($n files)"; return $bk }
    return $null
}

function Stop-BilletProcesses {
    $pat = [regex]::Escape($instDir) + '|' + [regex]::Escape($mcpDir) + '|' + [regex]::Escape($bridge)
    Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessId -ne $PID -and $_.Name -match '^(powershell|pwsh|pythonw?|python3\.\d+|node|wscript|cscript|cmd)\.exe$' -and "$($_.CommandLine)" -match $pat } | ForEach-Object {
        Write-Log "stopping PID $($_.ProcessId) $($_.Name)"; Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
    }
    Start-Sleep -Seconds 2
}

# ---------- UI ----------
$items = Get-Leftovers
$total = 0; foreach ($i in $items) { if ($i.Kind -eq 'path') { $total += (Size-Of $i.Path) } }
Write-Log "scan found $($items.Count) leftover item(s), $([math]::Round($total / 1MB, 1)) MB"
foreach ($i in $items) { Write-Log "  found: $($i.Path)  ($($i.Why))" }
if ($ScanOnly) { Write-Log 'scan only - nothing removed'; Write-Output $log; exit 0 }

if (-not $Mode) {
    $f = New-Object System.Windows.Forms.Form
    $f.Text = 'Billet MCP Suite - Clean Up'; $f.Size = New-Object System.Drawing.Size(760, 520); $f.StartPosition = 'CenterScreen'; $f.TopMost = $true
    $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false
    $icon = Join-Path $PSScriptRoot 'billet.ico'; if (Test-Path $icon) { $f.Icon = New-Object System.Drawing.Icon($icon) }
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Location = '12,10'; $lbl.Size = '720,40'
    $lbl.Text = "Found $($items.Count) leftover item(s) from earlier or failed Billet MCP Suite installs ($([math]::Round($total / 1MB, 1)) MB). Only Billet MCP Suite files are listed - your other Billet apps are not touched."
    $f.Controls.Add($lbl)
    $lb = New-Object System.Windows.Forms.ListBox
    $lb.Location = '12,55'; $lb.Size = '720,340'; $lb.HorizontalScrollbar = $true
    if ($items.Count -eq 0) { [void]$lb.Items.Add('No leftovers found - this machine is clean.') }
    foreach ($i in $items) { [void]$lb.Items.Add("$($i.Why):  $($i.Path)") }
    $f.Controls.Add($lb)
    $b1 = New-Object System.Windows.Forms.Button; $b1.Text = 'Remove leftovers'; $b1.Location = '12,410'; $b1.Size = '200,34'; $b1.Enabled = ($items.Count -gt 0)
    $b2 = New-Object System.Windows.Forms.Button; $b2.Text = 'Remove everything...'; $b2.Location = '222,410'; $b2.Size = '200,34'
    $b3 = New-Object System.Windows.Forms.Button; $b3.Text = 'Cancel'; $b3.Location = '612,410'; $b3.Size = '120,34'
    $b1.Add_Click({ $script:Mode = 'Leftovers'; $f.Close() }); $b2.Add_Click({ $script:Mode = 'Everything'; $f.Close() }); $b3.Add_Click({ $f.Close() })
    $f.Controls.AddRange(@($b1, $b2, $b3))
    $tip = New-Object System.Windows.Forms.Label; $tip.Location = '12,452'; $tip.Size = '720,20'
    $tip.Text = "Remove everything: backs up your tokens, runs the normal uninstaller, then removes what it left behind. Log: $logDir"
    $f.Controls.Add($tip)
    [void]$f.ShowDialog()
}
if (-not $Mode) { Write-Log 'cancelled'; exit 0 }

if ($Mode -eq 'Leftovers') {
    $r = Remove-Items $items
    Write-Log "leftovers done: removed $($r[0]), could not remove $($r[1])"
    if (-not $Yes) { [void][System.Windows.Forms.MessageBox]::Show("Clean Up finished.`n`nRemoved: $($r[0])`nCould not remove: $($r[1])`n`nLog: $log", 'Billet MCP Suite - Clean Up', 'OK', 'Information') }
    exit 0
}

# ---------- Everything ----------
if (-not $Yes) {
    $a = [System.Windows.Forms.MessageBox]::Show("Remove Billet MCP Suite completely?`n`nThis stops Billet MCP Suite (tray, bridge 8000, gateway 8001, Remote Control 8002), backs up your tokens to your user folder, runs the uninstaller, then deletes what is left:`n`n$instDir`n$mcpDir`n$bridge`n`nBillet Suite, Quick Editor, AI Stems and other Billet apps are kept.", 'Billet MCP Suite - Remove everything', 'YesNo', 'Warning', 'Button2')
    if ($a -ne 'Yes') { Write-Log 'remove everything: cancelled at confirm'; exit 0 }
}
$bk = Backup-Tokens
Stop-BilletProcesses
$un = Join-Path $instDir 'uninstall.exe'
if (Test-Path $un) {
    Write-Log "running uninstaller: $un"
    # _?= keeps NSIS from copying itself to TEMP, so this waits for the real uninstall to finish
    $p = Start-Process -FilePath $un -ArgumentList "_?=$instDir" -PassThru
    $null = $p.Handle
    $p.WaitForExit()
    Write-Log "uninstaller exit code: $($p.ExitCode)"
    Remove-Item -LiteralPath $un -Force -ErrorAction SilentlyContinue
} else { Write-Log 'no uninstall.exe found - sweeping only' }
Stop-BilletProcesses
$sweep = New-Object System.Collections.Generic.List[object]
foreach ($i in (Get-Leftovers)) { $sweep.Add($i) }
foreach ($d in $instDir, $mcpDir, $bridge, $legacy) { if (Test-Path $d) { $sweep.Add([pscustomobject]@{ Path = $d; Why = 'Billet MCP Suite folder left after uninstall'; Kind = 'path' }) } }
foreach ($l in (Join-Path $desk 'Billet MCP Suite Tray.lnk'), (Join-Path $desk 'Billet MCP Pro Tray.lnk'), (Join-Path $desk 'Start-Billet-MCP-Pro.bat'), (Join-Path $smp 'Billet Audio Works\Billet MCP Suite'), (Join-Path $smp 'Billet Audio Works\Billet MCP Pro'), (Join-Path $startup 'Billet MCP Suite Tray.lnk'), (Join-Path $startup 'Billet MCP Pro Tray.lnk')) {
    if (Test-Path $l) { $sweep.Add([pscustomobject]@{ Path = $l; Why = 'Billet MCP Suite shortcut'; Kind = 'path' }) }
}
foreach ($k in 'HKCU:\Software\Billet Audio Works\Billet Pro', 'HKCU:\Software\Billet Audio Works\Billet MCP Gateway', 'HKCU:\Software\Billet Audio Works\Billet MCP Suite', 'HKCU:\Software\Billet Audio Works\Billet MCP Pro', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\ResolveMCPBridge') {
    if (Test-Path $k) { $sweep.Add([pscustomobject]@{ Path = $k; Why = 'Billet MCP Suite registry key'; Kind = 'reg' }) }
}
$r = Remove-Items $sweep
# remove the Start Menu parent only if it is now empty
$smBaw = Join-Path $smp 'Billet Audio Works'
if ((Test-Path $smBaw) -and -not (Get-ChildItem $smBaw -Force -ErrorAction SilentlyContinue)) { Remove-Item -LiteralPath $smBaw -Force -ErrorAction SilentlyContinue }
Write-Log "remove everything done: removed $($r[0]), could not remove $($r[1])"
$msg = "Billet MCP Suite has been removed.`n`nRemoved: $($r[0])`nCould not remove: $($r[1])"
if ($bk) { $msg += "`n`nYour tokens were backed up to:`n$bk" }
$msg += "`n`nLog: $log"
if (-not $Yes) { [void][System.Windows.Forms.MessageBox]::Show($msg, 'Billet MCP Suite - Clean Up', 'OK', 'Information') }
exit 0
