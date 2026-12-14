# Billet-MCP-Pro-Tray.ps1
# System tray app for Fast's Studio Billet MCP Suite bridge (tower).
#
# - Version 1.0.22 (2026-12-13): venv repair runs "<venv python> -m pip" instead of venv\Scripts\pip.exe (pip.exe has the venv's original python path baked in, so after the installer moved the venv the repair died with 'Fatal error in launcher'); pip args with spaces are quoted (PS 5.1 Start-Process does not quote list items, so -r <path with a space> split); a missing pip module is restored with ensurepip instead of failing.
# - Version 1.0.21 (2026-12-13): menu skin Add-Type now references System.Windows.Forms + System.Drawing (fixes 'Forms does not exist' on every start); Start-Server sets DAVINCI_MCP_ALLOWED_HOSTS (tower names, MagicDNS name, Tailscale + LAN IPv4) so DNS-rebinding protection stays on for the 0.0.0.0 bind and Tailscale Serve hosts are accepted.
# - Version 1.0.20 (2026-12-12): EXIT-CODE FIX. Start-Process -PassThru on Windows PowerShell 5.1 returns ExitCode = $null unless the process handle is read first, so Test-BridgeVenv always said the venv was broken and Invoke-VenvPip always said pip 'timed out or could not start' even when pip succeeded (tray-server.log 17:21:41 vs a successful billet-venv-pip-out.log). Fix: read .Handle right after every Start-Process whose ExitCode is used. SECOND BUG: Start-Process on PS 5.1 does not quote -ArgumentList items, so the venv probe ran python -c import mcp.server.fastmcp, anyio (split words, SyntaxError, exit 1) and called a healthy venv broken; the -c code is now wrapped in double quotes.
# - Version 1.0.19 (2026-12-11): BRIDGE VENV HEALTH + REPAIR + REAL ERROR (Fast's tower, tray v1.0.18 screenshot: "Server process exited straight away (exit code 1)"). ROOT CAUSE, read from the real server-error.log on the tower: the bridge venv existed but its site-packages held ONLY pip - no mcp, no anyio - so server.py died at import with ModuleNotFoundError: No module named 'anyio'. Start-Server only checked that server.py + venv Python EXIST, launched, and reported exit code 1 with no diagnosis. FIX: Test-BridgeVenv (real import probe) runs before every start; a broken venv is repaired in place with pip (upstream install.py's own packages: mcp[cli]>=1.30,<2 + pyaaf2) instead of launching a server that will die; when a start still fails at once, the status window now shows the last error line from server-error.log (e.g. the ModuleNotFoundError) instead of only "check the error log". Repair is attempted once per tray session - a failed repair is remembered and reported, never retried in a loop by the watchdog.
# - Runs the MCP server in the background with NO black console window.
# - Lives in the Windows system tray (bottom-right).
# - Right-click menu: Start / Stop / Restart Server, Restart Server (use
#   fixed token), Show Token, Show Status, Open Latest Log, Open Studio,
#   Launch app as admin, Check all apps, Billet MCP Suite Remote Control - Start / Stop (port 8002, off by
#   default - only runs when Fast turns it on), Fix Blender add-on
#   (one click installs + enables the Blender add-on), Install virtual
#   display driver (one click, free Virtual Display Driver, so Remote
#   Control screenshots work with the monitor off), KILL SWITCH
#   (kill all Billet + restart clean), Quit.
# - Version 1.0.16 (2026-12-10): TRAY MENU TEXT (Fast, live: "can't see text on the tray popup" - the right-click menu was light grey text on a white background).
#   ROOT CAUSE: Set-BilletMenuItemsSkin set every item's ForeColor to the skin's near-white Text (#EDEDEF) UNCONDITIONALLY, but the dark menu background only
#   exists if the ToolStripProfessionalRenderer with BilletMenuColors actually gets applied. If the renderer fails (Add-Type error) - or the running tray is
#   an older build from before the v1.0.14 dark menu - the menu falls back to the default white Windows menu, so near-white text sits on white and is
#   invisible. A second, independent cause: Update-Status DISABLES Start/Stop/Remote/Gateway items by running state, and WinForms draws disabled
#   ToolStripMenuItem text in SystemColors.GrayText - washed-out grey on white (and low contrast on dark). FIX: (1) a custom BilletMenuRenderer that
#   draws item text itself - enabled items in skin Text, SELECTED items in skin Text, DISABLED items in the skin's Dim colour (readable on the dark
#   background, never system grey); (2) the menu background is only treated as dark once the renderer is CONFIRMED applied - if it ever fails, item
#   ForeColor falls back to dark #1A1A1A so the default white menu stays readable, and the failure is logged; (3) the renderer is re-applied on every
#   menu Opening (already was) and the dark-applied flag is re-checked there.
# - Version 1.0.15 (2026-12-10): VIRTUAL DISPLAY (Fast: "when my monitor
#   is off it still has a virtual screen... make it part of the
#   install"). Tray menu has 'Install virtual display driver' - one
#   click runs Install-Billet-Virtual-Display.ps1 elevated (driver
#   install needs admin, UAC prompt). Status window app-group lines
#   start with a Virtual display line (present + OK / installed but
#   bad status / NOT installed, with the fix named). Gateway v0.6.6
#   has virtual_display_status + virtual_display_fix (209 tools).
# - Version 1.0.14 (2026-12-10): LOOK A + 4 SKINS + LIVE SERVICE PANEL + NEW ICON (Fast: "don't give me that plain look again! make sure it's right").
#   NO plain / default Windows look anywhere: the status window, the tray
#   menu (dark Professional renderer, accent selection), and every dialog
#   (app picker, Change Port, antivirus exclusions, Check all apps) are
#   skinned. Default skin is Look A Gunmetal Orange; the 4 editor skins
#   (Gunmetal Orange, Carbon Gold, Blueprint Cyan, Bunker Dark - same
#   colours as the editor v3 renders) are switchable from the tray menu
#   (Look) or the status window, and the choice is saved (registry
#   HKCU\Software\Billet Audio Works\Billet Pro\TraySkin + tray-skin.txt).
#   The status window has a live SERVICES panel: one row per service
#   (Studio bridge, gateway 8001, Remote 8002, ComfyUI 8188, Blender
#   9877, LUNA 8790, OBS 4455, Pro Tools 31416) with a glowing green
#   dot when answering, red when down, grey when not installed, the
#   plain-words state, and a one-click Fix button per row.
#   Tray icon is now the orange 3D B (branding\billet.ico, converted
#   from Fast's new thumbnail); the knob-B dial icon is kept as
#   branding\billet-knob.ico, not deleted.
#   Passwords / Connections window (menu + status window): OBS, Spotify
#   OAuth, Pro Tools PTSL certificate, LUNA, Blender/ComfyUI, Studio +
#   gateway tokens - Set / Missing / Not needed, how to set, what breaks.
#   Statuses only, never a value; OBS auth is never silently disabled.
#   Set OBS password writes the tower-only credentials file (fallback -
#   the gateway reads OBS's own config first). All 29 MessageBox pop-ups
#   are replaced by skinned Show-BilletMessage / Show-BilletConfirm
#   dialogs - no plain Windows dialog anywhere in the tray.
# - Version 1.0.13 (2026-12-10): LAUNCH-AS-ADMIN + CHECK-ALL-APPS (live tower findings 2026-12-10: Pro Tools launch failed WinError 740 - it needs admin; Ableton/FL/Premiere/AE were "not found" because the gateway only checked standard C:\Program Files paths; Photoshop launch timed out at 30 s - slow start, not failure; OBS WebSocket 4455 not enabled; Spotify not authorised; LUNA Add On not installed).
#   Tray menu has 'Launch app as admin' - pick an app (Pro Tools first), the tray finds its exe generally (registry / Start Menu / Program Files, never one hard-coded path) and launches it with Start-Process -Verb RunAs (UAC prompt), logs the attempt + elevation result, never silently fails.
#   Tray menu has 'Check all apps' - a window listing each of the 12 apps as Found / Not found + bridge state + its one-time setup step, from the gateway billet_status when reachable, else local detection, with the official download link for any not-found app.
#   Status window has app-group lines (Pro Tools elevation state, OBS / Spotify / LUNA setup states) reusing the Get-BlenderStateText pattern; the 10-second refresh timer is unchanged (cheap checks only).
# - Version 1.0.5 (2026-12-10): BILLET MCP PRO REMOTE CONTROL toggle
# - Version 1.0.12 (2026-12-10): BLENDER FUTURE-PROOF (Fast: "future proof this so users won't have to do all this").
#   Tray menu has 'Fix Blender add-on' - one click runs Install-Billet-Blender-Addon.ps1 (installs the add-on into
#   every Blender version, enables it headless, verifies it). Status window shows 'Blender (9877): ...' live.
#   The add-on v0.3.0 auto-starts its server on Blender open, so opening Blender is enough after the fix.
# - Version 1.0.11 (2026-12-10): ANTIVIRUS EXCLUSIONS (Fast: "need to tell users to do that also or do it automatically" + "open the folders directly also so user can copy paste directory").
#   Tray tries Add-MpPreference -ExclusionPath automatically at startup (admin + Defender on, best effort, logged, never fails the tray).
#   Tray menu has 'Antivirus exclusions...' - a dialog with both folder paths, Open folder + Copy path buttons per folder,
#   and an 'Add exclusions automatically' button. If auto-add could not run it shows the plain manual steps.
# - Version 1.0.7 (2026-12-10): TEST CONNECTION FIX (Fast: "TEST CONNECTION button in the tray does nothing").
#   ROOT CAUSE: every status-form button handler referenced status-form LOCAL variables
#   ($lblTest, $lblStatus, $txtToken, $btnCopy, $form...). Local variables do not survive
#   into a .NET click event - the handler runs after Show-StatusForm has returned, so
#   the names resolve to $null, the assignment throws, WinForms swallows it, and the
#   button appears to do nothing. All form controls now live in $script:statusControls
#   and every handler (Test Connection, Refresh, Copy Token, Close, Escape) uses that.
#   Test Connection also does a REAL MCP initialize POST now (not just a TCP connect):
#   POST http://127.0.0.1:8000/mcp with the fixed token, 5-second timeout, and the
#   result is shown in the window in plain words (PASS / PARTIAL / FAIL + why + log
#   path) and written to tray-server.log. It never does nothing silently and never
#   hangs: every failure path sets the label and logs the reason.
#   Also fixed in the same window: the gold hint label sat at y=256, exactly on top
#   of the Remote Control status label at y=254, hiding it - the hint now sits below
#   the token status at y=408 and the form is taller to fit it.
# - Version 1.0.6 (2026-12-10): SILENT/AV/NEVER-STUCK/STANDALONE (Fast, voice call).
#   TOP RULE: never get stuck, die, or do anything weird - always be able to continue, just work.
#   ANTIVIRUS DETECTION: Get-AntivirusBlockReason below - if the server dies straight away, the tray
#   checks for a quarantined venv Python / Defender detection / virus note in the error log and shows
#   the reason + tray-server.log + whitelist steps in the status window, never a silent death.
#   WATCHDOGS: the tray now also watches the Billet MCP Gateway (8001) and Remote Control (8002)
#   and restarts them when they die - but ONLY services it has SEEN running this session, so a Kill
#   Switch kill never comes back on its own. Status + log, never a silent exit.
#   STANDALONE REMOTE: Start-RemoteControl generates the Remote Control token itself if there is
#   none (no gateway needed), and the tray menu has 'Copy Remote Control Token' so other people can
#   use Remote Control standalone - install just Remote Control, turn it on, share the token.
#   (Fast: "that's supposed to be called Billet MCP Suite" + live screen).
#   Tray menu now has Billet MCP Suite Remote
#   Control - Start / Stop (port 8002, Tailscale only, same fixed token
#   as the Billet MCP Gateway). Remote Control is OFF by default
#   and only runs when Fast turns it on here. Kill Switch kills it too.
#   Billet MCP Suite stays the Studio bridge on port 8000.
# - Version 1.0.4 (2026-12-10): STAY-UP + WATCHDOG (Fast: tray not staying
#   up after install). The tray used to exit 1 when the bridge files were
#   missing (partial folder / setup skipped), so there was NO icon at all
#   and the installer reported "tray not running". Now it NEVER exits for
#   a missing bridge: it shows the reason in the status window + balloon,
#   stays up, and a 10-second watchdog retries the server start every
#   minute once the bridge files appear. Start-Server also refuses to
#   launch when the files are missing (clear reason, no crash).
# - Version 1.0.3 (2026-12-09): + Kill Switch menu item (permanent rule,
#   all Billet software). It runs the Billet Quick Editor's Billet-Kill-Switch.ps1
#   if installed (kills editor / tray / MCP server / engine, verifies,
#   restarts ONE editor + the tray cleanly; NEVER kills Resolve.exe or
#   touches projects). If the editor is not installed, it falls back to
#   stopping just the server + tray locally and says so.
# - Version 1.0.2 (2026-12-09): GLOBAL mutex single instance (a second
#   copy asks the running tray to show its window, then exits), the
#   running tray kills any OLD-version tray copies at startup, status
#   window is a singleton assigned before any slow call, right-click
#   shows the menu manually (no MouseClick handler), Restart Server
#   (use fixed token) waits for port 8000 to actually free and retries
#   the server start, start failures are logged to tray-server.log and
#   shown in the status window.
# - Left-click / double-click shows a small status window with running state,
#   port 8000, the project note, and the current bearer token (copied from
#   the server log) so Fast can copy it.
# - The server prints its bearer token to stdout. This app redirects the
#   server output to a log file and reads the token line back from there.
#   No token is ever hardcoded in this file.
#
# No extra downloads: PowerShell + System.Windows.Forms only.
# Start it from the "Billet MCP Suite Tray" shortcut the installer puts on the
# Desktop / Start Menu, or from Start-Billet-MCP-Pro-Tray.bat in the same folder
# as this file. Run it once - a second copy just exits (single instance).
# If the server fails to start, this app SHOWS the error (MessageBox +
# balloon tip with the log path) instead of exiting silently with no icon.

if ($PSVersionTable.PSEdition -ne 'Core') { $env:PSModulePath = (($env:PSModulePath -split ';') | Where-Object { $_ -and $_ -notmatch '\\PowerShell\\7' -and $_ -notmatch '\\Program Files\\PowerShell\\Modules' -and $_ -notmatch '\\Documents\\PowerShell\\Modules' }) -join ';' }  # v1.3.14: use Windows PowerShell 5.1's own modules (PS7 module paths broke Get-FileHash / Expand-Archive)
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = 'Continue'

# Version shown in the installer title, the status window and the tray
# tooltip, so Fast can tell the new build from the old (2).exe.
# v1.0.10 (2026-12-10): GATEWAY START/STOP/RESTART (Fast: "so fix it!" - the gateway on 8001 was never running on the tower): the tray menu now has Billet MCP Suite Gateway - Start / Stop / Restart, the status window shows "Gateway (8001): Running/Stopped", and Start Server also starts the gateway when it is installed and not already answering (finish boxes + silent /S do the same from the installer). Stopping the gateway never touches the bridge (8000) or Remote Control (8002). The Kill Switch still kills the gateway and does NOT restart it - a killed gateway stays off until Fast or Muse starts it again.
# v1.0.9 (2026-12-10): BRIDGE PORT SETTING (Fast: "yes port config setting on install and in tray but leave it on 8000 default") - the status window now shows "Bridge port: NNN" with a Change Port button, and the tray menu has Change Bridge Port. Changing it stops the bridge server, saves the new port (registry HKCU\Software\Billet Audio Works\Billet Pro\BridgePort + bridge-port.txt in the install folder), syncs the gateway config studio.port, and restarts the server on the new port. The token is NOT changed. Validation: 1024-65535, not a reserved Billet port (8001 gateway, 8002 Remote Control, 8188 ComfyUI, 9877 Blender, 9878 Ableton, 4455 OBS, 31416 Pro Tools, 4718 LUNA engine, 8790 LUNA bridge, 38452 Photoshop, 80/443 system). A bad port warns plainly and keeps the current port - never hangs, never aborts. Everything the tray connects to (status, Test Connection, server start) uses the configured port; the status window says the port plainly so Muse knows which port to connect on. Default 8000; existing installs keep 8000 unless the user changes it.
# v1.0.8 (2026-12-10): REMOTE NOT-INSTALLED PATH (Get-RemoteServerPath
# never checked the real install folder $INSTDIR\mcp\remote, and the
# tray lives in davinci-resolve-mcp so $PSScriptRoot was wrong too) +
# UPGRADE TAKEOVER (a surviving old tray held the mutex, so the new
# tray exited silently and old code stayed forever) + TITLE "Billet
# MCP Pro" (the tray now controls bridge + gateway + Remote Control).
# v1.0.17 (2026-12-10): BACKGROUND ACTIVITY INDICATOR (Fast: "can it have some type of indicator in the tray that lights up when actions are being done in the background?"). The gateway v0.6.6 writes activity.json (job, plain-language summary, started time) while any long tool runs; the tray polls it every 2 s and, while busy, swaps the tray icon for the same orange B with a glowing orange dot (pulsing), changes the tooltip to "WORKING: <what> (<elapsed>s)", shows the same line in the status window, and shows it as the first menu item. Idle = the normal orange B icon, normal tooltip. If activity.json is stale (>30 s old while busy) the gateway is assumed dead mid-job and the icon goes back to idle - never stuck lit. No new files needed: the busy icon is drawn at runtime from billet.ico.
# v1.0.19 (2026-12-11): 3D TRAY LOOK (Fast: "make a 3d version out of parts for this one too").
#   Same rule as the Editor Skin 1 frames and the overlay tachometer: the status window is built
#   OUT OF real 3D parts, rendered in Blender 5.3 (Look A Gunmetal Orange) - never flat panels +
#   a texture slapped on. Billet-Tray-3D-Build.py assembles 17 renders from the library
#   (Panel plates, Meter glow bars, Bolt heads, the Billet Tachometer + a NEW TurboRing bezel,
#   a NEW LED dome part) into branding\tray-3d\. The window keeps every label, button and
#   control in the same place - the renders are region frames behind them (labels go
#   transparent over their panel's render), the buttons get real 3D cap renders, the
#   services dots get real 3D LED renders (green/red/grey by live state), and a live
#   tachometer gauge next to the Status line points high when the bridge runs, low when
#   stopped. If the renders are missing, or a render is the wrong size, the window falls
#   back to the flat v1.0.18 skin - never a broken window, never a crash. The hero banner
#   is skipped while the 3D look is active (the 3D header is the banner). The token is
#   still shown in full in the live window (Fast copies it) - screenshots saved to the
#   workspace must have the token box redacted.
$script:TrayVersion = '1.0.22'

# --- Paths (resolved at runtime from environment variables only) -------------
# No user/machine-specific paths are baked in: this is a Billet Audio Works
# product for any Windows user. $env:LOCALAPPDATA / $env:USERPROFILE are
# resolved on the target machine.
$localAppData = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } elseif ($env:USERPROFILE) { Join-Path $env:USERPROFILE 'AppData\Local' } else { $env:TEMP }
$mcpRoot      = Join-Path $localAppData 'davinci-resolve-mcp'
$serverPy     = Join-Path $mcpRoot 'src\server.py'
$venvPython   = Join-Path $mcpRoot 'venv\Scripts\python.exe'
$venvPythonw  = Join-Path $mcpRoot 'venv\Scripts\pythonw.exe'
$resolveExe   = $null  # found by Find-ResolveExe below - general, any machine
$logDir       = Join-Path $mcpRoot 'logs'
$logFile      = Join-Path $logDir 'server.log'
$errFile      = Join-Path $logDir 'server-error.log'
$tokenFile    = Join-Path $mcpRoot '.mcp-token'
$heroImage    = Join-Path $mcpRoot 'hero-banner.jpg'
if (-not (Test-Path $heroImage)) { $heroImage = Join-Path $PSScriptRoot 'hero-banner.jpg' }
if (-not (Test-Path $heroImage)) { $heroImage = Join-Path $mcpRoot 'hero.jpg' }
if (-not (Test-Path $heroImage)) { $heroImage = Join-Path $PSScriptRoot 'hero.jpg' }

$script:serverProcess = $null
$script:token = ''
$script:mutex = $null
$script:statusForm = $null
# v1.0.19 VENV HEALTH: cached per tray session. $script:bridgeVenvOk is
# $true once the import probe has passed (so Start-Server does not pay
# the ~2 s probe on every watchdog retry); $script:venvRepairFailed is
# $true once a repair has failed, so the watchdog never loops pip
# installs forever - it reports the failure instead.
$script:bridgeVenvOk = $false
$script:venvRepairFailed = $false
$script:venvRepairFailedAt = $null
# True when a server started OUTSIDE this tray app (e.g. Fast's old manual
# black-window server) is already answering on port 8000. The tray uses
# it instead of starting a second one, and never kills it.
$script:serverAlreadyRunning = $false

# --- Bridge port (v1.3.5 / tray v1.0.10, Fast: port config, default 8000) ---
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
    param([int]$Port)
    if ($Port -lt 1024 -or $Port -gt 65535) { return "port $Port is out of range - pick 1024 to 65535 (default 8000)." }
    if ($script:BridgePortReserved.ContainsKey($Port)) { return "port $Port is already used by $($script:BridgePortReserved[$Port]) - pick another port, or keep the default 8000." }
    return ''
}
function Get-BridgePortFile { return (Join-Path $localAppData 'Billet Audio Works\Billet Pro\bridge-port.txt') }
function Get-BridgePort {
    # Stored port first (registry wins, bridge-port.txt is the fallback),
    # else the default 8000. An invalid / reserved stored value is
    # ignored with a log line, never trusted blindly.
    try {
        $v = (Get-ItemProperty -Path $script:BridgePortRegPath -Name 'BridgePort' -ErrorAction SilentlyContinue).BridgePort
        if ($v -and ("$v" -match '^\d+$')) {
            $p = [int]"$v"
            if (-not (Get-BridgePortReason -Port $p)) { return $p }
            Write-TrayLog "Stored bridge port $p in the registry is invalid or reserved - ignoring it and using the default 8000."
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
                Write-TrayLog "Stored bridge port $p in bridge-port.txt is invalid or reserved - ignoring it and using the default 8000."
            }
        }
    }
    return $script:BridgePortDefault
}
function Sync-GatewayBridgePort {
    # Same as the installer: the gateway reads bridge-port.txt at
    # runtime, but the shipped config should say the same thing.
    # Never rewrites the whole file; a miss is logged, never an error.
    param([int]$Port)
    $cfg = Join-Path $localAppData 'Billet Audio Works\MCP\billet_mcp_config.json'
    if (-not (Test-Path $cfg)) { $cfg = Join-Path $PSScriptRoot 'mcp\billet_mcp_config.json' }
    if (-not (Test-Path $cfg)) { return }
    try {
        $text = Get-Content -Path $cfg -Raw -Encoding UTF8 -ErrorAction Stop
        $m = [regex]::Match($text, '"studio"\s*:\s*\{[^}]*?"port"\s*:\s*\d+', [System.Text.RegularExpressions.RegexOptions]::Singleline)
        if ($m.Success) {
            $portMatch = [regex]::Match($m.Value, '"port"\s*:\s*\d+')
            $fixed = $m.Value.Substring(0, $portMatch.Index) + '"port": ' + $Port + $m.Value.Substring($portMatch.Index + $portMatch.Length)
            $text = $text.Substring(0, $m.Index) + $fixed + $text.Substring($m.Index + $m.Length)
            Set-Content -Path $cfg -Value $text -Encoding UTF8 -ErrorAction Stop
            Write-TrayLog "Gateway config studio.port set to $Port in $cfg"
        }
    } catch { Write-TrayLog "Could not update the gateway config studio.port in $cfg ($($_.Exception.Message)) - the gateway reads bridge-port.txt at runtime, so it still uses port $Port." }
}
function Set-BridgePort {
    # Save the port: registry (canonical) + bridge-port.txt, then sync
    # the gateway config. Token is untouched.
    param([int]$Port)
    try { New-Item -Path $script:BridgePortRegPath -Force -ErrorAction SilentlyContinue | Out-Null; Set-ItemProperty -Path $script:BridgePortRegPath -Name 'BridgePort' -Value "$Port" -ErrorAction Stop } catch { Write-TrayLog "Could not save the bridge port $Port to the registry ($($_.Exception.Message)) - bridge-port.txt is still written." }
    $f = Get-BridgePortFile
    try { New-Item -ItemType Directory -Force -Path (Split-Path $f -Parent) -ErrorAction SilentlyContinue | Out-Null; Set-Content -Path $f -Value "$Port" -Encoding Ascii -ErrorAction Stop } catch { Write-TrayLog "Could not write the bridge port to $f ($($_.Exception.Message))." }
    Sync-GatewayBridgePort -Port $Port
    $script:BridgePort = $Port
    Write-TrayLog "Bridge port changed to $Port (token unchanged). Muse must now connect on http://127.0.0.1:$Port/mcp - the status window shows this port plainly."
    return $true
}
function Test-BridgePortInUse {
    # True if something is already listening on this port (a quick TCP
    # connect, 800 ms). Used before switching to a port so Fast is
    # warned instead of silently stealing another app's port.
    param([int]$Port)
    $tcp = New-Object System.Net.Sockets.TcpClient
    try {
        $ar = $tcp.BeginConnect('127.0.0.1', $Port, $null, $null)
        if ($ar.AsyncWaitHandle.WaitOne(800)) { try { $tcp.EndConnect($ar) } catch { return $false }; return $true }
        return $false
    } catch { return $false } finally { $tcp.Close() }
}

$script:startFailureReason = ''

# True while the right-click menu is open - balloon tips and pop-ups
# are suppressed then, or they steal focus and close the menu.
$script:menuOpen = $false
$script:showEvent = $null

# Tray/server start log (v1.0.2): every server start attempt, failure
# reason and tray cleanup is written here, so a "Status: Stopped" is
# never unexplained. Never contains a token.
$trayServerLog = Join-Path $logDir 'tray-server.log'
function Write-TrayLog {
    param([string]$Text)
    try {
        New-Item -ItemType Directory -Force -Path $logDir | Out-Null
        "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') | $Text" | Out-File -FilePath $trayServerLog -Append -Encoding Ascii -ErrorAction SilentlyContinue
    } catch { }
}

# v1.3.5: resolve the configured bridge port once, up front (after
# Write-TrayLog is defined, because Get-BridgePort logs through it),
# so every status check, Test Connection and server start uses it.
$script:BridgePort = Get-BridgePort

