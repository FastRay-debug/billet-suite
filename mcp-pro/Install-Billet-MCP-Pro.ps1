# Install-Billet-MCP-Pro.ps1
# One-click installer for Fast's Studio Billet MCP Suite bridge (tower).
# v1.3.11 VENV HEALTH + REPAIR (2026-12-11, Fast's tower, tray v1.0.18 screenshot): the bridge venv existed (server.py + venv\Scripts\python.exe both present) but its site-packages held ONLY pip - no mcp, no anyio, nothing - so server.py died at import (src/utils/mcp_stdio.py line 8: import anyio) with ModuleNotFoundError: No module named 'anyio', exit code 1, and the tray could only say "exited straight away (exit code 1)". ROOT CAUSE of "why port 8000 has so many issues": the "already installed" gate was file-existence only, so every re-install skipped setup and the bare venv was never repaired. FIX: Test-BridgeVenv (real import probe) + Repair-BridgeVenv (upstream install.py's own pip install: mcp[cli]>=1.30,<2 then -r requirements.txt); the skip gate now repairs a broken venv instead of skipping, post-setup verification requires the probe to pass before claiming success, the tray does the same check on start, and the Desktop starter self-heals. The <2 pin is load-bearing: SDK 2.x dropped mcp.server.fastmcp, which src/server.py imports.
# v1.3.7 WRITE-* ORDERING FIX + VERSION BUMP (2026-12-10, pitfall audit): Write-Step / Write-Ok / Write-Warn / Write-Bad were defined at line ~925 but called from line ~471 (Get-BridgePort, the Bridge Port block, the deps fallback) - the same top-down ordering bug as the v1.3.6 AV failure. Any invalid stored/requested port, or a missing Billet-Dependencies.ps1, died 'The term Write-Warn is not recognized' and the trap killed the whole install with exit 1. The four helpers (and $script:failures) moved up before the Bridge Port block. Full call/definition audit in this batch: every other called function is defined before its first top-level call (or dot-sourced from Billet-Dependencies.ps1 at line ~871 before use); AV functions stay moved (v1.3.6) with the call wrapped in try/catch so AV can never kill the install. NSI: gateway DetailPrint / description corrected to v0.6.4 (202 tools), File /r now excludes __pycache__.
# v1.3.5 BRIDGE PORT SETTING (2026-12-10, Fast: "why can't Billet MCP Suite just use a different port instead" + "yes port config setting on install and in tray but leave it on 8000 default") - the Billet MCP Suite bridge port is now CONFIGURABLE, default 8000. Installer: a Bridge Port page (after Directory, before InstFiles) with the port in a text box, prefilled from the existing install or 8000; /BridgePort=NNNN on the Setup.exe command line for silent installs. Tray: status window shows "Bridge port: NNN" and a Change Port button (stops the server, saves the new port, restarts it, token unchanged). Canonical store: registry HKCU\Software\Billet Audio Works\Billet Pro\BridgePort + bridge-port.txt in the install folder (registry wins, file is the fallback). Validation: 1024-65535 and NOT a reserved Billet port (8001 gateway, 8002 Remote Control, 8188 ComfyUI, 9877 Blender, 9878 Ableton, 4455 OBS, 31416 Pro Tools, 4718 LUNA engine, 8790 LUNA bridge, 38452 Photoshop, 80/443 system). A bad port warns plainly and keeps 8000 - never hangs, never aborts. Everything that connects (this installer, the tray, Start-After-Install, the gateway passthrough, the Desktop starter) reads the configured port. Existing installs keep 8000 unless the user changes it.
# v1.3.0 RENAMED INSTALLER + FINISH START BOXES (2026-12-10, Fast: rename to Billet MCP Suite Setup, tick box to start Remote Control, tick box to start the server, both ON by default) - installer is now Billet MCP Suite Setup v1.3.0. Billet MCP Suite stays the Studio bridge on port 8000. Finish boxes are handled by Start-After-Install.ps1, not by this script.
# v1.3.3 (2026-12-10): POLL-LOOP FALL-THROUGH was in the NSI, not here - but this script now writes install-done.txt BEFORE Stop-Transcript too (so the write is in the log) and verifies the marker landed.
# v1.3.2 (2026-12-10): SLOW SPACE-FOLDER MOVE + NSIS PREMATURE STOP + TRAY TEST CONNECTION.
# Fast's real v1.3.1 install-004.log ends at the Repair-BridgeSpaceFolder WARN and the
# Setup window popped "The Billet installer stopped (exit code )" while PowerShell was
# STILL RUNNING in the background moving files. Two faults, both fixed here:
#   1. The move was SLOW: Move-Item on a whole venv tree through the \\?\ path falls
#      back to a file-by-file copy in PS 5.1, with NO progress in the log, so it looked
#      stuck. Now the repair tries an instant same-volume rename of the whole folder
#      first, else moves per item with a progress line per item, per-item try/catch,
#      and a plain "this can take a few minutes" line - and if it still fails it
#      renames the space folder to .old-* so clean setup can run, instead of stopping.
#   2. NSIS reported "stopped" while PS was alive: the done/PID marker files were
#      written with NO trailing newline, and NSIS FileRead reads until a newline -
#      a file with no newline can read back as empty, so NSIS saw a blank exit code
#      and KillInstallerPowerShell could not read the PID to kill the tree. Marker
#      files (install-done.txt, install-pid.txt, install-latest.txt) are now written
#      WITH a trailing CRLF. NSIS (v1.3.2) also checks the recorded PID is actually
#      dead before it believes a done marker, and never prints a blank exit code.
#   3. Tray Test Connection button did nothing: its click handler (and Refresh /
#      Copy / Close) referenced status-form LOCAL variables ($lblTest etc.) that do
#      not survive into the .NET click event, so the click threw silently and the
#      label never changed. Handlers now use $script:statusControls. Test Connection
#      also does a real MCP initialize POST now, not just a TCP connect, with a
#      5-second timeout and the result + reason shown in the window, never silent.
# v1.3.1 (2026-12-10): SILENT START + ANTIVIRUS DETECTION + NEVER-STUCK RULE + STANDALONE REMOTE.
# TOP RULE (2026-12-10, Fast, voice call): this software must NEVER get stuck, die, or do anything weird.
# It should ALWAYS be able to continue, and just work. Every step gets a timeout, logs the real reason,
# and continues with the rest - never hang forever, never exit 1 on a first failure, never grey out Cancel,
# never die silently, never pretend success. Every service that dies gets a watchdog / restart attempt +
# a clear tray status + log. If something fails, say why plainly and keep going / offer a way forward.
# Silent /S now starts Remote Control + server too (NSI StartAfterInstallSilent, same ON defaults, /NoStart to skip).
# Antivirus: Add-BilletAntivirusExclusions below TRIES to add both Billet folders as Defender exclusions
# automatically (admin + Defender on). Get-AntivirusBlockReason below still DETECTS it plainly when that
# could not run (venv Python gone,
# Defender detection, virus note in the error log) and the tray-verify warning shows the reason + whitelist steps.
# No internet / ComfyUI in-app port: plain warning + manual fix as before, never pretended to work.
# Remote Control is standalone-optional now (own NSI group, own token if the gateway is not there).
# v1.2.9 BILLET MCP PRO REMOTE CONTROL (2026-12-10, Fast: "that's
# supposed to be called Billet MCP Suite" + "you can make
# [it so you can see my screen live]"): new tickable component Billet
# MCP Pro Remote Control (port 8002, Tailscale only, same fixed token
# as the Billet MCP Gateway). Click agent + live screen (near-live
# stills, 1-5 fps, not true video). Off by default - installing it does
# NOT start it; Fast turns it on from the tray / Start Menu when he
# wants Muse testing. Naming: Billet MCP Suite stays the Studio bridge on
# port 8000; the gateway is now Billet MCP Gateway (8001), Remote Control
# stays Billet MCP Suite Remote Control (8002). Nothing else in this script
# changed for v1.2.9 except the version string below.
# v1.2.8 BLANK-EXIT-CODE + TRAILING-SPACE ROOT (2026-12-10, Fast's real
# v1.2.7 install-003.log): TWO bugs fired at once. (1) Bridge setup printed
# 'Setup complete!' but the installer threw 'exited with code .' - the exit
# code was BLANK (Start-Process -PassThru with redirected output leaves
# ExitCode unset in PS 5.1) and the throw used the last 10 output lines,
# which were only npm warn cleanup EPERM warnings. Now files + a success
# marker IS success, whatever the exit code says, and failure reasons use
# real error lines, never warning tails. (2) The install root was passed
# with an UNQUOTED cmd set: set VAR=value && npx ... - cmd puts the space
# before && into the value, so setup installed into 'davinci-resolve-mcp '
# (trailing space) and the normal path stayed empty. Now the set is quoted,
# the root is trimmed and logged with visible [markers], and a trailing-
# space folder left by v1.2.7 is found (via the \\?\ prefix, which stops
# Win32 stripping the space) and its files moved to the correct folder.
# v1.2.7 CANCEL-STAYS-ENABLED + BRIDGE TIMEOUT (2026-12-10, Fast: "fix that
# too" - Cancel was greyed out while Setup was stuck on bridge setup).
# Setup.exe now launches this script ASYNC and polls for install-done.txt,
# so Cancel stays clickable; this script writes install-pid.txt at start
# (so Setup can taskkill the whole tree on Cancel) and install-done.txt
# (exit code, no newline) at the very end, plus a trap that writes done=1
# on any uncaught terminating error (this script has no top-level
# try/catch). Invoke-BridgeSetupAttempt no longer Start-Process -Wait
# with no timeout: npx setup is polled every 5 seconds, killed after
# 10 minutes absolute or 5 minutes with no output growth, and then the
# normal Retry / Continue / Abort pop-up asks what to do - it never
# hangs forever. It also checks install-cancel.txt on every poll, so a
# Cancel during bridge setup stops npx at once.
# v1.2.6 SILENT MODE (2026-12-10, Fast: "build that and you can use it to
# test and control things after that?"): Setup.exe /S runs with no pages
# and no pop-ups; NSIS passes -NonInteractive -Silent to this script, so
# every failed step logs the real error + official link, auto-continues
# with a warning, and is listed [SKIPPED] in the summary. Never
# auto-aborts, never exits 1 on a first failure. Run-Billet-Silent-
# Install.ps1 (shipped in the installer) runs Setup.exe /S and writes
# silent-result.json (exit code + log path + skipped steps) for Muse.
#
# What it does:
#   1. Finds Studio (free or Studio edition, 18.5+) generally - running
#      process, standard folders on all drives, registry (both views),
#      shortcuts, PATH, custom folders - and lets the user pick
#      Resolve.exe by hand if it is still not found. Will NOT download
#      Studio. If the bridge is already installed, it continues even
#      when Resolve.exe's folder cannot be found.
#   2. Checks Python 3.10+; if missing, downloads Python 3.12.10 from python.org
#      and installs it for the current user.
#   3. Checks Node.js 20.9+; if missing, downloads Node 26 LTS MSI from nodejs.org
#      and installs it.
#   4. Sets ExecutionPolicy RemoteSigned for the current user if needed.
#   5. If the MCP bridge is already installed (server.py + venv exist AND the
#      venv passes the import probe in Test-BridgeVenv), it SKIPS setup
#      completely. If the files exist but the venv cannot import its
#      packages (v1.3.11: the bare-venv trap that broke Fast's tower -
#      site-packages held only pip, server.py died with ModuleNotFoundError:
#      No module named 'anyio'), it REPAIRS the venv with pip instead of
#      skipping. Otherwise it runs: npx -y davinci-resolve-mcp setup --clients manual
#      Studio does NOT need to be open to install (v1.2.6 deferred-check rule):
#      the Studio connection check is deferred to first tray start instead.
#      Studio does NOT need to be open to install (v1.2.6 deferred-check rule):
#      the Studio connection check is deferred to first tray start instead.
#      Studio does NOT need to be open to install (v1.2.6 deferred-check rule):
#      the Studio connection check is deferred to first tray start instead.
#   5b. Fixed token (unless -NoFixedToken): generates ONE strong random
#      token and saves it to %LOCALAPPDATA%\davinci-resolve-mcp\.mcp-token
#      with user-only permissions. If the file already exists it is reused -
#      never regenerated on re-install. The server then uses this fixed
#      token (DAVINCI_MCP_TOKEN) instead of a new random one each start, so
#      Muse connects automatically after Fast sends the token once.
#      No token value is ever printed or logged by this installer.
#   6. Runs the doctor check and prints a pass/fail summary.
#   7. Creates Desktop\Start-Billet-MCP-Pro.bat (the one-click server starter).
#   8. Installs the tray app (Billet-MCP-Pro-Tray.ps1): copies it into the bridge
#      folder, creates Desktop + Start Menu shortcuts, and adds it to Startup
#      (unless -NoStartup is given). Stops any old black-window server on
#      port 8000 first so the port is free.
#   9. Starts the tray app, which starts the server in the background with
#      no console window (unless -NoStart is given).
#
# Safe to run twice. It never contains or prints a bearer token (tokens are
# per-session and are printed by the server window when it starts).
# HOW TO RUN IT: double-click Billet-MCP-Suite-Setup.exe. Do NOT run this .ps1
# directly and do NOT double-click Install-Billet-MCP-Pro.bat as "the
# installer" - that is how Fast got a black window that flashed and
# vanished with no error. Setup.exe runs this script, checks its exit
# code, and shows a visible error with the log path if it fails.

param(
    [switch]$NoStart,
    [switch]$NoStartup,
    [switch]$NoFixedToken,
    [switch]$NoTray,
    # Set by Setup.exe: NSIS owns the shortcuts (Desktop / Start Menu /
    # Startup), so the .ps1 must NOT create a second set pointing at a
    # different folder. Standalone .ps1 runs still create them.
    [switch]$FromSetupExe,
    # SMART DEPENDENCIES (2026-12-09, Fast: "the installer needs to be
    # smart enough to go download whatever you need to make it work, for
    # whoever system is dealing with"): -Offline / -NoDownloads skip
    # all downloads and record what is missing instead; -NeedBlender /
    # -NeedComfyUI / -NeedOBS / -NeedSpotify download those only when
    # the matching component was ticked in Setup.exe; -AllowLargeDownloads
    # lets ComfyUI's ~2 GB portable build download (7-Zip required).
    [switch]$Offline,
    [switch]$NoDownloads,
    [switch]$NeedBlender,
    [switch]$NeedComfyUI,
    [switch]$NeedOBS,
    [switch]$NeedSpotify,
    [switch]$AllowLargeDownloads,
    # v1.1.2: Setup.exe passes the numbered log file it already created
    # (NSIS pre-launch log). PS must write to THAT file, never pick a
    # different one, so a log exists even if PS dies before transcript.
    [string]$LogPath,
    # v1.3.5 BRIDGE PORT: -BridgePort NNN from Setup.exe (the Bridge Port
    # page, or /BridgePort=NNNN for silent installs). 0 = not given on the
    # command line: use the stored port (registry, then bridge-port.txt),
    # else the default 8000. An invalid / reserved value is warned about
    # and 8000 is kept - never an abort, never a hang.
    [int]$BridgePort = 0,
    # v1.2.4 ASK-ON-FAILURE: silent / scheduled runs skip the pop-up and continue.
    [switch]$NonInteractive,
    # SILENT MODE (v1.2.6, Fast): -Silent is an alias for -NonInteractive.
    # Setup.exe /S passes both. No pop-ups, no MessageBox, no file
    # picker; every failed step logs the real error + official link,
    # auto-continues with a warning, and is listed [SKIPPED] in the
    # summary. Opt-in only - a normal double-click install still asks.
    [switch]$Silent
)
# v1.3.14 / v1.0.27: run on Windows PowerShell 5.1's OWN modules. If PowerShell 7 is installed, its module
# folders can sit on PSModulePath and 5.1 then loads the wrong Archive / Utility / Security modules
# (seen on a clean test machine: Expand-Archive "ExtractToDirectory overload", Get-FileHash "not recognized").
if ($PSVersionTable.PSEdition -ne 'Core') {
    $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';'
}

# Installer version - must match Billet-MCP-Pro-Setup.nsi (1.3.7) and the
# tray status window, so Fast can tell the new build from the old one.
$script:InstallerVersion = '1.3.14'

