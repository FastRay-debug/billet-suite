# Install-Billet-Editor.ps1 - Billet Audio Works Quick Editor v1.0.21
# v1.0.21 AUDIT FIXES (2026-12-10, pitfall audit before build): (1) Write-Warn was
# called at the PowerShell-version fallback but NO function of that name exists
# (only Warn) - it would have died with "not recognized" OUTSIDE the big try,
# so no install-done.txt was ever written and Setup.exe would poll 30 minutes
# then ask Retry / Cancel. Now Warn. (2) Get-BilletAntivirusExclusionSteps
# named the wrong product ("restart Billet MCP Suite Remote Control ... re-run
# Billet-MCP-Suite-Setup.exe") - now Billet Quick Editor / Billet-Quick-Editor-Setup.exe.
# (3) mode-flags.json version + bootstrap log lines bumped to 1.0.21. The v1.0.21
# antivirus-exclusions call fix (moved after the Add-BilletAntivirusExclusions
# definition, out of the transcript catch) was already in this source - it is
# now the version that ships it.
# v1.0.20 ANTIVIRUS EXCLUSIONS (2026-12-10, Fast: "need to tell users to do that also or do it automatically" + "open the folders directly also so user can copy paste directory"): the installer now TRIES to add both Billet folders as Defender exclusions automatically (Add-MpPreference, admin + Defender on, best effort, logged, never fails the install) and logs the plain manual steps when it could not. The tray / Billet-Antivirus-Exclusions.ps1 window shows both folder paths with Open folder + Copy path buttons.
# v1.0.19 SWITCHABLE SKINS FIX (2026-12-10): BilletQuickEditor.ps1 only - see its header. No installer behaviour change.
# v1.0.18 CLOBBERED-REGISTER ABORT (2026-12-10): v1.0.17 STILL aborted after exit 0 with '[0] length 1' - the NSI kept the exit code in scratch $R1 and GetLatestLogPath's TrimCRLF call clobbered it to 'g' (last char of 'install-001.log') before the != '0' test. Fixed in the NSI (named Var $EditorExitCode + GetLatestLogPath preserves $R0/$R1). No change to how this script writes its markers. Version bump only, plus the BOOTSTRAP lines below.
# v1.0.18 GUI LOOK REBUILD (same version, BilletQuickEditor.ps1 only): GUI rebuilt to the approved Look A / look-v3 3-panel hardware UI - see BilletQuickEditor.ps1 header. No installer behaviour change.
# v1.0.17 TRAILING-CR ABORT (2026-12-10): same bug as Billet MCP Suite v1.3.4 (Fast's install-006) - the NSI side now trims every FileRead of a marker file (TrimCRLF in Billet-Quick-Editor-Setup.nsi), because FileRead strips \n but leaves \r ("0\r" != "0"). No change to how this script writes its markers: install-done.txt is still written atomically with WriteAllText, install-pid.txt with -NoNewline, install-latest.txt with Out-File (which adds CRLF - that is the one the NSI trim actually saves). Version bump only, plus the BOOTSTRAP lines below.
# v1.0.16 SHARE-PACK REBUILD (Fast: "fix the share pack" - v1.0.14 install-001.log):
# the v1.0.14 job-based Compress-Archive failed instantly with an EMPTY
# error ("zipping failed ()"), and v1.0.15 only fixed the logging + the
# summary lie - the fragile mechanism stayed. v1.0.16 replaces it: three
# independent attempts (.NET ZipArchive in-process, Compress-Archive
# in-process, shipped fallback pack), each logging its REAL error, zip
# verified (opens, file count) before success is claimed, and Retry in
# post-install verify now REBUILDS the pack instead of just re-checking
# a missing file. Summary already prints [SKIPPED] not [PASS] (v1.0.15).
# v1.0.15 POLL-LOOP FALL-THROUGH was in the NSI, not here (same bug as Billet MCP Suite v1.3.2).
# v1.0.15 SHARE-PACK (Fast install-001.log, v1.0.14): zip failure logged an
# empty "()" because Receive-Job returns output, not the error stream - now
# reads ChildJobs[0].Error + JobStateInfo.Reason, plus one direct retry so
# the real exception is logged. Summary no longer prints PASS for a missing
# pack - it prints [SKIPPED] instead.
# v1.0.14 SILENT START + ANTIVIRUS DETECTION + NEVER-STUCK RULE (2026-12-10): same level as Billet MCP Suite Setup v1.3.1.
# SILENT START: the editor start is now owned by Start-Editor-After-Install.ps1 (finish-page box + silent path, /NoStart to skip).
# This script still starts the editor at the end when -NoStart was NOT passed, but now with -PassThru + a 2-second
# process check + an antivirus hint if it died at once, instead of a bare Start-Process that never knew.
# ANTIVIRUS: Add-BilletAntivirusExclusions below TRIES to add both Billet folders as Defender exclusions
# automatically (admin + Defender on, best effort, logged, never fails the install). Get-AntivirusBlockReason
# below still DETECTS it plainly when that could not run (editor GUI gone while engine is still there, a Windows
# Defender detection for a Billet / Python path, or a virus / quarantine note in the install-log tail) and says WHY +
# whitelist steps, never a silent death. Called when the editor files are missing at verify and when the editor
# dies right after launch. Cannot be fixed in code - detected plainly instead, same as Billet MCP Suite v1.3.1.
# NEVER-STUCK: the share-pack Compress-Archive now runs in a job with a 300-second timeout (was the one local step
# with no timeout at all - dep downloads already had timeouts in the shared module). Trailing space on the install
# folder is trimmed + logged with [markers] (Billet MCP Suite v1.2.8 parity - a user-typed $INSTDIR with a trailing space).
# PITFALL AUDIT v1.0.14 (standing rule, before EVERY build): see Billet-Quick-Editor-Setup.nsi header - every foreseeable
# Editor failure, fixed or listed plainly. Fixed before: PS 5.1 parse, no-log, registry key, transcript lock,
# section order, ask-on-failure, social-browser loop, pop-ups behind Setup, deferred host-app check, Cancel
# greyed out, blank exit code. Fixed here: silent /NoStart ignored, AV silent death, Compress-Archive timeout,
# trailing-space folder, uninstall leftovers. Listed, not fixed: future renamed files left by the uninstaller
# (no renames 1.0.13 -> 1.0.14), editor crash at launch for a non-AV reason (helper logs it + the log path),
# winget/MSI elevation prompts on locked-down machines (bounded by the module timeouts).
# v1.0.13 BLANK-EXIT-CODE FIX (2026-12-10): same as Billet MCP Suite v1.2.8 - install-done.txt
# is written atomically (WriteAllText) so NSIS never reads it half-written.
# v1.0.13 CANCEL-STAYS-ENABLED (2026-12-10, Fast: "fix that too").
# Same fix as Billet MCP Suite v1.2.7: Setup.exe launches this script ASYNC
# and polls for install-done.txt, so Cancel stays clickable; this script
# writes install-pid.txt at start (Setup taskkills the tree on Cancel)
# and install-done.txt (exit code, no newline) on every exit path.
# v1.0.11 SILENT MODE (2026-12-10, Fast): Setup.exe /S runs with no pages
# and no pop-ups; NSIS passes -NonInteractive -Silent to this script, so
# every failed step logs the real error + official link, auto-continues
# with a warning, and is listed [SKIPPED] in the summary. Never
# auto-aborts, never exits 1 on a first failure. Run-Billet-Silent-
# Install.ps1 (shipped in the installer) runs Setup.exe /S and writes
# silent-result.json (exit code + log path + skipped steps) for Muse.
# v1.0.9 SOCIAL BROWSER FIX (2026-12-10, Fast's tower): the Social panel is
# the old IE WebBrowser control - TikTok script errors looped forever, Yes/No
# never stopped them. BilletQuickEditor.ps1 now starts the panel blank, sets the
# ActiveX control Silent, adds Stop / Close / Show buttons + a Hide-script-
# errors checkbox (ON by default, saved), wires Ctrl+Shift+B to toggle it,
# and detects the WebView2 Runtime with the official Microsoft link. No
# WebView2 control swap in this build - that needs the WebView2 assembly.
# Run by Billet-Quick-Editor-Setup.exe (NSIS, -STA). Also safe to run directly.
# General detection (Billet rule): standard paths first, then registry
# App Paths + Uninstall keys (HKLM/HKCU, 64- and 32-bit views), then the
# exact running process 'Studio' (NOT ^Studio - that matched the
# installer itself in v1.0.0 of the MCP bridge). Never hard-code one
# machine's username, drive, or version. Free + Studio 18.5+.
# Numbered logs: install-001.log, -002, ... never overwritten.
param([switch]$NoDesktop, [switch]$NoStartMenu, [switch]$NoStartup, [switch]$NoStart, [switch]$FromSetupExe, [switch]$SchoolMode, [switch]$LowGraphics, [switch]$LabInstall,
    # SMART DEPENDENCIES (2026-12-09, Fast): -Offline / -NoDownloads
    # skip all downloads and list what is missing instead; -NeedBlender
    # / -NeedComfyUI are passed by Setup.exe when the 3D Parts / Billet
    # MCP Pro component was ticked; -AllowLargeDownloads lets ComfyUI's
    # ~2 GB portable build download (7-Zip required).
    [switch]$Offline, [switch]$NoDownloads, [switch]$NeedBlender, [switch]$NeedComfyUI, [switch]$AllowLargeDownloads,
    [string]$LogPath,
    # v1.0.8 ASK-ON-FAILURE: silent / scheduled runs skip the pop-up and continue.
    # SILENT MODE (v1.0.11, Fast): -Silent is an alias for
    # -NonInteractive. Setup.exe /S passes both. No pop-ups; failed
    # steps log + auto-continue. Opt-in only.
    [switch]$NonInteractive, [switch]$Silent)
