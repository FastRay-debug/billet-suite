# Billet-Editor-Cleanup.ps1 - Billet Quick Editor Setup "Clean Up" (v1.0.27).
# Finds and removes leftovers from earlier or failed Billet Quick Editor installs, or removes the Editor completely.
# Only touches Billet Quick Editor's own files: Billet MCP Suite, Billet Suite, AI Stems and anything else under
# %LOCALAPPDATA%\Billet Audio Works are left alone. Log: %LOCALAPPDATA%\Billet Audio Works\Logs.
# Ported from Billet MCP Suite's Billet-Cleanup.ps1 (v1.3.12), same two buttons and the same rules.
# Usage: powershell -STA -NoProfile -ExecutionPolicy Bypass -File Billet-Editor-Cleanup.ps1 [-Mode Leftovers|Everything] [-Yes] [-ScanOnly]
# -ScanOnly: list what would be removed (log only), remove nothing, show nothing.
param([ValidateSet('', 'Leftovers', 'Everything')][string]$Mode = '', [switch]$Yes, [switch]$ScanOnly)
if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$la       = $env:LOCALAPPDATA
$baw      = Join-Path $la 'Billet Audio Works'
$instDir  = Join-Path $baw 'Editor'
$studio   = Join-Path $env:APPDATA 'Blackmagic Design\DaVinci Resolve\Support'
$fusionT  = Join-Path $studio 'Fusion\Templates\Edit\Billet Audio Works'
$fusionS  = Join-Path $studio 'Fusion\Scripts\Billet Audio Works'
$lutDir   = Join-Path $studio 'LUT'
$tempLogs = Join-Path $env:TEMP 'Billet-Quick-Editor-logs'
$desk     = [Environment]::GetFolderPath('Desktop')
$smp      = [Environment]::GetFolderPath('Programs')
$startup  = [Environment]::GetFolderPath('Startup')
$smEditor = Join-Path $smp 'Billet Audio Works\Billet Quick Editor'
$logDir   = Join-Path $baw 'Logs'
New-Item -ItemType Directory -Force -Path $logDir -ErrorAction SilentlyContinue | Out-Null
$log = Join-Path $logDir ("editor-cleanup-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
function Write-Log { param([string]$t) Add-Content -Path $log -Value "$(Get-Date -Format 'HH:mm:ss') $t" -Encoding UTF8 }
Write-Log "Billet Quick Editor Clean Up v1.0.27 - mode '$Mode'"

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

    # temp logs written before the install folder existed
    if (Test-Path $tempLogs) {
        Get-ChildItem $tempLogs -Force -File -ErrorAction SilentlyContinue | Where-Object { Older $_ 1 } | ForEach-Object { Add-Item $_.FullName 'temp install log (1+ day old)' }
    }
    Get-ChildItem $env:TEMP -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'Billet-Quick-Editor-Setup*' -or $_.Name -like 'billet-editor-*' } | ForEach-Object { Add-Item $_.FullName 'temp leftover from an earlier install' }

    if (Test-Path $instDir) {
        # cancelled / failed install markers
        foreach ($n in 'logs\install-cancel.txt', 'logs\install-cancelled.txt', 'logs\install-pid.txt', 'install-cancelled.txt', 'manual-downloads.txt') {
            $p = Join-Path $instDir $n
            if ($n -eq 'logs\install-pid.txt' -and (Test-Path $p)) {
                $pidTxt = "$(Get-Content $p -Raw -ErrorAction SilentlyContinue)".Trim()
                if ($pidTxt -match '^\d+$' -and (Get-Process -Id ([int]$pidTxt) -ErrorAction SilentlyContinue)) { continue }  # install still running
            }
            Add-Item $p 'left by a cancelled or failed install'
        }
        # old numbered install logs (keeps the newest 3)
        Get-ChildItem (Join-Path $instDir 'logs') -Force -File -Filter 'install-*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -Skip 3 | Where-Object { Older $_ 14 } | ForEach-Object { Add-Item $_.FullName 'old install log (keeps the newest 3)' }
        # old script backups
        Get-ChildItem $instDir -Force -File -Filter '*.bak-*' -Recurse -ErrorAction SilentlyContinue | Where-Object { Older $_ 30 } | ForEach-Object { Add-Item $_.FullName 'old backup (30+ days)' }
    }

    # broken Editor shortcuts (point at a file that is gone)
    $sh = New-Object -ComObject WScript.Shell
    foreach ($dir in $desk, $smEditor, $startup) {
        Get-ChildItem $dir -Force -Filter 'Billet*.lnk' -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'Quick Editor|Kill Switch' } | ForEach-Object {
            $lnk = $sh.CreateShortcut($_.FullName)
            if ("$($lnk.Arguments)" -match '-File\s+"([^"]+)"') { if (-not (Test-Path $Matches[1])) { Add-Item $_.FullName "shortcut points to a missing file ($($Matches[1]))" } }
            elseif ($lnk.TargetPath -and -not (Test-Path $lnk.TargetPath)) { Add-Item $_.FullName 'shortcut points to a missing file' }
        }
    }
    # Studio presets left behind when the Editor itself is gone
    if (-not (Test-Path (Join-Path $instDir 'BilletQuickEditor.ps1'))) {
        Add-Item $fusionT 'Billet Fusion templates in Studio (the Editor is no longer installed)'
        Add-Item $fusionS 'Billet Fusion scripts in Studio (the Editor is no longer installed)'
        Get-ChildItem $lutDir -Force -File -Filter 'Billet-*.cube' -ErrorAction SilentlyContinue | ForEach-Object { Add-Item $_.FullName 'Billet LUT in Studio (the Editor is no longer installed)' }
    }
    # orphaned uninstall entries (their uninstall.exe is gone)
    $uk = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall'
    Get-ChildItem $uk -ErrorAction SilentlyContinue | ForEach-Object {
        $v = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
        if ($_.PSChildName -eq 'BilletEditor' -or "$($v.DisplayName)" -match '^Billet (Audio Works )?Quick Editor') {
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

function Stop-EditorProcesses {
    $pat = [regex]::Escape($instDir)
    Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessId -ne $PID -and $_.Name -match '^(powershell|pwsh|pythonw?|python3\.\d+|ffmpeg|cmd)\.exe$' -and "$($_.CommandLine)" -match $pat } | ForEach-Object {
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
    $f.Text = 'Billet Quick Editor - Clean Up'; $f.Size = New-Object System.Drawing.Size(760, 520); $f.StartPosition = 'CenterScreen'; $f.TopMost = $true
    $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false
    $icon = Join-Path $PSScriptRoot 'billet-quick-editor-b.ico'; if (Test-Path $icon) { $f.Icon = New-Object System.Drawing.Icon($icon) }
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Location = '12,10'; $lbl.Size = '720,40'
    $lbl.Text = "Found $($items.Count) leftover item(s) from earlier or failed Billet Quick Editor installs ($([math]::Round($total / 1MB, 1)) MB). Only Billet Quick Editor files are listed - your other Billet apps are not touched."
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
    $tip.Text = "Remove everything: runs the normal uninstaller, then removes what it left behind. Log: $logDir"
    $f.Controls.Add($tip)
    [void]$f.ShowDialog()
}
if (-not $Mode) { Write-Log 'cancelled'; exit 0 }

if ($Mode -eq 'Leftovers') {
    $r = Remove-Items $items
    Write-Log "leftovers done: removed $($r[0]), could not remove $($r[1])"
    if (-not $Yes) { [void][System.Windows.Forms.MessageBox]::Show("Clean Up finished.`n`nRemoved: $($r[0])`nCould not remove: $($r[1])`n`nLog: $log", 'Billet Quick Editor - Clean Up', 'OK', 'Information') }
    exit 0
}

# ---------- Everything ----------
if (-not $Yes) {
    $a = [System.Windows.Forms.MessageBox]::Show("Remove Billet Quick Editor completely?`n`nThis stops the Editor, runs its uninstaller, then deletes what is left:`n`n$instDir`nBillet Fusion templates, scripts and LUTs in Studio`nEditor shortcuts and settings`n`nYour own videos and projects are not touched. Billet MCP Suite, Billet Suite, AI Stems and other Billet apps are kept.", 'Billet Quick Editor - Remove everything', 'YesNo', 'Warning', 'Button2')
    if ($a -ne 'Yes') { Write-Log 'remove everything: cancelled at confirm'; exit 0 }
}
Stop-EditorProcesses
$un = Join-Path $instDir 'uninstall.exe'
if (Test-Path $un) {
    Write-Log "running uninstaller: $un"
    # _?= keeps NSIS from copying itself to TEMP, so this waits for the real uninstall to finish
    $p = Start-Process -FilePath $un -ArgumentList "_?=$instDir" -PassThru
    $null = $p.Handle  # PS 5.1: without this ExitCode is $null
    $p.WaitForExit()
    Write-Log "uninstaller exit code: $($p.ExitCode)"
    Remove-Item -LiteralPath $un -Force -ErrorAction SilentlyContinue
} else { Write-Log 'no uninstall.exe found - sweeping only' }
Stop-EditorProcesses
$sweep = New-Object System.Collections.Generic.List[object]
foreach ($i in (Get-Leftovers)) { $sweep.Add($i) }
foreach ($d in $instDir, $fusionT, $fusionS, $tempLogs, $smEditor) { if (Test-Path $d) { $sweep.Add([pscustomobject]@{ Path = $d; Why = 'Billet Quick Editor folder left after uninstall'; Kind = 'path' }) } }
Get-ChildItem $lutDir -Force -File -Filter 'Billet-*.cube' -ErrorAction SilentlyContinue | ForEach-Object { $sweep.Add([pscustomobject]@{ Path = $_.FullName; Why = 'Billet LUT in Studio'; Kind = 'path' }) }
foreach ($l in (Join-Path $desk 'Billet Quick Editor.lnk'), (Join-Path $startup 'Billet Quick Editor.lnk')) {
    if (Test-Path $l) { $sweep.Add([pscustomobject]@{ Path = $l; Why = 'Billet Quick Editor shortcut'; Kind = 'path' }) }
}
foreach ($k in 'HKCU:\Software\Billet Audio Works\Editor', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\BilletEditor') {
    if (Test-Path $k) { $sweep.Add([pscustomobject]@{ Path = $k; Why = 'Billet Quick Editor registry key'; Kind = 'reg' }) }
}
# de-duplicate (a path can be both a leftover and a folder above)
$seen = @{}; $unique = New-Object System.Collections.Generic.List[object]
foreach ($i in $sweep) { if (-not $seen.ContainsKey($i.Path)) { $seen[$i.Path] = $true; $unique.Add($i) } }
$r = Remove-Items $unique
# remove the Start Menu parent only if it is now empty
$smBaw = Join-Path $smp 'Billet Audio Works'
if ((Test-Path $smBaw) -and -not (Get-ChildItem $smBaw -Force -ErrorAction SilentlyContinue)) { Remove-Item -LiteralPath $smBaw -Force -ErrorAction SilentlyContinue }
Write-Log "remove everything done: removed $($r[0]), could not remove $($r[1])"
$msg = "Billet Quick Editor has been removed.`n`nRemoved: $($r[0])`nCould not remove: $($r[1])`n`nLog: $log"
if (-not $Yes) { [void][System.Windows.Forms.MessageBox]::Show($msg, 'Billet Quick Editor - Clean Up', 'OK', 'Information') }
exit 0