# --- Tray look: 4 skins + dark menu (v1.0.14, Fast: "don't give me that plain look again!") ---
# NO plain / default Windows look anywhere. The 4 skins match the editor
# v3 renders exactly (same accent + panel colours). Default is Skin1
# Gunmetal Orange (Look A, approved 2026-12-09). The choice is saved
# (registry TraySkin + tray-skin.txt) and applies live to the status
# window, the tray menu and every dialog. "3D" cues WinForms can do:
# accent top stripe + header panel, 1px skin-coloured borders on
# buttons and panels, flat buttons with hover colour, round glowing
# status dots (ellipse region) in the services panel.
$script:BilletSkins = @{
    Skin1 = @{ Name = 'Gunmetal Orange'; Bg = '0E0E12'; Panel = '1C1C22'; Panel2 = '26262E'; Accent = 'FF6B1A'; AccentText = 'FFFFFF'; Muted = 'E8A33D'; Text = 'EDEDEF'; Dim = '96969E'; Border = '3C3C46'; Green = '39D353'; Red = 'FF6B6B'; Grey = '6E6E73'; SelBg = '99400F'; MenuBg = '1C1C22' }
    Skin2 = @{ Name = 'Carbon Gold';     Bg = '100D09'; Panel = '211D15'; Panel2 = '2B251B'; Accent = 'D4AF37'; AccentText = '1A1408'; Muted = 'D4AF37'; Text = 'F2EDE3'; Dim = 'AAA08C'; Border = '463A23'; Green = '4ADE80'; Red = 'FF6B6B'; Grey = '6E6A5E'; SelBg = '856E22'; MenuBg = '211D15' }
    Skin3 = @{ Name = 'Blueprint Cyan';  Bg = '0A1828'; Panel = '173A5E'; Panel2 = '2A5A8A'; Accent = '35E0E6'; AccentText = '06222B'; Muted = '78C8E6'; Text = 'EAF6FF'; Dim = '96B4CD'; Border = '3C6E96'; Green = '39D353'; Red = 'FF6B6B'; Grey = '6E7E8C'; SelBg = '14868A'; MenuBg = '173A5E' }
    Skin4 = @{ Name = 'Bunker Dark';     Bg = '0F0C1A'; Panel = '1D1830'; Panel2 = '2A2145'; Accent = 'A78BFA'; AccentText = '17102E'; Muted = 'BEAAFA'; Text = 'EDEAFF'; Dim = '9691B4'; Border = '463C6E'; Green = '4ADE80'; Red = 'FF6B6B'; Grey = '6E6A80'; SelBg = '645396'; MenuBg = '1D1830' }
}
$script:BilletSkinOrder = @('Skin1', 'Skin2', 'Skin3', 'Skin4')
function Get-BilletColor {
    param([string]$Hex)
    $r = [Convert]::ToInt32($Hex.Substring(0, 2), 16)
    $g = [Convert]::ToInt32($Hex.Substring(2, 2), 16)
    $b = [Convert]::ToInt32($Hex.Substring(4, 2), 16)
    return [System.Drawing.Color]::FromArgb($r, $g, $b)
}
function Get-BilletTraySkin {
    # Saved skin first (registry wins, tray-skin.txt is the fallback),
    # else Skin1 Gunmetal Orange. An unknown saved value is ignored.
    try {
        $v = (Get-ItemProperty -Path $script:BridgePortRegPath -Name 'TraySkin' -ErrorAction SilentlyContinue).TraySkin
        if ($v -and ($script:BilletSkinOrder -contains "$v")) { return "$v" }
    } catch { }
    $f = Join-Path $localAppData 'Billet Audio Works\Billet Pro\tray-skin.txt'
    if (Test-Path $f) {
        $raw = (Get-Content -Path $f -Raw -ErrorAction SilentlyContinue)
        if ($raw) { $raw = $raw.Trim(); if ($script:BilletSkinOrder -contains $raw) { return $raw } }
    }
    return 'Skin1'
}
function Set-BilletSkinOnControl {
    # Paint one control + all its children in the active skin. Control
    # Tags steer it: 'accent' = accent button / header title, 'hint' =
    # muted gold text, 'error' = red text, 'state-ok' / 'state-down' /
    # 'state-missing' = service state word, 'dot' = status dot (the
    # services panel owns its colour - never repainted here), 'stripe'
    # = accent top stripe, 'header' = header panel, 'border' = 1px
    # frame panel. Never throws - a control that cannot be painted is
    # left alone, the tray never dies over a colour.
    param($Control)
    $s = $script:BilletSkin
    if (-not $s -or -not $Control) { return }
    if ($Control.Tag -eq 'dot') { return }
    try {
        if ($Control -is [System.Windows.Forms.Form]) {
            $Control.BackColor = Get-BilletColor -Hex $s.Bg
            $Control.ForeColor = Get-BilletColor -Hex $s.Text
        }
        elseif ($Control -is [System.Windows.Forms.Label]) {
            if ($Control.Parent) { try { $Control.BackColor = $Control.Parent.BackColor } catch { $Control.BackColor = Get-BilletColor -Hex $s.Bg } }
            else { $Control.BackColor = Get-BilletColor -Hex $s.Bg }
            if ($Control.Tag -eq 'accent') { $Control.ForeColor = Get-BilletColor -Hex $s.Accent }
            elseif ($Control.Tag -eq 'hint') { $Control.ForeColor = Get-BilletColor -Hex $s.Muted }
            elseif ($Control.Tag -eq 'error') { $Control.ForeColor = Get-BilletColor -Hex $s.Red }
            elseif ($Control.Tag -eq 'state-ok') { $Control.ForeColor = Get-BilletColor -Hex $s.Green }
            elseif ($Control.Tag -eq 'state-down') { $Control.ForeColor = Get-BilletColor -Hex $s.Red }
            elseif ($Control.Tag -eq 'state-missing') { $Control.ForeColor = Get-BilletColor -Hex $s.Grey }
            else { $Control.ForeColor = Get-BilletColor -Hex $s.Text }
        }
        elseif ($Control -is [System.Windows.Forms.TextBox]) {
            $Control.BackColor = Get-BilletColor -Hex $s.Panel
            $Control.ForeColor = Get-BilletColor -Hex $s.Text
            $Control.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
        }
        elseif ($Control -is [System.Windows.Forms.Button]) {
            $Control.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
            $Control.FlatAppearance.BorderSize = 1
            $Control.FlatAppearance.MouseOverBackColor = Get-BilletColor -Hex $s.Panel2
            $Control.FlatAppearance.MouseDownBackColor = Get-BilletColor -Hex $s.Panel2
            if ($Control.Tag -eq 'accent') {
                $Control.BackColor = Get-BilletColor -Hex $s.Accent
                $Control.ForeColor = Get-BilletColor -Hex $s.AccentText
                $Control.FlatAppearance.BorderColor = Get-BilletColor -Hex $s.Accent
            } else {
                $Control.BackColor = Get-BilletColor -Hex $s.Panel
                $Control.ForeColor = Get-BilletColor -Hex $s.Text
                $Control.FlatAppearance.BorderColor = Get-BilletColor -Hex $s.Border
            }
        }
        elseif ($Control -is [System.Windows.Forms.Panel]) {
            if ($Control.Tag -eq 'stripe') { $Control.BackColor = Get-BilletColor -Hex $s.Accent }
            elseif ($Control.Tag -eq 'header') { $Control.BackColor = Get-BilletColor -Hex $s.Panel2 }
            elseif ($Control.Tag -eq 'border') { $Control.BackColor = Get-BilletColor -Hex $s.Border }
            else { $Control.BackColor = Get-BilletColor -Hex $s.Panel }
        }
        elseif ($Control -is [System.Windows.Forms.ComboBox]) {
            $Control.BackColor = Get-BilletColor -Hex $s.Panel
            $Control.ForeColor = Get-BilletColor -Hex $s.Text
            $Control.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
        }
        elseif ($Control -is [System.Windows.Forms.ListBox]) {
            $Control.BackColor = Get-BilletColor -Hex $s.Panel
            $Control.ForeColor = Get-BilletColor -Hex $s.Text
        }
    } catch { }
    foreach ($child in @($Control.Controls)) { Set-BilletSkinOnControl -Control $child }
}
function Set-BilletSkinOnForm {
    param($Form)
    if (-not $Form) { return }
    Set-BilletSkinOnControl -Control $Form
}
$script:BilletMenuColorsCode = @'
using System.Drawing;
using System.Windows.Forms;
public class BilletMenuColors : ProfessionalColorTable {
    private Color _dropDownBg; private Color _border; private Color _selBg; private Color _selBorder; private Color _sep; private Color _checkBg;
    private static Color C(string hex) { return ColorTranslator.FromHtml("#" + hex); }
    public BilletMenuColors(string dropDownBg, string border, string selBg, string selBorder, string sep, string checkBg) {
        _dropDownBg = C(dropDownBg); _border = C(border); _selBg = C(selBg); _selBorder = C(selBorder); _sep = C(sep); _checkBg = C(checkBg);
    }
    public override Color ToolStripDropDownBackground { get { return _dropDownBg; } }
    public override Color MenuBorder { get { return _border; } }
    public override Color MenuItemBorder { get { return _selBorder; } }
    public override Color MenuItemSelected { get { return _selBg; } }
    public override Color MenuItemSelectedGradientBegin { get { return _selBg; } }
    public override Color MenuItemSelectedGradientEnd { get { return _selBg; } }
    public override Color MenuItemPressedGradientBegin { get { return _selBg; } }
    public override Color MenuItemPressedGradientEnd { get { return _selBg; } }
    public override Color SeparatorDark { get { return _sep; } }
    public override Color SeparatorLight { get { return _sep; } }
    public override Color ImageMarginGradientBegin { get { return _dropDownBg; } }
    public override Color ImageMarginGradientMiddle { get { return _dropDownBg; } }
    public override Color ImageMarginGradientEnd { get { return _dropDownBg; } }
    public override Color CheckBackground { get { return _checkBg; } }
    public override Color CheckSelectedBackground { get { return _selBg; } }
    public override Color CheckPressedBackground { get { return _selBg; } }
    public override Color ToolStripBorder { get { return _border; } }
}
// v1.0.16: the renderer draws the item TEXT itself, so disabled items are
// never left to WinForms' system-grey disabled text (washed out on white,
// low contrast on dark). Enabled/selected = skin Text, disabled = skin Dim.
public class BilletMenuRenderer : ToolStripProfessionalRenderer {
    private Color _text; private Color _disabledText;
    private static Color C2(string hex) { return ColorTranslator.FromHtml("#" + hex); }
    public BilletMenuRenderer(ProfessionalColorTable table, string text, string disabledText) : base(table) {
        _text = C2(text); _disabledText = C2(disabledText);
    }
    protected override void OnRenderItemText(ToolStripItemTextRenderEventArgs e) {
        e.TextColor = e.Item.Enabled ? _text : _disabledText;
        base.OnRenderItemText(e);
    }
}
'@
$script:BilletMenuColorsLoaded = $false
# v1.0.16: true ONLY once the dark renderer is confirmed applied. The item
# ForeColor (set in Set-BilletMenuItemsSkin) must match the background that
# is REALLY there - light text on a dark menu, dark text on the fallback
# white menu. Never light text on a background we only hoped was dark.
$script:BilletMenuDarkApplied = $false
function Set-BilletMenuItemsSkin {
    # The renderer draws item text (v1.0.16) - ForeColor is the fallback
    # for the default menu, so it must match the background that is
    # really there: skin Text on the dark menu, near-black on white.
    param($Items)
    $s = $script:BilletSkin
    if (-not $s) { return }
    $fgHex = if ($script:BilletMenuDarkApplied) { $s.Text } else { '1A1A1A' }
    foreach ($item in @($Items)) {
        try { $item.ForeColor = Get-BilletColor -Hex $fgHex } catch { }
        if (($item -is [System.Windows.Forms.ToolStripMenuItem]) -and $item.DropDownItems -and ($item.DropDownItems.Count -gt 0)) {
            Set-BilletMenuItemsSkin -Items $item.DropDownItems
        }
    }
}
function Set-BilletMenuSkin {
    # Dark tray menu in the active skin. The C# colour table + renderer
    # are compiled once (Add-Type); if that ever fails the menu falls
    # back to the default white look WITH DARK TEXT (v1.0.16 - the old
    # code kept the near-white ForeColor on the white menu, so the text
    # was invisible) - logged, never fatal.
    if (-not $script:trayMenu) { return }
    $s = $script:BilletSkin
    if (-not $s) { return }
    try {
        if ($script:BilletMenuSkinApplied -ne $script:BilletSkinName) {
            if (-not $script:BilletMenuColorsLoaded) {
                Add-Type -TypeDefinition $script:BilletMenuColorsCode -ReferencedAssemblies System.Windows.Forms, System.Drawing -ErrorAction Stop  # v1.0.21: Forms/Drawing references
                $script:BilletMenuColorsLoaded = $true
            }
            $colors = New-Object BilletMenuColors($s.MenuBg, $s.Border, $s.SelBg, $s.Accent, $s.Border, $s.Accent)
            $script:trayMenu.Renderer = New-Object BilletMenuRenderer($colors, $s.Text, $s.Dim)
            $script:BilletMenuDarkApplied = $true
            $script:BilletMenuSkinApplied = $script:BilletSkinName
        }
    } catch {
        $script:BilletMenuDarkApplied = $false
        $script:BilletMenuSkinApplied = $null
        try { $script:trayMenu.Renderer = New-Object System.Windows.Forms.ToolStripProfessionalRenderer } catch { }
        Write-TrayLog "Menu skin failed ($($_.Exception.Message)) - using the default white menu with dark text so it stays readable."
    }
    Set-BilletMenuItemsSkin -Items $script:trayMenu.Items
    if ($script:skinMenuItems) {
        foreach ($k in @($script:skinMenuItems.Keys)) {
            try { $script:skinMenuItems[$k].Checked = ($k -eq $script:BilletSkinName) } catch { }
        }
    }
}
function Set-BilletTraySkin {
    # Switch skin + save the choice + repaint everything live (open
    # status window, tray menu). A bad name falls back to Skin1.
    param([string]$SkinName)
    if ($script:BilletSkins.Keys -notcontains $SkinName) { $SkinName = 'Skin1' }
    $script:BilletSkinName = $SkinName
    $script:BilletSkin = $script:BilletSkins[$SkinName]
    try { New-Item -Path $script:BridgePortRegPath -Force -ErrorAction SilentlyContinue | Out-Null; Set-ItemProperty -Path $script:BridgePortRegPath -Name 'TraySkin' -Value $SkinName -ErrorAction Stop } catch { }
    $f = Join-Path $localAppData 'Billet Audio Works\Billet Pro\tray-skin.txt'
    try { New-Item -ItemType Directory -Force -Path (Split-Path $f -Parent) -ErrorAction SilentlyContinue | Out-Null; Set-Content -Path $f -Value $SkinName -Encoding Ascii -ErrorAction Stop } catch { }
    Write-TrayLog "Tray look: $($script:BilletSkin.Name) skin active."
    if ($script:statusForm -and -not $script:statusForm.IsDisposed) {
        try { Set-BilletSkinOnForm -Form $script:statusForm; Update-ServicePanel; Set-BilletTray3DLook -Form $script:statusForm | Out-Null } catch { Write-TrayLog "Tray look apply to status window failed: $($_.Exception.Message)" }
    }
    Set-BilletMenuSkin
}
$script:BilletSkinName = Get-BilletTraySkin
$script:BilletSkin = $script:BilletSkins[$script:BilletSkinName]

function Show-BilletMessage {
    # Skinned replacement for [System.Windows.Forms.MessageBox]::Show
    # with an OK button - same text, Billet look, never the plain
    # Windows dialog. $Kind 'Warning' gets a red title label.
    param([string]$Message, [string]$Title = 'Billet MCP Suite',
          [string]$Kind = 'Information')
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = $Title
    $dlg.Size = New-Object System.Drawing.Size(520, 300)
    $dlg.StartPosition = 'CenterScreen'
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.TopMost = $true
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = if ($Kind -eq 'Warning') { 'Warning' } else { 'Billet MCP Suite' }
    $lbl.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
    $lbl.Location = New-Object System.Drawing.Point(16, 12)
    $lbl.Size = New-Object System.Drawing.Size(470, 22)
    if ($Kind -eq 'Warning') { $lbl.Tag = 'error' }
    $dlg.Controls.Add($lbl)
    $txt = New-Object System.Windows.Forms.TextBox
    $txt.Multiline = $true
    $txt.ReadOnly = $true
    $txt.ScrollBars = 'Vertical'
    $txt.Text = $Message
    $txt.Location = New-Object System.Drawing.Point(16, 40)
    $txt.Size = New-Object System.Drawing.Size(470, 180)
    $dlg.Controls.Add($txt)
    $ok = New-Object System.Windows.Forms.Button
    $ok.Text = 'OK'
    $ok.Tag = 'accent'
    $ok.Location = New-Object System.Drawing.Point(396, 232)
    $ok.Size = New-Object System.Drawing.Size(90, 28)
    $ok.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $dlg.Controls.Add($ok)
    $dlg.AcceptButton = $ok
    Set-BilletSkinOnForm -Form $dlg
    $dlg.ShowDialog() | Out-Null
}

function Show-BilletConfirm {
    # Skinned Yes/No confirmation. Returns $true for Yes, $false for
    # No (or if the window is closed). Same Billet look as the message.
    param([string]$Message, [string]$Title = 'Billet MCP Suite')
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = $Title
    $dlg.Size = New-Object System.Drawing.Size(520, 300)
    $dlg.StartPosition = 'CenterScreen'
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.TopMost = $true
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = 'Please confirm'
    $lbl.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
    $lbl.Location = New-Object System.Drawing.Point(16, 12)
    $lbl.Size = New-Object System.Drawing.Size(470, 22)
    $dlg.Controls.Add($lbl)
    $txt = New-Object System.Windows.Forms.TextBox
    $txt.Multiline = $true
    $txt.ReadOnly = $true
    $txt.ScrollBars = 'Vertical'
    $txt.Text = $Message
    $txt.Location = New-Object System.Drawing.Point(16, 40)
    $txt.Size = New-Object System.Drawing.Size(470, 180)
    $dlg.Controls.Add($txt)
    $yes = New-Object System.Windows.Forms.Button
    $yes.Text = 'Yes'
    $yes.Tag = 'accent'
    $yes.Location = New-Object System.Drawing.Point(296, 232)
    $yes.Size = New-Object System.Drawing.Size(90, 28)
    $yes.DialogResult = [System.Windows.Forms.DialogResult]::Yes
    $dlg.Controls.Add($yes)
    $no = New-Object System.Windows.Forms.Button
    $no.Text = 'No'
    $no.Location = New-Object System.Drawing.Point(396, 232)
    $no.Size = New-Object System.Drawing.Size(90, 28)
    $no.DialogResult = [System.Windows.Forms.DialogResult]::No
    $dlg.Controls.Add($no)
    $dlg.AcceptButton = $yes
    $dlg.CancelButton = $no
    Set-BilletSkinOnForm -Form $dlg
    return ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::Yes)
}

# --- Single instance: a second copy just exits ----------------------------------

function Get-AntivirusBlockReason {
    # ANTIVIRUS DETECTION (v1.0.6, Fast: fix the antivirus item). The
    # tray cannot fix antivirus, so it DETECTS it plainly: venv Python
    # gone while server.py is still there, a Windows Defender detection
    # for a Billet / Python path, or a virus / quarantine note in the
    # server error log. Returns '' when there is no sign of antivirus,
    # or a plain-language reason + whitelist steps. Never a token.
    $why = @()
    if ((Test-Path $serverPy) -and (-not (Test-Path $venvPython)) -and (-not (Test-Path $venvPythonw))) { $why += 'the bridge Python (venv) is gone but server.py is still there - antivirus usually quarantines pythonw.exe / venv Python, not server.py' }
    try {
        if (Get-Command Get-MpThreatDetection -ErrorAction SilentlyContinue) {
            $hits = @(Get-MpThreatDetection -ErrorAction SilentlyContinue | Where-Object { ($_.Resources -join ' ') -match 'davinci-resolve-mcp|Billet|python' })
            if ($hits.Count -gt 0) { $why += "Windows Defender recorded $($hits.Count) detection(s) for a Billet / Python path (see Windows Security > Protection history)" }
        }
    } catch { }
    try {
        if (Test-Path $errFile) {
            $tail = Get-Content $errFile -Tail 20 -ErrorAction SilentlyContinue
            if (($tail -join ' ') -match 'virus|quarantine|0x800704EC|blocked by') { $why += 'the server error log mentions a virus / quarantine / blocked file' }
        }
    } catch { }
    if ($why.Count -eq 0) { return '' }
    $billetDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works'
    return 'ANTIVIRUS SUSPECTED: ' + ($why -join '; ') + '. This is a false positive - Billet MCP Suite is not a virus. Whitelist these folders in Windows Security > Virus and threat protection > Manage settings > Exclusions > Add folder: ' + $mcpRoot + ' and ' + $billetDir + '. Then run Billet-MCP-Suite-Setup.exe again to reinstall the missing files, or restore them from Windows Security > Protection history > Quarantine.'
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

function Get-RemoteToken {
    # The Billet MCP Suite / Remote Control fixed token (shared file).
    # Never printed to a log - only copied to the clipboard by the
    # tray menu item, so Fast can send it to Muse once.
    $tf = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP\.billet-mcp-token'
    if (Test-Path $tf) { $t = (Get-Content -Path $tf -Raw -ErrorAction SilentlyContinue); if ($t) { return $t.Trim() } }
    return ''
}

function Ensure-RemoteToken {
    # STANDALONE (v1.0.6): Remote Control works WITHOUT Billet MCP Suite.
    # If there is no token file yet, generate the fixed token once here
    # (same method as the gateway launcher: 32 random bytes, base64,
    # user-only) instead of failing and telling Fast to run the gateway.
    # When the gateway IS installed it shares this same file, so
    # combined mode still works. Returns $true when a token exists.
    $tf = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP\.billet-mcp-token'
    if ((Test-Path $tf) -and ((Get-Item $tf).Length -ge 20)) { return $true }
    try {
        $root = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP'
        New-Item -ItemType Directory -Force -Path $root | Out-Null
        $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
        $bytes = New-Object byte[] 32; $rng.GetBytes($bytes); $rng.Dispose()
        $token = [Convert]::ToBase64String($bytes) -replace '[+/=]',''
        $token | Set-Content -Path $tf -Encoding ascii -NoNewline
        try { icacls $tf /inheritance:r /grant:r "$env:USERNAME:(R,W)" | Out-Null } catch { }
        Write-TrayLog 'Remote Control token GENERATED once (shared with Billet MCP Suite - same file). Send it to Muse once from the tray menu: Copy Remote Control Token.'
        return $true
    } catch {
        Write-TrayLog "Remote Control token FAILED to generate: $($_.Exception.Message)"
        return $false
    }
}

function Test-GatewayRunning {
    try {
        $tcp = New-Object System.Net.Sockets.TcpClient
        $ar = $tcp.BeginConnect('127.0.0.1', 8001, $null, $null)
        if ($ar.AsyncWaitHandle.WaitOne(800)) { $tcp.EndConnect($ar); $tcp.Close(); return $true }
        $tcp.Close()
    } catch { }
    return $false
}

function Get-GatewayScriptPath {
    $cands = @(
        (Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\mcp\Start-Billet-MCP.ps1'),
        (Join-Path $PSScriptRoot 'mcp\Start-Billet-MCP.ps1')
    )
    foreach ($c in $cands) { if (Test-Path $c) { return $c } }
    return $null
}

# TWO layers (2026-12-09): a named mutex AND a command-line check.
# Fast Alt-Tabbed and saw ~20 Billet MCP Suite windows: those were status
# forms opened once per tray click (now a singleton, see
# Show-StatusForm), but a second tray copy must never spawn another
# window either. If another powershell.exe is already running
# Billet-MCP-Pro-Tray.ps1, exit silently - do not open a status window,
# do not start a second server.
# Single instance (v1.0.2): GLOBAL mutex, held for the tray lifetime.
# v1.0.1 used a local mutex + a CIM check that made a NEW tray exit
# silently whenever ANY old tray was still running - and the installer
# kept the NEWEST tray, which was an OLD pre-1.0.1 copy (no mutex,
# modal ShowDialog, Click on both buttons). So Fast kept running OLD
# code. Now: a second copy SETS the show-status event (bringing the
# running tray's window to the front) and exits. The running copy,
# once it holds the mutex, kills any OTHER tray powershell processes
# - those can only be old-version copies that never held this mutex.
$script:showEvent = $null
try { $script:showEvent = New-Object System.Threading.EventWaitHandle($false, [System.Threading.EventResetMode]::ManualReset, 'Global\BilletProTrayShowStatus') } catch { }
# UPGRADE TAKEOVER (v1.0.8): the installer kills old trays first, but
# if one survives (Fast's tower kept running v1.0.6 after the v1.3.2
# install aborted, and the installer cleanup had reported "No tray
# process running yet"), the NEW tray used to exit silently on this
# Global mutex and the OLD code stayed forever - Test Connection did
# nothing, the title bar stayed 1.0.6. Now: if another tray is running
# an OLDER version than this one, kill it and take over. Same or newer
# version: leave it alone, the mutex + show-event path below handles it.
try {
    $otherTrays = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -like '*Billet-MCP-Pro-Tray*' -and $_.ProcessId -ne $PID })
    foreach ($o in $otherTrays) {
        $otherVer = $null
        if ($o.CommandLine -match '-File\s+"([^"]+Billet-MCP-Pro-Tray\.ps1)"') {
            $otherFile = $Matches[1]
            if (Test-Path $otherFile) {
                $otherTxt = Get-Content $otherFile -Raw -ErrorAction SilentlyContinue
                if ($otherTxt -match "TrayVersion\s*=\s*'([^']+)'") { $otherVer = $Matches[1] }
            }
        }
        if ($otherVer) {
            try {
                if ([version]$otherVer -lt [version]$script:TrayVersion) {
                    Write-TrayLog "Upgrade takeover: another tray v$otherVer is running (PID $($o.ProcessId)) - this tray is v$($script:TrayVersion), stopping the old one."
                    try { Stop-Process -Id $o.ProcessId -Force -ErrorAction SilentlyContinue } catch { }
                    Start-Sleep -Seconds 1
                }
            } catch { }
        }
    }
} catch { }
$script:mutex = New-Object System.Threading.Mutex($false, 'Global\BilletProTrayApp')
if (-not $script:mutex.WaitOne(0)) {
    # Another (new) tray owns the mutex: ask it to show its window.
    try {
        $ev = [System.Threading.EventWaitHandle]::OpenExisting('Global\BilletProTrayShowStatus')
        try { $ev.Set() | Out-Null } catch { }
        try { $ev.Dispose() } catch { }
    } catch { }
    exit
}
try {
    $otherTray = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -like '*Billet-MCP-Pro-Tray*' -and $_.ProcessId -ne $PID })
    if ($otherTray.Count -gt 0) {
        # Old-version tray copies (they never held the Global mutex).
        # Kill them - the new tray is the only one now. Their orphan
        # status windows die with them. Never touch Studio or python.
        foreach ($t in $otherTray) { try { Stop-Process -Id $t.ProcessId -Force -ErrorAction SilentlyContinue } catch { } }
        Write-TrayLog "Killed $($otherTray.Count) old tray process(es) at startup; this v$($script:TrayVersion) tray is now the only one."
    }
} catch { }

# STAY-UP (v1.0.4): a missing bridge used to exit 1 here - NO tray icon,
# NO way to see why, and the installer then reported "tray not running".
# Now the tray records the reason, keeps going, shows it in the status
# window, and the watchdog below retries the start when the files appear.
# Nothing here ever exits the tray for a missing bridge.
$script:bridgeMissing = @()
if (-not (Test-Path $serverPy)) { $script:bridgeMissing += "Bridge server file missing: $serverPy - run Billet-MCP-Suite-Setup.exe (bridge setup) to install it. The tray stays up and retries automatically when the files appear." }
if (-not (Test-Path $venvPython)) { $script:bridgeMissing += "Bridge Python missing: $venvPython - run Billet-MCP-Suite-Setup.exe (bridge setup) to install it. The tray stays up and retries automatically when the files appear." }
if ($script:bridgeMissing.Count -gt 0) { Write-TrayLog ("BRIDGE MISSING - tray stays up: " + ($script:bridgeMissing -join ' | ')) }

function Test-ServerResponding {
    # True if a server is already answering on the configured bridge port.
    # SILENT + FAST (2026-12-09): the old version used Invoke-WebRequest,
    # which throws a TerminatingError on the expected 401 and blocks the
    # UI thread for up to 3 seconds on every call. The 5-second timer
    # called it on the UI thread, so the status window froze and clicks
    # (Close / X / buttons) never got processed. This version does a
    # plain TCP connect with an 800 ms timeout, no HTTP, no exceptions
    # surfaced, no UI block. A listening port is proof enough here;
    # the MCP check itself happens when Muse connects.
    try {
        $tcp = New-Object System.Net.Sockets.TcpClient
        try {
            $ar = $tcp.BeginConnect('127.0.0.1', $script:BridgePort, $null, $null)
            if ($ar.AsyncWaitHandle.WaitOne(800)) {
                try { $tcp.EndConnect($ar) } catch { return $false }
                return $true
            }
            return $false
        } finally { try { $tcp.Close() } catch { } }
    } catch { return $false }
}