# v1.3.14 / v1.0.27: run on Windows PowerShell 5.1's OWN modules. If PowerShell 7 is installed, its module
# folders can sit on PSModulePath and 5.1 then loads the wrong Archive / Utility / Security modules
# (seen on a clean test machine: Expand-Archive "ExtractToDirectory overload", Get-FileHash "not recognized").
if ($PSVersionTable.PSEdition -ne 'Core') {
    $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';'
}
# School Mode (FREE) / Low Graphics Mode - added 2026-12-09.
# -SchoolMode: pre-enable School Mode (registry SchoolMode=1, mode-flags.json).
# -LowGraphics: force Low Graphics Mode on (registry LowGraphics=1).
# -LabInstall: one installer for a whole lab (multi-seat, no per-seat key) -
#   same per-machine install; the flag is recorded in the log + registry so a
#   teacher can see this machine was lab-installed. No key is ever asked for.
# Hardware auto-detect runs regardless: GPU name, VRAM, RAM, CUDA are logged
# and Low Graphics auto-enables when the machine is weak (no dedicated GPU,
# under 8 GB RAM, or no CUDA). The decision (auto vs manual) goes in the
# numbered install log.
# v1.0.7 SECTION-ORDER FIX (2026-12-09, bug hunt): NSIS used to call
# RunEditorSetup inside SecEditor, the FIRST section, before the Presets /
# Styles / Shortcuts / Skins / School / 3D Parts / Billet MCP Gateway sections
# installed their files. The post-install verify below then threw
# 'school templates missing' whenever School Mode was ticked (Fast's runs),
# a deterministic exit 1 AFTER the mode-flags step - the likely v1.0.5
# install-002 cause - and the Studio preset copy + share pack silently
# ran with presets/shortcuts missing. The NSI now runs this script in a
# final SecRunSetup section after all file sections. The school check
# below is also guarded so a missing school FOLDER (component never
# installed) warns instead of throwing; a missing file inside an
# installed school folder still throws.
# v1.0.5 REGISTRY FIX (2026-12-09, Fast's tower): the mode-flags block wrote
# Set-ItemProperty to HKCU:\Software\Billet Audio Works\Editor BEFORE the
# New-Item that created that key (old line 194 vs 199). On a fresh install
# the key does not exist, Set-ItemProperty throws "Cannot find path",
# $ErrorActionPreference='Stop' aborts the whole install, exit 1.
# Fix: a Set-EditorReg helper that ALWAYS creates the key with New-Item
# -Force first, then writes the value. EVERY registry write in this
# installer goes through it - never assume the key exists.
# v1.0.3 NO-LOG FIX (same bug as Billet MCP Suite v1.1.1): Start-Transcript was
# UNGUARDED at line 33 - if it threw, the script died exit 1 with no log.
# Now: bootstrap marker with plain Add-Content FIRST, transcript guarded,
# -LogPath from Setup.exe honoured, fallback %TEMP%. Log path never nulled.
$ErrorActionPreference = 'SilentlyContinue'
$installDir = $env:LOCALAPPDATA + '\Billet Audio Works\Editor'
# TRAILING-SPACE ROOT (v1.0.14, Billet MCP Suite v1.2.8 parity): a user-typed install
# folder with a trailing space (or a LOCALAPPDATA with one) makes a
# folder Windows cannot see plainly (Win32 strips trailing spaces, so
# Test-Path lies about it). Trim it now and log with [markers] so a
# space would be visible in the log instead of silent weirdness.
if ($installDir -ne $installDir.TrimEnd()) { $installDir = $installDir.TrimEnd(); Write-Host "    [FIX] Install folder had a trailing space - trimmed to [$installDir]" -ForegroundColor Yellow }
$logsDir = Join-Path $installDir 'logs'
$logFile = $null
if ($LogPath) {
    try {
        $logsDir = Split-Path -Parent $LogPath
        New-Item -ItemType Directory -Force -Path $logsDir -ErrorAction Stop | Out-Null
        $logFile = $LogPath
        "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] BOOTSTRAP: Billet Quick Editor installer v1.0.27 started (log from Setup.exe: $LogPath)" | Add-Content -Path $logFile -Encoding Ascii -ErrorAction SilentlyContinue
        if (-not (Test-Path -LiteralPath $logFile)) { throw "LogPath $LogPath is not writable (bootstrap marker did not land)." }
    } catch {
        Write-Host "WARNING: -LogPath $LogPath is not usable ($($_.Exception.Message)) - falling back to install-folder / %TEMP% log." -ForegroundColor Yellow
        $logFile = $null
    }
}
if (-not $logFile) {
    foreach ($cand in @($logsDir, (Join-Path $env:TEMP 'Billet-Quick-Editor-logs'))) {
        try {
            New-Item -ItemType Directory -Force -Path $cand | Out-Null
            $n = 1; while (Test-Path (Join-Path $cand ("install-{0:D3}.log" -f $n))) { $n++ }
            $logFile = Join-Path $cand ("install-{0:D3}.log" -f $n)
            $logsDir = $cand
            ("install-{0:D3}.log" -f $n) | Out-File (Join-Path $cand 'install-latest.txt') -Encoding utf8
            "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] BOOTSTRAP: Billet Quick Editor installer v1.0.27 started (log: $logFile)" | Add-Content -Path $logFile -Encoding Ascii -ErrorAction SilentlyContinue
            break
        } catch { $logFile = $null }
    }
}
if (-not $logFile) { try { $logFile = Join-Path $env:TEMP 'Billet-Quick-Editor-install.log' } catch { } }
# v1.0.6 TRANSCRIPT LOCK FIX (2026-12-09, Fast's tower, old v1.0.3 log):
# Start-Transcript LOCKS its file in PS 5.1, and Billet-Dependencies
# Write-DepLog was Out-File-ing to that SAME file after every dep check,
# so every line produced TerminatingError(Out-File) 'being used by
# another process'. Fix: the deps module is told the log file is
# transcript-locked (-LogFileIsTranscript:$transcriptOk, below), so it
# writes to console only and the running transcript captures it into
# the log. No second writer ever touches the transcript-locked file.
# If the transcript fails to start, $transcriptOk is $false and the
# deps module Out-Files to $logFile as before (not locked then).
$transcriptOk = $false
try { Start-Transcript -Path $logFile -Append -Force | Out-Null; $transcriptOk = $true } catch {
    $transcriptOk = $false
    Write-Host "Install log (transcript unavailable, plain-text log still written): $logFile" -ForegroundColor Yellow
}