# --- Bridge port (v1.3.5, Fast: port config setting, default 8000) --------
$script:BridgePortDefault = 8000
$script:BridgePortRegPath = 'HKCU:\Software\Billet Audio Works\Billet Pro'
$script:BridgePortReserved = @{
    8001 = 'Billet MCP Gateway'; 8002 = 'Billet MCP Suite Remote Control'
    8188 = 'ComfyUI'; 9877 = 'Blender add-on'; 9878 = 'Ableton Remote Script'
    4455 = 'OBS websocket'; 31416 = 'Pro Tools PTSL'; 4718 = 'LUNA engine'
    8790 = 'Billet LUNA bridge'; 38452 = 'Photoshop UXP bridge'
    80 = 'HTTP (system)'; 443 = 'HTTPS (system)'
}
function Get-BridgePortReason {
    # '' = this port is fine. Otherwise a plain-words reason why not.
    param([int]$Port)
    if ($Port -lt 1024 -or $Port -gt 65535) { return "port $Port is out of range - pick 1024 to 65535 (default 8000)." }
    if ($script:BridgePortReserved.ContainsKey($Port)) { return "port $Port is already used by $($script:BridgePortReserved[$Port]) - pick another port, or keep the default 8000." }
    return ''
}
function Get-BridgePortFile {
    $dir = $null
    if ($env:LOCALAPPDATA) { $dir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro' }
    if ($dir) { return (Join-Path $dir 'bridge-port.txt') }
    return $null
}
function Get-BridgePort {
    # Stored port first (registry wins, bridge-port.txt is the fallback),
    # else the default 8000. A stored value that is invalid / reserved
    # is ignored with a warning, never trusted blindly.
    param([int]$Requested = 0)
    if ($Requested -ne 0) {
        $reason = Get-BridgePortReason -Port $Requested
        if ($reason) { Write-Warn "Bridge port $Requested ignored: $reason Keeping the default 8000."; return $script:BridgePortDefault }
        return $Requested
    }
    try {
        $v = (Get-ItemProperty -Path $script:BridgePortRegPath -Name 'BridgePort' -ErrorAction SilentlyContinue).BridgePort
        if ($v -and ("$v" -match '^\d+$')) {
            $p = [int]"$v"
            if (-not (Get-BridgePortReason -Port $p)) { return $p }
            Write-Warn "Stored bridge port $p in the registry is invalid or reserved - ignoring it and using the default 8000."
        }
    } catch { }
    $f = Get-BridgePortFile
    if ($f -and (Test-Path $f)) {
        $raw = (Get-Content -Path $f -Raw -ErrorAction SilentlyContinue)
        if ($raw) {
            $raw = $raw.Trim()
            if ($raw -match '^\d+$') {
                $p = [int]$raw
                if (-not (Get-BridgePortReason -Port $p)) { return $p }
                Write-Warn "Stored bridge port $p in bridge-port.txt is invalid or reserved - ignoring it and using the default 8000."
            }
        }
    }
    return $script:BridgePortDefault
}
function Sync-GatewayBridgePort {
    # The gateway reads the configured port at runtime from
    # bridge-port.txt (billet_mcp_server.py get_bridge_port), but the
    # shipped config file should say the same thing for anything that
    # reads it directly. Update studio.port in the installed config
    # copies only when the studio block is found; never rewrite the
    # whole file (it has comments / ordering that JSON round-tripping
    # would destroy). A miss is logged, never an error.
    param([int]$Port)
    foreach ($cfg in @((Join-Path $PSScriptRoot 'mcp\billet_mcp_config.json'), (Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP\billet_mcp_config.json'))) {
        if (-not $cfg -or -not (Test-Path $cfg)) { continue }
        try {
            $text = Get-Content -Path $cfg -Raw -Encoding UTF8 -ErrorAction Stop
            $m = [regex]::Match($text, '"studio"\s*:\s*\{[^}]*?"port"\s*:\s*\d+', [System.Text.RegularExpressions.RegexOptions]::Singleline)
            if ($m.Success) {
                $portMatch = [regex]::Match($m.Value, '"port"\s*:\s*\d+')
                $fixed = $m.Value.Substring(0, $portMatch.Index) + '"port": ' + $Port + $m.Value.Substring($portMatch.Index + $portMatch.Length)
                $text = $text.Substring(0, $m.Index) + $fixed + $text.Substring($m.Index + $m.Length)
                Set-Content -Path $cfg -Value $text -Encoding UTF8 -ErrorAction Stop
                Write-Host "    [OK] Gateway config studio.port set to $Port in $cfg" -ForegroundColor Green
            } else {
                Write-Host "    [INFO] Gateway config $cfg has no studio.port to update (the gateway reads bridge-port.txt at runtime instead)." -ForegroundColor DarkGray
            }
        } catch { Write-Warn "Could not update the gateway config studio.port in $cfg ($($_.Exception.Message)) - the gateway reads bridge-port.txt at runtime, so it still uses port $Port." }
    }
}
function Set-BridgePort {
    # Save the port: registry (canonical) + bridge-port.txt in the
    # install folder and next to this script (fallback for NSIS / the
    # tray / the gateway), then sync the gateway config. Token is
    # untouched - changing the port never changes the token.
    param([int]$Port)
    try { New-Item -Path $script:BridgePortRegPath -Force -ErrorAction SilentlyContinue | Out-Null; Set-ItemProperty -Path $script:BridgePortRegPath -Name 'BridgePort' -Value "$Port" -ErrorAction Stop } catch { Write-Warn "Could not save the bridge port $Port to the registry ($($_.Exception.Message)) - bridge-port.txt is still written." }
    foreach ($f in @((Get-BridgePortFile), (Join-Path $PSScriptRoot 'bridge-port.txt'))) {
        if (-not $f) { continue }
        try { New-Item -ItemType Directory -Force -Path (Split-Path $f -Parent) -ErrorAction SilentlyContinue | Out-Null; Set-Content -Path $f -Value "$Port" -Encoding Ascii -ErrorAction Stop } catch { Write-Warn "Could not write the bridge port to $f ($($_.Exception.Message))." }
    }
    Sync-GatewayBridgePort -Port $Port
    return $true
}

# --- Install log: BOOTSTRAP FIRST, transcript second (v1.1.2) -------------
# Root cause of the 2026-12-09 v1.1.1 failure (exit code 1, NO log anywhere):
# the ONLY log was PowerShell Start-Transcript, started inside this script.
# If PS never started, or died before / during transcript setup, there was
# literally no record anywhere. Fix, in two layers:
#   1. NSIS writes a pre-launch log itself BEFORE launching PS, and passes
#      its exact path here as -LogPath. PS writes to THAT file.
#   2. PS writes a plain-text BOOTSTRAP marker with Add-Content FIRST,
#      before Start-Transcript, with $ErrorActionPreference = SilentlyContinue
#      during bootstrap. A transcript failure must NEVER discard the log
#      path (the old catch set $script:installLog = $null) and must NEVER
#      kill the script. Fallback order: -LogPath, then <install>\logs,
#      then %TEMP%\Billet-MCP-Pro-logs, then %TEMP%\Billet-MCP-Pro-install.log.
# Numbered logs: install-001.log, install-002.log, ... never overwritten.
$ErrorActionPreference = 'SilentlyContinue'
$script:installLog = $null
$script:installLogNumber = 0
$script:installLogsDir = $null
$script:installLogName = $null
$script:transcriptOk = $false
function Write-BootstrapMarker {
    param([string]$Text)
    try {
        if ($script:installLog) {
            "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Text" | Add-Content -Path $script:installLog -Encoding Ascii -ErrorAction SilentlyContinue
        }
    } catch { }
}
function Get-NextInstallLog {
    param([string]$LogsDir)
    try { New-Item -ItemType Directory -Force -Path $LogsDir | Out-Null } catch { return $null }
    $maxNum = 0
    try {
        foreach ($f in (Get-ChildItem -Path $LogsDir -Filter 'install-*.log' -ErrorAction SilentlyContinue)) {
            if ($f.Name -match '^install-(\d+)\.log$') {
                $n = [int]$Matches[1]
                if ($n -gt $maxNum) { $maxNum = $n }
            }
        }
    } catch { }
    $nextNum = $maxNum + 1
    if ($nextNum -lt 1) { $nextNum = 1 }
    $logName = ('install-{0:D3}.log' -f $nextNum)
    $pruned = 0
    try {
        $old = @(Get-ChildItem -Path $LogsDir -Filter 'install-*.log' -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match '^install-(\d+)\.log$' } |
            Sort-Object { [int]($_.Name -replace '^install-(\d+)\.log$', '$1') } -Descending)
        if ($old.Count -gt 19) {
            foreach ($f in $old[19..($old.Count - 1)]) {
                try { Remove-Item -Path $f.FullName -Force -ErrorAction Stop; $pruned++ } catch { }
            }
        }
    } catch { }
    return @{ Number = $nextNum; Name = $logName; Path = (Join-Path $LogsDir $logName); Pruned = $pruned; LogsDir = $LogsDir }
}
# Layer 1: -LogPath from Setup.exe (NSIS already created this file and
# wrote install-latest.txt pointing at it). Use it verbatim.
if ($LogPath) {
    try {
        $parent = Split-Path -Parent $LogPath
        if ($parent) { New-Item -ItemType Directory -Force -Path $parent -ErrorAction Stop | Out-Null }
        $script:installLog = $LogPath
        $script:installLogsDir = $parent
        $script:installLogName = Split-Path -Leaf $LogPath
        if ($script:installLogName -match '^install-(\d+)\.log$') { $script:installLogNumber = [int]$Matches[1] }
        Write-BootstrapMarker "BOOTSTRAP: Billet MCP Suite Setup v$script:InstallerVersion started (log from Setup.exe: $LogPath)"
        # VERIFY the marker actually landed: Add-Content fails SILENTLY
        # (ErrorAction SilentlyContinue), so an unwritable -LogPath would
        # otherwise persist as a dead path and leave NO log anywhere -
        # exactly the v1.1.1 failure. If the file does not exist, fall
        # through to Layer 2 / %TEMP% instead.
        if (-not (Test-Path -LiteralPath $script:installLog)) { throw "LogPath $LogPath is not writable (bootstrap marker did not land)." }
    } catch {
        Write-Host "WARNING: -LogPath $LogPath is not usable ($($_.Exception.Message)) - falling back to install-folder / %TEMP% log." -ForegroundColor Yellow
        $script:installLog = $null; $script:installLogsDir = $null; $script:installLogName = $null
    }
}
# Layer 2: pick our own numbered log (install folder, then %TEMP%).
if (-not $script:installLog) {
    $script:installLogInfo = $null
    foreach ($candidateLogsDir in @((Join-Path $PSScriptRoot 'logs'), (Join-Path $env:TEMP 'Billet-MCP-Pro-logs'))) {
        if (-not $candidateLogsDir) { continue }
        $info = Get-NextInstallLog -LogsDir $candidateLogsDir
        if ($info) {
            $script:installLogInfo = $info
            $script:installLog = $info.Path
            $script:installLogNumber = $info.Number
            $script:installLogsDir = $info.LogsDir
            $script:installLogName = $info.Name
            break
        }
    }
    if ($script:installLog) {
        try {
            # v1.3.2: WITH trailing CRLF. NSIS FileRead reads until a newline - the old
            # -NoNewline pointer file could read back as empty in NSIS, so the error
            # box pointed at a blank / wrong log.
            Set-Content -Path (Join-Path $script:installLogsDir 'install-latest.txt') -Value $script:installLogName -Encoding Ascii -ErrorAction SilentlyContinue
            Set-Content -Path (Join-Path $PSScriptRoot 'install-latest.txt') -Value $script:installLogName -Encoding Ascii -ErrorAction SilentlyContinue
        } catch { }
        Write-BootstrapMarker "BOOTSTRAP: Billet MCP Suite Setup v$script:InstallerVersion started (log #$($script:installLogNumber): $($script:installLog))"
        if ($script:installLogInfo -and $script:installLogInfo.Pruned -gt 0) {
            Write-BootstrapMarker "BOOTSTRAP: pruned $($script:installLogInfo.Pruned) old install log(s); keeping the last 20."
        }
    }
}
# Layer 3: last resort, unnumbered %TEMP% file.
if (-not $script:installLog) {
    try {
        $script:installLog = Join-Path $env:TEMP 'Billet-MCP-Pro-install.log'
        Write-BootstrapMarker "BOOTSTRAP: Billet MCP Suite Setup v$script:InstallerVersion started (fallback unnumbered log: $($script:installLog))"
    } catch { }
}
# Transcript is now OPTIONAL: try it, but a failure only means "no
# transcript" - the bootstrap marker + Add-Content lines above already
# prove PS started, and the log path is NEVER nulled on transcript failure.
# v1.2.2 TRANSCRIPT LOCK FIX (2026-12-09, Editor v1.0.3 log on Fast's tower):
# Start-Transcript LOCKS its file in PS 5.1, and Billet-Dependencies
# Write-DepLog was Out-File-ing to that SAME file after every dep check,
# producing TerminatingError(Out-File) 'being used by another process'.
# Fix: the deps module is told the log file is transcript-locked
# (-LogFileIsTranscript:$script:transcriptOk, below), so it writes to
# console only and the running transcript captures it into the log.
# If the transcript fails to start, transcriptOk is $false and the deps
# module Out-Files to the log as before (not locked then).
if ($script:installLog) {
    try {
        Start-Transcript -Path $script:installLog -Append -Force | Out-Null
        $script:transcriptOk = $true
        Write-Host "Install log #$($script:installLogNumber): $($script:installLog)" -ForegroundColor Green
    } catch {
        $script:transcriptOk = $false
        Write-Host "Install log (transcript unavailable, plain-text log still written): $($script:installLog)" -ForegroundColor Yellow
        Write-BootstrapMarker "BOOTSTRAP: Start-Transcript failed ($($_.Exception.Message)) - continuing with plain-text log only. This is NOT fatal."
    }
}

# CANCEL / DONE MARKERS (v1.2.7, Cancel fix): Setup.exe launches this
# script ASYNC and polls for install-done.txt. Write the PID at once
# (Setup taskkills this PID tree on Cancel) and the done marker at the
# very end (exit code, no newline - NSIS FileRead must see exactly "0").
# The trap writes done=1 on any uncaught terminating error, because
# this script has no top-level try/catch and a throw would otherwise
# leave NSIS polling until its 30-minute timeout.
$script:InstallPidFile = $null; $script:InstallDoneFile = $null; $script:InstallCancelFile = $null
if ($script:installLogsDir) {
    $script:InstallPidFile = Join-Path $script:installLogsDir 'install-pid.txt'
    $script:InstallDoneFile = Join-Path $script:installLogsDir 'install-done.txt'
    $script:InstallCancelFile = Join-Path $script:installLogsDir 'install-cancel.txt'
    # v1.3.2: PID written WITH a trailing CRLF. The old -NoNewline file could
    # read back as empty under NSIS FileRead (reads until a newline), so
    # KillInstallerPowerShell could not read the PID and the PowerShell tree
    # kept running in the background after Setup said it stopped.
    try { "$PID`r`n" | Out-File -FilePath $script:InstallPidFile -Encoding Ascii -ErrorAction Stop } catch { }
}
function Write-InstallDone {
    param([int]$Code)
    try {
        # v1.3.2: WITH trailing CRLF. NSIS FileRead reads until a newline - the old
        # no-newline file could read back as empty, and NSIS then showed
        # "The Billet installer stopped (exit code )" with a BLANK code while
        # PowerShell was still running. A newline-terminated marker reads back
        # as "0" / "1" every time.
        if ($script:InstallDoneFile) { [System.IO.File]::WriteAllText($script:InstallDoneFile, "$Code`r`n") }
        # v1.3.8 NOTIFY-ON-STOP: the installer itself (Setup.exe, pollAfter)
        # reads this file and shows the skipped steps in a pop-up before
        # the finish page - a hidden PowerShell window must never mean a
        # silent failure. Written on EVERY exit path (Write-InstallDone is
        # called by the trap too), so a skipped step can never be lost.
        try {
            if ($script:installLogsDir) {
                $skipFile = Join-Path $script:installLogsDir 'skipped-steps.txt'
                if ($script:SkippedSteps.Count -gt 0 -or $script:TimedOutSteps.Count -gt 0) {
                    $lines = @()
                    foreach ($st in $script:SkippedSteps) { if ($script:TimedOutSteps -contains $st) { $lines += "$st - skipped: nobody answered in 2 minutes" } else { $lines += "$st - skipped" } }
                    foreach ($st in $script:TimedOutSteps) { if ($script:SkippedSteps -notcontains $st) { $lines += "$st - skipped: nobody answered in 2 minutes" } }
                    [System.IO.File]::WriteAllLines($skipFile, $lines, (New-Object System.Text.ASCIIEncoding))
                } else { if (Test-Path $skipFile) { Remove-Item $skipFile -Force -ErrorAction SilentlyContinue } }
            }
        } catch { }
        Write-Host "Install done marker written: exit code $Code (file: $($script:InstallDoneFile))" -ForegroundColor DarkGray
    } catch { }
}
function Test-InstallCancelled { if ($script:InstallCancelFile) { return (Test-Path $script:InstallCancelFile) } return $false }
trap {
    try { Write-InstallDone 1 } catch { }
    try { Write-Host "INSTALL STOPPED: $($_.Exception.Message) - done marker written (exit code 1). Log: $script:installLog" -ForegroundColor Red } catch { }
    break
}
$ErrorActionPreference = 'Stop'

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
# v1.3.8 NOTIFY-ON-STOP (Fast, hard rule, 2026-12-10): if something stops,
# Fast must be told - NEVER stop/hang silently. A hidden PowerShell window
# must not mean a silent failure. So: a step-failure pop-up that times out
# (nobody answered in 120 s) does NOT silently skip - the step is recorded
# in $script:TimedOutSteps, written to logs\skipped-steps.txt, and the
# INSTALLER ITSELF (Setup.exe, pollAfter) shows the skipped-steps list in
# a pop-up before the finish page. The WinForms fallback dialog is timed
# too (120 s) - no prompt anywhere in this installer waits forever.
$script:NonInteractive = [bool]$NonInteractive -or [bool]$Silent
# WRITE-* HELPERS (v1.3.7, 2026-12-10, pitfall audit): these four were
# defined at line ~925 but CALLED from line ~471 - the same top-down
# ordering bug as the v1.3.6 AV failure. PowerShell runs a script
# top-down: a function does not exist until execution reaches its
# definition. Get-BridgePort (line 471) calls Write-Warn when a stored
# or requested port is invalid, the deps fallback (lines ~876-897)
# calls Write-Warn when Billet-Dependencies.ps1 is missing or fails to
# load, and the Bridge Port block itself calls Write-Warn at line 472 -
# any of those paths died 'The term Write-Warn is not recognized' and
# the trap killed the whole install with exit 1. The helpers now live
# HERE, before their first possible call. $script:failures moves with
# them (Write-Bad appends to it). Write-Step uses $script:installLogsDir,
# which is set before this point, and degrades silently when it is not.
$script:failures = @()

function Write-Step {
    param([string]$Text)
    Write-Host "`n==> $Text  [$(Get-Date -Format 'HH:mm:ss')]" -ForegroundColor Cyan
    # PROGRESS MARKER (2026-12-09): every phase writes one line to
    # install-progress.txt, so the installer (and support) can see
    # exactly which phase the run reached, even if it is cancelled.
    # NSIS shows a moving marquee bar + these phase names live in the
    # details list while the .ps1 runs, so it never looks stuck.
    try {
        if ($script:installLogsDir) {
            "$(Get-Date -Format 'HH:mm:ss') | $Text" | Out-File -FilePath (Join-Path $script:installLogsDir 'install-progress.txt') -Append -Encoding Ascii -ErrorAction SilentlyContinue
        }
    } catch { }
}
function Write-Ok   { param([string]$Text) Write-Host "    [OK] $Text" -ForegroundColor Green }
function Write-Warn { param([string]$Text) Write-Host "    [WARN] $Text" -ForegroundColor Yellow }
function Write-Bad  { param([string]$Text) Write-Host "    [FAIL] $Text" -ForegroundColor Red; $script:failures += $Text }

# v1.3.5 BRIDGE PORT: resolve once, up front, so every check below
# (bridge detection, doctor, tray, starter, summary) uses the same port.
$script:BridgePort = Get-BridgePort -Requested $BridgePort
if ($BridgePort -ne 0 -and $BridgePort -ne $script:BridgePort) { Write-Warn "Bridge port $BridgePort was not used (see the reason above) - keeping $($script:BridgePort)." }
Set-BridgePort -Port $script:BridgePort | Out-Null
Write-Host "    Bridge port: $($script:BridgePort) (default 8000 - Muse connects on http://127.0.0.1:$($script:BridgePort)/mcp; change it on the installer Bridge Port page or in the tray status window)" -ForegroundColor Cyan
# AV FUNCTIONS (v1.3.6 live-test fix, 2026-12-10): these were defined at line ~1599 but CALLED at line ~476.
# PowerShell runs a script top-down, so at line 476 the function did not exist yet and the call died
# 'The term Add-BilletAntivirusExclusions is not recognized', which under $ErrorActionPreference='Stop'
# hit the trap and killed the whole install with exit 1. The functions now live HERE, before their call.
# The call below is also wrapped in try/catch, so an AV failure can never kill the install again.
function Test-BilletSignedBy {
    # A downloaded installer runs only when Windows says its signature is valid AND it is the expected publisher.
    param([string]$Path, [string]$Publisher)
    try {
        $sig = Get-AuthenticodeSignature -FilePath $Path -ErrorAction Stop
        if ($sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -match [regex]::Escape($Publisher)) { return $true }
        Write-Warn "Signature check FAILED for $(Split-Path $Path -Leaf): $($sig.Status), signer $($sig.SignerCertificate.Subject). It will NOT be run."
    } catch { Write-Warn "Signature check could not run for $(Split-Path $Path -Leaf): $($_.Exception.Message). It will NOT be run." }
    try { Remove-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue } catch { }
    return $false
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


# ANTIVIRUS EXCLUSIONS (v1.3.5, Fast: do it automatically, and tell users how to do it by hand).
try { $script:avExclusionResult = Add-BilletAntivirusExclusions } catch { $script:avExclusionResult = 'failed: ' + $_.Exception.Message; Write-Host "    [WARN] Antivirus exclusions could not run ($($_.Exception.Message)) - continuing with the install. Add the folders by hand from the tray: Antivirus exclusions... (Open folder / Copy path)." -ForegroundColor Yellow }
Write-Host "    Antivirus exclusions: $($script:avExclusionResult)" -ForegroundColor Cyan
if ($script:avExclusionResult -ne 'added') { Write-Host "    [INFO] Defender exclusions were not added automatically. $(Get-BilletAntivirusExclusionSteps)" -ForegroundColor Yellow }
$script:SilentMode = $script:NonInteractive
if ($script:SilentMode) { Write-Host 'SILENT MODE: no pop-ups, no file picker. Failed steps log the real error + official download link, auto-continue with a warning, and are listed [SKIPPED] in the summary. Never auto-aborts, never exits 1 on a first failure.' -ForegroundColor Yellow }
$script:UserAborted = $false
$script:SkippedSteps = @()
$script:TimedOutSteps = @()  # v1.3.8 NOTIFY-ON-STOP: steps skipped because nobody answered a pop-up in 120 s (or no pop-up could be shown) - these MUST be shown to Fast at the end, never silently dropped.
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
# --- All 12 apps: missing app = warning + link, NEVER a failure (v1.3.5) --
# Live tower findings 2026-12-10: Pro Tools launch failed WinError 740
# (needs admin) and PTSL needs a free Avid developer certificate not
# installed; Ableton / FL / Premiere / AE were "not found" because the
# gateway only checked standard C:\Program Files paths; Photoshop launch
# timed out at 30 s (slow start, not failure); OBS WebSocket 4455 not
# enabled; Spotify not authorised (no OAuth); LUNA Add On not installed.
# Rule (Fast, standing): every app component is OPTIONAL. A missing app
# is a warning, logged, with its OFFICIAL download link in the prompt,
# in the log AND in manual-downloads.txt - and the install continues
# (Continue / Retry / Abort per step - Abort only if the user chooses
# it). Adobe apps are NEVER auto-downloaded - link only, install from
# Creative Cloud. Pro Tools / LUNA / Ableton / FL are never
# auto-downloaded either.
$script:BilletAppDownloadLinks = @{
    'Studio'      = @{ Url = 'https://www.blackmagicdesign.com/products/davinciresolve'; Setup = 'Open Studio with a project loaded. Preferences > System > General > External scripting using = Local.' }
    'Blender'     = @{ Url = 'https://www.blender.org/download/'; Setup = 'Nothing by hand - tray Fix Blender add-on installs + enables the add-on. Open Blender and its 9877 server auto-starts.' }
    'ComfyUI'     = @{ Url = 'https://www.comfy.org/'; Setup = 'Use port 8188 (installer fix script, or Comfy Desktop > Builds > Startup arguments > --port 8188). Start Comfy Desktop.' }
    'LUNA'        = @{ Url = 'https://www.uaudio.com/luna'; Setup = 'Install the Billet LUNA Bridge Add On from the existing SDK (never re-download it). In LUNA check Add Ons > Windows > Billet LUNA Bridge, then run Start-Billet-LUNA-Bridge.ps1.' }
    'Pro Tools'   = @{ Url = 'https://www.avid.com/pro-tools'; Setup = 'Free Avid signup + install the PTSL certificate once (developer.avid.com/scripting), generate the stubs, then ALWAYS launch Pro Tools as admin (tray: Launch app as admin, or the Start Menu Launch Pro Tools as admin shortcut).' }
    'Ableton Live' = @{ Url = 'https://www.ableton.com/en/live/'; Setup = 'In Live: Preferences > Link, Tempo & MIDI > Control Surface > pick BilletMCPGateway, then restart Live.' }
    'FL Studio'   = @{ Url = 'https://www.image-line.com/fl-studio-download/'; Setup = 'In loopMIDI create a port named FL MCP and leave loopMIDI running. In FL: Options > MIDI settings - enable the FL MCP port, Controller type BilletMCPGateway, restart FL Studio.' }
    'Premiere Pro' = @{ Url = 'https://www.adobe.com/products/premierepro.html'; Setup = 'CEP panel Billet Premiere installed (PlayerDebugMode set). In Premiere: Window > Extensions > Billet Premiere. Adobe apps are never auto-downloaded - install from Creative Cloud.' }
    'After Effects' = @{ Url = 'https://www.adobe.com/products/aftereffects.html'; Setup = 'In After Effects: Edit > Preferences > Scripting & Expressions > Allow Scripts to Write Files and Access Network ON. Adobe apps are never auto-downloaded - install from Creative Cloud.' }
    'Photoshop'   = @{ Url = 'https://www.adobe.com/products/photoshop.html'; Setup = 'Just open Photoshop (Creative Cloud sign-in). Generative Fill only: load billet_photoshop_uxp.psjs in the UXP Developer Tool. Note: Photoshop starts slowly - give it more than 30 seconds. Adobe apps are never auto-downloaded - install from Creative Cloud.' }
    'OBS Studio'  = @{ Url = 'https://obsproject.com/download'; Setup = 'In OBS: Tools > WebSocket Server Settings - enable the server, port 4455, set a password, and set OBS_WS_PASSWORD for the gateway.' }
    'Spotify'     = @{ Url = 'https://www.spotify.com/download/'; Setup = 'One-time OAuth: run mcp\bridges\spotify\spotify_auth.py and log in. Premium needed for playback.' }
}
$script:AppWarnings = @()
$script:BilletAppExeMap = @{
    'Studio'       = @{ Exes = @('Resolve.exe'); SubPaths = @('Blackmagic Design\DaVinci Resolve\Resolve.exe'); AppPaths = @('Resolve.exe'); Procs = @('Resolve'); Display = 'DaVinci Resolve' }
    'Blender'      = @{ Exes = @('blender.exe'); SubPaths = @('Blender Foundation\Blender\blender.exe'); AppPaths = @('blender.exe'); Procs = @('blender'); Display = 'Blender' }
    'ComfyUI'      = @{ Exes = @('ComfyUI.exe'); SubPaths = @('Comfy-Desktop\ComfyUI.exe'); AppPaths = @('ComfyUI.exe'); Procs = @('ComfyUI'); Display = 'ComfyUI' }
    'LUNA'         = @{ Exes = @('LUNA.exe'); SubPaths = @('Universal Audio\LUNA\LUNA.exe'); AppPaths = @('LUNA.exe'); Procs = @('LUNA'); Display = 'LUNA' }
    'Pro Tools'    = @{ Exes = @('ProTools.exe'); SubPaths = @('Avid\Pro Tools\ProTools.exe'); AppPaths = @('ProTools.exe'); Procs = @('ProTools'); Display = 'Pro Tools' }
    'Ableton Live' = @{ Exes = @('Ableton Live 12 Suite.exe', 'Ableton Live 11 Suite.exe', 'Live.exe'); SubPaths = @('Ableton\Live 12 Suite\Program\Ableton Live 12 Suite.exe', 'Ableton\Live 11 Suite\Program\Ableton Live 11 Suite.exe'); AppPaths = @('Ableton Live 12 Suite.exe', 'Ableton Live 11 Suite.exe'); Procs = @('Ableton Live 12 Suite', 'Ableton Live 11 Suite', 'Live'); Display = 'Ableton Live' }
    'FL Studio'    = @{ Exes = @('FL64.exe', 'FL.exe'); SubPaths = @('Image-Line\FL Studio 2026\FL64.exe', 'Image-Line\FL Studio 2025\FL64.exe', 'Image-Line\FL Studio 21\FL64.exe'); AppPaths = @('FL64.exe'); Procs = @('FL64', 'FL'); Display = 'FL Studio' }
    'Premiere Pro' = @{ Exes = @('Adobe Premiere Pro.exe'); SubPaths = @('Adobe\Adobe Premiere Pro 2026\Adobe Premiere Pro.exe', 'Adobe\Adobe Premiere Pro 2025\Adobe Premiere Pro.exe', 'Adobe\Adobe Premiere Pro 2024\Adobe Premiere Pro.exe', 'Adobe\Adobe Premiere Pro 2023\Adobe Premiere Pro.exe'); AppPaths = @('Adobe Premiere Pro.exe'); Procs = @('Adobe Premiere Pro'); Display = 'Premiere Pro' }
    'After Effects' = @{ Exes = @('AfterFX.exe'); SubPaths = @('Adobe\Adobe After Effects 2026\Support Files\AfterFX.exe', 'Adobe\Adobe After Effects 2025\Support Files\AfterFX.exe', 'Adobe\Adobe After Effects CC 2019\Support Files\AfterFX.exe'); AppPaths = @('AfterFX.exe'); Procs = @('AfterFX'); Display = 'After Effects' }
    'Photoshop'    = @{ Exes = @('Photoshop.exe'); SubPaths = @('Adobe\Adobe Photoshop 2026\Photoshop.exe', 'Adobe\Adobe Photoshop 2025\Photoshop.exe', 'Adobe\Adobe Photoshop 2024\Photoshop.exe', 'Adobe\Adobe Photoshop 2023\Photoshop.exe'); AppPaths = @('Photoshop.exe'); Procs = @('Photoshop'); Display = 'Photoshop' }
    'OBS Studio'   = @{ Exes = @('obs64.exe'); SubPaths = @('obs-studio\bin\64bit\obs64.exe'); AppPaths = @('obs64.exe'); Procs = @('obs64'); Display = 'OBS Studio' }
    'Spotify'      = @{ Exes = @('Spotify.exe'); SubPaths = @('Spotify\Spotify.exe'); AppPaths = @('Spotify.exe'); Procs = @('Spotify'); Display = 'Spotify' }
}
function Find-BilletAppExeGeneral {
    # General exe lookup for one app name. Same order as the tray and
    # the Studio finder: standard sub-paths under Program Files (both)
    # on every drive, running process (exact name), registry App Paths,
    # Uninstall registry (DisplayName match), Start Menu / Desktop
    # shortcuts, PATH. Returns a path or $null - never throws, never
    # one hard-coded path.
    param([string]$AppName)
    $map = $script:BilletAppExeMap[$AppName]
    if (-not $map) { return $null }
    $pfDirs = @()
    foreach ($e in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) { if ($e) { $pfDirs += $e } }
    try { foreach ($drv in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | Where-Object { $_.Root -match '^[A-Z]:\\$' } | Select-Object -ExpandProperty Root)) { foreach ($pf in @('Program Files', 'Program Files (x86)')) { $pfDirs += (Join-Path $drv $pf) } } } catch { }
    foreach ($d in @(@('C:\', 'D:\', 'E:\') | Where-Object { Test-Path -LiteralPath $_ })) { foreach ($pf in @('Program Files', 'Program Files (x86)')) { $cand = Join-Path $d $pf; if ($pfDirs -notcontains $cand) { $pfDirs += $cand } } }
    foreach ($base in $pfDirs) { foreach ($sub in $map.SubPaths) { $p = Join-Path $base $sub; if (Test-Path $p) { return $p } } }
    if ($AppName -eq 'ComfyUI' -and $env:LOCALAPPDATA) { $p = Join-Path $env:LOCALAPPDATA 'Comfy-Desktop\ComfyUI.exe'; if (Test-Path $p) { return $p } }
    if ($AppName -eq 'Spotify' -and $env:APPDATA) { $p = Join-Path $env:APPDATA 'Spotify\Spotify.exe'; if (Test-Path $p) { return $p } }
    try {
        foreach ($pn in $map.Procs) {
            foreach ($proc in (Get-Process -Name $pn -ErrorAction SilentlyContinue)) {
                try { if ($proc.Path -and (Test-Path $proc.Path)) { return $proc.Path } } catch { }
            }
        }
    } catch { }
    foreach ($hive in @('HKLM', 'HKCU')) {
        foreach ($ap in $map.AppPaths) {
            try {
                $v = (Get-ItemProperty -Path "$hive`:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\$ap" -ErrorAction SilentlyContinue).'(default)'
                if ($v -and (Test-Path $v)) { return $v }
            } catch { }
        }
        foreach ($view in @('', '\WOW6432Node')) {
            try {
                foreach ($key in (Get-ChildItem -Path "$hive`:\SOFTWARE$view\Microsoft\Windows\CurrentVersion\Uninstall" -ErrorAction SilentlyContinue)) {
                    try {
                        $props = Get-ItemProperty -Path $key.PSPath -ErrorAction SilentlyContinue
                        if ($props.DisplayName -match [regex]::Escape($map.Display) -and $props.InstallLocation) {
                            foreach ($exe in $map.Exes) {
                                $p = Join-Path $props.InstallLocation $exe
                                if (Test-Path $p) { return $p }
                            }
                        }
                    } catch { }
                }
            } catch { }
        }
    }
    try {
        $shell = New-Object -ComObject WScript.Shell
        foreach ($dir in @(([Environment]::GetFolderPath('Desktop')), (Join-Path ([Environment]::GetFolderPath('StartMenu')) 'Programs'))) {
            if ($dir -and (Test-Path $dir)) {
                foreach ($lnk in (Get-ChildItem -Path $dir -Filter '*.lnk' -Recurse -Depth 2 -ErrorAction SilentlyContinue)) {
                    try {
                        $target = $shell.CreateShortcut($lnk.FullName).TargetPath
                        if ($target) { foreach ($exe in $map.Exes) { if ($target.EndsWith("\$exe")) { if (Test-Path $target) { return $target } } } }
                    } catch { }
                }
            }
        }
    } catch { }
    try {
        foreach ($exe in $map.Exes) {
            $cmd = Get-Command $exe -ErrorAction SilentlyContinue
            if ($cmd -and $cmd.Source -and (Test-Path $cmd.Source)) { return $cmd.Source }
        }
    } catch { }
    return $null
}
function Add-AppMissingWarning {
    # A missing app is a WARNING, never a failure: log it, put the
    # official download link in manual-downloads.txt (via
    # Add-ManualDownloadLink), and record it for the install summary.
    param([string]$AppName, [string]$Why)
    $info = $script:BilletAppDownloadLinks[$AppName]
    if (-not $info) { return }
    $detail = if ($Why) { $Why } else { "$AppName was not found on this machine (checked Program Files on every drive, registry, running processes, Start Menu shortcuts, PATH)." }
    Write-Warn "$AppName is not installed - $detail One-time setup once installed: $($info.Setup) Get it here (official link): $($info.Url) - install continues, nothing else is affected."
    Add-ManualDownloadLink -Name $AppName -Why "$detail One-time setup: $($info.Setup)" -Url $info.Url
    $script:AppWarnings += "$AppName - not installed - $($info.Url)"
}
function Test-AllBilletApps {
    # Detect-only check of all 12 apps, warn-only. Runs after the
    # dependency checks. Never throws, never aborts, never asks - a
    # missing app just gets its warning + link (above) and the install
    # carries on. Studio uses the step-1 result when it exists.
    Write-Step 'Checking the 12 Billet MCP Gateway apps (detect-only - a missing app is a warning, never a failure)'
    foreach ($name in @('Studio', 'Blender', 'ComfyUI', 'LUNA', 'Pro Tools', 'Ableton Live', 'FL Studio', 'Premiere Pro', 'After Effects', 'Photoshop', 'OBS Studio', 'Spotify')) {
        try {
            $found = $null
            if ($name -eq 'Studio' -and $script:resolveFound -and $resolveExe) { $found = $resolveExe }
            else { $found = Find-BilletAppExeGeneral -AppName $name }
            if ($found) { Write-Ok "$name found at $found" }
            else { Add-AppMissingWarning -AppName $name }
        } catch {
            Write-Warn "$name could not be checked ($($_.Exception.Message)) - treating it as not found; see manual-downloads.txt for the official link."
            try { Add-AppMissingWarning -AppName $name -Why "$name could not be checked during install." } catch { }
        }
    }
}
function New-ProToolsAdminShortcut {
    # "Launch as admin" Start Menu shortcut for Pro Tools (WinError 740
    # on the tower 2026-12-10 when launched normally - Pro Tools needs
    # admin for PTSL). The shortcut runs powershell.exe, which launches
    # the found ProTools.exe with -Verb RunAs (UAC prompt). Runs whether
    # or not Setup.exe owns the other shortcuts - NSIS never creates a
    # Pro Tools shortcut, so there is no duplicate. If Pro Tools is not
    # found, a plain note goes into manual-downloads.txt instead.
    try {
        $ptExe = Find-BilletAppExeGeneral -AppName 'Pro Tools'
        $startMenu = Join-Path ([Environment]::GetFolderPath('StartMenu')) 'Programs\Billet Audio Works\Billet MCP Suite'
        $lnkPath = Join-Path $startMenu 'Launch Pro Tools as admin.lnk'
        if (-not $ptExe) {
            $note = 'Pro Tools was not found during install, so no Launch Pro Tools as admin shortcut was created. Download Pro Tools here (official link): https://www.avid.com/pro-tools - then re-run Billet-MCP-Suite-Setup.exe, or right-click Pro Tools yourself and choose Run as administrator (Pro Tools needs admin for PTSL - WinError 740 otherwise).'
            Write-Warn $note
            try {
                $mdDir = if ($script:installLogsDir) { $script:installLogsDir } else { $env:TEMP }
                $mdFile = Join-Path $mdDir 'manual-downloads.txt'
                if (-not (Test-Path $mdFile)) { @('Billet Audio Works - manual downloads', '======================================', 'Download each item from its OFFICIAL link below, install it, then run this installer again.', '') | Out-File -FilePath $mdFile -Encoding utf8 }
                @('', 'Pro Tools - Launch as admin shortcut', "  Note: $note") | Out-File -FilePath $mdFile -Append -Encoding utf8
            } catch { }
            return $false
        }
        New-Item -ItemType Directory -Force -Path $startMenu -ErrorAction SilentlyContinue | Out-Null
        $psExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $shellObj = New-Object -ComObject WScript.Shell
        $lnk = $shellObj.CreateShortcut($lnkPath)
        $lnk.TargetPath = $psExe
        $ptQuoted = $ptExe.Replace("'", "''")
        $lnk.Arguments = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -Command `"Start-Process -FilePath '$ptQuoted' -Verb RunAs`""
        $lnk.WorkingDirectory = Split-Path $ptExe -Parent
        $lnk.Description = 'Launch Pro Tools as administrator (Pro Tools needs admin for PTSL - WinError 740 otherwise)'
        $lnk.Save()
        Write-Ok "Start Menu shortcut created: Launch Pro Tools as admin ($ptExe)"
        return $true
    } catch {
        Write-Warn "Could not create the Launch Pro Tools as admin shortcut ($($_.Exception.Message)) - right-click Pro Tools yourself and choose Run as administrator."
        return $false
    }
}

# TOPMOST-FOREGROUND FIX (v1.2.5 Pro / v1.0.10 Editor, 2026-12-10, Fast):
# error pop-ups opened BEHIND the Setup window, so Fast never saw them
# and the install looked stuck / silent. Previous Popup flags were
# 50 / 36 - neither had vbSystemModal (4096) nor vbMsgBoxSetForeground
# (65536), so Windows was free to put the pop-up behind the NSIS wizard.
# Now: Popup flags are 69682 (Retry) / 69668 (Yes/No), the console
# window is restored + flashed first, and the WinForms fallback uses
# a TopMost owner form. If all of that fails, the choice is still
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
    # v1.3.8 HANG FIX: Popup timeout is 120 seconds (was 0 = wait forever).
    # A failed step used to wait forever for an answer nobody could see -
    # that is the "PowerShell window is done but Setup hangs" Fast reported:
    # the script was sitting on an unseen prompt and never wrote its done
    # marker. On timeout the step is skipped and the install continues.
    Bring-InstallerToFront
    try {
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
    } catch { $choice = $null }
    if (-not $choice) {
        # v1.3.8 NOTIFY-ON-STOP: the old fallback was MessageBox.Show with NO
        # timeout - it waited forever, and with the console hidden nobody
        # could see it. Now a small timed form: same choices, topmost, and
        # after 120 seconds it closes itself with Continue - and the step
        # is recorded in TimedOutSteps so the installer shows it at the end.
        try {
            Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
            Add-Type -AssemblyName System.Drawing -ErrorAction Stop
            $fb = New-Object System.Windows.Forms.Form
            $fb.Text = 'Billet installer - step failed'
            $fb.Size = New-Object System.Drawing.Size(560, 340)
            $fb.StartPosition = 'CenterScreen'
            $fb.FormBorderStyle = 'FixedDialog'
            $fb.MaximizeBox = $false; $fb.MinimizeBox = $false
            $fb.TopMost = $true
            $fbBody = New-Object System.Windows.Forms.TextBox
            $fbBody.Multiline = $true; $fbBody.ReadOnly = $true; $fbBody.ScrollBars = 'Vertical'
            $fbBody.Text = $text + "`r`n`r`nIf nobody answers in 2 minutes, this step is skipped - and you WILL be told at the end of the install."
            $fbBody.Font = New-Object System.Drawing.Font('Segoe UI', 9)
            $fbBody.Location = New-Object System.Drawing.Point(16, 14)
            $fbBody.Size = New-Object System.Drawing.Size(512, 220)
            $fb.Controls.Add($fbBody)
            $script:fbChoice = $null
            $fbTimer = New-Object System.Windows.Forms.Timer
            $fbTimer.Interval = 120000
            $fbTimer.Add_Tick({ $script:fbChoice = 'Continue'; if ($script:TimedOutSteps -notcontains $Step) { $script:TimedOutSteps += $Step }; $fb.Close() })
            $fbTimer.Start()
            $fbPick = { $script:fbChoice = $this.Tag; $fb.Close() }
            $fbMkBtn = {
                param($label, $x, $value)
                $b = New-Object System.Windows.Forms.Button
                $b.Text = $label; $b.Tag = $value
                $b.Location = New-Object System.Drawing.Point($x, 252)
                $b.Size = New-Object System.Drawing.Size(150, 34)
                $b.Add_Click($fbPick)
                $fb.Controls.Add($b)
            }
            if ($AllowRetry) { & $fbMkBtn 'Retry' 16 'Retry'; & $fbMkBtn 'Continue' 182 'Continue'; & $fbMkBtn 'Abort' 348 'Abort' }
            else { & $fbMkBtn 'Continue' 16 'Continue'; & $fbMkBtn 'Abort' 182 'Abort' }
            $script:fbChoice = $null
            $fb.ShowDialog() | Out-Null
            $fbTimer.Stop()
            $choice = $script:fbChoice
            if (-not $choice) { $choice = 'Abort' }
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

# --- Smart dependencies module (2026-12-09) ---------------------------------
# Billet-Dependencies.ps1 is the shared downloader for ALL Billet
# installers (Billet Quick Editor, Billet MCP Suite, Billet MCP Gateway launcher). It detects
# what is already on THIS machine, downloads what is missing from the
# official source only, verifies it, and writes manual-downloads.txt
# when it cannot. If the module file is missing (old package), the
# installer falls back to the inline Python/Node code below - it does
# not abort on a missing helper.
$script:DepsModuleLoaded = $false
$depsModule = Join-Path $PSScriptRoot 'Billet-Dependencies.ps1'
if (Test-Path $depsModule) {
    try {
        . $depsModule
        Set-BilletDependencyOptions -Offline:$Offline -NoDownloads:$NoDownloads -LogFile $script:installLog -LogFileIsTranscript:$script:transcriptOk
        $script:DepsModuleLoaded = $true
        Write-Host "Smart dependencies ON: missing items will be downloaded from their official source (offline mode: $(if ($Offline -or $NoDownloads) { 'ON - downloads skipped, missing items listed' } else { 'off' }))." -ForegroundColor DarkGray
    } catch {
        Write-Warn "Could not load Billet-Dependencies.ps1 ($($_.Exception.Message)) - falling back to the built-in Python/Node download code."
    }
} else {
    Write-Warn 'Billet-Dependencies.ps1 was not found next to this installer - falling back to the built-in Python/Node download code (FFmpeg / Blender / ComfyUI will be detect-only).'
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
    Write-Warn 'PowerShell version could not be read - continuing; if steps fail, check PowerShell 5.1+ is installed (https://aka.ms/wmf5download).'
}

# --- Paths (resolved at install time from environment variables only) ---
# No user/machine-specific paths are baked in: this is a Billet Audio Works
# product for any Windows user, not just one tower. $env:LOCALAPPDATA,
# $env:ProgramFiles and $env:USERPROFILE are resolved on the target machine.
$localAppData = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } elseif ($env:USERPROFILE) { Join-Path $env:USERPROFILE 'AppData\Local' } else { $env:TEMP }
$mcpRoot      = Join-Path $localAppData 'davinci-resolve-mcp'
$serverPy     = Join-Path $mcpRoot 'src\server.py'
$venvPython   = Join-Path $mcpRoot 'venv\Scripts\python.exe'
$venvPip      = Join-Path $mcpRoot 'venv\Scripts\pip.exe'
$python312    = Join-Path $localAppData 'Programs\Python\Python312\python.exe'
$resolveExe   = $null   # found by Find-ResolveExe in step 1 - see below
$script:resolveFound = $false
$script:resolveSearched = @()
$desktop      = [Environment]::GetFolderPath('Desktop')
if (-not $desktop) {
    $desktop = if ($env:USERPROFILE) { Join-Path $env:USERPROFILE 'Desktop' } else { $env:TEMP }
    Write-Host "    [WARN] Desktop folder could not be resolved - using $desktop for the starter shortcut." -ForegroundColor Yellow
}
$desktopBat   = Join-Path $desktop 'Start-Billet-MCP-Pro.bat'
$tokenFile    = Join-Path $mcpRoot '.mcp-token'

$pythonUrl = 'https://www.python.org/ftp/python/3.12.10/python-3.12.10-amd64.exe'
$nodeUrl   = 'https://nodejs.org/dist/v26.13.1/node-v26.13.1-x64.msi'

# v1.3.7: Write-Step / Write-Ok / Write-Warn / Write-Bad used to live here
# (with $script:failures) but are called from line ~471, so they moved
# up before the Bridge Port block - see the note there. Do NOT move them
# back down: PowerShell runs top-down and a call before the definition
# kills the install with exit 1 (same bug as the v1.3.6 AV failure).

function Refresh-Path {
    $machine = [System.Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user    = [System.Environment]::GetEnvironmentVariable('Path', 'User')
    if ($machine -or $user) { $env:Path = "$machine;$user" }
    $nodeDir = Join-Path $env:ProgramFiles 'nodejs'
    if ((Test-Path $nodeDir) -and ($env:Path -notlike "*$nodeDir*")) { $env:Path = "$env:Path;$nodeDir" }
}

function Test-ServerResponding {
    # True if an MCP server is already answering on the configured bridge port. A live
    # server answers GET / with 401 ("Authorization: Bearer <token>
    # required") - that 401 IS the proof it is up. Do not treat 401 as
    # a failure. Used so we never kill a working server (e.g. Fast's old
    # manual black-window server, which is still running and working).
    # SILENT (2026-12-09): Invoke-WebRequest with no token throws a
    # TerminatingError with the 401 body, which printed noisy red
    # errors even though the answer was "yes, server is up". Suppress
    # all output / errors here - the return value is the answer.
    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = 'SilentlyContinue'
    try {
        $resp = Invoke-WebRequest -Uri "http://127.0.0.1:$($script:BridgePort)/" -TimeoutSec 3 -UseBasicParsing -ErrorAction SilentlyContinue
        if ($resp) { return $true }
    } catch { }
    try {
        $status = $null
        try { $status = $_.Exception.Response.StatusCode.value__ } catch { }
        if ($status -eq 401) { return $true }
        if ($null -ne $_.Exception.Response) { return $true }
        # Fallback: a plain TCP connect proves something is listening,
        # without an HTTP error at all.
        $tcp = New-Object System.Net.Sockets.TcpClient
        try {
            $ar = $tcp.BeginConnect('127.0.0.1', $script:BridgePort, $null, $null)
            if ($ar.AsyncWaitHandle.WaitOne(2000)) { $tcp.EndConnect($ar); return $true }
        } catch { } finally { try { $tcp.Close() } catch { } }
        return $false
    } finally {
        $ErrorActionPreference = $prevPref
    }
}

function Backup-BridgeToken {
    # Copy the fixed token file to the logs folder BEFORE any folder
    # repair, so a rename / clean reinstall can never lose it. The
    # token is the one Fast already sent to Muse - losing it breaks
    # the connection. Returns the backup path, or $null if no token.
    param([string]$TokenFile, [string]$LogsDir)
    if (-not (Test-Path $TokenFile)) { return $null }
    try {
        if (-not (Test-Path $LogsDir)) { New-Item -ItemType Directory -Force -Path $LogsDir | Out-Null }
        $backup = Join-Path $LogsDir '.mcp-token.bak'
        Copy-Item -Path $TokenFile -Destination $backup -Force -ErrorAction Stop
        Write-Host "    [OK] Fixed token backed up to $backup (never deleted, restored after a clean setup)." -ForegroundColor Green
        return $backup
    } catch {
        Write-Warn "Could not back up the fixed token file ($($_.Exception.Message)) - repair will NOT rename the bridge folder."
        return $null
    }
}


function Get-NativeExitCode {
    # Exit codes from native tools are unreliable in PS 5.1: Start-Process
    # -PassThru with -RedirectStandardOutput/Error leaves $proc.ExitCode
    # BLANK ($null) even after HasExited, because the process object is
    # never refreshed through WaitForExit. Call WaitForExit + Refresh
    # first, then read it. Returns an [int], or $null when Windows still
    # reports nothing - callers must NEVER treat $null as failure on its
    # own; files + a success marker are the proof, the code is a hint.
    param($Proc)
    if (-not $Proc) { return $null }
    try { $Proc.WaitForExit() } catch { }
    try { $Proc.Refresh() } catch { }
    try {
        $code = $Proc.ExitCode
        if ($null -eq $code) { return $null }
        return [int]$code
    } catch { return $null }
}

function Get-ExitCodeDisplay {
    # Never print a blank code as "exited with code ." - say it was blank.
    param($Code, [bool]$Blank)
    if ($Blank -or ($null -eq $Code)) { return '(blank - Windows did not report an exit code)' }
    return "$Code"
}

function Test-BridgeSetupCompleteMarker {
    # "Setup complete!" anywhere in the setup output (case-insensitive).
    param([string[]]$Lines)
    foreach ($line in $Lines) { if ($line -match 'Setup complete!') { return $true } }
    return $false
}

function Get-BridgeSetupRealError {
    # The real failure reason: search for actual error lines FIRST.
    # The old code used the LAST 10 output lines, which in install-003
    # were only "npm warn cleanup ... EPERM rmdir ..." - non-fatal npm
    # cleanup warnings that appear AFTER a successful setup. npm warn /
    # npm warn cleanup / npm warn deprecated lines are never a failure
    # reason, and neither are blank lines, JSON config, or "Next steps".
    param([string[]]$Lines)
    $hits = @()
    foreach ($line in $Lines) {
        if (-not $line) { continue }
        if ($line -match 'npm warn') { continue }
        if ($line -match 'Refusing to update non-managed directory') { $hits += $line; continue }
        if ($line -match 'error|failed|failure|ENOENT|EACCES|EPERM|not found|could not|Unable to|timed out|killed') { $hits += $line }
    }
    if ($hits.Count -gt 0) { return (($hits | Select-Object -First 3) -join ' | ') }
    return ''
}

function Get-BridgeSpaceFolder {
    # Find a bridge folder whose name ends in a space, e.g.
    # 'davinci-resolve-mcp ' (v1.2.7 installed there because the cmd set
    # was unquoted). Plain Test-Path CANNOT see it: Win32 strips trailing
    # spaces, so Test-Path 'davinci-resolve-mcp ' finds the NORMAL folder
    # instead. The \\?\ prefix disables that stripping, so list the parent
    # with \\?\ and compare names exactly. Returns the \\?\ folder path,
    # or $null when there is no such folder.
    param([string]$ParentDir)
    if (-not $ParentDir) { return $null }
    try {
        $longParent = '\\?\' + $ParentDir
        foreach ($d in (Get-ChildItem -LiteralPath $longParent -Directory -ErrorAction SilentlyContinue)) {
            if ($d.Name -match '^davinci-resolve-mcp[ ]+$') { return $d.FullName }
        }
    } catch { }
    return $null
}

function Repair-BridgeSpaceFolder {
    # Move the files out of a trailing-space bridge folder into the
    # correct folder. The .mcp-token is NEVER moved from there: Fast's
    # token lives in the normal folder and must not be overwritten by
    # whatever setup wrote into the space folder. Returns $true only
    # when server.py + venv Python are now present at the correct path.
    # v1.3.2 SLOW-MOVE FIX (Fast's install-004.log ends at the WARN below
    # and Setup popped "stopped (exit code )" while PowerShell was still
    # moving files in the background): the old code did Move-Item per
    # top-level child through the \\?\ path, and in PS 5.1 that falls back
    # to a file-by-file COPY of the whole venv tree, with NO progress in
    # the log, so it looked stuck for minutes. Now:
    #   1. Log a plain "this can take a few minutes" line FIRST, with a
    #      timestamp, so the log proves the installer is working, not stuck.
    #   2. Try an instant same-volume RENAME of the whole folder first
    #      ([System.IO.Directory]::Move, \\?\ path) when the correct
    #      folder does not exist yet, or only holds the token - a rename
    #      is instant, no copying. The token in the correct folder is
    #      kept: it is moved aside first and restored after the rename.
    #   3. Else move per item with DIRECT .NET File/Directory.Move
    #      (rename on the same volume, no PS provider copy), one progress
    #      line per item, per-item try/catch - one locked file never
    #      stops the rest, and a failure is logged with its reason.
    #   4. If nothing could be moved, rename the space folder to
    #      davinci-resolve-mcp.old-<timestamp> so the clean-setup path
    #      can run, and return $false - never throw out of this function,
    #      never kill the install.
    param([string]$ParentDir, [string]$CorrectRoot)
    $spaceFolder = Get-BridgeSpaceFolder -ParentDir $ParentDir
    if (-not $spaceFolder) { return $false }
    Write-Warn "Found a bridge folder with a trailing space in its name: [$spaceFolder] - that is where the v1.2.7 setup actually installed (unquoted cmd set). Moving its files to the correct folder."
    Write-Host "    [move] Repair started at $([DateTime]::Now.ToString('HH:mm:ss')) - moving bridge files out of the trailing-space folder. This can take a few minutes if the venv is large; the installer is still working, do not close it." -ForegroundColor Yellow
    $longSpace = $spaceFolder
    if ($longSpace -notlike '\\?\*') { $longSpace = '\\?\' + $longSpace }
    $correctExists = Test-Path $CorrectRoot
    $correctKids = @()
    if ($correctExists) { try { $correctKids = @(Get-ChildItem -LiteralPath $CorrectRoot -Force -ErrorAction SilentlyContinue) } catch { $correctKids = @() } }
    $correctOnlyToken = $correctExists -and (($correctKids.Count -eq 0) -or (($correctKids.Count -eq 1) -and ($correctKids[0].Name -eq '.mcp-token')))
    if ((-not $correctExists) -or $correctOnlyToken) {
        # Fast path: instant rename of the whole folder.
        $keptToken = $null
        try {
            if ($correctOnlyToken -and (Test-Path (Join-Path $CorrectRoot '.mcp-token'))) {
                $keptToken = Join-Path $script:installLogsDir '.mcp-token.keep'
                Copy-Item -LiteralPath (Join-Path $CorrectRoot '.mcp-token') -Destination $keptToken -Force -ErrorAction Stop
            }
            if ($correctExists) { Remove-Item -LiteralPath $CorrectRoot -Recurse -Force -ErrorAction Stop }
            [System.IO.Directory]::Move($longSpace, $CorrectRoot)
            if ($keptToken) { Copy-Item -LiteralPath $keptToken -Destination (Join-Path $CorrectRoot '.mcp-token') -Force -ErrorAction SilentlyContinue }
            Write-Host "    [move] Trailing-space folder renamed to the correct folder (instant, no copying)." -ForegroundColor Green
        } catch {
            Write-Warn "Instant rename of the trailing-space folder failed ($($_.Exception.Message)) - falling back to moving files one by one."
        }
    }
    if (-not ((Test-Path (Join-Path $CorrectRoot 'src\server.py')) -and (Test-Path (Join-Path $CorrectRoot 'venv\Scripts\python.exe')))) {
        # Per-item fallback: direct .NET moves, one progress line each.
        try {
            if (-not (Test-Path $CorrectRoot)) { New-Item -ItemType Directory -Force -Path $CorrectRoot | Out-Null }
            $children = @([System.IO.Directory]::EnumerateFileSystemEntries($longSpace))
            Write-Host "    [move] $($children.Count) top-level item(s) to move from the trailing-space folder." -ForegroundColor DarkGray
            foreach ($childPath in $children) {
                $childName = [System.IO.Path]::GetFileName($childPath)
                if ($childName -eq '.mcp-token') { Write-Host '    [move] Skipping .mcp-token (never moved from the space folder).' -ForegroundColor DarkGray; continue }
                $dest = Join-Path $CorrectRoot $childName
                try {
                    if ([System.IO.Directory]::Exists($childPath)) {
                        if (Test-Path $dest) { Remove-Item -LiteralPath $dest -Recurse -Force -ErrorAction Stop }
                        [System.IO.Directory]::Move($childPath, $dest)
                    } else {
                        [System.IO.File]::Move($childPath, $dest)
                    }
                    Write-Host "    [move] Moved $childName" -ForegroundColor DarkGray
                } catch {
                    Write-Warn "Could not move $childName out of the trailing-space folder ($($_.Exception.Message)) - continuing with the rest."
                }
            }
            try { [System.IO.Directory]::Delete($longSpace, $false) } catch { }
        } catch {
            Write-Warn "Could not move files out of the trailing-space folder ($($_.Exception.Message)) - in Explorer it is named 'davinci-resolve-mcp ' with a space at the end. Move its files into 'davinci-resolve-mcp' yourself, or delete that folder and re-run Setup."
        }
        # If the fast-path rename removed the correct folder to make room
        # and then failed, the token kept aside above is restored here so
        # the per-item move never loses it. (The caller's token backup is
        # a second safety net; this one covers the rename-then-fail case.)
        if ($keptToken -and (Test-Path $keptToken) -and -not (Test-Path (Join-Path $CorrectRoot '.mcp-token'))) {
            try { Copy-Item -LiteralPath $keptToken -Destination (Join-Path $CorrectRoot '.mcp-token') -Force -ErrorAction Stop } catch { }
        }
    }
    if ((Test-Path (Join-Path $CorrectRoot 'src\server.py')) -and (Test-Path (Join-Path $CorrectRoot 'venv\Scripts\python.exe'))) {
        Write-Host '    [OK] Bridge files moved from the trailing-space folder to the correct folder.' -ForegroundColor Green
        return $true
    }
    # Nothing usable landed: park the space folder aside so clean setup can run.
    try {
        if (Test-Path $longSpace) {
            $oldName = 'davinci-resolve-mcp.old-' + [DateTime]::Now.ToString('yyyyMMdd-HHmmss')
            [System.IO.Directory]::Move($longSpace, (Join-Path $ParentDir $oldName))
            Write-Warn "Trailing-space folder parked as $oldName (not deleted) so a clean bridge setup can run."
        }
    } catch { }
    Write-Warn 'Moved what was in the trailing-space folder, but server.py / venv Python are still missing there - setup will run again.'
    return $false
}

function Restore-BridgeTokenBackup {
    # Restore Fast's backed-up fixed token over any token a fresh setup
    # may have written, so Muse keeps connecting with the token he
    # already sent. Never prints the token value.
    param($Backup, [string]$TokenFile)
    if ($Backup -and (Test-Path $Backup)) {
        try {
            Copy-Item -Path $Backup -Destination $TokenFile -Force -ErrorAction Stop
            Write-Host '    [OK] Fixed token restored from backup - the token you already sent to Muse still works.' -ForegroundColor Green
        } catch { Write-Warn "Could not restore the backed-up fixed token ($($_.Exception.Message)) - the new setup token is in use instead; copy it from the tray and send it to Muse once." }
    }
}

function Get-BridgeFolderReport {
    # List what IS in every bridge folder candidate, so a failure tells
    # us what setup actually did instead of just "files missing". Fast
    # found two folders both named davinci-resolve-mcp (6:19 and 6:21),
    # neither with server.py / venv Python - one of them is almost
    # certainly the trailing-space folder ('davinci-resolve-mcp '),
    # which Explorer shows with the same name. Listed with the \\?\
    # prefix so names show exactly, trailing space included.
    param([string]$ParentDir, [string]$CorrectRoot)
    $lines = @()
    $lines += '    [folders] What is actually in the bridge folders (so the next failure tells us what setup did):'
    try {
        foreach ($d in (Get-ChildItem -LiteralPath ('\\?\' + $ParentDir) -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'davinci-resolve-mcp*' })) {
            $lines += ('    [folders] Folder: [' + $d.Name + '] created: ' + $d.CreationTime.ToString('yyyy-MM-dd HH:mm:ss'))
            $kids = @(Get-ChildItem -LiteralPath $d.FullName -Force -ErrorAction SilentlyContinue)
            if ($kids.Count -eq 0) { $lines += '    [folders]   (empty - no files at all)' }
            else { foreach ($k in $kids) { $lines += ('    [folders]   ' + $k.Name + $(if ($k.PSIsContainer) { ' <folder>' } else { '' })) } }
        }
    } catch { $lines += "    [folders] Could not list $ParentDir ($($_.Exception.Message))" }
    return ($lines -join "`n")
}

function Invoke-BridgeSetupAttempt {
    # Run `npx -y davinci-resolve-mcp setup --clients manual` ONCE and
    # capture everything. $InstallRoot, when given, is passed as
    # DAVINCI_RESOLVE_MCP_INSTALL_ROOT through cmd /c (Start-Process
    # has no -Environment switch in PS 5.1, so `set VAR=... && npx ...`
    # is how the env var reaches the setup). Returns a hashtable:
    # ExitCode, Lines, Refused (true when setup said "Refusing to
    # update non-managed directory"). Output is appended to
    # bridge-setup.log and the last 80 lines are printed to the
    # transcript, so the real error is always in the log.
    param([string]$InstallRoot, [string]$LogsDir, [string]$BridgeSetupLog, [string]$ServerPy, [string]$VenvPython)
    $setupOut = Join-Path $LogsDir 'bridge-setup.out.log'
    $setupErr = Join-Path $LogsDir 'bridge-setup.err.log'
    foreach ($f in @($setupOut, $setupErr)) { if (Test-Path $f) { Remove-Item $f -Force -ErrorAction SilentlyContinue } }
    if ($InstallRoot) { $InstallRoot = $InstallRoot.Trim() }
    # v1.3.14 PINNED BRIDGE (Billet MCP Suite): the exact davinci-resolve-mcp 5.14.48 ships INSIDE the installer
    # (bundled\davinci-resolve-mcp-5.14.48.tgz, checked against npm's sha512 at build time) - the version verified
    # on the tower and on the Mac. No more "whatever npm has today". Fallback: the same pinned version from npm.
    $bundledTgz = Join-Path $PSScriptRoot 'bundled\davinci-resolve-mcp-5.14.48.tgz'
    if (Test-Path $bundledTgz) {
        $npxSpec = '--package="' + $bundledTgz + '" davinci-resolve-mcp'
        Write-Host "    [setup] Using the Resolve bridge that came inside the installer: $bundledTgz" -ForegroundColor DarkGray
    } else {
        $npxSpec = 'davinci-resolve-mcp@5.14.48'
    }
    if ($InstallRoot) {
        $cmdLine = 'set "DAVINCI_RESOLVE_MCP_INSTALL_ROOT=' + $InstallRoot + '" && npx -y ' + $npxSpec + ' setup --clients manual < NUL'
        Write-Host "    [setup] Install root passed to setup: [$InstallRoot] (brackets show any leading/trailing space - there must be none inside them)" -ForegroundColor DarkGray
        Write-Host "    [setup] DAVINCI_RESOLVE_MCP_INSTALL_ROOT in this PowerShell process: [$env:DAVINCI_RESOLVE_MCP_INSTALL_ROOT] (empty is normal - it is only set inside the cmd child that runs setup)" -ForegroundColor DarkGray
    } else {
        $cmdLine = 'npx -y ' + $npxSpec + ' setup --clients manual < NUL'
    }
    # v1.2.7 BRIDGE TIMEOUT (Fast: Setup was stuck here with greyed-out
    # Cancel): the old Start-Process -Wait had NO timeout - a hung npx
    # (network stall, npm prompt, venv build) hung the whole install
    # forever. Now poll every 5 seconds: 10 minutes absolute, or
    # 5 minutes with NO output growth in bridge-setup.out/err.log,
    # then kill the cmd tree (taskkill /T gets npx + node children)
    # and throw, so Invoke-StepWithAsk asks Retry / Continue / Abort
    # in a topmost pop-up. Also stop at once if Setup was cancelled
    # (install-cancel.txt written by Setup on Cancel).
    $proc = Start-Process -FilePath "$env:ComSpec" -ArgumentList '/c', $cmdLine -RedirectStandardOutput $setupOut -RedirectStandardError $setupErr -PassThru -NoNewWindow -ErrorAction Stop
    $bridgeTimeoutSeconds = 600
    $bridgeNoProgressSeconds = 300
    $bridgeStart = [DateTime]::UtcNow
    $bridgeLastSize = -1
    $bridgeLastGrowAt = $bridgeStart
    while (-not $proc.HasExited) {
        if (Test-InstallCancelled) {
            try { & "$env:SystemRoot\System32\taskkill.exe" /F /T /PID $proc.Id 2>$null | Out-Null } catch { }
            throw 'Install cancelled by you (Cancel clicked in Setup) - bridge setup stopped.'
        }
        Start-Sleep -Seconds 5
        $bridgeSize = 0
        foreach ($f in @($setupOut, $setupErr)) { if (Test-Path $f) { try { $bridgeSize += (Get-Item $f -ErrorAction SilentlyContinue).Length } catch { } } }
        if ($bridgeSize -gt $bridgeLastSize) { $bridgeLastSize = $bridgeSize; $bridgeLastGrowAt = [DateTime]::UtcNow }
        $bridgeElapsed = ([DateTime]::UtcNow - $bridgeStart).TotalSeconds
        if ($bridgeElapsed -ge $bridgeTimeoutSeconds) {
            try { & "$env:SystemRoot\System32\taskkill.exe" /F /T /PID $proc.Id 2>$null | Out-Null } catch { }
            throw "Bridge setup timed out after 10 minutes without finishing (npx setup still running - killed). Check your internet connection, then Retry. Full setup output: $BridgeSetupLog"
        }
        if (([DateTime]::UtcNow - $bridgeLastGrowAt).TotalSeconds -ge $bridgeNoProgressSeconds) {
            try { & "$env:SystemRoot\System32\taskkill.exe" /F /T /PID $proc.Id 2>$null | Out-Null } catch { }
            throw "Bridge setup made no progress for 5 minutes (no new output in bridge-setup.log - npx / npm looks hung - killed). Check your internet connection, then Retry. Full setup output: $BridgeSetupLog"
        }
    }
    $exitCode = Get-NativeExitCode -Proc $proc
    $exitCodeBlank = ($null -eq $exitCode)
    if ($exitCodeBlank) { Write-Host '    [setup] Exit code: (blank - Windows did not report one; files + the Setup complete! marker are the proof, not the code)' -ForegroundColor Yellow }
    else { Write-Host "    [setup] Exit code: $exitCode" -ForegroundColor DarkGray }
    $setupLines = @()
    foreach ($f in @($setupOut, $setupErr)) { if (Test-Path $f) { $setupLines += Get-Content $f -ErrorAction SilentlyContinue } }
    try { $setupLines | Out-File -FilePath $BridgeSetupLog -Append -Encoding Ascii -ErrorAction SilentlyContinue } catch { }
    Write-Host '    ---- bridge setup output (also in bridge-setup.log) ----' -ForegroundColor DarkGray
    if ($setupLines.Count -gt 0) { $setupLines | Select-Object -Last 80 | ForEach-Object { Write-Host "    [setup] $_" } }
    else { Write-Host '    [setup] (no output at all - see bridge-setup.log)' }
    Write-Host '    ---- end of bridge setup output ----' -ForegroundColor DarkGray
    $refused = $false
    foreach ($line in $setupLines) { if ($line -like '*Refusing to update non-managed directory*') { $refused = $true } }
    $setupComplete = Test-BridgeSetupCompleteMarker -Lines $setupLines
    $filesExist = $false
    if ($ServerPy -and $VenvPython) { $filesExist = (Test-Path $ServerPy) -and (Test-Path $VenvPython) }
    if (-not $filesExist -and $ServerPy) {
        # Also check the trailing-space folder v1.2.7 may have used.
        $rootParent = Split-Path (Split-Path $ServerPy -Parent) -Parent
        $spaceFolder = Get-BridgeSpaceFolder -ParentDir $rootParent
        if ($spaceFolder) {
            $filesExist = (Test-Path (Join-Path $spaceFolder 'src\server.py')) -and (Test-Path (Join-Path $spaceFolder 'venv\Scripts\python.exe'))
            if ($filesExist) { Write-Host "    [setup] Files found in the trailing-space folder [$spaceFolder] - they will be moved to the correct folder." -ForegroundColor Yellow }
        }
    }
    if ($setupComplete) { Write-Host '    [setup] Setup output contains "Setup complete!".' -ForegroundColor Green }
    $realError = Get-BridgeSetupRealError -Lines $setupLines
    return @{ ExitCode = $exitCode; ExitCodeBlank = $exitCodeBlank; Lines = $setupLines; Refused = $refused; SetupComplete = $setupComplete; FilesExist = $filesExist; RealError = $realError }
}

function Find-ResolveExe {
    # GENERAL Studio detection for any Windows machine - not one tower.
    # The old code checked ONE hardcoded path and threw on the first miss,
    # which failed on a machine where Studio 21.0.2.4 was installed
    # and running but Resolve.exe lived elsewhere. Search order:
    #   0. The standard path first, explicitly
    #      (C:\Program Files\Blackmagic Design\DaVinci Resolve\Resolve.exe)
    #   1. A running Studio process, EXACT name "Resolve" only
    #      (never Studio* - that matches the installer itself)
    #   2. Standard install folders on every fixed drive (Program Files
    #      and Program Files (x86), C: / D: / E: / any Get-PSDrive root)
    #   3. Registry: App Paths, and Uninstall keys (HKLM/HKCU, 64- and
    #      32-bit views) for DaVinci Resolve / Resolve Studio, any 18.5+
    #   4. Start Menu / Desktop shortcuts, resolving their .lnk targets
    #   5. Get-Command Resolve.exe (on PATH)
    #   6. Bounded custom-folder search under <drive>:\Blackmagic Design
    # Every candidate tried is logged (Write-Host) and recorded in
    # $script:resolveSearched, so a failure is diagnosable, never a guess.
    # Returns the Resolve.exe path, or $null. Also sets
    # $script:resolveEdition ('Studio' / 'Free' / 'Unknown') and
    # $script:resolveVersion when a file is found.
    $script:resolveSearched = @()
    $script:resolveEdition = 'Unknown'
    $script:resolveVersion = $null
    function Test-Candidate {
        param([string]$Path, [string]$Source)
        if (-not $Path) { return $null }
        $script:resolveSearched += "$Source`: $Path"
        Write-Host "    [check] $Source`: $Path" -ForegroundColor DarkGray
        # HARDENING (2026-12-09, second failure): only a file literally
        # named Resolve.exe can ever count. The old code accepted ANY
        # existing file, so it accepted the installer itself
        # (C:\Downloads\Billet-MCP-Pro-Setup (2).exe) as "Resolve Free v1.0.0".
        if ([System.IO.Path]::GetFileName($Path) -ne 'Resolve.exe') {
            Write-Host "    [reject] $Source`: file name is not Resolve.exe" -ForegroundColor DarkGray
            return $null
        }
        if ($Path -match 'Billet-MCP-Pro-Setup|Billet-Pro-Setup|Setup\.exe') {
            Write-Host "    [reject] $Source`: path is an installer, not Studio" -ForegroundColor DarkGray
            return $null
        }
        if (Test-Path $Path) {
            try {
                $info = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($Path)
                # If version info exists and says nothing about DaVinci
                # Resolve, this is not Resolve - reject it, do not accept
                # a same-named impostor.
                $prod = "$($info.ProductName) $($info.FileDescription)"
                if ($prod.Trim() -and $prod -notmatch 'DaVinci Resolve') {
                    Write-Host "    [reject] $Source`: product is '$prod', not Studio" -ForegroundColor DarkGray
                    return $null
                }
                if ($info.ProductVersion) { $script:resolveVersion = $info.ProductVersion }
                # EDITION (fixed 2026-12-09): Resolve.exe's ProductName is
                # "DaVinci Resolve" for BOTH Free and Studio, so
                # ProductName alone CANNOT tell them apart. The old code
                # labelled everything without "DaVinci Resolve" in ProductName as
                # Free - that wrongly labelled Fast's Studio 21.0.2.4 as
                # Free. Only label Studio when there is positive
                # evidence, and only label Free on positive evidence
                # too; otherwise leave it Unknown (no false warning).
                if ($info.ProductName -match 'DaVinci Resolve Studio' -or $info.FileDescription -match 'DaVinci Resolve Studio') {
                    $script:resolveEdition = 'Studio'
                } else {
                    # Positive evidence: the Uninstall registry key for
                    # this install location. Resolve installs register
                    # DisplayName "DaVinci Resolve Studio"; free installs
                    # register "DaVinci Resolve". Check that, not the
                    # file's ProductName.
                    $editionFromReg = $null
                    try {
                        $folder = [System.IO.Path]::GetDirectoryName($Path)
                        foreach ($hive in @('HKLM', 'HKCU')) {
                            foreach ($view in @('', '\WOW6432Node')) {
                                $base = "$hive`:\SOFTWARE$view\Microsoft\Windows\CurrentVersion\Uninstall"
                                foreach ($key in (Get-ChildItem -Path $base -ErrorAction SilentlyContinue)) {
                                    try {
                                        $props = Get-ItemProperty -Path $key.PSPath -ErrorAction SilentlyContinue
                                        if ($props.DisplayName -match 'DaVinci Resolve') {
                                            $loc = $null
                                            if ($props.InstallLocation) { $loc = $props.InstallLocation }
                                            elseif ($props.DisplayIcon) { $loc = ([System.IO.Path]::GetDirectoryName((($props.DisplayIcon -split ',')[0].Trim('"')))) }
                                            if ($loc -and ($folder -like "$loc*")) {
                                                if ($props.DisplayName -match 'DaVinci Resolve Studio') { $editionFromReg = 'Studio' }
                                                elseif ($props.DisplayName -eq 'DaVinci Resolve') { $editionFromReg = 'Free' }
                                                break
                                            }
                                        }
                                    } catch { }
                                }
                                if ($editionFromReg) { break }
                            }
                            if ($editionFromReg) { break }
                        }
                    } catch { }
                    if ($editionFromReg) { $script:resolveEdition = $editionFromReg }
                    else { $script:resolveEdition = 'Unknown' }
                }
            } catch { }
            return $Path
        }
        return $null
    }

    # 0. The standard path FIRST, explicitly - Fast confirmed it on
    # 2026-12-09: C:\Program Files\Blackmagic Design\DaVinci Resolve\Resolve.exe
    # Check it by literal string and via $env:ProgramFiles, and log both
    # Test-Path results, so a miss here is diagnosable, never silent.
    foreach ($stdPath in @('C:\Program Files\Blackmagic Design\DaVinci Resolve\Resolve.exe', (Join-Path $env:ProgramFiles 'Blackmagic Design\DaVinci Resolve\Resolve.exe'))) {
        if ($stdPath) {
            $found = Test-Candidate -Path $stdPath -Source 'Standard path (checked first)'
            if ($found) { return $found }
        }
    }

    # 1. Running Studio process - EXACT process name "Resolve" ONLY.
    # The old code matched ProcessName '^Resolve', which also matches the
    # installer itself ("Billet-MCP-Pro-Setup (2)") while Setup.exe is running.
    # Never match Resolve*, Billet-MCP-Pro*, or Setup.
    try {
        foreach ($proc in (Get-Process -Name 'Resolve' -ErrorAction SilentlyContinue)) {
            try {
                $found = Test-Candidate -Path $proc.Path -Source 'Running process (exact name Resolve)'
                if ($found) { return $found }
            } catch { }
        }
    } catch { }

    # 2. Standard install folders on every fixed drive.
    $drives = @()
    try { $drives = (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | Where-Object { $_.Root -match '^[A-Z]:\\$' } | Select-Object -ExpandProperty Root) } catch { }
    foreach ($d in @(@('C:\', 'D:\', 'E:\') | Where-Object { Test-Path -LiteralPath $_ })) { if ($drives -notcontains $d) { $drives += $d } }
    foreach ($drive in $drives) {
        foreach ($pf in @('Program Files', 'Program Files (x86)')) {
            $found = Test-Candidate -Path (Join-Path $drive "$pf\Blackmagic Design\DaVinci Resolve\Resolve.exe") -Source 'Standard folder'
            if ($found) { return $found }
        }
        # Custom install directly under a drive root, e.g. D:\Blackmagic Design\...
        $found = Test-Candidate -Path (Join-Path $drive 'Blackmagic Design\DaVinci Resolve\Resolve.exe') -Source 'Drive-root folder'
        if ($found) { return $found }
    }
    # Also honour $env:ProgramFiles / ${env:ProgramFiles(x86)} in case a
    # drive letter differs from the Get-PSDrive list above.
    foreach ($pfEnv in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if ($pfEnv) {
            $found = Test-Candidate -Path (Join-Path $pfEnv 'Blackmagic Design\DaVinci Resolve\Resolve.exe') -Source 'ProgramFiles env'
            if ($found) { return $found }
        }
    }

    # 3. Registry: App Paths, then Uninstall keys (both views, HKLM + HKCU).
    foreach ($hive in @('HKLM', 'HKCU')) {
        try {
            $appPath = (Get-ItemProperty -Path "$hive`:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\Resolve.exe" -ErrorAction SilentlyContinue).'(default)'
            $found = Test-Candidate -Path $appPath -Source "Registry App Paths ($hive)"
            if ($found) { return $found }
        } catch { }
        foreach ($view in @('', '\WOW6432Node')) {
            try {
                $base = "$hive`:\SOFTWARE$view\Microsoft\Windows\CurrentVersion\Uninstall"
                foreach ($key in (Get-ChildItem -Path $base -ErrorAction SilentlyContinue)) {
                    try {
                        $props = Get-ItemProperty -Path $key.PSPath -ErrorAction SilentlyContinue
                        if ($props.DisplayName -match 'DaVinci Resolve') {
                            foreach ($loc in @($props.InstallLocation, $props.DisplayIcon)) {
                                if ($loc) {
                                    $loc = ($loc -split ',')[0].Trim('"')
                                    $found = Test-Candidate -Path $loc -Source "Registry Uninstall ($hive$view)"
                                    if ($found) { return $found }
                                    $found = Test-Candidate -Path (Join-Path $loc 'Resolve.exe') -Source "Registry Uninstall folder ($hive$view)"
                                    if ($found) { return $found }
                                }
                            }
                        }
                    } catch { }
                }
            } catch { }
        }
    }

    # 4. Start Menu / Desktop shortcuts - studio their .lnk targets.
    try {
        $shell = New-Object -ComObject WScript.Shell
        $shortcutDirs = @(
            ([Environment]::GetFolderPath('Desktop')),
            ([Environment]::GetFolderPath('CommonDesktopDirectory')),
            (Join-Path ([Environment]::GetFolderPath('StartMenu')) 'Programs'),
            (Join-Path ([Environment]::GetFolderPath('CommonStartMenu')) 'Programs')
        )
        foreach ($dir in $shortcutDirs) {
            if (-not $dir -or -not (Test-Path $dir)) { continue }
            foreach ($lnk in (Get-ChildItem -Path $dir -Filter '*.lnk' -Recurse -Depth 2 -ErrorAction SilentlyContinue)) {
                try {
                    $target = $shell.CreateShortcut($lnk.FullName).TargetPath
                    if ($target -match 'Resolve\.exe$') {
                        $found = Test-Candidate -Path $target -Source "Shortcut $($lnk.Name)"
                        if ($found) { return $found }
                    }
                } catch { }
            }
        }
    } catch { }

    # 5. On PATH.
    try {
        $cmd = Get-Command 'Resolve.exe' -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Source) {
            $found = Test-Candidate -Path $cmd.Source -Source 'PATH'
            if ($found) { return $found }
        }
    } catch { }

    # 6. Bounded custom-folder search: <drive>:\Blackmagic Design\**\Resolve.exe
    # (Depth 2 only - a full-drive recursive search would be far too slow.)
    foreach ($drive in $drives) {
        $bd = Join-Path $drive 'Blackmagic Design'
        if (Test-Path $bd) {
            foreach ($f in (Get-ChildItem -Path $bd -Filter 'Resolve.exe' -Recurse -Depth 2 -ErrorAction SilentlyContinue)) {
                $found = Test-Candidate -Path $f.FullName -Source 'Custom folder search'
                if ($found) { return $found }
            }
        }
    }
    return $null
}

function Select-ResolveExeManually {
    # SILENT MODE (v1.2.6): never show the file picker - a hidden dialog
    # would hang a silent run. Log it and return $null; the caller
    # continues without a Studio path and the bridge setup is the test.
    if ($script:NonInteractive) { Write-Warn 'Silent mode: file picker is not shown - continuing without a picked Studio path.'; return $null }
    # SILENT MODE (v1.2.6): never show the file picker - a hidden dialog
    # would hang a silent run. Log it and return $null; the caller
    # continues without a Studio path and the bridge setup is the test.
    if ($script:NonInteractive) { Write-Warn 'Silent mode: file picker is not shown - continuing without a picked Studio path.'; return $null }
    # Last resort: let the user browse to their Resolve.exe and continue.
    # Returns the picked path, or $null if they cancel / no UI is available.
    # STA DEFECT FIX (2026-12-09): OpenFileDialog.ShowDialog() requires
    # an STA thread. nsExec / a plain powershell.exe launch runs MTA, so
    # ShowDialog throws "Current thread must be set to single thread
    # apartment (STA) mode" and the old code caught it and returned $null,
    # which the caller then turned into a fatal throw. Check the apartment
    # FIRST and never attempt the dialog on an MTA thread. The NSIS
    # runner now launches PowerShell with -STA so the picker works from
    # Setup.exe; a direct .ps1 run without -STA gets a clear log line
    # instead of a thrown dialog error.
    if ([System.Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {
        $script:pickerUnavailable = $true
        Write-Warn 'File picker cannot show in this run: PowerShell is not running in STA mode. Re-run Billet-MCP-Suite-Setup.exe (it launches PowerShell with -STA) and the picker will appear. Continuing without a picked path - the bridge setup below is the real test.'
        return $null
    }
    try {
        Add-Type -AssemblyName System.Windows.Forms | Out-Null
        $dlg = New-Object System.Windows.Forms.OpenFileDialog
        $dlg.Title = 'Select the Studio app'
        $dlg.Filter = 'Studio app (*.exe)|*.exe|Executables (*.exe)|*.exe'
        $dlg.FileName = 'Resolve.exe'
        if ($env:ProgramFiles -and (Test-Path $env:ProgramFiles)) { $dlg.InitialDirectory = $env:ProgramFiles }
        if ($dlg.ShowDialog() -eq 'OK' -and (Test-Path $dlg.FileName)) { return $dlg.FileName }
    } catch {
        Write-Warn "Could not show the file picker: $($_.Exception.Message)"
    }
    return $null
}

function Get-VersionFromString {
    param([string]$Text)
    if ($Text -match '(\d+)\.(\d+)(?:\.(\d+))?') {
        $build = 0
        if ($Matches[3]) { $build = [int]$Matches[3] }
        return [version]::new([int]$Matches[1], [int]$Matches[2], $build)
    }
    return $null
}

function Test-VersionAtLeast {
    param([version]$Version, [version]$Minimum)
    return ($null -ne $Version) -and ($Version -ge $Minimum)
}

# --- 1. Studio (free or Studio edition, 18.5+) ----------------------------------
# Self-healing, general detection: try every place (running process,
# standard folders on all drives, registry both views, shortcuts, PATH,
# custom folders). Only if ALL of those fail do we ask the user to pick
# Resolve.exe by hand - and only if the bridge is NOT already installed
# and no server is running do we stop. Never just error out on a first miss.
Write-Host "Billet MCP Suite installer v$($script:InstallerVersion) - Billet Audio Works" -ForegroundColor Cyan

# --- 0. Clean up duplicate tray processes / orphan status windows ---------

function Get-AntivirusBlockReason {
    # ANTIVIRUS DETECTION (v1.3.1, Fast: fix the antivirus item). The
    # installer cannot fix antivirus, so it DETECTS it plainly instead:
    # venv Python gone while server.py is still there, a Windows
    # Defender detection for a Billet / Python path, or a virus /
    # quarantine note in the server error log. Returns '' when there is
    # no sign of antivirus, or a plain-language reason + whitelist
    # steps. Never a token, never a guess about other AV products.
    $why = @()
    $bridgePy = Join-Path $mcpRoot 'src\server.py'
    $bridgeVenv = Join-Path $mcpRoot 'venv\Scripts\python.exe'
    $bridgeVenvW = Join-Path $mcpRoot 'venv\Scripts\pythonw.exe'
    if ((Test-Path $bridgePy) -and (-not (Test-Path $bridgeVenv)) -and (-not (Test-Path $bridgeVenvW))) { $why += 'the bridge Python (venv) is gone but server.py is still there - antivirus usually quarantines pythonw.exe / venv Python, not server.py' }
    try {
        if (Get-Command Get-MpThreatDetection -ErrorAction SilentlyContinue) {
            $hits = @(Get-MpThreatDetection -ErrorAction SilentlyContinue | Where-Object { ($_.Resources -join ' ') -match 'davinci-resolve-mcp|Billet|python' })
            if ($hits.Count -gt 0) { $why += "Windows Defender recorded $($hits.Count) detection(s) for a Billet / Python path (see Windows Security > Protection history)" }
        }
    } catch { }
    try {
        $srvErr = Join-Path $mcpRoot 'logs\server-error.log'
        if (Test-Path $srvErr) {
            $tail = Get-Content $srvErr -Tail 20 -ErrorAction SilentlyContinue
            if (($tail -join ' ') -match 'virus|quarantine|0x800704EC|blocked by') { $why += 'the server error log mentions a virus / quarantine / blocked file' }
        }
    } catch { }
    if ($why.Count -eq 0) { return '' }
    $billetDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works'
    return 'ANTIVIRUS SUSPECTED: ' + ($why -join '; ') + '. This is a false positive - Billet MCP Suite is not a virus. Whitelist these folders in Windows Security > Virus and threat protection > Manage settings > Exclusions > Add folder: ' + $mcpRoot + ' and ' + $billetDir + '. Then run Billet-MCP-Suite-Setup.exe again to reinstall the missing files, or restore them from Windows Security > Protection history > Quarantine.'
}

# Fast Alt-Tabbed and saw ~20 Billet MCP Suite windows. Those were status
# forms opened once per tray click plus tray copies started more than
# once. The tray itself is now a singleton, but the NEW build must
# clean up the orphans left by the OLD build on first run: close
# duplicate tray powershell processes (command line contains
# Billet-MCP-Pro-Tray.ps1), keep only the newest one. Their status forms
# die with their process. NEVER touch Resolve.exe or the MCP server
# (pythonw.exe / python.exe running server.py) - only powershell.exe
# tray copies.
Write-Step 'Cleaning up ALL old tray processes (v1.0.2)'
try {
    $trayProcs = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -like '*Billet-MCP-Pro-Tray*' } | Sort-Object ProcessId -Descending)
    if ($trayProcs.Count -gt 0) {
        # v1.0.2: kill ALL of them, including the newest. v1.0.1 kept the
        # newest, which was almost always an OLD pre-1.0.1 tray (no mutex,
        # modal window, Click on both buttons) - and the new tray then
        # saw it and exited silently, so Fast kept running OLD code.
        # The installer starts exactly ONE new tray at step 10. Their
        # orphan status windows die with their processes. NEVER touch
        # Resolve.exe or the MCP server (pythonw.exe / python.exe).
        foreach ($proc in $trayProcs) {
            try { Stop-Process -Id $proc.ProcessId -Force -ErrorAction SilentlyContinue } catch { }
        }
        Write-Ok "Closed $($trayProcs.Count) old tray process(es) (all of them, any version). Their orphan status windows closed with them. Studio and the Billet MCP Suite server were NOT touched. Exactly one new tray will be started at the end of the install."
        try { Remove-Item -Path (Join-Path $mcpRoot 'logs\tray.pid') -Force -ErrorAction SilentlyContinue } catch { }
        # A dying tray can hold a handle for a moment; give it 2 s.
        Start-Sleep -Seconds 2
        # v1.3.3: verify the kill - Fast's tower kept running tray v1.0.6
        # after the v1.3.2 install aborted, and the new tray then exited
        # silently on its mutex, so the OLD code stayed forever (Test
        # Connection did nothing, title bar stayed 1.0.6). If a tray is
        # still alive here, say so with its PID instead of claiming OK.
        $stillTray = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -like '*Billet-MCP-Pro-Tray*' })
        if ($stillTray.Count -gt 0) { Write-Warn "Old tray process(es) STILL running after kill (PID(s): $(($stillTray | ForEach-Object { $_.ProcessId }) -join ', ')) - the new tray may exit on its mutex and the OLD tray stay. Close it in Task Manager (powershell.exe running Billet-MCP-Pro-Tray.ps1) and run Setup again." }
    } else {
        Write-Ok 'No tray process running yet.'
    }
} catch {
    Write-Warn "Could not check for duplicate tray processes: $($_.Exception.Message)"
}

Write-Step 'Checking Studio (free or Studio edition, 18.5+)'
$resolveExe = Find-ResolveExe
if ($resolveExe) {
    $script:resolveFound = $true
    Write-Ok "Found Studio ($script:resolveEdition) at $resolveExe"
    if ($script:resolveVersion) { Write-Host "    Version: $script:resolveVersion" -ForegroundColor DarkGray }
    if ($script:resolveVersion) {
        try {
            $v = [version]($script:resolveVersion -replace '^(\d+\.\d+).*', '$1')
            if ($v -lt [version]'18.5') { Write-Warn "Studio version $script:resolveVersion is older than 18.5 - the bridge needs 18.5+. Continuing anyway; upgrade Studio if the bridge fails." }
        } catch { }
    }
    if ($script:resolveEdition -eq 'Free') {
        Write-Warn 'This looks like the FREE edition of Studio. External scripting is Studio-only, so the free edition reaches Studio through the in-app bridge (Workspace > Scripts > resolve_bridge) instead. Continuing - do not treat this as a failure.'
    } elseif ($script:resolveEdition -eq 'Unknown') {
        Write-Host '    Edition could not be determined from the file / registry (the Studio app file reports the same name for both Free and Studio). Continuing - external scripting will be tried first, the in-app bridge is the fallback. This is not a failure.' -ForegroundColor DarkGray
    }
} else {
    Write-Host '    Studio was not found in any of the places checked:' -ForegroundColor Yellow
    foreach ($s in $script:resolveSearched) { Write-Host "      - $s" -ForegroundColor DarkGray }
    $bridgeAlreadyInstalled = (Test-Path $serverPy) -and (Test-Path $venvPython)
    $serverRunning = Test-ServerResponding
    if ($bridgeAlreadyInstalled -or $serverRunning) {
        # Self-healing: the bridge (and/or a working server) is already
        # here, so Resolve.exe's exact folder is not needed to finish
        # the install. Continue - the tray/server work when Studio is open.
        Write-Warn "The Studio app was not found, but the bridge is already installed and/or a server is already responding on port $($script:BridgePort) - continuing anyway. The tray app and server will work when Studio is open."
        Write-Warn 'If Open Studio in the tray menu does nothing, use the file picker on a re-run, or open Studio yourself.'
        $resolveExe = $null
        $script:resolveFound = $false
    } else {
        Write-Host '    Letting you pick the Studio app by hand instead of stopping...' -ForegroundColor Yellow
        $picked = Select-ResolveExeManually
        if ($picked) {
            $resolveExe = $picked
            $script:resolveFound = $true
            Write-Ok "Using the Studio app you picked: $resolveExe"
        } else {
            # Picker failure is NOT fatal (2026-12-09): a cancelled /
            # unavailable picker (e.g. non-STA run) must not abort the
            # install. Log what was checked and continue - the bridge
            # setup step below is the real test, and it reports its own
            # failure if Studio is truly missing. The tray/server still
            # install and work when Studio is open.
            Write-Warn 'Studio was not found by the search and no file was picked. Places checked:'
            foreach ($s in $script:resolveSearched) { Write-Host "      - $s" -ForegroundColor DarkGray }
            Write-Host '    Continuing without a Studio path. If the bridge setup below fails, install Studio 18.5 or newer from Blackmagic (free or Studio), or re-run Billet-MCP-Suite-Setup.exe and pick the Studio app in the file picker (standard location: C:\Program Files\Blackmagic Design\DaVinci Resolve\Resolve.exe).' -ForegroundColor Yellow
            $resolveExe = $null
            $script:resolveFound = $false
        }
    }
}

# --- 2. ExecutionPolicy (safe to re-run) --------------------------------------
Write-Step 'Checking PowerShell execution policy'
try {
    $policy = Get-ExecutionPolicy -Scope CurrentUser
    if ($policy -notin @('RemoteSigned', 'Unrestricted', 'Bypass')) {
        Set-ExecutionPolicy RemoteSigned -Scope CurrentUser -Force
        Write-Ok "Set execution policy for current user to RemoteSigned (was $policy)."
    } else {
        Write-Ok "Execution policy for current user is already $policy."
    }
} catch {
    Write-Warn "Could not set execution policy: $($_.Exception.Message). Continuing anyway."
}

# --- 3. Python 3.10+ ------------------------------------------------------------
# SMART DEPENDENCIES (2026-12-09): the shared module detects Python
# generally (PATH, py launcher, registry both views, LocalAppData,
# C:\Python*) and downloads 3.12.10 from python.org only if missing /
# too old, verifies the signature, installs silently, re-verifies.
# If the module file is missing, the inline code below does the same
# for Python only (the pre-2026-12-09 behaviour).
Write-Step 'Checking Python 3.10+'
$pythonExe = $null
$pythonVersion = $null
if ($script:DepsModuleLoaded) {
    $script:ProPyDep = $null
    Invoke-StepWithAsk -Step 'Python 3.10+' -IfContinue 'The bridge engine needs Python 3.10+ to run. Without it the server cannot start until Python is installed from python.org.' -DownloadLink 'https://www.python.org/downloads/windows/' -Action { $script:ProPyDep = Install-BilletDependency -Kind Python -Required -FailIfMissing } | Out-Null
    $pyDep = $script:ProPyDep
    if ($pyDep) { $pythonExe = $pyDep.Path; $pythonVersion = $pyDep.Version }
    if ($pythonExe) { Write-Ok "Python $pythonVersion at $pythonExe" }
} else {
$pythonCandidates = @('python', 'py')
foreach ($candidate in $pythonCandidates) {
    $cmd = Get-Command $candidate -ErrorAction SilentlyContinue
    if ($cmd) {
        $out = & $cmd.Source --version 2>&1 | Out-String
        $ver = Get-VersionFromString -Text $out
        if (Test-VersionAtLeast -Version $ver -Minimum ([version]'3.10')) {
            $pythonExe = $cmd.Source; $pythonVersion = $ver; break
        }
    }
}
if (-not $pythonExe -and (Test-Path $python312)) {
    $out = & $python312 --version 2>&1 | Out-String
    $ver = Get-VersionFromString -Text $out
    if (Test-VersionAtLeast -Version $ver -Minimum ([version]'3.10')) {
        $pythonExe = $python312; $pythonVersion = $ver
    }
}
if ($pythonExe) {
    Write-Ok "Python $pythonVersion found at $pythonExe"
} else {
    Write-Host '    Python 3.10+ not found. Downloading Python 3.12.10 from python.org...' -ForegroundColor Yellow
    $pythonInstaller = Join-Path $env:TEMP 'python-3.12.10-amd64.exe'
    $pythonDownloaded = $true
    try {
        Invoke-WebRequest -Uri $pythonUrl -OutFile $pythonInstaller -UseBasicParsing
    } catch {
        $pythonDownloaded = $false
        $dlChoice = Show-StepFailurePrompt -Step 'Python 3.12 download' -Detail "Could not download Python from $pythonUrl. Check your internet connection. Error: $($_.Exception.Message) Download it yourself from https://www.python.org/downloads/windows/" -IfContinue 'The bridge engine needs Python 3.10+ to run. Without it the server cannot start until Python is installed.' -DownloadLink 'https://www.python.org/downloads/windows/' -AllowRetry
        if ($dlChoice -eq 'Abort') { throw "Install stopped by you at step 'Python 3.12 download' (you chose Abort)." }
        if ($dlChoice -eq 'Retry') { try { Invoke-WebRequest -Uri $pythonUrl -OutFile $pythonInstaller -UseBasicParsing; $pythonDownloaded = $true } catch { Write-Warn "Python download retry also failed: $($_.Exception.Message)" } }
    }
    if ($pythonDownloaded -and (Test-Path $pythonInstaller) -and -not (Test-BilletSignedBy -Path $pythonInstaller -Publisher 'Python Software Foundation')) { $pythonDownloaded = $false }
    if ($pythonDownloaded -and (Test-Path $pythonInstaller)) {
    Write-Host '    Installing Python 3.12.10 for the current user (silent, this takes a minute)...' -ForegroundColor Yellow
    # PITFALL (v1.2.7 audit): -Wait had NO timeout - a hung Python
    # installer hung the install forever. 10 minutes, then kill it;
    # ExitCode -1 reuses the existing Ask pop-up below.
    $proc = Start-Process -FilePath $pythonInstaller -ArgumentList '/quiet', '/norestart', 'InstallAllUsers=0', 'PrependPath=1', 'Include_pip=1' -WindowStyle Hidden -PassThru
    if (-not $proc.WaitForExit(600000)) { try { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue } catch { }; Write-Warn 'Python installer timed out after 10 minutes (killed).'; $proc = [pscustomobject]@{ ExitCode = -1 } }
    if (($null -ne $proc.ExitCode) -and ($proc.ExitCode -ne 0)) {
        $dlChoice = Show-StepFailurePrompt -Step 'Python 3.12 install' -Detail "Python installer exited with code $($proc.ExitCode). Try right-clicking PowerShell and choosing 'Run as administrator', then run this installer again. Download Python yourself from https://www.python.org/downloads/windows/" -IfContinue 'The bridge engine needs Python 3.10+ to run. Without it the server cannot start until Python is installed.' -DownloadLink 'https://www.python.org/downloads/windows/'
        if ($dlChoice -eq 'Abort') { throw "Install stopped by you at step 'Python 3.12 install' (you chose Abort)." }
        Write-Warn 'Python installer failed - continuing without a verified Python. Download it from https://www.python.org/downloads/windows/ (also in manual-downloads.txt).'
        $pythonExe = $null; $pythonVersion = $null
    } else {
    Refresh-Path
    if (Test-Path $python312) { $pythonExe = $python312 } else { $pythonExe = 'python' }
    $out = & $pythonExe --version 2>&1 | Out-String
    $pythonVersion = Get-VersionFromString -Text $out
    if (-not (Test-VersionAtLeast -Version $pythonVersion -Minimum ([version]'3.10'))) {
        $dlChoice = Show-StepFailurePrompt -Step 'Python 3.10+ check' -Detail 'Python installed, but version 3.10+ could not be confirmed. Reopen PowerShell and run this installer again. Download Python 3.12 from https://www.python.org/downloads/windows/' -IfContinue 'The bridge engine needs Python 3.10+ to run. Without a confirmed version the server may fail to start.' -DownloadLink 'https://www.python.org/downloads/windows/'
        if ($dlChoice -eq 'Abort') { throw "Install stopped by you at step 'Python 3.10+ check' (you chose Abort)." }
        $pythonExe = $null; $pythonVersion = $null
    } else {
    Write-Ok "Python $pythonVersion installed."
    }
    }
    } else {
        Write-Warn 'Python was not downloaded - skipped. Download it from https://www.python.org/downloads/windows/ (also in manual-downloads.txt), install it, then re-run Setup.exe.'
    }
}
}

# --- 4. Node.js 20.9+ ------------------------------------------------------------
# SMART DEPENDENCIES: shared module - detects Node generally (PATH,
# Program Files\nodejs, registry), downloads Node 26 LTS MSI from
# nodejs.org only if missing / too old, verifies, installs silently,
# re-verifies. Inline fallback below if the module file is missing.
Write-Step 'Checking Node.js 20.9+'
$nodeExe = $null
$nodeVersion = $null
if ($script:DepsModuleLoaded) {
    $script:ProNodeDep = $null
    Invoke-StepWithAsk -Step 'Node.js 20.9+' -IfContinue 'npx (Node) runs the bridge setup and the doctor check. Without it the bridge cannot be set up until Node 26 LTS is installed from nodejs.org.' -DownloadLink 'https://nodejs.org/en/download' -Action { $script:ProNodeDep = Install-BilletDependency -Kind Node -Required -FailIfMissing } | Out-Null
    $nodeDep = $script:ProNodeDep
    if ($nodeDep) { $nodeExe = $nodeDep.Path; $nodeVersion = $nodeDep.Version }
    if ($nodeExe) { Write-Ok "Node.js $nodeVersion at $nodeExe" }
} else {
$nodeCmd = Get-Command 'node' -ErrorAction SilentlyContinue
if ($nodeCmd) {
    $out = & $nodeCmd.Source --version 2>&1 | Out-String
    $nodeVersion = Get-VersionFromString -Text $out
    if (Test-VersionAtLeast -Version $nodeVersion -Minimum ([version]'20.9')) { $nodeExe = $nodeCmd.Source }
}
if (-not $nodeExe) {
    $nodePath = Join-Path $env:ProgramFiles 'nodejs\node.exe'
    if (Test-Path $nodePath) {
        $out = & $nodePath --version 2>&1 | Out-String
        $nodeVersion = Get-VersionFromString -Text $out
        if (Test-VersionAtLeast -Version $nodeVersion -Minimum ([version]'20.9')) { $nodeExe = $nodePath }
    }
}
if ($nodeExe) {
    Write-Ok "Node.js $nodeVersion found at $nodeExe"
} else {
    Write-Host '    Node.js 20.9+ not found. Downloading Node 26 LTS MSI from nodejs.org...' -ForegroundColor Yellow
    $nodeMsi = Join-Path $env:TEMP 'node-v26.13.1-x64.msi'
    $nodeDownloaded = $true
    try {
        Invoke-WebRequest -Uri $nodeUrl -OutFile $nodeMsi -UseBasicParsing
    } catch {
        $nodeDownloaded = $false
        $dlChoice = Show-StepFailurePrompt -Step 'Node.js 26 LTS download' -Detail "Could not download Node.js from $nodeUrl. Check your internet connection. Error: $($_.Exception.Message) Download it yourself from https://nodejs.org/en/download" -IfContinue 'npx (Node) runs the bridge setup and the doctor check. Without it the bridge cannot be set up until Node 26 LTS is installed.' -DownloadLink 'https://nodejs.org/en/download' -AllowRetry
        if ($dlChoice -eq 'Abort') { throw "Install stopped by you at step 'Node.js 26 LTS download' (you chose Abort)." }
        if ($dlChoice -eq 'Retry') { try { Invoke-WebRequest -Uri $nodeUrl -OutFile $nodeMsi -UseBasicParsing; $nodeDownloaded = $true } catch { Write-Warn "Node.js download retry also failed: $($_.Exception.Message)" } }
    }
    if ($nodeDownloaded -and (Test-Path $nodeMsi) -and -not (Test-BilletSignedBy -Path $nodeMsi -Publisher 'OpenJS Foundation')) { $nodeDownloaded = $false }
    if ($nodeDownloaded -and (Test-Path $nodeMsi)) {
    Write-Host '    Installing Node.js 26 LTS (silent, this takes a minute)...' -ForegroundColor Yellow
    # PITFALL (v1.2.7 audit): -Wait had NO timeout - a hung msiexec hung
    # the install forever. 10 minutes, then kill it; ExitCode -1 reuses
    # the existing Ask pop-up below.
    $proc = Start-Process -FilePath 'msiexec.exe' -ArgumentList '/i', "`"$nodeMsi`"", '/qn', '/norestart' -PassThru
    if (-not $proc.WaitForExit(600000)) { try { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue } catch { }; Write-Warn 'Node.js installer timed out after 10 minutes (killed).'; $proc = [pscustomobject]@{ ExitCode = -1 } }
    if (($null -ne $proc.ExitCode) -and ($proc.ExitCode -ne 0)) {
        $dlChoice = Show-StepFailurePrompt -Step 'Node.js 26 LTS install' -Detail "Node.js installer exited with code $($proc.ExitCode). Try right-clicking PowerShell and choosing 'Run as administrator', then run this installer again. Download Node.js yourself from https://nodejs.org/en/download" -IfContinue 'npx (Node) runs the bridge setup and the doctor check. Without it the bridge cannot be set up.' -DownloadLink 'https://nodejs.org/en/download'
        if ($dlChoice -eq 'Abort') { throw "Install stopped by you at step 'Node.js 26 LTS install' (you chose Abort)." }
        Write-Warn 'Node.js installer failed - continuing without a verified Node. Download it from https://nodejs.org/en/download (also in manual-downloads.txt).'
        $nodeExe = $null; $nodeVersion = $null
    } else {
    Refresh-Path
    $nodeCmd = Get-Command 'node' -ErrorAction SilentlyContinue
    if (-not $nodeCmd) {
        $dlChoice = Show-StepFailurePrompt -Step 'Node.js 20.9+ check' -Detail 'Node.js installed, but node was not found on PATH afterwards. Reopen PowerShell and run this installer again. Download Node.js from https://nodejs.org/en/download' -IfContinue 'npx (Node) runs the bridge setup and the doctor check. Without node on PATH the bridge cannot be set up.' -DownloadLink 'https://nodejs.org/en/download'
        if ($dlChoice -eq 'Abort') { throw "Install stopped by you at step 'Node.js 20.9+ check' (you chose Abort)." }
        $nodeExe = $null; $nodeVersion = $null
    } else {
    $out = & $nodeCmd.Source --version 2>&1 | Out-String
    $nodeVersion = Get-VersionFromString -Text $out
    if (-not (Test-VersionAtLeast -Version $nodeVersion -Minimum ([version]'20.9'))) {
        $dlChoice = Show-StepFailurePrompt -Step 'Node.js 20.9+ check' -Detail 'Node.js installed, but version 20.9+ could not be confirmed. Download Node 26 LTS from https://nodejs.org/en/download' -IfContinue 'npx (Node) runs the bridge setup and the doctor check. Without a confirmed version the bridge setup may fail.' -DownloadLink 'https://nodejs.org/en/download'
        if ($dlChoice -eq 'Abort') { throw "Install stopped by you at step 'Node.js 20.9+ check' (you chose Abort)." }
        $nodeExe = $null; $nodeVersion = $null
    } else {
    $nodeExe = $nodeCmd.Source
    Write-Ok "Node.js $nodeVersion installed."
    }
    }
    }
    } else {
        Write-Warn 'Node.js was not downloaded - skipped. Download it from https://nodejs.org/en/download (also in manual-downloads.txt), install it, then re-run Setup.exe.'
    }
}
}
Refresh-Path

# --- 4b. FFmpeg + runtimes + optional apps (SMART DEPENDENCIES) ------------------
# FFmpeg: was warn-only before - now the installer DOWNLOADS it (winget
# Gyan.FFmpeg first, gyan.dev zip second) because the editor's beat
# detection and the MCP gateway use it. Optional: a miss never aborts.
# VC++ 2015-2022 Redist (x64) + .NET 8 Desktop Runtime: many native
# bridges need them; downloaded from Microsoft only if missing.
# Blender / ComfyUI / OBS: only when the matching component was ticked
# in Setup.exe (-NeedBlender / -NeedComfyUI / -NeedOBS / -NeedSpotify).
# Blender via winget (BlenderFoundation.Blender); ComfyUI is detect +
# official page (comfy.org/download) - its installer has no stable
# direct link, and the ~2 GB portable build only downloads with
# -AllowLargeDownloads. OBS via winget (OBSProject.OBSStudio);
# Spotify desktop via winget (SpotifyAB.SpotifyMusic) - the desktop
# app only; Premium + the one-time OAuth are still manual (see
# mcp\bridges\spotify\spotify_oauth_setup.md).
if ($script:DepsModuleLoaded) {
    Write-Step 'Checking FFmpeg (beat detection + media features)'
    $ffDep = Install-BilletDependency -Kind FFmpeg
    if ($ffDep.Ok) { Write-Ok "FFmpeg at $($ffDep.Path)" } else { Write-Warn 'FFmpeg is missing - beat detection / some media features will not work. See manual-downloads.txt in the logs folder for the official link.' }
    Write-Step 'Checking Visual C++ Redistributable + .NET Desktop Runtime'
    $vcDep = Install-BilletDependency -Kind VCRedist
    if ($vcDep.Ok) { Write-Ok 'Visual C++ 2015-2022 Redistributable (x64) present.' }
    $dotnetDep = Install-BilletDependency -Kind DotNetDesktop
    if ($dotnetDep.Ok) { Write-Ok '.NET Desktop Runtime present.' }
    if ($NeedBlender) {
        Write-Step 'Checking Blender 4.0+ (Billet MCP Gateway component)'
        $blDep = Install-BilletDependency -Kind Blender
        if ($blDep.Ok) { Write-Ok "Blender at $($blDep.Path)" } else { Add-AppMissingWarning -AppName 'Blender' }
        # BLENDER FUTURE-PROOF (v1.3.5, Fast: "future proof this so
        # users won't have to do all this"): install + enable + verify
        # the add-on, no manual steps in Blender. This PS runs BEFORE
        # the NSIS SecBlenderAddon section copies the files on a FRESH
        # install, so here it only runs if the script is already on
        # this machine (re-run / upgrade); the NSIS section runs it
        # right after copying the files on a fresh install. Either way
        # a failure is a WARNING, never an abort - the tray "Fix
        # Blender add-on" button runs the same script again later.
        $blenderFix = Join-Path $PSScriptRoot 'mcp\Install-Billet-Blender-Addon.ps1'
        if (Test-Path $blenderFix) {
            try {
                $fixProc = Start-Process -FilePath "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$blenderFix`"", '-NonInteractive' -PassThru -NoNewWindow -ErrorAction Stop
                if (-not $fixProc.WaitForExit(300000)) { try { Stop-Process -Id $fixProc.Id -Force -ErrorAction SilentlyContinue } catch { }; Write-Warn 'Blender add-on install timed out after 5 minutes (killed) - run it yourself: right-click the Billet tray icon > Fix Blender add-on, or double-click mcp\Install-Billet-Blender-Addon.ps1 (close Blender first).' }
                elseif ($fixProc.ExitCode -eq 0) { Write-Ok 'Blender add-on installed + enabled + verified - open Blender and its 127.0.0.1:9877 server starts itself, no manual steps in Blender.' }
                else { Write-Warn "Blender add-on install finished with exit code $($fixProc.ExitCode) - see logs\blender-addon-install-*.log for the real reason. Fix it with one click later: right-click the Billet tray icon > Fix Blender add-on. Blender control is NOT claimed working until blender_status shows live_addon true." }
            } catch { Write-Warn "Blender add-on install could not run ($($_.Exception.Message)) - run mcp\Install-Billet-Blender-Addon.ps1 yourself (close Blender first), or use the tray Fix Blender add-on button." }
        } else {
            Write-Host '    [INFO] Blender add-on install script is not on this machine yet (fresh install - the Setup.exe Blender section runs it after copying the files).' -ForegroundColor DarkGray
        }
    }
    if ($NeedComfyUI) {
        Write-Step 'Checking ComfyUI (Billet MCP Gateway component)'
        $cuDep = Install-BilletDependency -Kind ComfyUI -AllowLargeDownloads:$AllowLargeDownloads
        if ($cuDep.Ok) { Write-Ok "ComfyUI at $($cuDep.Path)" } else { Add-AppMissingWarning -AppName 'ComfyUI' }
        # COMFYUI PORT FIX (v1.2.7, Fast: ComfyUI pops up "port 8000 in
        # use"): Comfy Desktop defaults to port 8000, which is Billet
        # Pro (pythonw.exe - CORRECT, never kill it, never move it).
        # ComfyUI must use 8188. Run the fix script if it is already
        # on this machine (re-run / standalone PS); on a FRESH install
        # the NSIS SecComfyUI section runs it right after copying the
        # files, because this PS runs before that section. The fix
        # script never touches port 8000 and refuses while Comfy
        # Desktop is running (it would overwrite the edit on exit).
        $comfyFix = Join-Path $PSScriptRoot 'mcp\bridges\comfyui\Fix-ComfyUI-Port-8188.ps1'
        if (Test-Path $comfyFix) {
            try {
                $fixProc = Start-Process -FilePath "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$comfyFix`"", '-NonInteractive' -PassThru -NoNewWindow -ErrorAction Stop
                if (-not $fixProc.WaitForExit(120000)) { try { Stop-Process -Id $fixProc.Id -Force -ErrorAction SilentlyContinue } catch { }; Write-Warn 'ComfyUI port fix timed out after 2 minutes (killed) - run it yourself: double-click Fix-ComfyUI-Port-8188.bat in mcp\bridges\comfyui (close Comfy Desktop first).' }
                elseif ($fixProc.ExitCode -eq 0) {
                    Write-Ok 'ComfyUI port fix applied - ComfyUI now uses port 8188, port 8000 stays Billet MCP Suite.'
                    # v1.3.5: exit 0 only proves the config was EDITED -
                    # check whether ComfyUI actually ANSWERS on 8188 now.
                    # It will NOT answer if Comfy Desktop is not running
                    # yet (normal on a fresh install) - that is an honest
                    # INFO, not a failure: start ComfyUI and it uses 8188.
                    $cuUp = $false
                    try { $tc = New-Object System.Net.Sockets.TcpClient; $ar = $tc.BeginConnect('127.0.0.1', 8188, $null, $null); if ($ar.AsyncWaitHandle.WaitOne(2000)) { $tc.EndConnect($ar); $cuUp = $true }; $tc.Close() } catch { }
                    if ($cuUp) { Write-Ok 'ComfyUI is answering on port 8188 - the gateway can connect to it.' }
                    else { Write-Host '    [INFO] ComfyUI is not running yet - start (or restart) Comfy Desktop and it will use port 8188 (config fixed). The gateway connects on 127.0.0.1:8188 once it is up.' -ForegroundColor DarkGray }
                }
                elseif ($fixProc.ExitCode -eq 2) { Write-Warn 'ComfyUI port fix skipped - Comfy Desktop is still running. Close Comfy Desktop completely, then double-click Fix-ComfyUI-Port-8188.bat in mcp\bridges\comfyui.' }
                else { Write-Warn 'ComfyUI port fix could not edit a config file (exit code 3) - do the 3-click manual fix in Comfy Desktop: Builds > ComfyUI > Startup arguments > --port 8188, "If port is busy" = Ask what to do. Never click "Use next available port" and never kill pythonw.exe.' }
            } catch { Write-Warn "ComfyUI port fix could not run ($($_.Exception.Message)) - run Fix-ComfyUI-Port-8188.bat yourself (close Comfy Desktop first)." }
        } else {
            Write-Host '    [INFO] ComfyUI port fix script is not on this machine yet (fresh install - the Setup.exe ComfyUI section runs it after copying the files).' -ForegroundColor DarkGray
        }
    }
    if ($NeedOBS) {
        Write-Step 'Checking OBS Studio'
        $obsDep = Install-BilletDependency -Kind OBS
        if ($obsDep.Ok) { Write-Ok "OBS Studio at $($obsDep.Path)" } else { Add-AppMissingWarning -AppName 'OBS Studio' }
    }
    if ($NeedSpotify) {
        Write-Step 'Checking Spotify (desktop app)'
        $spDep = Install-BilletDependency -Kind Spotify
        if ($spDep.Ok) { Write-Ok "Spotify at $($spDep.Path)" } else { Add-AppMissingWarning -AppName 'Spotify' }
        Write-Step 'Spotify: desktop app only - Premium + one-time OAuth still needed'
        Write-Warn 'The installer can only put the Spotify desktop app on the machine. Playback control still needs Spotify Premium and the one-time OAuth: create a developer app, then run mcp\bridges\spotify\spotify_auth.py on the tower (see mcp\bridges\spotify\spotify_oauth_setup.md).'
    }
    Write-BilletDependencyReport -LogsDir $script:installLogsDir | Out-Null
} else {
    Write-Step 'Checking ffmpeg (optional)'
    if (Get-Command 'ffmpeg' -ErrorAction SilentlyContinue) {
        Write-Ok 'ffmpeg found.'
    } else {
        Write-Warn 'ffmpeg was not found. The bridge can still start without it, but some media features need it. Install it later from https://ffmpeg.org/download.html (or: winget install Gyan.FFmpeg).'
    }
}

# v1.3.5: detect-only check of all 12 apps (warn-only, never a failure).
# A missing app gets its warning + official link in manual-downloads.txt
# and the install carries on - see Test-AllBilletApps above.
try { Test-AllBilletApps } catch { Write-Warn "The 12-app check could not run ($($_.Exception.Message)) - continuing; missing apps are still listed in manual-downloads.txt by their own sections." }

function New-FixedToken {
    # Strong random token, 48 chars from a URL-safe alphabet.
    # PS 5.1-COMPATIBLE (2026-12-09, second failure): RandomNumberGenerator::Fill
    # does not exist in .NET Framework 4.x / Windows PowerShell 5.1 (it is
    # .NET Core / 5+ only) and threw MethodNotFound, exit 1. Create() +
    # GetBytes() exists in .NET Framework 4.x AND in .NET Core / PS 7.
    $alphabet = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_'.ToCharArray()
    $bytes = New-Object byte[] 48
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    $chars = foreach ($b in $bytes) { $alphabet[$b % $alphabet.Length] }
    return (-join $chars)
}

function Protect-TokenFile {
    param([string]$Path)
    try {
        # User-only permissions via .NET ACL - PS 5.1 compatible.
        # The old icacls call used "$env:USERNAME:(R,W)", which icacls
        # rejects (TerminatingError, caught as a WARN). icacls also
        # writes to stderr, which $ErrorActionPreference='Stop' turns
        # into a terminating error in PS 5.1. .NET ACL has neither
        # problem, and works in PS 5.1 and PS 7.
        $currentUser = $null
        try { $currentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name } catch { }
        if (-not $currentUser) { $currentUser = $env:USERNAME }
        $acl = Get-Acl -Path $Path -ErrorAction Stop
        $acl.SetAccessRuleProtection($true, $false)
        $rule = New-Object System.Security.AccessControl.FileSystemAccessRule($currentUser, 'Read,Write', 'Allow')
        $acl.SetAccessRule($rule)
        Set-Acl -Path $Path -AclObject $acl -ErrorAction Stop
    } catch {
        Write-Warn 'Could not lock the token file down to user-only permissions. The token still works, it is just a normal file.'
    }
}

# --- 5b. Fixed token: generate ONCE, reuse forever --------------------------------
$fixedTokenEnabled = -not $NoFixedToken
if ($fixedTokenEnabled) {
    Write-Step 'Fixed token (so Muse connects automatically)'
    # PITFALL (v1.2.7 audit): a token file that EXISTS but is EMPTY (or
    # a few bytes - an interrupted write) used to count as "reusing it",
    # and the server then had no usable fixed token. Require 20+ chars.
    $existingToken = $null
    if (Test-Path $tokenFile) { try { $existingToken = (Get-Content -Path $tokenFile -Raw -ErrorAction Stop).Trim() } catch { $existingToken = $null } }
    if ($existingToken -and ($existingToken.Length -ge 20)) {
        Write-Ok 'A fixed token already exists - reusing it (never regenerated on re-install).'
    } else {
        if (Test-Path $tokenFile) { Write-Warn 'Fixed token file exists but is empty or too short (interrupted write?) - generating a fresh one and saving it.' }
        $newToken = New-FixedToken
        if ((Test-Path $serverPy) -and (Test-Path $venvPython)) {
            New-Item -ItemType Directory -Force -Path $mcpRoot | Out-Null
            Set-Content -Path $tokenFile -Value $newToken -NoNewline -Encoding Ascii
            Protect-TokenFile -Path $tokenFile
        } else {
            # v1.3.15 FRESH-MACHINE FIX (mini test 2026-12-16): creating
            # $mcpRoot\.mcp-token here made the bridge folder NON-MANAGED
            # before setup ran; setup then stalled/refused and the step
            # was skipped after a 5-minute no-progress kill. On a fresh
            # machine the token now waits in the logs backup and is
            # restored into the managed folder after setup (existing
            # Restore-BridgeTokenBackup paths). Never print the value.
            $deferDir = $script:installLogsDir; if (-not $deferDir) { $deferDir = $env:TEMP }
            New-Item -ItemType Directory -Force -Path $deferDir | Out-Null
            $deferFile = Join-Path $deferDir '.mcp-token.bak'
            Set-Content -Path $deferFile -Value $newToken -NoNewline -Encoding Ascii
            $script:BridgeTokenBackup = $deferFile
            Write-Host '    [deferred] Bridge not installed yet - fixed token held safely in the logs backup and restored after bridge setup, so setup sees a clean folder.' -ForegroundColor Yellow
        }
        Write-Ok 'Fixed token created and saved on this machine only. Send it to Muse ONCE (from the tray status window) - after that Muse connects automatically and you do not need to send it again.'
        Write-Host '    (The token itself is never printed here. Find it in the tray status window, with the Copy Token button.)' -ForegroundColor Yellow
    }
} else {
    Write-Host "`n==> Fixed token disabled (you used -NoFixedToken). The server will generate a new token each start - send the fresh one to Muse every time." -ForegroundColor Yellow
}

# --- Bridge venv health + repair (v1.3.11, 2026-12-11) ---------------------------
# ROOT CAUSE of Fast's port-8000 failures: the bridge venv existed
# (server.py + venv\Scripts\python.exe both present) but its
# site-packages held ONLY pip - no mcp, no anyio, nothing. server.py died
# at import (src/utils/mcp_stdio.py line 8: import anyio) with
# ModuleNotFoundError: No module named 'anyio', exit code 1. File
# existence is NOT proof the venv works - only an import probe is.
# The repair is upstream install.py's own install_dependencies, run
# against the existing venv (no venv rebuild, no npx re-run):
#   pip install "mcp[cli]>=1.30,<2"
#   pip install -r requirements.txt   (pyaaf2 + the same mcp pin)
# The <2 pin is load-bearing: SDK 2.x dropped mcp.server.fastmcp, which
# src/server.py imports. Needs internet; a few minutes on a first repair.
function Test-BridgeVenv {
    # $true when the venv Python can import the two modules server.py
    # needs first (mcp.server.fastmcp + anyio). $false when the venv
    # Python is missing, the import fails, or the probe hangs (>30 s).
    param([string]$VenvPython = $venvPython)
    if (-not (Test-Path $VenvPython)) { return $false }
    try {
        # v1.3.12: -c code double-quoted (PS 5.1 Start-Process does not quote list args; the old probe ran
        # python -c import ... as split words, always exit 1) + handle cached so ExitCode is real.
        $proc = Start-Process -FilePath $VenvPython -ArgumentList '-c', '"import mcp.server.fastmcp, anyio"' -NoNewWindow -PassThru -ErrorAction Stop
        $null = $proc.Handle
        if (-not $proc.WaitForExit(30000)) {
            try { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue } catch { }
            return $false
        }
        return ($proc.ExitCode -eq 0)
    } catch { return $false }
}

function Invoke-VenvPip {
    # Runs the venv pip with the given arguments, hidden, with a timeout.
    # Returns the exit code, or $null when pip is missing, could not
    # start, or timed out. Stdout/stderr go to temp files so a failure
    # can show the real pip error instead of a bare exit code.
    # v1.3.13: runs "<venv python> -m pip", NOT venv\Scripts\pip.exe. pip.exe is a
    # launcher with the venv's ORIGINAL python path baked in, so after the installer
    # moves the venv (trailing-space folder repair) pip.exe dies with "Fatal error in
    # launcher" and the repair failed on exactly the tower history that needed it.
    # Args with spaces are quoted: PS 5.1 Start-Process does not quote list items, so
    # -r <path under a user name with a space> was split into two words.
    param([string]$VenvPython = $venvPython, [string[]]$PipArgs, [int]$TimeoutSeconds = 600, [string]$Module = 'pip')
    if (-not (Test-Path $VenvPython)) { return $null }
    $outLog = Join-Path $env:TEMP 'billet-install-venv-pip-out.log'
    $errLog = Join-Path $env:TEMP 'billet-install-venv-pip-err.log'
    $argList = @('-m', $Module) + @($PipArgs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } })
    try {
        $proc = Start-Process -FilePath $VenvPython -ArgumentList $argList -NoNewWindow -PassThru -RedirectStandardOutput $outLog -RedirectStandardError $errLog -ErrorAction Stop
        $null = $proc.Handle  # v1.3.12: cache the handle so ExitCode is not $null on PS 5.1
    } catch { return $null }
    if (-not $proc.WaitForExit($TimeoutSeconds * 1000)) {
        try { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue } catch { }
        return $null
    }
    return $proc.ExitCode
}

function Get-VenvPipErrorTail {
    # Last non-empty lines of the pip error log, for a plain-language
    # failure message. Empty string when there is nothing to show.
    param([int]$Lines = 5)
    $errLog = Join-Path $env:TEMP 'billet-install-venv-pip-err.log'  # v1.3.13: own name, the tray keeps billet-venv-pip-*
    if (-not (Test-Path $errLog)) { return '' }
    $lines = @(Get-Content $errLog -ErrorAction SilentlyContinue | Where-Object { $_.Trim() -ne '' } | Select-Object -Last $Lines)
    if ($lines.Count -eq 0) { return '' }
    return ($lines -join ' | ')
}

function Repair-BridgeVenv {
    # Installs the bridge's Python packages into an existing venv whose
    # files exist but whose site-packages is empty/broken. THROWS on
    # failure (with the real pip reason) so the caller's Retry /
    # Continue / Abort prompt can offer it; returns nothing on success.
    # Verifies with the import probe afterwards - a pip exit 0 that
    # still cannot import is still a failure, not a success.
    param([string]$VenvPython = $venvPython, [string]$BridgeRoot = $mcpRoot)
    if (-not (Test-Path $VenvPython)) {
        throw "Bridge venv repair: the venv Python is missing ($VenvPython) - the venv itself is broken, not just empty. Full bridge setup is needed (rename the davinci-resolve-mcp folder aside and re-run the installer)."
    }
    # v1.3.13: no pip.exe check (pip runs as python -m pip). If the pip module itself
    # is gone, restore it with ensurepip before giving up.
    if ((Invoke-VenvPip -VenvPython $VenvPython -PipArgs @('--version') -TimeoutSeconds 60) -ne 0) {
        $null = Invoke-VenvPip -VenvPython $VenvPython -Module 'ensurepip' -PipArgs @('--upgrade') -TimeoutSeconds 300
        if ((Invoke-VenvPip -VenvPython $VenvPython -PipArgs @('--version') -TimeoutSeconds 60) -ne 0) {
            throw "Bridge venv repair: pip is missing from the venv and ensurepip could not restore it. Full bridge setup is needed (rename the davinci-resolve-mcp folder aside and re-run the installer)."
        }
    }
    Write-Host '    [venv-repair] Bridge venv is missing its Python packages - installing them now (needs internet, a few minutes)...' -ForegroundColor Yellow
    $code = Invoke-VenvPip -VenvPython $VenvPython -PipArgs @('install', 'mcp[cli]>=1.30,<2')
    if ($code -ne 0) {
        $why = Get-VenvPipErrorTail
        if ($null -eq $code) { $why = 'pip install timed out after 10 minutes or could not start - check your internet connection' }
        elseif ($why -eq '') { $why = "pip install exited with code $code (no error text captured)" }
        throw "Bridge venv repair: pip install mcp[cli]>=1.30,<2 failed. $why"
    }
    Write-Host '    [venv-repair] mcp[cli] installed.' -ForegroundColor Green
    $reqFile = Join-Path $BridgeRoot 'requirements.txt'
    if (Test-Path $reqFile) {
        $code = Invoke-VenvPip -VenvPython $VenvPython -PipArgs @('install', '-r', $reqFile)
        if ($code -ne 0) {
            $why = Get-VenvPipErrorTail
            if ($null -eq $code) { $why = 'pip install timed out after 10 minutes or could not start - check your internet connection' }
            elseif ($why -eq '') { $why = "pip install exited with code $code (no error text captured)" }
            throw "Bridge venv repair: pip install -r requirements.txt failed. $why"
        }
        Write-Host '    [venv-repair] requirements.txt installed.' -ForegroundColor Green
    } else {
        Write-Host '    [venv-repair] No requirements.txt in the bridge folder - skipping that step (mcp[cli] is the one server.py needs).' -ForegroundColor DarkGray
    }
    if (-not (Test-BridgeVenv -VenvPython $VenvPython)) {
        throw 'Bridge venv repair: pip reported success but the import probe still fails (import mcp.server.fastmcp, anyio) - the venv is still broken. Re-run the installer and choose Retry, or rename the davinci-resolve-mcp folder aside and let setup rebuild it.'
    }
}

# --- 6. Studio Billet MCP Suite bridge setup (SKIP if already installed) --------------
# v1.2.4 BRIDGE FIX (2026-12-10, Fast's tower, v1.2.3 install-001.log):
# The bridge was ALREADY working (token tested 2026-12-09, initialize 200,
# DaVinciResolveMCP 5.14.34, Bay 8 Anime v2 built live through it), yet
# the installer said "Bridge not found yet" and ran npx setup, which
# exited 1 with NO output at all in the log. Two causes:
#   1. Detection was one narrow check: server.py AND venv python must
#      both exist. If either is missing (partial folder, uninstall
#      removed it, venv moved aside) it re-ran the whole setup even
#      when a server was already answering on port 8000.
#   2. The setup output was swallowed: `& npx ...` writes to the native
#      console, and Start-Transcript in PS 5.1 does NOT capture native
#      executable output - so the log showed the throw "check the
#      messages above" with no messages above. Now setup runs through
#      cmd /c with stdout/stderr redirected to bridge-setup.log, and the
#      captured output (last 80 lines) is printed into the transcript,
#      so the real error is always in the log.
# v1.2.6 DEFERRED-CHECK RULE (2026-12-10, Fast: "i don't like that
# davinci has to be open to install"): upstream setup wants Studio
# RUNNING for its connection check (docs: "Make sure DaVinci Resolve
# Studio is running, then: npx davinci-resolve-mcp setup") - but NO
# host app needs to be open at install time, for ANY Billet software.
# If Studio is closed, the installer installs the bridge files anyway
# and DEFERS the connection check to first tray start: no pop-up, no
# failure, no Retry/Continue/Abort for this. A non-zero setup exit
# with the files present while Studio is closed is the same deferral
# (the connection check was the only thing that could fail), and a
# marker file (bridge-check-deferred.txt) records it for the tray.
Write-Step 'Checking Studio Billet MCP Suite bridge'
$script:BridgeSkipped = $false
$script:BridgeCheckDeferred = $false
$script:BridgeCheckDeferred = $false
$script:BridgeCheckDeferred = $false
# v1.2.8 TRAILING-SPACE RECOVERY: a v1.2.7 run may have installed
    # into 'davinci-resolve-mcp ' (trailing space). Move those files to
    # the correct folder FIRST, so the checks below see them.
    Repair-BridgeSpaceFolder -ParentDir $localAppData -CorrectRoot $mcpRoot | Out-Null
$serverPyExists = Test-Path $serverPy
$venvPyExists = Test-Path $venvPython
$tokenExists = Test-Path $tokenFile
$serverResponding = Test-ServerResponding
Write-Host "    [check] Bridge server file: $serverPy - $(if ($serverPyExists) { 'FOUND' } else { 'missing' })" -ForegroundColor DarkGray
Write-Host "    [check] Bridge venv Python: $venvPython - $(if ($venvPyExists) { 'FOUND' } else { 'missing' })" -ForegroundColor DarkGray
Write-Host "    [check] Fixed token file: $tokenFile - $(if ($tokenExists) { 'FOUND' } else { 'missing' })" -ForegroundColor DarkGray
Write-Host "    [check] Server responding on port $($script:BridgePort): $(if ($serverResponding) { 'YES - a server is already running' } else { 'no' })" -ForegroundColor DarkGray
$alreadyInstalled = $serverPyExists -and $venvPyExists
if ($alreadyInstalled -and -not $serverResponding) {
    # v1.3.11 VENV HEALTH: files existing does NOT mean the venv works.
    # Fast's tower (2026-12-11) had server.py + venv Python present with
    # an EMPTY site-packages (only pip) - the server died on start with
    # ModuleNotFoundError: No module named 'anyio', and every re-install
    # skipped setup because of this gate. Probe the import; repair the
    # venv instead of skipping when it fails. A working server is never
    # touched (the probe only runs when nothing is responding).
    if (-not (Test-BridgeVenv)) {
        Write-Warn 'Bridge files exist, but the venv cannot import its Python packages - the server would die at once on start. Repairing the venv instead of skipping setup.'
        $venvRepaired = Invoke-StepWithAsk -Step 'Bridge venv repair (missing Python packages)' -IfContinue 'Without its Python packages the bridge server cannot start, so the tray cannot start a server and Muse cannot connect until the venv is repaired. Everything else in this install still finishes.' -DownloadLink 'https://pypi.org/project/mcp/' -Action { Repair-BridgeVenv }
        if ($venvRepaired) { Write-Ok 'Bridge venv repaired - import probe passes. Skipping full setup.' }
        else { $alreadyInstalled = $false }
    }
}
if ($alreadyInstalled -or $serverResponding) {
    if ($alreadyInstalled) { Write-Ok "Bridge already installed at $mcpRoot - skipping setup (no reinstall)." }
    if ($serverResponding) { Write-Ok "A server is already responding on port $($script:BridgePort) - skipping setup (no reinstall, working server left alone)." }
    Write-Ok "Server file: $serverPy"
    Write-Ok "Bridge Python (venv, NOT the system Python): $venvPython"
    if (-not $alreadyInstalled) { Write-Warn "Bridge files are incomplete but a server is answering on port $($script:BridgePort) - the running server is the proof it works. Setup skipped; the file checks in the summary will still list what is missing." }
} else {
    Write-Host '    Bridge not found yet. Running the one-time setup (this downloads the bridge and builds its own Python environment - it can take a few minutes)...' -ForegroundColor Yellow
    $studioRunning = @(Get-Process -Name 'Resolve' -ErrorAction SilentlyContinue).Count -gt 0
    if (-not $studioRunning) {
        # DEFERRED, not failed, not a pop-up: the bridge files install
        # now, the Studio connection check runs on first tray start
        # (the tray tests port 8000 when it starts).
        Write-Host '    [DEFERRED] Studio is not running - the Studio connection check is deferred, not failed. Bridge files install now; the check runs on first tray start.' -ForegroundColor Yellow
        $script:BridgeCheckDeferred = $true
    }
    $script:BridgeSetupLog = $null
    # v1.2.5 PARTIAL-FOLDER REPAIR (2026-12-10, Fast's tower, v1.2.4 install-002.log):
    # The bridge folder was a partial leftover: token file FOUND, but
    # server.py and venv Python MISSING, port 8000 silent. npx setup
    # then refused with: "Refusing to update non-managed directory:
    # ...\davinci-resolve-mcp - Set DAVINCI_RESOLVE_MCP_INSTALL_ROOT
    # to an empty directory or an existing davinci-resolve-mcp install."
    # So, before setup runs, back the token up (never lose it), then:
    #   (a) run setup once with DAVINCI_RESOLVE_MCP_INSTALL_ROOT set
    #       to the existing folder, exactly as its own error message
    #       instructs - that is the "existing install" path;
    #   (b) if setup still refuses, rename the partial folder aside
    #       to davinci-resolve-mcp.old-<timestamp> (never delete it),
    #       run setup into a clean empty folder, then restore the
    #       backed-up token over any new one, so Muse keeps connecting
    #       with the token Fast already sent.
    # npm EPERM cleanup warnings in bridge-setup.log are NOT fatal and
    # are ignored - only the exit code and the server files matter.
    # v1.3.15: do NOT null BridgeTokenBackup here - on a fresh machine it
    # already points at the deferred fixed token (step 5b); nulling it
    # lost the token restore (fresh test 2026-12-16, token file missing).
    if (-not $script:BridgeTokenBackup) { $script:BridgeTokenBackup = $null }
    $script:BridgeOldFolder = $null
    $logsDir0 = $script:installLogsDir; if (-not $logsDir0) { $logsDir0 = $env:TEMP }
    if ((Test-Path $mcpRoot) -and -not ((Test-Path $serverPy) -and (Test-Path $venvPython))) {
        Write-Warn "Partial bridge folder found at $mcpRoot (server.py / venv Python missing) - setup would refuse it as non-managed. Backing up the fixed token first, then repairing."
        $tokBak0 = Backup-BridgeToken -TokenFile $tokenFile -LogsDir $logsDir0; if ($tokBak0) { $script:BridgeTokenBackup = $tokBak0 }
    }
    $bridgeOk = Invoke-StepWithAsk -Step 'Bridge setup (davinci-resolve-mcp setup)' -DownloadLink 'https://github.com/samuelgursky/davinci-resolve-mcp' -IfContinue 'The bridge server files will be missing, so the tray cannot start a server and Muse cannot connect until you run the bridge setup yourself (open PowerShell and run: npx -y davinci-resolve-mcp setup --clients manual - Studio does not need to be open). Everything else in this install still finishes.' -Action {
        $npxCmd = Get-Command 'npx' -ErrorAction SilentlyContinue
        if (-not $npxCmd) { throw 'npx was not found even though Node.js is installed. Reopen PowerShell and run this installer again.' }
        $logsDir = $script:installLogsDir; if (-not $logsDir) { $logsDir = $env:TEMP }
        $script:BridgeSetupLog = Join-Path $logsDir 'bridge-setup.log'
        Write-Host '    Bridge setup output is captured to bridge-setup.log (npx output never reaches the transcript in PS 5.1, so it is captured to a file and printed here).' -ForegroundColor DarkGray
        # v1.3.15 FRESH-MACHINE FIX: a partial/non-managed folder (token
        # and/or tray files only, no server.py+venv) is moved aside
        # BEFORE the first setup attempt. Attempting setup into it
        # first is what stalled 5 minutes on the mini (2026-12-16).
        # Nothing is deleted; token backup above is restored after.
        if ((Test-Path $mcpRoot) -and -not ((Test-Path $serverPy) -and (Test-Path $venvPython))) {
            $existing = @(Get-ChildItem -LiteralPath $mcpRoot -Force -ErrorAction SilentlyContinue)
            if ($existing.Count -gt 0) {
                if (-not $script:BridgeTokenBackup) { $script:BridgeTokenBackup = Backup-BridgeToken -TokenFile $tokenFile -LogsDir $logsDir }
                $stamp0 = Get-Date -Format 'yyyyMMddHHmmss'
                $old0 = "$mcpRoot.old-$stamp0"
                try {
                    Rename-Item -Path $mcpRoot -NewName (Split-Path $old0 -Leaf) -ErrorAction Stop
                    $script:BridgeOldFolder = $old0
                    Write-Host "    [OK] Partial bridge folder moved aside to $old0 before setup (nothing deleted; tray files are reinstalled after setup)." -ForegroundColor Green
                } catch {
                    throw "Could not move the partial bridge folder $mcpRoot aside ($($_.Exception.Message)). Rename it yourself, then re-run this installer. Nothing was deleted. Full setup output: $script:BridgeSetupLog"
                }
            }
            try { New-Item -ItemType Directory -Force -Path $mcpRoot | Out-Null } catch { }
        }
        # Attempt (a): clean/existing managed folder as the install root.
        $attempt = Invoke-BridgeSetupAttempt -InstallRoot $mcpRoot -LogsDir $logsDir -BridgeSetupLog $script:BridgeSetupLog -ServerPy $serverPy -VenvPython $venvPython
        $setupLines = $attempt.Lines
        $exitDisplay = Get-ExitCodeDisplay -Code $attempt.ExitCode -Blank $attempt.ExitCodeBlank
        if (-not $attempt.FilesExist) {
            # Setup may have just created the trailing-space folder.
            # Only count it as success if the files actually landed in
            # the CORRECT folder afterwards - a failed move must not
            # turn into a success claim with files still in the space
            # folder, or the tray would look in the normal folder and
            # find nothing.
            if (Repair-BridgeSpaceFolder -ParentDir $localAppData -CorrectRoot $mcpRoot) { $attempt.FilesExist = $true }
            else { $attempt.FilesExist = (Test-Path $serverPy) -and (Test-Path $venvPython) }
        }
        $venvOk = $true
        if ($attempt.FilesExist) {
            # v1.3.11: "Setup complete!" + files existing is NOT proof the
            # venv works - setup can finish with a bare venv (the same
            # trap that broke Fast's tower: only pip in site-packages).
            # Probe the import; repair instead of claiming success.
            if (-not (Test-BridgeVenv)) {
                Write-Warn 'Bridge setup finished but the venv still cannot import its Python packages - repairing the venv now (same packages setup should have installed).'
                try { Repair-BridgeVenv; Write-Ok 'Bridge venv repaired - import probe passes.' }
                catch {
                    $venvOk = $false
                    Write-Warn "Bridge venv repair failed ($($_.Exception.Message)) - the server will still die on start. Re-run this installer and choose Retry, or run Repair-Billet-Bridge-Venv.ps1 from the Billet scripts folder."
                }
            }
        }
        if ($attempt.SetupComplete -and $attempt.FilesExist -and $venvOk) {
            Write-Ok "Bridge setup complete (verified: 'Setup complete!' in the output AND server.py + venv Python exist; exit code was $exitDisplay - npm EPERM cleanup warnings are not fatal)."
            Restore-BridgeTokenBackup -Backup $script:BridgeTokenBackup -TokenFile $tokenFile
            return
        }
        if ($attempt.FilesExist -and $attempt.ExitCodeBlank -and $venvOk) {
            Write-Ok "Bridge setup complete (verified: server.py + venv Python exist; exit code was blank - Windows did not report one, files are the proof)."
            Restore-BridgeTokenBackup -Backup $script:BridgeTokenBackup -TokenFile $tokenFile
            return
        }
        if ($attempt.SetupComplete -and -not $attempt.FilesExist) {
            Write-Host '    [FAIL] Setup printed "Setup complete!" but produced NO bridge files.' -ForegroundColor Red
            Write-Host (Get-BridgeFolderReport -ParentDir $localAppData -CorrectRoot $mcpRoot)
            Write-Host '    [setup] Last 30 lines of bridge-setup.log (full output is in the log file):' -ForegroundColor DarkGray
            if ($setupLines.Count -gt 0) { $setupLines | Select-Object -Last 30 | ForEach-Object { Write-Host "    [setup] $_" } }
            throw "davinci-resolve-mcp setup printed 'Setup complete!' but server.py / venv Python are missing from every candidate folder (normal, trailing-space, and .old). Possible causes: the install root it used was not $mcpRoot (check the [setup] Install root line above - brackets show any trailing space), or it only wrote MCP client configs and skipped building the venv, or the venv build failed silently after printing complete. Full setup output: $script:BridgeSetupLog"
        }
        if (($attempt.ExitCode -eq 0) -and (Test-Path $serverPy) -and (Test-Path $venvPython) -and $venvOk) {
            Write-Ok 'Bridge setup complete.'
            Restore-BridgeTokenBackup -Backup $script:BridgeTokenBackup -TokenFile $tokenFile
            return
        }
        if ($attempt.ExitCode -eq 0) {
            Write-Host (Get-BridgeFolderReport -ParentDir $localAppData -CorrectRoot $mcpRoot)
            throw "Setup exited with code 0, but the server file or venv Python is still missing at $mcpRoot. Run 'npx davinci-resolve-mcp doctor' to see what is missing. Full setup output: $script:BridgeSetupLog"
        }
        if ($attempt.FilesExist -and (-not $studioRunning) -and $venvOk) {
            # Files are installed but setup did not report a clean success
            # (non-zero or blank exit code, no 'Setup complete!' marker) -
            # the failure was most likely only its Studio connection
            # check, and Studio is closed. Deferred to first tray start,
            # not a failure, not a pop-up.
            Write-Host "    [DEFERRED] Bridge files are installed but setup reported exit code $exitDisplay with no 'Setup complete!' marker - only its Studio connection check can have failed, and Studio is closed. Check deferred to first tray start." -ForegroundColor Yellow
            $script:BridgeCheckDeferred = $true
            Restore-BridgeTokenBackup -Backup $script:BridgeTokenBackup -TokenFile $tokenFile
            Write-Ok 'Bridge files installed (Studio connection check deferred).'
            return
        }
        if (-not $attempt.Refused) {
            $realError = $attempt.RealError
            if (-not $realError) { $realError = '(no real error line in the output - the last lines were only npm warnings - see bridge-setup.log)' }
            Write-Host (Get-BridgeFolderReport -ParentDir $localAppData -CorrectRoot $mcpRoot)
            throw "davinci-resolve-mcp setup exited with code $exitDisplay. Real error: $realError Full output: $script:BridgeSetupLog"
        }
        # Attempt (b): setup still refuses the folder as non-managed.
        # Rename it aside (never delete - the old token and any other
        # files stay recoverable), then run setup into a clean folder.
        Write-Warn "Setup refused the existing folder as non-managed. Renaming it aside and running setup into a clean folder."
        if (-not $script:BridgeTokenBackup) { $script:BridgeTokenBackup = Backup-BridgeToken -TokenFile $tokenFile -LogsDir $logsDir }
        $stamp = Get-Date -Format 'yyyyMMddHHmmss'
        $oldFolder = "$mcpRoot.old-$stamp"
        try {
            if (Test-Path $mcpRoot) { Rename-Item -Path $mcpRoot -NewName (Split-Path $oldFolder -Leaf) -ErrorAction Stop }
        } catch {
            throw "Could not rename the partial bridge folder $mcpRoot aside ($($_.Exception.Message)). Delete or rename it yourself, then re-run this installer. Your old folder was NOT deleted. Full setup output: $script:BridgeSetupLog"
        }
        $script:BridgeOldFolder = $oldFolder
        Write-Host "    [OK] Partial folder moved aside to $oldFolder (nothing deleted)." -ForegroundColor Green
        try { New-Item -ItemType Directory -Force -Path $mcpRoot | Out-Null } catch { }
        $attempt2 = Invoke-BridgeSetupAttempt -InstallRoot $mcpRoot -LogsDir $logsDir -BridgeSetupLog $script:BridgeSetupLog -ServerPy $serverPy -VenvPython $venvPython
        $setupLines = $attempt2.Lines
        $venvOk2 = $true
        if ($attempt2.FilesExist) {
            # v1.3.11: same bare-venv trap as attempt 1 - probe and repair
            # instead of claiming success (or a deferred check) on files alone.
            if (-not (Test-BridgeVenv)) {
                Write-Warn 'Bridge setup finished after the clean-folder retry but the venv still cannot import its Python packages - repairing the venv now.'
                try { Repair-BridgeVenv; Write-Ok 'Bridge venv repaired - import probe passes.' }
                catch {
                    $venvOk2 = $false
                    Write-Warn "Bridge venv repair failed ($($_.Exception.Message)) - the server will still die on start. Re-run this installer and choose Retry, or run Repair-Billet-Bridge-Venv.ps1 from the Billet scripts folder."
                }
            }
        }
        if (($attempt2.ExitCode -ne 0) -and (Test-Path $serverPy) -and (Test-Path $venvPython) -and (-not $studioRunning) -and $venvOk2) {
            Write-Host '    [DEFERRED] Setup exited non-zero after the clean-folder retry, but the bridge files are installed - only its Studio connection check failed, and Studio is closed. Check deferred to first tray start.' -ForegroundColor Yellow
            $script:BridgeCheckDeferred = $true
            if ($script:BridgeTokenBackup -and (Test-Path $script:BridgeTokenBackup)) {
                try {
                    Copy-Item -Path $script:BridgeTokenBackup -Destination $tokenFile -Force -ErrorAction Stop
                    Write-Host '    [OK] Fixed token restored from backup - the token you already sent to Muse still works.' -ForegroundColor Green
                } catch { Write-Warn "Could not restore the backed-up fixed token ($($_.Exception.Message)) - the new setup token is in use instead; copy it from the tray and send it to Muse once." }
            }
            Write-Ok 'Bridge files installed (Studio connection check deferred).'
            return
        }
        $exitDisplay2 = Get-ExitCodeDisplay -Code $attempt2.ExitCode -Blank $attempt2.ExitCodeBlank
        if ($attempt2.SetupComplete -and $attempt2.FilesExist -and $venvOk2) {
            Write-Ok "Bridge setup complete after the clean-folder retry (verified: 'Setup complete!' + files exist; exit code was $exitDisplay2)."
            Restore-BridgeTokenBackup -Backup $script:BridgeTokenBackup -TokenFile $tokenFile
            Write-Ok 'Bridge setup complete.'
            return
        }
        if ($attempt2.FilesExist -and $attempt2.ExitCodeBlank -and $venvOk2) {
            Write-Ok 'Bridge setup complete after the clean-folder retry (verified: files exist; exit code was blank).'
            Restore-BridgeTokenBackup -Backup $script:BridgeTokenBackup -TokenFile $tokenFile
            Write-Ok 'Bridge setup complete.'
            return
        }
        if ($attempt2.SetupComplete -and -not $attempt2.FilesExist) {
            Write-Host '    [FAIL] Setup printed "Setup complete!" after the clean-folder retry but produced NO bridge files.' -ForegroundColor Red
            Write-Host (Get-BridgeFolderReport -ParentDir $localAppData -CorrectRoot $mcpRoot)
            throw "davinci-resolve-mcp setup printed 'Setup complete!' after a clean-folder retry but server.py / venv Python are missing from every candidate folder. Old partial folder kept at $oldFolder. Full setup output: $script:BridgeSetupLog"
        }
        if ($attempt2.ExitCode -ne 0) {
            $realError2 = $attempt2.RealError
            if (-not $realError2) { $realError2 = '(no real error line in the output - the last lines were only npm warnings - see bridge-setup.log)' }
            Write-Host (Get-BridgeFolderReport -ParentDir $localAppData -CorrectRoot $mcpRoot)
            throw "davinci-resolve-mcp setup exited with code $exitDisplay2 after a clean-folder retry. Real error: $realError2 Old partial folder kept at $oldFolder. Full output: $script:BridgeSetupLog"
        }
        if (-not (Test-Path $serverPy)) { throw "Setup finished, but the server file was not found at $serverPy. Run 'npx davinci-resolve-mcp doctor' to see what is missing. Old partial folder kept at $oldFolder. Full setup output: $script:BridgeSetupLog" }
        if (-not (Test-Path $venvPython)) { throw "Setup finished, but the bridge Python environment was not found at $venvPython. Run 'npx davinci-resolve-mcp doctor' to see what is missing. Old partial folder kept at $oldFolder. Full setup output: $script:BridgeSetupLog" }
        if (-not $venvOk2) { throw "Bridge setup finished but the venv still cannot import its Python packages (the repair failed - see the warning above). The server will die on start. Re-run this installer and choose Retry, or run Repair-Billet-Bridge-Venv.ps1 from the Billet scripts folder. Full setup output: $script:BridgeSetupLog" }
        # Restore the backed-up token, so Muse keeps connecting with
        # the token Fast already sent (a fresh setup may have made a
        # different one). Never print the token value.
        if ($script:BridgeTokenBackup -and (Test-Path $script:BridgeTokenBackup)) {
            try {
                Copy-Item -Path $script:BridgeTokenBackup -Destination $tokenFile -Force -ErrorAction Stop
                Write-Host '    [OK] Fixed token restored from backup - the token you already sent to Muse still works.' -ForegroundColor Green
            } catch { Write-Warn "Could not restore the backed-up fixed token ($($_.Exception.Message)) - the new setup token is in use instead; copy it from the tray and send it to Muse once." }
        }
        Write-Ok 'Bridge setup complete.'
    }
    if (-not $bridgeOk) {
        if ((Test-Path $serverPy) -and (Test-Path $venvPython)) {
            $markerHere = $false
            try { if ($script:BridgeSetupLog -and (Test-Path $script:BridgeSetupLog)) { $markerHere = (Select-String -LiteralPath $script:BridgeSetupLog -Pattern 'Setup complete!' -SimpleMatch -ErrorAction SilentlyContinue) -ne $null } } catch { }
            if ($markerHere) { Write-Ok "Bridge setup actually succeeded - files are present and bridge-setup.log says 'Setup complete!'. Continuing." }
            else { Write-Warn 'Bridge files are present after all - continuing.' }
        }
        elseif (Test-ServerResponding) { Write-Warn "A server is already responding on port $($script:BridgePort) - the bridge is already running, continuing." }
        else {
            Write-Warn 'Bridge setup was skipped by you - the bridge files are missing. The rest of the install continues; run the bridge setup yourself later (see the summary).'
            $script:BridgeSkipped = $true
        }
    }
    if ($script:BridgeCheckDeferred) {
        # Record the deferred check so the tray can run it on first
        # start, and so the log shows exactly what was deferred and why.
        $deferredMarker = Join-Path $logsDir0 'bridge-check-deferred.txt'
        try {
            @('Bridge connection check deferred at install time - Studio was not running.',
              ('Date (UTC): ' + (Get-Date).ToUniversalTime().ToString('yyyy-MM-dd HH:mm:ss')),
              'The bridge files are installed. The tray runs this check on first tray start (it tests the configured bridge port when it starts) and deletes this marker.',
              ('Setup log: ' + $script:BridgeSetupLog)) | Out-File -FilePath $deferredMarker -Encoding Ascii -ErrorAction Stop
            Write-Host "    [DEFERRED] Recorded in $deferredMarker" -ForegroundColor Yellow
        } catch { Write-Warn "Could not write the deferred-check marker ($($_.Exception.Message)) - the tray will still test the configured bridge port when it starts." }
    }
}

# --- 7. Doctor check ----------------------------------------------------------------
Write-Step 'Running doctor check'
$doctorOk = $false
try {
    $npxCmd = Get-Command 'npx' -ErrorAction SilentlyContinue
    if ($npxCmd) {
        # PITFALL (v1.2.7 audit): '& npx doctor' had NO timeout - a hung
        # npx hung the whole install. 2 minutes, then kill it; doctor is
        # advisory only, the file checks below are the real gate.
        try {
            $doctorProc = Start-Process -FilePath "$env:ComSpec" -ArgumentList '/c', 'npx -y davinci-resolve-mcp doctor' -PassThru -NoNewWindow -ErrorAction Stop
            if (-not $doctorProc.WaitForExit(120000)) {
                try { Stop-Process -Id $doctorProc.Id -Force -ErrorAction SilentlyContinue } catch { }
                Write-Warn 'Doctor check timed out after 2 minutes (killed) - non-fatal, the file checks below are the real gate.'
            } elseif ($doctorProc.ExitCode -eq 0) { $doctorOk = $true; Write-Ok 'Doctor check passed.' }
            elseif ($null -eq $doctorProc.ExitCode) { Write-Warn 'Doctor exit code was blank (Windows did not report one) - non-fatal, the file checks below are the real gate.' }
            else { Write-Warn "Doctor exited with code $($doctorProc.ExitCode). The files below still check out, but read the doctor output above if something looks wrong." }
        } catch {
            Write-Warn "Doctor check could not run: $($_.Exception.Message). File checks below are the fallback."
        }
    } else {
        Write-Warn 'npx not on PATH, skipping doctor. File checks below are the fallback.'
    }
} catch {
    Write-Warn "Doctor check could not run: $($_.Exception.Message). File checks below are the fallback."
}
if ($script:BridgeCheckDeferred) {
    Write-Host '    [DEFERRED] Studio was closed at install time, so the doctor check could not test the Studio connection either - that check is deferred to first tray start. The file checks below are the real gate.' -ForegroundColor Yellow
}
if ($script:BridgeCheckDeferred) {
    Write-Host '    [DEFERRED] Studio was closed at install time, so the doctor check could not test the Studio connection either - that check is deferred to first tray start. The file checks below are the real gate.' -ForegroundColor Yellow
}
if ($script:BridgeCheckDeferred) {
    Write-Host '    [DEFERRED] Studio was closed at install time, so the doctor check could not test the Studio connection either - that check is deferred to first tray start. The file checks below are the real gate.' -ForegroundColor Yellow
}

# --- 8. Create Desktop\Start-Billet-MCP-Pro.bat -----------------------------------------
# v1.3.15: if bridge setup was skipped/failed, still restore the deferred
# fixed token so the tray/server have it once setup is finished later.
if ($fixedTokenEnabled -and -not (Test-Path $tokenFile) -and $script:BridgeTokenBackup -and (Test-Path $script:BridgeTokenBackup)) {
    try { New-Item -ItemType Directory -Force -Path $mcpRoot | Out-Null; Copy-Item -Path $script:BridgeTokenBackup -Destination $tokenFile -Force -ErrorAction Stop; Write-Ok 'Fixed token restored from backup.' } catch { Write-Warn "Could not restore fixed token ($($_.Exception.Message)) - backup kept in the logs folder." }
}
Write-Step 'Creating Desktop starter: Start-Billet-MCP-Pro.bat'
# NOTE: the paths below are resolved on THIS machine at install time.
# The venv Python (not the system Python) is required - the system Python is
# missing the bridge pieces and fails with: ModuleNotFoundError: No module named 'anyio'
# DAVINCI_MCP_HOST=0.0.0.0 is required - the --host flag alone was ignored and the
# server only listened on 127.0.0.1 until this was set.
$batLines = @(
    '@echo off',
    'title Billet MCP Suite Server - leave this window open',
    'REM One-click starter for the Billet MCP Suite bridge (any Windows machine).',
    'REM Runs the already-installed Billet MCP Suite server directly with Python.',
    'REM No npx, so it does NOT reinstall anything each time.',
    'REM Keep Studio open with the project loaded, then double-click this file.',
    'REM Bind to all interfaces so Muse can reach it over Tailscale - the --host flag alone was ignored and it only listened on 127.0.0.1.',
    'set DAVINCI_MCP_HOST=0.0.0.0'
)
if ($fixedTokenEnabled) {
    # The fixed token lives in .mcp-token on this machine only. The starter
    # reads it at run time - the token value is never written into this .bat.
    $batLines += 'REM Fixed token: read from the token file so Muse connects automatically (send the token to Muse once).'
    $batLines += ('if exist "' + $tokenFile + '" set /p DAVINCI_MCP_TOKEN=<"' + $tokenFile + '"')
}
$batLines += @(
    'REM v1.3.5 BRIDGE PORT: read the port at run time from bridge-port.txt (default 8000) so a port changed in the tray does not leave a stale port in this starter.',
    'set BILLET_BRIDGE_PORT=8000',
    ('if exist "' + (Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\bridge-port.txt') + '" set /p BILLET_BRIDGE_PORT=<"' + (Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\bridge-port.txt') + '"'),
    'REM v1.3.11 VENV SELF-HEAL: if the venv lost its Python packages the server dies at once with ModuleNotFoundError (No module named anyio). Check the import first; install the packages when it fails, then launch. Same repair the installer and tray do.',
    ('"' + $venvPython + '" -c "import mcp.server.fastmcp, anyio" 2>nul'),
    'if errorlevel 1 (',
    '  echo Bridge Python packages are missing - installing them now (one time, needs internet)...',
    ('  "' + $venvPython + '" -m pip install "mcp[cli]>=1.30,<2" "pyaaf2>=1.7.1"'),  # v1.3.13: python -m pip (pip.exe breaks after a venv move)
    '  if errorlevel 1 echo WARNING: package install failed - the server will probably fail to start. Check your internet connection and run this starter again.',
    ')',
    ('"' + $venvPython + '" "' + $serverPy + '" --transport streamable-http --host 0.0.0.0 --port %BILLET_BRIDGE_PORT%'),
    'echo.',
    'echo Server stopped. Press any key to close this window.',
    'pause >nul'
)
Set-Content -Path $desktopBat -Value $batLines -Encoding Ascii
if (Test-Path $desktopBat) {
    Write-Ok "Created $desktopBat"
} else {
    $batChoice = Show-StepFailurePrompt -Step 'Desktop starter' -Detail "Could not create $desktopBat." -IfContinue 'The tray app still works; you can start the server from the Billet MCP Suite Tray shortcut instead of the Desktop starter.'
    if ($batChoice -eq 'Abort') { throw "Install stopped by you at step 'Desktop starter' (you chose Abort)." }
}

# --- 8b. Install the tray app -------------------------------------------------------
Write-Step 'Installing the tray app (no more black console window)'
$trayInstalled = $false
if ($NoTray) {
    Write-Host '    Tray app skipped (you used -NoTray). The black-window Desktop starter still works.' -ForegroundColor Yellow
} else {
$trayPs1Src = Join-Path $PSScriptRoot 'Billet-MCP-Pro-Tray.ps1'
$trayBatSrc = Join-Path $PSScriptRoot 'Start-Billet-MCP-Pro-Tray.bat'
$trayVbsSrc = Join-Path $PSScriptRoot 'Start-Billet-MCP-Pro-Tray.vbs'
$trayPs1 = Join-Path $mcpRoot 'Billet-MCP-Pro-Tray.ps1'
$trayLauncher = Join-Path $mcpRoot 'Start-Billet-MCP-Pro-Tray.bat'
$trayVbs = Join-Path $mcpRoot 'Start-Billet-MCP-Pro-Tray.vbs'
if ((Test-Path $trayPs1Src) -and (Test-Path $trayBatSrc)) {
    Copy-Item -Path $trayPs1Src -Destination $trayPs1 -Force
    Copy-Item -Path $trayBatSrc -Destination $trayLauncher -Force
    if (Test-Path $trayVbsSrc) { Copy-Item -Path $trayVbsSrc -Destination $trayVbs -Force }
    Write-Ok "Tray app installed to $mcpRoot"
    # Billet hero image for the tray status window (optional - the tray works without it).
    $heroSrc = Join-Path $PSScriptRoot 'branding\hero.jpg'
    if (-not (Test-Path $heroSrc)) { $heroSrc = Join-Path $PSScriptRoot 'hero.jpg' }
    if (Test-Path $heroSrc) {
        Copy-Item -Path $heroSrc -Destination (Join-Path $mcpRoot 'hero.jpg') -Force
        Write-Ok 'Billet hero image installed for the tray status window.'
    }
    # Billet icon for the tray + shortcuts (optional - the tray works without it).
    $icoSrc = Join-Path $PSScriptRoot 'branding\billet.ico'
    if (Test-Path $icoSrc) {
        Copy-Item -Path $icoSrc -Destination (Join-Path $mcpRoot 'billet.ico') -Force
        Write-Ok 'Billet icon installed for the tray app.'
    }

    # v1.0.2: shortcuts launch powershell.exe DIRECTLY with
    # -WindowStyle Hidden - no .bat, no console window at all, so
    # nothing appears in Alt-Tab. (The .bat now hands off to a .vbs
    # for manual double-clicks; shortcuts do not use it.)
    $trayPsExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $trayArgs = "-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$trayPs1`""
    function New-Shortcut {
        param([string]$Path, [string]$Target, [string]$Arguments, [string]$Description)
        $shellObj = New-Object -ComObject WScript.Shell
        $lnk = $shellObj.CreateShortcut($Path)
        $lnk.TargetPath = $Target
        if ($Arguments) { $lnk.Arguments = $Arguments }
        $lnk.WorkingDirectory = Split-Path $Target -Parent
        $lnk.Description = $Description
        $billetIco = Join-Path $mcpRoot 'billet.ico'
        if (Test-Path $billetIco) { $lnk.IconLocation = "$billetIco,0" }
        elseif (Test-Path $resolveExe) { $lnk.IconLocation = "$resolveExe,0" }
        $lnk.Save()
    }
    if ($FromSetupExe) {
        Write-Host '    Shortcuts are created by Setup.exe (you used -FromSetupExe) - skipping the .ps1 shortcut step so there is exactly one set of shortcuts.' -ForegroundColor DarkGray
    } else {
    try {
        New-Shortcut -Path (Join-Path $desktop 'Billet MCP Suite Tray.lnk') -Target $trayPsExe -Arguments $trayArgs -Description 'Billet MCP Suite tray app - runs the Studio bridge in the background'
        Write-Ok 'Desktop shortcut created: Billet MCP Suite Tray'
    } catch {
        Write-Warn "Could not create the Desktop tray shortcut: $($_.Exception.Message)"
    }
    try {
        $startMenuPrograms = Join-Path ([Environment]::GetFolderPath('StartMenu')) 'Programs'
        New-Shortcut -Path (Join-Path $startMenuPrograms 'Billet MCP Suite Tray.lnk') -Target $trayPsExe -Arguments $trayArgs -Description 'Billet MCP Suite tray app - runs the Studio bridge in the background'
        Write-Ok 'Start Menu shortcut created: Billet MCP Suite Tray'
    } catch {
        Write-Warn "Could not create the Start Menu tray shortcut: $($_.Exception.Message)"
    }
    }
    if (-not $NoStartup -and -not $FromSetupExe) {
        try {
            $startupDir = [Environment]::GetFolderPath('Startup')
            New-Shortcut -Path (Join-Path $startupDir 'Billet MCP Suite Tray.lnk') -Target $trayPsExe -Arguments $trayArgs -Description 'Billet MCP Suite tray app - runs the Studio bridge in the background'
            Write-Ok 'Added to Startup: the tray app (and server) will start when Windows starts.'
            Write-Host '    (To stop it starting with Windows, delete "Billet MCP Suite Tray" from the Startup folder. Run this installer with -NoStartup to skip this.)' -ForegroundColor Yellow
        } catch {
            Write-Warn "Could not add the tray app to Startup: $($_.Exception.Message)"
        }
    } else {
        if ($FromSetupExe) { Write-Host '    Startup shortcut is created by Setup.exe - skipping the .ps1 shortcut step.' -ForegroundColor DarkGray }
        else { Write-Host '    Startup shortcut skipped (you used -NoStartup).' -ForegroundColor Yellow }
    }
    $trayInstalled = $true
} else {
    Write-Warn 'Tray app files (Billet-MCP-Pro-Tray.ps1 / Start-Billet-MCP-Pro-Tray.bat) were not found next to this installer, so the tray app was skipped. The black-window Desktop starter still works. Copy the tray files into the installer folder and run this installer again to add it.'
}
} # end of: if (-not $NoTray)

# --- 8b2. Self-healing: verify the tray files actually landed, re-copy once --
# If a copy above silently failed, do not just continue to a broken
# shortcut - retry once from the installer folder, then warn clearly.
if (-not $NoTray) {
    $trayPs1Dst = Join-Path $mcpRoot 'Billet-MCP-Pro-Tray.ps1'
    $trayBatDst = Join-Path $mcpRoot 'Start-Billet-MCP-Pro-Tray.bat'
    foreach ($pair in @( @{ Src = (Join-Path $PSScriptRoot 'Billet-MCP-Pro-Tray.ps1'); Dst = $trayPs1Dst }, @{ Src = (Join-Path $PSScriptRoot 'Start-Billet-MCP-Pro-Tray.bat'); Dst = $trayBatDst }, @{ Src = (Join-Path $PSScriptRoot 'Start-Billet-MCP-Pro-Tray.vbs'); Dst = (Join-Path $mcpRoot 'Start-Billet-MCP-Pro-Tray.vbs') } )) {
        if (-not (Test-Path $pair.Dst)) {
            Write-Warn "Tray file missing at $($pair.Dst) - re-copying once from the installer folder."
            try { Copy-Item -Path $pair.Src -Destination $pair.Dst -Force; Write-Ok "Re-copied $($pair.Dst)" } catch { Write-Warn "Re-copy failed: $($_.Exception.Message)" }
        }
    }
    if (-not (Test-Path $trayPs1Dst) -or -not (Test-Path $trayBatDst)) {
        Write-Warn 'Tray files are still missing after a re-copy - the black-window Desktop starter still works, and running Setup.exe again is safe.'
        $trayInstalled = $false
    }
}

# --- 8b3. Pro Tools "Launch as admin" Start Menu shortcut (v1.3.5) -------
# Runs whether or not Setup.exe owns the other shortcuts - NSIS never
# creates a Pro Tools shortcut, so there is no duplicate. If Pro Tools
# is not found, a plain note goes into manual-downloads.txt instead.
try { New-ProToolsAdminShortcut | Out-Null } catch { Write-Warn "Pro Tools admin shortcut step could not run ($($_.Exception.Message)) - right-click Pro Tools yourself and choose Run as administrator." }

# --- 8c. Configured bridge port: leave a WORKING server alone ------------------
Write-Step "Checking port $($script:BridgePort)"
if (Test-ServerResponding) {
    # The old manual server is still up and answering (this is Fast's
    # current working server). Do NOT kill it. The tray app will use it
    # instead of starting a second one - see Billet-MCP-Pro-Tray.ps1.
    Write-Ok "A server is already running on port $($script:BridgePort) and responding - leaving it alone. The tray app will use it."
} else {
    try {
        $connections = Get-NetTCPConnection -LocalPort $script:BridgePort -State Listen -ErrorAction SilentlyContinue
        foreach ($connection in $connections) {
            $proc = Get-Process -Id $connection.OwningProcess -ErrorAction SilentlyContinue
            if ($proc -and ($proc.ProcessName -match 'python')) {
                Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
                Write-Ok "Stopped a stale server process (PID $($proc.Id)) that was holding port $($script:BridgePort) but not responding, so the port is free for the tray version."
            }
        }
        if (-not $connections) { Write-Ok "Port $($script:BridgePort) is free." }
    } catch {
        Write-Warn "Could not check port $($script:BridgePort). If the tray server fails to start, close any old black server window first."
    }
}

# --- 9. Summary -----------------------------------------------------------------------
Write-Host "`n================ INSTALL SUMMARY ================" -ForegroundColor Cyan
$checks = @(
    @{ Name = "Python $pythonVersion"; Ok = ($null -ne $pythonExe) },
    @{ Name = "Node.js $nodeVersion"; Ok = ($null -ne $nodeExe) },
    @{ Name = 'Bridge server.py'; Ok = (Test-Path $serverPy) },
    @{ Name = 'Bridge venv Python'; Ok = (Test-Path $venvPython) },
    @{ Name = 'Desktop starter'; Ok = (Test-Path $desktopBat) },
    @{ Name = 'Fixed token file (.mcp-token)'; Ok = ((-not $fixedTokenEnabled) -or ((Test-Path $tokenFile) -and (((Get-Content -Path $tokenFile -Raw -ErrorAction SilentlyContinue) -as [string]).Trim().Length -ge 20))) }
)
# v1.2.3 BUG HUNT FIX: 'Tray app installed' used to be in $checks above
# unconditionally, so unticking the optional Tray component (-NoTray,
# trayInstalled stays $false) made the summary FAIL and threw 'Install
# finished with failures' - an optional component treated as a failure.
# Only check the tray when it was actually requested.
if (-not $NoTray) { $checks += @{ Name = 'Tray app installed'; Ok = $trayInstalled } }
foreach ($check in $checks) {
    $mark = if ($check.Ok) { 'PASS' } else { 'FAIL' }
    $color = if ($check.Ok) { 'Green' } else { 'Red' }
    Write-Host ("    [{0}] {1}" -f $mark, $check.Name) -ForegroundColor $color
    if (-not $check.Ok) { $script:failures += $check.Name }
}
# NON-FATAL, informational only (2026-12-09): the Doctor check and the
# Studio-detection result must NEVER abort the install by themselves.
# Doctor is advisory - the file checks above are the real gate, and a
# doctor failure with working files used to throw 'Install finished with
# failures' here. Same for Studio detection: a missed path is a warning,
# the bridge setup step is the real test.
Write-Host "    [INFO] Bridge port: $($script:BridgePort) - Muse connects on http://127.0.0.1:$($script:BridgePort)/mcp (default 8000; change it on the installer Bridge Port page or in the tray status window)" -ForegroundColor DarkGray
$resolveInfo = if ($script:resolveFound) { "PASS - found at $resolveExe" } elseif ($alreadyInstalled) { 'INFO - bridge already installed, Studio path not needed' } else { 'WARN - not found by search; continuing, bridge setup is the real test' }
Write-Host "    [$resolveInfo] Studio" -ForegroundColor DarkGray
if ($script:BridgeCheckDeferred) { Write-Host '    [DEFERRED] Studio connection check - Studio was closed at install time. Bridge files are installed; the check runs on first tray start.' -ForegroundColor Yellow }
if ($script:BridgeCheckDeferred) { Write-Host '    [DEFERRED] Studio connection check - Studio was closed at install time. Bridge files are installed; the check runs on first tray start.' -ForegroundColor Yellow }
if ($script:BridgeCheckDeferred) { Write-Host '    [DEFERRED] Studio connection check - Studio was closed at install time. Bridge files are installed; the check runs on first tray start.' -ForegroundColor Yellow }
$doctorInfo = if ($doctorOk) { 'PASS' } else { 'INFO - non-fatal, see doctor output above' }
Write-Host "    [$doctorInfo] Doctor check" -ForegroundColor DarkGray
Write-Host '==================================================' -ForegroundColor Cyan

if ($fixedTokenEnabled) {
    if (Test-Path $tokenFile) { Write-Host '    Fixed token: ready (saved on this machine only - send it to Muse ONCE, then Muse connects automatically).' -ForegroundColor Green }
} else {
    Write-Host '    Fixed token: disabled - the server generates a new token each start; send the fresh one to Muse every time.' -ForegroundColor Yellow
}

if ($script:AppWarnings.Count -gt 0) {
    Write-Host "`nApps not installed (warning only - install continued, official links in manual-downloads.txt):" -ForegroundColor Yellow
    foreach ($w in $script:AppWarnings) { Write-Host "    [APP] $w" -ForegroundColor Yellow }
}

if ($script:failures.Count -gt 0) {
    Write-Host "`nSome checks did not pass: $($script:failures -join ', ')" -ForegroundColor Red
    if ($script:SkippedSteps.Count -gt 0) { Write-Host ("    [SKIPPED] " + ($script:SkippedSteps -join ', ') + ' - see the log for the error + official download link for each.') -ForegroundColor Yellow }
    if ($script:SkippedSteps.Count -gt 0) { Write-Host ("    [SKIPPED] " + ($script:SkippedSteps -join ', ') + ' - see the log for the error + official download link for each.') -ForegroundColor Yellow }
    if ($script:BridgeSkipped) { Write-Host 'Bridge setup was skipped by you - to finish it later, open PowerShell and run: npx -y davinci-resolve-mcp setup --clients manual (Studio does not need to be open), then start the tray. If setup refuses the folder as non-managed, back up .mcp-token, rename the davinci-resolve-mcp folder to davinci-resolve-mcp.old, then run setup again into the clean folder and restore the token.' -ForegroundColor Yellow }
    $summaryChoice = Show-StepFailurePrompt -Step 'Install summary' -Detail "These checks did not pass: $($script:failures -join ', '). See the messages above for the real errors." -IfContinue 'The install finishes anyway with the parts that worked. Anything skipped can be fixed later, and Setup.exe is safe to re-run.'
    if ($summaryChoice -eq 'Abort') { throw 'Install stopped by you at the summary (you chose Abort). See the summary above.' }
    Write-Host 'Continuing as you chose - install finishes with the skipped steps listed above.' -ForegroundColor Yellow
}

if ($script:BridgeSkipped) { Write-Host "`n[WARN] Bridge setup was skipped by you - the tray cannot start a server yet. To finish it later, open PowerShell and run: npx -y davinci-resolve-mcp setup --clients manual (Studio does not need to be open), then start the tray. If setup refuses the folder as non-managed, back up .mcp-token, rename the davinci-resolve-mcp folder to davinci-resolve-mcp.old, then run setup again and restore the token." -ForegroundColor Yellow }
Write-Host @'

NEXT STEPS (do these every time you want Muse to edit in Studio):
  1. In Studio: Preferences > System tab > General >
     "External scripting using" = Local. Save, restart Studio if it asks.
  2. Open Studio with your project loaded (for example Bay 8 Studio Miami).
  3. The tray app starts the server in the background - look for the
     Billet MCP Suite icon in the system tray (bottom-right, by the clock).
     Right-click it for Start / Stop / Restart / Show Token / Open Studio.
     Click it (or double-click) to see the status window with the token.
     No black console window is needed any more. The old Desktop
     Start-Billet-MCP-Pro.bat still works as a fallback if you ever need it.
  4. FIXED TOKEN (one-time send): copy the bearer token from the tray
     status window and send it to Muse ONCE. After that, Muse connects
     automatically every time the server starts - you do not need to
     send it again. Only send a new one if you use Regenerate Token in
     the tray menu. The token lives only on this tower and in Muse's
     secure store, and it only ever travels over your private Tailscale.
'@ -ForegroundColor Cyan

# --- 10. Start the tray app (which starts the server, hidden) ------------------------
if (-not $NoStart) {
    if ($trayInstalled) {
        Write-Step 'Starting the tray app (server runs hidden in the background)'
        # v1.0.2: step 0 killed ALL old trays, so any tray found here is
        # stale (e.g. started again mid-install). Kill it, then start
        # exactly ONE new tray - directly as hidden powershell.exe, NOT
        # via the .bat, so no console window ever appears in Alt-Tab.
        $existingTray = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
            Where-Object { $_.CommandLine -like '*Billet-MCP-Pro-Tray*' })
        if ($existingTray.Count -ge 1) {
            foreach ($p in $existingTray) { try { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue } catch { } }
            Write-Ok "Stopped $($existingTray.Count) stale tray process(es) found at launch time; starting exactly one new tray."
            Start-Sleep -Seconds 1
        }
        $trayPsExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $trayArgs = "-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$trayPs1`""
        Start-Process -FilePath $trayPsExe -ArgumentList $trayArgs -WindowStyle Hidden
        Write-Ok 'Tray app launched (hidden powershell.exe, no console window). Look for the Billet MCP Suite icon in the system tray (bottom-right). Right-click it and choose Show Token to get the bearer token for Muse.'
        # POST-INSTALL VERIFY (2026-12-09): wait a few seconds, then
        # check the tray process and the server on port 8000. If either
        # fails, say so with the exact numbered log path - do NOT say
        # success. The server can take a few seconds to come up, so a
        # failure here is a warning, not an abort - the tray stays up
        # and Fast can check Show Status / Test Connection.
        Start-Sleep -Seconds 5
        $trayNow = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
            Where-Object { $_.CommandLine -like '*Billet-MCP-Pro-Tray*' })
        if ($trayNow.Count -ge 1) { Write-Ok "Verified: tray process is running (PID $($trayNow[0].ProcessId))." }
        else {
            # v1.2.5: say WHY the tray died, not just that it did. The
            # tray starts the server from server.py - with the bridge
            # files missing it exits at once. Its own start log is
            # <bridge>\logs\tray-server.log, not the install log.
            $trayLog = Join-Path $mcpRoot 'logs\tray-server.log'
            if (-not (Test-Path $serverPy)) { Write-Warn "Tray process is NOT running after launch - it cannot start a server because the bridge server file is missing at $serverPy. Fix the bridge setup (see above), then start the tray again. Tray start log: $trayLog" }
            else { $avReason = Get-AntivirusBlockReason; if ($avReason) { Write-Warn "Tray process is NOT running after launch. $avReason Tray start log: $trayLog (and the install log: $script:installLog)" } else { Write-Warn "Tray process is NOT running after launch. Read the tray start log: $trayLog (and the install log: $script:installLog)" } }
            try {
                if (Test-Path $trayLog) { Get-Content $trayLog -Tail 5 -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "    [tray] $_" -ForegroundColor DarkGray } }
            } catch { }
        }
        if (Test-ServerResponding) { Write-Ok "Verified: server is responding on port $($script:BridgePort)." }
        else { Write-Warn "Server is not responding on port $($script:BridgePort) yet. It can take a few seconds - right-click the tray icon > Show Status, then Test Connection. If it stays down, read the log: $script:installLog" }
        if ($fixedTokenEnabled) {
            if (Test-Path $tokenFile) { Write-Ok 'Verified: fixed token file exists.' }
            else { Write-Warn "Fixed token file is missing. Read the log: $script:installLog" }
        }
    } else {
        Write-Step 'Tray app not installed - starting the Desktop starter instead'
        Start-Process -FilePath $desktopBat
        Write-Ok 'Server window launched. Look for the bearer token it prints, and send that token to Muse.'
    }
    Write-Host '    (If you would rather start it yourself later, use the "Billet MCP Suite Tray" shortcut on the Desktop, or double-click Start-Billet-MCP-Pro.bat.)' -ForegroundColor Yellow
} else {
    Write-Host "`nServer not started (you used -NoStart). Use the 'Billet MCP Suite Tray' shortcut on the Desktop, or double-click Start-Billet-MCP-Pro.bat, when you are ready." -ForegroundColor Yellow
}

Write-Host "`nDone. The installer is safe to run again any time." -ForegroundColor Green
Write-Host "Install log: $script:installLog" -ForegroundColor Green
# v1.3.3: write the done marker BEFORE Stop-Transcript too, so the
# marker write itself is captured in the transcript log (in
# install-005 the write happened after transcript end, so the log
# could not prove whether it ran). The final verified write below
# still runs after the log copy.
try { Write-InstallDone 0 } catch { }
try { Stop-Transcript | Out-Null } catch { }
# Latest pointer copy (numbered files themselves are never overwritten):
# logs\install-latest.log is a copy of the newest numbered log, so
# support can open it without knowing the number. install-latest.txt
# (written at start) is the authoritative pointer if this copy fails.
try {
    if ($script:installLog -and (Test-Path $script:installLog) -and $script:installLogsDir) {
        Copy-Item -Path $script:installLog -Destination (Join-Path $script:installLogsDir 'install-latest.log') -Force -ErrorAction SilentlyContinue
    }
} catch { }

# v1.2.7: last action - tell Setup.exe (polling install-done.txt) that
# PowerShell finished cleanly, exit code 0.
# v1.3.3: verify the marker actually landed - if it did not, Setup.exe
# polls until its 30-minute timeout. Rewrite once and say so plainly.
try {
    Write-InstallDone 0
    if ($script:InstallDoneFile -and -not (Test-Path $script:InstallDoneFile)) {
        [System.IO.File]::WriteAllText($script:InstallDoneFile, "0`r`n")
        Write-Host "WARNING: install-done.txt was missing after the first write - rewrote it (exit code 0, file: $($script:InstallDoneFile))." -ForegroundColor Yellow
    }
} catch { Write-Host "ERROR: could not write install-done.txt ($($script:InstallDoneFile)) - Setup.exe will time out waiting for it." -ForegroundColor Red }