function Find-ResolveExe {
    # General Studio detection, same order as the installer: standard
    # path first (explicit), then running process EXACT name "Resolve",
    # then standard folders on every drive, registry (App Paths +
    # Uninstall, both views), shortcuts, PATH, bounded custom-folder
    # search. Returns a path or $null - never throws.
    # HARDENING (2026-12-09): only a file literally named Resolve.exe
    # counts, and only an EXACT process name "Resolve" - the old '^Resolve'
    # match also matched the installer itself ("Billet-MCP-Pro-Setup (2).exe").
    # 0. Standard path first, explicitly.
    foreach ($stdPath in @('C:\Program Files\Blackmagic Design\DaVinci Resolve\Resolve.exe', (Join-Path $env:ProgramFiles 'Blackmagic Design\DaVinci Resolve\Resolve.exe'))) {
        if ($stdPath -and ([System.IO.Path]::GetFileName($stdPath) -eq 'Resolve.exe') -and (Test-Path $stdPath)) { return $stdPath }
    }
    try {
        foreach ($proc in (Get-Process -Name 'Resolve' -ErrorAction SilentlyContinue)) {
            try { if ($proc.Path -and ([System.IO.Path]::GetFileName($proc.Path) -eq 'Resolve.exe') -and (Test-Path $proc.Path)) { return $proc.Path } } catch { }
        }
    } catch { }
    $drives = @()
    try { $drives = (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | Where-Object { $_.Root -match '^[A-Z]:\\$' } | Select-Object -ExpandProperty Root) } catch { }
    foreach ($d in @(@('C:\', 'D:\', 'E:\') | Where-Object { Test-Path -LiteralPath $_ })) { if ($drives -notcontains $d) { $drives += $d } }
    foreach ($drive in $drives) {
        foreach ($pf in @('Program Files', 'Program Files (x86)')) {
            $p = Join-Path $drive "$pf\Blackmagic Design\DaVinci Resolve\Resolve.exe"
            if (Test-Path $p) { return $p }
        }
        $p = Join-Path $drive 'Blackmagic Design\DaVinci Resolve\Resolve.exe'
        if (Test-Path $p) { return $p }
    }
    foreach ($pfEnv in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if ($pfEnv) { $p = Join-Path $pfEnv 'Blackmagic Design\DaVinci Resolve\Resolve.exe'; if (Test-Path $p) { return $p } }
    }
    foreach ($hive in @('HKLM', 'HKCU')) {
        try {
            $appPath = (Get-ItemProperty -Path "$hive`:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\Resolve.exe" -ErrorAction SilentlyContinue).'(default)'
            if ($appPath -and (Test-Path $appPath)) { return $appPath }
        } catch { }
        foreach ($view in @('', '\WOW6432Node')) {
            try {
                foreach ($key in (Get-ChildItem -Path "$hive`:\SOFTWARE$view\Microsoft\Windows\CurrentVersion\Uninstall" -ErrorAction SilentlyContinue)) {
                    try {
                        $props = Get-ItemProperty -Path $key.PSPath -ErrorAction SilentlyContinue
                        if ($props.DisplayName -match 'DaVinci Resolve Studio' -and $props.InstallLocation) {
                            $p = Join-Path $props.InstallLocation 'Resolve.exe'
                            if (Test-Path $p) { return $p }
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
                        if ($target -match 'Resolve\.exe$' -and (Test-Path $target)) { return $target }
                    } catch { }
                }
            }
        }
    } catch { }
    try {
        $cmd = Get-Command 'Resolve.exe' -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Source -and (Test-Path $cmd.Source)) { return $cmd.Source }
    } catch { }
    return $null
}
$resolveExe = Find-ResolveExe

function Show-StartFailure {
    param([string]$Reason)
    $script:startFailureReason = $Reason
    Write-TrayLog "START FAILURE: $Reason (log: $logFile, error log: $errFile)"
    if ($script:menuOpen) {
        # The menu is open right now: a MessageBox / balloon would
        # steal focus and close the menu. Just record the reason -
        # the status window shows it, and Update-Status refreshes
        # the tooltip.
        Update-Status
        return
    }
    $msg = "Billet MCP Suite server did not start.`n`n$Reason`n`nLog: $logFile`nError log: $errFile`n`nThe tray icon stays up so you can right-click it and choose Show Status. Close the old black server window first if one is still open, then click Start Server."
    try { $notifyIcon.ShowBalloonTip(8000, 'Billet MCP Suite - server did not start', "$Reason See log: $logFile", [System.Windows.Forms.ToolTipIcon]::Error) } catch { }
    Show-BilletMessage -Message $msg -Title 'Billet MCP Suite - server did not start' -Kind Warning
}

function New-FixedToken {
    # Strong random token, 48 chars from a URL-safe alphabet.
    # PS 5.1-COMPATIBLE (2026-12-09): RandomNumberGenerator::Fill does not
    # exist in .NET Framework 4.x / Windows PowerShell 5.1 (it is .NET
    # Core / 5+ only) and threw MethodNotFound. Create() + GetBytes()
    # exists in .NET Framework 4.x AND in .NET Core / PS 7.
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
        # rejects. .NET ACL has no such problem, PS 5.1 and PS 7.
        $currentUser = $null
        try { $currentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name } catch { }
        if (-not $currentUser) { $currentUser = $env:USERNAME }
        $acl = Get-Acl -Path $Path -ErrorAction Stop
        $acl.SetAccessRuleProtection($true, $false)
        $rule = New-Object System.Security.AccessControl.FileSystemAccessRule($currentUser, 'Read,Write', 'Allow')
        $acl.SetAccessRule($rule)
        Set-Acl -Path $Path -AclObject $acl -ErrorAction Stop
    } catch { }
}

function Get-FixedToken {
    # The fixed token lives only on this tower. Reused on every start, so
    # Muse connects automatically after Fast sends it once.
    if (Test-Path $tokenFile) {
        $t = (Get-Content -Path $tokenFile -Raw -ErrorAction SilentlyContinue)
        if ($t) { return $t.Trim() }
    }
    return ''
}

function Get-ServerToken {
    $fixed = Get-FixedToken
    if ($fixed) { return $fixed }
    if (Test-Path $logFile) {
        $text = Get-Content -Path $logFile -Raw -ErrorAction SilentlyContinue
        if ($text -match 'bearer token for this session:\s*(\S+)') {
            return $Matches[1]
        }
    }
    return ''
}

function Test-ServerRunning {
    # CHEAP first: a local process we started that has not exited is
    # running - no network call needed. Only if there is no local
    # process do we do the (fast, silent TCP) port check. This keeps
    # the 5-second timer and the Refresh button from blocking the UI.
    if (($null -ne $script:serverProcess) -and (-not $script:serverProcess.HasExited)) { return $true }
    if ($script:serverAlreadyRunning) { return (Test-ServerResponding) }
    return $false
}

function Stop-OldServer {
    # Only ever stop a process that is HOLDING the configured bridge port but NOT
    # responding (a stale / crashed server). A responding server is a
    # working server - never kill it blindly. v1.0.0 killed any Python on
    # 8000, including Fast's working manual server.
    if (Test-ServerResponding) { return }
    try {
        $connections = Get-NetTCPConnection -LocalPort $script:BridgePort -State Listen -ErrorAction SilentlyContinue
        foreach ($connection in $connections) {
            $proc = Get-Process -Id $connection.OwningProcess -ErrorAction SilentlyContinue
            if ($proc -and ($proc.ProcessName -match 'python')) {
                Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
            }
        }
    } catch {
        # Get-NetTCPConnection is not available on very old Windows; ignore.
    }
}

# --- Bridge venv health + repair (v1.0.19, 2026-12-11) -------------------------
# ROOT CAUSE of Fast's port-8000 failures: the bridge venv existed
# (server.py + venv\Scripts\python.exe both present) but its
# site-packages held ONLY pip - no mcp, no anyio, nothing. server.py died
# at import (src/utils/mcp_stdio.py line 8: import anyio) with
# ModuleNotFoundError: No module named 'anyio', exit code 1, and the tray
# could only say "exited straight away (exit code 1)". File existence is
# NOT proof the venv works - only an import probe is. The repair is
# upstream install.py's own install_dependencies, run against the
# existing venv: pip install "mcp[cli]>=1.30,<2", then -r
# requirements.txt (pyaaf2 + the same mcp pin). The <2 pin is
# load-bearing: SDK 2.x dropped mcp.server.fastmcp, which server.py
# imports. Needs internet; a few minutes on a first repair.
function Test-BridgeVenv {
    # $true when the venv Python can import mcp.server.fastmcp + anyio.
    # $false when the venv Python is missing, the import fails, or the
    # probe hangs (>30 s). No UI, no pop-up - the caller decides.
    if (-not (Test-Path $venvPython)) { return $false }
    try {
        $proc = Start-Process -FilePath $venvPython -ArgumentList '-c', '"import mcp.server.fastmcp, anyio"' -WindowStyle Hidden -PassThru -ErrorAction Stop
        $null = $proc.Handle  # v1.0.20: cache the handle so ExitCode is not `$null on Windows PowerShell 5.1
        if (-not $proc.WaitForExit(30000)) {
            try { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue } catch { }
            return $false
        }
        return ($proc.ExitCode -eq 0)
    } catch { return $false }
}

function Invoke-VenvPip {
    # Runs the venv pip hidden, pumping the WinForms message loop while
    # it runs so the tray / status window stays responsive, with a
    # timeout. Returns the exit code, or $null when pip is missing,
    # could not start, or timed out.
    # v1.0.22: "<venv python> -m pip" instead of pip.exe (pip.exe has the venv's original
    # python path baked in and breaks after the venv is moved); args with spaces quoted
    # (PS 5.1 Start-Process does not quote list items).
    param([string[]]$PipArgs, [int]$TimeoutSeconds = 600, [string]$Module = 'pip')
    if (-not (Test-Path $venvPython)) { return $null }
    $outLog = Join-Path $env:TEMP 'billet-venv-pip-out.log'
    $errLog = Join-Path $env:TEMP 'billet-venv-pip-err.log'
    $argList = @('-m', $Module) + @($PipArgs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } })
    try {
        $proc = Start-Process -FilePath $venvPython -ArgumentList $argList -WindowStyle Hidden -PassThru -RedirectStandardOutput $outLog -RedirectStandardError $errLog -ErrorAction Stop
        $null = $proc.Handle  # v1.0.20: cache the handle so ExitCode is not `$null on Windows PowerShell 5.1
    } catch { return $null }
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while (-not $proc.HasExited) {
        if ((Get-Date) -ge $deadline) {
            try { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue } catch { }
            return $null
        }
        Start-Sleep -Milliseconds 500
        try { [System.Windows.Forms.Application]::DoEvents() } catch { }
    }
    return $proc.ExitCode
}

function Get-VenvPipErrorTail {
    # Last non-empty lines of the pip error log, for a plain-language
    # failure message. Empty string when there is nothing to show.
    param([int]$Lines = 3)
    $errLog = Join-Path $env:TEMP 'billet-venv-pip-err.log'
    if (-not (Test-Path $errLog)) { return '' }
    $lines = @(Get-Content $errLog -ErrorAction SilentlyContinue | Where-Object { $_.Trim() -ne '' } | Select-Object -Last $Lines)
    if ($lines.Count -eq 0) { return '' }
    return ($lines -join ' | ')
}

function Repair-BridgeVenv {
    # Installs the bridge's Python packages into the existing venv.
    # Returns $true on success (import probe passes afterwards), $false
    # on failure - never throws, never pops up; the caller logs the
    # reason and tells Fast plainly in the status window.
    if (-not (Test-Path $venvPython)) {
        Write-TrayLog "VENV REPAIR FAILED: the venv Python is missing ($venvPython) - the venv itself is broken, not just empty. Full bridge setup is needed."
        return $false
    }
    # v1.0.22: pip runs as python -m pip; restore a missing pip module with ensurepip.
    if ((Invoke-VenvPip -PipArgs @('--version') -TimeoutSeconds 60) -ne 0) {
        $null = Invoke-VenvPip -Module 'ensurepip' -PipArgs @('--upgrade') -TimeoutSeconds 300
        if ((Invoke-VenvPip -PipArgs @('--version') -TimeoutSeconds 60) -ne 0) {
            Write-TrayLog 'VENV REPAIR FAILED: pip is missing from the venv and ensurepip could not restore it. Full bridge setup is needed.'
            return $false
        }
    }
    Write-TrayLog 'VENV REPAIR: bridge venv is missing its Python packages - installing mcp[cli] + pyaaf2 now (needs internet, a few minutes).'
    $script:startFailureReason = 'Bridge venv is missing its Python packages - repairing it now (installing mcp[cli] + pyaaf2, needs internet, a few minutes)...'
    $code = Invoke-VenvPip -PipArgs @('install', 'mcp[cli]>=1.30,<2')
    if ($code -ne 0) {
        $why = Get-VenvPipErrorTail
        if ($null -eq $code) { $why = 'pip install timed out after 10 minutes or could not start - check your internet connection' }
        elseif ($why -eq '') { $why = "pip install exited with code $code (no error text captured)" }
        Write-TrayLog "VENV REPAIR FAILED: pip install mcp[cli] failed. $why"
        return $false
    }
    $reqFile = Join-Path $mcpRoot 'requirements.txt'
    if (Test-Path $reqFile) {
        $code = Invoke-VenvPip -PipArgs @('install', '-r', $reqFile)
        if ($code -ne 0) {
            $why = Get-VenvPipErrorTail
            if ($null -eq $code) { $why = 'pip install timed out after 10 minutes or could not start - check your internet connection' }
            elseif ($why -eq '') { $why = "pip install exited with code $code (no error text captured)" }
            Write-TrayLog "VENV REPAIR FAILED: pip install -r requirements.txt failed. $why"
            return $false
        }
    }
    if (-not (Test-BridgeVenv)) {
        Write-TrayLog 'VENV REPAIR FAILED: pip reported success but the import probe still fails - the venv is still broken.'
        return $false
    }
    Write-TrayLog 'VENV REPAIRED: import probe passes.'
    return $true
}

function Get-BridgeErrorTail {
    # The last error line of a bridge error log, for the status window.
    # Returns e.g. "Last error: ModuleNotFoundError: No module named
    # 'anyio'." - or '' when the log is missing/empty. The full log is
    # still in server-error.log; this is only the one line Fast needs
    # to see without opening the file.
    param([string]$ErrFile = $errFile)
    if (-not $ErrFile -or -not (Test-Path $ErrFile)) { return '' }
    try {
        $lines = @(Get-Content $ErrFile -ErrorAction Stop | Where-Object { $_.Trim() -ne '' })
    } catch { return '' }
    if ($lines.Count -eq 0) { return '' }
    $last = ($lines | Select-Object -Last 1).Trim()
    if ($last.Length -gt 200) { $last = $last.Substring(0, 200) + '...' }
    return "Last error: $last"
}

function Start-Server {
    if (Test-ServerRunning) { return $true }
    # STAY-UP (v1.0.4): never launch a server from missing files - the
    # process would die at once and the tray would look broken. Clear
    # reason instead; the watchdog retries when the files appear.
    if (-not (Test-Path $serverPy)) { $script:startFailureReason = "Bridge server file missing: $serverPy. Run Billet-MCP-Suite-Setup.exe to install the bridge - the tray stays up and retries automatically when the files appear."; Write-TrayLog "START FAILURE: $($script:startFailureReason)"; return $false }
    if (-not (Test-Path $venvPython)) { $script:startFailureReason = "Bridge Python missing: $venvPython. Run Billet-MCP-Suite-Setup.exe to install the bridge - the tray stays up and retries automatically when the files appear."; Write-TrayLog "START FAILURE: $($script:startFailureReason)"; return $false }
    # v1.0.19 VENV HEALTH: files existing does not mean the venv works
    # (Fast's tower: bare venv, only pip - the server died at import
    # with ModuleNotFoundError: No module named 'anyio'). Probe once per
    # tray session; repair a broken venv instead of launching a server
    # that will die at once. A failed repair is remembered for 10
    # minutes so the watchdog never loops pip installs - after 10
    # minutes (or a tray restart) it tries again.
    if (-not $script:bridgeVenvOk) {
        if (-not (Test-BridgeVenv)) {
            if ($script:venvRepairFailed -and $script:venvRepairFailedAt -and (((Get-Date) - $script:venvRepairFailedAt).TotalMinutes -lt 10)) {
                $script:startFailureReason = 'Bridge venv is missing its Python packages and the last repair failed - run Billet-MCP-Suite-Setup.exe again (it repairs the venv) or see tray-server.log.'
                Write-TrayLog "START FAILURE: $($script:startFailureReason)"
                return $false
            }
            $script:venvRepairFailed = $false
            if (Repair-BridgeVenv) {
                $script:bridgeVenvOk = $true
                $script:startFailureReason = ''
            } else {
                $script:venvRepairFailed = $true
                $script:venvRepairFailedAt = Get-Date
                $script:startFailureReason = 'Bridge venv repair failed - the bridge cannot start without its Python packages. See tray-server.log for the pip error, then run Billet-MCP-Suite-Setup.exe again (it repairs the venv) or check your internet connection.'
                Write-TrayLog "START FAILURE: $($script:startFailureReason)"
                return $false
            }
        } else {
            $script:bridgeVenvOk = $true
        }
    }
    # A server is already answering on port 8000 (e.g. Fast's old manual
    # server, still working). Use it - do NOT start a second one and do
    # NOT kill it. The fixed token is the same either way.
    if (Test-ServerResponding) {
        $script:serverAlreadyRunning = $true
        $script:token = Get-ServerToken
        return $true
    }
    $script:serverAlreadyRunning = $false
    Stop-OldServer
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    # LOG FILE LOCK (v1.0.2): the log file can still be locked by the
    # server we just stopped - Windows releases the handle a moment
    # after the process dies. Retry the delete for up to 5 s; if it is
    # still locked, start with a timestamped log file instead of
    # failing - a locked log used to make BOTH candidates throw and
    # the server never start.
    $outLog = $logFile
    $outErr = $errFile
    $deleted = $false
    for ($i = 0; $i -lt 10 -and -not $deleted; $i++) {
        try {
            if (Test-Path $logFile) { Remove-Item $logFile -Force -ErrorAction Stop }
            if (Test-Path $errFile) { Remove-Item $errFile -Force -ErrorAction Stop }
            $deleted = $true
        } catch { Start-Sleep -Milliseconds 500 }
    }
    if (-not $deleted) {
        $stamp = (Get-Date -Format 'yyyyMMdd-HHmmss')
        $outLog = Join-Path $logDir "server-$stamp.log"
        $outErr = Join-Path $logDir "server-$stamp-error.log"
        $script:logFile = $outLog
        $script:errFile = $outErr
        Write-TrayLog "server.log still locked by the dying server; using $outLog for this start."
    }
    $env:DAVINCI_MCP_HOST = '0.0.0.0'
    # v1.0.21: keep DNS-rebinding protection ON for the 0.0.0.0 bind by listing every name/IP clients
    # use to reach the bridge (tower names, MagicDNS name for Tailscale Serve, Tailscale + LAN IPs).
    # An already-set DAVINCI_MCP_ALLOWED_HOSTS (user or machine env) wins.
    if (-not $env:DAVINCI_MCP_ALLOWED_HOSTS) {
        try {
            $ahNames = New-Object System.Collections.Generic.List[string]
            foreach ($n in @($env:COMPUTERNAME.ToLower())) { if ($n) { $ahNames.Add($n) } }
            $tsExe = Join-Path $env:ProgramFiles 'Tailscale\tailscale.exe'
            if (Test-Path $tsExe) {
                $tsj = (& $tsExe status --json 2>$null) | Out-String | ConvertFrom-Json
                $dns = "$($tsj.Self.DNSName)".TrimEnd('.')
                if ($dns) { $ahNames.Add($dns); $ahNames.Add(($dns -split '\.')[0]) }
                foreach ($ip in @($tsj.Self.TailscaleIPs)) { if ($ip -and $ip -notmatch ':') { $ahNames.Add($ip) } }
            }
            Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and $_.AddressState -eq 'Preferred' } | ForEach-Object { $ahNames.Add($_.IPAddress) }
            $ah = ($ahNames | Where-Object { $_ } | Select-Object -Unique) -join ','
            if ($ah) { $env:DAVINCI_MCP_ALLOWED_HOSTS = $ah; Write-TrayLog "Bridge allowed hosts: $ah" }
        } catch { Write-TrayLog "Could not build DAVINCI_MCP_ALLOWED_HOSTS ($($_.Exception.Message)) - bridge keeps its default." }
    }
    # Fixed token: if the token file exists, the server uses that token
    # every start (Muse connects automatically after the one-time send).
    # Otherwise the server generates a new token each start.
    $fixedToken = Get-FixedToken
    if ($fixedToken) {
        $env:DAVINCI_MCP_TOKEN = $fixedToken
    } else {
        Remove-Item Env:\DAVINCI_MCP_TOKEN -ErrorAction SilentlyContinue
    }
    # pythonw first (no console at all) if it exists; python.exe hidden as fallback.
    # Both get stdout redirected to the log file, so the token can be read back.
    # If a candidate dies straight away, try the next one.
    $candidates = @()
    if (Test-Path $venvPythonw) { $candidates += $venvPythonw }
    $candidates += $venvPython
    # TWO attempts (v1.0.2): the second, after a 2 s pause, covers the
    # port being in TIME_WAIT right after the old server was stopped.
    for ($attempt = 1; $attempt -le 2; $attempt++) {
        foreach ($exe in $candidates) {
            try {
                $proc = Start-Process -FilePath $exe `
                    -ArgumentList "`"$serverPy`"", '--transport', 'streamable-http', '--host', '0.0.0.0', '--port', "$($script:BridgePort)" `
                    -WindowStyle Hidden -RedirectStandardOutput $outLog -RedirectStandardError $outErr -PassThru
                $null = $proc.Handle  # v1.0.20: cache the handle so ExitCode is real
                # Wait up to 3 s for it to stay alive, pumping UI messages
                # so the tray / status window does not freeze while we wait.
                for ($i = 0; $i -lt 6; $i++) {
                    Start-Sleep -Milliseconds 500
                    try { [System.Windows.Forms.Application]::DoEvents() } catch { }
                    if ($proc.HasExited) { break }
                }
                if (-not $proc.HasExited) {
                    $script:serverProcess = $proc
                    $script:token = Get-ServerToken
                    Write-TrayLog "Server started (attempt $attempt, $exe, PID $($proc.Id), bridge port $($script:BridgePort))."
                    return $true
                }
                $errTail = Get-BridgeErrorTail -ErrFile $outErr
                if ($errTail) { $script:startFailureReason = "Server process ($exe) exited straight away (exit code $($proc.ExitCode)). $errTail Check the error log: $outErr" }
                else { $script:startFailureReason = "Server process ($exe) exited straight away (exit code $($proc.ExitCode)). Check the error log: $outErr" }
                Write-TrayLog "START FAILURE (attempt $attempt): $($script:startFailureReason)"
            } catch {
                $script:startFailureReason = "Could not launch $exe : $($_.Exception.Message)"
                Write-TrayLog "START FAILURE (attempt $attempt): $($script:startFailureReason)"
            }
        }
        if ($attempt -eq 1) {
            Write-TrayLog 'First start attempt failed; waiting 2 s (port may be in TIME_WAIT) and retrying once.'
            Start-Sleep -Seconds 2
            if (Test-ServerResponding) {
                $script:serverAlreadyRunning = $true
                $script:token = Get-ServerToken
                Write-TrayLog "A server answered on port $($script:BridgePort) during the retry wait - using it."
                return $true
            }
        }
    }
    $avReason = Get-AntivirusBlockReason
    if ($avReason) { $script:startFailureReason = "$($script:startFailureReason) $avReason"; Write-TrayLog "ANTIVIRUS SUSPECTED: $avReason" }
    return $false
}

function Stop-Server {
    if ($script:serverAlreadyRunning) {
        # The running server was started outside this tray app (e.g. the
        # old black console window). This tray app did not start it and
        # must not kill it - tell Fast how to stop it instead.
        Show-BilletMessage -Message "That server was started outside the tray app (for example the old black console window).`n`nClose that window to stop it - the tray app cannot stop a server it did not start." -Title 'Billet MCP Suite' -Kind Information
        return
    }
    if ($script:serverProcess -and -not $script:serverProcess.HasExited) {
        try { Stop-Process -Id $script:serverProcess.Id -Force -ErrorAction SilentlyContinue } catch { }
        Start-Sleep -Seconds 1
    }
    $script:serverProcess = $null
    Stop-OldServer
}