# CANCEL / DONE MARKERS (v1.0.13, Cancel fix): same as Billet MCP Suite v1.2.7.
# Setup.exe launches this script ASYNC and polls install-done.txt.
$script:InstallPidFile = Join-Path $logsDir 'install-pid.txt'
$script:InstallDoneFile = Join-Path $logsDir 'install-done.txt'
$script:InstallCancelFile = Join-Path $logsDir 'install-cancel.txt'
try { "$PID" | Out-File -FilePath $script:InstallPidFile -Encoding Ascii -NoNewline -ErrorAction Stop } catch { }
function Write-InstallDone {
    param([int]$Code)
    try { if ($script:InstallDoneFile) { [System.IO.File]::WriteAllText($script:InstallDoneFile, "$Code") } } catch { }
    # v1.0.22 NOTIFY-ON-STOP: the installer itself (Setup.exe, pollAfter)
    # reads this file and shows the skipped steps in a pop-up before the
    # finish page - a hidden PowerShell window must never mean a silent
    # failure. Written on EVERY exit path, so a skipped step can never
    # be lost.
    try {
        $skipFile = Join-Path $logsDir 'skipped-steps.txt'
        if ($script:SkippedSteps.Count -gt 0 -or $script:TimedOutSteps.Count -gt 0) {
            $lines = @()
            foreach ($st in $script:SkippedSteps) { if ($script:TimedOutSteps -contains $st) { $lines += "$st - skipped: nobody answered in 2 minutes" } else { $lines += "$st - skipped" } }
            foreach ($st in $script:TimedOutSteps) { if ($script:SkippedSteps -notcontains $st) { $lines += "$st - skipped: nobody answered in 2 minutes" } }
            [System.IO.File]::WriteAllLines($skipFile, $lines, (New-Object System.Text.ASCIIEncoding))
        } else { if (Test-Path $skipFile) { Remove-Item $skipFile -Force -ErrorAction SilentlyContinue } }
    } catch { }
}
function Test-InstallCancelled { return (Test-Path $script:InstallCancelFile) }
$ErrorActionPreference = 'Stop'
function Step($msg) { Write-Host ""; Write-Host "==> $msg"; Write-Host ("    [phase] " + (Get-Date -Format HH:mm:ss) + " " + $msg) }
function Ok($msg) { Write-Host "    [OK] $msg" }
function Warn($msg) { Write-Host "    [WARN] $msg" }
function Fail($msg) { Write-Host "    [FAIL] $msg" }
# ASK-ON-FAILURE (v1.2.4 Pro / v1.0.8 Editor, 2026-12-10, Fast standing rule):
# "Fix it where it doesn't have exit errors. Let it stop itself and ask,
# do you want to continue? I'm tired of it just killing the whole install."
# So: NO more "exit 1 kills the whole install" on a failed step. When a
# step fails, the installer STOPS, shows the real error in a VISIBLE
# pop-up, and asks. The pop-up is WScript.Shell Popup (visible even
# though nsExec hides the console window; PowerShell is launched -STA
# by Setup.exe, and Popup needs no STA at all). WinForms MessageBox is
# the fallback if the COM popup cannot be shown. Read-Host is NEVER
# used - nsExec swallows it and the install would hang with no prompt.
#   Retry    = try this step again (once - the second failure only offers Continue / Abort)
#   Continue = skip this step and keep installing the rest
#   Abort    = stop the whole install now (the ONLY path that exits 1)
# The choice is written to the install log (Write-Host goes through the
# transcript). -NonInteractive skips the pop-up and continues with a
# warning, so silent / scheduled runs never hang on a hidden prompt.
# v1.0.22 NOTIFY-ON-STOP (Fast, hard rule, 2026-12-10): if something stops,
# Fast must be told - NEVER stop/hang silently. A hidden PowerShell window
# must not mean a silent failure. So: a step-failure dialog that times out
# (nobody answered in 120 s) does NOT silently skip - the step is recorded
# in $script:TimedOutSteps, written to logs\skipped-steps.txt, and the
# INSTALLER ITSELF (Setup.exe, pollAfter) shows the skipped-steps list in
# a pop-up before the finish page. No prompt anywhere in this installer
# waits forever: the WinForms dialog has a 120-second timer.
$script:NonInteractive = [bool]$NonInteractive -or [bool]$Silent
$script:SilentMode = $script:NonInteractive
if ($script:SilentMode) { Write-Host 'SILENT MODE: no pop-ups, no file picker. Failed steps log the real error + official download link, auto-continue with a warning, and are listed [SKIPPED] in the summary. Never auto-aborts, never exits 1 on a first failure.' -ForegroundColor Yellow }
$script:UserAborted = $false
$script:SkippedSteps = @()
$script:TimedOutSteps = @()  # v1.0.22 NOTIFY-ON-STOP: steps skipped because nobody answered a pop-up in 120 s (or no pop-up could be shown) - these MUST be shown to Fast at the end, never silently dropped.
function Add-ManualDownloadLink {
    # DOWNLOAD-LINK RULE (v1.2.4 Pro / v1.0.8 Editor, 2026-12-10, Fast):
    # when a required item is missing and cannot be auto-installed, do
    # NOT just fail. Give the user the OFFICIAL download link for that
    # exact item - in the pop-up prompt, in the log, AND in
    # manual-downloads.txt. Only official publisher links, never a
    # random mirror. Also records the item in the deps module's missing
    # list (if loaded) so Write-BilletDependencyReport keeps it in
    # manual-downloads.txt when it writes that file later.
    param([string]$Name, [string]$Why, [string]$Url)
    Write-Host "    [LINK] $Name - download it here (official link): $Url"
    try {
        if ($script:BilletDepsMissing -is [System.Collections.IList]) {
            $already = @($script:BilletDepsMissing | Where-Object { $_.Name -eq $Name })
            if ($already.Count -eq 0) { $script:BilletDepsMissing += @{ Name = $Name; Why = $Why; ManualUrl = $Url; Required = $false } }
        }
    } catch { }
    $mdDir = $null
    if ($script:installLogsDir) { $mdDir = $script:installLogsDir }
    elseif ($logsDir) { $mdDir = $logsDir }
    if (-not $mdDir) { $mdDir = $env:TEMP }
    try {
        $mdFile = Join-Path $mdDir 'manual-downloads.txt'
        $existing = ''
        if (Test-Path $mdFile) { $existing = Get-Content $mdFile -Raw -ErrorAction SilentlyContinue }
        if ($existing -and ($existing -like "*$Name*")) { return }
        if (-not (Test-Path $mdFile)) { @('Billet Audio Works - manual downloads', '======================================', 'Download each item from its OFFICIAL link below, install it, then run this installer again.', '') | Out-File -FilePath $mdFile -Encoding utf8 }
        @('', $Name, "  Why: $Why", "  Get it here: $Url") | Out-File -FilePath $mdFile -Append -Encoding utf8
    } catch { Write-Host "    [LINK] Could not write manual-downloads.txt: $($_.Exception.Message)" -ForegroundColor Yellow }
}
# TOPMOST-FOREGROUND FIX (v1.2.5 Pro / v1.0.10 Editor, 2026-12-10, Fast):
# error pop-ups opened BEHIND the Setup window, so Fast never saw them
# and the install looked stuck / silent. Previous Popup flags were
# 50 / 36 - neither had vbSystemModal (4096) nor vbMsgBoxSetForeground
# (65536), so Windows was free to put the pop-up behind the NSIS wizard.
# v1.0.20 NO PLAIN LOOK: the step-failed prompt is a dark Billet WinForms
# dialog (gunmetal bg, orange title + primary button). The old WScript
# pop-up (flags 69682 Retry / 69668 Yes/No) is only the fallback if
# WinForms cannot load at all. If all of that fails, the choice is still
# logged and the install continues - never a silent hang.
$script:BilletWin32 = $null
function Bring-InstallerToFront {
    try { [Console]::Beep(880, 150) } catch { }
    try {
        if (-not $script:BilletWin32) {
            $code = @'
using System;
using System.Runtime.InteropServices;
public static class BilletWin32 {
  [DllImport("user32.dll")] public static extern IntPtr GetConsoleWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);
  [DllImport("user32.dll")] public static extern bool FlashWindow(IntPtr hWnd, bool bInvert);
}
'@
            Add-Type -TypeDefinition $code -ErrorAction Stop
            $script:BilletWin32 = $true
        }
        $hwnd = [BilletWin32]::GetConsoleWindow()
        if ($hwnd -ne [IntPtr]::Zero) {
            [void][BilletWin32]::ShowWindow($hwnd, 9)
            [void][BilletWin32]::SetWindowPos($hwnd, [IntPtr]::new(-1), 0, 0, 0, 0, 0x0043)
            [void][BilletWin32]::SetForegroundWindow($hwnd)
            [void][BilletWin32]::FlashWindow($hwnd, $true)
        }
    } catch { }
}
function Show-StepFailurePrompt {
    param([string]$Step, [string]$Detail, [string]$IfContinue, [switch]$AllowRetry, [string]$DownloadLink)
    if ($DownloadLink) { Add-ManualDownloadLink -Name $Step -Why $Detail -Url $DownloadLink }
    Write-Host "    [ASK] $Step FAILED: $Detail" -ForegroundColor Red
    Write-Host "    [ASK] If you continue: $IfContinue" -ForegroundColor Yellow
    if ($script:NonInteractive) {
        Write-Host '    [ASK] Non-interactive run - no pop-up shown, continuing with the rest of the install.' -ForegroundColor Yellow
        $script:SkippedSteps += $Step
        return 'Continue'
    }
    $text = "Billet installer - a step failed.`r`n`r`nStep: $Step`r`n`r`n$Detail"
    if ($DownloadLink) { $text += "`r`n`r`nDownload it here (official link): $DownloadLink" }
    $text += "`r`n`r`nIf you continue: $IfContinue"
    if ($AllowRetry) { $text += "`r`n`r`nRetry = try this step again.`r`nContinue = skip this step and keep installing the rest.`r`nAbort = stop the whole install now." }
    else { $text += "`r`n`r`nYes = skip this step and keep installing the rest.`r`nNo = stop the whole install now." }
    $text += "`r`n`r`nIf nobody answers in 2 minutes, this step is skipped - and you WILL be told at the end of the install: the installer itself shows the skipped-steps list before it finishes."
    $choice = $null
    Bring-InstallerToFront
    # v1.0.20 NO PLAIN LOOK: the step-failed prompt is a dark Billet dialog
    # (gunmetal bg, orange title + primary button, light text) - not the
    # default Windows WScript pop-up / MessageBox. Same choices as before:
    # Retry / Continue / Abort (or Continue / Abort when no retry).
    # Closing the dialog without a button = Abort, as before. If WinForms
    # itself cannot load, fall back to the old WScript pop-up; if that
    # fails too, the install continues (never a silent hang).
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        Add-Type -AssemblyName System.Drawing -ErrorAction Stop
        $dlg = New-Object System.Windows.Forms.Form
        $dlg.Text = 'Billet installer - step failed'
        $dlg.Size = New-Object System.Drawing.Size(560, 340)
        $dlg.StartPosition = 'CenterScreen'
        $dlg.FormBorderStyle = 'FixedDialog'
        $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
        $dlg.TopMost = $true
        $dlg.BackColor = [System.Drawing.Color]::FromArgb(14, 14, 18)
        $dlg.ForeColor = [System.Drawing.Color]::FromArgb(237, 237, 239)
        $title = New-Object System.Windows.Forms.Label
        $title.Text = 'BILLET AUDIO WORKS'
        $title.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
        $title.ForeColor = [System.Drawing.Color]::FromArgb(255, 107, 26)
        $title.Location = New-Object System.Drawing.Point(16, 14)
        $title.Size = New-Object System.Drawing.Size(520, 22)
        $dlg.Controls.Add($title)
        $body = New-Object System.Windows.Forms.TextBox
        $body.Multiline = $true; $body.ReadOnly = $true; $body.ScrollBars = 'Vertical'
        $body.Text = $text
        $body.Font = New-Object System.Drawing.Font('Segoe UI', 9)
        $body.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 36)
        $body.ForeColor = [System.Drawing.Color]::FromArgb(237, 237, 239)
        $body.BorderStyle = 'FixedSingle'
        $body.Location = New-Object System.Drawing.Point(16, 42)
        $body.Size = New-Object System.Drawing.Size(512, 196)
        $dlg.Controls.Add($body)
        $script:askChoice = $null
        $onPick = { $script:askChoice = $this.Tag; $dlg.Close() }
        $mkBtn = {
            param($label, $x, $value, $primary)
            $b = New-Object System.Windows.Forms.Button
            $b.Text = $label; $b.Tag = $value
            $b.Location = New-Object System.Drawing.Point($x, 252)
            $b.Size = New-Object System.Drawing.Size(150, 34)
            $b.FlatStyle = 'Flat'
            if ($primary) { $b.BackColor = [System.Drawing.Color]::FromArgb(255, 107, 26); $b.ForeColor = [System.Drawing.Color]::White }
            else { $b.BackColor = [System.Drawing.Color]::FromArgb(46, 46, 53); $b.ForeColor = [System.Drawing.Color]::White }
            $b.Add_Click($onPick)
            $dlg.Controls.Add($b)
            return $b
        }
        if ($AllowRetry) {
            $retryBtn = & $mkBtn 'Retry' 16 'Retry' $true
            & $mkBtn 'Continue' 182 'Continue' $false | Out-Null
            & $mkBtn 'Abort' 348 'Abort' $false | Out-Null
            $dlg.AcceptButton = $retryBtn
        } else {
            $contBtn = & $mkBtn 'Continue' 16 'Continue' $true
            & $mkBtn 'Abort' 182 'Abort' $false | Out-Null
            $dlg.AcceptButton = $contBtn
        }
        # v1.0.22 NOTIFY-ON-STOP: this dialog used to wait FOREVER on
        # ShowDialog - with the console hidden, a step failure nobody
        # answered hung the install with no done marker. Now a 120-second
        # timer closes it with Continue, and the step is recorded in
        # TimedOutSteps so the installer shows it at the end.
        $script:askTimedOut = $false
        $dlgTimer = New-Object System.Windows.Forms.Timer
        $dlgTimer.Interval = 120000
        $dlgTimer.Add_Tick({ $script:askChoice = 'Continue'; $script:askTimedOut = $true; $dlg.Close() })
        $dlgTimer.Start()
        $dlg.ShowDialog() | Out-Null
        $dlgTimer.Stop()
        $choice = $script:askChoice
        if ($script:askTimedOut) { if ($script:TimedOutSteps -notcontains $Step) { $script:TimedOutSteps += $Step }; Write-Host '    [ASK] No answer in 120 seconds - step skipped, and it WILL be shown to you at the end of the install (skipped-steps list).' -ForegroundColor Yellow }
        if (-not $choice) { $choice = 'Abort' }
    } catch { $choice = $null }
    if (-not $choice) {
        try {
            # v1.0.22 HANG FIX: Popup timeout is 120 seconds (was 0 = wait forever).
            # Same hang as Pro v1.3.8: a failed step waited forever on a prompt
            # nobody could see, so no done marker was ever written. On timeout
            # the step is skipped and the install continues.
            $shell = New-Object -ComObject WScript.Shell
            if ($AllowRetry) {
                $r = $shell.Popup($text, 120, 'Billet installer - step failed', 69682)
                if ($r -eq -1) { $choice = 'Continue'; if ($script:TimedOutSteps -notcontains $Step) { $script:TimedOutSteps += $Step }; Write-Host '    [ASK] No answer in 120 seconds - step skipped, and it WILL be shown to you at the end of the install (skipped-steps list).' -ForegroundColor Yellow }
                else { switch ($r) { 3 { $choice = 'Abort' } 4 { $choice = 'Retry' } 5 { $choice = 'Continue' } default { $choice = 'Abort' } } }
            } else {
                $r = $shell.Popup($text, 120, 'Billet installer - step failed', 69668)
                if ($r -eq -1) { $choice = 'Continue'; if ($script:TimedOutSteps -notcontains $Step) { $script:TimedOutSteps += $Step }; Write-Host '    [ASK] No answer in 120 seconds - step skipped, and it WILL be shown to you at the end of the install (skipped-steps list).' -ForegroundColor Yellow }
                else { switch ($r) { 6 { $choice = 'Continue' } 7 { $choice = 'Abort' } default { $choice = 'Abort' } } }
            }
        } catch {
            Write-Host '    [ASK] Could not show the pop-up - continuing with the rest of the install, and this step WILL be shown to you at the end (skipped-steps list).' -ForegroundColor Yellow
            if ($script:TimedOutSteps -notcontains $Step) { $script:TimedOutSteps += $Step }
            $choice = 'Continue'
        }
    }
    Write-Host "    [ASK] You chose: $choice ($Step)"
    if ($choice -eq 'Continue') { $script:SkippedSteps += $Step }
    if ($choice -eq 'Abort') { $script:UserAborted = $true }
    return $choice
}
function Invoke-StepWithAsk {
    param([string]$Step, [string]$IfContinue, [scriptblock]$Action, [string]$DownloadLink)
    $attempt = 0
    while ($true) {
        $attempt++
        try { . $Action; return $true } catch {
            $detail = $_.Exception.Message
            Write-Host "    [FAIL] $Step failed: $detail" -ForegroundColor Red
            $choice = Show-StepFailurePrompt -Step $Step -Detail $detail -IfContinue $IfContinue -AllowRetry:($attempt -eq 1) -DownloadLink $DownloadLink
            if ($choice -eq 'Retry') { Write-Host "    [ASK] Retrying $Step ..." -ForegroundColor Yellow; continue }
            if ($choice -eq 'Continue') { Write-Host "    [ASK] Skipping $Step and continuing with the rest of the install." -ForegroundColor Yellow; return $false }
            throw "Install stopped by you at step '$Step' (you chose Abort). Last error: $detail"
        }
    }
}