function Get-RemoteServerCandidates {
    # Every place billet_remote_server.py can live, in check order.
    # v1.0.8: the FIRST entry is the real installer location
    # ($INSTDIR\mcp\remote - SecRemoteControl copies it there). The
    # old code only checked the MCP folder and $PSScriptRoot\mcp -
    # but this tray script lives in davinci-resolve-mcp, so
    # $PSScriptRoot\mcp never existed, and the MCP folder only exists
    # when the gateway was installed. That is why starting Remote
    # Control said "not installed" even after Fast ticked it.
    return @(
        (Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\mcp\remote\billet_remote_server.py'),
        (Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP\remote\billet_remote_server.py'),
        (Join-Path $PSScriptRoot 'mcp\remote\billet_remote_server.py'),
        (Join-Path $PSScriptRoot 'remote\billet_remote_server.py')
    )
}
function Get-RemoteServerPath {
    # Billet MCP Suite Remote Control server file. First match wins.
    foreach ($c in (Get-RemoteServerCandidates)) { if (Test-Path $c) { return $c } }
    return $null
}

function Get-RemoteState {
    # Last on/off change for Billet MCP Suite Remote Control: status, who,
    # when. Written by the tray, the start/stop scripts, and the remote
    # server itself. Returns $null when there is no state file yet.
    try {
        $f = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP\logs\remote-state.json'
        if (Test-Path $f) { return (Get-Content $f -Raw) | ConvertFrom-Json }
    } catch { }
    return $null
}

function Get-RemoteStateText {
    $running = Test-RemoteRunning
    $st = Get-RemoteState
    $live = if ($running) { 'ON' } else { 'OFF' }
    if ($st -and $st.by -and $st.at) { return "Remote Control (8002): $live - last change by $($st.by) at $($st.at) via $($st.via)" }
    return "Remote Control (8002): $live - no on/off change recorded yet (default OFF)"
}

function Write-RemoteState($Status, $ByName, $Via) {
    try {
        $logDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP\logs'
        New-Item -ItemType Directory -Force -Path $logDir | Out-Null
        $state = @{ product = 'Billet MCP Suite Remote Control'; status = $Status; by = $ByName; via = $Via; at = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') } | ConvertTo-Json -Compress
        Set-Content -Path (Join-Path $logDir 'remote-state.json') -Value $state -Encoding ascii
    } catch { }
}

function Test-RemoteRunning {
    try {
        $tcp = New-Object System.Net.Sockets.TcpClient
        $ar = $tcp.BeginConnect('127.0.0.1', 8002, $null, $null)
        if ($ar.AsyncWaitHandle.WaitOne(800)) { $tcp.EndConnect($ar); $tcp.Close(); return $true }
        $tcp.Close()
    } catch { }
    return $false
}

function Start-RemoteControl {
    # Billet MCP Suite Remote Control (port 8002) - OFF by default, only
    # when Fast turns it on here. Reuses the Billet MCP Suite fixed token.
    $server = Get-RemoteServerPath
    if (-not $server) {
        # v1.0.8: say plainly WHICH files were checked and that all of
        # them are missing, instead of a bare "not installed".
        $checked = Get-RemoteServerCandidates
        Write-TrayLog ("Remote Control NOT INSTALLED - billet_remote_server.py missing in all checked places: " + ($checked -join ' | '))
        Show-BilletMessage -Message "Billet MCP Suite Remote Control is not installed yet.`n`nChecked for billet_remote_server.py in:`n- " + ($checked -join "`n- ") + "`n`nNone of those files exists. Tick 'Billet MCP Suite Remote Control' in Billet-MCP-Suite-Setup.exe and run it again, then try again. (If you DID tick it and still see this, the installer aborted before that section ran - check the install log.)" -Title 'Billet MCP Suite Remote Control' -Kind Information
        return $false
    }
    if (-not (Ensure-RemoteToken)) {
        Show-BilletMessage -Message "No Billet MCP Suite / Remote Control token could be created.`n`nRun Billet-MCP-Suite-Setup.exe again, or run mcp\Start-Billet-MCP.ps1 once, then start Remote Control." -Title 'Billet MCP Suite Remote Control' -Kind Information
        return $false
    }
    $tokenFile = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP\.billet-mcp-token'
    $python = $null
    foreach ($cand in @('py', 'python')) { $c = Get-Command $cand -ErrorAction SilentlyContinue; if ($c) { $python = $c.Source; break } }
    if (-not $python) {
        foreach ($pp in @('C:\Python315\python.exe', 'C:\Python313\python.exe', 'C:\Python312\python.exe')) { if (Test-Path $pp) { $python = $pp; break } }
    }
    if (-not $python) {
        Show-BilletMessage -Message "Python was not found. Run Billet-MCP-Suite-Setup.exe (it downloads Python if missing), then try again." -Title 'Billet MCP Suite Remote Control' -Kind Information
        return $false
    }
    $env:BILLET_MCP_TOKEN = (Get-Content $tokenFile -Raw).Trim()
    $logDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP\logs'
    try {
        $proc = Start-Process -FilePath $python -ArgumentList "`"$server`" --host 0.0.0.0 --port 8002" -WorkingDirectory (Split-Path $server) -WindowStyle Hidden -PassThru
        $proc.Id | Set-Content -Path (Join-Path $logDir 'remote.pid') -Encoding ascii
        Write-RemoteState 'on' 'Fast' 'tray'
        $script:remoteWasRunning = $true
        Write-TrayLog "Remote Control started (PID $($proc.Id), port 8002, turned on by Fast)."
        return $true
    } catch {
        Write-TrayLog "Remote Control FAILED to start: $($_.Exception.Message)"
        return $false
    }
}

function Stop-RemoteControl {
    # Stops Billet MCP Suite Remote Control ONLY. Billet MCP Suite (8000) and
    # the Billet MCP Gateway (8001) are never touched.
    $logDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP\logs'
    $pidFile = Join-Path $logDir 'remote.pid'
    if (Test-Path $pidFile) {
        $pid = (Get-Content $pidFile -Raw).Trim()
        if ($pid -match '^\d+$') {
            try { Stop-Process -Id ([int]$pid) -Force -ErrorAction SilentlyContinue } catch { }
        }
        Remove-Item $pidFile -Force -ErrorAction SilentlyContinue
    }
    try {
        foreach ($pr in (Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -and $_.CommandLine -like '*billet_remote_server.py*' })) {
            Stop-Process -Id $pr.ProcessId -Force -ErrorAction SilentlyContinue
        }
    } catch { }
    $script:remoteWasRunning = $false
    Write-RemoteState 'off' 'Fast' 'tray'
    Write-TrayLog 'Remote Control stopped (turned off by Fast).'
}


function Get-GatewayStateText {
    # One plain line for the status window: Running / Stopped / not installed.
    if (-not (Get-GatewayScriptPath)) { return 'Gateway (8001): not installed - tick Billet MCP Gateway in Billet-MCP-Suite-Setup.exe' }
    if (Test-GatewayRunning) { return 'Gateway (8001): Running - Blender / ComfyUI / LUNA / OBS go through it' }
    return 'Gateway (8001): Stopped - start it from the tray menu (Billet MCP Suite Gateway - Start)'
}
function Start-Gateway {
    # Billet MCP Gateway (port 8001) - the front door for Blender,
    # ComfyUI, LUNA, OBS, etc. Never starts a second copy: if 8001
    # already answers, report it and return $true. The launcher
    # (Start-Billet-MCP.ps1) generates the fixed token once if missing,
    # binds 0.0.0.0 so Tailscale can reach it, and logs to
    # billet-mcp-server-err.log. Polls up to 10 s for 8001 to answer;
    # Python imports take seconds, so a slow start is NOT a failure -
    # it is logged plainly and the status window shows the live state.
    $gw = Get-GatewayScriptPath
    if (-not $gw) {
        $checked = @((Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\mcp\Start-Billet-MCP.ps1'), (Join-Path $PSScriptRoot 'mcp\Start-Billet-MCP.ps1'))
        Write-TrayLog ("Gateway NOT INSTALLED - Start-Billet-MCP.ps1 missing in all checked places: " + ($checked -join ' | '))
        Show-BilletMessage -Message "The Billet MCP Gateway is not installed yet.`n`nChecked for Start-Billet-MCP.ps1 in:`n- " + ($checked -join "`n- ") + "`n`nNone of those files exists. Tick 'Billet MCP Suite' in Billet-MCP-Suite-Setup.exe and run it again, then try again." -Title 'Billet MCP Suite Gateway' -Kind Information
        return $false
    }
    if (Test-GatewayRunning) {
        Write-TrayLog 'Gateway is ALREADY answering on port 8001 - using it, not starting a second copy.'
        $script:gatewayWasRunning = $true
        return $true
    }
    try {
        Start-Process -FilePath "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList '-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File', "`"$gw`"", '-NonInteractive' -WindowStyle Hidden
    } catch {
        Write-TrayLog "Gateway FAILED to launch: $($_.Exception.Message)"
        return $false
    }
    $deadline = (Get-Date).AddSeconds(10)
    while ((Get-Date) -lt $deadline) {
        if (Test-GatewayRunning) {
            $script:gatewayWasRunning = $true
            Write-TrayLog 'Gateway started and answering on port 8001 (Billet MCP Gateway is up).'
            return $true
        }
        Start-Sleep -Milliseconds 500
        [System.Windows.Forms.Application]::DoEvents()
    }
    # Started but not answering after 10 s - usually still loading
    # (Python imports take seconds). Say so plainly, do NOT claim
    # failure: the status window + watchdog show the live state, and
    # the real reason (if any) is in billet-mcp-server-err.log.
    Write-TrayLog 'Gateway started but port 8001 is not answering after 10 s - it may still be loading. Check the status window in a few seconds, or mcp\logs\billet-mcp-server-err.log for the real reason.'
    return $true
}
function Stop-Gateway {
    # Stops the Billet MCP Gateway ONLY. The bridge (8000) and
    # Remote Control (8002) are never touched. Finds python.exe /
    # pythonw.exe processes whose command line runs
    # billet_mcp_server.py and stops only those.
    try {
        foreach ($pr in (Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -and $_.CommandLine -like '*billet_mcp_server.py*' })) {
            Stop-Process -Id $pr.ProcessId -Force -ErrorAction SilentlyContinue
        }
    } catch { }
    $script:gatewayWasRunning = $false
    Write-TrayLog 'Gateway stopped (port 8001) by Fast from the tray.'
}
function Restart-Gateway {
    Stop-Gateway
    Start-Sleep -Seconds 1
    return (Start-Gateway)
}
function Get-BlenderStateText {
    # One plain line for the status window: is the add-on installed,
    # and is its 127.0.0.1:9877 server answering? Never claims working
    # when it is not - the three states are distinct, with the fix
    # named in each failing state. Cheap: one TCP connect, 1 s.
    $addon = $false
    foreach ($ver in @('4.0','4.1','4.2','4.3','5.0','5.1','5.2','5.3')) {
        if (Test-Path (Join-Path $env:APPDATA "Blender Foundation\Blender\$ver\scripts\addons\billet_blender_addon.py")) { $addon = $true; break }
    }
    $live = $false
    try { $tc = New-Object System.Net.Sockets.TcpClient; $ar = $tc.BeginConnect('127.0.0.1', 9877, $null, $null); if ($ar.AsyncWaitHandle.WaitOne(1000)) { $tc.EndConnect($ar); $live = $true }; $tc.Close() } catch { }
    if ($live) { return 'Blender (9877): Running - add-on server answering, gateway can drive Blender' }
    if ($addon) { return 'Blender (9877): add-on installed, server not answering - open Blender once (it auto-starts on open) or use Fix Blender add-on' }
    return 'Blender (9877): add-on NOT installed - use Fix Blender add-on in the tray menu (one click, no manual steps in Blender)'
}
function Fix-BlenderAddon {
    # BLENDER FUTURE-PROOF (v1.0.12): one click runs the same install
    # script the installer runs - installs the add-on into every
    # Blender version, enables it headless, verifies it. Runs hidden
    # in a short-lived PowerShell (5-minute timeout, killed after),
    # never blocks the tray UI forever, never throws. Returns $true
    # only when the script exits 0 (at least one version verified).
    $scriptPath = $null
    foreach ($cand in @((Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\mcp\Install-Billet-Blender-Addon.ps1'), (Join-Path $PSScriptRoot 'mcp\Install-Billet-Blender-Addon.ps1'))) {
        if (Test-Path $cand) { $scriptPath = $cand; break }
    }
    if (-not $scriptPath) {
        Write-TrayLog 'Fix Blender add-on: Install-Billet-Blender-Addon.ps1 not found - re-run Billet-MCP-Suite-Setup.exe with the Blender add-on ticked.'
        Show-BilletMessage -Message "The Blender add-on installer was not found on this machine.`n`nRe-run Billet-MCP-Suite-Setup.exe with the Blender add-on ticked, then use Fix Blender add-on again." -Title 'Billet MCP Suite - Blender' -Kind Information
        return $false
    }
    Write-TrayLog "Fix Blender add-on: running $scriptPath (close Blender first if it is open - it may overwrite the saved preferences on exit)."
    try {
        $p = Start-Process -FilePath "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$scriptPath`"", '-NonInteractive' -PassThru -NoNewWindow -ErrorAction Stop
        $null = $p.Handle  # v1.0.20: cache the handle so ExitCode is real
        if (-not $p.WaitForExit(300000)) { try { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch { }; Write-TrayLog 'Fix Blender add-on timed out after 5 minutes.'; return $false }
        if ($p.ExitCode -eq 0) { Write-TrayLog 'Fix Blender add-on: installed + enabled + verified. Open Blender and its 9877 server starts itself.'; return $true }
        Write-TrayLog "Fix Blender add-on finished with exit code $($p.ExitCode) - see logs\blender-addon-install-*.log for the real reason."
        return $false
    } catch {
        Write-TrayLog "Fix Blender add-on could not run: $($_.Exception.Message)"
        return $false
    }
}
function Get-VirtualDisplayStateText {
    # One plain line for the status window (app-group lines): is a
    # virtual display driver present? Without one, Remote Control
    # screenshots go black when the monitor is off. Cheap: one
    # Get-PnpDevice call, never throws.
    try {
        $devs = Get-PnpDevice -Class Display -ErrorAction SilentlyContinue
        foreach ($d in $devs) {
            $n = "$($d.FriendlyName) $($d.InstanceId)"
            if ($n -match 'MttVDD|Virtual Display Driver|IddSampleDriver|Parsec Virtual|USB Mobile Monitor') {
                if ("$($d.Status)" -eq 'OK') { return "Virtual display: $($d.FriendlyName) - present and OK, Remote Control screenshots work with the monitor off" }
                return "Virtual display: $($d.FriendlyName) - installed but status $($d.Status), open Device Manager > Display adapters for the error code"
            }
        }
    } catch { }
    return 'Virtual display: NOT installed - Remote Control screenshots go black when the monitor is off. Use Install virtual display driver (tray menu, one click, free Virtual Display Driver)'
}
function Fix-VirtualDisplay {
    # VIRTUAL DISPLAY (v1.3.5): one click runs the same install script
    # the installer runs - downloads the official Virtual Display
    # Driver, verifies its SignPath signature, installs it and
    # verifies the device. A DRIVER install needs admin, so unlike
    # Fix-BlenderAddon this one launches elevated (-Verb RunAs, UAC
    # prompt). 10-minute timeout, killed after. Returns $true only
    # when the script exits 0 (verified) or 1 (already installed).
    $scriptPath = $null
    foreach ($cand in @((Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\mcp\bridges\virtual-display\Install-Billet-Virtual-Display.ps1'), (Join-Path $PSScriptRoot 'mcp\bridges\virtual-display\Install-Billet-Virtual-Display.ps1'))) {
        if (Test-Path $cand) { $scriptPath = $cand; break }
    }
    if (-not $scriptPath) {
        Write-TrayLog 'Install virtual display driver: Install-Billet-Virtual-Display.ps1 not found - re-run Billet-MCP-Suite-Setup.exe with the Virtual display driver ticked.'
        Show-BilletMessage -Message "The virtual display installer was not found on this machine.`n`nRe-run Billet-MCP-Suite-Setup.exe with the Virtual display driver ticked, then use Install virtual display driver again." -Title 'Billet MCP Suite - Virtual display' -Kind Information
        return $false
    }
    Write-TrayLog "Install virtual display driver: running $scriptPath elevated (UAC prompt - a driver install needs admin)."
    try {
        $p = Start-Process -FilePath "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$scriptPath`"", '-NonInteractive' -PassThru -Verb RunAs -WindowStyle Hidden -ErrorAction Stop
        $null = $p.Handle  # v1.0.20: cache the handle so ExitCode is real
        if (-not $p.WaitForExit(600000)) { try { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch { }; Write-TrayLog 'Install virtual display driver timed out after 10 minutes.'; return $false }
        if ($p.ExitCode -eq 0 -or $p.ExitCode -eq 1) { Write-TrayLog 'Install virtual display driver: installed + verified (or already installed). Remote Control screenshots now have a display to read with the monitor off.'; return $true }
        Write-TrayLog "Install virtual display driver finished with exit code $($p.ExitCode) - see logs\virtual-display-install-*.log for the real reason."
        return $false
    } catch {
        Write-TrayLog "Install virtual display driver could not run: $($_.Exception.Message)"
        return $false
    }
}

# --- All 12 apps: general detection + admin launch + status (v1.0.13) ----
# Live tower findings 2026-12-10: Pro Tools launch failed WinError 740
# (needs admin); Ableton / FL / Premiere / AE were "not found" because
# the gateway only checked standard C:\Program Files paths; Photoshop
# launch timed out at 30 s (slow start, not failure); OBS WebSocket 4455
# not enabled; Spotify not authorised (no OAuth); LUNA Add On not
# installed (only Standalone Paradise in the Add Ons Browser); Blender
# now works live. So detection here is GENERAL (same order as the
# installer: standard paths, running process, registry App Paths +
# Uninstall both views, shortcuts, PATH, every drive) and a missing app
# is a plain warning with its official download link - never a failure,
# never a silent miss.
$script:BilletAppDefs = @(
    @{ Key = 'studio';    Name = 'Studio';       ExeNames = @('Resolve.exe');               SubPaths = @('Blackmagic Design\DaVinci Resolve\Resolve.exe'); AppPaths = @('Resolve.exe'); ProcessNames = @('Resolve'); DisplayMatch = 'DaVinci Resolve'; Setup = 'Open Studio with a project loaded. Preferences > System > General > External scripting using = Local.'; Url = 'https://www.blackmagicdesign.com/products/davinciresolve' },
    @{ Key = 'blender';   Name = 'Blender';      ExeNames = @('blender.exe');               SubPaths = @('Blender Foundation\Blender\blender.exe', 'Blender Foundation\Blender 4.3\blender.exe', 'Blender Foundation\Blender 5.3\blender.exe'); AppPaths = @('blender.exe'); ProcessNames = @('blender'); DisplayMatch = 'Blender'; Setup = 'Nothing by hand - tray Fix Blender add-on (or the installer) installs + enables the add-on. Open Blender and its 9877 server auto-starts.'; Url = 'https://www.blender.org/download/' },
    @{ Key = 'comfyui';   Name = 'ComfyUI';     ExeNames = @('ComfyUI.exe');               SubPaths = @('Comfy-Desktop\ComfyUI.exe'); AppPaths = @('ComfyUI.exe'); ProcessNames = @('ComfyUI'); DisplayMatch = 'ComfyUI'; FolderNames = @('Comfy-Desktop'); Setup = 'Use port 8188 (installer fix script, or Comfy Desktop > Builds > Startup arguments > --port 8188). Start Comfy Desktop.'; Url = 'https://www.comfy.org/' },
    @{ Key = 'luna';      Name = 'LUNA';        ExeNames = @('LUNA.exe');                  SubPaths = @('Universal Audio\LUNA\LUNA.exe'); AppPaths = @('LUNA.exe'); ProcessNames = @('LUNA'); DisplayMatch = 'LUNA'; Setup = 'Install the Billet LUNA Bridge Add On from the existing SDK (never re-download it). In LUNA check Add Ons > Windows > Billet LUNA Bridge, then run Start-Billet-LUNA-Bridge.ps1.'; Url = 'https://www.uaudio.com/luna' },
    @{ Key = 'protools';  Name = 'Pro Tools';   ExeNames = @('ProTools.exe');              SubPaths = @('Avid\Pro Tools\ProTools.exe'); AppPaths = @('ProTools.exe'); ProcessNames = @('ProTools'); DisplayMatch = 'Pro Tools'; Setup = 'Free Avid signup + install the PTSL certificate once (developer.avid.com/scripting), generate the stubs, then ALWAYS launch Pro Tools as admin (tray: Launch app as admin).'; Url = 'https://www.avid.com/pro-tools' },
    @{ Key = 'ableton';   Name = 'Ableton Live'; ExeNames = @('Ableton Live 12 Suite.exe', 'Ableton Live 11 Suite.exe', 'Ableton Live 12 Standard.exe', 'Ableton Live 11 Standard.exe', 'Live.exe'); SubPaths = @('Ableton\Live 12 Suite\Program\Ableton Live 12 Suite.exe', 'Ableton\Live 11 Suite\Program\Ableton Live 11 Suite.exe'); AppPaths = @('Ableton Live 12 Suite.exe', 'Ableton Live 11 Suite.exe'); ProcessNames = @('Ableton Live 12 Suite', 'Ableton Live 11 Suite', 'Live'); DisplayMatch = 'Ableton Live'; Setup = 'In Live: Preferences > Link, Tempo & MIDI > Control Surface > pick BilletMCPGateway, then restart Live.'; Url = 'https://www.ableton.com/en/live/' },
    @{ Key = 'fl';        Name = 'FL Studio';   ExeNames = @('FL64.exe', 'FL.exe');        SubPaths = @('Image-Line\FL Studio 2026\FL64.exe', 'Image-Line\FL Studio 2025\FL64.exe', 'Image-Line\FL Studio 21\FL64.exe', 'Image-Line\FL Studio 20\FL64.exe'); AppPaths = @('FL64.exe'); ProcessNames = @('FL64', 'FL'); DisplayMatch = 'FL Studio'; Setup = 'In loopMIDI create a port named FL MCP and leave loopMIDI running. In FL: Options > MIDI settings - enable the FL MCP port, Controller type BilletMCPGateway, restart FL Studio.'; Url = 'https://www.image-line.com/fl-studio-download/' },
    @{ Key = 'premiere';  Name = 'Premiere Pro'; ExeNames = @('Adobe Premiere Pro.exe');   SubPaths = @('Adobe\Adobe Premiere Pro 2026\Adobe Premiere Pro.exe', 'Adobe\Adobe Premiere Pro 2025\Adobe Premiere Pro.exe', 'Adobe\Adobe Premiere Pro 2024\Adobe Premiere Pro.exe', 'Adobe\Adobe Premiere Pro 2023\Adobe Premiere Pro.exe', 'Adobe\Adobe Premiere Pro 2019\Adobe Premiere Pro.exe'); AppPaths = @('Adobe Premiere Pro.exe'); ProcessNames = @('Adobe Premiere Pro'); DisplayMatch = 'Premiere Pro'; Setup = 'CEP panel Billet Premiere installed (PlayerDebugMode set). In Premiere: Window > Extensions > Billet Premiere.'; Url = 'https://www.adobe.com/products/premierepro.html' },
    @{ Key = 'ae';        Name = 'After Effects'; ExeNames = @('AfterFX.exe');             SubPaths = @('Adobe\Adobe After Effects 2026\Support Files\AfterFX.exe', 'Adobe\Adobe After Effects 2025\Support Files\AfterFX.exe', 'Adobe\Adobe After Effects 2024\Support Files\AfterFX.exe', 'Adobe\Adobe After Effects 2023\Support Files\AfterFX.exe', 'Adobe\Adobe After Effects CC 2019\Support Files\AfterFX.exe'); AppPaths = @('AfterFX.exe'); ProcessNames = @('AfterFX'); DisplayMatch = 'After Effects'; Setup = 'In After Effects: Edit > Preferences > Scripting & Expressions > Allow Scripts to Write Files and Access Network ON.'; Url = 'https://www.adobe.com/products/aftereffects.html' },
    @{ Key = 'photoshop'; Name = 'Photoshop';   ExeNames = @('Photoshop.exe');             SubPaths = @('Adobe\Adobe Photoshop 2026\Photoshop.exe', 'Adobe\Adobe Photoshop 2025\Photoshop.exe', 'Adobe\Adobe Photoshop 2024\Photoshop.exe', 'Adobe\Adobe Photoshop 2023\Photoshop.exe'); AppPaths = @('Photoshop.exe'); ProcessNames = @('Photoshop'); DisplayMatch = 'Photoshop'; Setup = 'Just open Photoshop (Creative Cloud sign-in). Generative Fill only: load billet_photoshop_uxp.psjs in the UXP Developer Tool. Note: Photoshop starts slowly - give it more than 30 seconds.'; Url = 'https://www.adobe.com/products/photoshop.html' },
    @{ Key = 'obs';       Name = 'OBS Studio';  ExeNames = @('obs64.exe');                 SubPaths = @('obs-studio\bin\64bit\obs64.exe'); AppPaths = @('obs64.exe'); ProcessNames = @('obs64'); DisplayMatch = 'OBS Studio'; Setup = 'In OBS: Tools > WebSocket Server Settings - enable the server, port 4455, set a password, and set OBS_WS_PASSWORD for the gateway.'; Url = 'https://obsproject.com/download' },
    @{ Key = 'spotify';   Name = 'Spotify';     ExeNames = @('Spotify.exe');               SubPaths = @('Spotify\Spotify.exe'); AppPaths = @('Spotify.exe'); ProcessNames = @('Spotify'); DisplayMatch = 'Spotify'; Setup = 'One-time OAuth: run mcp\bridges\spotify\spotify_auth.py and log in. Premium needed for playback.'; Url = 'https://www.spotify.com/download/' }
)
function Get-BilletAppDef {
    param([string]$Key)
    foreach ($d in $script:BilletAppDefs) { if ($d.Key -eq $Key) { return $d } }
    return $null
}
function Find-BilletAppExe {
    # General exe lookup for one app def. Never one hard-coded path:
    # standard sub-paths under Program Files (both) on every drive,
    # running process (exact name), registry App Paths, Uninstall
    # registry (DisplayName match + InstallLocation), Start Menu /
    # Desktop shortcuts, PATH. Returns a path or $null - never throws.
    param($Def)
    if (-not $Def) { return $null }
    $pfDirs = @()
    foreach ($e in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) { if ($e) { $pfDirs += $e } }
    try { foreach ($drv in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | Where-Object { $_.Root -match '^[A-Z]:\\$' } | Select-Object -ExpandProperty Root)) { foreach ($pf in @('Program Files', 'Program Files (x86)')) { $pfDirs += (Join-Path $drv $pf) } } } catch { }
    foreach ($d in @(@('C:\', 'D:\', 'E:\') | Where-Object { Test-Path -LiteralPath $_ })) { foreach ($pf in @('Program Files', 'Program Files (x86)')) { $cand = Join-Path $d $pf; if ($pfDirs -notcontains $cand) { $pfDirs += $cand } } }
    foreach ($base in $pfDirs) {
        foreach ($sub in $Def.SubPaths) { $p = Join-Path $base $sub; if (Test-Path $p) { return $p } }
    }
    if ($env:LOCALAPPDATA -and $Def.FolderNames) {
        foreach ($fn in $Def.FolderNames) {
            foreach ($exe in $Def.ExeNames) { $p = Join-Path (Join-Path $env:LOCALAPPDATA $fn) $exe; if (Test-Path $p) { return $p } }
        }
    }
    try {
        foreach ($pn in $Def.ProcessNames) {
            foreach ($proc in (Get-Process -Name $pn -ErrorAction SilentlyContinue)) {
                try { if ($proc.Path -and (Test-Path $proc.Path)) { return $proc.Path } } catch { }
            }
        }
    } catch { }
    foreach ($hive in @('HKLM', 'HKCU')) {
        foreach ($ap in $Def.AppPaths) {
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
                        if ($props.DisplayName -match [regex]::Escape($Def.DisplayMatch) -and $props.InstallLocation) {
                            foreach ($exe in $Def.ExeNames) {
                                $p = Join-Path $props.InstallLocation $exe
                                if (Test-Path $p) { return $p }
                                $found = Get-ChildItem -Path $props.InstallLocation -Filter $exe -Recurse -Depth 2 -ErrorAction SilentlyContinue | Select-Object -First 1
                                if ($found) { return $found.FullName }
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
                        if ($target) { foreach ($exe in $Def.ExeNames) { if ($target -eq $exe -or $target.EndsWith("\$exe")) { if (Test-Path $target) { return $target } } } }
                    } catch { }
                }
            }
        }
    } catch { }
    try {
        foreach ($exe in $Def.ExeNames) {
            $cmd = Get-Command $exe -ErrorAction SilentlyContinue
            if ($cmd -and $cmd.Source -and (Test-Path $cmd.Source)) { return $cmd.Source }
        }
    } catch { }
    if ($env:LOCALAPPDATA -and $Def.FolderNames) {
        foreach ($fn in $Def.FolderNames) { $p = Join-Path $env:LOCALAPPDATA $fn; if (Test-Path $p) { return $p } }
    }
    return $null
}
function Get-BilletAppStatusList {
    # One entry per app: Found / Not found + path + setup step + link.
    # Cheap (file / registry / process checks only, no network), so
    # the status window and the 10-second timer can both use it.
    $list = @()
    foreach ($d in $script:BilletAppDefs) {
        $path = Find-BilletAppExe -Def $d
        $list += @{ Key = $d.Key; Name = $d.Name; Found = ($null -ne $path); Path = $path; Setup = $d.Setup; Url = $d.Url }
    }
    return $list
}
function Get-ProToolsElevationStateText {
    # Pro Tools needs admin (WinError 740 on the tower 2026-12-10 when
    # launched normally). Report: found or not, whether THIS tray runs
    # as admin, and the PTSL certificate state (tower 2026-12-10: NOT
    # installed - free signup at developer.avid.com/scripting).
    $def = Get-BilletAppDef -Key 'protools'
    $path = Find-BilletAppExe -Def $def
    $admin = Test-BilletIsAdmin
    $adminText = if ($admin) { 'this tray IS running as admin' } else { 'this tray is NOT running as admin (use Launch app as admin)' }
    if (-not $path) { return "Pro Tools: NOT FOUND ($adminText) - download: https://www.avid.com/pro-tools - warning only, install continues" }
    return "Pro Tools: Found at $path - MUST be launched as admin (WinError 740 if launched normally, tower 2026-12-10). $adminText. PTSL certificate: NOT installed on tower 2026-12-10 - free signup once at developer.avid.com/scripting, then generate the stubs."
}
function Test-BilletTcpPort {
    param([int]$Port, [int]$TimeoutMs = 800)
    try {
        $tcp = New-Object System.Net.Sockets.TcpClient
        $ar = $tcp.BeginConnect('127.0.0.1', $Port, $null, $null)
        if ($ar.AsyncWaitHandle.WaitOne($TimeoutMs)) { try { $tcp.EndConnect($ar) } catch { return $false }; $tcp.Close(); return $true }
        $tcp.Close()
    } catch { }
    return $false
}
function Get-AppGroupStateText {
    # Status-window app-group lines, Get-BlenderStateText pattern:
    # Pro Tools elevation, OBS WebSocket, Spotify OAuth, LUNA Add On.
    # -Quick (timer path) uses a 300 ms OBS check so the 10-second
    # timer never blocks the UI; manual Refresh uses 800 ms.
    param([switch]$Quick)
    $timeout = if ($Quick) { 300 } else { 800 }
    $lines = @()
    $lines += Get-VirtualDisplayStateText
    $lines += Get-ProToolsElevationStateText
    $obsDef = Get-BilletAppDef -Key 'obs'
    $obsPath = Find-BilletAppExe -Def $obsDef
    if (-not $obsPath) { $lines += 'OBS: NOT FOUND - download: https://obsproject.com/download - warning only, install continues' }
    elseif (Test-BilletTcpPort -Port 4455 -TimeoutMs $timeout) { $lines += 'OBS WebSocket (4455): answering - OBS is open with the WebSocket server on' }
    else { $lines += 'OBS WebSocket (4455): NOT answering - in OBS: Tools > WebSocket Server Settings, enable the server, set a password, set OBS_WS_PASSWORD (tower 2026-12-10: not enabled yet)' }
    $spDef = Get-BilletAppDef -Key 'spotify'
    $spPath = Find-BilletAppExe -Def $spDef
    $spToken = $false
    try {
        $mcpDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\MCP'
        if (Test-Path $mcpDir) { if (@(Get-ChildItem -Path $mcpDir -Filter '*spotify*token*' -Recurse -Depth 2 -ErrorAction SilentlyContinue).Count -gt 0) { $spToken = $true } }
    } catch { }
    if (-not $spPath) { $lines += 'Spotify: NOT FOUND - download: https://www.spotify.com/download - warning only, install continues' }
    elseif ($spToken) { $lines += 'Spotify: desktop found, OAuth token file present - one-time OAuth looks done (live test still needed)' }
    else { $lines += 'Spotify: desktop found, OAuth NOT done yet (no token file found) - run mcp\bridges\spotify\spotify_auth.py once and log in; Premium needed for playback' }
    $lunaAddon = $false
    try {
        $addonDir = Join-Path $env:ProgramData 'Universal Audio\LUNA\Add Ons'
        if (Test-Path $addonDir) { if (@(Get-ChildItem -Path $addonDir -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'Billet' }).Count -gt 0) { $lunaAddon = $true } }
    } catch { }
    if ($lunaAddon) { $lines += 'LUNA Add On: Billet LUNA Bridge installed - check it in LUNA: Add Ons > Windows > Billet LUNA Bridge' }
    else { $lines += 'LUNA Add On: NOT installed (tower 2026-12-10: only Standalone Paradise listed) - install it from the existing SDK, do not re-download it' }
    return ($lines -join "`n")
}
function Show-AppPickerDialog {
    # Small picker: Pro Tools first (it is the one that needs admin),
    # then the other 11. Modal ShowDialog, so locals survive. Returns
    # the app key, or $null when the user cancels.
    $order = @('protools', 'studio', 'blender', 'comfyui', 'luna', 'ableton', 'fl', 'premiere', 'ae', 'photoshop', 'obs', 'spotify')
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = 'Launch app as admin - pick an app'
    $dlg.Size = New-Object System.Drawing.Size(360, 360)
    $dlg.StartPosition = 'CenterScreen'
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.TopMost = $true
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = 'Pick an app. The tray finds its exe (registry / Start Menu / Program Files) and launches it as administrator - a UAC prompt will appear. Pro Tools needs this every time (WinError 740 otherwise).'
    $lbl.Location = New-Object System.Drawing.Point(12, 12)
    $lbl.Size = New-Object System.Drawing.Size(320, 52)
    $dlg.Controls.Add($lbl)
    $list = New-Object System.Windows.Forms.ListBox
    $list.Location = New-Object System.Drawing.Point(12, 72)
    $list.Size = New-Object System.Drawing.Size(320, 200)
    foreach ($k in $order) { $d = Get-BilletAppDef -Key $k; if ($d) { $list.Items.Add($d.Name) | Out-Null } }
    $list.SelectedIndex = 0
    $dlg.Controls.Add($list)
    $ok = New-Object System.Windows.Forms.Button
    $ok.Text = 'Launch as admin'; $ok.Location = New-Object System.Drawing.Point(140, 284); $ok.Size = New-Object System.Drawing.Size(130, 26)
    $ok.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $dlg.Controls.Add($ok)
    $cancel = New-Object System.Windows.Forms.Button
    $cancel.Text = 'Cancel'; $cancel.Location = New-Object System.Drawing.Point(278, 284); $cancel.Size = New-Object System.Drawing.Size(54, 26)
    $cancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    $dlg.Controls.Add($cancel)
    $dlg.AcceptButton = $ok; $dlg.CancelButton = $cancel
    Set-BilletSkinOnForm -Form $dlg
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $idx = $list.SelectedIndex
        if ($idx -ge 0 -and $idx -lt $order.Count) { return $order[$idx] }
    }
    return $null
}
function Start-AppAsAdmin {
    # Launch one app elevated. Logs the attempt + the elevation result,
    # and ALWAYS says what happened (launched / UAC declined / not
    # found / error) - never silently fails. A missing app is a warning
    # with its official download link, never an install failure.
    param([string]$AppKey)
    $def = Get-BilletAppDef -Key $AppKey
    if (-not $def) { Write-TrayLog "Launch as admin: unknown app key '$AppKey'."; return $false }
    $exe = Find-BilletAppExe -Def $def
    if (-not $exe) {
        Write-TrayLog "Launch as admin: $($def.Name) NOT FOUND (checked Program Files on every drive, registry App Paths + Uninstall, running processes, Start Menu shortcuts, PATH). Download it here: $($def.Url) - install continues, nothing else is affected."
        Show-BilletMessage -Message "$($def.Name) was not found on this machine.`n`nChecked: Program Files on every drive, registry (App Paths + Uninstall), running processes, Start Menu shortcuts, PATH.`n`nDownload it here (official link): $($def.Url)`n`nInstall it, then use Launch app as admin again. Nothing else is affected - a missing app never fails the install." -Title 'Billet MCP Suite - Launch app as admin' -Kind Information
        return $false
    }
    Write-TrayLog "Launch as admin: starting $($def.Name) ($exe) with -Verb RunAs (UAC prompt will appear)..."
    try {
        $p = Start-Process -FilePath $exe -Verb RunAs -PassThru -ErrorAction Stop
        Write-TrayLog "Launch as admin: $($def.Name) launched elevated (PID $($p.Id)) - UAC prompt was accepted."
        try { $notifyIcon.ShowBalloonTip(5000, 'Billet MCP Suite', "$($def.Name) launched as administrator.", [System.Windows.Forms.ToolTipIcon]::Info) } catch { }
        return $true
    } catch {
        $msg = $_.Exception.Message
        if ($msg -match 'cancelled|operation was canceled|user cancelled') {
            Write-TrayLog "Launch as admin: $($def.Name) NOT launched - the UAC prompt was declined or cancelled by the user. Nothing was started."
            Show-BilletMessage -Message "The UAC prompt for $($def.Name) was declined or cancelled, so it was not launched.`n`nUse Launch app as admin again and click Yes on the UAC prompt." -Title 'Billet MCP Suite - Launch app as admin' -Kind Information
        } else {
            Write-TrayLog "Launch as admin: $($def.Name) FAILED to launch elevated ($exe): $msg"
            Show-BilletMessage -Message "$($def.Name) could not be launched as administrator.`n`nReason: $msg`n`nTried: $exe`n`nRight-click the app yourself and choose Run as administrator, or check the log: tray-server.log." -Title 'Billet MCP Suite - Launch app as admin' -Kind Warning
        }
        return $false
    }
}
function Show-AppStatusWindow {
    # 'Check all apps': one window, each of the 12 apps as Found / Not
    # found + bridge state + its one-time setup step + official download
    # link for any not-found app. Prefers the gateway billet_status when
    # 8001 answers (Bearer fixed token, 2 s timeout); otherwise local
    # detection only, and it says so. Never throws, never hangs.
    $gwNote = 'Gateway billet_status: not reachable on port 8001 - showing local detection only (start the gateway from the tray menu for live bridge states).'
    try {
        $token = Get-RemoteToken
        $client = New-Object System.Net.Http.HttpClient
        $client.Timeout = [TimeSpan]::FromSeconds(2)
        try {
            $req = New-Object System.Net.Http.HttpRequestMessage([System.Net.Http.HttpMethod]::Get, 'http://127.0.0.1:8001/api/status')
            if ($token) { $req.Headers.Add('Authorization', "Bearer $token") }
            $resp = $client.SendAsync($req).GetAwaiter().GetResult()
            if ([int]$resp.StatusCode -eq 200) {
                $body = ''
                try { $body = $resp.Content.ReadAsStringAsync().GetAwaiter().GetResult() } catch { $body = '' }
                if ($body) { $short = ($body -replace '\s+', ' '); if ($short.Length -gt 400) { $short = $short.Substring(0, 400) + '...' }; $gwNote = "Gateway billet_status (live, port 8001): $short" }
                else { $gwNote = 'Gateway billet_status: answered 200 on port 8001 but with an empty reply - showing local detection below.' }
            } else { $gwNote = "Gateway billet_status: port 8001 answered HTTP $([int]$resp.StatusCode), not 200 - showing local detection only." }
        } finally { try { $client.Dispose() } catch { } }
    } catch {
        $gwNote = 'Gateway billet_status: not reachable on port 8001 - showing local detection only (start the gateway from the tray menu for live bridge states).'
    }
    $lines = @()
    $lines += 'BILLET MCP PRO - ALL APPS (tray v' + $script:TrayVersion + ')'
    $lines += ''
    $lines += $gwNote
    $lines += "Bridge (port $($script:BridgePort)): " + $(if (Test-ServerRunning) { 'Running' } else { 'Stopped - right-click the tray icon > Start Server' })
    $lines += "Gateway (8001): " + $(if (Test-GatewayRunning) { 'Running' } else { 'Stopped - tray menu: Billet MCP Suite Gateway - Start' })
    $lines += ''
    foreach ($a in (Get-BilletAppStatusList)) {
        if ($a.Found) { $lines += "$($a.Name): FOUND at $($a.Path)" }
        else { $lines += "$($a.Name): NOT FOUND - download: $($a.Url) (warning only, install continues)" }
        $lines += "    One-time setup: $($a.Setup)"
    }
    $lines += ''
    $lines += 'Live-tested on the tower 2026-12-10: Studio bridge, Blender, ComfyUI. Built + mock-tested only (NOT live-proven): LUNA, Pro Tools, Ableton, FL Studio, Premiere Pro, After Effects, Photoshop, OBS, Spotify. Nothing is claimed working until its bridge answers live.'
    $text = $lines -join "`r`n"
    Write-TrayLog 'Check all apps: status window shown (gateway billet_status tried first, local detection as fallback).'
    $form = New-Object System.Windows.Forms.Form
    $script:appStatusForm = $form
    $form.Text = 'Billet MCP Suite - Check all apps'
    $form.Size = New-Object System.Drawing.Size(620, 520)
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false; $form.MinimizeBox = $false
    $form.TopMost = $true
    $txt = New-Object System.Windows.Forms.TextBox
    $txt.Multiline = $true
    $txt.ReadOnly = $true
    $txt.ScrollBars = 'Vertical'
    $txt.Text = $text
    $txt.Location = New-Object System.Drawing.Point(12, 12)
    $txt.Size = New-Object System.Drawing.Size(580, 420)
    $form.Controls.Add($txt)
    $btn = New-Object System.Windows.Forms.Button
    $btn.Text = 'Close'
    $btn.Location = New-Object System.Drawing.Point(492, 444)
    $btn.Size = New-Object System.Drawing.Size(100, 28)
    $btn.Add_Click({ try { $script:appStatusForm.Close() } catch { } })
    $form.Controls.Add($btn)
    Set-BilletSkinOnForm -Form $form
    $form.ShowDialog() | Out-Null
}

function Get-TokenStatus {
    # Short, human-readable token state. NEVER prints the token itself.
    $fixed = Get-FixedToken
    if (-not $fixed) { return 'Token: no fixed token yet - the server token changes every start' }
    $current = Get-ServerToken
    if ($current -eq $fixed) { return 'Token: FIXED token active (server is using the fixed token)' }
    return 'Token: fixed token saved, but the running server uses a different (session) token - use Restart Server (use fixed token)'
}

function Test-Connection {
    # User-initiated button only (never the timer): a real MCP initialize
    # POST to http://127.0.0.1:<bridge port>/mcp, not just a TCP connect (a
    # listening port alone does not prove the MCP server answers).
    # 5-second timeout, every failure path returns a plain-words result
    # with the reason - never throws, never hangs, never silent.
    # Returns a SHORT string for the status-window label; the full
    # detail goes to tray-server.log. No token is printed anywhere.
    try {
        if (-not (Test-ServerResponding)) { return "FAIL - nothing is answering on port $($script:BridgePort). Start the server, then try again." }
        $fixed = Get-FixedToken
        $client = New-Object System.Net.Http.HttpClient
        $client.Timeout = [TimeSpan]::FromSeconds(5)
        try {
            $body = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"Billet-MCP-Pro-Tray","version":"' + $script:TrayVersion + '"}}}'
            $request = New-Object System.Net.Http.HttpRequestMessage([System.Net.Http.HttpMethod]::Post, "http://127.0.0.1:$($script:BridgePort)/mcp")
            $request.Headers.Add('Accept', 'application/json, text/event-stream')
            if ($fixed) { $request.Headers.Add('Authorization', "Bearer $fixed") }
            $request.Content = New-Object System.Net.Http.StringContent($body, [System.Text.Encoding]::UTF8, 'application/json')
            $response = $client.SendAsync($request).GetAwaiter().GetResult()
            $statusCode = [int]$response.StatusCode
            $text = ''
            try { $text = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult() } catch { $text = '' }
            if ($statusCode -eq 401) { return 'PARTIAL - server answers, but the token was refused (401). Use Restart Server (use fixed token).' }
            if ($statusCode -ne 200) { return "FAIL - server answered HTTP $statusCode, not 200. Check tray-server.log." }
            $serverName = ''
            if ($text -match '"name"\s*:\s*"([^"]+)"') { $serverName = $Matches[1] }
            if ($text -match 'DaVinciResolveMCP') { $serverName = 'DaVinciResolveMCP' }
            if ($serverName) {
                if ($fixed) { return "PASS - MCP initialize OK ($serverName), fixed token active." }
                return "PASS - MCP initialize OK ($serverName), session token."
            }
            if ($text -match 'protocolVersion|serverInfo') {
                if ($fixed) { return 'PASS - MCP initialize OK, fixed token active.' }
                return 'PASS - MCP initialize OK, session token.'
            }
            return 'PARTIAL - server answered 200 but the reply was not a MCP initialize result. Check tray-server.log.'
        } finally { try { $client.Dispose() } catch { } }
    } catch {
        $reason = $_.Exception.Message
        if ($reason.Length -gt 80) { $reason = $reason.Substring(0, 80) }
        Write-TrayLog "Test Connection FAILED: $reason"
        return "FAIL - MCP test error: $reason"
    }
}

function Open-LatestInstallLog {
    # Opens the newest numbered install log (install-latest.txt pointer,
    # else the highest install-NNN.log) in Notepad. Falls back to the
    # logs folder in Explorer, or a message if no log exists yet.
    $logsDir = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\logs'
    $latest = $null
    $ptr = Join-Path $logsDir 'install-latest.txt'
    if (Test-Path $ptr) {
        $name = (Get-Content -Path $ptr -Raw -ErrorAction SilentlyContinue)
        if ($name) { $name = $name.Trim(); if ($name) { $latest = Join-Path $logsDir $name } }
    }
    if ((-not $latest) -or -not (Test-Path $latest)) {
        $found = Get-ChildItem -Path $logsDir -Filter 'install-*.log' -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
        if ($found) { $latest = $found.FullName }
    }
    if ($latest -and (Test-Path $latest)) { Start-Process -FilePath 'notepad.exe' -ArgumentList "`"$latest`"" }
    elseif (Test-Path $logsDir) { Start-Process -FilePath 'explorer.exe' -ArgumentList "`"$logsDir`"" }
    else { Show-BilletMessage -Message "No install log found yet at:`n$logsDir`n`nRun Billet-MCP-Suite-Setup.exe first." -Title 'Billet MCP Suite' -Kind Information }
}

function Restart-ServerWithFixedToken {
    # THE fixed-token switchover (2026-12-09). The tray used to see the
    # old manual server on 8000 and leave it alone, so the fixed token
    # NEVER took effect. This is the ONE explicit, confirmed action
    # that stops the old server: a Yes/No confirmation first, and it
    # never runs silently on install or on tray start.
    # v1.0.2: only show the status window at the end if it was ALREADY
    # open when this was picked - the unconditional Show-StatusForm
    # used to pop the window up by itself after every menu pick.
    $wasOpen = ($null -ne $script:statusForm) -and (-not $script:statusForm.IsDisposed)
    $r = Show-BilletConfirm -Message "This stops the server currently on port $($script:BridgePort) - including the old manual black-window server - and starts the tray server with the FIXED token from .mcp-token.`n`nMuse will then connect with the fixed token you already sent. Continue?" -Title 'Billet MCP Suite - Restart Server (use fixed token)'
    if (-not $r) { return }
    Write-TrayLog 'Restart Server (use fixed token): confirmed by user.'
    $script:serverAlreadyRunning = $false
    try {
        $connections = Get-NetTCPConnection -LocalPort $script:BridgePort -State Listen -ErrorAction SilentlyContinue
        foreach ($c in $connections) {
            $proc = Get-Process -Id $c.OwningProcess -ErrorAction SilentlyContinue
            if ($proc -and ($proc.ProcessName -match 'python')) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
        }
    } catch { }
    if ($script:serverProcess -and -not $script:serverProcess.HasExited) {
        try { Stop-Process -Id $script:serverProcess.Id -Force -ErrorAction SilentlyContinue } catch { }
    }
    $script:serverProcess = $null
    # WAIT for the port to actually free (v1.0.2). The old 1 s sleep
    # was not enough: the old server was still answering, so
    # Start-Server saw "a server is already running", returned true
    # without starting anything, and the old server then died -
    # leaving Status: Stopped with no new server and no explanation.
    $freed = $false
    for ($i = 0; $i -lt 20; $i++) {
        try { [System.Windows.Forms.Application]::DoEvents() } catch { }
        if (-not (Test-ServerResponding)) { $freed = $true; break }
        Start-Sleep -Milliseconds 500
    }
    if (-not $freed) {
        $reason = "The old server on port $($script:BridgePort) did not stop within 10 seconds. Close its black window (or stop python.exe on port $($script:BridgePort) in Task Manager) and try Restart Server (use fixed token) again."
        $script:startFailureReason = $reason
        Write-TrayLog "START FAILURE: $reason"
        Show-StartFailure -Reason $reason
        Update-Status
        if ($wasOpen) { Show-StatusForm }
        return
    }
    Write-TrayLog "Old server stopped; port $($script:BridgePort) is free."
    if (-not (Get-FixedToken)) {
        $newToken = New-FixedToken
        New-Item -ItemType Directory -Force -Path $mcpRoot | Out-Null
        Set-Content -Path $tokenFile -Value $newToken -NoNewline -Encoding Ascii
        Protect-TokenFile -Path $tokenFile
    }
    if (Start-Server) {
        Write-TrayLog 'Fixed token active - server restarted with the fixed token.'
        if (-not $script:menuOpen) {
            try { $notifyIcon.ShowBalloonTip(5000, 'Billet MCP Suite', 'Fixed token active - server restarted with the fixed token.', [System.Windows.Forms.ToolTipIcon]::Info) } catch { }
        }
    } else {
        $reason = if ($script:startFailureReason) { $script:startFailureReason } else { 'The server process exited straight away. Check the error log.' }
        Show-StartFailure -Reason $reason
    }
    Update-Status
    if ($wasOpen) { Show-StatusForm }
}

function Regenerate-Token {
    # Stops the server, makes a brand-new fixed token, restarts the server.
    # Fast must send the NEW token to Muse once afterwards.
    # v1.0.2: only show the status window at the end if it was ALREADY
    # open - the unconditional Show-StatusForm used to pop the window
    # up by itself after the menu pick.
    $wasOpen = ($null -ne $script:statusForm) -and (-not $script:statusForm.IsDisposed)
    Stop-Server
    $newToken = New-FixedToken
    New-Item -ItemType Directory -Force -Path $mcpRoot | Out-Null
    Set-Content -Path $tokenFile -Value $newToken -NoNewline -Encoding Ascii
    Protect-TokenFile -Path $tokenFile
    $script:token = $newToken
    Start-Server | Out-Null
    Update-Status
    if (-not $script:menuOpen) {
        try { $notifyIcon.ShowBalloonTip(5000, 'Billet MCP Suite', 'Token changed. Send the NEW token to Muse once.', [System.Windows.Forms.ToolTipIcon]::Warning) } catch { }
    }
    Write-TrayLog 'Token regenerated; server restarted with the new fixed token.'
    if ($wasOpen) { Show-StatusForm }
}


function Change-BridgePort {
    # v1.3.5: change the bridge port from the tray (menu or status
    # window). Stops the server on the old port, saves the new port,
    # restarts the server on the new port. Token unchanged. A bad port
    # warns plainly and keeps the current port - never hangs, never
    # aborts. Returns $true when the port was changed.
    param([int]$NewPort)
    $oldPort = $script:BridgePort
    if ($NewPort -eq $oldPort) { Show-BilletMessage -Message "Bridge port is already $oldPort." -Title 'Billet MCP Suite' -Kind Information; return $false }
    $reason = Get-BridgePortReason -Port $NewPort
    if ($reason) { Show-BilletMessage -Message "Cannot use port $NewPort.`n`n$reason`n`nKeeping the current port $oldPort." -Title 'Billet MCP Suite - Bridge Port' -Kind Warning; Write-TrayLog "Port change to $NewPort refused: $reason Keeping $oldPort."; return $false }
    if (Test-BridgePortInUse -Port $NewPort) {
        $answer = Show-BilletConfirm -Message "Something is already listening on port $NewPort.`n`nIt may be another app (for example ComfyUI on 8188, or another copy of the bridge). Switching the bridge to $NewPort anyway could break that app.`n`nSwitch anyway?" -Title 'Billet MCP Suite - Port in use'
        if (-not $answer) { Write-TrayLog "Port change to $NewPort cancelled by the user (something is already listening there). Keeping $oldPort."; return $false }
    }
    Write-TrayLog "Changing the bridge port from $oldPort to $NewPort (token unchanged)..."
    Stop-Server
    $deadline = (Get-Date).AddSeconds(10)
    while ((Get-Date) -lt $deadline) {
        if (-not (Test-BridgePortInUse -Port $oldPort)) { break }
        Start-Sleep -Milliseconds 250
    }
    Set-BridgePort -Port $NewPort | Out-Null
    if ($script:statusControls -and $script:statusControls['lblPort']) { $script:statusControls['lblPort'].Text = "Bridge port: $NewPort  (Muse connects on http://127.0.0.1:$NewPort/mcp)" }
    $started = Start-Server
    if ($started) {
        Write-TrayLog "Bridge server restarted on port $NewPort."
        Show-BilletMessage -Message "Bridge port is now $NewPort.`n`nThe server was restarted on the new port. The token did not change.`n`nMuse must now connect on http://127.0.0.1:$NewPort/mcp" -Title 'Billet MCP Suite - Bridge Port' -Kind Information
    } else {
        Write-TrayLog "Bridge server did NOT restart on port $NewPort. The port is saved - right-click the tray icon > Start the Server to retry, or change the port back to $oldPort. Reason: $script:startFailureReason"
        Show-BilletMessage -Message "The port is saved as $NewPort, but the server did not restart.`n`nReason: $script:startFailureReason`n`nRight-click the tray icon > Start the Server to retry, or change the port back to $oldPort." -Title 'Billet MCP Suite - Bridge Port' -Kind Warning
    }
    Update-Status
    return $true
}
function Show-ChangePortDialog {
    # Small input dialog: returns the new port as an int, or $null when
    # the user cancels. The main status window stays open behind it.
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = 'Change Bridge Port'
    $dlg.Size = New-Object System.Drawing.Size(360, 170)
    $dlg.StartPosition = 'CenterScreen'
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.TopMost = $true
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = "New bridge port (1024-65535, default 8000).`nDo not use 8001 (gateway), 8002 (Remote Control), 8188 (ComfyUI) or 9877 (Blender)."
    $lbl.Location = New-Object System.Drawing.Point(12, 12)
    $lbl.Size = New-Object System.Drawing.Size(330, 48)
    $dlg.Controls.Add($lbl)
    $txt = New-Object System.Windows.Forms.TextBox
    $txt.Text = "$($script:BridgePort)"
    $txt.Location = New-Object System.Drawing.Point(12, 66)
    $txt.Size = New-Object System.Drawing.Size(120, 22)
    $dlg.Controls.Add($txt)
    $ok = New-Object System.Windows.Forms.Button
    $ok.Text = 'Change Port'; $ok.Location = New-Object System.Drawing.Point(180, 100); $ok.Size = New-Object System.Drawing.Size(100, 26)
    $ok.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $dlg.Controls.Add($ok)
    $cancel = New-Object System.Windows.Forms.Button
    $cancel.Text = 'Cancel'; $cancel.Location = New-Object System.Drawing.Point(288, 100); $cancel.Size = New-Object System.Drawing.Size(54, 26)
    $cancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    $dlg.Controls.Add($cancel)
    $dlg.AcceptButton = $ok; $dlg.CancelButton = $cancel
    Set-BilletSkinOnForm -Form $dlg
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $raw = $txt.Text.Trim()
        if ($raw -match '^\d+$') { return [int]$raw }
        Show-BilletMessage -Message "That is not a port number. Type a number from 1024 to 65535 (default 8000).`n`nKeeping the current port $($script:BridgePort)." -Title 'Billet MCP Suite - Bridge Port' -Kind Warning
        return $null
    }
    return $null
}
function Show-AntivirusExclusionsDialog {
    # Antivirus exclusions dialog (v1.0.10, Fast: open the folders
    # directly so the user can copy-paste the directory). One row per
    # folder: the full path in a read-only text box (selectable, so it
    # can be copied by hand too), an Open folder button (opens the
    # folder in Explorer - if it does not exist yet it says so plainly
    # instead of failing), a Copy path button (clipboard, button says
    # Copied!), and an Add exclusions automatically button that tries
    # Add-MpPreference and reports the plain result. $script: refs only
    # in click handlers - locals do not survive into .NET events.
    $folders = Get-BilletAntivirusExclusionFolders
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = 'Antivirus exclusions - Billet Audio Works'
    $dlg.Size = New-Object System.Drawing.Size(560, 320)
    $dlg.StartPosition = 'CenterScreen'
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.TopMost = $true
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = "Windows Defender sometimes blocks Billet scripts as a false positive (Remote Control screenshots were blocked this way). Whitelist these two folders in Windows Security > Virus and threat protection > Manage settings > Exclusions > Add an exclusion > Folder. Copy the path with Copy path, or open the folder and copy it from Explorer."
    $lbl.Location = New-Object System.Drawing.Point(12, 12)
    $lbl.Size = New-Object System.Drawing.Size(520, 52)
    $dlg.Controls.Add($lbl)
    $script:avControls = @{ folders = $folders; dlg = $dlg }
    $y = 72
    $i = 0
    foreach ($f in $folders) {
        $rowLbl = New-Object System.Windows.Forms.Label
        $rowLbl.Text = if ($i -eq 0) { 'Bridge folder:' } else { 'Billet Audio Works folder:' }
        $rowLbl.Location = New-Object System.Drawing.Point(12, $y)
        $rowLbl.Size = New-Object System.Drawing.Size(520, 16)
        $dlg.Controls.Add($rowLbl)
        $txt = New-Object System.Windows.Forms.TextBox
        $txt.Text = $f
        $txt.ReadOnly = $true
        $txt.Location = New-Object System.Drawing.Point(12, ($y + 18))
        $txt.Size = New-Object System.Drawing.Size(340, 22)
        $dlg.Controls.Add($txt)
        $btnOpen = New-Object System.Windows.Forms.Button
        $btnOpen.Text = 'Open folder'
        $btnOpen.Tag = $f
        $btnOpen.Location = New-Object System.Drawing.Point(360, ($y + 16))
        $btnOpen.Size = New-Object System.Drawing.Size(80, 26)
        $btnOpen.Add_Click({
            $path = $this.Tag
            try {
                if (Test-Path $path) { Start-Process explorer.exe -ArgumentList "`"$path`"" }
                else { Show-BilletMessage -Message "That folder does not exist yet on this machine:`n$path`n`nIt is created when you install Billet. You can still copy the path below and paste it into the Defender exclusion dialog - Defender accepts a folder that will exist later." -Title 'Billet MCP Suite - Antivirus exclusions' -Kind Information }
            } catch { Show-BilletMessage -Message "Could not open that folder: $($_.Exception.Message)" -Title 'Billet MCP Suite - Antivirus exclusions' -Kind Warning }
        })
        $dlg.Controls.Add($btnOpen)
        $btnCopy = New-Object System.Windows.Forms.Button
        $btnCopy.Text = 'Copy path'
        $btnCopy.Tag = $f
        $btnCopy.Location = New-Object System.Drawing.Point(448, ($y + 16))
        $btnCopy.Size = New-Object System.Drawing.Size(80, 26)
        $btnCopy.Add_Click({
            try { [System.Windows.Forms.Clipboard]::SetText($this.Tag); $this.Text = 'Copied!' } catch { Show-BilletMessage -Message "Could not copy: $($_.Exception.Message)" -Title 'Billet MCP Suite - Antivirus exclusions' -Kind Warning }
        })
        $dlg.Controls.Add($btnCopy)
        $script:avControls["txt$i"] = $txt
        $y += 56
        $i++
    }
    $lblResult = New-Object System.Windows.Forms.Label
    $lblResult.Text = "Automatic exclusions: $($script:avExclusionResult)"
    $lblResult.Location = New-Object System.Drawing.Point(12, $y)
    $lblResult.Size = New-Object System.Drawing.Size(520, 16)
    $dlg.Controls.Add($lblResult)
    $script:avControls['lblResult'] = $lblResult
    $btnAuto = New-Object System.Windows.Forms.Button
    $btnAuto.Text = 'Add exclusions automatically'
    $btnAuto.Location = New-Object System.Drawing.Point(12, ($y + 22))
    $btnAuto.Size = New-Object System.Drawing.Size(200, 30)
    $btnAuto.Add_Click({
        try {
            $r = Add-BilletAntivirusExclusions
            $script:avExclusionResult = $r
            $script:avControls['lblResult'].Text = "Automatic exclusions: $r"
            Write-TrayLog "Antivirus exclusions (button): $r"
            if ($r -ne 'added') { Show-BilletMessage -Message "Automatic exclusions did not finish: $r`n`n$(Get-BilletAntivirusExclusionSteps)" -Title 'Billet MCP Suite - Antivirus exclusions' -Kind Information }
        } catch { $script:avControls['lblResult'].Text = "Automatic exclusions failed: $($_.Exception.Message)" }
    })
    $dlg.Controls.Add($btnAuto)
    $btnClose = New-Object System.Windows.Forms.Button
    $btnClose.Text = 'Close'
    $btnClose.Location = New-Object System.Drawing.Point(448, ($y + 22))
    $btnClose.Size = New-Object System.Drawing.Size(80, 30)
    $btnClose.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $dlg.Controls.Add($btnClose)
    $dlg.AcceptButton = $btnClose
    Set-BilletSkinOnForm -Form $dlg
    $dlg.ShowDialog() | Out-Null
}
# --- Live services panel: 8 services, glow dot + Fix per row (v1.0.14) ---
# One row per service in the status window. Running = glowing green dot
# + green "Running". Down = red dot + "Down". Missing (not installed /
# app not found) = grey dot + "Not installed" - a missing app is never
# shown as a failure. Hover a row for the plain-words what-to-do; the
# Fix button does it in one click (bridge / gateway / Remote start,
# Blender add-on install, launch the app, Pro Tools as admin).
$script:BilletServiceDefs = @(
    @{ Key = 'bridge';   Name = 'Studio bridge';  Port = 0;     FixHint = 'click Fix to start the bridge' },
    @{ Key = 'gateway';  Name = 'Gateway';        Port = 8001;  FixHint = 'click Fix to start the gateway' },
    @{ Key = 'remote';   Name = 'Remote Control'; Port = 8002;  FixHint = 'click Fix to start it (off by default)' },
    @{ Key = 'comfyui';  Name = 'ComfyUI';        Port = 8188;  FixHint = 'start Comfy Desktop (port 8188)' },
    @{ Key = 'blender';  Name = 'Blender';        Port = 9877;  FixHint = 'click Fix to install the add-on' },
    @{ Key = 'luna';     Name = 'LUNA bridge';    Port = 8790;  FixHint = 'start LUNA, then the LUNA bridge' },
    @{ Key = 'obs';      Name = 'OBS WebSocket';  Port = 4455;  FixHint = 'enable the WebSocket server in OBS' },
    @{ Key = 'protools'; Name = 'Pro Tools PTSL'; Port = 31416; FixHint = 'click Fix to launch as admin' }
)
function Get-BilletServiceState {
    # Returns @{ State = 'Running'|'Down'|'Missing'; Detail = '...' }.
    # Cheap localhost TCP checks only (400 ms cap - a refused local
    # port answers instantly, so the refresh never blocks the UI long).
    param([string]$Key)
    if ($Key -eq 'bridge') {
        if (-not (Test-Path $serverPy)) { return @{ State = 'Missing'; Detail = 'bridge files not installed - run Billet-MCP-Suite-Setup.exe' } }
        if (Test-ServerResponding) { return @{ State = 'Running'; Detail = "bridge answering on port $($script:BridgePort) - Muse can connect" } }
        return @{ State = 'Down'; Detail = 'click Fix to start the bridge' }
    }
    if ($Key -eq 'gateway') {
        if (-not (Get-GatewayScriptPath)) { return @{ State = 'Missing'; Detail = 'gateway not installed - tick Billet MCP Gateway in Billet-MCP-Suite-Setup.exe' } }
        if (Test-GatewayRunning) { return @{ State = 'Running'; Detail = 'gateway answering on port 8001 - Blender / ComfyUI / LUNA / OBS go through it' } }
        return @{ State = 'Down'; Detail = 'click Fix to start the gateway' }
    }
    if ($Key -eq 'remote') {
        if (-not (Get-RemoteServerPath)) { return @{ State = 'Missing'; Detail = 'Remote Control not installed - tick it in Billet-MCP-Suite-Setup.exe' } }
        if (Test-RemoteRunning) { return @{ State = 'Running'; Detail = 'Remote Control answering on port 8002 (Tailscale only)' } }
        return @{ State = 'Down'; Detail = 'click Fix to start it (off by default - only runs when you turn it on)' }
    }
    if ($Key -eq 'blender') {
        $addon = $false
        foreach ($ver in @('4.0', '4.1', '4.2', '4.3', '5.0', '5.1', '5.2', '5.3')) {
            if (Test-Path (Join-Path $env:APPDATA "Blender Foundation\Blender\$ver\scripts\addons\billet_blender_addon.py")) { $addon = $true; break }
        }
        if (Test-BilletTcpPort -Port 9877 -TimeoutMs 400) { return @{ State = 'Running'; Detail = 'Blender add-on server answering on port 9877' } }
        if ($addon) { return @{ State = 'Down'; Detail = 'add-on installed, server not answering - open Blender once (it auto-starts on open)' } }
        return @{ State = 'Missing'; Detail = 'add-on not installed - click Fix to install it (one click, no manual steps in Blender)' }
    }
    $port = 0
    foreach ($d in $script:BilletServiceDefs) { if ($d.Key -eq $Key) { $port = $d.Port } }
    $def = Get-BilletAppDef -Key $Key
    $found = $null
    if ($def) { $found = Find-BilletAppExe -Def $def }
    if (Test-BilletTcpPort -Port $port -TimeoutMs 400) { return @{ State = 'Running'; Detail = "$($def.Name) answering on port $port" } }
    if ($found) { return @{ State = 'Down'; Detail = "$($def.Name) found but not answering - $($def.Setup)" } }
    return @{ State = 'Missing'; Detail = "$($def.Name) not found on this machine - download: $($def.Url) (warning only, install continues)" }
}
function Invoke-BilletServiceFix {
    # One-click fix for one service row. Never throws, never hangs,
    # always logs + says what happened. Remote Control is OFF by
    # default - Fix only starts it when Fast clicks it here.
    param([string]$Key)
    try {
        if ($Key -eq 'bridge') {
            if (Start-Server) {
                if ((Get-GatewayScriptPath) -and -not (Test-GatewayRunning)) { Start-Gateway | Out-Null }
                try { $notifyIcon.ShowBalloonTip(3000, 'Billet MCP Suite', 'Studio bridge started.', [System.Windows.Forms.ToolTipIcon]::Info) } catch { }
            } else {
                $reason = if ($script:startFailureReason) { $script:startFailureReason } else { 'The server process exited straight away. Check the error log.' }
                Show-StartFailure -Reason $reason
            }
        }
        elseif ($Key -eq 'gateway') {
            if (Start-Gateway) { try { $notifyIcon.ShowBalloonTip(3000, 'Billet MCP Suite Gateway', 'Gateway started on port 8001.', [System.Windows.Forms.ToolTipIcon]::Info) } catch { } }
        }
        elseif ($Key -eq 'remote') {
            if (Start-RemoteControl) { try { $notifyIcon.ShowBalloonTip(3000, 'Billet MCP Suite Remote Control', 'Remote Control started on port 8002 (Tailscale only). Turn it off when Muse is done testing.', [System.Windows.Forms.ToolTipIcon]::Info) } catch { } }
        }
        elseif ($Key -eq 'blender') {
            if (Fix-BlenderAddon) { try { $notifyIcon.ShowBalloonTip(5000, 'Billet MCP Suite - Blender', 'Blender add-on installed + enabled + verified. Open Blender and its 9877 server starts itself.', [System.Windows.Forms.ToolTipIcon]::Info) } catch { } }
            else { Show-BilletMessage -Message "The Blender add-on could not be verified. See logs\blender-addon-install-*.log for the real reason (usual: Blender was open and overwrote the saved preferences - close Blender completely and use Fix Blender add-on again).`n`nBlender control is NOT claimed working until the status window shows Blender (9877): Running." -Title 'Billet MCP Suite - Blender' -Kind Information }
        }
        elseif ($Key -eq 'comfyui' -or $Key -eq 'luna' -or $Key -eq 'obs') {
            $def = Get-BilletAppDef -Key $Key
            $exe = Find-BilletAppExe -Def $def
            if ($exe -and (Test-Path $exe -PathType Leaf)) {
                Start-Process -FilePath $exe
                Write-TrayLog "Service Fix: started $($def.Name) ($exe) - give it a minute, then Refresh."
                try { $notifyIcon.ShowBalloonTip(5000, 'Billet MCP Suite', "$($def.Name) starting - give it a minute, then press Refresh.", [System.Windows.Forms.ToolTipIcon]::Info) } catch { }
            } else {
                Write-TrayLog "Service Fix: $($def.Name) NOT FOUND (checked Program Files on every drive, registry, running processes, Start Menu shortcuts, PATH). Download: $($def.Url)"
                Show-BilletMessage -Message "$($def.Name) was not found on this machine.`n`n$($def.Setup)`n`nDownload it here (official link): $($def.Url)`n`nInstall it, then use Fix again. Nothing else is affected - a missing app never fails the install." -Title 'Billet MCP Suite' -Kind Information
            }
        }
        elseif ($Key -eq 'protools') {
            Start-AppAsAdmin -AppKey 'protools' | Out-Null
        }
        else { Write-TrayLog "Service Fix: unknown service key '$Key'." }
    } catch {
        Write-TrayLog "Service Fix ($Key) failed: $($_.Exception.Message)"
        Show-BilletMessage -Message "Could not fix that service: $($_.Exception.Message)`n`nSee tray-server.log for the real reason." -Title 'Billet MCP Suite' -Kind Warning
    }
    Update-Status
    Update-ServicePanel
}
function Update-ServicePanel {
    # Refresh the SERVICES panel rows (dot + state word + Fix button).
    # Called when the status window opens, on Refresh, on the 10-second
    # timer (via Update-Status) and after any Fix. The tooltip on each
    # row carries the plain-words what-to-do.
    if (-not $script:statusControls) { return }
    $s = $script:BilletSkin
    if (-not $s) { return }
    if ($script:svcTips) {
        try { $script:svcTips.BackColor = Get-BilletColor -Hex $s.Panel; $script:svcTips.ForeColor = Get-BilletColor -Hex $s.Text } catch { }
    }
    foreach ($d in $script:BilletServiceDefs) {
        $key = $d.Key
        $dot = $script:statusControls["svc_${key}_dot"]
        $lblName = $script:statusControls["svc_${key}_name"]
        $lblState = $script:statusControls["svc_${key}_state"]
        $btn = $script:statusControls["svc_${key}_btn"]
        if (-not $dot -or -not $lblState) { continue }
        $port = $d.Port
        if ($key -eq 'bridge') { $port = $script:BridgePort }
        if ($lblName) { $lblName.Text = "$($d.Name) ($port)" }
        $st = Get-BilletServiceState -Key $key
        # v1.0.19 3D LED: the dot shows a real 3D LED dome render when the
        # renders loaded (transparent PNG over the socket ring in the
        # services render). Without renders, the solid colour below is
        # the fallback - same as v1.0.18.
        $ledKey = if ($st.State -eq 'Running') { 'led-green' } elseif ($st.State -eq 'Missing') { 'led-grey' } else { 'led-red' }
        if ($script:tray3dImages -and $script:tray3dImages[$ledKey]) {
            try {
                $dot.BackgroundImage = $script:tray3dImages[$ledKey]
                $dot.BackgroundImageLayout = [System.Windows.Forms.ImageLayout]::Stretch
                $dot.BackColor = [System.Drawing.Color]::Transparent
            } catch { $dot.BackgroundImage = $null }
        } else {
            try { $dot.BackgroundImage = $null } catch { }
        }
        if ($st.State -eq 'Running') {
            $dot.BackColor = Get-BilletColor -Hex $s.Green
            $lblState.Text = 'Running'
            $lblState.Tag = 'state-ok'
            $lblState.ForeColor = Get-BilletColor -Hex $s.Green
            if ($btn) { $btn.Text = 'OK'; $btn.Enabled = $false }
        }
        elseif ($st.State -eq 'Missing') {
            $dot.BackColor = Get-BilletColor -Hex $s.Grey
            $lblState.Text = 'Not installed'
            $lblState.Tag = 'state-missing'
            $lblState.ForeColor = Get-BilletColor -Hex $s.Grey
            if ($btn) { $btn.Text = 'Fix'; $btn.Enabled = $true }
        }
        else {
            $dot.BackColor = Get-BilletColor -Hex $s.Red
            $lblState.Text = 'Down'
            $lblState.Tag = 'state-down'
            $lblState.ForeColor = Get-BilletColor -Hex $s.Red
            if ($btn) { $btn.Text = 'Fix'; $btn.Enabled = $true }
        }
        $tip = "$($d.Name) ($port): $($st.State) - $($st.Detail)"
        if ($script:svcTips) {
            try { $script:svcTips.SetToolTip($lblState, $tip) } catch { }
            if ($lblName) { try { $script:svcTips.SetToolTip($lblName, $tip) } catch { } }
            if ($btn) { try { $script:svcTips.SetToolTip($btn, $tip) } catch { } }
        }
    }
}

function Get-BilletPasswordsList {
    # Local checks only (files + env names, never values): one block per
    # connection - what it is for, Set / Missing / Not needed, and how
    # to set it. Mirrors the gateway passwords_status tool, so the tray
    # and Muse agree even when the gateway is old or down. Never shows,
    # logs or copies a password, token or certificate value.
    $lines = @()
    $lines += 'BILLET MCP PRO - PASSWORDS / CONNECTIONS (tray v' + $script:TrayVersion + ')'
    $lines += 'Statuses only - no password, token or certificate value is ever shown here.'
    $lines += ''
    # --- OBS WebSocket ---
    $obsCfgFound = $false; $obsAuth = $null; $obsHasPw = $false
    foreach ($p in @((Join-Path $env:APPDATA 'obs-studio\plugin_config\obs-websocket\config.json'),
                     (Join-Path $env:APPDATA 'obs-studio\config\obs-studio\plugin_config\obs-websocket\config.json'))) {
        if (Test-Path $p) {
            $obsCfgFound = $true
            try {
                $cfg = Get-Content -Path $p -Raw -ErrorAction Stop | ConvertFrom-Json
                $obsAuth = $cfg.server_enabled
                $obsHasPw = ($null -ne $cfg.server_password) -and ($cfg.server_password -ne '')
            } catch { }
            break
        }
    }
    $obsCredFile = Join-Path $localAppData 'Billet Audio Works\MCP\credentials\obs-ws-password.txt'
    $obsCredSet = $false
    try { $obsCredSet = (Test-Path $obsCredFile) -and ((Get-Item $obsCredFile -ErrorAction Stop).Length -gt 0) } catch { }
    $obsEnvSet = ($null -ne $env:OBS_WS_PASSWORD) -and ($env:OBS_WS_PASSWORD -ne '')
    $lines += 'OBS Studio WebSocket (127.0.0.1:4455) - record, stream, switch scenes.'
    if ($obsAuth -eq $false) {
        $lines += '    OBS auth: OFF - no password needed, the gateway connects with no password.'
        $lines += '    To turn auth ON: OBS > Tools > WebSocket Server Settings > tick Enable Authentication + set a password. The gateway reads it from OBS config - nothing else to set.'
    } else {
        if ($obsAuth -eq $true) { $lines += '    OBS auth: ON.' }
        else { $lines += '    OBS auth: unknown (OBS config not readable - open OBS once to check).' }
        if ($obsEnvSet) { $lines += '    Password: SET (via OBS_WS_PASSWORD env var).' }
        elseif ($obsHasPw) { $lines += '    Password: SET (read from OBS config file).' }
        elseif ($obsCredSet) { $lines += '    Password: SET (tower credentials file - fallback).' }
        else { $lines += '    Password: MISSING - every OBS tool will fail with obs_password_missing / obs_auth_failed.' }
        $lines += '    How to set: in OBS, Tools > WebSocket Server Settings > set the password (the gateway reads OBS config). Or use Set OBS password below, then set the SAME password in OBS.'
    }
    $lines += '    The gateway never turns OBS auth off by itself.'
    $lines += ''
    # --- Spotify OAuth ---
    $spTokFile = Join-Path $localAppData 'Billet Audio Works\MCP\.spotify-tokens.json'
    $spCredFile = Join-Path $localAppData 'Billet Audio Works\MCP\spotify-credentials.json'
    $spTokSet = $false
    try {
        if (Test-Path $spTokFile) {
            $raw = Get-Content -Path $spTokFile -Raw -ErrorAction Stop
            $spTokSet = $raw -match '"refresh_token"\s*:\s*"[^"]+"'
        }
    } catch { }
    $lines += 'Spotify Web API - search, playback, playlists, devices (Premium + an active device for playback).'
    if ($spTokSet) { $lines += '    OAuth: SET (refresh token on this tower).' }
    elseif (Test-Path $spCredFile) { $lines += '    OAuth: MISSING - developer app saved, but no login yet. Run bridges\spotify\spotify_auth.py once and log in.' }
    else { $lines += '    OAuth: MISSING - create a Spotify developer app, then run bridges\spotify\spotify_auth.py once and log in (see bridges\spotify\spotify_oauth_setup.md).' }
    $lines += '    What breaks: without OAuth, every Spotify tool fails.'
    $lines += ''
    # --- Pro Tools PTSL certificate ---
    $ptCert = $null
    foreach ($p in @($env:BILLET_PTSL_CERT,
                     (Join-Path $PSScriptRoot 'mcp\bridges\protools\certs\client.crt'),
                     (Join-Path $PSScriptRoot 'mcp\bridges\protools\certs\client.pem'))) {
        if ($p -and (Test-Path $p)) { $ptCert = $p; break }
    }
    $lines += 'Pro Tools PTSL (port 31416) - mutual TLS with the Avid developer certificate.'
    if ($ptCert) { $lines += '    Certificate: SET.' }
    else { $lines += '    Certificate: MISSING - every Pro Tools tool fails with ptsl_certificate_missing.' }
    $lines += '    How to set: free Avid developer signup + PTSL certificate at developer.avid.com/scripting, install it on the tower (bridges\protools\certs\), then open Pro Tools. Pro Tools launch also needs admin.'
    $lines += ''
    # --- No-password controllers ---
    $lines += 'LUNA bridge (127.0.0.1:8790) - NO PASSWORD, nothing to set. Localhost only, no token.'
    $lines += 'Blender add-on server (127.0.0.1:9877) - NO PASSWORD, nothing to set.'
    $lines += 'ComfyUI API (127.0.0.1:8188) - NO PASSWORD, nothing to set. ComfyUI has zero built-in auth; that is why it stays localhost-only behind the gateway.'
    $lines += ''
    # --- Studio + gateway tokens (status only) ---
    $stTokFile = Join-Path $env:LOCALAPPDATA 'davinci-resolve-mcp\.mcp-token'
    $stSet = ((Test-Path $stTokFile) -and ((Get-Item $stTokFile -ErrorAction SilentlyContinue).Length -gt 0)) -or (($null -ne $env:DAVINCI_MCP_TOKEN) -and ($env:DAVINCI_MCP_TOKEN -ne ''))
    $lines += 'Studio bridge token (port ' + $script:BridgePort + ') - the fixed token Muse sends to drive Studio. Status only, value never shown.'
    if ($stSet) { $lines += '    Token: SET.' } else { $lines += '    Token: MISSING - Muse cannot connect; the server uses a session token that changes every start. Tray: Show Token / Regenerate Token.' }
    $gwTokFile = Join-Path $localAppData 'Billet Audio Works\MCP\.billet-mcp-token'
    $gwSet = ((Test-Path $gwTokFile) -and ((Get-Item $gwTokFile -ErrorAction SilentlyContinue).Length -gt 0)) -or (($null -ne $env:BILLET_MCP_TOKEN) -and ($env:BILLET_MCP_TOKEN -ne ''))
    $lines += 'Gateway token (port 8001) - the Bearer token Muse sends on every call. Status only, value never shown.'
    if ($gwSet) { $lines += '    Token: SET.' } else { $lines += '    Token: MISSING - the gateway mints an ephemeral token every start and Muse cannot reconnect after a restart. Run mcp\Start-Billet-MCP.ps1 once.' }
    return ($lines -join "`r`n")
}

function Show-SetObsPasswordDialog {
    # Masked password entry. Writes the tower-only credentials file
    # (fallback - the gateway reads OBS's own config first). The value
    # is never logged, never shown, never returned.
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = 'Set OBS WebSocket password'
    $dlg.Size = New-Object System.Drawing.Size(440, 220)
    $dlg.StartPosition = 'CenterScreen'
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.TopMost = $true
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = "Type the OBS WebSocket password. It is saved on this tower only (credentials file, fallback).`n`nThen set the SAME password in OBS: Tools > WebSocket Server Settings > Enable Authentication + password, then restart OBS."
    $lbl.Location = New-Object System.Drawing.Point(12, 12)
    $lbl.Size = New-Object System.Drawing.Size(400, 52)
    $dlg.Controls.Add($lbl)
    $txt = New-Object System.Windows.Forms.TextBox
    $txt.UseSystemPasswordChar = $true
    $txt.Location = New-Object System.Drawing.Point(12, 72)
    $txt.Size = New-Object System.Drawing.Size(400, 22)
    $dlg.Controls.Add($txt)
    $ok = New-Object System.Windows.Forms.Button
    $ok.Text = 'Save password'; $ok.Tag = 'accent'
    $ok.Location = New-Object System.Drawing.Point(212, 110); $ok.Size = New-Object System.Drawing.Size(120, 28)
    $ok.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $dlg.Controls.Add($ok)
    $cancel = New-Object System.Windows.Forms.Button
    $cancel.Text = 'Cancel'
    $cancel.Location = New-Object System.Drawing.Point(340, 110); $cancel.Size = New-Object System.Drawing.Size(72, 28)
    $cancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    $dlg.Controls.Add($cancel)
    $dlg.AcceptButton = $ok; $dlg.CancelButton = $cancel
    Set-BilletSkinOnForm -Form $dlg
    if ($dlg.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return }
    $pw = $txt.Text
    if (-not $pw) { Show-BilletMessage -Message 'No password typed - nothing was saved.' -Title 'Billet MCP Suite - OBS password' -Kind Information; return }
    $credFile = Join-Path $localAppData 'Billet Audio Works\MCP\credentials\obs-ws-password.txt'
    try {
        New-Item -ItemType Directory -Force -Path (Split-Path $credFile -Parent) -ErrorAction Stop | Out-Null
        [System.IO.File]::WriteAllText($credFile, $pw)
        Write-TrayLog 'OBS password saved to the tower credentials file (fallback). Value never logged.'
        Show-BilletMessage -Message "OBS password saved on this tower (credentials file, fallback).`n`nNow set the SAME password in OBS: Tools > WebSocket Server Settings > Enable Authentication + password, then restart OBS. The gateway reads OBS's own config first; this file is only the fallback when OBS's config cannot be read." -Title 'Billet MCP Suite - OBS password' -Kind Information
    } catch {
        Write-TrayLog "OBS password save FAILED: $($_.Exception.Message)"
        Show-BilletMessage -Message "Could not save the OBS password: $($_.Exception.Message)" -Title 'Billet MCP Suite - OBS password' -Kind Warning
    }
}

function Show-PasswordsWindow {
    $form = New-Object System.Windows.Forms.Form
    $script:passwordsForm = $form
    $form.Text = 'Billet MCP Suite - Passwords / Connections'
    $form.Size = New-Object System.Drawing.Size(660, 600)
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false; $form.MinimizeBox = $false
    $form.TopMost = $true
    $txt = New-Object System.Windows.Forms.TextBox
    $txt.Multiline = $true
    $txt.ReadOnly = $true
    $txt.ScrollBars = 'Vertical'
    $txt.Text = Get-BilletPasswordsList
    $txt.Location = New-Object System.Drawing.Point(12, 12)
    $txt.Size = New-Object System.Drawing.Size(620, 480)
    $form.Controls.Add($txt)
    $script:passwordsControls = @{ txt = $txt }
    $btnSet = New-Object System.Windows.Forms.Button
    $btnSet.Text = 'Set OBS password...'
    $btnSet.Tag = 'accent'
    $btnSet.Location = New-Object System.Drawing.Point(12, 504)
    $btnSet.Size = New-Object System.Drawing.Size(140, 30)
    $btnSet.Add_Click({ Show-SetObsPasswordDialog; try { $script:passwordsControls['txt'].Text = Get-BilletPasswordsList } catch { } })
    $form.Controls.Add($btnSet)
    $btnRemove = New-Object System.Windows.Forms.Button
    $btnRemove.Text = 'Remove OBS password'
    $btnRemove.Location = New-Object System.Drawing.Point(160, 504)
    $btnRemove.Size = New-Object System.Drawing.Size(150, 30)
    $btnRemove.Add_Click({
        $credFile = Join-Path $localAppData 'Billet Audio Works\MCP\credentials\obs-ws-password.txt'
        try {
            if (Test-Path $credFile) { Remove-Item -Path $credFile -Force -ErrorAction Stop; Write-TrayLog 'OBS password removed from the tower credentials file.'; Show-BilletMessage -Message 'OBS password removed from the tower credentials file. If OBS auth is ON, OBS tools will fail until a matching password is set in OBS.' -Title 'Billet MCP Suite - OBS password' -Kind Information }
            else { Show-BilletMessage -Message 'No OBS password file on this tower - nothing to remove.' -Title 'Billet MCP Suite - OBS password' -Kind Information }
        } catch {
            Show-BilletMessage -Message "Could not remove the OBS password file: $($_.Exception.Message)" -Title 'Billet MCP Suite - OBS password' -Kind Warning
        }
        try { $script:passwordsControls['txt'].Text = Get-BilletPasswordsList } catch { }
    })
    $form.Controls.Add($btnRemove)
    $btnRefresh = New-Object System.Windows.Forms.Button
    $btnRefresh.Text = 'Refresh'
    $btnRefresh.Location = New-Object System.Drawing.Point(440, 504)
    $btnRefresh.Size = New-Object System.Drawing.Size(90, 30)
    $btnRefresh.Add_Click({ try { $script:passwordsControls['txt'].Text = Get-BilletPasswordsList } catch { } })
    $form.Controls.Add($btnRefresh)
    $btnClose = New-Object System.Windows.Forms.Button
    $btnClose.Text = 'Close'
    $btnClose.Location = New-Object System.Drawing.Point(538, 504)
    $btnClose.Size = New-Object System.Drawing.Size(90, 30)
    $btnClose.Add_Click({ try { $script:passwordsForm.Close() } catch { } })
    $form.Controls.Add($btnClose)
    $form.KeyPreview = $true
    $form.Add_KeyDown({ param($s, $e) if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Escape) { $script:passwordsForm.Close() } })
    $form.Add_FormClosed({ $script:passwordsForm = $null })
    Write-TrayLog 'Passwords / Connections: window shown (local file checks only, never a value).'
    Set-BilletSkinOnForm -Form $form
    $form.ShowDialog() | Out-Null
}

# --- 3D tray look (v1.0.19) ---------------------------------------------------------
# The status window built OUT OF real 3D parts: Billet-Tray-3D-Build.py renders
# 17 frames from the library (Panel / Meter glow bars / Bolt / Tachometer +
# new TurboRing bezel / new LED dome) into branding\tray-3d\. This code only
# APPLIES those renders - it never changes what the window says or does:
# every label, button, Fix button and the skin picker stay exactly where
# they were, with the same handlers. The renders are region frames BEHIND
# the controls (labels go transparent so their panel's render shows
# through), buttons get 3D cap renders, services dots get 3D LED renders,
# and a live tachometer gauge sits next to the Status line. If the renders
# are missing, or a render does not match its control's size, that piece
# quietly stays flat (v1.0.18 look) - never a broken window, never a
# crash. All failures are logged, never silent.
$script:tray3dImages = $null
$script:tray3dActive = $false
$script:tray3dBuilt = $false
$script:tray3dDir = $null
function Get-BilletTray3DFrames {
    # Find branding\tray-3d generally (next to the tray, install dir,
    # registry InstallDir, default %LOCALAPPDATA% path) and load every
    # render that exists. Returns $true when at least the region frames
    # loaded; missing pieces are $null and fall back to flat.
    if ($script:tray3dImages) { return $true }
    $script:tray3dImages = @{}
    $cands = @()
    if ($PSScriptRoot) { $cands += (Join-Path $PSScriptRoot 'branding\tray-3d') }
    if ($mcpRoot) { $cands += (Join-Path $mcpRoot 'branding\tray-3d') }
    try {
        $inst = (Get-ItemProperty -Path $script:BridgePortRegPath -Name 'InstallDir' -ErrorAction SilentlyContinue).InstallDir
        if ($inst) { $cands += (Join-Path $inst 'branding\tray-3d') }
    } catch { }
    $cands += (Join-Path $localAppData 'Billet Audio Works\Billet Pro\branding\tray-3d')
    $dir = $null
    foreach ($c in $cands) { if ($c -and (Test-Path $c)) { $dir = $c; break } }
    if (-not $dir) {
        Write-TrayLog "Tray 3D look: no branding\tray-3d folder found (checked: $($cands -join '; ')) - flat skin."
        return $false
    }
    $script:tray3dDir = $dir
    $names = @('header', 'panel-status', 'panel-token', 'panel-buttons', 'panel-mid',
        'panel-services', 'panel-footer', 'gauge-running', 'gauge-stopped',
        'led-green', 'led-red', 'led-grey', 'btn-110x30-accent', 'btn-110x30',
        'btn-80x30', 'btn-100x24', 'btn-100x22')
    $found = 0
    foreach ($n in $names) {
        $p = Join-Path $dir "tray3d-$n.png"
        try {
            if (Test-Path $p) { $script:tray3dImages[$n] = [System.Drawing.Image]::FromFile($p); $found++ }
        } catch { Write-TrayLog "Tray 3D look: could not load $p ($($_.Exception.Message)) - that piece stays flat." }
    }
    Write-TrayLog "Tray 3D look: $found of $($names.Count) renders loaded from $dir."
    return ($found -ge 7)
}
function Set-BilletTray3DLabelTransparent {
    # Labels over a 3D region panel must be transparent, or the skin
    # painter's solid BackColor hides the render. Recurses like the
    # skin painter. Never throws.
    param($Control)
    try {
        if ($Control -is [System.Windows.Forms.Label]) {
            try { $Control.BackColor = [System.Drawing.Color]::Transparent } catch { }
        }
        foreach ($child in @($Control.Controls)) { Set-BilletTray3DLabelTransparent -Control $child }
    } catch { }
}
function Set-BilletTray3DLook {
    # Apply the 3D renders to the open status window. Builds the region
    # panels ONCE (re-parenting their controls into them) and re-applies
    # images + transparent labels on every call, so a skin change (which
    # repaints everything solid) cannot strip the 3D look. Returns $true
    # when the 3D look is active.
    param($Form)
    if (-not $Form -or $Form.IsDisposed) { return $false }
    if (-not $script:statusControls) { return $false }
    if (-not (Get-BilletTray3DFrames)) { $script:tray3dActive = $false; return $false }
    $img = $script:tray3dImages
    $ok = $false
    try {
        if (-not $script:tray3dBuilt) {
            # Region panels (exact render sizes - no stretching, no
            # client-size maths). Each control moves into its panel at
            # panel-relative coords (abs minus panel origin).
            $regions = @(
                @{ Name = 'pnl3DStatus';  Key = 'panel-status';  X = 12; Y = 52;  W = 448; H = 100; Controls = @(
                    @{ K = 'lblStatus'; X = 4; Y = 8 }, @{ K = 'lblPort'; X = 4; Y = 34 },
                    @{ K = 'btnPort'; X = 344; Y = 32 }, @{ K = 'lblProject'; X = 4; Y = 60 } ) },
                @{ Name = 'pnl3DToken';   Key = 'panel-token';   X = 12; Y = 172; W = 448; H = 36; Controls = @(
                    @{ K = 'txtToken'; X = 4; Y = 8 } ) },
                @{ Name = 'pnl3DButtons'; Key = 'panel-buttons'; X = 12; Y = 212; W = 448; H = 36; Controls = @(
                    @{ K = 'btnCopy'; X = 4; Y = 4 }, @{ K = 'btnRefresh'; X = 124; Y = 4 },
                    @{ K = 'btnTest'; X = 244; Y = 4 }, @{ K = 'btnClose'; X = 364; Y = 4 } ) },
                @{ Name = 'pnl3DMid';     Key = 'panel-mid';     X = 12; Y = 252; W = 448; H = 282; Controls = @(
                    @{ K = 'lblTest'; X = 4; Y = 2 }, @{ K = 'lblStartError'; X = 4; Y = 24 },
                    @{ K = 'lblRemote'; X = 4; Y = 46 }, @{ K = 'lblGateway'; X = 4; Y = 84 },
                    @{ K = 'lblActivity'; X = 4; Y = 106 }, @{ K = 'lblBlender'; X = 4; Y = 134 },
                    @{ K = 'lblAppGroups'; X = 4; Y = 162 } ) },
                @{ Name = 'pnl3DFooter';  Key = 'panel-footer';  X = 12; Y = 780; W = 448; H = 140; Controls = @(
                    @{ K = 'lblVersion'; X = 4; Y = 4 }, @{ K = 'lblTokenStatus'; X = 4; Y = 42 },
                    @{ K = 'lblHint'; X = 4; Y = 66 }, @{ K = 'lblPid'; X = 4; Y = 102 } ) }
            )
            foreach ($r in $regions) {
                if (-not $img[$r.Key]) { continue }
                if ($img[$r.Key].Width -ne $r.W -or $img[$r.Key].Height -ne $r.H) {
                    Write-TrayLog "Tray 3D look: $($r.Key) render is $($img[$r.Key].Width)x$($img[$r.Key].Height), panel is $($r.W)x$($r.H) - that region stays flat."
                    continue
                }
                $pnl = New-Object System.Windows.Forms.Panel
                $pnl.Name = $r.Name
                $pnl.Location = New-Object System.Drawing.Point($r.X, $r.Y)
                $pnl.Size = New-Object System.Drawing.Size($r.W, $r.H)
                $pnl.BackgroundImage = $img[$r.Key]
                $pnl.BackgroundImageLayout = [System.Windows.Forms.ImageLayout]::None
                $Form.Controls.Add($pnl)
                $script:statusControls[$r.Name] = $pnl
                foreach ($c in $r.Controls) {
                    $ctl = $script:statusControls[$c.K]
                    if (-not $ctl) { continue }
                    try {
                        $Form.Controls.Remove($ctl)
                        $ctl.Location = New-Object System.Drawing.Point($c.X, $c.Y)
                        $pnl.Controls.Add($ctl)
                    } catch { Write-TrayLog "Tray 3D look: could not move $($c.K) into $($r.Name) ($($_.Exception.Message)) - it stays on the form." }
                }
            }
            $script:tray3dBuilt = $true
        }
        # Header + services panel renders (their labels are already children).
        $hdr = $script:statusControls['pnlHeader']
        if ($hdr -and $img['header'] -and $img['header'].Width -eq 480 -and $img['header'].Height -eq 40) {
            $hdr.BackgroundImage = $img['header']
            $hdr.BackgroundImageLayout = [System.Windows.Forms.ImageLayout]::None
        }
        $svc = $script:statusControls['pnlSvc']
        if ($svc -and $img['panel-services'] -and $img['panel-services'].Width -eq 446 -and $img['panel-services'].Height -eq 236) {
            $svc.BackgroundImage = $img['panel-services']
            $svc.BackgroundImageLayout = [System.Windows.Forms.ImageLayout]::None
        }
        # Button caps (exact-size renders; Stretch is a no-op at 1:1 and
        # keeps them aligned if the form ever scales).
        $caps = @{
            btnCopy = 'btn-110x30-accent'; btnRefresh = 'btn-110x30'; btnTest = 'btn-110x30';
            btnClose = 'btn-80x30'; btnPort = 'btn-100x24' }
        foreach ($k in $caps.Keys) {
            $b = $script:statusControls[$k]
            $im = $img[$caps[$k]]
            if ($b -and $im -and $im.Width -eq $b.Width -and $im.Height -eq $b.Height) {
                $b.BackgroundImage = $im
                $b.BackgroundImageLayout = [System.Windows.Forms.ImageLayout]::Stretch
                try { $b.FlatAppearance.BorderSize = 0 } catch { }
            }
        }
        foreach ($d in $script:BilletServiceDefs) {
            $b = $script:statusControls["svc_$($d.Key)_btn"]
            $im = $img['btn-100x22']
            if ($b -and $im -and $im.Width -eq $b.Width -and $im.Height -eq $b.Height) {
                $b.BackgroundImage = $im
                $b.BackgroundImageLayout = [System.Windows.Forms.ImageLayout]::Stretch
                try { $b.FlatAppearance.BorderSize = 0 } catch { }
            }
        }
        # Labels transparent over their panel's render.
        Set-BilletTray3DLabelTransparent -Control $Form
        # Live tachometer gauge next to the Status line (created once).
        if (-not $script:statusControls['picGauge']) {
            $pic = New-Object System.Windows.Forms.PictureBox
            $pic.Name = 'picGauge'
            $pic.Location = New-Object System.Drawing.Point(424, 56)
            $pic.Size = New-Object System.Drawing.Size(36, 36)
            $pic.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::StretchImage
            $pic.BackColor = [System.Drawing.Color]::Transparent
            $Form.Controls.Add($pic)
            $script:statusControls['picGauge'] = $pic
            try { $script:svcTips.SetToolTip($pic, 'Bridge tachometer: needle high = bridge running, low = stopped.') } catch { }
        }
        Update-Tray3DGauge
        Update-ServicePanel
        $script:tray3dActive = $true
        $ok = $true
    } catch { Write-TrayLog "Tray 3D look: apply failed ($($_.Exception.Message)) - flat skin." }
    return $ok
}
function Update-Tray3DGauge {
    # Tachometer needle by bridge state (cheap process-first check, same
    # as Update-Status). No-op when the 3D look is off.
    try {
        $pic = $script:statusControls['picGauge']
        if (-not $pic -or -not $script:tray3dImages) { return }
        $running = Test-ServerRunning
        $key = if ($running) { 'gauge-running' } else { 'gauge-stopped' }
        if ($script:tray3dImages[$key]) { $pic.Image = $script:tray3dImages[$key] }
    } catch { }
}

function Show-StatusForm {
    # MODELESS (fixed 2026-12-09): the old version used ShowDialog(),
    # which runs a modal loop and, combined with the 5-second timer
    # calling a blocking Invoke-WebRequest on the UI thread, froze the
    # form - Close / X / buttons did nothing and the tray menu never
    # appeared while it was open. This version uses Show() (modeless):
    # the tray menu keeps working while the window is open, and
    # Close / X / Escape close the window only - the tray and the
    # server keep running. Only one status window ever opens; a second
    # click just brings the open one to the front.
    if ($script:statusForm -and -not $script:statusForm.IsDisposed) {
        try { $script:statusForm.Activate(); $script:statusForm.BringToFront() } catch { }
        return
    }
    # SINGLETON RACE FIX (v1.0.2): the form is created and assigned to
    # $script:statusForm IMMEDIATELY, before any slow call (token read
    # / server check). The old code did the slow calls first and only
    # assigned at the end, so a second click during that window made a
    # second form. The slow values are filled into the labels below,
    # after the assignment.
    $form = New-Object System.Windows.Forms.Form
    $script:statusForm = $form
    # v1.0.7 TEST CONNECTION FIX: form controls live in $script:statusControls.
    # Button click handlers run AFTER Show-StatusForm has returned, and local
    # variables ($lblTest, $txtToken, $form...) do not survive into a .NET
    # click event - the old handlers resolved them to $null, threw silently,
    # and the button appeared to do nothing. $script: variables do survive.
    $script:statusControls = @{}
    $script:token = Get-ServerToken
    $running = Test-ServerRunning
    $statusText = if ($running) {
        if ($script:serverAlreadyRunning) { 'Running (started outside the tray app - using it)' }
        elseif ($script:serverProcess) { "Running (PID $($script:serverProcess.Id))" }
        else { 'Running' }
    } else { 'Stopped' }
    $tokenText = if ($script:token) { $script:token } else { '(no token yet - start the server and wait a few seconds)' }
    $form.Text = "Billet MCP Suite - Tray v$($script:TrayVersion) - Billet Audio Works"
    $form.Size = New-Object System.Drawing.Size(480, 952)
    # No separate Alt-Tab entry per window (2026-12-09): the status
    # window is a popup of the tray icon, not a taskbar app. Combined
    # with the singleton guard above, Alt-Tab can never pile up
    # ~20 Billet MCP Suite windows again.
    $form.ShowInTaskbar = $false
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.MinimizeBox = $false

    $lblStatus = New-Object System.Windows.Forms.Label
    $lblStatus.Text = "Status: $statusText"
    $lblStatus.Location = New-Object System.Drawing.Point(16, 16)
    $lblStatus.Size = New-Object System.Drawing.Size(440, 20)
    $form.Controls.Add($lblStatus)
    $script:statusControls['lblStatus'] = $lblStatus

    $lblPort = New-Object System.Windows.Forms.Label
    $lblPort.Text = "Bridge port: $($script:BridgePort)  (Muse connects on http://127.0.0.1:$($script:BridgePort)/mcp)"
    $lblPort.Location = New-Object System.Drawing.Point(16, 42)
    $lblPort.Size = New-Object System.Drawing.Size(330, 20)
    $form.Controls.Add($lblPort)
    $script:statusControls['lblPort'] = $lblPort

    $btnPort = New-Object System.Windows.Forms.Button
    $btnPort.Text = 'Change Port...'
    $btnPort.Location = New-Object System.Drawing.Point(356, 40)
    $btnPort.Size = New-Object System.Drawing.Size(100, 24)
    $btnPort.Add_Click({ $newPort = Show-ChangePortDialog; if ($null -ne $newPort) { Change-BridgePort -NewPort $newPort } })
    $form.Controls.Add($btnPort)

    $lblProject = New-Object System.Windows.Forms.Label
    $lblProject.Text = 'Project: Bay 8 Studio Miami (check Studio for the project that is open right now)'
    $lblProject.Location = New-Object System.Drawing.Point(16, 68)
    $lblProject.Size = New-Object System.Drawing.Size(440, 36)
    $form.Controls.Add($lblProject)

    $lblToken = New-Object System.Windows.Forms.Label
    $lblToken.Text = 'Bearer token (copy it and send it to Muse once):'
    $lblToken.Location = New-Object System.Drawing.Point(16, 112)
    $lblToken.Size = New-Object System.Drawing.Size(440, 20)
    $form.Controls.Add($lblToken)

    $txtToken = New-Object System.Windows.Forms.TextBox
    $txtToken.Text = $tokenText
    $txtToken.ReadOnly = $true
    $txtToken.Location = New-Object System.Drawing.Point(16, 136)
    $txtToken.Size = New-Object System.Drawing.Size(440, 24)
    $form.Controls.Add($txtToken)
    $script:statusControls['txtToken'] = $txtToken

    $btnCopy = New-Object System.Windows.Forms.Button
    $btnCopy.Text = 'Copy Token'
    $btnCopy.Location = New-Object System.Drawing.Point(16, 172)
    $btnCopy.Size = New-Object System.Drawing.Size(110, 30)
    $btnCopy.Add_Click({
        # v1.0.7: $script: refs only - locals do not survive into the click event.
        try {
            if ($script:token) {
                [System.Windows.Forms.Clipboard]::SetText($script:token)
                $script:statusControls['btnCopy'].Text = 'Copied!'
            }
        } catch { Write-TrayLog "Copy Token failed: $($_.Exception.Message)" }
    })
    $form.Controls.Add($btnCopy)
    $script:statusControls['btnCopy'] = $btnCopy

    $btnRefresh = New-Object System.Windows.Forms.Button
    $btnRefresh.Text = 'Refresh'
    $btnRefresh.Location = New-Object System.Drawing.Point(136, 172)
    $btnRefresh.Size = New-Object System.Drawing.Size(110, 30)
    $btnRefresh.Add_Click({
        # v1.0.7: $script: refs only - locals do not survive into the click event.
        # CHEAP refresh only: re-read the token from the file/log
        # (fast, no network) and re-check the local process state.
        # Do NOT call the network port check here - that blocked the
        # UI thread for seconds on every click.
        try {
            $script:token = Get-ServerToken
            $script:statusControls['txtToken'].Text = if ($script:token) { $script:token } else { '(no token yet - start the server and wait a few seconds)' }
            $script:statusControls['btnCopy'].Text = 'Copy Token'
            $runningNow = $false
            if (($null -ne $script:serverProcess) -and (-not $script:serverProcess.HasExited)) { $runningNow = $true }
            elseif ($script:serverAlreadyRunning) { $runningNow = $true }
            $pidText = if ($script:serverProcess) { " (PID $($script:serverProcess.Id))" } elseif ($script:serverAlreadyRunning) { ' (started outside the tray app)' } else { '' }
            $script:statusControls['lblStatus'].Text = if ($runningNow) { "Status: Running$pidText" } else { 'Status: Stopped' }
            $script:statusControls['lblPort'].Text = "Bridge port: $($script:BridgePort)  (Muse connects on http://127.0.0.1:$($script:BridgePort)/mcp)"
            $script:statusControls['lblRemote'].Text = Get-RemoteStateText
            $script:statusControls['lblGateway'].Text = Get-GatewayStateText
    Update-ActivityIndicator
            if ($script:statusControls['lblBlender']) { $script:statusControls['lblBlender'].Text = Get-BlenderStateText }
            if ($script:statusControls['lblAppGroups']) { $script:statusControls['lblAppGroups'].Text = Get-AppGroupStateText }
            $script:statusControls['lblTokenStatus'].Text = Get-TokenStatus
            $script:statusControls['lblStartError'].Text = if ($script:startFailureReason) { "Start problem: $($script:startFailureReason)" } else { '' }
            Update-ServicePanel
            Update-Tray3DGauge
        } catch { Write-TrayLog "Refresh failed: $($_.Exception.Message)" }
    })
    $form.Controls.Add($btnRefresh)
    $script:statusControls['btnRefresh'] = $btnRefresh

    $btnClose = New-Object System.Windows.Forms.Button
    $btnClose.Text = 'Close'
    $btnClose.Location = New-Object System.Drawing.Point(376, 172)
    $btnClose.Size = New-Object System.Drawing.Size(80, 30)
    $btnClose.Add_Click({ try { $script:statusForm.Close() } catch { } })
    $form.Controls.Add($btnClose)
    $script:statusControls['btnClose'] = $btnClose

    $btnTest = New-Object System.Windows.Forms.Button
    $btnTest.Text = 'Test Connection'
    $btnTest.Location = New-Object System.Drawing.Point(256, 172)
    $btnTest.Size = New-Object System.Drawing.Size(110, 30)
    $btnTest.Add_Click({
        # v1.0.7: $script: refs only - the old handler used $lblTest, a local
        # that resolved to $null in the click event, so the click threw
        # silently and the button appeared to do nothing. Real MCP
        # initialize POST, 5-second timeout, result shown in the window.
        $testBtn = $script:statusControls['btnTest']
        $testLbl = $script:statusControls['lblTest']
        try {
            if ($testBtn) { $testBtn.Enabled = $false }
            if ($testLbl) { $testLbl.Text = "Testing... (port $($script:BridgePort), MCP initialize)" }
            try { [System.Windows.Forms.Application]::DoEvents() } catch { }
            $result = Test-Connection
            if ($testLbl) { $testLbl.Text = $result }
            Write-TrayLog "Test Connection: $result"
        } catch {
            if ($testLbl) { $testLbl.Text = "Test failed: $($_.Exception.Message)" }
            Write-TrayLog "Test Connection button error: $($_.Exception.Message)"
        } finally {
            if ($testBtn) { $testBtn.Enabled = $true }
        }
    })
    $form.Controls.Add($btnTest)
    $script:statusControls['btnTest'] = $btnTest

    $lblTest = New-Object System.Windows.Forms.Label
    $lblTest.Text = 'Test: not run yet - click Test Connection.'
    $lblTest.Location = New-Object System.Drawing.Point(16, 210)
    $lblTest.Size = New-Object System.Drawing.Size(440, 20)
    $form.Controls.Add($lblTest)
    $script:statusControls['lblTest'] = $lblTest

    # Start-failure reason (v1.0.2): when the status is Stopped, say
    # WHY here - the reason is also in tray-server.log. Empty when
    # the server is running or has never failed to start.
    $lblStartError = New-Object System.Windows.Forms.Label
    $lblStartError.Text = if ($script:startFailureReason) { "Start problem: $($script:startFailureReason)" } else { '' }
    $lblStartError.Location = New-Object System.Drawing.Point(16, 232)
    $lblStartError.Size = New-Object System.Drawing.Size(440, 20)
    $form.Controls.Add($lblStartError)
    $script:statusControls['lblStartError'] = $lblStartError

    # Billet MCP Suite Remote Control on/off (v1.0.5): live ON/OFF plus
    # who turned it on/off last and when (tray state file).
    $lblRemote = New-Object System.Windows.Forms.Label
    $lblRemote.Text = Get-RemoteStateText
    $lblRemote.Location = New-Object System.Drawing.Point(16, 254)
    $lblRemote.Size = New-Object System.Drawing.Size(440, 36)
    $form.Controls.Add($lblRemote)
    $script:statusControls['lblRemote'] = $lblRemote

    # Billet MCP Gateway status (v1.0.10): live Running / Stopped /
    # not installed, so Fast can see at a glance whether the front door
    # for Blender / ComfyUI / LUNA / OBS is up.
    $lblGateway = New-Object System.Windows.Forms.Label
    $lblGateway.Text = Get-GatewayStateText
    $lblGateway.Location = New-Object System.Drawing.Point(16, 292)
    $lblGateway.Size = New-Object System.Drawing.Size(440, 20)
    $form.Controls.Add($lblGateway)
    $script:statusControls['lblGateway'] = $lblGateway

    # Background activity line (v1.0.17): sits in the gap between the
    # Gateway line (y=292) and the Blender line (y=342) - no other label
    # moves. Orange while a job runs, grey when idle.
    $lblActivity = New-Object System.Windows.Forms.Label
    $lblActivity.Text = 'Background activity: idle'
    $lblActivity.Location = New-Object System.Drawing.Point(16, 314)
    $lblActivity.Size = New-Object System.Drawing.Size(440, 20)
    $lblActivity.ForeColor = [System.Drawing.Color]::Gray
    $form.Controls.Add($lblActivity)
    $script:statusControls['lblActivity'] = $lblActivity

    # Blender add-on status (v1.0.12): live Running / installed-not-
    # answering / not installed, with the one-click fix named. At
    # y=342: below the PID label (302, 36 high, ends 338) and above
    # the Version label (370). Two lines, 24 px high.
    $lblBlender = New-Object System.Windows.Forms.Label
    $lblBlender.Text = Get-BlenderStateText
    $lblBlender.Location = New-Object System.Drawing.Point(16, 342)
    $lblBlender.Size = New-Object System.Drawing.Size(440, 24)
    $form.Controls.Add($lblBlender)
    $script:statusControls['lblBlender'] = $lblBlender

    # App-group states (v1.0.13): Pro Tools elevation + OBS / Spotify /
    # LUNA setup states, same pattern as the Blender line above. The
    # label wraps to 4 lines; Refresh and the 10-second timer refresh
    # it with the cheap (-Quick) checks only. v1.0.14: height 116, not
    # 56 - the four lines wrap to ~7-9 lines at 440 px wide, and at 56
    # the text painted over the version line / services panel below it.
    $lblAppGroups = New-Object System.Windows.Forms.Label
    $lblAppGroups.Text = Get-AppGroupStateText
    $lblAppGroups.Location = New-Object System.Drawing.Point(16, 370)
    $lblAppGroups.Size = New-Object System.Drawing.Size(440, 116)
    $form.Controls.Add($lblAppGroups)
    $script:statusControls['lblAppGroups'] = $lblAppGroups

    $resolvePath = if ($resolveExe) { $resolveExe } else { 'not found in a standard location' }
    $lblVersion = New-Object System.Windows.Forms.Label
    $lblVersion.Text = "Version $($script:TrayVersion)  |  Tray PID $PID  |  Studio: $resolvePath"
    $lblVersion.Location = New-Object System.Drawing.Point(16, 432)
    $lblVersion.Size = New-Object System.Drawing.Size(440, 36)
    $form.Controls.Add($lblVersion)

    $lblTokenStatus = New-Object System.Windows.Forms.Label
    $lblTokenStatus.Text = Get-TokenStatus
    $lblTokenStatus.Location = New-Object System.Drawing.Point(16, 470)
    $lblTokenStatus.Size = New-Object System.Drawing.Size(440, 20)
    $form.Controls.Add($lblTokenStatus)
    $script:statusControls['lblTokenStatus'] = $lblTokenStatus

    $lblHint = New-Object System.Windows.Forms.Label
    if (Get-FixedToken) {
        $lblHint.Text = 'Fixed token: send this token to Muse ONCE. After that Muse connects automatically - you do not need to send it again unless you use Regenerate Token.'
    } else {
        $lblHint.Text = 'Keep Studio open with your project loaded. The token changes every time the server starts - always copy the fresh one.'
    }
    # v1.0.7: was at y=256, exactly on top of the Remote Control label at
    # y=254, hiding it. Now below the token status at y=494 (v1.0.13: the
    # app-group lines at y=370 pushed the version / token lines down).
    $lblHint.Location = New-Object System.Drawing.Point(16, 494)
    $lblHint.Size = New-Object System.Drawing.Size(440, 36)
    $form.Controls.Add($lblHint)
    $script:statusControls['lblHint'] = $lblHint

    # LOOK (v1.0.14, Fast: "don't give me that plain look again!"): the
    # old code painted this form by hand here; the 4 skins now live in
    # Set-BilletSkinOnForm. First make room for the header: shift every
    # control created above down 44 px, then add the header stripe +
    # title at the top, the live SERVICES panel, and the skin picker.
    foreach ($c in @($form.Controls)) {
        $c.Location = New-Object System.Drawing.Point($c.Location.X, $c.Location.Y + 44)
    }
    $pnlStripe = New-Object System.Windows.Forms.Panel
    $pnlStripe.Tag = 'stripe'
    $pnlStripe.Location = New-Object System.Drawing.Point(0, 0)
    $pnlStripe.Size = New-Object System.Drawing.Size(480, 4)
    $form.Controls.Add($pnlStripe)
    $pnlHeader = New-Object System.Windows.Forms.Panel
    $pnlHeader.Tag = 'header'
    $pnlHeader.Location = New-Object System.Drawing.Point(0, 4)
    $pnlHeader.Size = New-Object System.Drawing.Size(480, 40)
    $form.Controls.Add($pnlHeader)
    $script:statusControls['pnlHeader'] = $pnlHeader
    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Tag = 'accent'
    $lblTitle.Text = 'BILLET MCP PRO'
    $lblTitle.Font = New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold)
    $lblTitle.Location = New-Object System.Drawing.Point(14, 8)
    $lblTitle.Size = New-Object System.Drawing.Size(260, 28)
    $pnlHeader.Controls.Add($lblTitle)
    $lblTitleVer = New-Object System.Windows.Forms.Label
    $lblTitleVer.Tag = 'hint'
    $lblTitleVer.Text = "Tray v$($script:TrayVersion)  |  Billet Audio Works"
    $lblTitleVer.Location = New-Object System.Drawing.Point(280, 14)
    $lblTitleVer.Size = New-Object System.Drawing.Size(188, 20)
    $pnlHeader.Controls.Add($lblTitleVer)
    # Accent button + hint / error tags, so the skin painter knows them.
    $btnCopy.Tag = 'accent'
    $lblHint.Tag = 'hint'
    $lblStartError.Tag = 'error'
    # SERVICES panel (v1.0.14): one row per service - round glowing dot
    # (green answering / red down / grey not installed), name + port,
    # state word, one-click Fix button. Outer panel is the 1px frame
    # (Tag 'border'), inner panel holds the rows. State + Fix logic is
    # in Get-BilletServiceState / Invoke-BilletServiceFix / Update-ServicePanel.
    $script:svcTips = New-Object System.Windows.Forms.ToolTip
    $pnlSvcOuter = New-Object System.Windows.Forms.Panel
    $pnlSvcOuter.Tag = 'border'
    $pnlSvcOuter.Location = New-Object System.Drawing.Point(16, 538)
    $pnlSvcOuter.Size = New-Object System.Drawing.Size(448, 238)
    $form.Controls.Add($pnlSvcOuter)
    $pnlSvc = New-Object System.Windows.Forms.Panel
    $pnlSvc.Location = New-Object System.Drawing.Point(1, 1)
    $pnlSvc.Size = New-Object System.Drawing.Size(446, 236)
    $pnlSvcOuter.Controls.Add($pnlSvc)
    $script:statusControls['pnlSvc'] = $pnlSvc
    $lblSvcHead = New-Object System.Windows.Forms.Label
    $lblSvcHead.Tag = 'accent'
    $lblSvcHead.Text = 'SERVICES - live status'
    $lblSvcHead.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
    $lblSvcHead.Location = New-Object System.Drawing.Point(10, 4)
    $lblSvcHead.Size = New-Object System.Drawing.Size(200, 16)
    $pnlSvc.Controls.Add($lblSvcHead)
    $lblSvcHint = New-Object System.Windows.Forms.Label
    $lblSvcHint.Tag = 'hint'
    $lblSvcHint.Text = 'green = answering'
    $lblSvcHint.Location = New-Object System.Drawing.Point(316, 4)
    $lblSvcHint.Size = New-Object System.Drawing.Size(130, 16)
    $pnlSvc.Controls.Add($lblSvcHint)
    $svcY = 24
    foreach ($svc in $script:BilletServiceDefs) {
        $dot = New-Object System.Windows.Forms.Panel
        $dot.Tag = 'dot'
        $dot.Location = New-Object System.Drawing.Point(10, ($svcY + 4))
        $dot.Size = New-Object System.Drawing.Size(14, 14)
        try {
            $gp = New-Object System.Drawing.Drawing2D.GraphicsPath
            $gp.AddEllipse(0, 0, 14, 14)
            $dot.Region = New-Object System.Drawing.Region($gp)
            $gp.Dispose()
        } catch { }
        $dot.BackColor = Get-BilletColor -Hex $script:BilletSkin.Grey
        $pnlSvc.Controls.Add($dot)
        $script:statusControls["svc_$($svc.Key)_dot"] = $dot
        $lblSvcName = New-Object System.Windows.Forms.Label
        $lblSvcName.Text = "$($svc.Name) ($($svc.Port))"
        $lblSvcName.Location = New-Object System.Drawing.Point(30, ($svcY + 3))
        $lblSvcName.Size = New-Object System.Drawing.Size(180, 20)
        $pnlSvc.Controls.Add($lblSvcName)
        $script:statusControls["svc_$($svc.Key)_name"] = $lblSvcName
        $lblSvcState = New-Object System.Windows.Forms.Label
        $lblSvcState.Text = 'Checking...'
        $lblSvcState.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
        $lblSvcState.Location = New-Object System.Drawing.Point(214, ($svcY + 3))
        $lblSvcState.Size = New-Object System.Drawing.Size(110, 20)
        $pnlSvc.Controls.Add($lblSvcState)
        $script:statusControls["svc_$($svc.Key)_state"] = $lblSvcState
        $btnSvcFix = New-Object System.Windows.Forms.Button
        $btnSvcFix.Text = 'Fix'
        $btnSvcFix.Tag = $svc.Key
        $btnSvcFix.Location = New-Object System.Drawing.Point(336, $svcY)
        $btnSvcFix.Size = New-Object System.Drawing.Size(100, 22)
        $btnSvcFix.Add_Click({
            try { Invoke-BilletServiceFix -Key $this.Tag } catch { Write-TrayLog "Service Fix button error: $($_.Exception.Message)" }
        })
        $pnlSvc.Controls.Add($btnSvcFix)
        $script:statusControls["svc_$($svc.Key)_btn"] = $btnSvcFix
        $svcY += 26
    }
    # Footer moves below the services panel (version / token / hint were
    # at 432 / 470 / 494 before the panel was added; the +44 header
    # shift above already applied, so these are the final positions).
    $lblVersion.Location = New-Object System.Drawing.Point(16, 784)
    $lblTokenStatus.Location = New-Object System.Drawing.Point(16, 822)
    $lblHint.Location = New-Object System.Drawing.Point(16, 846)
    # How to find / kill this tray app in Task Manager (Fast was stuck
    # with the window open and could not find it - it runs as
    # powershell.exe, not "Billet MCP Suite Tray"). Show the PID on the
    # window itself, and in the tray tooltip (Update-Status). Was at
    # y=302, on top of the gateway line - now in the footer.
    $lblPid = New-Object System.Windows.Forms.Label
    $lblPid.Tag = 'hint'
    $lblPid.Text = "Tray process: powershell.exe (PID $PID) - Task Manager > Details, look for powershell.exe whose Command line contains Billet-MCP-Pro-Tray.ps1. Or right-click the tray icon > Quit."
    $lblPid.Location = New-Object System.Drawing.Point(16, 882)
    $lblPid.Size = New-Object System.Drawing.Size(440, 36)
    $form.Controls.Add($lblPid)
    # Skin picker (v1.0.14): same 4 skins as the editor, switchable +
    # saved. $script: refs only - locals do not survive into the event.
    $lblSkin = New-Object System.Windows.Forms.Label
    $lblSkin.Text = 'Look:'
    $lblSkin.Location = New-Object System.Drawing.Point(16, 922)
    $lblSkin.Size = New-Object System.Drawing.Size(40, 20)
    $form.Controls.Add($lblSkin)
    $cmbSkin = New-Object System.Windows.Forms.ComboBox
    $cmbSkin.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
    foreach ($sk in $script:BilletSkinOrder) { $cmbSkin.Items.Add($script:BilletSkins[$sk].Name) | Out-Null }
    $cmbSkin.SelectedIndex = [Array]::IndexOf($script:BilletSkinOrder, $script:BilletSkinName)
    $cmbSkin.Location = New-Object System.Drawing.Point(60, 920)
    $cmbSkin.Size = New-Object System.Drawing.Size(180, 24)
    $cmbSkin.Add_SelectedIndexChanged({
        try {
            $idx = $script:statusControls['cmbSkin'].SelectedIndex
            if ($idx -ge 0 -and $idx -lt $script:BilletSkinOrder.Count) { Set-BilletTraySkin -SkinName $script:BilletSkinOrder[$idx] }
        } catch { Write-TrayLog "Skin picker error: $($_.Exception.Message)" }
    })
    $form.Controls.Add($cmbSkin)
    $script:statusControls['cmbSkin'] = $cmbSkin
    # Paint everything in the active skin, then fill the live states,
    # then the 3D look (v1.0.19 - region renders behind the controls).
    Set-BilletSkinOnForm -Form $form
    Update-ServicePanel
    Set-BilletTray3DLook -Form $form | Out-Null

    # Billet hero banner at the top of the status window, if it was
    # installed. Skipped while the 3D look is active (v1.0.19): the 3D
    # header is the banner, and shifting every control down 84 px would
    # move the 3D region panels out of their renders' alignment.
    if ((Test-Path $heroImage) -and -not $script:tray3dActive) {
        try {
            # v1.0.14: 84 px, not 110 - the form is taller now (services
            # panel + skin picker), and 952 + 84 still fits a 1080 screen.
            $picH = 84
            foreach ($c in @($form.Controls)) {
                $c.Location = New-Object System.Drawing.Point($c.Location.X, $c.Location.Y + $picH)
            }
            $pic = New-Object System.Windows.Forms.PictureBox
            $pic.Image = [System.Drawing.Image]::FromFile($heroImage)
            $pic.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
            $pic.Location = New-Object System.Drawing.Point(16, 8)
            $pic.Size = New-Object System.Drawing.Size(440, $picH - 8)
            $form.Controls.Add($pic)
            # v1.0.14: grow from the CURRENT height (the form is taller
            # now - services panel + skin picker), never a fixed number.
            $form.Size = New-Object System.Drawing.Size(480, ($form.Size.Height + $picH))
        } catch { }
    }

    # v1.0.7: $script:statusForm here too - the local $form does not survive
    # into these events either.
    $form.Add_Shown({ $script:statusForm.Activate() })
    # Escape closes the window (tray + server keep running).
    $form.KeyPreview = $true
    $form.Add_KeyDown({ param($s, $e) if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Escape) { $script:statusForm.Close() } })
    $form.Add_FormClosed({ $script:statusForm = $null; $script:tray3dBuilt = $false; $script:tray3dActive = $false })
    $form.Show()
}

$script:avExclusionResult = Add-BilletAntivirusExclusions
Write-TrayLog "Antivirus exclusions: $script:avExclusionResult"
if ($script:avExclusionResult -ne 'added') { Write-TrayLog "Antivirus exclusions not added automatically: $(Get-BilletAntivirusExclusionSteps)" }

# --- Tray icon -------------------------------------------------------------------
$notifyIcon = New-Object System.Windows.Forms.NotifyIcon
$billetIco = Join-Path $mcpRoot 'billet.ico'
if (-not (Test-Path $billetIco)) { $billetIco = Join-Path $PSScriptRoot 'branding\billet.ico' }
try {
    if (Test-Path $billetIco) {
        $notifyIcon.Icon = New-Object System.Drawing.Icon($billetIco)
    } elseif (Test-Path $resolveExe) {
        $notifyIcon.Icon = [System.Drawing.Icon]::ExtractAssociatedIcon($resolveExe)
    } else {
        $notifyIcon.Icon = [System.Drawing.SystemIcons]::Application
    }
} catch {
    $notifyIcon.Icon = [System.Drawing.SystemIcons]::Application
}
$notifyIcon.Text = "Billet MCP Suite v$($script:TrayVersion) - Stopped"
$notifyIcon.Visible = $true

# --- Background activity indicator (v1.0.17) --------------------------------
# The gateway (v0.6.6+) writes activity.json next to itself while a long
# tool runs (Blender render, file copy, Ollama chat, install...). The tray
# polls that file every 2 s (Update-ActivityIndicator, its own timer below)
# and lights the icon up while anything is running, so Fast can see at a
# glance that something is going on in the background with his machine.
$script:idleIcon = $notifyIcon.Icon
$script:busyIconA = $null
$script:busyIconB = $null
$script:busyBitmaps = @()
$script:activityPulse = $false
$script:activityFile = Join-Path $mcpRoot 'activity.json'
if (-not (Test-Path $script:activityFile)) { $script:activityFile = Join-Path $PSScriptRoot 'mcp\activity.json' }

function New-BilletBusyIcon {
    # Draw the busy icon at runtime from billet.ico: the same orange B,
    # plus a glowing orange dot at the bottom-right. Two dot sizes so the
    # 2-second timer can pulse between them. No extra .ico file to ship.
    param([int]$DotRadius)
    try {
        if (-not (Test-Path $billetIco)) { return $script:idleIcon }
        $bmp = [System.Drawing.Bitmap]::FromFile($billetIco)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $size = $bmp.Width
        $cx = $size - $DotRadius - 2
        $cy = $size - $DotRadius - 2
        $glow = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(120, 255, 122, 26))
        $g.FillEllipse($glow, ($cx - $DotRadius - 3), ($cy - $DotRadius - 3), (($DotRadius + 3) * 2), (($DotRadius + 3) * 2))
        $dot = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 122, 26))
        $g.FillEllipse($dot, ($cx - $DotRadius), ($cy - $DotRadius), ($DotRadius * 2), ($DotRadius * 2))
        $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::White, 1)
        $g.DrawEllipse($pen, ($cx - $DotRadius), ($cy - $DotRadius), ($DotRadius * 2), ($DotRadius * 2))
        $g.Dispose()
        $script:busyBitmaps += $bmp
        $hicon = $bmp.GetHicon()
        return [System.Drawing.Icon]::FromHandle($hicon)
    } catch {
        Write-TrayLog "Busy icon could not be drawn ($($_.Exception.Message)) - tray icon stays the normal one."
        return $script:idleIcon
    }
}
$script:busyIconA = New-BilletBusyIcon -DotRadius 4
$script:busyIconB = New-BilletBusyIcon -DotRadius 6

function Get-BilletActivity {
    # Read the gateway's activity.json. Returns @{ Busy; Jobs; Stale } or
    # $null when the gateway has never written one (old gateway / not
    # installed). A busy file older than 30 s means the gateway died
    # mid-job - report idle, never a stuck-lit icon.
    try {
        if (-not (Test-Path $script:activityFile)) { return $null }
        $a = Get-Content -Raw $script:activityFile -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        if (-not $a.busy) { return @{ Busy = $false; Jobs = @(); Stale = $false } }
        $upd = [datetime]::MinValue
        if ($a.updated) { [datetime]::TryParse([string]$a.updated, [ref]$upd) | Out-Null }
        if ($upd -ne [datetime]::MinValue -and ((Get-Date) - $upd).TotalSeconds -gt 30) {
            return @{ Busy = $false; Jobs = @(); Stale = $true }
        }
        return @{ Busy = $true; Jobs = @($a.jobs); Stale = $false }
    } catch { return $null }
}

function Start-BilletOverlay {
    # v1.0.18 (2026-12-10, Fast: "but i need installer to work" - the
    # tray said the Overlay was not installed when it WAS): ROOT CAUSE,
    # same bug v1.0.8 already fixed for Remote Control - the tray lives
    # in %LOCALAPPDATA%\davinci-resolve-mcp, NOT in $INSTDIR, so
    # $PSScriptRoot\overlay never exists; and the fallback checked
    # Program Files, but $INSTDIR is %LOCALAPPDATA%\Billet Audio
    # Works\Billet Pro, so that never exists either. The v1.3.9
    # installer HAD put all 6 overlay files in $INSTDIR\overlay
    # (verified live via the gateway), the tray just looked in two
    # places the files could never be. FIX: check the real install
    # folder first - registry InstallDir (covers a custom install
    # folder), then the default $LOCALAPPDATA path, then next to the
    # tray, then the old Program Files fallback. If still not found,
    # the message now says WHERE it looked, instead of blaming the
    # installer. Hidden, no console window. A second click opens a
    # second overlay -- close the extra one with its X.
    $ov = $null
    $checked = @()
    try {
        $regDir = (Get-ItemProperty -Path 'HKCU:\Software\Billet Audio Works\Billet Pro' -Name 'InstallDir' -ErrorAction Stop).InstallDir
        if ($regDir) { $checked += (Join-Path $regDir 'overlay\Start-Billet-Overlay.ps1') }
    } catch { }
    $checked += (Join-Path $localAppData 'Billet Audio Works\Billet Pro\overlay\Start-Billet-Overlay.ps1')
    $checked += (Join-Path $PSScriptRoot 'overlay\Start-Billet-Overlay.ps1')
    if ($env:ProgramFiles) { $checked += (Join-Path $env:ProgramFiles 'Billet Audio Works\Billet MCP Suite\overlay\Start-Billet-Overlay.ps1') }
    foreach ($cand in $checked) {
        if ($cand -and (Test-Path $cand)) { $ov = $cand; break }
    }
    if (-not $ov) {
        Write-TrayLog "Billet Overlay launcher not found. Checked: $($checked -join '; ')"
        Show-BilletMessage -Message "Billet Overlay is not installed yet - tick 'Billet Overlay - floating 3D tachometer' in Billet-MCP-Suite-Setup.exe and run it again. Checked: $($checked -join '; ')" -Title 'Billet Overlay' -Kind Information
        return
    }
    try {
        Start-Process -FilePath "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File', "`"$ov`"" -WindowStyle Hidden
        Write-TrayLog 'Billet Overlay started (floating tachometer).'
    } catch {
        Write-TrayLog "Billet Overlay could not start ($($_.Exception.Message))."
        Show-BilletMessage -Message "Billet Overlay could not start: $($_.Exception.Message)" -Title 'Billet Overlay' -Kind Warning
    }
}