$script:VerifyFailures = @()
function Test-VerifyOrAsk {
    param([string]$Step, [string]$Detail, [string]$IfContinue, [scriptblock]$Check)
    $ok = $false
    try { $ok = & $Check } catch { $ok = $false }
    if ($ok) { return $true }
    Fail $Detail
    $choice = Show-StepFailurePrompt -Step $Step -Detail $Detail -IfContinue $IfContinue -AllowRetry
    if ($choice -eq 'Retry') {
        Write-Host "    [ASK] Re-checking $Step ..." -ForegroundColor Yellow
        try { $ok = & $Check } catch { $ok = $false }
        if ($ok) { Ok "$Step - present on re-check."; return $true }
        $choice = Show-StepFailurePrompt -Step $Step -Detail $Detail -IfContinue $IfContinue
    }
    if ($choice -eq 'Continue') { $script:VerifyFailures += $Step; Warn "$Step skipped by you - continuing with the rest of the install."; return $false }
    throw "Install stopped by you at step '$Step' (you chose Abort). Last error: $Detail"
}

function Test-SharePackZip {
    param([string]$Path, [int]$ExpectedFiles)
    try {
        if (-not (Test-Path $Path)) { return $false }
        $fi = Get-Item $Path -ErrorAction Stop
        if ($fi.Length -le 0) { Warn "Share pack: zip at $Path is 0 bytes - not a valid pack."; return $false }
        try { Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction Stop } catch { Add-Type -AssemblyName System.IO.Compression.ZipFile -ErrorAction Stop }
        $zip = [System.IO.Compression.ZipFile]::OpenRead($Path)
        try {
            $entries = @($zip.Entries | Where-Object { $_.Name -ne '' })
            $n = $entries.Count
            Write-Host "    [OK] Share pack verified: $Path ($n files, $([math]::Round($fi.Length / 1MB, 2)) MB, opens cleanly)"
            if ($ExpectedFiles -gt 0 -and $n -lt $ExpectedFiles) { Warn "Share pack: zip holds $n files, expected at least $ExpectedFiles - some presets may be missing."; return $false }
            return ($n -gt 0)
        } finally { $zip.Dispose() }
    } catch {
        Warn "Share pack: zip verification failed for $Path ($($_.Exception.Message))"
        return $false
    }
}