function Update-ActivityIndicator {
    # Called every 2 s by its own timer and from Update-Status. While a
    # gateway job runs: pulsing orange-dot icon + tooltip + menu line +
    # status-window line, all naming the job in plain words. Idle: the
    # normal icon back; the tooltip is left to Update-Status (it owns it)
    # unless it still says WORKING from a job that just finished.
    try {
        $act = Get-BilletActivity
        $busy = $act -and $act.Busy -and $act.Jobs -and $act.Jobs.Count -gt 0
        $script:activityPulse = -not $script:activityPulse
        if ($busy) {
            $job = $act.Jobs[0]
            $elapsed = ''
            try {
                $secs = [int]([datetimeoffset]::UtcNow.ToUnixTimeSeconds() - [double]$job.started)
                if ($secs -ge 0) { $elapsed = " ($($secs)s)" }
            } catch { }
            $label = [string]$job.summary
            if (-not $label) { $label = [string]$job.tool }
            $notifyIcon.Icon = if ($script:activityPulse) { $script:busyIconA } else { $script:busyIconB }
            $notifyIcon.Text = "Billet MCP Suite - WORKING: $label$elapsed"
            if ($miActivity) { $miActivity.Text = "Background activity: $label$elapsed" }
            if ($script:statusControls -and $script:statusControls['lblActivity']) {
                $script:statusControls['lblActivity'].Text = "Background activity: $label$elapsed  (tray icon is lit orange while this runs)"
                $script:statusControls['lblActivity'].ForeColor = [System.Drawing.Color]::FromArgb(255, 122, 26)
            }
        } else {
            if ($script:idleIcon) { $notifyIcon.Icon = $script:idleIcon }
            if ($miActivity) { $miActivity.Text = 'Background activity: idle' }
            if ($notifyIcon.Text -like 'Billet MCP Suite - WORKING:*') {
                $notifyIcon.Text = "Billet MCP Suite v$($script:TrayVersion) - Running (PID $PID)"
            }
            if ($script:statusControls -and $script:statusControls['lblActivity']) {
                $script:statusControls['lblActivity'].Text = 'Background activity: idle'
                $script:statusControls['lblActivity'].ForeColor = [System.Drawing.Color]::Gray
            }
        }
    } catch { Write-TrayLog "Activity indicator update failed ($($_.Exception.Message)) - icon left as-is." }
}


$menu = New-Object System.Windows.Forms.ContextMenuStrip
$miStart = $menu.Items.Add('Start Server')
$miStop = $menu.Items.Add('Stop Server')
$miRestart = $menu.Items.Add('Restart Server')
$miRestartFixed = $menu.Items.Add('Restart Server (use fixed token)')
$miRegen = $menu.Items.Add('Regenerate Token')
$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
$miToken = $menu.Items.Add('Show Token')
$miRemoteToken = $menu.Items.Add('Copy Remote Control Token')
$miActivity = $menu.Items.Add('Background activity: idle')
$miActivity.Enabled = $false  # v1.0.17: text is updated live by Update-ActivityIndicator; disabled so it is never clickable
$miOverlay = $menu.Items.Add('Floating tachometer (show)')
$miOverlay.Add_Click({ Start-BilletOverlay })
$miAV = $menu.Items.Add('Antivirus exclusions...')
$miStatus = $menu.Items.Add('Show Status')
$miPort = $menu.Items.Add('Change Bridge Port...')
$miPort.Add_Click({ $newPort = Show-ChangePortDialog; if ($null -ne $newPort) { Change-BridgePort -NewPort $newPort } })
$miLog = $menu.Items.Add('Open Latest Log')
$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
$miStudio = $menu.Items.Add('Open Studio')
$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
$miRemoteStart = $menu.Items.Add('Billet MCP Suite Remote Control - Start')
$miRemoteStop = $menu.Items.Add('Billet MCP Suite Remote Control - Stop')
$miGatewayStart = $menu.Items.Add('Billet MCP Suite Gateway - Start')
$miGatewayStop = $menu.Items.Add('Billet MCP Suite Gateway - Stop')
$miGatewayRestart = $menu.Items.Add('Billet MCP Suite Gateway - Restart')
$miBlenderFix = $menu.Items.Add('Fix Blender add-on')
$miVirtualDisplay = $menu.Items.Add('Install virtual display driver')
$miLaunchAdmin = $menu.Items.Add('Launch app as admin...')
$miCheckApps = $menu.Items.Add('Check all apps')
$miPasswords = $menu.Items.Add('Passwords / Connections...')
# LOOK submenu (v1.0.14): the 4 skins, switchable + saved. $this.Tag
# carries the skin key - the loop variable does not survive into the
# click event (same $script: / $this rule as the status window).
$miLook = New-Object System.Windows.Forms.ToolStripMenuItem('Look (skin)')
$script:skinMenuItems = @{}
foreach ($sk in $script:BilletSkinOrder) {
    $miSkin = $miLook.DropDownItems.Add($script:BilletSkins[$sk].Name)
    $miSkin.Tag = $sk
    $miSkin.Add_Click({
        try { Set-BilletTraySkin -SkinName $this.Tag } catch { Write-TrayLog "Look menu error: $($_.Exception.Message)" }
    })
    $script:skinMenuItems[$sk] = $miSkin
}
$menu.Items.Add($miLook) | Out-Null
$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
$miKill = $menu.Items.Add('Kill Switch - kill all Billet + restart clean')
$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
$miQuit = $menu.Items.Add('Quit')