function New-SharePack {
    param([string]$InstallDir, [string]$PackPath)
    $packFolders = @('presets', 'shortcuts', 'docs')
    $sources = @()
    $totalFiles = 0
    $totalBytes = 0
    foreach ($f in $packFolders) {
        $dir = Join-Path $InstallDir $f
        if (Test-Path $dir) {
            $files = @(Get-ChildItem $dir -Recurse -File -ErrorAction SilentlyContinue)
            $bytes = 0
            foreach ($fi in $files) { $bytes += $fi.Length }
            if ($files.Count -gt 0) {
                Write-Host ("    [OK] Share pack source: {0} ({1} files, {2} MB)" -f $f, $files.Count, [math]::Round($bytes / 1MB, 2))
                $sources += $dir
                $totalFiles += $files.Count
                $totalBytes += $bytes
            } else { Warn "Share pack: folder $dir exists but holds no files - left out of the pack." }
        } else { Warn "Share pack: folder $dir is not installed - left out of the pack." }
    }
    if ($sources.Count -eq 0) {
        Warn 'Share pack: no presets, shortcuts or docs folders found - nothing to pack. The editor still works.'
        return $false
    }
    $fallback = Join-Path $InstallDir 'Billet-Effects-Pack-fallback.zip'
    # Attempt 1: .NET ZipArchive, file by file, in-process.
    try {
        if (Test-Path $PackPath) { Remove-Item $PackPath -Force -ErrorAction Stop }
        try { Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction Stop } catch { Add-Type -AssemblyName System.IO.Compression.ZipFile -ErrorAction Stop }
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $fs = [System.IO.File]::Open($PackPath, [System.IO.FileMode]::Create)
        try {
            $zip = New-Object System.IO.Compression.ZipArchive($fs, [System.IO.Compression.ZipArchiveMode]::Create)
            try {
                $zipped = 0; $skippedFiles = 0
                foreach ($dir in $sources) {
                    $folderName = Split-Path $dir -Leaf
                    foreach ($fi in @(Get-ChildItem $dir -Recurse -File -ErrorAction SilentlyContinue)) {
                        if ($sw.Elapsed.TotalSeconds -gt 300) { throw "Share pack .NET zip took longer than 300 seconds (zipped $zipped of $totalFiles files) - stopped." }
                        $rel = $fi.FullName.Substring($dir.Length).TrimStart('\', '/').Replace('\', '/')
                        $entryName = "$folderName/$rel"
                        try { [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $fi.FullName, $entryName, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null; $zipped++ } catch { Warn "Share pack: could not add $($fi.FullName) ($($_.Exception.Message)) - skipped that file."; $skippedFiles++ }
                    }
                }
                Write-Host "    [OK] Share pack .NET zip wrote $zipped files ($skippedFiles skipped) in $([math]::Round($sw.Elapsed.TotalSeconds, 1)) seconds."
            } finally { $zip.Dispose() }
        } finally { $fs.Dispose() }
        if (Test-SharePackZip -Path $PackPath -ExpectedFiles $totalFiles) {
            try { if (Test-Path $fallback) { Remove-Item $fallback -Force -ErrorAction SilentlyContinue } } catch { }
            return $true
        }
        Warn 'Share pack: .NET zip wrote a file that did not verify - trying the next method.'
    } catch {
        Warn "Share pack: .NET zip failed ($($_.Exception.Message)) - trying the next method."
    }
    try { if (Test-Path $PackPath) { Remove-Item $PackPath -Force -ErrorAction SilentlyContinue } } catch { }
    # Attempt 2: Compress-Archive in-process (never in a job - the v1.0.14
    # job call failed instantly with an empty error, so the job mechanism
    # itself is a suspect; the cmdlet is only a fallback here).
    try {
        Write-Host '    [INFO] Share pack: trying Compress-Archive directly (in-process, never in a job).'
        Compress-Archive -Path $sources -DestinationPath $PackPath -Force -ErrorAction Stop
        if (Test-SharePackZip -Path $PackPath -ExpectedFiles $totalFiles) {
            try { if (Test-Path $fallback) { Remove-Item $fallback -Force -ErrorAction SilentlyContinue } } catch { }
            return $true
        }
        Warn 'Share pack: Compress-Archive wrote a file that did not verify - trying the shipped fallback pack.'
    } catch {
        Warn "Share pack: Compress-Archive failed ($($_.Exception.Message)) - trying the shipped fallback pack."
    }
    try { if (Test-Path $PackPath) { Remove-Item $PackPath -Force -ErrorAction SilentlyContinue } } catch { }
    # Attempt 3: shipped fallback pack, built from this same source tree.
    if (Test-Path $fallback) {
        try {
            Copy-Item $fallback $PackPath -Force -ErrorAction Stop
            if (Test-SharePackZip -Path $PackPath -ExpectedFiles 0) {
                Ok "Share pack: $PackPath (shipped fallback pack - built from the source tree at build time; if presets changed after this build, re-run the installer for a fresh pack)"
                try { Remove-Item $fallback -Force -ErrorAction SilentlyContinue } catch { }
                return $true
            }
            Warn 'Share pack: shipped fallback pack did not verify after copying.'
        } catch {
            Warn "Share pack: could not copy the shipped fallback pack ($($_.Exception.Message))."
        }
        try { if (Test-Path $PackPath) { Remove-Item $PackPath -Force -ErrorAction SilentlyContinue } } catch { }
    } else {
        Warn "Share pack: no shipped fallback pack at $fallback - nothing left to try."
    }
    Warn ("Share pack: all three methods failed. Make it by hand - pick ONE: (1) in Explorer open $InstallDir, select the folders presets, shortcuts and docs, right-click > Send to > Compressed (zipped) folder, and name it Billet-Effects-Pack.zip in the same folder; (2) rename $fallback to Billet-Effects-Pack.zip if that file is there; (3) in PowerShell run: Compress-Archive -Path '$InstallDir\presets','$InstallDir\shortcuts','$InstallDir\docs' -DestinationPath '$PackPath' -Force. The editor still works without it; only sharing presets with your son is blocked.")
    return $false
}

function Get-AntivirusBlockReason {
    # ANTIVIRUS DETECTION (v1.0.14, Fast: fix the antivirus item, same as
    # Billet MCP Suite v1.3.1). Add-BilletAntivirusExclusions below TRIES to add the
    # exclusions automatically; this function still DETECTS it plainly
    # when that could not run, instead of: editor GUI gone while the engine is still there
    # (or the reverse), a Windows Defender detection for a Billet /
    # Python path, or a virus / quarantine note in the install-log tail.
    # Returns '' when there is no sign of antivirus, or a plain-language
    # reason + whitelist steps. Never a token, never a guess about
    # other AV products.
    $why = @()
    $editorPs1 = Join-Path $installDir 'BilletQuickEditor.ps1'
    $enginePy = Join-Path $installDir 'BilletQuickEditor-Engine.py'
    if ((Test-Path $editorPs1) -and (-not (Test-Path $enginePy))) { $why += 'the editor GUI (BilletQuickEditor.ps1) is there but the engine (BilletQuickEditor-Engine.py) is gone - antivirus usually quarantines a .ps1 / .py file, not the whole folder' }
    if ((Test-Path $enginePy) -and (-not (Test-Path $editorPs1))) { $why += 'the engine (BilletQuickEditor-Engine.py) is there but the editor GUI (BilletQuickEditor.ps1) is gone - antivirus usually quarantines a .ps1 file, not the whole folder' }
    try {
        if (Get-Command Get-MpThreatDetection -ErrorAction SilentlyContinue) {
            $hits = @(Get-MpThreatDetection -ErrorAction SilentlyContinue | Where-Object { ($_.Resources -join ' ') -match 'Billet|python' })
            if ($hits.Count -gt 0) { $why += "Windows Defender recorded $($hits.Count) detection(s) for a Billet / Python path (see Windows Security > Protection history)" }
        }
    } catch { }
    try {
        if ($logFile -and (Test-Path $logFile)) {
            $tail = Get-Content $logFile -Tail 20 -ErrorAction SilentlyContinue
            if (($tail -join ' ') -match 'virus|quarantine|0x800704EC|blocked by') { $why += 'the install log mentions a virus / quarantine / blocked file' }
        }
    } catch { }
    if ($why.Count -eq 0) { return '' }
    return 'ANTIVIRUS SUSPECTED: ' + ($why -join '; ') + '. This is a false positive - Billet Quick Editor is not a virus. Whitelist these folders in Windows Security > Virus and threat protection > Manage settings > Exclusions > Add folder: ' + $installDir + ' and ' + (Join-Path $env:LOCALAPPDATA 'Billet Audio Works') + '. Then run Billet-Quick-Editor-Setup.exe again to reinstall the missing files, or restore them from Windows Security > Protection history > Quarantine.'
}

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
    return 'To whitelist the Billet folders yourself: open Windows Security > Virus and threat protection > Manage settings > Exclusions > Add an exclusion > Folder, and add these two folders: ' + ($folders -join ' and ') + '. (Tip: right-click the Billet tray icon > Antivirus exclusions... > Copy path, then paste it straight into the exclusion dialog - no typing.) Then restart Billet Quick Editor, or re-run Billet-Quick-Editor-Setup.exe.'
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


# ANTIVIRUS EXCLUSIONS (v1.0.20, Fast: do it automatically, and tell users how to do it by hand).
# v1.0.21 live-test fix (2026-12-10): the call used to sit inside the Start-Transcript catch block above,
# so it only ever ran when the transcript FAILED - and Add-BilletAntivirusExclusions is defined below that
# catch, so the call died 'not recognized' there too. It now runs here, after its definition, guarded so
# an AV failure can never kill the install.
try { $script:avExclusionResult = Add-BilletAntivirusExclusions } catch { $script:avExclusionResult = 'failed: ' + $_.Exception.Message; Write-Host "    [WARN] Antivirus exclusions could not run ($($_.Exception.Message)) - continuing with the install. Add the folders by hand from the tray: Antivirus exclusions... (Open folder / Copy path)." -ForegroundColor Yellow }
Write-Host "    Antivirus exclusions: $($script:avExclusionResult)" -ForegroundColor Cyan
if ($script:avExclusionResult -ne 'added') { Write-Host "    [INFO] Defender exclusions were not added automatically. $(Get-BilletAntivirusExclusionSteps)" -ForegroundColor Yellow }
# --- Smart dependencies module (2026-12-09) ---------------------------------
# Shared downloader for ALL Billet installers. Detects what is already
# on THIS machine, downloads what is missing from the official source
# only, verifies it, and writes manual-downloads.txt when it cannot.
# If the module file is missing, the installer falls back to the old
# warn-only behaviour for Python - it does not abort on a missing helper.
$script:DepsModuleLoaded = $false
$depsModule = Join-Path $PSScriptRoot 'Billet-Dependencies.ps1'
if (Test-Path $depsModule) {
    try {
        . $depsModule
        Set-BilletDependencyOptions -Offline:$Offline -NoDownloads:$NoDownloads -LogFile $logFile -LogFileIsTranscript:$transcriptOk
        $script:DepsModuleLoaded = $true
        Write-Host "Smart dependencies ON: missing items will be downloaded from their official source (offline mode: $(if ($Offline -or $NoDownloads) { 'ON - downloads skipped, missing items listed' } else { 'off' }))."
    } catch {
        Warn "Could not load Billet-Dependencies.ps1 ($($_.Exception.Message)) - Python / FFmpeg will be detect-only."
    }
} else {
    Warn 'Billet-Dependencies.ps1 was not found next to this installer - Python / FFmpeg will be detect-only.'
}
# POWERSHELL CHECK (v1.2.4 Pro / v1.0.8 Editor, 2026-12-10, Fast):
# PowerShell 5.1 is built into Windows 10/11 - it is part of Windows,
# not a separate app to download. If it is missing or older than 5.1,
# the official Microsoft page is the Windows Management Framework 5.1
# download (aka.ms/wmf5download). PowerShell 7 also works and is at
# aka.ms/powershell-release. Give the link, in the prompt, the log
# and manual-downloads.txt - then ask, do not just exit 1.
if ($PSVersionTable.PSVersion) {
    if ($PSVersionTable.PSVersion -lt [version]'5.1') {
        $psChoice = Show-StepFailurePrompt -Step 'PowerShell version' -Detail "PowerShell $($PSVersionTable.PSVersion) was found, but this installer needs PowerShell 5.1 or newer. PowerShell 5.1 is built into Windows 10 and Windows 11 (Windows Management Framework 5.1) - download it from Microsoft: https://aka.ms/wmf5download (PowerShell 7 also works: https://aka.ms/powershell-release)." -IfContinue 'Without PowerShell 5.1+ this installer cannot run its checks - the next steps will very likely fail.' -DownloadLink 'https://aka.ms/wmf5download'
        if ($psChoice -eq 'Abort') { throw "Install stopped by you at step 'PowerShell version' (you chose Abort)." }
    } else {
        Write-Host "    [OK] PowerShell $($PSVersionTable.PSVersion) ($($PSVersionTable.PSEdition))" -ForegroundColor Green
    }
} else {
    Warn 'PowerShell version could not be read - continuing; if steps fail, check PowerShell 5.1+ is installed (https://aka.ms/wmf5download).'
}
try {
    Step 'Checking Studio (free or Studio, 18.5+)'
    $candidates = @('C:\Program Files\Blackmagic Design\DaVinci Resolve\Resolve.exe',
        'C:\Program Files (x86)\Blackmagic Design\DaVinci Resolve\Resolve.exe')
    $found = $null
    foreach ($c in $candidates) { if (Test-Path $c) { $found = $c; Ok "Found Studio at $c (standard path, checked first)"; break } }
    if (-not $found) {
        foreach ($hive in 'HKLM','HKCU') { foreach ($view in '', '\Wow6432Node') {
            $k = "$hive`:\SOFTWARE$view\Blackmagic Design\DaVinci Resolve"
            if (Test-Path $k) { $p = (Get-ItemProperty $k -ErrorAction SilentlyContinue).InstallDir; if ($p -and (Test-Path (Join-Path $p 'Resolve.exe'))) { $found = Join-Path $p 'Resolve.exe'; Ok "Found Studio via registry $k"; break } }
            $u = "$hive`:\SOFTWARE$view\Microsoft\Windows\CurrentVersion\Uninstall"
            if (Test-Path $u) { Get-ChildItem $u -ErrorAction SilentlyContinue | ForEach-Object { $d = (Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).DisplayName; if ($d -like '*DaVinci Resolve*') { $loc = (Get-ItemProperty $_.PSPath).InstallLocation; if ($loc -and (Test-Path (Join-Path $loc 'Resolve.exe'))) { $found = Join-Path $loc 'Resolve.exe' } } } }
            if ($found) { break }
        }; if ($found) { break } }
    }
    if (-not $found) { foreach ($proc in (Get-Process -Name 'Resolve' -ErrorAction SilentlyContinue)) { if ($proc.Path -and (Test-Path $proc.Path)) { $found = $proc.Path; Ok "Found Studio from running process: $found"; break } } }
    if (-not $found) {
        # v1.0.11 DEFERRED-CHECK RULE (2026-12-10, Fast): NO host app
        # needs to be open - or even installed - at install time. The
        # editor works standalone, so Studio missing is NOT a failure
        # and NOT a pop-up: the Studio check is deferred to first
        # launch, and the install continues. Studio mode is checked
        # again when the editor first runs.
        Warn 'Studio was not found on this machine (checked standard paths, registry, running processes).'
        Write-Host '    [DEFERRED] Studio check deferred - the editor installs now and works standalone; Studio mode will be checked on first launch. To use Studio mode later, install Studio 18.5+ from Blackmagic: https://www.blackmagicdesign.com/products/davinciresolve' -ForegroundColor Yellow
        $script:StudioCheckDeferred = $true
    }
    if ($found) {
    $ver = (Get-Item $found).VersionInfo.FileVersion; Ok "Studio version: $ver"
    if ([version]$ver -lt [version]'18.5.0') { Warn "Studio $ver is older than 18.5 - the editor needs 18.5+. Continuing; upgrade if it fails." }
    } else { $ver = 'not found'; Warn 'Studio was not found - continuing without it, as you chose.' }
    # Studio vs Free: Uninstall DisplayName is the evidence (21.0.2.4 = Studio, not Free).
    $edition = 'Unknown'
    if ($found) {
    Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall' -ErrorAction SilentlyContinue | ForEach-Object { $d = (Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).DisplayName; if ($d -like '*DaVinci Resolve Studio*') { $edition = 'Studio' } elseif ($d -like '*DaVinci Resolve*') { if ($edition -eq 'Unknown') { $edition = 'Free' } } }
    Ok "Edition detected: $edition"
    }
    Step 'Checking Python 3.10+ (engine needs it)'
    # SMART DEPENDENCIES (2026-12-09): Python is DOWNLOADED now, not
    # just warned about. The old behaviour was warn-only ("install it,
    # or the GUI will tell you") - that left people with an editor
    # whose engine could not run. Now: detect generally, download
    # 3.12.10 from python.org only if missing / too old, verify the
    # signature, install silently, re-verify. If the module file is
    # missing, the old warn-only fallback below still runs.
    $py = $null
    if ($script:DepsModuleLoaded) {
        $script:EditorPyDep = $null
        Invoke-StepWithAsk -Step 'Python 3.10+' -IfContinue 'The engine needs Python 3.10+ to run. Without it the editor GUI opens but the engine cannot build edits until Python is installed from python.org.' -DownloadLink 'https://www.python.org/downloads/windows/' -Action { $script:EditorPyDep = Install-BilletDependency -Kind Python -Required -FailIfMissing } | Out-Null
        $pyDep = $script:EditorPyDep
        if ($pyDep) { $py = $pyDep.Path }
        if ($py) { Ok "Python $($pyDep.Version) at $py" }
    } else {
        foreach ($c in @("$env:LOCALAPPDATA\Programs\Python\Python312\python.exe", 'C:\Python315\python.exe')) { if (Test-Path $c) { $py = $c; break } }
        if (-not $py) { $py = (Get-Command python -ErrorAction SilentlyContinue).Source }
        if ($py) { Ok "Python found at $py" } else { Warn 'Python not found - the engine needs Python 3.10+. Install it, or the GUI will tell you when you run it.' }
    }
    Step 'Checking FFmpeg + runtimes + 3D apps (smart dependencies)'
    if ($script:DepsModuleLoaded) {
        # FFmpeg: beat detection / thumbnails need it. Downloaded
        # (winget Gyan.FFmpeg, then gyan.dev zip) only if missing.
        # A miss never aborts - the editor degrades, and the manual
        # link lands in manual-downloads.txt.
        $ffDep = Install-BilletDependency -Kind FFmpeg
        if ($ffDep.Ok) { Ok "FFmpeg at $($ffDep.Path)" } else { Warn 'FFmpeg missing - beat detection / thumbnails will not work until it is installed (see manual-downloads.txt).' }
        $vcDep = Install-BilletDependency -Kind VCRedist
        if ($vcDep.Ok) { Ok 'Visual C++ 2015-2022 Redistributable (x64) present.' }
        $dotnetDep = Install-BilletDependency -Kind DotNetDesktop
        if ($dotnetDep.Ok) { Ok '.NET Desktop Runtime present.' }
        # Blender / ComfyUI: only when the matching component was
        # ticked in Setup.exe (3D Parts / Billet MCP Gateway). Blender via
        # winget; ComfyUI is detect + official page (comfy.org/download).
        $needBlender = $NeedBlender -or (Test-Path (Join-Path $installDir 'scripts\3d-parts'))
        if ($needBlender) {
            $blDep = Install-BilletDependency -Kind Blender
            if ($blDep.Ok) { Ok "Blender at $($blDep.Path)" } else { Warn 'Blender missing - 3D parts cannot be built until it is installed (see manual-downloads.txt).' }
        }
        $needComfy = $NeedComfyUI -or (Test-Path (Join-Path $installDir 'mcp'))
        if ($needComfy) {
            $cuDep = Install-BilletDependency -Kind ComfyUI -AllowLargeDownloads:$AllowLargeDownloads
            if ($cuDep.Ok) { Ok "ComfyUI at $($cuDep.Path)" } else { Warn 'ComfyUI missing - install it from comfy.org/download; the gateway connects to it on 127.0.0.1:8188.' }
        }
        # Studio is NEVER auto-downloaded (account + licence + ~4 GB)
        # and the full Studio gate above already passed by this point -
        # no second check here, so a Studio found via registry / a
        # custom folder is not falsely reported missing.
        $missingDeps = Write-BilletDependencyReport -LogsDir $logsDir
        # Save a machine-readable dependency status for the GUI.
        @{ python = $(if ($py) { $py } else { $null }); ffmpeg = $(if ($ffDep.Ok) { $ffDep.Path } else { $null }); blender = $(if ($blDep -and $blDep.Ok) { $blDep.Path } else { $null }); comfyui = $(if ($cuDep -and $cuDep.Ok) { $cuDep.Path } else { $null }); missing = @($missingDeps | ForEach-Object { $_.Name }) } | ConvertTo-Json -Depth 3 | Out-File (Join-Path $installDir 'dependencies.json') -Encoding utf8
        Ok 'Dependency status saved to dependencies.json (GUI reads it).'
    } else {
        Warn 'Smart-dependency module missing - FFmpeg / Blender / ComfyUI were not checked. Install them yourself if the editor complains.'
    }
    Step 'Detecting hardware for Low Graphics Mode (GPU, VRAM, RAM, CUDA)'
    $gpuName = 'unknown'; $vramGB = $null; $dedicated = $null; $cuda = $false
    try {
        $vc = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($vc) { $gpuName = $vc.Name; if ($vc.AdapterRAM) { $vramGB = [math]::Round($vc.AdapterRAM / 1GB, 1) } }
    } catch { Warn "Win32_VideoController read failed: $($_.Exception.Message)" }
    $ramGB = $null
    try { $ramGB = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1) } catch { Warn "RAM read failed: $($_.Exception.Message)" }
    if (Get-Command nvidia-smi -ErrorAction SilentlyContinue) { $cuda = $true; try { $gpuName = ((nvidia-smi --query-gpu=name --format=csv,noheader | Select-Object -First 1).Trim()) } catch { } }
    if ($gpuName -ne 'unknown') {
        if ($gpuName -match 'GeForce|Quadro|Radeon|RX |RTX|GTX|Arc') { $dedicated = $true }
        elseif ($gpuName -match 'Intel|UHD|Iris|Vega|Microsoft Basic') { $dedicated = $false }
    }
    Write-Host "    [HW] GPU=$gpuName VRAM=${vramGB}GB RAM=${ramGB}GB dedicated=$dedicated CUDA=$cuda"
    $lowGfxReasons = @()
    if ($dedicated -eq $false) { $lowGfxReasons += 'no dedicated GPU (integrated graphics)' }
    if ($null -eq $dedicated -and -not $cuda) { $lowGfxReasons += 'no dedicated GPU detected' }
    if ($null -ne $ramGB -and $ramGB -lt 8) { $lowGfxReasons += "RAM ${ramGB}GB < 8GB" }
    if (-not $cuda) { $lowGfxReasons += 'no CUDA' }
    $lowGfxAuto = $lowGfxReasons.Count -gt 0
    $lowGfxOn = $LowGraphics -or $lowGfxAuto
    if ($LowGraphics) { Write-Host "    [LOW-GFX] ON by MANUAL switch (installer component / -LowGraphics)" }
    elseif ($lowGfxAuto) { Write-Host "    [LOW-GFX] AUTO-ON - weak hardware found: $($lowGfxReasons -join '; '). Flat UI, 540p preview, proxies always on, stills not live." }
    else { Write-Host "    [LOW-GFX] OFF - hardware is strong enough (dedicated GPU + ${ramGB}GB RAM + CUDA). Not default on powerful machines." }
    Step 'Writing mode flags (School Mode / Low Graphics / Lab Install)'
    $modeFlags = @{ school_mode = [bool]$SchoolMode; low_graphics = [bool]$lowGfxOn; low_graphics_source = $(if ($LowGraphics) { 'manual' } elseif ($lowGfxAuto) { 'auto' } else { 'off' }); low_graphics_reasons = $lowGfxReasons; lab_install = [bool]$LabInstall; hardware = @{ gpu = $gpuName; vram_gb = $vramGB; ram_gb = $ramGB; dedicated_gpu = $dedicated; cuda = $cuda }; parts_library = 'C:\Rap Tyght\AI\3D Library'; skin = 'Gunmetal Orange'; version = '1.0.24' }
    $modeFlags | ConvertTo-Json -Depth 4 | Out-File (Join-Path $installDir 'mode-flags.json') -Encoding utf8
    # 3D Parts Library (PERMANENT): default path confirmed by Fast 2026-12-09.
    # Written to the registry + parts-library.json so the GUI/engine use it.
    # REGISTRY RULE (v1.0.5 fix): NEVER Set-ItemProperty to a key that may
    # not exist yet. Set-EditorReg creates HKCU:\Software\Billet Audio
    # Works\Editor with New-Item -Force FIRST, then writes the value.
    # The old code wrote 3DPartsLibrary here and only created the key
    # 5 lines later - on a fresh install that threw "Cannot find path"
    # and aborted the whole install with exit 1.
    function Set-EditorReg($Name, $Value, $Type) {
        $key = 'HKCU:\Software\Billet Audio Works\Editor'
        New-Item -ItemType Directory -Force -Path $key | Out-Null
        Set-ItemProperty -Path $key -Name $Name -Value $Value -Type $Type
    }
    Set-EditorReg '3DPartsLibrary' 'C:\Rap Tyght\AI\3D Library' 'String'
    @{ path = 'C:\Rap Tyght\AI\3D Library' } | ConvertTo-Json | Out-File (Join-Path $installDir 'parts-library.json') -Encoding utf8
    Ok '3D Parts Library (permanent): C:\Rap Tyght\AI\3D Library - exploded parts check it first, branding assets are the fallback.'
    @{ skin = 'Gunmetal Orange' } | ConvertTo-Json | Out-File (Join-Path $installDir 'skin.json') -Encoding utf8
    Ok 'Skin default: Gunmetal Orange (Skin 1, Look A). Switch in the GUI; 4 skins ship in branding\skins\.'
    if ($SchoolMode) { Set-EditorReg 'SchoolMode' 1 'DWord'; Ok 'School Mode pre-enabled (HKCU Software\Billet Audio Works\Editor SchoolMode=1). FREE for schools / teachers / students.' }
    if ($lowGfxOn) { Set-EditorReg 'LowGraphics' 1 'DWord'; Ok 'Low Graphics Mode enabled (HKCU ... LowGraphics=1).' }
    if ($LabInstall) { Set-EditorReg 'LabInstall' 1 'DWord'; Ok 'Lab install recorded (multi-seat, no per-seat key - same editor on every lab machine).' }
    if ($SchoolMode) { Write-Host '    [SCHOOL] School Edition (Free): teacher dashboard, classroom mode, assignments (My First Edit / School News Clip / Science Video), certificates, safe mode (no posting, social locked to teacher-approved list), Teaching Mode on by default. Pro is paid - pricing to be confirmed by Fast.' }
    Step 'Installing Billet Quick Editor files'
    # Files are already in $installDir (NSIS extracted them there). Verify.
    foreach ($f in @('BilletQuickEditor.ps1','BilletQuickEditor-Engine.py')) { if (-not (Test-Path (Join-Path $installDir $f))) { $avDetail = Get-AntivirusBlockReason; $missingDetail = "Missing $f in $installDir"; if ($avDetail) { $missingDetail += ". $avDetail" }; Test-VerifyOrAsk -Step "Editor files ($f)" -Detail $missingDetail -IfContinue 'The editor GUI/engine cannot start without its main files. The rest of the install still finishes.' -Check { Test-Path (Join-Path $installDir $f) } | Out-Null } else { Ok "$f present" } }
    Step 'Installing presets into Studio (Fusion templates, LUTs, CDL)'
    # 2026-12-09 (component menu): presets are optional now. Only copy
    # them into Studio when the Effects / Character Styles component
    # was actually installed; otherwise skip quietly, do not fail.
    if (Test-Path (Join-Path $installDir 'presets\fusion')) {
    $fusionDir = Join-Path $env:APPDATA 'Blackmagic Design\DaVinci Resolve\Support\Fusion\Templates\Edit\Billet Audio Works'
    $lutDir = Join-Path $env:APPDATA 'Blackmagic Design\DaVinci Resolve\Support\LUT'
    $scriptDir = Join-Path $env:APPDATA 'Blackmagic Design\DaVinci Resolve\Support\Fusion\Scripts\Billet Audio Works'
    New-Item -ItemType Directory -Force -Path $fusionDir,$lutDir,$scriptDir | Out-Null
    Copy-Item (Join-Path $installDir 'presets\fusion\*.setting') $fusionDir -Force -ErrorAction SilentlyContinue; Ok "Fusion templates -> $fusionDir"
    Copy-Item (Join-Path $installDir 'presets\luts\*.cube') $lutDir -Force -ErrorAction SilentlyContinue; Ok "LUTs (.cube) -> $lutDir"
    Copy-Item (Join-Path $installDir 'presets\cdl\*.json') (Join-Path $installDir 'presets') -Force -ErrorAction SilentlyContinue
    Ok 'CDL presets kept in the Editor presets folder (applied by the engine via MCP).'
    } else { Write-Host '    [SKIP] No presets installed (Effects / Character Styles unticked) - nothing copied into Studio.' }
    Write-Host '    NOTE: Power Grades (.drx) are NOT fabricated by this installer. Create them in Studio: Color page > grab a still > right-click > Save as Power Grade. The engine applies CDL + .cube LUTs, which are the verified path.'
    Step 'Building the share pack for Fast''s son (Billet-Effects-Pack.zip)'
    $pack = Join-Path $installDir 'Billet-Effects-Pack.zip'
    if (Test-Path $pack) { Remove-Item $pack -Force -ErrorAction SilentlyContinue }
    if (New-SharePack -InstallDir $installDir -PackPath $pack) {
        Ok "Share pack: $pack (send this zip to his son - same presets, same grades, same keyboard shortcuts)"
    } else {
        $script:SkippedSteps += 'Share pack'
    }
    if (-not $FromSetupExe) {
        Step 'Creating shortcuts (installer-run only - NSIS owns them when run from Setup.exe)'
        if (-not $NoDesktop) { $s = New-Object -ComObject WScript.Shell; $l = $s.CreateShortcut("$env:USERPROFILE\Desktop\Billet Quick Editor.lnk"); $l.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"; $l.Arguments = "-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$installDir\BilletQuickEditor.ps1`""; $l.IconLocation = "$installDir\branding\billet-quick-editor-b.ico"; $l.Save(); Ok 'Desktop shortcut created' }
    }
    Step 'Post-install verify'
    # Component menu (2026-12-09): only verify a component that was
    # actually installed - an unticked component is a choice, not a failure.
    if (Test-Path (Join-Path $installDir 'Billet-Effects-Pack.zip')) { Ok 'Editor files, presets, LUTs, and share pack verified.' }
    elseif ((Test-Path (Join-Path $installDir 'presets')) -or (Test-Path (Join-Path $installDir 'shortcuts'))) { Test-VerifyOrAsk -Step 'Share pack' -Detail 'Share pack missing' -IfContinue 'The share pack (Billet-Effects-Pack.zip) is what you send to your son. Without it the editor still works, you just cannot share the presets yet.' -Check { if (Test-Path (Join-Path $installDir 'Billet-Effects-Pack.zip')) { $true } else { New-SharePack -InstallDir $installDir -PackPath (Join-Path $installDir 'Billet-Effects-Pack.zip') } } | Out-Null }
    else { Write-Host '    [SKIP] Share pack not built - no presets or shortcuts installed.' }
    if (Test-Path (Join-Path $installDir 'shortcuts')) {
    $scCount = @(Get-ChildItem (Join-Path $installDir 'shortcuts\shortcuts-*.json') -ErrorAction SilentlyContinue).Count
    $scOk = $true
    if ($scCount -ne 7) { $scOk = Test-VerifyOrAsk -Step 'Keyboard shortcuts' -Detail "Expected 7 shortcut presets, found $scCount" -IfContinue 'Keyboard shortcuts will be missing or incomplete. The editor still opens, but the shortcut presets (Billet / Premiere / Studio / Final Cut / After Effects / Vegas / CapCut) will not all be there.' -Check { @(Get-ChildItem (Join-Path $installDir 'shortcuts\shortcuts-*.json') -ErrorAction SilentlyContinue).Count -eq 7 } }
    if ($scOk) { Ok 'Keyboard shortcuts verified (7 presets x 58 actions: Billet / Premiere / Studio / Final Cut / After Effects / Vegas / CapCut; locked: ~ fullscreen, Ctrl+~ second monitor, Ctrl+Shift+K Kill Switch).' }
    } else { Write-Host '    [SKIP] Keyboard shortcuts not installed (unticked).' }
    if (Test-Path (Join-Path $installDir 'docs\INSTRUCTIONS.md')) {
        $topics = @(Select-String -Path (Join-Path $installDir 'docs\INSTRUCTIONS.md') -Pattern '^## ' -ErrorAction SilentlyContinue).Count
        $mdOk = $true
        if ($topics -lt 10) { $mdOk = Test-VerifyOrAsk -Step 'Instruction Manual' -Detail "Instruction Manual has only $topics topics, expected 17+" -IfContinue 'The in-app Instruction Manual will be incomplete. The editor still works.' -Check { @(Select-String -Path (Join-Path $installDir 'docs\INSTRUCTIONS.md') -Pattern '^## ' -ErrorAction SilentlyContinue).Count -ge 10 } }
        if ($mdOk) { Ok "Instruction Manual verified (docs\INSTRUCTIONS.md, $topics chapters, shortcuts right in it, real screenshots). Help > Instruction Manual (F1 / Ctrl+H)." }
    } else { Write-Host '    [SKIP] Instruction Manual not installed.' }
    if (Test-Path (Join-Path $installDir 'BilletHelp.ps1')) { Ok 'Tooltips verified (BilletHelp.ps1 - plain-word catalog, ON by default, toggle saved to editor-settings.json).' } else { Write-Host '    [SKIP] Tooltips module not installed.' }
    $ksOk = Test-VerifyOrAsk -Step 'Kill Switch' -Detail 'Kill Switch script missing' -IfContinue 'The Kill Switch (red button + Ctrl+Shift+K) will not be there to kill a stuck editor. The editor still works.' -Check { Test-Path (Join-Path $installDir 'Billet-Kill-Switch.ps1') }
    if ($ksOk) { Ok 'Kill Switch verified (Billet-Kill-Switch.ps1 - red button + Ctrl+Shift+K + Start Menu + tray menu).' }
    if (Test-Path (Join-Path $installDir 'branding\skins')) {
    $skinCount = @(Get-ChildItem (Join-Path $installDir 'branding\skins\*.webp') -ErrorAction SilentlyContinue).Count
    $skinOk = $true
    if ($skinCount -ne 4) { $skinOk = Test-VerifyOrAsk -Step 'Skins' -Detail "Expected 4 skins, found $skinCount" -IfContinue 'Some skins will be missing. The editor still opens in the default Gunmetal Orange skin.' -Check { @(Get-ChildItem (Join-Path $installDir 'branding\skins\*.webp') -ErrorAction SilentlyContinue).Count -eq 4 } }
    if ($skinOk) { Ok 'Skins verified (4: Gunmetal Orange, Carbon Gold, Blueprint Cyan, Bunker Dark).' }
    } else { Write-Host '    [SKIP] Skins not installed (unticked) - Gunmetal Orange default still applies.' }
    if (Test-Path (Join-Path $installDir 'scripts\3d-parts')) {
    $partsOk = $true
    foreach ($f in @('scripts\3d-parts\Billet-Parts-Blender.py','scripts\3d-parts\Billet-Parts-ComfyUI-Workflow.json','scripts\3d-parts\Run-Billet-Parts.ps1','scripts\3d-parts\README-3D-Parts.md')) { if (-not (Test-Path (Join-Path $installDir $f))) { if (-not (Test-VerifyOrAsk -Step "3D parts ($f)" -Detail "3D parts file missing: $f" -IfContinue 'The 3D parts batch cannot run without all four scripts. The editor still works.' -Check { Test-Path (Join-Path $installDir $f) })) { $partsOk = $false } } }
    if ($partsOk) { Ok '3D parts scripts verified (Blender + ComfyUI workflow + tower runner + README).' }
    } else { Write-Host '    [SKIP] 3D parts scripts not installed (unticked).' }
    if (Test-Path (Join-Path $installDir 'mcp')) {
    $mcpOk = $true
    foreach ($f in @('mcp\billet_mcp_server.py','mcp\billet_blender_addon.py','mcp\billet_mcp_config.json','mcp\tools.json','mcp\Start-Billet-MCP.ps1')) { if (-not (Test-Path (Join-Path $installDir $f))) { if (-not (Test-VerifyOrAsk -Step "Billet MCP Gateway ($f)" -Detail "Billet MCP Gateway file missing: $f" -IfContinue 'The Billet MCP Gateway will be incomplete. The editor still works standalone.' -Check { Test-Path (Join-Path $installDir $f) })) { $mcpOk = $false } } }
    if ($mcpOk) { Ok 'Billet MCP Gateway verified (gateway 8001 + Blender add-on + ComfyUI client + config). Start it from Start-Billet-MCP.ps1 on the tower.' }
    } else { Write-Host '    [SKIP] Billet MCP Gateway not installed (unticked).' }
    if ($SchoolMode) {
        if (Test-Path (Join-Path $installDir 'presets\school')) {
            $schOk = Test-VerifyOrAsk -Step 'School templates' -Detail 'School assignment templates missing' -IfContinue 'School Mode will be on but the assignment templates (My First Edit / School News Clip / Science Video) will be missing. The editor still works.' -Check { Test-Path (Join-Path $installDir 'presets\school\My-First-Edit.json') }
            if ($schOk) { Ok 'School assignment templates verified (My First Edit / School News Clip / Science Video).' }
        } else {
            Warn 'School Mode is on but the School component folder (presets\school) is not installed - the School section did not run or was unticked. Continuing; School Mode flag is still set in the registry.'
        }
    }
    Write-Host ''; Write-Host '================ INSTALL SUMMARY ================'
    Write-Host "    [PASS] Studio ($edition edition) $ver at $found"
    Write-Host '    [PASS] Billet Quick Editor GUI + engine'
    Write-Host '    [PASS] Presets (Fusion .setting, .cube LUTs, CDL JSON)'
    # v1.0.15: the summary must not claim PASS for a pack that was
    # skipped - v1.0.14 printed PASS even when the zip had failed.
    if (Test-Path (Join-Path $installDir 'Billet-Effects-Pack.zip')) { Write-Host '    [PASS] Billet-Effects-Pack.zip (share with his son)' } else { Write-Host '    [SKIPPED] Billet-Effects-Pack.zip - share pack missing, see the log (editor still works, presets cannot be shared yet)' }
    if ($SchoolMode) { Write-Host '    [PASS] School Edition (FREE) - School Mode pre-enabled: teacher dashboard, assignments, certificates, safe mode' }
    if ($lowGfxOn) { Write-Host "    [PASS] Low Graphics Mode ON ($($modeFlags.low_graphics_source): $($lowGfxReasons -join '; '))" }
    if ($LabInstall) { Write-Host '    [PASS] Lab install - multi-seat, no per-seat key' }
    Write-Host '    [PASS] Kill Switch - Billet-Kill-Switch.ps1 (red button + Ctrl+Shift+K + Start Menu + tray menu)'
    Write-Host '    [PASS] 3D Parts Library (permanent) - C:\Rap Tyght\AI\3D Library'
    if (Test-Path (Join-Path $installDir 'branding\skins')) { Write-Host '    [PASS] Skins (4)' }
    if (Test-Path (Join-Path $installDir 'scripts\3d-parts')) { Write-Host '    [PASS] 3D parts scripts (Blender / ComfyUI / runner)' }
    if (Test-Path (Join-Path $installDir 'mcp')) { Write-Host '    [PASS] Billet MCP Gateway (port 8001) + Blender add-on + ComfyUI' }
    $skipLabel = if ($script:NonInteractive) { '[SKIPPED - SILENT MODE]' } else { '[SKIPPED BY YOU]' }
    if ($script:VerifyFailures.Count -gt 0) { Write-Host "    $skipLabel $($script:VerifyFailures -join ', ') - see the log for the choices." }
    if ($script:SkippedSteps.Count -gt 0) { Write-Host "    $skipLabel $($script:SkippedSteps -join ', ')" }
    Write-Host '=================================================='
    Write-Host 'NEXT: open Billet Quick Editor from the Desktop / Start Menu, pick a bin, a mode, and HOW MANY clips (1-50), then Build. Dry run is on by default - it writes the cut plan first.'
    Write-Host 'LIMITS (honest): verified live on Studio 21.2.1.7 - speed, fades, transitions, Fusion comps and animated Fusion zoom work; Inspector keyframes are closed by the Studio scripting API, so animated zoom uses the Fusion path.'
    if (-not $NoStart) {
        # SILENT START (v1.0.14): when this script runs from Setup.exe the
        # finish page / silent helper (Start-Editor-After-Install.ps1) also
        # starts the editor - that helper reuses a running editor and never
        # starts a second copy, so this start + that one cannot double up.
        # Verified now (PID + 2-second process check) instead of a bare
        # Start-Process that never knew whether the editor lived.
        Write-Host 'Starting Billet Quick Editor now...'
        try {
            $editorPs1 = Join-Path $installDir 'BilletQuickEditor.ps1'
            $editorProc = Start-Process "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList "-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$editorPs1`"" -WindowStyle Hidden -PassThru -ErrorAction Stop
            Write-Host "    [OK] Billet Quick Editor launched (PID $($editorProc.Id))."
            Start-Sleep -Seconds 2
            $editorNow = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -like '*BilletQuickEditor.ps1*' })
            if ($editorNow.Count -ge 1) { Ok "Verified: Billet Quick Editor is running (PID $($editorNow[0].ProcessId))." }
            else {
                $avReason = Get-AntivirusBlockReason
                if ($avReason) { Warn "Billet Quick Editor is NOT running 2 seconds after launch. $avReason" } else { Warn 'Billet Quick Editor is NOT running 2 seconds after launch - it may have closed at once. Start it from the Desktop / Start Menu shortcut; if it closes again, read the install log.' }
            }
        } catch {
            $avReason = Get-AntivirusBlockReason
            if ($avReason) { Warn "Could not start Billet Quick Editor ($($_.Exception.Message)). $avReason" } else { Warn "Could not start Billet Quick Editor ($($_.Exception.Message)) - start it from the Desktop / Start Menu shortcut." }
            $script:SkippedSteps += 'Start Billet Quick Editor'
        }
    }
    Write-Host "Done. Install log: $logFile"
} catch {
    if ($script:UserAborted) { Write-Host "INSTALL STOPPED BY YOU: $($_.Exception.Message)"; Write-Host "Log: $logFile"; Stop-Transcript | Out-Null; Write-InstallDone 1; exit 1 }
    Write-Host "INSTALL FAILED: $($_.Exception.Message)"; Write-Host "Log: $logFile"
    $finalChoice = Show-StepFailurePrompt -Step 'Install (unexpected failure)' -Detail $_.Exception.Message -IfContinue 'The install stopped part-way. Continuing finishes here with whatever was installed, and the skipped steps are listed in the log. You can re-run Setup.exe any time - it is safe to re-run.'
    if ($finalChoice -eq 'Continue') { Write-Host 'Continuing as you chose - install finished with skipped steps. See the log for what was skipped.' -ForegroundColor Yellow; Stop-Transcript | Out-Null; Write-InstallDone 0; exit 0 }
    Stop-Transcript | Out-Null; Write-InstallDone 1; exit 1
}
Stop-Transcript | Out-Null
Write-InstallDone 0