$miStart.Add_Click({
    if (Start-Server) {
        $notifyIcon.ShowBalloonTip(3000, 'Billet MCP Suite', 'Server started.', [System.Windows.Forms.ToolTipIcon]::Info)
        # v1.0.10 GATEWAY (Fast: "so fix it!" - the gateway on 8001 was
        # never running): Start Server also starts the gateway when it
        # is installed and not already answering, so Blender / ComfyUI /
        # LUNA / OBS have a front door. Not installed = nothing happens,
        # no error, no pop-up. The gateway start never blocks the
        # bridge start: it logs plainly and the status window shows it.
        if ((Get-GatewayScriptPath) -and -not (Test-GatewayRunning)) {
            if (Start-Gateway) { Write-TrayLog 'Start Server also started the gateway on port 8001.' }
        }
    } else {
        $reason = if ($script:startFailureReason) { $script:startFailureReason } else { 'The server process exited straight away. Check the error log.' }
        Show-StartFailure -Reason $reason
    }
    Update-Status
})
$miStop.Add_Click({ Stop-Server; Update-Status })
$miRestart.Add_Click({
    Stop-Server
    Start-Sleep -Seconds 1
    if (Start-Server) {
        $notifyIcon.ShowBalloonTip(3000, 'Billet MCP Suite', 'Server restarted.', [System.Windows.Forms.ToolTipIcon]::Info)
    } else {
        $reason = if ($script:startFailureReason) { $script:startFailureReason } else { 'The server process exited straight away. Check the error log.' }
        Show-StartFailure -Reason $reason
    }
    Update-Status
})
$miRegen.Add_Click({ Regenerate-Token })
$miRestartFixed.Add_Click({ Restart-ServerWithFixedToken })
$miLog.Add_Click({ Open-LatestInstallLog })
$miToken.Add_Click({ Show-StatusForm })
$miRemoteToken.Add_Click({ $rt = Get-RemoteToken; if ($rt) { [System.Windows.Forms.Clipboard]::SetText($rt); try { $notifyIcon.ShowBalloonTip(5000, 'Billet MCP Suite Remote Control', 'Remote Control token copied - send it to Muse once. It works standalone, no Billet MCP Gateway needed.', [System.Windows.Forms.ToolTipIcon]::Info) } catch { } } else { Show-BilletMessage -Message "No Remote Control token yet - start Remote Control once (it generates the token), then copy it here." -Title 'Billet MCP Suite Remote Control' -Kind Information } })
$miAV.Add_Click({ Show-AntivirusExclusionsDialog })
$miStatus.Add_Click({ Show-StatusForm })
$miStudio.Add_Click({
    if ($resolveExe -and (Test-Path $resolveExe)) { Start-Process -FilePath $resolveExe }
    else { Show-BilletMessage -Message "Studio was not found in a standard location. Open Studio yourself, or run Billet-MCP-Suite-Setup.exe again and pick the Studio app in the file picker when it appears." -Title 'Billet MCP Suite' -Kind Information }
})
$miRemoteStart.Add_Click({
    if (Start-RemoteControl) {
        $notifyIcon.ShowBalloonTip(3000, 'Billet MCP Suite Remote Control', 'Remote Control started on port 8002 (Tailscale only). Turn it off when Muse is done testing.', [System.Windows.Forms.ToolTipIcon]::Info)
    }
    Update-Status
})
$miRemoteStop.Add_Click({ Stop-RemoteControl; Update-Status })
$miGatewayStart.Add_Click({
    if (Start-Gateway) {
        $notifyIcon.ShowBalloonTip(3000, 'Billet MCP Suite Gateway', 'Gateway started on port 8001 (Tailscale only). Blender / ComfyUI / LUNA / OBS go through it.', [System.Windows.Forms.ToolTipIcon]::Info)
    }
    Update-Status
})
$miGatewayStop.Add_Click({ Stop-Gateway; Update-Status })
$miGatewayRestart.Add_Click({ if (Restart-Gateway) { $notifyIcon.ShowBalloonTip(3000, 'Billet MCP Suite Gateway', 'Gateway restarted on port 8001.', [System.Windows.Forms.ToolTipIcon]::Info) }; Update-Status })
$miBlenderFix.Add_Click({
    if (Fix-BlenderAddon) {
        $notifyIcon.ShowBalloonTip(5000, 'Billet MCP Suite - Blender', 'Blender add-on installed + enabled + verified. Open Blender and its 9877 server starts itself - no manual steps in Blender.', [System.Windows.Forms.ToolTipIcon]::Info)
    } else {
        Show-BilletMessage -Message "The Blender add-on could not be verified. See logs\blender-addon-install-*.log for the real reason (usual: Blender was open and overwrote the saved preferences - close Blender completely and use Fix Blender add-on again).`n`nBlender control is NOT claimed working until the status window shows Blender (9877): Running." -Title 'Billet MCP Suite - Blender' -Kind Information
    }
    Update-Status
})
$miVirtualDisplay.Add_Click({
    if (Fix-VirtualDisplay) {
        $notifyIcon.ShowBalloonTip(5000, 'Billet MCP Suite - Virtual display', 'Virtual display installed + verified. Remote Control screenshots now work with the monitor off.', [System.Windows.Forms.ToolTipIcon]::Info)
    } else {
        Show-BilletMessage -Message "The virtual display could not be verified. See logs\virtual-display-install-*.log for the real reason (usual: no internet, or the device could not be created - the log has the Device Manager manual steps).`n`nRemote Control still works while a monitor is on. Fallbacks: Amyuni USBMMIdd or a $4-7 HDMI dummy plug - see mcp\bridges\virtual-display\README-Virtual-Display.md." -Title 'Billet MCP Suite - Virtual display' -Kind Information
    }
    Update-Status
})
$miLaunchAdmin.Add_Click({
    # v1.0.13: pick an app (Pro Tools first), launch it elevated.
    # The picker + launcher log every outcome - never silent.
    $appKey = Show-AppPickerDialog
    if ($appKey) { Start-AppAsAdmin -AppKey $appKey }
    Update-Status
})
$miCheckApps.Add_Click({ Show-AppStatusWindow; Update-Status })
$miPasswords.Add_Click({ Show-PasswordsWindow; Update-Status })
$miKill.Add_Click({
    # KILL SWITCH (permanent rule, all Billet software): hand off to the
    # Billet Quick Editor's standalone script - it kills editor / tray / server /
    # engine, verifies, and restarts ONE editor + this tray cleanly. It
    # NEVER kills Resolve.exe and NEVER touches projects. The script waits
    # 2s first, so this tray has time to get out of the way.
    $killScript = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Editor\Billet-Kill-Switch.ps1'
    if (Test-Path $killScript) {
        try { $notifyIcon.ShowBalloonTip(3000, 'Billet MCP Suite', 'Kill Switch: killing all Billet processes, restarting clean. Studio itself is never touched.', [System.Windows.Forms.ToolTipIcon]::Warning) } catch { }
        Start-Process "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$killScript`""
    } else {
        # Editor not installed: fall back to stopping just the server + tray.
        Stop-Server
        Show-BilletMessage -Message "Billet Quick Editor is not installed, so the full Kill Switch script was not found.`n`nStopped the MCP server only. Install the Billet Quick Editor for the full Kill Switch (it kills editor + tray + server + engine and restarts clean).`n`nStudio itself was NOT touched." -Title 'Billet MCP Suite - Kill Switch' -Kind Information
    }
    Update-Status
})
$miQuit.Add_Click({
    # Quitting the tray app leaves the server running. Use Stop Server to stop it.
    # Close the status window first if it is open, then exit for real.
    try { if ($script:statusForm -and -not $script:statusForm.IsDisposed) { $script:statusForm.Close() } } catch { }
    try { Remove-Item -Path (Join-Path $logDir 'tray.pid') -Force -ErrorAction SilentlyContinue } catch { }
    $notifyIcon.Visible = $false
    $timer.Stop()
    [System.Windows.Forms.Application]::Exit()
})
# CLICK WIRING (v1.0.2): NO MouseClick handler at all. MouseClick
# fires for both buttons and, in the old build, the status window it
# opened stole focus and closed the right-click menu a couple of
# seconds after it appeared - and every click opened another copy.
# Now only MouseUp is used: Right = show the menu MANUALLY at the
# cursor, Left = status window only. The ContextMenuStrip is NOT
# assigned to the NotifyIcon (automatic showing + our handler would
# fight), and balloon tips are suppressed while the menu is open.
$menu.Add_Opening({ $script:menuOpen = $true })
# LOOK (v1.0.14): refresh the skin check marks + menu colours every
# time the menu opens, so the tick always matches the active skin.
$menu.Add_Opening({ Set-BilletMenuSkin })
$script:trayMenu = $menu
Set-BilletMenuSkin
$menu.Add_Closed({ $script:menuOpen = $false })
$notifyIcon.Add_MouseUp({
    param($sender, $e)
    if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Right) {
        $menu.Show([System.Windows.Forms.Cursor]::Position)
    }
    elseif ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) { Show-StatusForm }
})


function Update-Status {
    # Cheap: Test-ServerRunning checks the local process first (no
    # network) and only does the fast TCP port check if there is no
    # local process. The 10-second timer calls this on the UI thread,
    # so it must never block.
    $running = Test-ServerRunning
    if ($running) {
        $notifyIcon.Text = "Billet MCP Suite v$($script:TrayVersion) - Running (PID $PID)"
        $script:token = Get-ServerToken
    } else {
        $notifyIcon.Text = "Billet MCP Suite v$($script:TrayVersion) - Stopped (PID $PID)"
    }
    $miStart.Enabled = -not $running
    $miStop.Enabled = $running
    $remoteRunning = Test-RemoteRunning
    $miRemoteStart.Enabled = -not $remoteRunning
    $miRemoteStop.Enabled = $remoteRunning
    $gatewayRunning = Test-GatewayRunning
    $miGatewayStart.Enabled = -not $gatewayRunning
    $miGatewayStop.Enabled = $gatewayRunning
    $miGatewayRestart.Enabled = $gatewayRunning
    if ($script:statusForm -and -not $script:statusForm.IsDisposed -and $script:statusControls -and $script:statusControls['lblGateway']) {
        $script:statusControls['lblGateway'].Text = Get-GatewayStateText
        if ($script:statusControls['lblBlender']) { $script:statusControls['lblBlender'].Text = Get-BlenderStateText }
        if ($script:statusControls['lblAppGroups']) { $script:statusControls['lblAppGroups'].Text = Get-AppGroupStateText -Quick }
        Update-ServicePanel
        Update-Tray3DGauge
    }
    $miRestart.Enabled = $true
}

# --- Watchdog: keep the tooltip and token fresh -----------------------------------
# 10 seconds, not 5: Update-Status is cheap now, but there is no need to
# poll the port twice as often as a human can read the tooltip.
$script:retryTick = 0
$script:gatewayWasRunning = $false
$script:remoteWasRunning = $false
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 10000
$timer.Add_Tick({
    # A second tray copy sets this event instead of opening a window:
    # bring the running tray's status window to the front.
    if ($script:showEvent) {
        try {
            if ($script:showEvent.WaitOne(0)) {
                try { $script:showEvent.Reset() } catch { }
                Show-StatusForm
            }
        } catch { }
    }
    Update-Status
    # WATCHDOG (v1.0.4): if the server is down, retry the start once a
    # minute (every 6th tick) - this is what picks the server up after
    # the bridge is installed while the tray was already running, and
    # what restarts it after a crash. No pop-up on a retry failure
    # (the reason is in tray-server.log + the status window); a balloon
    # only on a retry that SUCCEEDS, so it never nags every minute.
    $script:retryTick++
    if (($script:retryTick % 6) -eq 0 -and -not (Test-ServerRunning)) {
        if ((Test-Path $serverPy) -and (Test-Path $venvPython)) {
            Write-TrayLog 'Watchdog: server is down and the bridge files are there - retrying the server start.'
            if (Start-Server) {
                try { $notifyIcon.ShowBalloonTip(3000, 'Billet MCP Suite', 'Server started (automatic retry). Right-click the tray icon for Start / Stop / Token.', [System.Windows.Forms.ToolTipIcon]::Info) } catch { }
                Update-Status
            } else {
                Write-TrayLog "Watchdog retry failed: $($script:startFailureReason)"
            }
        }
    }
    # WATCHDOGS (v1.0.6, TOP RULE): gateway (8001) + Remote Control (8002)
    # get the same treatment as the bridge - if a service the tray has
    # SEEN running this session dies, retry it once a minute, log it,
    # show it in the status window, never die silently. A Kill Switch
    # kill restarts the tray with both flags false, so nothing comes
    # back on its own after a kill. No pop-up on a retry failure.
    if (($script:retryTick % 6) -eq 0) {
        if ($script:gatewayWasRunning -and -not (Test-GatewayRunning)) {
            $gw = Get-GatewayScriptPath
            if ($gw) {
                Write-TrayLog 'Watchdog: gateway (8001) was running and is now down - retrying the gateway start.'
                try { Start-Process -FilePath "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList '-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File', "`"$gw`"", '-NonInteractive' -WindowStyle Hidden } catch { Write-TrayLog "Watchdog gateway retry failed to launch: $($_.Exception.Message)" }
            } else { Write-TrayLog 'Watchdog: gateway (8001) is down but the gateway launcher was not found - run Billet-MCP-Suite-Setup.exe again with Billet MCP Gateway ticked.' }
        }
        if ($script:remoteWasRunning -and -not (Test-RemoteRunning) -and (Get-RemoteServerPath) -and (Get-RemoteToken)) {
            Write-TrayLog 'Watchdog: Remote Control (8002) was running and is now down - retrying the Remote Control start.'
            if (Start-RemoteControl) { Write-TrayLog 'Watchdog: Remote Control restarted.' } else { Write-TrayLog "Watchdog Remote Control retry failed: $($script:startFailureReason)" }
        }
    }
})
$timer.Start()

# Activity indicator timer (v1.0.17): 2 s, so the icon lights up and the
# tooltip names the job promptly when background work starts, and the dot
# pulses while it runs. Cheap: one small JSON file read, no network.
$activityTimer = New-Object System.Windows.Forms.Timer
$activityTimer.Interval = 2000
$activityTimer.Add_Tick({ Update-ActivityIndicator })
$activityTimer.Start()

# --- Tray identity: write the PID so the tray can be found/killed -------
# The tray runs as powershell.exe, not "Billet MCP Suite Tray", so Fast could
# not find it in Task Manager when the window froze. Write the PID to
# %LOCALAPPDATA%\davinci-resolve-mcp\logs\tray.pid, show it in the
# tray tooltip (Update-Status) and on the status window, and document
# the kill command in the README. Quit removes this file.
try {
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    Set-Content -Path (Join-Path $logDir 'tray.pid') -Value "$PID" -NoNewline -Encoding Ascii -ErrorAction SilentlyContinue
} catch { }

# --- Start the server when the tray app starts ------------------------------------
# A failure here used to be a balloon tip only, and if the balloon was
# missed there was no icon and no explanation. Now it is a visible
# MessageBox with the reason and log path, and the tray stays up.
if (Start-Server) {
    if ($script:serverAlreadyRunning) {
        $notifyIcon.ShowBalloonTip(5000, 'Billet MCP Suite', "A server is already running on port $($script:BridgePort) - using it. Right-click the tray icon for Start / Stop / Token.", [System.Windows.Forms.ToolTipIcon]::Info)
    } else {
        $notifyIcon.ShowBalloonTip(3000, 'Billet MCP Suite', "Server started in the background on port $($script:BridgePort). Right-click the tray icon for Start / Stop / Token.", [System.Windows.Forms.ToolTipIcon]::Info)
    }
} else {
    $reason = if ($script:startFailureReason) { $script:startFailureReason } else { 'The server process exited straight away. Check the error log.' }
    Show-StartFailure -Reason $reason
}

# --- Deferred connection check from install (v1.2.6) ----------------------
# If the installer ran with Studio closed, it wrote
# bridge-check-deferred.txt and skipped the Studio connection check.
# Run it once now, on first tray start, and delete the marker.
$deferredMarker = Join-Path $env:LOCALAPPDATA 'Billet Audio Works\Billet Pro\logs\bridge-check-deferred.txt'
if (Test-Path $deferredMarker) {
    $deferredResult = Test-Connection
    Write-TrayLog "Deferred Studio connection check from install: $deferredResult"
    try { Remove-Item $deferredMarker -Force -ErrorAction SilentlyContinue } catch { }
}
# WATCHDOG SEED (v1.0.6): only restart a service the tray has SEEN
# running this session. A Kill Switch kill restarts the tray with
# both flags false, so nothing comes back on its own after a kill.
if (Test-GatewayRunning) { $script:gatewayWasRunning = $true }
if (Test-RemoteRunning) { $script:remoteWasRunning = $true }
Update-Status

$appContext = New-Object System.Windows.Forms.ApplicationContext
[System.Windows.Forms.Application]::Run($appContext)
