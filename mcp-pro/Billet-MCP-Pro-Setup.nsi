; Billet-MCP-Pro-Setup.nsi
; ============================================================
; Billet Audio Works - Billet MCP Suite
; Version 1.3.5 (2026-12-10): BRIDGE PORT SETTING (Fast: "why can't Billet MCP Suite just use a different port instead" + "yes port config setting on install and in tray but leave it on 8000 default") - the Billet MCP Suite bridge port is now CONFIGURABLE, default 8000. A Bridge Port page (after Directory, before InstFiles) shows the port in a text box, prefilled from the existing install or 8000; silent installs use Setup.exe /S /BridgePort=NNNN. The tray (v1.0.10) shows "Bridge port: NNN" in the status window and has Change Bridge Port in the menu and a Change Port button, plus Billet MCP Suite Gateway - Start / Stop / Restart in the menu and "Gateway (8001): Running/Stopped" in the status window. Part 2 (same day, Fast: "so fix it!" - the gateway on 8001 was never running): the finish boxes / silent /S gateway start is now VERIFIED (60 s poll of 8001, real reason from billet-mcp-server-err.log on failure), the gateway launcher never starts a second copy, Remote Control says plainly when Defender blocks the screenshot helper (SCREENSHOT BLOCKED BY ANTIVIRUS + whitelist steps, screenshot_last_error in /api/status), and the ComfyUI section checks whether 8188 actually answers after the port fix. Canonical store: registry HKCU\Software\Billet Audio Works\Billet Pro\BridgePort + bridge-port.txt in the install folder (registry wins, file is the fallback). Validation: 1024-65535, not a reserved Billet port (8001 gateway, 8002 Remote Control, 8188 ComfyUI, 9877 Blender, 9878 Ableton, 4455 OBS, 31416 Pro Tools, 4718 LUNA engine, 8790 LUNA bridge, 38452 Photoshop, 80/443 system). A bad port warns plainly and keeps 8000 - never hangs, never aborts. Everything that connects (installer checks, tray, Start-After-Install, gateway passthrough, Desktop starter) reads the configured port. Existing installs keep 8000 unless the user changes it.
;   MISSING-APP RULE + PRO TOOLS ADMIN (same v1.3.5 batch, live tower findings 2026-12-10: Pro Tools launch failed WinError 740 - it needs admin; PTSL needs a free Avid developer certificate not installed; Ableton/FL/Premiere/AE were "not found" because the gateway only checked standard C:\Program Files paths; Photoshop launch timed out at 30 s - slow start, not failure; OBS WebSocket 4455 not enabled; Spotify not authorised; LUNA Add On not installed): an app that is not installed NEVER fails the whole install. Every app component is optional - a missing app is a warning, logged, with its official download link in the prompt, in the log AND in logs\manual-downloads.txt, and the install continues. A failed app-bridge install now asks Retry / Continue / Abort (Abort only if the user chooses it) instead of an OK-only box. Adobe apps are NEVER auto-downloaded - link only, install from Creative Cloud. Install-Billet-MCP-Pro.ps1 also creates a Start Menu "Launch Pro Tools as admin" shortcut when Pro Tools is found (or a plain note in manual-downloads.txt when it is not), and the tray v1.0.13 has Launch app as admin + Check all apps.
;   BLENDER FUTURE-PROOF (same v1.3.5 batch, Fast: "future proof this so users won't have to do all this"): the installer now RUNS Install-Billet-Blender-Addon.ps1 (installs the add-on into every Blender version, enables it headless, verifies it); add-on v0.3.0 auto-starts its 9877 server on register() + after every .blend load; tray v1.0.12 has Fix Blender add-on + a Blender (9877) status line; gateway v0.6.1 has blender_fix_addon (197 tools) and blender_status reports addon_installed + fix. No manual steps in Blender any more.
; Version 1.3.5 (2026-12-10): OBS PASSWORDS + LOOK (Fast: \"don't give me that plain look again!\" + OBS auth turned off live because the password was unknown) - (a) the gateway (v0.6.3) reads the OBS WebSocket password straight from OBS's own config file, with the tray credentials file as fallback - see mcp\\bridges\\obs\\obs_client.py; new gateway tools passwords_status / passwords_set_obs and a tray Passwords / Connections window (OBS, Spotify OAuth, Pro Tools PTSL certificate, LUNA, Blender/ComfyUI, Studio + gateway tokens - status only, never a value; auth is never silently disabled). (b) LOOK: the installer is Look A Gunmetal Orange throughout - MUI_BGCOLOR 0E0E12 + MUI_TEXTCOLOR EDEDEF (was black text on a near-black background), branded welcome/finish bitmaps, the components tree + all MUI page labels coloured dark (ColorMUIPage), and the custom Start / Bridge Port / Look pages coloured with SetCtlColors. The installer itself stays Look A (approved); a new Look page picks the tray's starting skin - the 4 skins (Gunmetal Orange #FF6B1A/#1C1C22, Carbon Gold #D4AF37/#211D15, Blueprint Cyan #35E0E6/#173A5E header #2A5A8A, Bunker Dark #A78BFA/#1D1830) switch live in the tray (Look menu + status window), saved to registry TraySkin + tray-skin.txt. (c) ICON: the installer/tray icon is now Fast's new orange 3D B (branding\\billet.ico, converted from his thumbnail); the knob-B dial icon is kept as branding\\billet-knob.ico, not deleted.
; Version 1.3.6 (2026-12-10): VIRTUAL DISPLAY (Fast: "when my monitor is off it still has a virtual screen... make it part of the install"). New optional component SecVirtualDisplay, OFF by default (a driver install needs admin + is a real system change, so the user chooses it knowingly): downloads the official Virtual Display Driver (VirtualDrivers, free, MIT, SignPath-signed) at install time, verifies its signature, installs it and creates the virtual display, so Remote Control screenshots work with the monitor off. A failed virtual display install is a warning (Retry / Continue / Abort) and never fails the whole install; uninstall removes the driver + display cleanly. Gateway v0.6.4 has virtual_display_status / virtual_display_fix (202 tools); tray v1.0.15 has Install virtual display driver + a Virtual display status line. Fast's tower driver is NOT confirmed yet - candidates + how to confirm are in mcp\bridges\virtual-display\README-Virtual-Display.md.
; Version 1.3.9 (2026-12-10, Fast: "is the real fix ready can we deploy that")
; Version 1.3.15 (2026-12-16, Fast: fix installer bugs first): FRESH-MACHINE BRIDGE FIX - fixed token no longer creates a non-managed bridge folder before setup (deferred to logs backup, restored after); partial folder moved aside BEFORE first setup attempt; setup stdin from NUL so a prompt can never hang it. SILENT START FIX - server start is ExecWait (async Exec child died with the installer/SSH session on the mini; finish-start.log showed only the Remote call) and Start-After-Install launches services detached via WMI so they persist. Deps: 1618 (another installer running) retries once after 60 s.
; Version 1.3.14 (2026-12-14, Fast): RENAMED to Billet MCP Suite everywhere Fast sees it (Setup-Billet-MCP-Suite-Setup.exe, pages, Start Menu, tray, Apps & Features); install folders, registry keys and script file names are unchanged so it upgrades cleanly and the token stays. FFmpeg ships INSIDE the installer (bundled\ffmpeg-release-essentials.zip, gyan.dev, sha256-checked at build). The Resolve bridge is PINNED: davinci-resolve-mcp 5.14.48 ships inside (bundled\davinci-resolve-mcp-5.14.48.tgz, npm sha512-checked at build) instead of npx fetching whatever npm has that day. Old 'Billet MCP Pro' shortcuts are removed on install and uninstall.
; Version 1.3.13 (2026-12-13): bridge venv repair runs "<venv python> -m pip" instead of pip.exe (broke after the venv was moved: "Fatal error in launcher"), quotes pip args with spaces (PS 5.1), restores a missing pip with ensurepip. Tray v1.0.22. From the T-001 review on the Muse-Claude bridge.
; Version 1.3.12 (2026-12-13, Fast: "8 steps, 3"): CLEAN UP built into the installer - third Start-page button "Clean Up..." (and a Start Menu shortcut) runs Billet-Cleanup.ps1: scans for leftovers from earlier or failed installs (temp pip logs, dead .sync-staging/.sync-retired folders, stale tray.pid, old rotated server logs, cancelled-install markers, old install logs, old tray backups, the pre-rename Resolve MCP folder without running its uninstaller, pre-rename and broken shortcuts, orphaned uninstall entries), shows the list, then "Remove leftovers" or "Remove everything" (token backup to the user folder, stop Billet MCP Suite processes, run uninstall.exe, sweep what is left). Only Billet MCP Suite files - Billet Suite / Quick Editor / AI Stems untouched. Tray v1.0.21: venv probe -c code double-quoted (PS 5.1 Start-Process does not quote list args, so the probe ran python -c import ... as split words and ALWAYS failed - the real cause of "bridge venv is missing its Python packages and the last repair failed"), process handle cached so ExitCode is real (pip succeeded but the tray read $null and logged "timed out or could not start"), menu skin Add-Type references System.Windows.Forms + System.Drawing, Start-Server sets DAVINCI_MCP_ALLOWED_HOSTS (tower names, MagicDNS name, Tailscale + LAN IPv4) so DNS-rebinding protection stays on for the 0.0.0.0 bind and Tailscale Serve (https://<tower>.<tailnet>.ts.net:10000) is accepted. Install-Billet-MCP-Pro.ps1 Test-BridgeVenv / Invoke-VenvPip and Repair-Billet-Bridge-Venv.ps1 get the same two fixes. SILENT INSTALL FIX: the silent-mode block was pasted twice, so /S passed -NonInteractive -Silent twice and PowerShell refused to start the script (every silent install hung with an empty log); pre-launch log lines now append (FileSeek END) instead of overwriting the top of the log. Gateway 0.8.0 needs billet_platform.py - it is now shipped (the fixed file list left it out, so 0.8.0 crashed at start). Start-After-Install: Start-HiddenPs never worked (a $args parameter and "@(...) + $args" inside the Start-Process call: "A positional parameter cannot be found that accepts argument +") so the installer never started the gateway or Remote Control itself; fixed, and an install over a running gateway / Remote Control now restarts them when the running version differs from the installed files. Silent installs: the start of Remote Control + server moved from the first section to .onInstSuccess, so it runs after the Gateway / Remote Control files are copied (it raced the copy and could restart the OLD Remote Control). NSIS poll loop: the "still installing" counter no longer overwrites $R0 (the PowerShell arguments) - with it the 15 s PowerShell retry relaunched with no arguments and Setup looped forever (seen live on the tower 2026-12-13); PID wait raised to 90 s. Uninstaller questions get /SD IDNO (silent uninstall keeps the bridge folder and token). Ships gateway + Remote Control v0.8.0 staged from billet-suite gateway/ (tools/stage_gateway.py) - the one official gateway source; replaces 0.6.12 / 0.6.4 on the tower. Verified on Ryzen9Tower 2026-12-13: Resolve MCP 5.14.48, mcp 1.30.0, MCP initialize PASS local and via Tailscale Serve.
; Version 1.3.11 (2026-12-11, Fast: "why is this port 8000 having so many issues" + tray screenshot "Server process exited straight away (exit code 1)"): ROOT CAUSE read from the real server-error.log on the tower (via the Photoshop bridge, Blender was dead): the bridge venv existed (server.py + venv Python both present) but its site-packages held ONLY pip - no mcp, no anyio, nothing - so server.py died at import (src/utils/mcp_stdio.py line 8: import anyio) with ModuleNotFoundError: No module named 'anyio', exit code 1. The "already installed" gate was file-existence only, so every re-install skipped setup and the bare venv was never repaired. FIX: Test-BridgeVenv (real import probe) + Repair-BridgeVenv (upstream install.py's own pip install: mcp[cli]>=1.30,<2 then -r requirements.txt); the skip gate now repairs a broken venv instead of skipping, post-setup verification requires the probe to pass before claiming success, tray v1.0.19 does the same check on Start-Server (repair once per session, 10-minute retry gate) and shows the last error line from server-error.log in the status window, the Desktop starter self-heals, and a standalone Repair-Billet-Bridge-Venv.ps1 ships for a one-click fix. The <2 pin is load-bearing: SDK 2.x dropped mcp.server.fastmcp. InstallerVersion bumped to 1.3.11 (was stale at 1.3.7 while the NSI shipped 1.3.10). v0.6.7 additions (Fast: "anything else you foresee" 2026-12-11): gateway v0.6.7 - app_launch ollama (launch spec was missing entirely, so app_launch said "exe not found" while ollama_status found the same exe via PATH; ollama serve now runs with OLLAMA_MODELS pointed at the downloaded models); Blender add-on timer fix v0.6.7 synced into ALL copies incl. the installer tree (it was only in one workspace copy, so v1.3.11 would have shipped the old add-on); Install-Billet-Blender-Addon.ps1 quoting fix (Start-Process array --python-expr split the expression and Blender tried to open a file called "bpy;" - now temp .py file + --python, success judged by a stdout marker because Blender Start-Process ExitCode comes back null on this tower, verified live: installed=True enabled=True verified=True); Repair-Billet-Bridge-Venv.ps1 actually ships now (it was referenced but never copied by the NSI).
; Version 1.3.10 (2026-12-10, Fast: "but i need installer to work" - the tray said the Overlay was not installed when it WAS): ROOT CAUSE was NOT the installer section - SecOverlay is a plain default-selected section, .onInit never deselects it, and all 6 overlay files WERE in $INSTDIR\overlay on the tower (verified live via billet_write_file probe: every file already exists). The bug was the TRAY v1.0.17 lookup in Start-BilletOverlay: it checked $PSScriptRoot\overlay (tray lives in %LOCALAPPDATA%\davinci-resolve-mcp, not $INSTDIR, so never there) and Program Files\Billet Audio Works\Billet MCP Suite\overlay ($INSTDIR is %LOCALAPPDATA%\Billet Audio Works\Billet Pro, so never there either) - the same bug v1.0.8 already fixed for Remote Control. FIX: tray v1.0.18 checks registry InstallDir, then the default $LOCALAPPDATA path, then next to the tray, then Program Files; the not-found message now says where it looked. NSI hardening in the same batch: SecOverlay now CreateDirectorys the Start Menu folder before CreateShortcut (it failed silently if the Start Menu section was unticked), a MUI description for SecOverlay (it had none), VerifyInstall now checks the overlay files when SecOverlay is ticked (same Abort/Retry/Ignore pattern as the tray files, so a genuinely missing overlay can never pass silently again), and RecordComponents now records Overlay. Fast approved the build 2026-12-10; EXE v1.3.10 built after that approval (tray v1.0.18 inside).: (1) GATEWAY v0.6.6 (209 tools) - new billet_write_file (copy files onto the tower silently through the gateway, Billet folders only, logged, no shell, no visible PowerShell) + billet_activity (what background work is running) + Ollama bridge (5 tools, local Qwen). (2) TRAY v1.0.17 - background-activity indicator: icon lights up orange / pulses with a glowing dot while a gateway job runs, tooltip + status line + menu item say what is running, back to normal when idle. (3) BILLET OVERLAY v1.0.0 - new tickable component: a small draggable floating 3D tachometer (GPU / CPU / RAM + background activity), gauge face is the real Billet Dial part render from the 3D Library, launched from the tray menu or Start Menu. Deploy = Fast double-clicks this installer; it copies the new gateway and restarts it.
; Version 1.3.8 (2026-12-10, Fast: black text background BACK + no PowerShell window + hang fix): (1) COLOURS BACK - MUI_BGCOLOR / MUI_TEXTCOLOR / INSTFILESPAGE_COLORS removed, every dark SetCtlColors removed - installer pages back to NSIS default light with black text, as before v1.3.5. Orange headings kept (transparent background). Skin radios + finish checkboxes keep UnthemeControl, now black-on-transparent. (2) NO POWERSHELL WINDOW - main install Exec now -WindowStyle Hidden (was plain Exec - the console window Fast saw); taskkill via nsExec (hidden); AV shortcut Hidden. (3) HANG FIX - step-failure Popup times out after 120 s and continues (was 0 = wait forever); PID-alive gate gives up after 60 s and believes the done marker; poll loop logs "still installing" every 60 s. Source only - no EXE built.
; Version 1.3.7 (2026-12-10, pitfall audit): WRITE-* ORDERING FIX - Write-Step / Write-Ok / Write-Warn / Write-Bad were defined at line ~925 of Install-Billet-MCP-Pro.ps1 but called from line ~471 (Get-BridgePort, the Bridge Port block, the deps fallback) - the same top-down ordering bug as the v1.3.6 AV failure. An invalid stored/requested port, or a missing Billet-Dependencies.ps1, died 'The term Write-Warn is not recognized' and the trap killed the whole install with exit 1. The four helpers (and $script:failures) moved up before the Bridge Port block; full call/definition audit in this batch found no other ordering landmine. Also: gateway DetailPrint / component description corrected to v0.6.4 (202 tools, was stale v0.6.3 / 200 tools); File /r now excludes __pycache__ so no stale .pyc ships.
; Version 1.3.6 live-test fixes (2026-12-10, Fast's v1.3.6 tower run): (1) LOOK PAGE BLACK TEXT - the four skin radio buttons were solid black bars, text invisible. Root cause: SetCtlColors does NOT recolour themed BUTTON-class controls - Windows visual styles draw radio text black and ignore WM_CTLCOLORBTN, while SetCtlColors had painted the background near-black. Fix: new UnthemeControl (UxTheme::SetWindowTheme with empty strings) called on every radio before SetCtlColors, same for the two Start-page push buttons, and ColorMUIPage now also handles the finish-page start checkboxes (1200/1201) and is hooked for MUI_PAGE_FINISH (it was not hooked there before). (2) AV EXCLUSIONS EXIT 1 - install-001.log died at "The term 'Add-BilletAntivirusExclusions' is not recognized" at Install-Billet-MCP-Pro.ps1:476. Root cause: the function was defined at line 1599 but called at line 476 - PowerShell runs top-down. Fix in Install-Billet-MCP-Pro.ps1: the AV functions were moved before their call (def line 507, call line 530), the duplicate call removed, and the call wrapped in try/catch so AV can never kill the install again. Same ordering bug fixed in Install-Billet-Editor.ps1 (call was inside the transcript catch, so it only ran when the transcript failed - AV never ran at all) and Start-After-Install.ps1 (call line 72, def line 117+).
; Version 1.3.4 (2026-12-10): TRAILING-CR ABORT (Fast's install-006, v1.3.3) - PowerShell finished exit 0 and wrote install-done.txt, DetailPrint showed "exit code 0", yet NSIS showed the "installer stopped" box and Aborted. ROOT CAUSE: the .ps1 writes the marker WITH a trailing CRLF ("0\r\n") and NSIS FileRead strips the \n but LEAVES the \r, so $BilletExitCode was "0\r" - it PRINTS as "0" but "0\r" != "0", so the non-zero branch fired. Same \r also poisoned the PID ("27132\r" to taskkill/OpenProcess) and the log path ("install-006.log\r" to Notepad). FIX: every FileRead of a marker file now goes through TrimCRLF (strips trailing \r and \n); pollAfter logs the code in brackets plus its length so a hidden character is visible next time. Post-PS file checks (tray files, VerifyInstall) now ASK Abort / Retry / Ignore instead of silently Aborting a successful install.
; Version 1.3.3 (2026-12-10): POLL-LOOP FALL-THROUGH (v1.3.2 aborted on the FIRST 500 ms poll - the loop never looped, so gateway / Remote Control / app-bridge sections never ran) + REMOTE NOT-INSTALLED PATH + TRAY UPGRADE TAKEOVER + TRAY TITLE "Billet MCP Suite".
; Version 1.3.2 (2026-12-10): SLOW SPACE-FOLDER MOVE + NSIS PREMATURE STOP + TRAY TEST CONNECTION.
;   Fast's real v1.3.1 install-004.log ends at the Repair-BridgeSpaceFolder WARN and Setup
;   popped "The Billet installer stopped (exit code )" while PowerShell was STILL RUNNING
;   in the background moving files. (1) The move was slow: Move-Item on a whole venv
;   tree through \\?\ falls back to a file-by-file copy in PS 5.1 with no progress in
;   the log. Now an instant same-volume rename is tried first, else per-item .NET
;   moves with a progress line per item, and a plain "this can take a few minutes"
;   line. (2) NSIS trusted the mere existence of install-done.txt. Now a done marker
;   is only believed when it reads back as a real code AND the recorded PowerShell
;   PID is actually dead (OpenProcess check). Marker files are written WITH a
;   trailing CRLF (FileRead reads until a newline; no-newline files could read back
;   as empty). The 30-minute timeout path used to leave the exit code unset, so its
;   box said "(exit code )" blank - it now says "timeout" in plain words, and the
;   exit code can never be blank anywhere. (3) Tray Test Connection button did
;   nothing: its handler referenced status-form LOCAL variables that do not survive
;   into the .NET click event. Handlers now use $script:statusControls, and Test
;   Connection does a real MCP initialize POST with a 5-second timeout.
; Version 1.3.1 (2026-12-10): SILENT START + ANTIVIRUS DETECTION + NEVER-STUCK RULE + STANDALONE REMOTE.
;   TOP RULE (Fast, voice call): never get stuck, die, or do anything weird - always be able to continue,
;   just work. Every step: timeout, log the real reason, continue. Every service that dies: watchdog +
;   restart attempt + clear tray status + log, never a silent exit. Saved as a standing rule in the docs.
;   SILENT MODE: Setup.exe /S now also starts Remote Control + server (same ON defaults as interactive),
;   unless /NoStart is passed. Explicit flags: /S /StartRemote /StartServer. Logs to finish-start.log.
;   ANTIVIRUS: cannot be fixed in code - the tray now DETECTS it plainly (pythonw.exe / venv Python
;   quarantined, Defender detection, virus note in the error log) and shows the reason + tray-server.log
;   + whitelist steps in the tray status, never a silent death.
;   STANDALONE REMOTE: Billet MCP Suite Remote Control is now its own top-level component group - install
;   ONLY Remote Control, no Billet MCP Gateway needed. It generates its own fixed token once and
;   works direct on port 8002 (Tailscale + token). With the gateway installed it shares the MCP token
;   and the gateway remote_* tools work as before (together mode).
; Version 1.3.0 (2026-12-10): RENAMED INSTALLER + FINISH START BOXES (Fast: rename to Billet MCP Suite Setup, add a tick box to start Remote Control, and a tick box to start the server, both ON by default) - installer is now Billet MCP Suite Setup v1.3.0 (OutFile Billet-MCP-Suite-Setup.exe). Billet MCP Suite stays the Studio bridge on port 8000 inside; this installer ships Billet MCP Gateway (gateway 8001) + Remote Control (8002). Finish page has two tick boxes, both CHECKED by default: Start Billet MCP Suite Remote Control after install, and Start the server after install (gateway 8001 + Billet MCP Suite bridge 8000 if installed). Unticking either leaves it off. Helper Start-After-Install.ps1 does the starts, generates the gateway token first if missing, never fails the install, never hangs.
; Version 1.2.9 (2026-12-10): BILLET MCP PRO REMOTE CONTROL (Fast: "that's supposed to be called Billet MCP Suite, not Billet MCP Suite" + live screen) - new tickable component Billet MCP Suite Remote Control (port 8002, Tailscale only, same fixed token as the gateway). Click agent + live screen (near-live stills, 1-5 fps, not true video). Off by default - installing it does NOT start it. Naming: Billet MCP Suite stays the Studio bridge on port 8000; Billet MCP Suite is the gateway (8001) + Remote Control (8002).
; Version 1.2.8 (2026-12-10): BLANK-EXIT-CODE + TRAILING-SPACE ROOT - see Install-Billet-MCP-Pro.ps1 v1.2.8 header. NSIS pollDone now retries an empty install-done.txt read (was "exit code ." when read mid-write).
; Version 1.2.7 (2026-12-10): CANCEL-STAYS-ENABLED + BRIDGE TIMEOUT (Fast: "fix that too" - Cancel was greyed out while Setup was stuck on bridge setup). PowerShell now runs ASYNC (Exec) with NSIS polling install-done.txt every 500 ms, Cancel re-enabled (IDCANCEL) on every poll, WriteCancelMarker kills the PowerShell tree by install-pid.txt (taskkill /F /T), bridge npx setup has a 10-minute absolute / 5-minute no-progress timeout in the .ps1. NSIS poll timeout 30 minutes asks Retry / Cancel. Source only - makensis NOT run.
; Version 1.2.6 (2026-12-10): SILENT MODE (Fast: "build that and you can use it to test and control things after that?") - Setup.exe /S runs with no pages and no pop-ups; NSIS passes -NonInteractive -Silent to the .ps1, so failed steps log + auto-continue and never hang. Opt-in only. Run-Billet-Silent-Install.ps1 (shipped in the installer) runs Setup.exe /S and writes silent-result.json (exit code + log path + skipped steps) for Muse. All failure MessageBoxes + the log Notepad are suppressed in silent mode.
; Version 1.2.6 (2026-12-10): DEFERRED-CHECK RULE (Fast: "i don't like that davinci has to be open to install") - NO host app needs to be open at install time, for ANY Billet software. Studio closed = connection check deferred to first tray start (marker bridge-check-deferred.txt), never a pop-up, never a failure. Components page: all section groups expanded by default (/e) so every sub-component is visible without clicking the folder.
; Version 1.2.5 (2026-12-10): TOPMOST-FOREGROUND FIX - error pop-ups opened BEHIND the Setup window, so Fast never saw them. WScript Popup now uses vbSystemModal (4096) + vbMsgBoxSetForeground (65536), WinForms fallback uses a TopMost owner form, every NSIS MessageBox is MB_TOPMOST|MB_SETFOREGROUND, and the log Notepad is brought to front on failure. (Same v1.2.5 build as the partial-bridge-folder repair; version number unchanged.)
; Version 1.2.5 (2026-12-10): PARTIAL-BRIDGE-FOLDER REPAIR - v1.2.4 install-002.log: npx setup refused 'non-managed directory' because the bridge folder was a partial leftover (token found, server.py + venv missing). Installer now backs up the token, tries setup with DAVINCI_RESOLVE_MCP_INSTALL_ROOT set to the existing folder, and if setup still refuses, renames the partial folder to davinci-resolve-mcp.old-<timestamp> (never deletes it), runs setup into a clean folder, and restores the backed-up token. Tray warning now says WHY the tray died and points at tray-server.log.
; Version 1.2.4 (2026-12-10): ASK-ON-FAILURE + DOWNLOAD LINKS - a failed step now stops and asks (Retry / Continue / Abort) in a visible pop-up instead of exit 1 killing the whole install; bridge setup output is captured to bridge-setup.log (npx output never reached the PS 5.1 transcript); bridge detection also checks port 8000 + token file; missing items get their official download link in the prompt, the log and manual-downloads.txt; PowerShell 5.1 check with the Microsoft WMF link.
; Version 1.2.3 (2026-12-09): TRAY-SUMMARY FIX - unticking the optional Tray component made the summary FAIL and threw "Install finished with failures". Tray is only checked when requested now.
; Version 1.2.2 (2026-12-09): TRANSCRIPT LOCK FIX - deps module no longer Out-Files to the transcript-locked log.
; Version 1.2.1 (2026-12-09): PS 5.1 PARSER FIX + UNINSTALL BUTTON + LOG ON FAILURE.
;   Root cause of v1.2.0 exit 1: Install-Billet-MCP-Pro.ps1 was UTF-8 WITHOUT BOM
;   and contained em dashes (U+2014). Windows PowerShell 5.1 reads such a
;   file as Windows-1252, where the em-dash bytes become a curly quote
;   that the 5.1 tokenizer treats as a string delimiter - parse error at
;   line 189, before any code ran, so no BOOTSTRAP marker. ALL .ps1/.nsi
;   files are now ASCII-only (verified: CP1252-simulated parse 0 errors).
;   nsExec retry added, and the log line no longer claims "could not be
;   launched" on a plain exit 1. Uninstall button on the first screen,
;   log auto-opens in Notepad ONLY on failure.
; Version 1.2.1 (2026-12-09): FL STUDIO + PREMIERE PRO ARE REAL.
;   FL Studio and Premiere Pro are REAL components (gateway v0.5.0):
;   FL Studio installs the BilletMCPGateway device script into
;   Settings\Hardware\BilletMCPGateway and the Piano Roll script into
;   Settings\Piano roll scripts\, and tries winget for loopMIDI
;   (the free virtual MIDI port, official package
;   TobiasErichsen.loopMIDI); Premiere Pro installs the Billet
;   Premiere CEP panel into %APPDATA%\Adobe\CEP\extensions and sets
;   PlayerDebugMode for CSXS.9 through CSXS.13. Both are built and
;   mock-tested on Linux and need a live Windows test with the app
;   open before they are claimed working - see their setup docs.
;   Gateway is now v0.5.0 (real FL + Premiere dispatch, no more
;   WebSocket 9098 for Premiere - the panel talks over files).
; Version 1.1.2 (2026-12-09): NO-LOG FIX + NO PLANNED APPS.
;   Installer failed exit code 1 with NO log in v1.1.1. NSIS now writes a
;   pre-launch log itself and passes its path to PS (-LogPath); PS writes
;   a bootstrap marker before transcript and never nulls the log path.
;   64-bit PowerShell via Sysnative (32-bit NSIS $SYSDIR = SysWOW64).
;   'More apps (planned)' sections REMOVED - standing rule: no planned
;   crap on the menu. Only what is built and tested is listed.
;   After Effects + Photoshop are REAL components in this version (gateway
;   v0.4.2, real COM dispatch): each installs its bridge files and runs
;   its Install script, which finds the app generally and prints the ONE
;   step to do inside the app. A failed app install warns visibly with
;   its log path and never claims it worked.
;   Pro Tools + Ableton Live are REAL components too (gateway v0.4.2):
;   Pro Tools installs the PTSL bridge + grpcio and reports the Avid
;   signup/certificate step; Ableton installs the Remote Script into
;   the User Library Remote Scripts folder. Both are built and
;   mock-tested on Linux and need a live Windows test with the app open
;   before they are claimed working - see their setup docs.
;   LUNA is a REAL component too (gateway v0.5.0): Billet LUNA Bridge
;   Add On + Node bridge server (127.0.0.1:8790), built and
;   MockEngine-tested (13/13). The UA LUNA Builder SDK is already on
;   the tower - detected, never downloaded again - and the Add On is
;   installed into %ProgramData%\Universal Audio\LUNA\Add Ons. Render
;   to completion needs a live Windows test with LUNA open.
; Version 1.1.1 (2026-12-09): SMART DEPENDENCY DOWNLOADS (see editor 1.0.2).
; Version 1.1.0 (2026-12-09): RENAME - old bridge name -> Billet MCP Suite.
;   No 'Resolve' anywhere user-facing (wizard, tray, shortcuts, Add/Remove).
;   Install / uninstall menu from v1.0.4 unchanged. Ports 8000/8001, token
;   file and bridge folder unchanged (see README).
;   The Components page is now a real menu: tick what to install
;   (Bridge, Fixed token, Tray, Billet MCP Gateway, Blender add-on,
;   ComfyUI, After Effects bridge, Photoshop bridge, shortcuts/startup),
;   each with its size, description, required vs optional - and the
;   uninstaller shows the SAME menu so you can remove one component
;   without removing everything.
;   (v1.1.2: those "More apps (planned)" sections were REMOVED from the
;   menu entirely - standing rule: no planned crap. Only what is built
;   and tested is listed.) Nothing else changed from
;   v1.0.3 (Kill Switch tray menu item, v1.0.2 tray fixes).
;
; A REAL Windows installer (NSIS / Modern UI 2). NOT a .bat file.
; Double-click the compiled Billet-MCP-Suite-Setup.exe on the tower.
;
; What it does:
;   - Wizard: Welcome, License, Components (options), Folder, Install, Finish
;   - Installs the Billet installer + tray app files
;   - Runs Install-Billet-MCP-Pro.ps1 (pulls Python 3.12 / Node LTS only if
;     missing, runs the bridge setup only if missing, creates the
;     fixed token, installs the tray app)
;   - Desktop + Start Menu + Startup shortcuts (per the options picked)
;   - Add/Remove Programs entry + a real uninstaller
;
; Branding: Billet Audio Works. LOOK A - GUNMETAL ORANGE, approved by
; Fast on 2026-12-09. Dark almost-black, brushed gunmetal, burnt orange
; glow, gold accents. Wordmark is text only - Fast has not sent a logo
; file yet. The welcome bitmap is a 3D-style render in the Look A palette.
;
; Build: makensis Billet-MCP-Pro-Setup.nsi   (from this folder)
; Output: Billet-MCP-Suite-Setup.exe (same folder)
; ============================================================

!include "MUI2.nsh"
!include "LogicLib.nsh"
!include "Sections.nsh"
!include "nsDialogs.nsh"
!include "FileFunc.nsh"
!insertmacro GetOptions

; ---------------- Branding: Billet Audio Works ----------------
Name "Billet MCP Suite"
BrandingText "Billet Audio Works"
OutFile "Billet-MCP-Suite-Setup.exe"
InstallDir "$LOCALAPPDATA\Billet Audio Works\Billet Pro"
RequestExecutionLevel user
; (Shell context is set to current-user in .onInit / un.onInit.)

VIProductVersion "1.3.15.0"
VIAddVersionKey "CompanyName" "Billet Audio Works"
VIAddVersionKey "ProductName" "Billet MCP Suite"
VIAddVersionKey "ProductVersion" "1.3.15"
VIAddVersionKey "FileVersion" "1.3.15"
VIAddVersionKey "FileDescription" "Billet MCP Suite Setup - Billet Audio Works"
VIAddVersionKey "LegalCopyright" "Billet Audio Works"

; Look A - Gunmetal Orange (approved 2026-12-09): near-black #0E0E12,
; burnt orange #FF6B1A, gold #E8A33D, cyan #2DD4E6 as secondary accent.
; MUI_TEXTCOLOR (v1.3.5): the text on every MUI page was BLACK on the
; near-black background (MUI_BGCOLOR was set, the text colour was not)
; - welcome / finish / header text was unreadable. EDEDEF fixes it;
; MUI uses it for welcome, finish and header text, and ColorMUIPage
; below colours the labels MUI leaves black.
; v1.3.8 REVERT (Fast 2026-12-10: "i dont like that black background on
; the text on the installer... change it bACK"): the three dark MUI colour
; defines are REMOVED, so installer pages are back to the NSIS default
; light pages with black text, as before v1.3.5. Branded bitmaps + orange
; 3D B icon + orange headings stay. The tray / editor skins are NOT
; affected - this is the installer only.
; Icon: APPROVED 2026-12-10 - Fast's new orange 3D B (chrome B, glowing
; orange ring / inner glow, dark gunmetal tile) converted from his
; thumbnail (branding\billet.ico, 7 sizes 16-256). This REPLACES the
; knob-B dial icon as the installer / tray icon; the knob-B is KEPT as
; branding\billet-knob.ico, not deleted. Do not restore the old flat
; gold-B icon Fast rejected.
!define MUI_ICON "branding\billet.ico"
!define MUI_UNINSTALLICON "branding\billet.ico"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_BITMAP "branding\header.bmp"
!define MUI_WELCOMEFINISHPAGE_BITMAP "branding\welcome.bmp"
!define MUI_ABORTWARNING
; MUI2 defines .onUserAbort itself (Interface.nsh) and calls
; MUI_CUSTOMFUNCTION_ABORT after the confirmation dialog. A custom
; Function .onUserAbort here would collide with MUI's at compile time
; ("Function named .onUserAbort already exists"), so the cancel marker
; lives in WriteCancelMarker, called by MUI after the user confirms.
!define MUI_CUSTOMFUNCTION_ABORT "WriteCancelMarker"

!define MUI_WELCOMEPAGE_TITLE "Billet MCP Suite Setup v1.3.15"
!define MUI_WELCOMEPAGE_TEXT "Welcome to setup by Billet Audio Works.$\r$\n$\r$\nThis is Billet MCP Suite Setup. It installs the Billet MCP Suite bridge (Studio, port 8000) on your tower, so Muse can work in Studio over your private Tailscale network, plus the Billet MCP Gateway (port 8001) and Billet MCP Suite Remote Control (port 8002) when you tick them. It pulls Python and Node.js only if they are missing, skips the bridge setup if it is already done, and puts a tray app in your system tray so the server runs in the background with no black console window.$\r$\n$\r$\nAfter the Components page, a Bridge Port page lets you pick the port the Billet MCP Suite bridge listens on - default 8000, change it only if 8000 is taken on your machine (never 8001 gateway, 8002 Remote Control, 8188 ComfyUI or 9877 Blender). You can change the port later in the tray: right-click the tray icon > Change Bridge Port. The token does not change when the port changes.$\r$\n$\r$\nOn the next page, CHOOSE WHAT TO INSTALL: tick only what you want - Bridge, Fixed token, Tray, Billet MCP Gateway (Studio + Blender + ComfyUI + all the app bridges on port 8001), Billet MCP Suite Remote Control (click + live screen on port 8002, off by default - turn it on from the tray when you want Muse testing), Blender add-on, ComfyUI, After Effects bridge, Photoshop bridge, OBS Studio, Spotify, Pro Tools bridge, Ableton Live bridge, FL Studio bridge, Premiere Pro bridge, and the shortcuts. Unticked parts are simply not installed, and the uninstaller later shows the same menu so you can remove one part without removing everything. After Effects, Photoshop, OBS Studio, Spotify, Pro Tools, Ableton Live, FL Studio and Premiere Pro are REAL components: ticking one installs its bridge files and tells you the one step to do inside the app. Only what is built is listed on the Components page - all eight still need a live Windows test with the app open before they are claimed working. If an app is not installed on your machine, that is only a warning, never a failed install: the install continues, a failed app-bridge install asks Retry / Continue / Abort (Abort only if you choose it), and the app's official download link is written to logs\manual-downloads.txt and shown in the log.$\r$\n$\r$\nYou need Studio 18.5 or newer already installed. This installer does not download Studio, and it never touches your projects. FFmpeg and the Studio bridge (davinci-resolve-mcp 5.14.48) come INSIDE this installer. It downloads whatever else is missing on your machine - Python, Node.js, Blender, ComfyUI, OBS and the runtimes - from their official sources, only if they are missing. Already installed = skipped."
!define MUI_FINISHPAGE_TEXT "Billet Audio Works has finished installing Billet MCP Suite Setup v1.3.15 (Billet MCP Suite bridge + Billet MCP Gateway / Remote Control, as ticked).$\r$\n$\r$\nOpen Studio with your project loaded, then look for the tray icon in the system tray (bottom-right, by the clock). Right-click it for Start / Stop / Token. Send the token to Muse ONCE - after that, Muse connects automatically.$\r$\n$\r$\nIf you installed After Effects: open it and turn ON Edit > Preferences > Scripting & Expressions > Allow Scripts to Write Files and Access Network (one time). If you installed Photoshop: just open it - for Generative Fill only, load billet_photoshop_uxp.psjs in the UXP Developer Tool. If you installed OBS Studio: open OBS > Tools > WebSocket Server Settings, turn the server on (port 4455) and set a password - the gateway reads it from OBS's own config file, nothing else to set (see mcp\bridges\obs\OBS_SETUP.md). If you installed Spotify: open the Spotify desktop app, then run mcp\bridges\spotify\spotify_auth.py once and log in (Premium needed for playback). If you installed Pro Tools: do the free Avid signup once at developer.avid.com/scripting, install the certificate, and generate the stubs with mcp\\bridges\\protools\\generate_ptsl_stubs.py (full steps in mcp\\bridges\\protools\\PTSL_SETUP.md), then open Pro Tools as administrator (Start Menu: Launch Pro Tools as admin - Pro Tools needs admin for PTSL, WinError 740 otherwise). If you installed Ableton Live: open Live > Preferences > Link, Tempo & MIDI > Control Surface > pick BilletMCPGateway, then restart Live.$\r$\n$\r$\nIf no tray icon appears, run this Setup.exe again - it is safe to re-run - and check the install log in $LOCALAPPDATA\Billet Audio Works\Billet Pro\logs\ (open install-latest.txt there - it names the newest numbered install-NNN.log). Do NOT run any .bat file as the installer.$\r$\n$\r$\nOn the finish page below, both start boxes are CHECKED by default: Start Billet MCP Suite Remote Control after install, and Start the server after install (gateway on port 8001, plus the Billet MCP Suite bridge (default port 8000, or the port you chose on the Bridge Port page) if installed). Untick the Remote Control box if you do not want it started yet. For the server, untick BOTH the Components-page 'Start the server now' box AND the finish-page 'Start the server' box if you do not want it started yet - either one starts it, and the Components box is ticked by default. You can start both later from the tray / Start Menu. Silent install (Setup.exe /S): both start by default too - pass /NoStart to skip both, or /StartRemote / /StartServer to start only one. See finish-start.log for what was started.\r\n\r\nTo change what is installed later, run this Setup.exe again, or use Settings > Apps > Billet MCP Suite Setup > Uninstall and pick the parts on the menu."

; FINISH PAGE START BOXES (v1.3.0, Fast: tick box to start Remote Control + tick box to start the server, both ON by default).
; MUI finish page has exactly two checkboxes: RUN and SHOWREADME. RUN = Remote Control, SHOWREADME = server.
; Default is CHECKED for both: do NOT define MUI_FINISHPAGE_RUN_NOTCHECKED / MUI_FINISHPAGE_SHOWREADME_NOTCHECKED
; (MUI sets BM_SETCHECK 1 unless those are defined - verified in MUI2 Finish.nsh). Unticking leaves it off.
; Each function calls Start-After-Install.ps1, which never throws / never hangs and logs to finish-start.log.
; In silent mode (/S) the finish page never shows, so the finish functions never run - StartAfterInstallSilent runs instead (same defaults: start both, unless /NoStart).
!define MUI_FINISHPAGE_RUN
!define MUI_FINISHPAGE_RUN_TEXT "Start Billet MCP Suite Remote Control after install"
!define MUI_FINISHPAGE_RUN_FUNCTION "StartRemoteControlAfterInstall"
!define MUI_FINISHPAGE_SHOWREADME
!define MUI_FINISHPAGE_SHOWREADME_TEXT "Start the server after install (Billet MCP Gateway on port 8001, and Billet MCP Suite bridge (default port 8000, or the port you chose) if installed)"
!define MUI_FINISHPAGE_SHOWREADME_FUNCTION "StartServerAfterInstall"

; Numbered install logs (2026-12-09): each run writes
; $INSTDIR\logs\install-NNN.log, never overwriting the last run.
; $LatestLogPath is set by GetLatestLogPath from logs\install-latest.txt.
; v1.1.2 NO-LOG FIX: NSIS writes a pre-launch log ITSELF before launching
; PowerShell, and passes its exact path to the .ps1 as -LogPath. Even if
; PowerShell never starts, or dies before transcript setup, a log file
; EXISTS with the command line and the exit code. Fallback: %TEMP%.
Var LatestLogPath
Var StartBtnInstall
Var StartBtnUninstall
Var StartBtnCleanup
Var BilletPollMod
Var PreLaunchLogPath
Var PreLaunchLogName
; v1.3.2: named vars for the installer exit code and PowerShell PID.
; The old code kept the exit code in $R1 (a scratch register) and read
; the PID with a single FileRead. $R1 can come back blank (see pollDone
; below) and a single FileRead on a no-newline file can return empty,
; so both are now named vars, read with retries, and validated before
; they are ever shown or acted on.
Var BilletExitCode
Var BilletInstallPid
Var BilletPidAlivePolls  ; v1.3.8: polls spent waiting on the PID-alive gate after the done marker arrived
Var BilletPidGateGaveUp  ; v1.3.8 NOTIFY-ON-STOP: 1 if Setup continued after the PID gate gave up (stall - user must be told)
Var BilletSkippedList  ; v1.3.8 NOTIFY-ON-STOP: skipped-steps list read from logs\skipped-steps.txt
Var BilletSkippedLine  ; v1.3.8 NOTIFY-ON-STOP: one line read from skipped-steps.txt
; v1.3.5 BRIDGE PORT: the configured bridge port (default 8000), the
; Bridge Port page text box handle, and the reason a /BridgePort=
; value was rejected (shown in the install log, never an abort).
Var BilletBridgePort
Var BridgePortTextBox
Var BilletBridgePortInvalid
; v1.3.5 LOOK: the tray skin picked on the Look page (Skin1..Skin4,
; default Skin1 Gunmetal Orange), the four radio handles, and the
; reason a /Skin= value was rejected (logged, never an abort).
Var BilletTraySkin
Var BilletTraySkinInvalid
Var SkinRadio1
Var SkinRadio2
Var SkinRadio3
Var SkinRadio4
; v1.3.5 MISSING-APP RULE: the app whose bridge just failed (name +
; official download link + plain-words detail) and the choice the user
; made at the Retry / Continue / Abort prompt (Retry / Ignore / Abort).
Var AppLinkName
Var AppLinkUrl
Var AppFailureDetail
Var AppFailureChoice

; WritePreLaunchLog: pick the next numbered log name, create the logs
; folder, write install-latest.txt AND the log file header, all from NSIS.
; Called BEFORE nsExec launches PowerShell, so a log exists no matter what.
Function WritePreLaunchLog
  ClearErrors
  CreateDirectory "$INSTDIR\logs"
  ${IfNot} ${FileExists} "$INSTDIR\logs"
    CreateDirectory "$TEMP\Billet-MCP-Pro-logs"
    StrCpy $PreLaunchLogPath "$TEMP\Billet-MCP-Pro-logs"
  ${Else}
    StrCpy $PreLaunchLogPath "$INSTDIR\logs"
  ${EndIf}
  StrCpy $R8 1
  preLaunchLoop:
    IntFmt $R9 "%03u" $R8
    StrCpy $PreLaunchLogName "install-$R9.log"
    ${If} ${FileExists} "$PreLaunchLogPath\$PreLaunchLogName"
      IntOp $R8 $R8 + 1
      ${If} $R8 < 1000
        Goto preLaunchLoop
      ${EndIf}
    ${EndIf}
  StrCpy $PreLaunchLogPath "$PreLaunchLogPath\$PreLaunchLogName"
  FileOpen $0 "$PreLaunchLogPath" w
  ${IfNot} ${Errors}
    FileWrite $0 "Billet MCP Suite Setup v1.3.15 - NSIS pre-launch log (built ${__DATE__} ${__TIME__})$\r$\n"
    FileWrite $0 "Install folder: $INSTDIR$\r$\n"
    FileWrite $0 "Log file: $PreLaunchLogPath$\r$\n"
    FileWrite $0 "If PowerShell never starts, or dies before its own log setup, THIS file is the record. It is written by Setup.exe itself, before PowerShell is launched.$\r$\n"
    FileClose $0
  ${EndIf}
  ; Pointer file, written by NSIS (not PS), so GetLatestLogPath and the
  ; error box always point at a file that EXISTS.
  ClearErrors
  FileOpen $0 "$INSTDIR\logs\install-latest.txt" w
  ${IfNot} ${Errors}
    FileWrite $0 "$PreLaunchLogName"
    FileClose $0
  ${EndIf}
  ClearErrors
  FileOpen $0 "$TEMP\Billet-MCP-Pro-logs\install-latest.txt" w
  ${IfNot} ${Errors}
    FileWrite $0 "$PreLaunchLogName"
    FileClose $0
  ${EndIf}
FunctionEnd

; AppendPreLaunchLog: add one line to the NSIS pre-launch log (exit code).
Function AppendPreLaunchLog
  Exch $R0
  Push $R1
  ClearErrors
  FileOpen $R1 "$PreLaunchLogPath" a
  ${IfNot} ${Errors}
    FileSeek $R1 0 END  ; v1.3.12: mode "a" opens at offset 0 in NSIS - without this every line overwrote the start of the log
    FileWrite $R1 "$R0$\r$\n"
    FileClose $R1
  ${EndIf}
  Pop $R1
  Pop $R0
FunctionEnd

; ShowSkippedStepsBox (v1.3.8 NOTIFY-ON-STOP, Fast hard rule 2026-12-10):
; if something stops, Fast must be told - NEVER stop/hang silently. The
; .ps1 writes logs\skipped-steps.txt (one skipped step per line) inside
; Write-InstallDone, on EVERY exit path. If that file exists after a
; successful (exit 0) install, the INSTALLER ITSELF shows the list in a
; topmost pop-up before the finish page - a hidden PowerShell window must
; never mean a silent failure. Silent mode (/S): no pop-up, DetailPrint
; only - the user chose silent. Uses $R0/$R1 only, and TrimCRLF would
; clobber $R1, so the line is trimmed with a local copy, not TrimCRLF.
; $BilletSkippedList is also DetailPrinted, so the list is in the log too.
Function ShowSkippedStepsBox
  IfFileExists "$INSTDIR\logs\skipped-steps.txt" 0 skippedDone
  StrCpy $BilletSkippedList ""
  StrCpy $R0 0
  FileOpen $R1 "$INSTDIR\logs\skipped-steps.txt" r
  ${If} ${Errors}
    Goto skippedDone
  ${EndIf}
  skippedRead:
    FileRead $R1 $BilletSkippedLine
    ${If} ${Errors}
      Goto skippedReadDone
    ${EndIf}
    IntOp $R0 $R0 + 1
    ${If} $R0 > 15
      StrCpy $BilletSkippedList "$BilletSkippedList... (more steps in the log)$\r$\n"
      Goto skippedReadDone
    ${EndIf}
    StrCpy $BilletSkippedList "$BilletSkippedList$BilletSkippedLine$\r$\n"
    Goto skippedRead
  skippedReadDone:
  FileClose $R1
  DetailPrint "Some install steps were skipped - showing the list to you now (never silent):"
  DetailPrint "$BilletSkippedList"
  ${If} ${Silent}
    Goto skippedDone
  ${EndIf}
  MessageBox MB_ICONEXCLAMATION|MB_OK|MB_TOPMOST|MB_SETFOREGROUND "The install finished, but some steps were skipped:$\r$\n$\r$\n$BilletSkippedList$\r$\nWhat to do: read the install log at $LatestLogPath - it names the real error and the official download link for each skipped step. Or run this Setup.exe again - it is safe to re-run, and the skipped steps will be tried again." /SD IDOK 
  skippedDone:
FunctionEnd

; WriteAppDownloadLink (v1.3.5 MISSING-APP RULE): append $AppLinkName +
; $AppLinkUrl to $INSTDIR\logs\manual-downloads.txt (same file the
; PowerShell installer writes to - one list, not two). Header is written
; once, when the file does not exist yet. Never fails the install.
Function WriteAppDownloadLink
  ClearErrors
  CreateDirectory "$INSTDIR\logs"
  IfFileExists "$INSTDIR\logs\manual-downloads.txt" appLinkExists 0
    FileOpen $0 "$INSTDIR\logs\manual-downloads.txt" w
    ${IfNot} ${Errors}
      FileWrite $0 "Billet Audio Works - manual downloads$\r$\n"
      FileWrite $0 "======================================$\r$\n"
      FileWrite $0 "Download each item from its OFFICIAL link below, install it, then run this installer again.$\r$\n"
      FileClose $0
    ${EndIf}
  appLinkExists:
  ClearErrors
  FileOpen $0 "$INSTDIR\logs\manual-downloads.txt" a
  ${IfNot} ${Errors}
    FileWrite $0 "$\r$\n$AppLinkName$\r$\n"
    FileWrite $0 "  Get it here: $AppLinkUrl$\r$\n"
    FileClose $0
  ${EndIf}
  DetailPrint "Official download link for $AppLinkName: $AppLinkUrl (also in $INSTDIR\logs\manual-downloads.txt)."
FunctionEnd

; AskAppBridgeFailure (v1.3.5 MISSING-APP RULE, Fast: ask, do not just
; exit 1): a failed app-bridge install stops, shows the real reason +
; the official download link, writes the link to manual-downloads.txt,
; and asks. Retry = run this app's bridge install again (the section
; jumps back to its retry label). Continue (Ignore) = keep installing
; without this app. Abort = stop the whole install now - the ONLY path
; that aborts. Silent runs never ask: they log + continue (Ignore).
; Sets $AppFailureChoice to Retry / Ignore / Abort. Callers must set
; $AppLinkName, $AppLinkUrl and $AppFailureDetail first.
Function AskAppBridgeFailure
  Call WriteAppDownloadLink
  DetailPrint "WARNING: $AppLinkName bridge NOT fully installed - $AppFailureDetail"
  DetailPrint "WARNING: $AppLinkName is optional - a missing app never fails the whole install. Download it here: $AppLinkUrl"
  ${If} ${Silent}
    DetailPrint "Silent mode: continuing without $AppLinkName (no pop-up shown)."
    StrCpy $AppFailureChoice "Ignore"
    Return
  ${EndIf}
  MessageBox MB_ICONEXCLAMATION|MB_ABORTRETRYIGNORE|MB_TOPMOST|MB_SETFOREGROUND "$AppLinkName bridge NOT fully installed.$\r$\n$\r$\n$AppFailureDetail$\r$\n$\r$\nDownload it here (official link): $AppLinkUrl$\r$\nThis link is also in $INSTDIR\logs\manual-downloads.txt.$\r$\n$\r$\nRetry = run this app's bridge install again. Continue (Ignore) = keep installing without this app. Abort = stop the whole install now." /SD IDIGNORE IDABORT appFailAbort IDRETRY appFailRetry
  StrCpy $AppFailureChoice "Ignore"
  Return
  appFailAbort:
    StrCpy $AppFailureChoice "Abort"
    Return
  appFailRetry:
    StrCpy $AppFailureChoice "Retry"
    Return
FunctionEnd

; GetLatestLogPath: set $LatestLogPath to the exact numbered log for
; THIS run, read from logs\install-latest.txt (written by the .ps1 at
; the start of its run). Fallback: TEMP logs, then the logs folder.
; TrimCRLF (v1.3.4): NSIS FileRead strips the \n but LEAVES the \r of a
; CRLF line ending in the string it returns. The .ps1 writes its marker
; files (install-done.txt, install-pid.txt, install-latest.txt) WITH a
; trailing CRLF ("0\r\n"), so FileRead returned "0\r" - which PRINTS as
; "0" but does NOT equal "0". That is exactly what killed install-006:
; PS finished exit 0, DetailPrint showed "exit code 0", then the
; ${If} $BilletExitCode != "0" test was TRUE ("0\r" != "0"), so NSIS
; showed the "installer stopped" box and Aborted a successful install.
; The same \r also poisoned the PID ("27132\r" to taskkill/OpenProcess)
; and the log path ("install-006.log\r" to Notepad). Every FileRead of
; a marker file now goes through this trim. Takes the value on the
; stack, strips trailing \r and \n, pushes the clean value back.
; Uses $R0/$R1 only - callers must not rely on those across the call.
Function TrimCRLF
  Exch $R0
  trimCRLFLoop:
    StrCpy $R1 $R0 1 -1
    ${If} $R1 == "$\r"
    ${OrIf} $R1 == "$\n"
      StrCpy $R0 $R0 -1
      Goto trimCRLFLoop
    ${EndIf}
  Push $R0
FunctionEnd

Function GetLatestLogPath
  FileOpen $0 "$INSTDIR\logs\install-latest.txt" r
  ${If} ${Errors}
    FileOpen $0 "$TEMP\Billet-MCP-Pro-logs\install-latest.txt" r
    ${If} ${Errors}
      StrCpy $LatestLogPath "$INSTDIR\logs\install-latest.txt"
    ${Else}
      FileRead $0 $1
      FileClose $0
      Push $1
      Call TrimCRLF
      Pop $1
      StrCpy $LatestLogPath "$TEMP\Billet-MCP-Pro-logs\$1"
    ${EndIf}
  ${Else}
    FileRead $0 $1
    FileClose $0
    Push $1
    Call TrimCRLF
    Pop $1
    StrCpy $LatestLogPath "$INSTDIR\logs\$1"
  ${EndIf}
FunctionEnd


; CANCEL-STAYS-ENABLED (v1.2.7 Pro / v1.0.12 Editor, 2026-12-10, Fast:
; "fix that too" - Cancel was GREYED OUT while Setup was stuck on bridge
; setup, so he could not stop it). ROOT CAUSE: RunBridgeSetup /
; RunEditorSetup ran PowerShell with nsExec::ExecToLog, which BLOCKS the
; NSIS UI thread until PowerShell exits, and NSIS disables the Cancel
; button on the InstFiles page while a section is running. So a hung
; npx setup meant a hung Setup with no way out except Task Manager.
; FIX, two layers:
;   1. PowerShell is now launched ASYNC with the built-in Exec command
;      (returns at once, no wait), and NSIS POLLS for the done marker
;      the .ps1 writes when it exits (install-done.txt, exit code,
;      no newline). Sleep 500 ms between polls pumps the message queue,
;      so the Cancel button stays clickable. EnableInstallCancel
;      re-enables it (IDCANCEL = 2) on every poll, because NSIS
;      re-disables it while a section runs.
;   2. If the user clicks Cancel and confirms (MUI_ABORTWARNING),
;      MUI calls WriteCancelMarker, which now KILLS the PowerShell
;      child process tree (taskkill /F /T on the PID the .ps1 wrote to
;      install-pid.txt at start) and writes install-cancel.txt, so no
;      orphaned npx / node / python keeps running after Setup quits.
;      The .ps1 also polls for install-cancel.txt during bridge setup
;      and stops itself. Cancel exits cleanly: marker + log line
;      "cancelled by you", NO exit-1 error box, NO log Notepad.
;   3. NSIS poll timeout: if the .ps1 has not written its done marker
;      after 30 minutes, NSIS kills it and asks Retry / Cancel in a
;      topmost pop-up. The bridge step itself has its own shorter
;      timeout in the .ps1 (10 minutes absolute, 5 minutes with no
;      output progress), so a hung npx is caught there first.
; SILENT MODE: no pages and no Cancel button exist in /S runs; the
; poll loop still runs (done marker + 30-minute timeout), the
; EnableInstallCancel call is skipped. NOT live-tested on Windows yet:
; this is source only, makensis deliberately NOT run (that would build
; an EXE), so the async + poll + cancel path needs a tower run before
; anyone claims Cancel works live.
Function EnableInstallCancel
  GetDlgItem $0 $HWNDPARENT 2
  ${If} $0 != 0
    System::Call 'user32::EnableWindow(i $0, i 1)'
  ${EndIf}
FunctionEnd
; IsPidAlive (v1.3.2): true (pushes "1") when the PID in $BilletInstallPid
; is still a running process, "0" when it is dead or the PID is unreadable.
; Uses kernel32 OpenProcess (PROCESS_QUERY_LIMITED_INFORMATION, 0x1000) -
; no external program, no waiting. The poll loop uses it so a done marker
; is only believed when the PowerShell that wrote it has actually exited:
; in install-004 the Setup window popped "stopped (exit code )" while
; PowerShell was STILL RUNNING in the background moving files, because
; NSIS trusted the mere existence of install-done.txt.
Function IsPidAlive
  ; Pushes "1" when the PID in $BilletInstallPid is still a running
  ; process, "0" when it is dead or the PID is unreadable. Caller does:
  ;   Call IsPidAlive
  ;   Pop $0
  StrCpy $R5 "0"
  ${If} $BilletInstallPid != ""
    System::Call 'kernel32::OpenProcess(i 0x1000, i 0, i $BilletInstallPid) i .r5'
    ${If} $R5 != 0
      System::Call 'kernel32::CloseHandle(i $R5)'
      StrCpy $R5 "1"
    ${Else}
      StrCpy $R5 "0"
    ${EndIf}
  ${EndIf}
  Push $R5
FunctionEnd
; ReadInstallPid (v1.3.2): read install-pid.txt into $BilletInstallPid,
; retrying 5 times 200 ms apart. The old single FileRead could return
; empty (no-newline file, or the file being written at that instant),
; and then KillInstallerPowerShell skipped the taskkill entirely, which
; is how PowerShell kept running in the background after Setup said it
; stopped. The .ps1 now writes the PID WITH a trailing CRLF, and this
; retry loop covers the last of the race.
Function ReadInstallPid
  StrCpy $BilletInstallPid ""
  StrCpy $R7 0
  readPidRetry:
    ClearErrors
    FileOpen $0 "$INSTDIR\logs\install-pid.txt" r
    ${IfNot} ${Errors}
      FileRead $0 $BilletInstallPid
      FileClose $0
      Push $BilletInstallPid
      Call TrimCRLF
      Pop $BilletInstallPid
    ${EndIf}
    ${If} $BilletInstallPid == ""
      IntOp $R7 $R7 + 1
      ${If} $R7 < 5
        Sleep 200
        Goto readPidRetry
      ${EndIf}
    ${EndIf}
FunctionEnd
Function KillInstallerPowerShell
  ; Kill the PowerShell installer child (and its npx / node / python
  ; children) by the PID it wrote to install-pid.txt at start. Used
  ; by WriteCancelMarker (user clicked Cancel) and by the poll timeout.
  ; If there is no PID file, there is nothing to kill - do not fail.
  ; v1.3.2: PID is read with retries (ReadInstallPid). If it still
  ; cannot be read, say so plainly in the log instead of silently
  ; skipping the kill - the old single FileRead could return empty
  ; and leave PowerShell running in the background.
  IfFileExists "$INSTDIR\logs\install-pid.txt" killPidFound 0
  Return
  killPidFound:
  Call ReadInstallPid
  ${If} $BilletInstallPid != ""
    ; v1.3.8: taskkill via nsExec (hidden) - ExecWait flashed a console window.
    nsExec::ExecToLog '"$WINDIR\System32\taskkill.exe" /F /T /PID $BilletInstallPid'
    Pop $0  ; nsExec pushes taskkill's exit code - discarded, the PID check below is the real gate.
    Push "Cancel: stopped the installer process tree (PowerShell PID $BilletInstallPid, with its npx / node children)."
    Call AppendPreLaunchLog
    Sleep 500
    Call IsPidAlive
    Pop $0
    ${If} $0 == "1"
      Push "WARNING: PowerShell PID $BilletInstallPid is STILL running after taskkill - close it in Task Manager (powershell.exe running Install-Billet-MCP-Pro.ps1) before running Setup again."
      Call AppendPreLaunchLog
    ${EndIf}
  ${Else}
    Push "WARNING: could not read install-pid.txt, so the installer PowerShell tree could not be killed - if PowerShell is still running in the background, close it in Task Manager (powershell.exe running Install-Billet-MCP-Pro.ps1)."
    Call AppendPreLaunchLog
  ${EndIf}
  ClearErrors
  FileOpen $0 "$INSTDIR\logs\install-cancel.txt" w
  ${IfNot} ${Errors}
    FileWrite $0 "Install cancelled by you (Cancel clicked in Setup). The installer process was stopped. The numbered install log for this run is named in install-latest.txt in the same folder.$\r$\n"
    FileClose $0
  ${EndIf}
FunctionEnd

Function WriteCancelMarker
  ; CANCEL (v1.2.7 Pro / v1.0.12 Editor): stop the PowerShell child
  ; process tree FIRST, so no orphaned npx / node / python keeps
  ; running after Setup quits. Then write the marker as before.
  Call KillInstallerPowerShell
  ; The user clicked Cancel and confirmed it in the abort warning.
  ; Write a marker file so support can tell a user cancel apart from
  ; a .ps1 failure (which shows an exit-code error box instead). The
  ; numbered log for the cancelled run is named in install-latest.txt
  ; in the same folder.
  ClearErrors
  FileOpen $0 "$INSTDIR\logs\install-cancelled.txt" w
  ${IfNot} ${Errors}
    FileWrite $0 "Install cancelled by user (Cancel clicked in Setup). The numbered install log for this run is named in install-latest.txt in the same folder.$\r$\n"
    FileClose $0
  ${EndIf}
FunctionEnd

; ---------------- Pages ----------------

; UnthemeControl (v1.3.6 live-test fix, 2026-12-10, Fast: "cant see the text"
; on the Look page - the skin radio rows were solid black bars): Windows
; visual styles (UxTheme) draw radio / check / push buttons and IGNORE
; SetCtlColors text colour - the themed text stays BLACK. SetCtlColors
; had already painted the control background near-black (0E0E12), so the
; result was black text on a black bar. The labels on the same page were
; fine because STATIC labels honour WM_CTLCOLORSTATIC. Turning the theme
; OFF for a button control makes Windows draw it unthemed, so SetCtlColors
; light-on-dark applies. Call with the control HWND on the stack
; (Push $hwnd / Call UnthemeControl) BEFORE SetCtlColors on that control.
; A control that was never themed (labels, edit boxes, tree) does not
; need this - only BUTTON-class controls (radios, checkboxes, push buttons).
Function UnthemeControl
  Exch $R0
  System::Call 'UxTheme::SetWindowTheme(i $R0, w "", w "")'
  Pop $R0
FunctionEnd

; StartPage (v1.2.1): first screen, with an UNINSTALL button next to
; Install. Install goes to the normal wizard; Uninstall runs the
; uninstaller (same component menu, only installed parts pre-ticked)
; without going to Settings > Apps. If nothing is installed yet, it
; says so and stays on this page.
Function StartPage
  nsDialogs::Create 1018
  Pop $0
  ${If} $0 == error
    Push "SETUP STOPPED (NSIS line 655, StartPage) - see the lines above in this log."
    Call AppendPreLaunchLog
    Abort
  ${EndIf}
  ; v1.3.8: dialog background back to NSIS default (light) - no dark SetCtlColors.
  ${NSD_CreateLabel} 0 0 100% 24u "Billet MCP Suite Setup v1.3.15 - Billet Audio Works$\r$\nInstall Billet MCP Suite, or uninstall it if it is already on this machine."
  Pop $0
  SetCtlColors $0 "FF6B1A" ""
  ${NSD_CreateButton} 0 40u 31% 14u "Install Billet MCP Suite"
  Pop $StartBtnInstall
  ; v1.3.8: buttons back to themed Windows buttons (no UnthemeControl /
  ; SetCtlColors) - on the default light dialog they render normally.
  ${NSD_OnClick} $StartBtnInstall OnClickStartInstall
  ${NSD_CreateButton} 34% 40u 31% 14u "Uninstall Billet MCP Suite"
  Pop $StartBtnUninstall
  ; v1.3.8: buttons back to themed Windows buttons (see above).
  ${NSD_OnClick} $StartBtnUninstall OnClickStartUninstall
  ${NSD_CreateButton} 68% 40u 31% 14u "Clean Up..."
  Pop $StartBtnCleanup
  ${NSD_OnClick} $StartBtnCleanup OnClickStartCleanup
  ${NSD_CreateLabel} 0 90u 100% 24u "Clean Up finds and removes leftovers from earlier or failed Billet MCP Suite installs (it shows the list first), or removes Billet MCP Suite completely. Your other Billet apps are not touched."
  Pop $0
  ${NSD_CreateLabel} 0 62u 100% 24u "Install continues with Welcome, License, Components and Folder. Uninstall uses the same component menu - only installed parts are pre-ticked."
  Pop $0
  nsDialogs::Show
FunctionEnd
Function OnClickStartInstall
  SendMessage $HWNDPARENT 0x408 1 0
FunctionEnd
Function OnClickStartCleanup
  ; v1.3.12: Clean Up built into the installer. Runs from $PLUGINSDIR so it works
  ; even when nothing is installed (failed install leftovers) - stays on this page after.
  InitPluginsDir
  SetOutPath "$PLUGINSDIR"
  File "Billet-Cleanup.ps1"
  File "/oname=billet.ico" "branding\billet.ico"
  ExecWait '"$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" -STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$PLUGINSDIR\Billet-Cleanup.ps1"'
FunctionEnd
Function OnClickStartUninstall
  IfFileExists "$INSTDIR\uninstall.exe" uninstallFound 0
  IfFileExists "$LOCALAPPDATA\Billet Audio Works\Billet Pro\uninstall.exe" uninstallFoundLocal 0
  MessageBox MB_ICONINFORMATION|MB_OK|MB_TOPMOST|MB_SETFOREGROUND "Billet MCP Suite is not installed yet (no uninstall.exe found in $INSTDIR). Nothing to uninstall - use Install to install it." /SD IDOK
  Return
  uninstallFoundLocal:
    ExecWait '"$LOCALAPPDATA\Billet Audio Works\Billet Pro\uninstall.exe"'
    Quit
  uninstallFound:
    ExecWait '"$INSTDIR\uninstall.exe"'
    Quit
FunctionEnd
; OpenInstallLog (v1.2.1): open the install log in Notepad, ONLY on
; failure. Never called on a successful install.
Function OpenInstallLog
  Call GetLatestLogPath
  IfFileExists "$LatestLogPath" logFound 0
  IfFileExists "$PreLaunchLogPath" preFound 0
  Return
  preFound:
    Exec '"$WINDIR\notepad.exe" "$PreLaunchLogPath"'
    Call BringNotepadToFront
    Return
  logFound:
    Exec '"$WINDIR\notepad.exe" "$LatestLogPath"'
    Call BringNotepadToFront
FunctionEnd
; BringNotepadToFront (v1.2.5 Pro / v1.0.10 Editor, 2026-12-10, Fast):
; the log Notepad opened BEHIND other windows, same as the pop-ups.
; Find the Notepad window, restore it, put it topmost, then set it
; foreground. Topmost is dropped again at once (HWND_NOTOPMOST) so
; it stays in front for this moment but does not pin itself forever.
Function BringNotepadToFront
  Sleep 700
  System::Call 'user32::FindWindowA(t "Notepad", i 0) i .r0'
  ${If} $0 != 0
    System::Call 'user32::ShowWindow(i $0, i 9)'
    System::Call 'user32::SetWindowPos(i $0, i -1, i 0, i 0, i 0, i 0, i 0x0043)'
    System::Call 'user32::SetForegroundWindow(i $0)'
    System::Call 'user32::SetWindowPos(i $0, i -2, i 0, i 0, i 0, i 0, i 0x0043)'
  ${EndIf}
FunctionEnd

Function .onInstFailed
  ; SILENT MODE (v1.2.6): never open Notepad on failure - a silent run
  ; has no user at the screen to read it; the log path is in the
  ; pre-launch log and in silent-result.json.
  ${IfNot} ${Silent}
    Call OpenInstallLog
  ${EndIf}
FunctionEnd


Page custom StartPage
!insertmacro MUI_PAGE_WELCOME
!define MUI_PAGE_CUSTOMFUNCTION_SHOW ColorMUIPage
!insertmacro MUI_PAGE_LICENSE "BilletAudioWorks-License.txt"
!define MUI_PAGE_CUSTOMFUNCTION_SHOW ColorMUIPage
!insertmacro MUI_PAGE_COMPONENTS
!define MUI_PAGE_CUSTOMFUNCTION_SHOW ColorMUIPage
!insertmacro MUI_PAGE_DIRECTORY
Page custom BridgePortPage BridgePortPageLeave
Page custom SkinPage SkinPageLeave
!define MUI_PAGE_CUSTOMFUNCTION_SHOW ColorMUIPage
!insertmacro MUI_PAGE_INSTFILES
; v1.3.6 live-test fix (2026-12-10): ColorMUIPage was NOT hooked for the
; finish page, so its two start checkboxes (1200/1201, BUTTON-class,
; same themed-black-text bug as the Look radios) were never recoloured.
!define MUI_PAGE_CUSTOMFUNCTION_SHOW ColorMUIPage
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_COMPONENTS
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_UNPAGE_FINISH

!insertmacro MUI_LANGUAGE "English"

; ---------------- Installer sections ----------------

Section "Billet MCP Suite (required)" SecBridge
  SectionIn RO
  AddSize 256
  SetOutPath "$INSTDIR"
  ; Payload: the Billet installer, the tray app, helpers, docs, branding.
  File "Install-Billet-MCP-Pro.ps1"
  File "Billet-Dependencies.ps1"
  File "Billet-MCP-Pro-Tray.ps1"
  File "Billet-Cleanup.ps1"
  File "Start-Billet-MCP-Pro-Tray.bat"
  File "Start-Billet-MCP-Pro-Tray.vbs"
  File "Start-Billet-MCP-Pro.bat"
  File "Stop-Billet-MCP-Pro.ps1"
  File "Run-Billet-Silent-Install.ps1"
  File "Start-After-Install.ps1"
  File "Billet-Antivirus-Exclusions.ps1"
  File "Billet-Remove-Exclusions.ps1"
  File "Billet-Test-Silent-Install.py"
  File "Run-Billet-Silent-Install.ps1"
  File "Billet-Test-Silent-Install.py"
  File "BilletAudioWorks-License.txt"
  File "README-Billet-MCP-Pro-Installer.md"
  File "DEPENDENCIES.md"
  ; v1.3.14: FFmpeg and the pinned Resolve bridge ship inside the installer (see header).
  SetOutPath "$INSTDIR\bundled"
  File "bundled\ffmpeg-release-essentials.zip"
  File "bundled\FFMPEG-LICENSE.txt"
  File "bundled\davinci-resolve-mcp-5.14.48.tgz"
  File "bundled\DAVINCI-RESOLVE-MCP-LICENSE.txt"
  SetOutPath "$INSTDIR"
  ; v1.3.14 rename: remove the old "Billet MCP Pro" shortcuts so only the Billet MCP Suite ones remain.
  Delete "$DESKTOP\Billet MCP Pro Tray.lnk"
  Delete "$SMSTARTUP\Billet MCP Pro Tray.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Billet MCP Pro Remote Control.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Billet MCP Pro\*.lnk"
  RMDir "$SMPROGRAMS\Billet Audio Works\Billet MCP Pro"
  SetOutPath "$INSTDIR\branding"
  File "branding\welcome.bmp"
  File "branding\header.bmp"
  File "branding\hero.jpg"
  File "branding\hero-banner.jpg"
  File "branding\billet.ico"
  File "branding\billet-knob.ico"
  ; billet.ico here is the APPROVED 3D knob icon (orange ring, 3D gold B),
  ; not the old flat gold-B icon.

  ; Run the Billet installer (see Function RunBridgeSetup below - it must
  ; live after all sections, because it reads the other sections' flags).
  ; RunBridgeSetup ABORTS the whole install (with a visible error) if the
  ; PowerShell installer fails - it no longer continues silently to Finish.
  Call RunBridgeSetup

  ; The tray files must exist in $INSTDIR before anything else proceeds.
  ; v1.3.4 ASK-DON'T-ABORT: a missing file no longer Aborts a successful
  ; install outright. Interactive runs ask: Abort = stop now, Retry =
  ; check for the file again, Ignore = continue anyway (shortcuts for
  ; the missing file are skipped, and the choice is logged). Silent
  ; runs keep the old behaviour (log + Abort) - nobody is there to ask.
  IfFileExists "$INSTDIR\Billet-MCP-Pro-Tray.ps1" trayPs1Ok 0
  trayPs1Missing:
    Call GetLatestLogPath
    ${IfNot} ${Silent}
      MessageBox MB_ICONSTOP|MB_ABORTRETRYIGNORE|MB_TOPMOST|MB_SETFOREGROUND "Install failed: the tray app file is missing from $INSTDIR.$\r$\n$\r$\nAbort = stop the install now. Retry = check for the file again. Ignore = continue anyway (the tray shortcuts will be skipped).$\r$\n$\r$\nCheck the install log at $LatestLogPath and run Billet-MCP-Suite-Setup.exe again." /SD IDIGNORE IDABORT trayPs1Abort IDRETRY trayPs1Missing
      ; Fall-through = Ignore (this makensis build only takes TWO return
      ; checks on MessageBox, so Ignore is the fall-through path):
      ; continue with a logged warning.
      DetailPrint "WARNING: continuing without Billet-MCP-Pro-Tray.ps1 in $INSTDIR (you chose Ignore) - tray shortcuts will be skipped."
      Push "WARNING: tray app file missing from $INSTDIR, continuing because you chose Ignore."
      Call AppendPreLaunchLog
      Goto trayPs1Ok
      trayPs1Abort:
        Push "SETUP STOPPED (NSIS line 842, trayPs1Abort) - see the lines above in this log."
        Call AppendPreLaunchLog
        Abort
    ${Else}
      DetailPrint "Silent mode: tray app file is missing from $INSTDIR - no pop-up shown, see $LatestLogPath."
      Push "SETUP STOPPED (NSIS line 845, trayPs1Abort) - see the lines above in this log."
      Call AppendPreLaunchLog
      Abort
    ${EndIf}
  trayPs1Ok:
  IfFileExists "$INSTDIR\Start-Billet-MCP-Pro-Tray.vbs" trayVbsOk 0
  trayVbsMissing:
    Call GetLatestLogPath
    ${IfNot} ${Silent}
      MessageBox MB_ICONSTOP|MB_ABORTRETRYIGNORE|MB_TOPMOST|MB_SETFOREGROUND "Install failed: the tray launcher (.vbs) is missing from $INSTDIR.$\r$\n$\r$\nAbort = stop the install now. Retry = check for the file again. Ignore = continue anyway (the tray shortcuts will be skipped).$\r$\n$\r$\nCheck the install log at $LatestLogPath and run Billet-MCP-Suite-Setup.exe again." /SD IDIGNORE IDABORT trayVbsAbort IDRETRY trayVbsMissing
      ; Fall-through = Ignore (see trayPs1Missing note): continue logged.
      DetailPrint "WARNING: continuing without Start-Billet-MCP-Pro-Tray.vbs in $INSTDIR (you chose Ignore) - tray shortcuts will be skipped."
      Push "WARNING: tray launcher (.vbs) missing from $INSTDIR, continuing because you chose Ignore."
      Call AppendPreLaunchLog
      Goto trayVbsOk
      trayVbsAbort:
        Push "SETUP STOPPED (NSIS line 859, trayVbsAbort) - see the lines above in this log."
        Call AppendPreLaunchLog
        Abort
    ${Else}
      DetailPrint "Silent mode: tray launcher (.vbs) is missing from $INSTDIR - no pop-up shown, see $LatestLogPath."
      Push "SETUP STOPPED (NSIS line 862, trayVbsAbort) - see the lines above in this log."
      Call AppendPreLaunchLog
      Abort
    ${EndIf}
  trayVbsOk:

  ; POST-INSTALL VERIFY (2026-12-09): before Finish, check the files
  ; are really there, the fixed token file exists (when that option is
  ; on), and - if Start Now was ticked - that the server answers on
  ; port 8000. A failure shows the exact numbered log path and what
  ; failed; it never says success when it is not. The tray process
  ; itself is verified by the .ps1 step 10 (it waits 5 s after launch).
  Call VerifyInstall

  ; SILENT MODE (v1.3.1): the finish page never shows in /S runs, so
  ; the finish-page start boxes never run. Start Remote Control +
  ; server here instead, same defaults as interactive (ON), unless
  ; /NoStart was passed. Logs to finish-start.log, never hangs.
  ; v1.3.12: the silent start moved to .onInstSuccess. Called here (inside the first section)
  ; it ran BEFORE the Gateway and Remote Control sections copied their files, so it raced
  ; the copy and could check / start the OLD Remote Control (seen live on the tower).

  ; Add/Remove Programs entry (Settings > Apps).
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ResolveMCPBridge" "DisplayName" "Billet MCP Suite Setup"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ResolveMCPBridge" "Publisher" "Billet Audio Works"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ResolveMCPBridge" "DisplayVersion" "1.3.15"
  ; DisplayIcon: the approved orange 3D B icon (v1.3.5).
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ResolveMCPBridge" "DisplayIcon" "$INSTDIR\branding\billet.ico"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ResolveMCPBridge" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ResolveMCPBridge" "UninstallString" '"$INSTDIR\uninstall.exe"'
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ResolveMCPBridge" "QuietUninstallString" '"$INSTDIR\uninstall.exe" /S'
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ResolveMCPBridge" "NoModify" "1"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ResolveMCPBridge" "NoRepair" "1"
  WriteRegStr HKCU "Software\Billet Audio Works\Billet Pro" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "Software\Billet Audio Works\Billet Pro" "Version" "1.3.15"
  ; v1.3.5 BRIDGE PORT: save the chosen port (registry + bridge-port.txt)
  ; so the tray, the gateway and the starter all read the same port.
  ; A rejected /BridgePort= value is logged here, never an abort.
  ${If} $BilletBridgePortInvalid != ""
    DetailPrint "WARNING: $BilletBridgePortInvalid Keeping the default 8000."
  ${EndIf}
  Call SaveBridgePort
  DetailPrint "Bridge port: $BilletBridgePort (default 8000 - Muse connects on http://127.0.0.1:$BilletBridgePort/mcp; change it on the installer Bridge Port page or in the tray status window)."
  ; v1.3.5 LOOK: save the tray skin (registry + tray-skin.txt) so the
  ; tray starts in the picked skin. A rejected /Skin= value is logged
  ; here, never an abort.
  ${If} $BilletTraySkinInvalid != ""
    DetailPrint "WARNING: $BilletTraySkinInvalid Keeping $BilletTraySkin."
  ${EndIf}
  Call SaveTraySkin
  DetailPrint "Tray skin: $BilletTraySkin (change it in the tray: right-click the tray icon > Look (skin))."
  WriteRegStr HKCU "Software\Billet Audio Works\Billet MCP Gateway" "Version" "1.3.15"
  WriteRegStr HKCU "Software\Billet Audio Works\Billet MCP Gateway" "InstallDir" "$INSTDIR"

  WriteUninstaller "$INSTDIR\uninstall.exe"
SectionEnd

; SMART DEPENDENCIES (2026-12-09, Fast): this section installs
; nothing by itself - it is the menu entry that says the installer
; downloads what is missing. The real work is in
; Billet-Dependencies.ps1, called by Install-Billet-MCP-Pro.ps1: Python
; 3.12 (python.org), Node 26 LTS (nodejs.org), FFmpeg (winget
; gyan.dev), VC++ Redist + .NET 8 Desktop Runtime (Microsoft),
; Blender (winget, only if the Blender add-on is ticked), ComfyUI
; (detect + comfy.org/download, only if ComfyUI is ticked), OBS
; (winget, only if OBS is ticked). Already-there-and-good is skipped,
; never reinstalled. One retry, signature/size check, progress in the
; numbered log; offline mode writes manual-downloads.txt and keeps
; going. Studio / LUNA / Pro Tools / Adobe are NEVER auto-downloaded.
Section "Required dependencies - auto-downloaded if missing" SecDeps
  SectionIn RO
  AddSize 0
  DetailPrint "Smart dependencies: this installer downloads what is missing on YOUR machine from the official source only - Python 3.12, Node 26 LTS, FFmpeg, VC++ Redist, .NET 8 Desktop Runtime, Blender (if ticked), ComfyUI (if ticked), OBS (if ticked). Already installed and new enough = skipped, never reinstalled. No internet? It keeps going with what is there and writes manual-downloads.txt in the logs folder with the official links."
  DetailPrint "Never auto-downloaded (account / licence): Studio, LUNA, Pro Tools, Adobe apps. The installer detects them and tells you where to get them."
SectionEnd

Section "Fixed token - Muse connects automatically (recommended)" SecFixedToken
  AddSize 1
  ; No files of its own: this option only controls the -NoFixedToken
  ; switch passed to Install-Billet-MCP-Pro.ps1 above. When it is on (the
  ; default), the installer generates ONE strong token on first install,
  ; saves it on this machine only, and the server reuses it every start.
  ; Fast sends it to Muse once, then Muse connects automatically.
  DetailPrint "Fixed token: on (Muse connects automatically after the one-time send)."
SectionEnd

Section "System Tray App (no black console window)" SecTray
  AddSize 64
  ; The tray files live in $INSTDIR (installed by SecBridge above).
  ; Shortcuts below launch powershell.exe DIRECTLY with -WindowStyle
  ; Hidden and -File $INSTDIR\Billet-MCP-Pro-Tray.ps1 (v1.0.3) - no .bat,
  ; so no console window ever appears in Alt-Tab. They do NOT depend
  ; on the PowerShell installer copying anything into
  ; %LOCALAPPDATA%\davinci-resolve-mcp. That copy was the v1.0.0 bug: if
  ; the .ps1 threw before section 8b, the shortcut target did not exist
  ; and Windows said "can't locate the file".
  DetailPrint "System tray app: installed."
SectionEnd

Section "Desktop Shortcut - Billet MCP Suite Tray" SecDesktop
  AddSize 1
  ${If} ${SectionIsSelected} ${SecTray}
    ; Only create the shortcut if its target actually exists.
    IfFileExists "$INSTDIR\Billet-MCP-Pro-Tray.ps1" 0 +3
      CreateShortcut "$DESKTOP\Billet MCP Suite Tray.lnk" "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" '-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $\"$INSTDIR\Billet-MCP-Pro-Tray.ps1$\"' "$INSTDIR\branding\billet.ico" 0
      Goto desktopDone
    DetailPrint "WARNING: tray app file missing from $INSTDIR - Desktop shortcut NOT created (a broken shortcut is worse than none)."
    desktopDone:
    ; Clean up the broken v1.0.0 "Billet Pro Installer" shortcut if it is
    ; there. There is no Installer shortcut any more: the ONLY installer
    ; entry point is Billet-MCP-Suite-Setup.exe.
    ; Legacy cleanup (pre-rename, v1.1.0): also delete the old "Resolve MCP"
    ; shortcuts from installs before the rename, so no stale shortcut is left.
    Delete "$DESKTOP\Billet Pro Installer.lnk"
    Delete "$DESKTOP\Resolve MCP Installer.lnk"
    Delete "$DESKTOP\Resolve MCP Tray.lnk"
  ${EndIf}
SectionEnd

Section "Start Menu Shortcut - Billet MCP Suite Tray" SecStartMenu
  AddSize 1
  ${If} ${SectionIsSelected} ${SecTray}
    CreateDirectory "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite"
    IfFileExists "$INSTDIR\Billet-MCP-Pro-Tray.ps1" 0 +3
      CreateShortcut "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite\Billet MCP Suite Tray.lnk" "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" '-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $\"$INSTDIR\Billet-MCP-Pro-Tray.ps1$\"' "$INSTDIR\branding\billet.ico" 0
      Goto startMenuDone
    DetailPrint "WARNING: tray app file missing from $INSTDIR - Start Menu tray shortcut NOT created."
    startMenuDone:
    Delete "$SMPROGRAMS\Billet Audio Works\Billet Pro\Billet Pro Installer.lnk"
    Delete "$SMPROGRAMS\Billet Pro Tray.lnk"
    CreateShortcut "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite\Uninstall Billet MCP Suite.lnk" "$INSTDIR\uninstall.exe"
    IfFileExists "$INSTDIR\Billet-Cleanup.ps1" 0 +2
      CreateShortcut "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite\Clean Up Billet MCP Suite.lnk" "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" '-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $\"$INSTDIR\Billet-Cleanup.ps1$\"' "$INSTDIR\branding\billet.ico" 0
    ; ANTIVIRUS EXCLUSIONS (v1.3.5, Fast: tell users + do it automatically + open folders so they can copy-paste):
    ; a Start Menu window with both folder paths, Open folder / Copy path buttons, and an automatic-add button.
    IfFileExists "$INSTDIR\Billet-Antivirus-Exclusions.ps1" 0 +3
      CreateShortcut "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite\Antivirus Exclusions - Open Folders.lnk" "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" '-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $\"$INSTDIR\Billet-Antivirus-Exclusions.ps1$\"' "$INSTDIR\branding\billet.ico" 0
      Goto avShortcutsDone
    DetailPrint "WARNING: Billet-Antivirus-Exclusions.ps1 missing from $INSTDIR - Antivirus Exclusions shortcut NOT created (the tray menu item still works)."
    avShortcutsDone:
    CreateShortcut "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite\Open Billet Audio Works Folder.lnk" "$WINDIR\explorer.exe" "$LOCALAPPDATA\Billet Audio Works"
    CreateShortcut "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite\Open Bridge Folder.lnk" "$WINDIR\explorer.exe" "$LOCALAPPDATA\davinci-resolve-mcp"
  ${EndIf}
SectionEnd

Section "Start Tray App with Windows" SecStartup
  AddSize 1
  ${If} ${SectionIsSelected} ${SecTray}
    IfFileExists "$INSTDIR\Billet-MCP-Pro-Tray.ps1" 0 +3
      CreateShortcut "$SMSTARTUP\Billet MCP Suite Tray.lnk" "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" '-STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $\"$INSTDIR\Billet-MCP-Pro-Tray.ps1$\"' "$INSTDIR\branding\billet.ico" 0
      Goto startupDone
    DetailPrint "WARNING: tray app file missing from $INSTDIR - Startup shortcut NOT created."
    startupDone:
  ${EndIf}
SectionEnd

Section "Start the server now after install" SecStartNow
  AddSize 1
  ; No files of its own: this option only controls the -NoStart switch
  ; passed to Install-Billet-MCP-Pro.ps1 above, which launches the tray
  ; app (and the hidden server) at the end of the install.
  DetailPrint "The tray app will start the server now."
SectionEnd


; ---------------- Billet Overlay (v1.3.9, tray lookup fixed v1.3.10) ----------------
; Floating 3D tachometer (Fast 2026-12-10): a tiny draggable window
; showing GPU / CPU / RAM + what background work is running. The gauge
; face is the real Billet Dial part render from the 3D Library (falls
; back to the shipped Billet Knob render). Started from the tray menu
; ("Floating tachometer (show)") or the Start Menu shortcut. Needs
; Python 3.10+ with tkinter on the machine (python.org); if it is
; missing the launcher says so plainly with the download link.
Section "Billet Overlay - floating 3D tachometer" SecOverlay
  AddSize 120
  SetOutPath "$INSTDIR\overlay"
  File "overlay\billet_overlay.py"
  File "overlay\Start-Billet-Overlay.ps1"
  File "overlay\README.md"
  File "overlay\INSTRUCTIONS.md"
  SetOutPath "$INSTDIR\overlay\textures"
  File "overlay\textures\knob-1.png"
  File "overlay\textures\skin1-panel.png"
  ; v1.3.10: the Start Menu folder is created here, not only in
  ; SecStartMenu - CreateShortcut fails silently if the folder does
  ; not exist, so an unticked Start Menu section used to lose this
  ; shortcut with no warning.
  CreateDirectory "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite"
  CreateShortcut "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite\Billet Overlay (floating tachometer).lnk" "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $\"$INSTDIR\overlay\Start-Billet-Overlay.ps1$\"' "$INSTDIR\branding\billet.ico" 0
  DetailPrint "Billet Overlay v1.0.0 installed: a small draggable floating tachometer (GPU / CPU / RAM + background activity). Start it from the tray menu (Floating tachometer) or the Start Menu. The gauge face is the real Billet Dial part from the 3D Library - on this machine it is found at run time; otherwise the shipped Billet Knob face is used."
  Call VerifyOverlay  ; v1.3.14: check the overlay files after they are copied
SectionEnd


; ---------------- Billet MCP Gateway (2026-12-09) ----------------
; Billet MCP Gateway (port 8001) + Blender add-on + ComfyUI + OBS
; Studio + Spotify are real, installable components now. OBS and
; Spotify are built and mock-tested (mcp\bridges\obs\test_obs_client.py,
; mcp\bridges\spotify\test_spotify_client.py) but NOT live-tested on
; Windows yet - nothing here is claimed working until it is tested live
; on Windows with the app open on the tower. No "planned" apps are
; listed on the menu (standing rule 2026-12-09: no planned crap).
SectionGroup /e "Billet MCP Gateway" SecGrpBilletMCPPro
Section "Billet MCP Gateway - all 13 apps (port 8001)" SecBilletMCPPro
  AddSize 300
  SetOutPath "$INSTDIR\mcp"
  File "mcp\billet_mcp_server.py"
  File "mcp\billet_platform.py"  ; v1.3.12: gateway 0.8.0 imports it at start - without it the gateway crashed (ModuleNotFoundError)
  File "mcp\billet_mcp_config.json"
  File "mcp\tools.json"
  File "mcp\Start-Billet-MCP.ps1"
  File "mcp\README.md"
  File "mcp\FUSION.md"
  File "mcp\INSTRUCTIONS.md"
  File "mcp\ALL_APPS.md"
  File "mcp\adobe_ffmpeg_tools.json"
  File "mcp\daw_obs_spotify_comfy_tools.json"
  File "mcp\fusion_resolve_tools.json"
  File "mcp\Billet-Dependencies.ps1"
  ; v1.3.11: the standalone bridge-venv repair script SHIPS now - it
  ; was referenced by the install script ("run Repair-Billet-Bridge-
  ; Venv.ps1 from the Billet scripts folder") but the NSI never copied
  ; it anywhere, so a user following that instruction found nothing.
  ; It goes to the scripts allowlist dir, where the tower copy
  ; already lives (put there by hand during the port-8000 fix).
  SetOutPath "$LOCALAPPDATA\Billet Audio Works\MCP\scripts"
  File "Repair-Billet-Bridge-Venv.ps1"
  SetOutPath "$INSTDIR\mcp\bridges"
  File /r /x __pycache__ "mcp\bridges\*.*"
  DetailPrint "Billet MCP Gateway v0.8.0 (port 8001, 209 tools, fixed token, Tailscale only): Muse drives Studio (8000) + Blender + ComfyUI + OBS + Spotify + After Effects + Photoshop + Pro Tools + Ableton Live + LUNA + FL Studio + Premiere Pro through one endpoint. New in v0.6.7: app_launch ollama starts the local Ollama server (ollama serve, OLLAMA_MODELS pointed at the already-downloaded models, so it serves qwen3-coder:30b instead of an empty default dir). New in v0.6.6: billet_write_file copies files onto the machine silently through the gateway (Billet folders only, logged, no shell, no visible PowerShell), billet_activity reports what background work is running (the tray icon lights up orange while a job runs), and the Ollama bridge (5 tools) talks to the local Qwen model on the machine. OBS, Spotify, After Effects, Photoshop, Pro Tools, Ableton Live, LUNA, FL Studio and Premiere Pro bridge files ship with this component and are also installed by their own tickable sections below; all nine are built and mock-tested on Linux but need a live Windows test with the app open before they are claimed working. Start the gateway on the tower with mcp\Start-Billet-MCP.ps1 (generates the fixed token once). ComfyUI checkpoint names are CONFIRMED (2026-12-09, from Fast's screenshots: Qwen qwen_image_2512_fp8_e4m3fn.safetensors, ZImageTurbo z_image_turbo_int8_convrot.safetensors, Hunyuan3D v2.1 hunyuan_3d_v2.1.safetensors). OBS password: the gateway reads it from OBS's own config file (no setup needed) - see mcp\bridges\obs\OBS_SETUP.md and Passwords / Connections in the tray."
SectionEnd
Section "Blender MCP add-on (for Blender 4.0+)" SecBlenderAddon
  AddSize 16
  ; BLENDER FUTURE-PROOF (v1.3.5, Fast: "future proof this so users
  ; won't have to do all this"): NO manual steps in Blender any more.
  ; This section copies the add-on + startup safety net + install /
  ; uninstall scripts, then RUNS Install-Billet-Blender-Addon.ps1,
  ; which installs the add-on into EVERY Blender version's user addons
  ; folder, ENABLES it headless and VERIFIES it. The add-on v0.3.0
  ; auto-starts its 127.0.0.1:9877 server on register(), so opening
  ; Blender is enough - no Install from Disk, no enable click, no
  ; Start Server click. A non-zero exit here is a WARNING only (the
  ; log names the real reason, the tray "Fix Blender add-on" button
  ; runs the same script again) - it never aborts the install.
  SetOutPath "$INSTDIR\mcp"
  File "mcp\billet_blender_addon.py"
  File "mcp\billet_mcp_startup.py"
  File "mcp\Install-Billet-Blender-Addon.ps1"
  File "mcp\Uninstall-Billet-Blender-Addon.ps1"
  File "mcp\test_billet_mcp.py"
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
  ${EndIf}
  nsExec::ExecToLog '"$R2" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\mcp\Install-Billet-Blender-Addon.ps1" -NonInteractive'
  Pop $R1
  ${If} $R1 == "0"
    DetailPrint "Blender add-on installed + enabled + verified for every Blender found - open Blender and its 127.0.0.1:9877 server starts itself, no manual steps in Blender. The gateway blender_status should show live_addon true once Blender is open."
  ${Else}
    DetailPrint "WARNING: Blender add-on install script finished with exit code $R1 - see $INSTDIR\logs\blender-addon-install-*.log for the real reason (usual: Blender not installed, or Blender was open and overwrote the saved preferences - close Blender and use the tray 'Fix Blender add-on' button, or run mcp\Install-Billet-Blender-Addon.ps1 again). Blender control is NOT claimed working until blender_status shows live_addon true."
    StrCpy $AppLinkName "Blender"
    StrCpy $AppLinkUrl "https://www.blender.org/download/"
    Call WriteAppDownloadLink
    DetailPrint "Blender is optional - a missing Blender never fails the install. One-time setup: nothing by hand, the tray Fix Blender add-on installs + enables the add-on once Blender is there."
  ${EndIf}
SectionEnd
Section "ComfyUI (connect the gateway to it)" SecComfyUI
  AddSize 1
  ; COMFYUI PORT FIX (v1.2.7, Fast: ComfyUI pops up "port 8000 in use"):
  ; Comfy Desktop defaults to port 8000, which is Billet MCP Suite
  ; (pythonw.exe - CORRECT, never kill it, never move it). This section
  ; copies the fix script and RUNS it (-NonInteractive, so no hidden
  ; prompt): it changes an existing --port 8000 / "port": 8000 in
  ; ComfyUI's config files to 8188, backs each file up first, never
  ; touches port 8000, and refuses while Comfy Desktop is running
  ; (it would overwrite the edit on exit - then the log says to close
  ; Comfy Desktop and re-run the fix). Exit 0 = fixed, 2 = Comfy still
  ; running, 3 = no editable config found - do the 3-click manual fix
  ; (Builds > ComfyUI > Startup arguments > --port 8188). v1.3.5:
  ; exit 0 only proves the config was edited - this section now also
  ; checks whether ComfyUI actually ANSWERS on 8188 (it will not if
  ; Comfy Desktop is not running yet - honest INFO, not a failure).
  ; The PS installer (RunBridgeSetup, first section) cannot run this yet,
  ; because these files are only copied here - it runs the fix itself
  ; only if the files are already on the machine (re-run).
  SetOutPath "$INSTDIR\mcp\bridges\comfyui"
  File "mcp\bridges\comfyui\Fix-ComfyUI-Port-8188.ps1"
  File "mcp\bridges\comfyui\Fix-ComfyUI-Port-8188.bat"
  File "mcp\bridges\comfyui\Billet-Fix-ComfyUI-Port-8188.py"
  File "mcp\bridges\comfyui\README.md"
  WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro" "ComfyUI" 1
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
  ${EndIf}
  nsExec::ExecToLog '"$R2" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\mcp\bridges\comfyui\Fix-ComfyUI-Port-8188.ps1" -NonInteractive'
  Pop $R1
  ${If} $R1 == "0"
    DetailPrint "ComfyUI port fix applied - ComfyUI now uses port 8188, port 8000 stays Billet MCP Suite."
  ${ElseIf} $R1 == "2"
    DetailPrint "ComfyUI port fix skipped - Comfy Desktop is still running. Close Comfy Desktop completely, then double-click Fix-ComfyUI-Port-8188.bat in $INSTDIR\mcp\bridges\comfyui."
  ${Else}
    DetailPrint "ComfyUI port fix could not edit a config file (exit code $R1) - do the 3-click manual fix in Comfy Desktop: Builds > ComfyUI > Startup arguments > --port 8188, 'If port is busy' = Ask what to do. Never click 'Use next available port' and never kill pythonw.exe. Full log in $INSTDIR\logs (ComfyUI-Port-Fix-*.log). The gateway still connects to ComfyUI on 127.0.0.1:8188 once it is set."
    StrCpy $AppLinkName "ComfyUI"
    StrCpy $AppLinkUrl "https://www.comfy.org/"
    Call WriteAppDownloadLink
    DetailPrint "ComfyUI is optional - a missing ComfyUI never fails the install. One-time setup: use port 8188 (fix above), then start Comfy Desktop."
  ${EndIf}
  ; v1.3.5: does ComfyUI actually ANSWER on 8188 now? Exit 0 above
  ; only proves the config was edited. Not running yet = honest INFO.
  nsExec::ExecToLog '"$R2" -NoProfile -Command "if (Test-NetConnection -ComputerName 127.0.0.1 -Port 8188 -WarningAction SilentlyContinue -InformationLevel Quiet) { exit 0 } else { exit 1 }"'
  Pop $R1
  ${If} $R1 == "0"
    DetailPrint "ComfyUI is answering on port 8188 - the gateway can connect to it."
  ${Else}
    DetailPrint "ComfyUI is not answering on 8188 yet - it is not running right now. Start (or restart) Comfy Desktop and it will use port 8188 (config fixed above). The gateway connects on 127.0.0.1:8188 once it is up."
  ${EndIf}
  DetailPrint "ComfyUI: enabled in the Billet MCP Gateway config. ComfyUI itself is already on the tower - the gateway connects to it on 127.0.0.1:8188. Run comfyui_list_models once it is up to confirm the exact checkpoint names (Qwen / ZImageTurbo / TripoSG) - never run with guessed checkpoints."
SectionEnd
Section "LUNA Bridge - session, tracks, transport, stems, bounce (LUNA 3.1.2+ Add On)" SecLUNA
  AddSize 2600
  ; Bridge files for LUNA (3.1.2.4699 on the tower). The Add On panel
  ; (manifest + index.html + logic.js + main.js + vendor SDK bundle) and
  ; the Node bridge server (server/luna-bridge-server.mjs, bundled SDK
  ; in server/vendor-sdk) are copied below. The Install script then
  ; detects the UA LUNA Builder SDK - ALREADY installed on the tower,
  ; never downloaded again - and installs the Add On into LUNA's Add
  ; Ons folder (%ProgramData%\Universal Audio\LUNA\Add Ons). The SDK is
  ; only needed to build/install the Add On; the bridge server runs from
  ; the bundled SDK. LUNA itself is NEVER downloaded.
  SetOutPath "$INSTDIR\mcp\bridges\luna"
  File "mcp\bridges\luna\manifest.json"
  File "mcp\bridges\luna\index.html"
  File "mcp\bridges\luna\logic.js"
  File "mcp\bridges\luna\main.js"
  File "mcp\bridges\luna\luna_tools_spec.json"
  File "mcp\bridges\luna\README-Billet-LUNA-Bridge.md"
  File "mcp\bridges\luna\package.json"
  File "mcp\bridges\luna\Start-Billet-LUNA-Bridge.ps1"
  File "mcp\bridges\luna\Install-Billet-LUNA-Addon.ps1"
  File "mcp\bridges\luna\Build-Billet-LUNA-Addon.ps1"
  File "mcp\bridges\luna\tests\billet-luna.test.js"
  SetOutPath "$INSTDIR\mcp\bridges\luna\vendor"
  File "mcp\bridges\luna\vendor\luna.global.js"
  File "mcp\bridges\luna\vendor\LICENSE-UA-SDK.txt"
  File "mcp\bridges\luna\vendor\NOTICE-UA-SDK.txt"
  SetOutPath "$INSTDIR\mcp\bridges\luna\server"
  File "mcp\bridges\luna\server\luna-bridge-server.mjs"
  SetOutPath "$INSTDIR\mcp\bridges\luna\server\vendor-sdk"
  File "mcp\bridges\luna\server\vendor-sdk\index.js"
  File "mcp\bridges\luna\server\vendor-sdk\index.d.ts"
  WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro" "LUNA" 1
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
  ${EndIf}
  lunaBridgeRetry:
  nsExec::ExecToLog '"$R2" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\mcp\bridges\luna\Install-Billet-LUNA-Addon.ps1" -SourceDir "$INSTDIR\mcp\bridges\luna"'
  Pop $R1
  ${If} $R1 == "0"
    DetailPrint "LUNA Bridge installed (Add On panel + Node bridge server, 13/13 MockEngine tests passed on Linux). THREE STEPS LEFT, on the tower: (1) open LUNA and check Add Ons > Windows > Billet LUNA Bridge is listed; (2) run mcp\bridges\luna\Start-Billet-LUNA-Bridge.ps1 to start the bridge server on 127.0.0.1:8790; (3) luna_status in the gateway should answer with the session name. Render/export to completion is NOT verified yet - run the checklist in mcp\bridges\luna\README-Billet-LUNA-Bridge.md. Nothing is claimed working until luna_status answers on Windows with LUNA open."
  ${Else}
    StrCpy $AppLinkName "LUNA"
    StrCpy $AppLinkUrl "https://www.uaudio.com/luna"
    StrCpy $AppFailureDetail "LUNA Bridge files copied, but the Add On install script did not finish (exit code $R1) - the SDK was not found or the Add On folder could not be written. See the LUNA install log in $LOCALAPPDATA\Billet Audio Works\MCP\logs\ (install-luna-*.log). The bridge server still runs from the bundled SDK once LUNA is open; double-click Billet-LUNA-Bridge.lunaaddon after building it with mcp\bridges\luna\Build-Billet-LUNA-Addon.ps1. The SDK is never downloaded again by this installer - it is already on the tower."
    Call AskAppBridgeFailure
    ${If} $AppFailureChoice == "Abort"
      Push "SETUP STOPPED (NSIS line 1226, lunaBridgeRetry) - see the lines above in this log."
      Call AppendPreLaunchLog
      Abort
    ${ElseIf} $AppFailureChoice == "Retry"
      Goto lunaBridgeRetry
    ${EndIf}
  ${EndIf}
SectionEnd
Section "OBS Studio (record / stream, obs-websocket)" SecOBS
  AddSize 40
  ; Bridge files for OBS. OBS itself is downloaded by the installer
  ; (winget OBSProject.OBSStudio, official source) only if it is
  ; missing - see -NeedOBS in RunBridgeSetup below.
  SetOutPath "$INSTDIR\mcp\bridges\obs"
  File "mcp\bridges\obs\obs_client.py"
  File "mcp\bridges\obs\OBS_SETUP.md"
  File "mcp\bridges\obs\test_obs_client.py"
  WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro" "OBS" 1
  DetailPrint "OBS Studio: bridge files installed to $INSTDIR\mcp\bridges\obs (stdlib-only obs-websocket v5 client, mock-tested on Linux). ONE STEP LEFT, in OBS on the tower: Tools > WebSocket Server Settings > enable the server, port 4455, set a password. The gateway reads that password from OBS's own config file - nothing else to set (see mcp\bridges\obs\OBS_SETUP.md, or Passwords / Connections in the tray). Nothing is claimed working until OBS is open and obs_status answers on Windows. OBS is optional - a missing OBS never fails the install; official download: https://obsproject.com/download (also in $INSTDIR\logs\manual-downloads.txt when OBS is not found)."
SectionEnd
Section "Spotify (search / playback / playlists, Web API)" SecSpotify
  AddSize 50
  ; Bridge files for Spotify. The Spotify desktop app is downloaded
  ; by the installer (winget SpotifyAB.SpotifyMusic, official source)
  ; only if it is missing - see -NeedSpotify in RunBridgeSetup below.
  SetOutPath "$INSTDIR\mcp\bridges\spotify"
  File "mcp\bridges\spotify\spotify_client.py"
  File "mcp\bridges\spotify\spotify_auth.py"
  File "mcp\bridges\spotify\spotify_oauth_setup.md"
  File "mcp\bridges\spotify\test_spotify_client.py"
  WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro" "Spotify" 1
  DetailPrint "Spotify: bridge files installed to $INSTDIR\mcp\bridges\spotify (Web API client with automatic token refresh, mock-tested on Linux). TWO STEPS LEFT, on the tower: (1) Spotify Premium is needed for playback control; (2) create a Spotify developer app and run mcp\bridges\spotify\spotify_auth.py once to log in (see mcp\bridges\spotify\spotify_oauth_setup.md). Nothing is claimed working until spotify_status answers on Windows with a real account. Spotify is optional - a missing Spotify desktop app never fails the install; official download: https://www.spotify.com/download/ (also in $INSTDIR\logs\manual-downloads.txt when Spotify is not found)."
SectionEnd
Section "After Effects bridge - comps, layers, keyframes, render (COM)" SecAfterFX
  AddSize 16
  ; Bridge files for After Effects (CC 2019 on the tower). The gateway
  ; runs them in the open app through COM (run_ae_bridge.ps1); the
  ; Install script below also copies them into the scripts allowlist dir
  ; and finds AfterFX.exe generally. Adobe apps are NEVER downloaded.
  SetOutPath "$INSTDIR\mcp\bridges\aftereffects"
  File "mcp\bridges\aftereffects\billet_ae_bridge.jsx"
  File "mcp\bridges\aftereffects\run_ae_bridge.ps1"
  File "mcp\bridges\aftereffects\aerender_run.ps1"
  File "mcp\bridges\aftereffects\Install-Billet-AE-Bridge.ps1"
  WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro" "AfterFX" 1
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
  ${EndIf}
  aeBridgeRetry:
  nsExec::ExecToLog '"$R2" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\mcp\bridges\aftereffects\Install-Billet-AE-Bridge.ps1" -SourceDir "$INSTDIR\mcp\bridges\aftereffects"'
  Pop $R1
  ${If} $R1 == "0"
    DetailPrint "After Effects bridge installed (COM runner + .jsx + aerender wrapper, mock-tested on Linux). ONE STEP LEFT, in After Effects on the tower: Edit > Preferences > Scripting & Expressions > turn ON 'Allow Scripts to Write Files and Access Network'. Nothing is claimed working until aftereffects_project_info answers on Windows with After Effects open."
  ${Else}
    StrCpy $AppLinkName "After Effects"
    StrCpy $AppLinkUrl "https://www.adobe.com/products/aftereffects.html"
    StrCpy $AppFailureDetail "After Effects bridge files copied, but the install script did not finish (exit code $R1) - After Effects may not be installed. See the ae install log in $LOCALAPPDATA\Billet Audio Works\MCP\logs\ (install-ae-*.log). Adobe apps are NEVER auto-downloaded - install After Effects from Creative Cloud, then run Billet-MCP-Suite-Setup.exe again with After Effects ticked."
    Call AskAppBridgeFailure
    ${If} $AppFailureChoice == "Abort"
      Push "SETUP STOPPED (NSIS line 1284, aeBridgeRetry) - see the lines above in this log."
      Call AppendPreLaunchLog
      Abort
    ${ElseIf} $AppFailureChoice == "Retry"
      Goto aeBridgeRetry
    ${EndIf}
  ${EndIf}
SectionEnd
Section "Photoshop bridge - documents, layers, filters, export, Generative Fill (UXP)" SecPhotoshop
  AddSize 16
  ; Bridge files for Photoshop (2023 on the tower). The gateway runs the
  ; ExtendScript bridge in the open app through COM
  ; (run_photoshop_bridge.ps1); Generative Fill goes through the UXP
  ; bridge (.psjs). The Install script below also copies them into the
  ; scripts allowlist dir and finds Photoshop.exe generally. Adobe apps
  ; are NEVER downloaded.
  SetOutPath "$INSTDIR\mcp\bridges\photoshop"
  File "mcp\bridges\photoshop\billet_photoshop_bridge.jsx"
  File "mcp\bridges\photoshop\run_photoshop_bridge.ps1"
  File "mcp\bridges\photoshop\billet_photoshop_uxp.psjs"
  File "mcp\bridges\photoshop\Install-Billet-Photoshop-Bridge.ps1"
  WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro" "Photoshop" 1
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
  ${EndIf}
  photoshopBridgeRetry:
  nsExec::ExecToLog '"$R2" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\mcp\bridges\photoshop\Install-Billet-Photoshop-Bridge.ps1" -SourceDir "$INSTDIR\mcp\bridges\photoshop"'
  Pop $R1
  ${If} $R1 == "0"
    DetailPrint "Photoshop bridge installed (COM runner + .jsx + UXP .psjs, mock-tested on Linux). No in-app step for most tools - just open Photoshop. Generative Fill only: load billet_photoshop_uxp.psjs in the UXP Developer Tool, plus Creative Cloud sign-in and Firefly credits. Nothing is claimed working until photoshop_document_info answers on Windows with Photoshop open."
  ${Else}
    StrCpy $AppLinkName "Photoshop"
    StrCpy $AppLinkUrl "https://www.adobe.com/products/photoshop.html"
    StrCpy $AppFailureDetail "Photoshop bridge files copied, but the install script did not finish (exit code $R1) - Photoshop may not be installed. See the Photoshop install log in $LOCALAPPDATA\Billet Audio Works\MCP\logs\ (install-photoshop-*.log). Adobe apps are NEVER auto-downloaded - install Photoshop from Creative Cloud, then run Billet-MCP-Suite-Setup.exe again with Photoshop ticked."
    Call AskAppBridgeFailure
    ${If} $AppFailureChoice == "Abort"
      Push "SETUP STOPPED (NSIS line 1319, photoshopBridgeRetry) - see the lines above in this log."
      Call AppendPreLaunchLog
      Abort
    ${ElseIf} $AppFailureChoice == "Retry"
      Goto photoshopBridgeRetry
    ${EndIf}
  ${EndIf}
SectionEnd
Section "Pro Tools bridge - session, tracks, transport, stems, bounce (PTSL gRPC)" SecProTools
  AddSize 20
  ; Bridge files for Pro Tools (on the tower at C:\Program Files\Avid\
  ; Pro Tools, version/tier unconfirmed). The gateway talks to Pro Tools
  ; through the official PTSL gRPC server (127.0.0.1:31416). The Install
  ; script below finds ProTools.exe generally, installs grpcio +
  ; grpcio-tools into the tower Python, and reports the Avid certificate
  ; status. Pro Tools is NEVER downloaded. The Avid signup + certificate
  ; + SDK stubs are Fast's one-time manual steps (PTSL_SETUP.md) - the
  ; script reports them, it does not fail the install for them.
  SetOutPath "$INSTDIR\mcp\bridges\protools"
  File "mcp\bridges\protools\billet_ptsl_bridge.py"
  File "mcp\bridges\protools\PTSL_SETUP.md"
  File "mcp\bridges\protools\generate_ptsl_stubs.py"
  File "mcp\bridges\protools\Install-Billet-PT-Bridge.ps1"
  SetOutPath "$INSTDIR\mcp\bridges\protools\mock_ptsl"
  File "mcp\bridges\protools\mock_ptsl\mock_ptsl.proto"
  File "mcp\bridges\protools\mock_ptsl\mock_ptsl_server.py"
  File "mcp\bridges\protools\mock_ptsl\run_mock_ptsl_test.py"
  File "mcp\bridges\protools\mock_ptsl\README.md"
  WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro" "ProTools" 1
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
  ${EndIf}
  protoolsBridgeRetry:
  nsExec::ExecToLog '"$R2" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\mcp\bridges\protools\Install-Billet-PT-Bridge.ps1" -SourceDir "$INSTDIR\mcp\bridges\protools"'
  Pop $R1
  ${If} $R1 == "0"
    DetailPrint "Pro Tools bridge installed (PTSL bridge + stub generator + setup doc, mock-tested on Linux). ONE STEP LEFT, once: free Avid signup at developer.avid.com/scripting, install the certificate, generate the stubs (see mcp\bridges\protools\PTSL_SETUP.md), then open Pro Tools. Nothing is claimed working until protools_status answers on Windows with Pro Tools open."
  ${Else}
    StrCpy $AppLinkName "Pro Tools"
    StrCpy $AppLinkUrl "https://www.avid.com/pro-tools"
    StrCpy $AppFailureDetail "Pro Tools bridge files copied, but the install script did not finish (exit code $R1) - Pro Tools may not be installed. See the Pro Tools install log in $LOCALAPPDATA\Billet Audio Works\MCP\logs\ (install-protools-*.log). Pro Tools is NEVER downloaded by this installer. Once installed: free Avid signup + PTSL certificate at developer.avid.com/scripting, then ALWAYS launch Pro Tools as admin (tray: Launch app as admin, or the Start Menu Launch Pro Tools as admin shortcut - WinError 740 otherwise)."
    Call AskAppBridgeFailure
    ${If} $AppFailureChoice == "Abort"
      Push "SETUP STOPPED (NSIS line 1361, protoolsBridgeRetry) - see the lines above in this log."
      Call AppendPreLaunchLog
      Abort
    ${ElseIf} $AppFailureChoice == "Retry"
      Goto protoolsBridgeRetry
    ${EndIf}
  ${EndIf}
SectionEnd
Section "Ableton Live bridge - session, transport, clips, tempo, devices (Remote Script)" SecAbleton
  AddSize 16
  ; Bridge files for Ableton Live 11 Suite (on the tower). The Install
  ; script below finds Live generally and copies device_BilletMCPGateway.py
  ; into the User Library Remote Scripts folder as BilletMCPGateway, then
  ; verifies the copy by hash. Live is NEVER downloaded. The one in-app
  ; step (pick BilletMCPGateway as a control surface) is Fast's, in Live.
  SetOutPath "$INSTDIR\mcp\bridges\ableton"
  File "mcp\bridges\ableton\device_BilletMCPGateway.py"
  File "mcp\bridges\ableton\ABLETON_SETUP.md"
  File "mcp\bridges\ableton\test_ableton_script.py"
  File "mcp\bridges\ableton\Install-Billet-Ableton-Bridge.ps1"
  WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro" "Ableton" 1
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
  ${EndIf}
  abletonBridgeRetry:
  nsExec::ExecToLog '"$R2" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\mcp\bridges\ableton\Install-Billet-Ableton-Bridge.ps1" -SourceDir "$INSTDIR\mcp\bridges\ableton"'
  Pop $R1
  ${If} $R1 == "0"
    DetailPrint "Ableton Live bridge installed (Remote Script copied into the User Library and verified, mock-tested on Linux). ONE STEP LEFT, in Live on the tower: Preferences > Link, Tempo & MIDI > Control Surface > pick BilletMCPGateway, then restart Live. Nothing is claimed working until ableton_ping answers on Windows with Live open."
  ${Else}
    StrCpy $AppLinkName "Ableton Live"
    StrCpy $AppLinkUrl "https://www.ableton.com/en/live/"
    StrCpy $AppFailureDetail "Ableton Live bridge files copied, but the install script did not finish (exit code $R1) - Live may not be installed, or the User Library is elsewhere. See the Ableton install log in $LOCALAPPDATA\Billet Audio Works\MCP\logs\ (install-ableton-*.log). Live is NEVER downloaded by this installer - install it first, then run Billet-MCP-Suite-Setup.exe again with Ableton Live ticked (Live > Preferences > Library shows where the User Library lives)."
    Call AskAppBridgeFailure
    ${If} $AppFailureChoice == "Abort"
      Push "SETUP STOPPED (NSIS line 1395, abletonBridgeRetry) - see the lines above in this log."
      Call AppendPreLaunchLog
      Abort
    ${ElseIf} $AppFailureChoice == "Retry"
      Goto abletonBridgeRetry
    ${EndIf}
  ${EndIf}
SectionEnd
Section "FL Studio bridge - transport, patterns, mixer, Piano Roll, render (device script)" SecFLStudio
  AddSize 16
  ; Bridge files for FL Studio 2026 (on the tower). The Install script
  ; below finds FL64.exe generally and copies the device script into
  ; Settings\Hardware\BilletMCPGateway and the Piano Roll script into
  ; Settings\Piano roll scripts\, then verifies both by hash. It also
  ; tries winget for loopMIDI (the free virtual MIDI port the device
  ; script needs) and warns with the official link if that fails.
  ; FL Studio is NEVER downloaded. The one in-app step (enable the
  ; FL MCP port, pick BilletMCPGateway as its Controller type) is Fast's.
  SetOutPath "$INSTDIR\mcp\bridges\flstudio"
  File "mcp\bridges\flstudio\device_BilletMCPGateway.py"
  File "mcp\bridges\flstudio\Billet_PianoRoll.pyscript"
  File "mcp\bridges\flstudio\LOOPMIDI_SETUP.md"
  File "mcp\bridges\flstudio\Install-Billet-FL-Bridge.ps1"
  WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro" "FLStudio" 1
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
  ${EndIf}
  flBridgeRetry:
  nsExec::ExecToLog '"$R2" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\mcp\bridges\flstudio\Install-Billet-FL-Bridge.ps1" -SourceDir "$INSTDIR\mcp\bridges\flstudio"'
  Pop $R1
  ${If} $R1 == "0"
    DetailPrint "FL Studio bridge installed (device script + Piano Roll script copied into FL's user-data folder and verified, mock-tested on Linux). ONE STEP LEFT, in FL Studio on the tower: open loopMIDI, create a port named 'FL MCP' and leave loopMIDI running; Options > MIDI settings - enable the 'FL MCP' port and set its Controller type to BilletMCPGateway; restart FL Studio. Nothing is claimed working until flstudio_project_info answers on Windows with FL Studio open."
  ${Else}
    StrCpy $AppLinkName "FL Studio"
    StrCpy $AppLinkUrl "https://www.image-line.com/fl-studio-download/"
    StrCpy $AppFailureDetail "FL Studio bridge files copied, but the install script did not finish (exit code $R1) - FL Studio may not be installed, or the user-data folder could not be written. See the FL install log in $LOCALAPPDATA\Billet Audio Works\MCP\logs\ (install-fl-*.log). FL Studio is NEVER downloaded by this installer - install it first (FL Studio > Options > File settings shows where the user-data folder lives), then run Billet-MCP-Suite-Setup.exe again with FL Studio ticked."
    Call AskAppBridgeFailure
    ${If} $AppFailureChoice == "Abort"
      Push "SETUP STOPPED (NSIS line 1432, flBridgeRetry) - see the lines above in this log."
      Call AppendPreLaunchLog
      Abort
    ${ElseIf} $AppFailureChoice == "Retry"
      Goto flBridgeRetry
    ${EndIf}
  ${EndIf}
SectionEnd
Section "Premiere Pro bridge - project, timeline, clips, export (CEP panel)" SecPremiere
  AddSize 16
  ; Bridge files for Premiere Pro (CC 2018 / CC 2019 on the tower).
  ; The Install script below finds Adobe Premiere Pro.exe generally,
  ; copies the CEP panel into %APPDATA%\Adobe\CEP\extensions\
  ; com.billetaudioworks.premiere\ and sets PlayerDebugMode for
  ; CSXS.9 through CSXS.13 (the unsigned panel needs it). Adobe apps
  ; are NEVER downloaded. The one in-app step (open the panel from
  ; Window > Extensions) is Fast's.
  SetOutPath "$INSTDIR\mcp\bridges\premiere\BilletPremierePanel"
  File /r "mcp\bridges\premiere\BilletPremierePanel\*.*"
  SetOutPath "$INSTDIR\mcp\bridges\premiere"
  File "mcp\bridges\premiere\billet_premiere_bridge.jsx"
  File "mcp\bridges\premiere\CEP_INSTALL.md"
  File "mcp\bridges\premiere\UXP_MIGRATION.md"
  File "mcp\bridges\premiere\Install-Billet-Premiere-Bridge.ps1"
  WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro" "Premiere" 1
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
  ${EndIf}
  premiereBridgeRetry:
  nsExec::ExecToLog '"$R2" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\mcp\bridges\premiere\Install-Billet-Premiere-Bridge.ps1" -SourceDir "$INSTDIR\mcp\bridges\premiere"'
  Pop $R1
  ${If} $R1 == "0"
    DetailPrint "Premiere Pro bridge installed (CEP panel copied into the extensions folder and verified, PlayerDebugMode set, mock-tested on Linux). ONE STEP LEFT, in Premiere Pro on the tower: restart Premiere, open a project, then Window > Extensions > Billet Premiere. Nothing is claimed working until premiere_project_info answers on Windows with Premiere Pro open."
  ${Else}
    StrCpy $AppLinkName "Premiere Pro"
    StrCpy $AppLinkUrl "https://www.adobe.com/products/premierepro.html"
    StrCpy $AppFailureDetail "Premiere Pro bridge files copied, but the install script did not finish (exit code $R1) - Premiere Pro may not be installed, or the extensions folder could not be written. See the Premiere install log in $LOCALAPPDATA\Billet Audio Works\MCP\logs\ (install-premiere-*.log). Adobe apps are NEVER auto-downloaded - install Premiere Pro from Creative Cloud, then run Billet-MCP-Suite-Setup.exe again with Premiere Pro ticked."
    Call AskAppBridgeFailure
    ${If} $AppFailureChoice == "Abort"
      Push "SETUP STOPPED (NSIS line 1470, premiereBridgeRetry) - see the lines above in this log."
      Call AppendPreLaunchLog
      Abort
    ${ElseIf} $AppFailureChoice == "Retry"
      Goto premiereBridgeRetry
    ${EndIf}
  ${EndIf}
SectionEnd
SectionGroupEnd



; ---------------- Billet MCP Suite Remote Control - STANDALONE (v1.3.1) ----------------
; Its own top-level component group, NOT inside the Billet MCP Gateway group: Fast (voice call) asked
; whether Remote Control is a combined install or can be installed by itself. Answer: BOTH.
; Combined (default) = tick the gateway group + this group. Standalone = tick ONLY this group:
; Remote Control installs on its own, generates its own fixed token once, and works direct on
; port 8002 (Tailscale + token) with no gateway on 8001. Other people can use it the same way.
SectionGroup /e "Billet MCP Suite Remote Control - standalone (port 8002)" SecGrpRemoteControl
Section "Billet MCP Suite Remote Control - click + live screen (port 8002)" SecRemoteControl
  AddSize 50
  SetOutPath "$INSTDIR\mcp\remote"
  File "mcp\remote\billet_remote_server.py"
  File "mcp\remote\billet_remote_screenshot.ps1"
  File "mcp\remote\billet_remote_click.ps1"
  File "mcp\remote\Start-Billet-MCP-Remote.ps1"
  File "mcp\remote\Stop-Billet-MCP-Remote.ps1"
  File "mcp\remote\test_billet_remote.py"
  File "mcp\remote\README-Billet-MCP-Pro-Remote-Control.md"
  ; v1.3.10: same silent-shortcut pitfall as the Overlay - the Start
  ; Menu folder is created here, not only in SecStartMenu, so an
  ; unticked Start Menu section cannot lose this shortcut silently.
  CreateDirectory "$SMPROGRAMS\Billet Audio Works"
  CreateShortCut "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite Remote Control.lnk" "$INSTDIR\mcp\remote\Start-Billet-MCP-Remote.ps1" "" "$INSTDIR\branding\billet.ico"
  DetailPrint "Billet MCP Suite Remote Control v0.8.0 (port 8002, Tailscale only, STANDALONE - works on its own, no Billet MCP Gateway needed; when the gateway IS installed it shares the same fixed token): Muse can click on this tower and see its screen - near-live stills at 1-5 fps, NOT true video. OFF BY DEFAULT: installing it does NOT start it. Turn it on only when Fast wants Muse testing: Start Menu > Billet Audio Works > Billet MCP Suite Remote Control, or the Billet MCP Suite tray right-click menu, or mcp\remote\Start-Billet-MCP-Remote.ps1. Turn it off with the tray, Stop-Billet-MCP-Remote.ps1, or the Billet Kill Switch (kills it instantly). Every command is logged to remote-audit.log. This is Billet MCP Suite Remote Control, NOT the Billet MCP Suite bridge - Billet MCP Suite stays the Studio bridge on port 8000."
SectionEnd
SectionGroupEnd

; ---------------- Virtual display driver (optional, OFF by default) ----
; VIRTUAL DISPLAY (v1.3.5, Fast 2026-12-10: "when my monitor is off
; it still has a virtual screen... make it part of the install"):
; Remote Control screenshots go BLACK when the user's monitor is off
; - Windows has no active display to capture. Fast's tower already
; has a virtual display driver (he forgot which one), so his
; monitor-off screenshots keep working. This section gives every
; user the same thing. OFF BY DEFAULT (/o): it is a driver, it needs
; admin, and the user should choose it knowingly.
; Default driver: VirtualDrivers Virtual Display Driver (free, MIT,
; SignPath-signed, no test-signing on x64, Win 10/11, 640x480-8K).
; The script downloads it from the official GitHub Releases API at
; install time - NO driver binary is bundled in Billet - verifies
; the Authenticode signature, stages to C:\VirtualDisplayDriver,
; installs with pnputil + creates the Root\MttVDD device, and
; verifies the device reports OK. A non-zero exit is a WARNING only
; (log names the real reason, tray "Install virtual display driver"
; runs the same script again) - it never aborts the install.
; Fallbacks live in mcp\bridges\virtual-display\README-Virtual-
; Display.md (USBMMIdd, HDMI dummy plug, ge9 IddSampleDriver).
Section /o "Virtual display driver - keep a screen alive when the monitor is off (free, Virtual Display Driver)" SecVirtualDisplay
  AddSize 200
  SetOutPath "$INSTDIR\mcp\bridges\virtual-display"
  File "mcp\bridges\virtual-display\Install-Billet-Virtual-Display.ps1"
  File "mcp\bridges\virtual-display\Uninstall-Billet-Virtual-Display.ps1"
  File "mcp\bridges\virtual-display\vdd_device.cs"
  File "mcp\bridges\virtual-display\README-Virtual-Display.md"
  WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro" "VirtualDisplay" 1
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
  ${EndIf}
  nsExec::ExecToLog '"$R2" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\mcp\bridges\virtual-display\Install-Billet-Virtual-Display.ps1" -NonInteractive'
  Pop $R1
  ${If} $R1 == "0"
    DetailPrint "Virtual display installed + verified - Remote Control screenshots now have a display to read even with the monitor off. Set the virtual display as the main display in Settings > System > Display if you want Remote Control to capture it first."
  ${ElseIf} $R1 == "1"
    DetailPrint "A virtual display driver is already installed on this machine - nothing changed. Remote Control screenshots already have a display to read, monitor on or off."
  ${Else}
    DetailPrint "WARNING: virtual display install finished with exit code $R1 - see $INSTDIR\logs\virtual-display-install-*.log for the real reason (usual: no internet, or the device could not be created - the log has the Device Manager manual steps). Remote Control still works while a monitor is on; use the tray 'Install virtual display driver' button to retry, or install it by hand from the link below."
    StrCpy $AppLinkName "Virtual Display Driver (free, official)"
    StrCpy $AppLinkUrl "https://github.com/VirtualDrivers/Virtual-Display-Driver/releases"
    Call WriteAppDownloadLink
    DetailPrint "Virtual display is optional - a failed install never fails the whole install. Fallbacks: Amyuni USBMMIdd (https://www.amyuni.com/downloads/usbmmidd_v2.zip) or a $4-7 HDMI / DisplayPort dummy plug - see mcp\bridges\virtual-display\README-Virtual-Display.md."
  ${EndIf}
SectionEnd

; ---------------- Bridge setup runner ----------------
; Defined after all sections so the ${Sec...} flags are known at
; compile time (a section cannot reference a section defined below it).
; BRIDGE PORT (v1.3.5, Fast: port config setting on install, default 8000).
; Canonical store: registry HKCU\Software\Billet Audio Works\Billet Pro\BridgePort
; + bridge-port.txt in $INSTDIR (registry wins, file is the fallback).
; Validation: 1024-65535, not a reserved Billet port. A bad port warns
; plainly and keeps 8000 - never hangs, never aborts.
Function CheckBridgePort
  ; Stack in: port string. Stack out: "" if OK, else a plain-words reason.
  Exch $R0
  Push $R1
  Push $R2
  StrCpy $R1 ""
  ${If} $R0 == ""
    StrCpy $R1 "The bridge port is empty - type a port from 1024 to 65535, or keep the default 8000."
    Goto checkBridgePortDone
  ${EndIf}
  ; IntCmp treats a non-number as 0, so "abc" lands here too - the
  ; message still tells the user what a port looks like.
  ; IntCmp order is equal / less / greater: 1024 itself is valid.
  IntCmp $R0 1024 checkBridgePortRangeOk checkBridgePortLow checkBridgePortRangeOk
  checkBridgePortLow:
    StrCpy $R1 "Port $R0 is out of range - pick 1024 to 65535 (default 8000)."
    Goto checkBridgePortDone
  checkBridgePortRangeOk:
  IntCmp $R0 65535 checkBridgePortHighOk checkBridgePortHighOk checkBridgePortHigh
  checkBridgePortHigh:
    StrCpy $R1 "Port $R0 is out of range - pick 1024 to 65535 (default 8000)."
    Goto checkBridgePortDone
  checkBridgePortHighOk:
  StrCmp $R0 "8001" checkBridgePortReserved8001 0
  StrCmp $R0 "8002" checkBridgePortReserved8002 0
  StrCmp $R0 "8188" checkBridgePortReserved8188 0
  StrCmp $R0 "9877" checkBridgePortReserved9877 0
  StrCmp $R0 "9878" checkBridgePortReserved9878 0
  StrCmp $R0 "4455" checkBridgePortReserved4455 0
  StrCmp $R0 "31416" checkBridgePortReserved31416 0
  StrCmp $R0 "4718" checkBridgePortReserved4718 0
  StrCmp $R0 "8790" checkBridgePortReserved8790 0
  StrCmp $R0 "38452" checkBridgePortReserved38452 0
  StrCmp $R0 "80" checkBridgePortReserved80 0
  StrCmp $R0 "443" checkBridgePortReserved443 0
  Goto checkBridgePortDone
  checkBridgePortReserved8001:
    StrCpy $R1 "Port 8001 is already used by the Billet MCP Gateway - pick another port, or keep the default 8000."
    Goto checkBridgePortDone
  checkBridgePortReserved8002:
    StrCpy $R1 "Port 8002 is already used by Billet MCP Suite Remote Control - pick another port, or keep the default 8000."
    Goto checkBridgePortDone
  checkBridgePortReserved8188:
    StrCpy $R1 "Port 8188 is already used by ComfyUI - pick another port, or keep the default 8000."
    Goto checkBridgePortDone
  checkBridgePortReserved9877:
    StrCpy $R1 "Port 9877 is already used by the Blender add-on - pick another port, or keep the default 8000."
    Goto checkBridgePortDone
  checkBridgePortReserved9878:
    StrCpy $R1 "Port 9878 is already used by the Ableton Remote Script - pick another port, or keep the default 8000."
    Goto checkBridgePortDone
  checkBridgePortReserved4455:
    StrCpy $R1 "Port 4455 is already used by the OBS websocket - pick another port, or keep the default 8000."
    Goto checkBridgePortDone
  checkBridgePortReserved31416:
    StrCpy $R1 "Port 31416 is already used by Pro Tools PTSL - pick another port, or keep the default 8000."
    Goto checkBridgePortDone
  checkBridgePortReserved4718:
    StrCpy $R1 "Port 4718 is already used by the LUNA engine - pick another port, or keep the default 8000."
    Goto checkBridgePortDone
  checkBridgePortReserved8790:
    StrCpy $R1 "Port 8790 is already used by the Billet LUNA bridge - pick another port, or keep the default 8000."
    Goto checkBridgePortDone
  checkBridgePortReserved38452:
    StrCpy $R1 "Port 38452 is already used by the Photoshop UXP bridge - pick another port, or keep the default 8000."
    Goto checkBridgePortDone
  checkBridgePortReserved80:
    StrCpy $R1 "Port 80 is HTTP (system) - pick 1024 to 65535 (default 8000)."
    Goto checkBridgePortDone
  checkBridgePortReserved443:
    StrCpy $R1 "Port 443 is HTTPS (system) - pick 1024 to 65535 (default 8000)."
    Goto checkBridgePortDone
  checkBridgePortDone:
  StrCpy $R0 $R1
  Pop $R2
  Pop $R1
  Exch $R0
FunctionEnd

Function SaveBridgePort
  ; Save the chosen port: registry (canonical) + bridge-port.txt in
  ; $INSTDIR (fallback for the tray / gateway / starter). Called from
  ; the Bridge Port page leave AND from SecBridge (silent installs
  ; have no page, and the page runs before $INSTDIR exists).
  WriteRegStr HKCU "Software\Billet Audio Works\Billet Pro" "BridgePort" $BilletBridgePort
  CreateDirectory $INSTDIR
  FileOpen $0 "$INSTDIR\bridge-port.txt" w
  ${If} $0 != 0
    FileWrite $0 $BilletBridgePort
    FileClose $0
  ${EndIf}
FunctionEnd

Function BridgePortPage
  nsDialogs::Create 1018
  Pop $0
  ${If} $0 == error
    Push "SETUP STOPPED (NSIS line 1658, BridgePortPage) - see the lines above in this log."
    Call AppendPreLaunchLog
    Abort
  ${EndIf}
  ; v1.3.8: dialog background back to NSIS default (light) - no dark SetCtlColors.
  ${NSD_CreateLabel} 0 0 100% 24u "Bridge port (default 8000)"
  Pop $0
  SetCtlColors $0 "FF6B1A" ""
  ${NSD_CreateLabel} 0 28u 100% 48u "The Billet MCP Suite bridge listens on this port, and Muse connects to it over your private Tailscale network. Leave it on 8000 unless 8000 is already taken on your machine. Do NOT use 8001 (Billet MCP Gateway), 8002 (Remote Control), 8188 (ComfyUI) or 9877 (Blender)."
  Pop $0
  ${NSD_CreateText} 0 80u 120u 12u $BilletBridgePort
  Pop $BridgePortTextBox
  ${NSD_CreateLabel} 0 100u 100% 36u "You can change the port later in the tray: right-click the tray icon > Change Bridge Port. The token does not change when the port changes. A bad port is never applied silently - this page warns you and keeps 8000."
  Pop $0
  nsDialogs::Show
FunctionEnd

Function BridgePortPageLeave
  ${NSD_GetText} $BridgePortTextBox $R0
  Push $R0
  Call CheckBridgePort
  Pop $R1
  ${If} $R1 != ""
    MessageBox MB_ICONEXCLAMATION|MB_OK|MB_TOPMOST|MB_SETFOREGROUND "That bridge port cannot be used.$\r$\n$\r$\n$R1$\r$\n$\r$\nPick another port, or keep the default 8000." /SD IDOK
    Push "SETUP STOPPED (NSIS line 1680, BridgePortPageLeave) - see the lines above in this log."
    Call AppendPreLaunchLog
    Abort
  ${EndIf}
  StrCpy $BilletBridgePort $R0
  Call SaveBridgePort
FunctionEnd

; ColorMUIPage (v1.3.5 LOOK, v1.3.8 REVERT): the dark label / tree
; recolouring is REMOVED - installer pages are back to NSIS default
; light, so MUI labels and the components tree need no recolouring.
; What is left is the finish-page start checkboxes (1200/1201) from
; the v1.3.6 fix: BUTTON-class, unthemed + black-on-transparent.
; Hooked as MUI_PAGE_CUSTOMFUNCTION_SHOW before each of those pages:
; FindWindow the inner dialog (#32770), colour every label control
; light-on-dark, and set the components tree (ID 1032) to the gunmetal
; panel with light text via TVM_SETBKCOLOR / TVM_SETTEXTCOLOR /
; TVM_SETLINECOLOR (COLORREF is BGR: panel #1C1C22 = 0x221C1C, text
; #EDEDEF = 0xEFEDEF, line #3C3C46 = 0x463C3C). A missing control is
; skipped silently - never an abort over a colour.
Function ColorMUIPage
  FindWindow $0 "#32770" "" $HWNDPARENT
  ${If} $0 == 0
    Return
  ${EndIf}
  ; Labels MUI leaves black: 1006 page text, 1021/1022 install-type /
  ; components captions, 1023/1024 space required / available,
  ; 1040 license top text, 1042/1043 component description,
  ; 1017 install-type combo. Unrolled on purpose: no string parsing,
  ; a missing control is skipped, never an abort over a colour.
  GetDlgItem $R7 $0 1006
  ${If} $R7 != 0
  ${EndIf}
  GetDlgItem $R7 $0 1021
  ${If} $R7 != 0
  ${EndIf}
  GetDlgItem $R7 $0 1022
  ${If} $R7 != 0
  ${EndIf}
  GetDlgItem $R7 $0 1023
  ${If} $R7 != 0
  ${EndIf}
  GetDlgItem $R7 $0 1024
  ${If} $R7 != 0
  ${EndIf}
  GetDlgItem $R7 $0 1040
  ${If} $R7 != 0
  ${EndIf}
  GetDlgItem $R7 $0 1042
  ${If} $R7 != 0
  ${EndIf}
  GetDlgItem $R7 $0 1043
  ${If} $R7 != 0
  ${EndIf}
  GetDlgItem $R7 $0 1017
  ${If} $R7 != 0
  ${EndIf}
  ; Finish-page start boxes (v1.3.6 live-test fix, 2026-12-10): the two
  ; checkboxes on MUI_PAGE_FINISH - 1200 "Start Billet MCP Suite Remote
  ; Control after install", 1201 "Start the server after install" - are
  ; BUTTON-class, so the same themed-black-text bug as the Look radios
  ; applies to them, and ColorMUIPage was never hooked for the finish
  ; page at all (see the page list below). Untheme + light-on-dark,
  ; guarded: a missing control is skipped, never an abort over a colour.
  GetDlgItem $R7 $0 1200
  ${If} $R7 != 0
    Push $R7
    Call UnthemeControl
    SetCtlColors $R7 "000000" ""
  ${EndIf}
  GetDlgItem $R7 $0 1201
  ${If} $R7 != 0
    Push $R7
    Call UnthemeControl
    SetCtlColors $R7 "000000" ""
  ${EndIf}
  ; v1.3.8: components tree back to NSIS default (white) - dark recolour removed.
FunctionEnd

; SaveTraySkin (v1.3.5 LOOK): the tray reads the skin from the
; registry first (HKCU\Software\Billet Audio Works\Billet Pro\TraySkin)
; and tray-skin.txt in %LOCALAPPDATA%\Billet Audio Works\Billet Pro as
; the fallback - the same two stores as the bridge port. Called from
; the Look page leave AND from SecBridge (silent installs have no
; page, and the page runs before $INSTDIR exists).
Function SaveTraySkin
  WriteRegStr HKCU "Software\Billet Audio Works\Billet Pro" "TraySkin" $BilletTraySkin
  CreateDirectory "$LOCALAPPDATA\Billet Audio Works\Billet Pro"
  FileOpen $0 "$LOCALAPPDATA\Billet Audio Works\Billet Pro\tray-skin.txt" w
  ${If} $0 != 0
    FileWrite $0 $BilletTraySkin
    FileClose $0
  ${EndIf}
FunctionEnd

Function SkinPage
  nsDialogs::Create 1018
  Pop $0
  ${If} $0 == error
    Push "SETUP STOPPED (NSIS line 1777, SkinPage) - see the lines above in this log."
    Call AppendPreLaunchLog
    Abort
  ${EndIf}
  ; v1.3.6 live-test fix (2026-12-10, Fast: "cant see the text"): the four
  ; radio buttons below are BUTTON-class, so Windows visual styles drew
  ; their text BLACK and ignored SetCtlColors, while SetCtlColors had
  ; painted their background near-black - black on black, solid black
  ; bars in Fast's screenshot. Each radio is now unthemed (UnthemeControl,
  ; above) BEFORE SetCtlColors, so the text renders. v1.3.8: black text,
  ; transparent background, on the default light dialog. The labels on
  ; this page were never broken (STATIC labels honour SetCtlColors).
  ; v1.3.8: dialog background back to NSIS default (light) - no dark SetCtlColors.
  ${NSD_CreateLabel} 0 0 100% 12u "Look - pick the tray skin (default Gunmetal Orange)"
  Pop $0
  SetCtlColors $0 "FF6B1A" ""
  ${NSD_CreateLabel} 0 16u 100% 24u "Pick the tray's look below - switch it any time in the tray: right-click the tray icon > Look (skin), or in the status window. All four match the editor v3 renders."
  Pop $0
  ${NSD_CreateFirstRadioButton} 0 44u 100% 12u "Skin 1 - Gunmetal Orange (Look A, approved) - orange #FF6B1A, gunmetal panels #1C1C22"
  Pop $SkinRadio1
  Push $SkinRadio1
  Call UnthemeControl
  SetCtlColors $SkinRadio1 "000000" ""
  ${NSD_CreateAdditionalRadioButton} 0 58u 100% 12u "Skin 2 - Carbon Gold - gold #D4AF37, dark panels #211D15"
  Pop $SkinRadio2
  Push $SkinRadio2
  Call UnthemeControl
  SetCtlColors $SkinRadio2 "000000" ""
  ${NSD_CreateAdditionalRadioButton} 0 72u 100% 12u "Skin 3 - Blueprint Cyan - cyan #35E0E6, blue panels #173A5E"
  Pop $SkinRadio3
  Push $SkinRadio3
  Call UnthemeControl
  SetCtlColors $SkinRadio3 "000000" ""
  ${NSD_CreateAdditionalRadioButton} 0 86u 100% 12u "Skin 4 - Bunker Dark - purple #A78BFA, dark panels #1D1830"
  Pop $SkinRadio4
  Push $SkinRadio4
  Call UnthemeControl
  SetCtlColors $SkinRadio4 "000000" ""
  ${If} $BilletTraySkin == "Skin2"
    SendMessage $SkinRadio2 ${BM_SETCHECK} 1 0
  ${ElseIf} $BilletTraySkin == "Skin3"
    SendMessage $SkinRadio3 ${BM_SETCHECK} 1 0
  ${ElseIf} $BilletTraySkin == "Skin4"
    SendMessage $SkinRadio4 ${BM_SETCHECK} 1 0
  ${Else}
    SendMessage $SkinRadio1 ${BM_SETCHECK} 1 0
  ${EndIf}
  ${NSD_CreateLabel} 0 104u 100% 24u "The tray menu, status window, services panel glow dots, Passwords window and every dialog use the skin you pick."
  Pop $0
  nsDialogs::Show
FunctionEnd

Function SkinPageLeave
  ${NSD_GetState} $SkinRadio1 $R0
  ${If} $R0 == 1
    StrCpy $BilletTraySkin "Skin1"
  ${Else}
    ${NSD_GetState} $SkinRadio2 $R0
    ${If} $R0 == 1
      StrCpy $BilletTraySkin "Skin2"
    ${Else}
      ${NSD_GetState} $SkinRadio3 $R0
      ${If} $R0 == 1
        StrCpy $BilletTraySkin "Skin3"
      ${Else}
        StrCpy $BilletTraySkin "Skin4"
      ${EndIf}
    ${EndIf}
  ${EndIf}
  Call SaveTraySkin
FunctionEnd

Function RunBridgeSetup
  ; Pass the options the user picked on the Components page through to
  ; the PowerShell installer as switches.
  StrCpy $R0 ""
  ${IfNot} ${SectionIsSelected} ${SecFixedToken}
    StrCpy $R0 "$R0 -NoFixedToken"
  ${EndIf}
  ${IfNot} ${SectionIsSelected} ${SecTray}
    StrCpy $R0 "$R0 -NoTray"
  ${EndIf}
  ${IfNot} ${SectionIsSelected} ${SecStartup}
    StrCpy $R0 "$R0 -NoStartup"
  ${EndIf}
  ${IfNot} ${SectionIsSelected} ${SecStartNow}
    StrCpy $R0 "$R0 -NoStart"
  ${EndIf}
  ; SMART DEPENDENCIES: only download Blender / ComfyUI / OBS / Spotify
  ; when the matching component was ticked. Python / Node / FFmpeg /
  ; VC++ / .NET are always checked (downloaded only if missing).
  ${If} ${SectionIsSelected} ${SecBlenderAddon}
    StrCpy $R0 "$R0 -NeedBlender"
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecComfyUI}
    StrCpy $R0 "$R0 -NeedComfyUI"
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecOBS}
    StrCpy $R0 "$R0 -NeedOBS"
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecSpotify}
    StrCpy $R0 "$R0 -NeedSpotify"
  ${EndIf}
  ; NSIS owns the shortcuts (Desktop / Start Menu / Startup): the .ps1
  ; must NOT create a second set pointing at a different folder.
  ; v1.3.5 BRIDGE PORT: pass the chosen port to the .ps1 (it validates
  ; again and keeps 8000 on a bad value - never an abort).
  StrCpy $R0 "$R0 -BridgePort $BilletBridgePort"
  DetailPrint "Bridge port: $BilletBridgePort (default 8000)."
  StrCpy $R0 "$R0 -FromSetupExe"
  ; SILENT MODE (v1.2.6, Fast): Setup.exe /S runs with no pages and no
  ; pop-ups. Pass -NonInteractive -Silent to the .ps1 so every failed
  ; step logs the real error + official link, auto-continues with a
  ; warning, and never hangs waiting for input. Opt-in only: a normal
  ; double-click install still asks Retry / Continue / Abort in a
  ; topmost pop-up.
  ${If} ${Silent}
    StrCpy $R0 "$R0 -NonInteractive -Silent"
  ${EndIf}
  ; v1.3.12: this block was pasted TWICE, so /S passed -NonInteractive -Silent twice and
  ; PowerShell refused to bind the script ("specified more than once") - it exited before
  ; line 1, wrote no log and no PID, and every silent install hung. Once is enough.

  DetailPrint "Running the Billet Audio Works installer (downloads Python / Node only if missing)..."
  DetailPrint "Install logs are NUMBERED: each run writes $INSTDIR\logs\install-NNN.log (install-latest.txt in the same folder names the newest one)."
  DetailPrint "This step can take 2-5 minutes (Python / Node download, bridge setup). It is NOT stuck - the numbered log is being written live, open it in Notepad to watch progress. Cancel is ENABLED: click Cancel at any time to stop - Setup stops the installer, logs that you cancelled, and does not leave a half-installed bridge behind. Cancel asks for confirmation first."
  DetailPrint "Steps in the log, in order: Studio check, Python, Node, ffmpeg, fixed token, bridge setup, doctor, tray install, start server."
  ; PROGRESS INDICATOR (2026-12-09, Fast: "show a progress indicator so
  ; people know it's not stuck"): NSIS sits still for minutes while the
  ; .ps1 runs, so the bar below is switched to MARQUEE (it keeps moving
  ; even when one phase is slow) and the .ps1 writes each phase name to
  ; the details list + install-progress.txt as it goes. PBM_SETMARQUEE
  ; is message 1034, PBM_SETPOS is 1026; control 1004 is the InstFiles
  ; progress bar. If the bar handle cannot be found, the install still
  ; works - the moving details list is the fallback indicator.
  GetDlgItem $0 $HWNDPARENT 1004
  ${If} $0 != 0
    SendMessage $0 1034 1 50
  ${EndIf}
  ; nsExec pushes the process exit code (or "error" if it could not launch).
  ; v1.0.0 ignored it and continued to Finish even when the .ps1 threw -
  ; that is how Fast got shortcuts with no tray behind them. Now a
  ; non-zero exit aborts the install with a VISIBLE error, not silence.
  ; -STA (2026-12-09): the manual Resolve.exe file picker (OpenFileDialog)
  ; requires an STA thread. nsExec launches PowerShell MTA by default, so
  ; the picker always threw and the install then died on a detection miss.
  ; -STA makes the picker work from Setup.exe. The .ps1 also checks the
  ; apartment itself and degrades gracefully if run without -STA.
  ; v1.1.2 NO-LOG FIX: write the NSIS pre-launch log FIRST, then launch
  ; 64-bit PowerShell via Sysnative (32-bit NSIS $SYSDIR = SysWOW64, the
  ; 32-bit host - registry/WMI behave differently there). Pass -LogPath so
  ; PS writes to the log NSIS already created. Record the command line in
  ; the pre-launch log so a launch failure is diagnosable from the file.
  Call WritePreLaunchLog
  Push "PowerShell launch: powershell.exe -STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File $INSTDIR\Install-Billet-MCP-Pro.ps1$R0 -LogPath $PreLaunchLogPath"
  Call AppendPreLaunchLog
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
    Push "Sysnative PowerShell not found - falling back to $R2"
    Call AppendPreLaunchLog
  ${EndIf}
  ; ASYNC LAUNCH + POLL (v1.2.7, Cancel fix): the old nsExec::ExecToLog
  ; BLOCKED the NSIS UI thread until PowerShell exited, which is WHY
  ; Cancel was greyed out. Exec returns at once (no wait); the .ps1
  ; writes install-pid.txt at start and install-done.txt (exit code,
  ; no newline) when it exits, and its transcript goes to -LogPath,
  ; so no output is lost by going async. NSIS polls every 500 ms.
  ; $R4 = poll count (500 ms each, 3600 = 30 minutes), $R6 = done file.
  Delete "$INSTDIR\logs\install-done.txt"
  Delete "$INSTDIR\logs\install-cancel.txt"
  Delete "$INSTDIR\logs\install-pid.txt"
  StrCpy $R6 "$INSTDIR\logs\install-done.txt"
  ${IfNot} ${Silent}
    Call EnableInstallCancel
  ${EndIf}
  launchPs:
  Exec '"$R2" -STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\Install-Billet-MCP-Pro.ps1"$R0 -LogPath "$PreLaunchLogPath"'
  StrCpy $R4 0
  StrCpy $BilletPidAlivePolls 0
  pollLoop:
    Sleep 500
    IntOp $R4 $R4 + 1
    ${IfNot} ${Silent}
      Call EnableInstallCancel
    ${EndIf}
    IfFileExists $R6 pollDone 0
  ; v1.3.8 HANG FIX: say so every 60 seconds while waiting, so the
  ; Installing page never looks silently hung.
  ; v1.3.12: own variable - this used to be IntOp $R0, which overwrote the PowerShell
  ; argument string held in $R0, so the 15 s retry relaunched '...ps1"30 -LogPath' (no args),
  ; failed every time, and reset the 30-minute timer - Setup looped forever.
  IntOp $BilletPollMod $R4 % 120
  ${If} $BilletPollMod == 0
    DetailPrint "Still installing - PowerShell has not finished yet. The numbered log is written live - see install-latest.txt in the logs folder."
  ${EndIf}
    ${If} $R4 == 180
      ; v1.3.12: 90 seconds (was 15). PS 5.1 parses the whole 200 KB script (plus the
      ; antivirus scan) before line 1 runs, so a busy machine easily took >15 s and a
      ; healthy first launch got a needless retry. No PID file after 90 s = never started.
      ; Retry once with the other PowerShell path.
      IfFileExists "$INSTDIR\logs\install-pid.txt" pollContinue 0
      Push "PowerShell did not start at $R2 (no install-pid.txt after 90 seconds) - retrying with the other PowerShell path."
      Call AppendPreLaunchLog
      DetailPrint "PowerShell did not start - retrying with the other PowerShell path (see the log if this keeps happening)."
      ${If} $R2 == "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
        StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
      ${Else}
        StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
      ${EndIf}
      Push "PowerShell launch retry: $R2"
      Call AppendPreLaunchLog
      Goto launchPs
    ${EndIf}
    pollContinue:
    ${If} $R4 >= 3600
      ; 30 minutes with no done marker - the .ps1 is hung past its
      ; own bridge timeout. Kill it, then ask Retry / Cancel.
      ; v1.3.3: NEVER kill an already-finished install. If the done
      ; marker is there now (PowerShell finished and wrote it while
      ; NSIS was between polls), believe it instead of killing -
      ; pollDone gates on the PowerShell PID being dead, so a live
      ; PID just keeps polling until it exits.
      IfFileExists $R6 pollDone 0
      Call KillInstallerPowerShell
      Push "PowerShell installer timed out after 30 minutes with no install-done.txt - stopped. Log: $PreLaunchLogPath"
      Call AppendPreLaunchLog
      ${If} ${Silent}
        Goto pollTimeoutDone
      ${EndIf}
      MessageBox MB_ICONSTOP|MB_RETRYCANCEL|MB_TOPMOST|MB_SETFOREGROUND "The Billet installer stopped responding (no finish after 30 minutes).$\r$\n$\r$\nIt has been stopped. Retry runs it again, Cancel stops Setup. Read the log at:$\r$\n$PreLaunchLogPath" /SD IDCANCEL IDRETRY pollRetry IDCANCEL pollTimeoutDone
      pollRetry:
        Delete "$INSTDIR\logs\install-done.txt"
        Delete "$INSTDIR\logs\install-pid.txt"
        Goto launchPs
    ${EndIf}
    ; v1.3.3 POLL-LOOP FIX (Fast's install-005, v1.3.2): the ${EndIf}
    ; above used to fall straight through into pollTimeoutDone on
    ; EVERY poll where $R4 < 3600 - the loop never looped. NSIS
    ; aborted 0.5 s after launch with "no finish after 30 minutes"
    ; while PowerShell was still installing (it finished fine on its
    ; own at 08:13:19), and every section after SecBridge - gateway,
    ; Remote Control, all app bridges - never ran. That is also why
    ; Remote Control said "not installed" after Fast ticked it: the
    ; files were never copied. The Goto below is the loop-back;
    ; pollTimeoutDone is reached ONLY by Goto (real timeout / Cancel).
    Goto pollLoop
    pollTimeoutDone:
    ; v1.3.2: the old code jumped here with $R1 UNSET, so the error box
    ; below said "The Billet installer stopped (exit code )" with a BLANK
    ; code. The timeout now has its own code word, "timeout", and the box
    ; below says so in plain words.
    StrCpy $BilletExitCode "timeout"
    Goto pollAfter
    Goto pollLoop
  pollDone:
    ; v1.3.2 PID-ALIVE GATE (Fast's install-004: Setup popped "stopped
    ; (exit code )" while PowerShell was STILL RUNNING in the background
    ; moving files out of the trailing-space folder). The old code trusted
    ; the mere EXISTENCE of install-done.txt. A done marker written by a
    ; leftover PowerShell from an earlier run, or read mid-write, could
    ; fire it early. Now a done marker is only believed when:
    ;   (a) it reads back as a real exit code ("0" / "1" / ...), AND
    ;   (b) the PowerShell PID from install-pid.txt is actually DEAD.
    ; If the PID is still alive, NSIS keeps polling and logs why - it
    ; never reports "stopped" while the installer is still working.
    ; Marker files are now written WITH a trailing CRLF by the .ps1
    ; (FileRead reads until a newline; the old no-newline files could
    ; read back as empty), and the read is retried 5 times.
    ; v1.3.4: FileRead strips the \n but LEAVES the \r, so the value
    ; read here is trimmed (TrimCRLF) before it is compared - "0\r"
    ; printed as "0" but failed the != "0" test in pollAfter and
    ; Aborted install-006 after a successful run.
    StrCpy $R7 0
  pollReadRetry:
    FileOpen $0 $R6 r
    ${If} ${Errors}
      StrCpy $BilletExitCode "1"
    ${Else}
      FileRead $0 $BilletExitCode
      FileClose $0
      Push $BilletExitCode
      Call TrimCRLF
      Pop $BilletExitCode
    ${EndIf}
    ${If} $BilletExitCode == ""
      IntOp $R7 $R7 + 1
      ${If} $R7 < 5
        Sleep 200
        Goto pollReadRetry
      ${EndIf}
    ${EndIf}
    ${If} $BilletExitCode == ""
      ; Still unreadable after retries: if PowerShell is alive it may
      ; still be writing - keep polling. If it is dead, the code is
      ; genuinely unreadable - say "unknown", never blank.
      Call ReadInstallPid
      Call IsPidAlive
      Pop $0
      ${If} $0 == "1"
        Push "Done marker unreadable and PowerShell PID $BilletInstallPid is still running - waiting for it to finish writing."
        Call AppendPreLaunchLog
        Goto pollLoop
      ${EndIf}
      StrCpy $BilletExitCode "unknown"
    ${EndIf}
    ; PID-alive gate: a real code in the file is not enough on its own.
    Call ReadInstallPid
    Call IsPidAlive
    Pop $0
    ${If} $0 == "1"
      ; v1.3.8 HANG FIX: the gate used to wait forever (up to the 30-minute
      ; poll timeout) if the PowerShell PID stayed alive after writing its
      ; done marker - that is the "PS window is done but Setup hangs" Fast
      ; reported. Grace is 120 polls (60 s); after that, believe the marker
      ; and continue, and say so plainly in the log.
      IntOp $BilletPidAlivePolls $BilletPidAlivePolls + 1
      ${If} $BilletPidAlivePolls >= 120
        StrCpy $BilletPidGateGaveUp "1"
        Push "Done marker says exit code $BilletExitCode, but PowerShell PID $BilletInstallPid is STILL running 60 seconds after the marker - believing the marker and continuing (the process may still be finishing in the background)."
        Call AppendPreLaunchLog
        DetailPrint "PowerShell still running 60 s after its done marker - continuing with exit code $BilletExitCode."
      ${Else}
        Push "Done marker says exit code $BilletExitCode, but PowerShell PID $BilletInstallPid is still running - waiting for it to exit before believing the marker (grace: $BilletPidAlivePolls / 120 polls)."
        Call AppendPreLaunchLog
        Goto pollLoop
      ${EndIf}
    ${EndIf}
    ; User-cancelled (PS saw install-cancel.txt, or Setup wrote it):
    ; exit cleanly with NO error box and NO log Notepad.
    IfFileExists "$INSTDIR\logs\install-cancel.txt" pollCancelled 0
    Goto pollAfter
    pollCancelled:
      Push "Install cancelled by you - stopped cleanly, no error. Log: $PreLaunchLogPath"
      Call AppendPreLaunchLog
      DetailPrint "Install cancelled by you."
      Push "SETUP STOPPED (NSIS line 2111, pollCancelled) - see the lines above in this log."
      Call AppendPreLaunchLog
      Abort
  pollAfter:
  ; v1.3.2: the exit code lives in the named var $BilletExitCode now,
  ; never in scratch $R1, and it can never be blank here - empty means
  ; "unknown". "timeout" is its own plain-words case, not a blank code.
  ${If} $BilletExitCode == ""
    StrCpy $BilletExitCode "unknown"
  ${EndIf}
  ${If} $BilletExitCode == "error"
    Push "PowerShell finished: nsExec 'error' - PowerShell could not be launched at all (both Sysnative and SysWOW64 paths tried)."
  ${ElseIf} $BilletExitCode == "timeout"
    Push "PowerShell finished: timed out after 30 minutes with no install-done.txt (exit code timeout)."
  ${Else}
    Push "PowerShell finished with exit code $BilletExitCode."
  ${EndIf}
  Call AppendPreLaunchLog
  ; Marquee off, bar to 100% - the long step is done.
  GetDlgItem $0 $HWNDPARENT 1004
  ${If} $0 != 0
    SendMessage $0 1034 0 0
    SendMessage $0 1026 100 0
  ${EndIf}
  DetailPrint "Billet installer finished with exit code $BilletExitCode."
  ; v1.3.4: log the code in brackets plus its length, so a hidden
  ; character (the \r that killed install-006) is visible next time:
  ; "[0] length 1" is clean, "[0] length 2" means something invisible
  ; is still attached to it.
  StrLen $R0 $BilletExitCode
  DetailPrint "Exit code as read, in brackets (a hidden character would show here): [$BilletExitCode] length $R0."
  Call GetLatestLogPath
  DetailPrint "Install log for this run: $LatestLogPath"
  ${If} $BilletExitCode != "0"
    ${If} ${Silent}
      DetailPrint "Silent mode: installer finished with exit code [$BilletExitCode] length $R0 - no pop-up shown, no Notepad opened. See the log at $LatestLogPath."
    ${ElseIf} $BilletExitCode == "timeout"
      MessageBox MB_ICONSTOP|MB_OK|MB_TOPMOST|MB_SETFOREGROUND "The Billet installer stopped responding (no finish after 30 minutes).$\r$\n$\r$\nPowerShell was still running, so it was stopped. Read the log at:$\r$\n$LatestLogPath$\r$\n$\r$\nThat log file ALWAYS exists now - Setup.exe writes it before PowerShell starts, so even a PowerShell launch failure leaves a record. The log will now open in Notepad by itself so you do not have to go find it. Fix what it says, then run Billet-MCP-Suite-Setup.exe again. It is safe to re-run. If you clicked Cancel instead, a file called install-cancelled.txt is in the same logs folder." /SD IDOK
      Call OpenInstallLog
    ${Else}
      MessageBox MB_ICONSTOP|MB_OK|MB_TOPMOST|MB_SETFOREGROUND "The Billet installer stopped (exit code [$BilletExitCode], length $R0).$\r$\n$\r$\nThis now only happens if you chose Abort at a failed step, or a failure you chose not to continue past. Setup will stop now instead of pretending it worked. Read the log at:$\r$\n$LatestLogPath$\r$\n$\r$\nThat log file ALWAYS exists now - Setup.exe writes it before PowerShell starts, so even a PowerShell launch failure leaves a record. The log will now open in Notepad by itself so you do not have to go find it. Fix what it says, then run Billet-MCP-Suite-Setup.exe again. It is safe to re-run. If you clicked Cancel instead, a file called install-cancelled.txt is in the same logs folder." /SD IDOK
      Call OpenInstallLog
    ${EndIf}
    Push "SETUP STOPPED (NSIS line 2152, ) - see the lines above in this log."
    Call AppendPreLaunchLog
    Abort
  ${EndIf}
  ; v1.3.8 NOTIFY-ON-STOP (Fast hard rule): if something stopped, stalled
  ; or timed out, Fast must be told - NEVER silently. The PID gate giving
  ; up is a stall: say so in a pop-up. Skipped steps are shown by
  ; ShowSkippedStepsBox (reads logs\skipped-steps.txt, written by the
  ; .ps1 on every exit path). Both are skipped in silent mode.
  ${If} $BilletPidGateGaveUp == "1"
    DetailPrint "PowerShell was still running 60 seconds after it said it finished - Setup continued anyway with the result it reported."
    ${IfNot} ${Silent}
      MessageBox MB_ICONEXCLAMATION|MB_OK|MB_TOPMOST|MB_SETFOREGROUND "PowerShell was still running 60 seconds after it said it had finished.$\r$\n$\r$\nSetup continued anyway with the result PowerShell reported (exit code $BilletExitCode). Nothing for you to do - but if the tray or server does not start, read the install log at $LatestLogPath and run this Setup.exe again. It is safe to re-run." /SD IDOK
    ${EndIf}
  ${EndIf}
  Call ShowSkippedStepsBox
  ; Belt and braces: even on exit 0, the tray files must be in $INSTDIR.
  ; (The old "0 +3" form here was INVERTED - it showed the failure box
  ; when the file EXISTS. Label jump, unambiguous.)
  IfFileExists "$INSTDIR\Billet-MCP-Pro-Tray.ps1" trayPs1Ok2 0
    MessageBox MB_ICONSTOP|MB_OK|MB_TOPMOST|MB_SETFOREGROUND "The installer finished but the tray app file is missing from $INSTDIR.$\r$\n$\r$\nCheck the install log at $LatestLogPath and run Billet-MCP-Suite-Setup.exe again." /SD IDOK
    Push "SETUP STOPPED (NSIS line 2171, ) - see the lines above in this log."
    Call AppendPreLaunchLog
    Abort
  trayPs1Ok2:

  ; Always clean up the broken v1.0.0 "Billet Pro Installer" shortcuts,
  ; whether or not Desktop / Start Menu are ticked this time. There is no
  ; Installer shortcut any more - Setup.exe is the only installer.
  Delete "$DESKTOP\Billet Pro Installer.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Billet Pro\Billet Pro Installer.lnk"
  ; Legacy cleanup (pre-rename): old "Resolve MCP" shortcuts / folder.
  Delete "$DESKTOP\Resolve MCP Installer.lnk"
  Delete "$DESKTOP\Resolve MCP Tray.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Resolve MCP Bridge\Resolve MCP Installer.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Resolve MCP Bridge\Resolve MCP Tray.lnk"
  ; The PowerShell installer creates tray shortcuts unconditionally when
  ; the tray is installed. Honour the options page: remove them again if
  ; the user unticked Desktop / Start Menu.
  ${IfNot} ${SectionIsSelected} ${SecDesktop}
    Delete "$DESKTOP\Billet MCP Suite Tray.lnk"
    Delete "$DESKTOP\Billet Pro Tray.lnk"  ; legacy name (pre-rename)
  ${EndIf}
  ${IfNot} ${SectionIsSelected} ${SecStartMenu}
    Delete "$SMPROGRAMS\Billet Pro Tray.lnk"
    Delete "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite\Billet MCP Suite Tray.lnk"
    Delete "$SMPROGRAMS\Billet Audio Works\Billet Pro\Billet Pro Tray.lnk"  ; legacy name (pre-rename)
  ${EndIf}
FunctionEnd

Function VerifyInstall
  Call GetLatestLogPath
  ; Files the install must have left in $INSTDIR.
  ; v1.3.4 ASK-DON'T-ABORT: same as the SecBridge tray checks - a missing
  ; file asks Abort / Retry / Ignore in interactive runs instead of
  ; silently Aborting a successful install. Silent runs log + Abort.
  IfFileExists "$INSTDIR\Install-Billet-MCP-Pro.ps1" verifyFilesOk 0
  verifyFilesMissing:
    Call GetLatestLogPath
    ${IfNot} ${Silent}
      MessageBox MB_ICONSTOP|MB_ABORTRETRYIGNORE|MB_TOPMOST|MB_SETFOREGROUND "Install failed: the installer file is missing from $INSTDIR.$\r$\n$\r$\nAbort = stop the install now. Retry = check for the file again. Ignore = continue anyway.$\r$\n$\r$\nCheck the install log at $LatestLogPath and run Billet-MCP-Suite-Setup.exe again." /SD IDIGNORE IDABORT verifyFilesAbort IDRETRY verifyFilesMissing
      ; Fall-through = Ignore (this makensis build only takes TWO return
      ; checks on MessageBox): continue with a logged warning.
      DetailPrint "WARNING: continuing without Install-Billet-MCP-Pro.ps1 in $INSTDIR (you chose Ignore)."
      Goto verifyFilesOk
      verifyFilesAbort:
        Push "SETUP STOPPED (NSIS line 2214, verifyFilesAbort) - see the lines above in this log."
        Call AppendPreLaunchLog
        Abort
    ${Else}
      DetailPrint "Silent mode: installer file missing from $INSTDIR - see $LatestLogPath."
      Push "SETUP STOPPED (NSIS line 2217, verifyFilesAbort) - see the lines above in this log."
      Call AppendPreLaunchLog
      Abort
    ${EndIf}
  verifyFilesOk:
  IfFileExists "$INSTDIR\Start-Billet-MCP-Pro.bat" verifyStarterOk 0
  verifyStarterMissing:
    Call GetLatestLogPath
    ${IfNot} ${Silent}
      MessageBox MB_ICONSTOP|MB_ABORTRETRYIGNORE|MB_TOPMOST|MB_SETFOREGROUND "Install failed: the Desktop starter is missing from $INSTDIR.$\r$\n$\r$\nAbort = stop the install now. Retry = check for the file again. Ignore = continue anyway.$\r$\n$\r$\nCheck the install log at $LatestLogPath and run Billet-MCP-Suite-Setup.exe again." /SD IDIGNORE IDABORT verifyStarterAbort IDRETRY verifyStarterMissing
      ; Fall-through = Ignore (see verifyFilesMissing note): continue logged.
      DetailPrint "WARNING: continuing without Start-Billet-MCP-Pro.bat in $INSTDIR (you chose Ignore)."
      Goto verifyStarterOk
      verifyStarterAbort:
        Push "SETUP STOPPED (NSIS line 2229, verifyStarterAbort) - see the lines above in this log."
        Call AppendPreLaunchLog
        Abort
    ${Else}
      DetailPrint "Silent mode: Desktop starter missing from $INSTDIR - see $LatestLogPath."
      Push "SETUP STOPPED (NSIS line 2232, verifyStarterAbort) - see the lines above in this log."
      Call AppendPreLaunchLog
      Abort
    ${EndIf}
  verifyStarterOk:
  ; v1.3.10 OVERLAY CHECK (Fast: "but i need installer to work"): when
  ; the Overlay section is ticked, its files must really be in
  ; $INSTDIR\overlay. Same Ask pattern as the tray files above - a
  ; genuinely missing overlay asks Abort / Retry / Ignore instead of
  ; passing silently to Finish.
  ; v1.3.14: the overlay check moved to Function VerifyOverlay, called at the END of SecOverlay - VerifyInstall runs
  ; inside the FIRST section, before SecOverlay has copied anything, so it always found the overlay 'missing' (a silent
  ; install stopped with exit 2 on a clean machine; interactive installs showed a false 'Install failed' box).
  DetailPrint "Verified: installer + tray + starter files are in $INSTDIR."
  ; Fixed token file (only expected when the Fixed token option is on).
  ${If} ${SectionIsSelected} ${SecFixedToken}
    IfFileExists "$LOCALAPPDATA\davinci-resolve-mcp\.mcp-token" verifyTokenOk 0
      MessageBox MB_ICONEXCLAMATION|MB_OK|MB_TOPMOST|MB_SETFOREGROUND "The fixed token file was NOT created ($LOCALAPPDATA\davinci-resolve-mcp\.mcp-token).$\r$\n$\r$\nThe tray will still work, but Muse will need a fresh token each start instead of connecting automatically. Check the install log at $LatestLogPath, or use Regenerate Token in the tray menu." /SD IDOK
      Goto verifyTokenDone
    verifyTokenOk:
    DetailPrint "Verified: fixed token file exists."
    verifyTokenDone:
  ${EndIf}
  ; Server responding on the configured bridge port (only expected when Start Now is on -
  ; otherwise the server is deliberately not started yet).
  ${If} ${SectionIsSelected} ${SecStartNow}
    DetailPrint "Checking the server on port $BilletBridgePort..."
    nsExec::ExecToLog '"$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -Command $\"if (Test-NetConnection -ComputerName 127.0.0.1 -Port $BilletBridgePort -InformationLevel Quiet) { exit 0 } else { exit 1 }$\"'
    Pop $R2
    ${If} $R2 == "0"
      DetailPrint "Verified: server is responding on port $BilletBridgePort."
    ${Else}
      MessageBox MB_ICONEXCLAMATION|MB_OK|MB_TOPMOST|MB_SETFOREGROUND "The server is NOT responding on port $BilletBridgePort yet.$\r$\n$\r$\nIt can take a few seconds to come up - right-click the tray icon > Show Status, then Test Connection. If it stays down, read the install log at:$\r$\n$LatestLogPath" /SD IDOK
    ${EndIf}
  ${Else}
    DetailPrint "Server not started yet (you unticked Start Now) - start it from the Billet MCP Suite Tray shortcut."
  ${EndIf}
FunctionEnd

Function VerifyOverlay
  Call GetLatestLogPath
  ${If} ${SectionIsSelected} ${SecOverlay}
    IfFileExists "$INSTDIR\overlay\billet_overlay.py" verifyOverlayOk 0
    verifyOverlayMissing:
      Call GetLatestLogPath
      ${IfNot} ${Silent}
        MessageBox MB_ICONSTOP|MB_ABORTRETRYIGNORE|MB_TOPMOST|MB_SETFOREGROUND "Install failed: the Billet Overlay files are missing from $INSTDIR\overlay (Billet Overlay section was ticked).$\r$\n$\r$\nAbort = stop the install now. Retry = check for the files again. Ignore = continue anyway (the tray 'Floating tachometer' entry will say it is not installed).$\r$\n$\r$\nCheck the install log at $LatestLogPath and run Billet-MCP-Suite-Setup.exe again." /SD IDIGNORE IDABORT verifyOverlayAbort IDRETRY verifyOverlayMissing
        DetailPrint "WARNING: continuing without the Billet Overlay files in $INSTDIR\overlay (you chose Ignore) - the tray Floating tachometer entry will say it is not installed."
        Goto verifyOverlayOk
        verifyOverlayAbort:
          Push "SETUP STOPPED (NSIS line 2249, verifyOverlayAbort) - see the lines above in this log."
          Call AppendPreLaunchLog
          Abort
      ${Else}
        DetailPrint "Silent mode: Billet Overlay files missing from $INSTDIR\overlay - see $LatestLogPath."
        Push "SETUP STOPPED (NSIS line 2252, verifyOverlayAbort) - see the lines above in this log."
        Call AppendPreLaunchLog
        Abort
      ${EndIf}
    verifyOverlayOk:
    DetailPrint "Verified: Billet Overlay files are in $INSTDIR\overlay."
  ${EndIf}
FunctionEnd

; FINISH PAGE START FUNCTIONS (v1.3.0, both boxes CHECKED by default).
; Called by MUI only when the matching box is ticked on the finish page.
; Each one Execs Start-After-Install.ps1 (hidden PowerShell, -NonInteractive)
; and returns at once - Exec does not wait, so Finish never hangs here.
; The helper never throws, never shows a pop-up, and logs everything to
; logs\finish-start.log. If the component was not ticked, the helper
; logs "not installed, skipped" and exits 0. Silent mode never reaches
; this page, so neither starts in /S runs.
Function StartRemoteControlAfterInstall
  ; AUDIT FIX: 64-bit PowerShell via Sysnative (32-bit NSIS $SYSDIR is SysWOW64, like RunBridgeSetup) - $SYSDIR alone would launch the 32-bit host.
  ${If} ${SectionIsSelected} ${SecRemoteControl}
    StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
    ${IfNot} ${FileExists} $R2
      StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
    ${EndIf}
    ExecWait '"$R2" -STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\Start-After-Install.ps1" -StartRemote -NonInteractive'
  ${EndIf}
FunctionEnd
Function StartServerAfterInstall
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
  ${EndIf}
  ExecWait '"$R2" -STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\Start-After-Install.ps1" -StartServer -NonInteractive'
FunctionEnd

; SILENT START (v1.3.1, Fast: fix the silent /S gap - silent installs skipped
; Remote Control + server because the finish page never shows).
; In /S runs this runs instead of the finish-page functions, with the SAME
; defaults as interactive (both ON). Flags on the Setup.exe command line:
;   Setup.exe /S                     = start both (default)
;   Setup.exe /S /NoStart            = start neither
;   Setup.exe /S /StartRemote        = start Remote Control only
;   Setup.exe /S /StartServer        = start the server only
;   Setup.exe /S /NoStart /StartRemote = start Remote Control only
; (a specific /Start* flag wins over a generic /NoStart). Only starts a
; part that was ticked on the Components page; the helper logs "not
; installed, skipped" and exits 0 otherwise. Never hangs, never fails
; the install - everything is logged to logs\finish-start.log.
Function StartAfterInstallSilent
  StrCpy $R7 1
  StrCpy $R8 1
  ${GetOptions} $CMDLINE "/NoStart" $R9
  ${IfNot} ${Errors}
    StrCpy $R7 0
    StrCpy $R8 0
  ${EndIf}
  ${GetOptions} $CMDLINE "/StartRemote" $R9
  ${IfNot} ${Errors}
    StrCpy $R7 1
  ${EndIf}
  ${GetOptions} $CMDLINE "/StartServer" $R9
  ${IfNot} ${Errors}
    StrCpy $R8 1
  ${EndIf}
  StrCpy $R2 "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
  ${IfNot} ${FileExists} $R2
    StrCpy $R2 "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
  ${EndIf}
  ${If} $R7 == "1"
    ${If} ${SectionIsSelected} ${SecRemoteControl}
      DetailPrint "Silent mode: starting Billet MCP Suite Remote Control after install (default ON - /NoStart to skip)."
      ExecWait '"$R2" -STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\Start-After-Install.ps1" -StartRemote -NonInteractive -Silent'
    ${Else}
      DetailPrint "Silent mode: Remote Control not ticked - not started."
    ${EndIf}
  ${Else}
    DetailPrint "Silent mode: Remote Control start skipped (/NoStart)."
  ${EndIf}
  ${If} $R8 == "1"
    DetailPrint "Silent mode: starting the server after install (default ON - /NoStart to skip)."
    ExecWait '"$R2" -STA -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\Start-After-Install.ps1" -StartServer -NonInteractive -Silent'
  ${Else}
    DetailPrint "Silent mode: server start skipped (/NoStart)."
  ${EndIf}
FunctionEnd

; ---------------- Descriptions (Components page) ----------------
!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${SecBridge} "The bridge itself: installs the files and runs the Billet installer, which pulls Python 3.12 and Node.js LTS only if they are missing, and runs the bridge setup only if it is not already installed. Required."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecDeps} "Smart dependencies (no size - only downloads what is missing): Python 3.12, Node 26 LTS, FFmpeg, VC++ Redist, .NET 8 Desktop Runtime, Blender (if ticked), ComfyUI (if ticked), OBS (if ticked), Spotify (if ticked). Already installed and new enough = skipped. No internet? It keeps going and writes manual-downloads.txt with the official links. Studio / LUNA / Pro Tools / Adobe are never auto-downloaded."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecFixedToken} "Recommended. Generates ONE strong token on first install and reuses it every start, so Muse connects automatically. Send it to Muse once from the tray status window. If unticked, the server makes a new token every start and you must send the fresh one each time."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecTray} "The system tray app: runs the server in the background with no console window at all (shortcuts launch hidden powershell.exe directly). Right-click the tray icon for Start / Stop / Restart / Restart Server (use fixed token) / Show Token / Open Latest Log / Regenerate Token. Left-click shows the status window (Test Connection, token, version, server PID)."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecDesktop} "Puts one Billet MCP Suite Tray shortcut on your Desktop. No Installer shortcut - the only installer is Billet-MCP-Suite-Setup.exe."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecStartMenu} "Puts Billet Audio Works > Billet MCP Suite shortcuts in the Start Menu, including Uninstall."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecStartup} "Starts the tray app (and the server) automatically when Windows starts."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecStartNow} "Starts the tray app and the server during install. The finish page also has a Start the server box (checked by default) - either one starts it, so untick BOTH if you do not want the server started yet."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecOverlay} "Billet Overlay v1.0.0 (about 120 KB): a small draggable floating 3D tachometer - GPU usage on a real 3D Billet Dial gauge, CPU and RAM numbers, and the same background-activity line the tray icon lights up for. Launched from the tray menu (Floating tachometer) or the Start Menu shortcut. Needs Python 3.10+ with tkinter; if it is missing the launcher says so plainly with the official download link."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecRemoteControl} "Billet MCP Suite Remote Control v0.8.0 (about 50 KB): click agent + live screen on port 8002, Tailscale only, STANDALONE - works on its own, no gateway needed; when the gateway IS installed it shares the same fixed token. Muse can click installer windows and Studio and see the screen as near-live stills (1-5 fps, not true video). OFF BY DEFAULT - installing it does NOT start it; turn it on from the tray or Start Menu only when Fast wants Muse testing, turn it off when he does not. Every command is logged to remote-audit.log. Kill Switch kills it instantly. Built and unit-tested on Linux (14 tests); needs a live Windows test on the tower."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecVirtualDisplay} "Virtual display driver (free, VirtualDrivers Virtual Display Driver, MIT, SignPath-signed): keeps a screen alive when the monitor is off, so Remote Control screenshots do not go black. OFF BY DEFAULT - it is a driver and needs admin, so tick it knowingly. Downloads the driver-only package from the official GitHub release at install time (no driver binary bundled), verifies its signature, installs it and verifies the virtual display reports OK. If it fails, the install keeps going and the log names the real reason; retry from the tray 'Install virtual display driver'. Fallbacks (USBMMIdd, HDMI dummy plug) are in mcp\bridges\virtual-display\README-Virtual-Display.md. Needs a live Windows test on the tower."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecBilletMCPPro} "Billet MCP Gateway v0.8.0, 202 tools (about 110 KB): one endpoint on port 8001 so Muse can drive Studio + Blender + ComfyUI + OBS + Spotify + After Effects + Photoshop + Pro Tools + Ableton Live + LUNA + FL Studio + Premiere Pro from the tower. Fixed token, Tailscale only. OBS, Spotify, After Effects, Photoshop, Pro Tools, Ableton Live, LUNA, FL Studio and Premiere Pro have their own tickable sections below; all nine are built and mock-tested and need a live Windows test with the app open. Start it with mcp\Start-Billet-MCP.ps1 on the tower."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecProTools} "Pro Tools bridge (about 20 KB): installs the PTSL bridge (billet_ptsl_bridge.py), the stub generator and the setup doc, finds ProTools.exe generally, and installs grpcio + grpcio-tools into the tower Python. Still needed, once: free Avid signup at developer.avid.com/scripting, install the PTSL certificate, generate the stubs from the SDK. Pro Tools is never downloaded. Built and mock-tested; needs a live Windows test with Pro Tools open. Launch Pro Tools as admin every time (tray: Launch app as admin, or the Start Menu Launch Pro Tools as admin shortcut the installer creates) - WinError 740 otherwise."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecAbleton} "Ableton Live bridge (about 16 KB): installs the BilletMCPGateway Remote Script (device_BilletMCPGateway.py) into the User Library Remote Scripts folder and verifies the copy. Still needed, in Live: Preferences > Link, Tempo & MIDI > Control Surface > pick BilletMCPGateway, then restart Live. Live is never downloaded. Built and mock-tested; needs a live Windows test with Live open."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecFLStudio} "FL Studio bridge (about 16 KB): installs the BilletMCPGateway device script (device_BilletMCPGateway.py) into FL Studio's Settings\Hardware\BilletMCPGateway folder and the Piano Roll script (Billet_PianoRoll.pyscript) into Settings\Piano roll scripts\, verifies both copies, and tries winget for loopMIDI (the free virtual MIDI port). Still needed, in FL Studio: open loopMIDI, create a port named 'FL MCP' and leave loopMIDI running; Options > MIDI settings - enable the 'FL MCP' port and set its Controller type to BilletMCPGateway; restart FL Studio. FL Studio is never downloaded. Built and mock-tested; needs a live Windows test with FL Studio open."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecPremiere} "Premiere Pro bridge (about 16 KB): installs the Billet Premiere CEP panel into %APPDATA%\Adobe\CEP\extensions\com.billetaudioworks.premiere\ and sets PlayerDebugMode for CSXS.9 through CSXS.13 (CC 2018 / CC 2019 on the tower). Still needed, in Premiere Pro: restart Premiere, open a project, then Window > Extensions > Billet Premiere. Adobe apps are never downloaded. Built and mock-tested; needs a live Windows test with Premiere Pro open."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecBlenderAddon} "Blender MCP add-on (about 16 KB + install scripts): socket add-on for Blender 4.0+ (4.3 / 5.3 on the tower). The installer installs it into every Blender version, enables it and verifies it - no manual steps in Blender. Open Blender and its 127.0.0.1:9877 server starts itself."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecComfyUI} "ComfyUI: copies the port-fix script and runs it, so Comfy Desktop stops defaulting to port 8000 (Billet MCP Suite) and uses 8188 instead - no more 'Port already in use' popup, never kills pythonw.exe. Records that the gateway should connect to ComfyUI on 127.0.0.1:8188. ComfyUI itself is already on the tower. Confirm checkpoint names with comfyui_list_models - never guess them."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecOBS} "OBS Studio (about 40 KB): installs the obs-websocket v5 bridge files and downloads OBS itself from the official source only if it is missing (winget OBSProject.OBSStudio). Still needed, in OBS: Tools > WebSocket Server Settings, enable the server, port 4455, set a password (the gateway reads it from OBS's own config file). Built and mock-tested; needs a live Windows test with OBS open."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecSpotify} "Spotify (about 50 KB): installs the Web API bridge files and downloads the Spotify desktop app from the official source only if it is missing (winget SpotifyAB.SpotifyMusic). Still needed: Spotify Premium for playback, plus a Spotify developer app and the one-time OAuth (run mcp\\bridges\\spotify\\spotify_auth.py on the tower). Built and mock-tested; needs a live Windows test with a real account."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecAfterFX} "After Effects bridge (about 16 KB): installs the ExtendScript bridge (.jsx), the COM runner and the aerender wrapper, and finds AfterFX.exe generally (CC 2019 on the tower). Still needed, in After Effects: Edit > Preferences > Scripting & Expressions > turn ON 'Allow Scripts to Write Files and Access Network'. Adobe apps are never downloaded. Built and mock-tested; needs a live Windows test with After Effects open."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecPhotoshop} "Photoshop bridge (about 16 KB): installs the ExtendScript bridge (.jsx), the COM runner and the UXP bridge (.psjs), and finds Photoshop.exe generally (2023 on the tower). No in-app step for most tools - just open Photoshop. Generative Fill only: load billet_photoshop_uxp.psjs in the UXP Developer Tool, plus Creative Cloud sign-in and Firefly credits. Adobe apps are never downloaded. Built and mock-tested; needs a live Windows test with Photoshop open."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecLUNA} "LUNA Bridge (about 2.6 MB): installs the Billet LUNA Bridge Add On panel and the Node bridge server (127.0.0.1:8790, gateway only) for LUNA 3.1.2+ (3.1.2.4699 on the tower). The UA LUNA Builder SDK is already on the tower - it is detected, never downloaded again - and the Add On is installed into LUNA's Add Ons folder. Still needed, on the tower: open LUNA and check Add Ons > Windows > Billet LUNA Bridge, then run mcp\\bridges\\luna\\Start-Billet-LUNA-Bridge.ps1. LUNA is never downloaded. Built and MockEngine-tested (13/13 tests); render/export to completion needs a live Windows test with LUNA open."
!insertmacro MUI_FUNCTION_DESCRIPTION_END

; ---------------- Uninstaller ----------------
; Same menu as the installer: tick what to remove. Only components
; that were installed are pre-ticked (HKCU\Software\Billet Audio
; Works\Billet Pro\Components; an old install with no
; record pre-ticks everything, as before). The server is stopped
; first (in unSecBridge, which is required). The bridge folder and
; the fixed token are asked about separately, default No. Studio
; projects are NEVER touched.
Section "un.Billet MCP Suite (required)" unSecBridge
  SectionIn RO
  ; 1. Stop the server and the tray app first.
  DetailPrint "Stopping the Billet MCP Suite server..."
  nsExec::ExecToLog '"$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\Stop-Billet-MCP-Pro.ps1"'
  ; Take the Defender exclusions back out if this install added them and no other Billet product still needs them.
  IfFileExists "$INSTDIR\Billet-Remove-Exclusions.ps1" 0 +3
    nsExec::ExecToLog '"$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\Billet-Remove-Exclusions.ps1" -Uninstalling ResolveMCPBridge'
    Pop $0
  Delete "$INSTDIR\Billet-Remove-Exclusions.ps1"

  ; 2. Remove the downloaded bridge folder? Default: NO.
  MessageBox MB_YESNO|MB_DEFBUTTON2|MB_ICONQUESTION|MB_TOPMOST|MB_SETFOREGROUND "Also remove the downloaded Billet MCP Suite bridge folder?$\n$\n($LOCALAPPDATA\davinci-resolve-mcp)$\n$\nChoose No to keep it, so reinstalling is fast. Your Studio projects are never touched either way." /SD IDNO IDYES removeBridge IDNO keepBridge
  removeBridge:
    RMDir /r "$LOCALAPPDATA\davinci-resolve-mcp"
    ; PITFALL (v1.2.7 audit): the bridge repair (v1.2.5) renames partial
    ; folders to davinci-resolve-mcp.old-<timestamp> - siblings of the
    ; bridge folder, so removing only davinci-resolve-mcp left them
    ; behind forever. Remove them too when the user chose to remove
    ; the bridge folder. (FindFirst loop: RMDir takes no wildcard.)
    FindFirst $0 $1 "$LOCALAPPDATA\davinci-resolve-mcp.old-*"
    oldLoop:
      ${If} $1 == ""
        Goto oldDone
      ${EndIf}
      RMDir /r "$LOCALAPPDATA\$1"
      FindNext $0 $1
      Goto oldLoop
    oldDone:
    FindClose $0
    Goto doneBridge
  keepBridge:
  doneBridge:

  ; 3. Remove installed files, registry, and the install folder.
  Delete "$INSTDIR\Install-Billet-MCP-Pro.ps1"
  Delete "$INSTDIR\Billet-MCP-Pro-Tray.ps1"
  Delete "$INSTDIR\Billet-Cleanup.ps1"
  Delete "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite\Clean Up Billet MCP Suite.lnk"
  Delete "$INSTDIR\Start-Billet-MCP-Pro-Tray.bat"
  Delete "$INSTDIR\Start-Billet-MCP-Pro-Tray.vbs"
  Delete "$INSTDIR\Start-Billet-MCP-Pro.bat"
  Delete "$INSTDIR\Stop-Billet-MCP-Pro.ps1"
  Delete "$INSTDIR\BilletAudioWorks-License.txt"
  Delete "$INSTDIR\README-Billet-MCP-Pro-Installer.md"
  Delete "$INSTDIR\install.log"
  RMDir /r "$INSTDIR\bundled"  ; v1.3.14: bundled FFmpeg zip + pinned bridge package
  Delete "$DESKTOP\Billet MCP Pro Tray.lnk"  ; pre-rename shortcuts (1.3.13 and older)
  Delete "$SMSTARTUP\Billet MCP Pro Tray.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Billet MCP Pro Remote Control.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Billet MCP Pro\*.lnk"
  RMDir "$SMPROGRAMS\Billet Audio Works\Billet MCP Pro"
  Delete "$INSTDIR\install-latest.txt"
  RMDir /r "$INSTDIR\overlay"
  Delete "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite\Billet Overlay (floating tachometer).lnk"
  Delete "$INSTDIR\logs\install-*.log"
  Delete "$INSTDIR\logs\install-latest.txt"
  Delete "$INSTDIR\logs\install-latest.log"
  Delete "$INSTDIR\logs\install-cancelled.txt"
  Delete "$INSTDIR\logs\install-progress.txt"
  Delete "$LOCALAPPDATA\davinci-resolve-mcp\logs\tray.pid"
  RMDir "$INSTDIR\logs"
  Delete "$INSTDIR\branding\welcome.bmp"
  Delete "$INSTDIR\branding\header.bmp"
  Delete "$INSTDIR\branding\hero.jpg"
  Delete "$INSTDIR\branding\hero-banner.jpg"
  Delete "$INSTDIR\branding\billet.ico"
  RMDir "$INSTDIR\branding"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ResolveMCPBridge"
  DeleteRegKey HKCU "Software\Billet Audio Works\Billet Pro"
  DeleteRegKey HKCU "Software\Billet Audio Works\Billet MCP Gateway"
  DeleteRegKey HKCU "Software\Billet Audio Works\Billet MCP Suite"  ; legacy key written by v1.3.5 and earlier
  Delete "$INSTDIR\uninstall.exe"
  RMDir "$INSTDIR"
  RMDir "$LOCALAPPDATA\Billet Audio Works"
SectionEnd

Section "un.Fixed token" unSecFixedToken
  ; Only asked when the token file still exists (if the bridge folder
  ; was removed above, the token went with it). Default: NO, so a
  ; reinstall keeps the same token and Muse still connects.
  IfFileExists "$LOCALAPPDATA\davinci-resolve-mcp\.mcp-token" 0 doneToken
  MessageBox MB_YESNO|MB_DEFBUTTON2|MB_ICONQUESTION|MB_TOPMOST|MB_SETFOREGROUND "Also delete the fixed token file?$\n$\nIf you delete it, Muse will need a new token sent once after reinstall. Choose No to keep the same token." /SD IDNO IDYES delToken IDNO doneToken
  delToken:
    Delete "$LOCALAPPDATA\davinci-resolve-mcp\.mcp-token"
  doneToken:
SectionEnd

Section "un.System Tray App" unSecTray
  Delete "$DESKTOP\Billet MCP Suite Tray.lnk"
  Delete "$DESKTOP\Billet Pro Tray.lnk"  ; legacy name (pre-rename)
  Delete "$DESKTOP\Billet Pro Installer.lnk"
  ; Legacy cleanup (pre-rename): old "Resolve MCP" shortcuts / folder.
  Delete "$DESKTOP\Resolve MCP Tray.lnk"
  Delete "$DESKTOP\Resolve MCP Installer.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Resolve MCP Bridge\Resolve MCP Tray.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Resolve MCP Bridge\Resolve MCP Installer.lnk"
  RMDir "$SMPROGRAMS\Billet Audio Works\Resolve MCP Bridge"
  Delete "$DESKTOP\Start-Billet-MCP-Pro.bat"
  Delete "$DESKTOP\Start-Billet-Pro.bat"  ; legacy name (pre-rename)
  Delete "$SMPROGRAMS\Billet Pro Tray.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite\Billet MCP Suite Tray.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Billet Pro\Billet Pro Tray.lnk"  ; legacy name (pre-rename)
  Delete "$SMPROGRAMS\Billet Audio Works\Billet Pro\Billet Pro Installer.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite\Uninstall Billet MCP Suite.lnk"
  Delete "$SMPROGRAMS\Billet Audio Works\Billet Pro\Uninstall Billet Pro.lnk"  ; legacy name (pre-rename)
  Delete "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite\*.lnk"
  RMDir "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite"
  RMDir "$SMPROGRAMS\Billet Audio Works\Billet Pro"  ; legacy folder (pre-rename)
  RMDir "$SMPROGRAMS\Billet Audio Works"
  Delete "$SMSTARTUP\Billet MCP Suite Tray.lnk"
  Delete "$SMSTARTUP\Billet Pro Tray.lnk"  ; legacy name (pre-rename)
SectionEnd

Section "un.Billet MCP Gateway" unSecBilletMCPPro
  Delete "$INSTDIR\mcp\billet_mcp_server.py"
  Delete "$INSTDIR\mcp\billet_platform.py"
  Delete "$INSTDIR\mcp\billet_mcp_config.json"
  Delete "$INSTDIR\mcp\tools.json"
  Delete "$INSTDIR\mcp\Start-Billet-MCP.ps1"
  Delete "$INSTDIR\mcp\README.md"
  Delete "$INSTDIR\mcp\FUSION.md"
  Delete "$INSTDIR\mcp\INSTRUCTIONS.md"
  Delete "$INSTDIR\mcp\ALL_APPS.md"
  Delete "$INSTDIR\mcp\adobe_ffmpeg_tools.json"
  Delete "$INSTDIR\mcp\daw_obs_spotify_comfy_tools.json"
  Delete "$INSTDIR\mcp\fusion_resolve_tools.json"
  Delete "$INSTDIR\mcp\Billet-Dependencies.ps1"
  RMDir /r "$INSTDIR\mcp\bridges"
  RMDir /r "$INSTDIR\mcp\__pycache__"
  Delete "$INSTDIR\mcp\activity.json"
  RMDir "$INSTDIR\mcp"
  RMDir "$INSTDIR"
SectionEnd

Section "un.Billet MCP Suite Remote Control" unSecRemoteControl
  Delete "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite Remote Control.lnk"
  Delete "$INSTDIR\mcp\remote\billet_remote_server.py"
  Delete "$INSTDIR\mcp\remote\billet_remote_screenshot.ps1"
  Delete "$INSTDIR\mcp\remote\billet_remote_click.ps1"
  Delete "$INSTDIR\mcp\remote\Start-Billet-MCP-Remote.ps1"
  Delete "$INSTDIR\mcp\remote\Stop-Billet-MCP-Remote.ps1"
  Delete "$INSTDIR\mcp\remote\test_billet_remote.py"
  Delete "$INSTDIR\mcp\remote\README-Billet-MCP-Pro-Remote-Control.md"
  RMDir "$INSTDIR\mcp\remote"
SectionEnd

Section "un.Virtual display driver" unSecVirtualDisplay
  ; v1.3.5: run the uninstall script FIRST (removes the device node
  ; + driver package) while it still exists, then delete the shipped
  ; copies. Best effort only - a non-zero exit is ignored. The real
  ; monitor, GPU driver and projects are never touched.
  nsExec::ExecToLog '"$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\mcp\bridges\virtual-display\Uninstall-Billet-Virtual-Display.ps1"'
  Pop $R1
  Delete "$INSTDIR\mcp\bridges\virtual-display\Install-Billet-Virtual-Display.ps1"
  Delete "$INSTDIR\mcp\bridges\virtual-display\Uninstall-Billet-Virtual-Display.ps1"
  Delete "$INSTDIR\mcp\bridges\virtual-display\vdd_device.cs"
  Delete "$INSTDIR\mcp\bridges\virtual-display\README-Virtual-Display.md"
  RMDir "$INSTDIR\mcp\bridges\virtual-display"
SectionEnd

Section "un.Blender MCP add-on" unSecBlenderAddon
  ; v1.3.5: remove the add-on from Blender's user addons folders FIRST
  ; (all versions) + the startup safety net, while the uninstall script
  ; still exists. Blender itself, the 3D Library and .blend files are
  ; never touched. Best effort only - a non-zero exit is ignored.
  nsExec::ExecToLog '"$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\mcp\Uninstall-Billet-Blender-Addon.ps1"'
  Pop $R1
  Delete "$INSTDIR\mcp\billet_blender_addon.py"
  Delete "$INSTDIR\mcp\billet_mcp_startup.py"
  Delete "$INSTDIR\mcp\Install-Billet-Blender-Addon.ps1"
  Delete "$INSTDIR\mcp\Uninstall-Billet-Blender-Addon.ps1"
  Delete "$INSTDIR\mcp\test_billet_mcp.py"
  RMDir "$INSTDIR\mcp"
  RMDir "$INSTDIR"
SectionEnd

Section "un.ComfyUI" unSecComfyUI
  ; No files of its own - just the registry flag. ComfyUI itself is
  ; never uninstalled by this (it is Fast's own install).
  DeleteRegValue HKCU "Software\Billet Audio Works\Billet Pro" "ComfyUI"
SectionEnd

Section "un.After Effects bridge" unSecAfterFX
  Delete "$INSTDIR\mcp\bridges\aftereffects\billet_ae_bridge.jsx"
  Delete "$INSTDIR\mcp\bridges\aftereffects\run_ae_bridge.ps1"
  Delete "$INSTDIR\mcp\bridges\aftereffects\aerender_run.ps1"
  Delete "$INSTDIR\mcp\bridges\aftereffects\Install-Billet-AE-Bridge.ps1"
  RMDir "$INSTDIR\mcp\bridges\aftereffects"
  Delete "$LOCALAPPDATA\Billet Audio Works\MCP\scripts\Repair-Billet-Bridge-Venv.ps1"
  Delete "$LOCALAPPDATA\Billet Audio Works\MCP\scripts\aftereffects\billet_ae_bridge.jsx"
  Delete "$LOCALAPPDATA\Billet Audio Works\MCP\scripts\aftereffects\run_ae_bridge.ps1"
  Delete "$LOCALAPPDATA\Billet Audio Works\MCP\scripts\aftereffects\aerender_run.ps1"
  Delete "$LOCALAPPDATA\Billet Audio Works\MCP\scripts\aftereffects\Install-Billet-AE-Bridge.ps1"
  RMDir "$LOCALAPPDATA\Billet Audio Works\MCP\scripts\aftereffects"
  DeleteRegValue HKCU "Software\Billet Audio Works\Billet Pro" "AfterFX"
SectionEnd

Section "un.Photoshop bridge" unSecPhotoshop
  Delete "$INSTDIR\mcp\bridges\photoshop\billet_photoshop_bridge.jsx"
  Delete "$INSTDIR\mcp\bridges\photoshop\run_photoshop_bridge.ps1"
  Delete "$INSTDIR\mcp\bridges\photoshop\billet_photoshop_uxp.psjs"
  Delete "$INSTDIR\mcp\bridges\photoshop\Install-Billet-Photoshop-Bridge.ps1"
  RMDir "$INSTDIR\mcp\bridges\photoshop"
  Delete "$LOCALAPPDATA\Billet Audio Works\MCP\scripts\photoshop\billet_photoshop_bridge.jsx"
  Delete "$LOCALAPPDATA\Billet Audio Works\MCP\scripts\photoshop\run_photoshop_bridge.ps1"
  Delete "$LOCALAPPDATA\Billet Audio Works\MCP\scripts\photoshop\billet_photoshop_uxp.psjs"
  Delete "$LOCALAPPDATA\Billet Audio Works\MCP\scripts\photoshop\Install-Billet-Photoshop-Bridge.ps1"
  RMDir "$LOCALAPPDATA\Billet Audio Works\MCP\scripts\photoshop"
  DeleteRegValue HKCU "Software\Billet Audio Works\Billet Pro" "Photoshop"
SectionEnd

Section "un.LUNA Bridge" unSecLUNA
  ; Bridge files only - LUNA itself and the SDK are never uninstalled
  ; by this. The Add On installed into LUNA's Add Ons folder is also
  ; removed (it is Billet's own Add On, not Fast's work). LUNA sessions
  ; and exports are never touched.
  Delete "$INSTDIR\mcp\bridges\luna\manifest.json"
  Delete "$INSTDIR\mcp\bridges\luna\index.html"
  Delete "$INSTDIR\mcp\bridges\luna\logic.js"
  Delete "$INSTDIR\mcp\bridges\luna\main.js"
  Delete "$INSTDIR\mcp\bridges\luna\luna_tools_spec.json"
  Delete "$INSTDIR\mcp\bridges\luna\README-Billet-LUNA-Bridge.md"
  Delete "$INSTDIR\mcp\bridges\luna\package.json"
  Delete "$INSTDIR\mcp\bridges\luna\Start-Billet-LUNA-Bridge.ps1"
  Delete "$INSTDIR\mcp\bridges\luna\Install-Billet-LUNA-Addon.ps1"
  Delete "$INSTDIR\mcp\bridges\luna\Build-Billet-LUNA-Addon.ps1"
  Delete "$INSTDIR\mcp\bridges\luna\tests\billet-luna.test.js"
  Delete "$INSTDIR\mcp\bridges\luna\vendor\luna.global.js"
  Delete "$INSTDIR\mcp\bridges\luna\vendor\LICENSE-UA-SDK.txt"
  Delete "$INSTDIR\mcp\bridges\luna\vendor\NOTICE-UA-SDK.txt"
  Delete "$INSTDIR\mcp\bridges\luna\server\luna-bridge-server.mjs"
  Delete "$INSTDIR\mcp\bridges\luna\server\vendor-sdk\index.js"
  Delete "$INSTDIR\mcp\bridges\luna\server\vendor-sdk\index.d.ts"
  RMDir "$INSTDIR\mcp\bridges\luna\server\vendor-sdk"
  RMDir "$INSTDIR\mcp\bridges\luna\server"
  RMDir "$INSTDIR\mcp\bridges\luna\vendor"
  RMDir "$INSTDIR\mcp\bridges\luna\tests"
  RMDir "$INSTDIR\mcp\bridges\luna"
  ; LUNA's Add Ons folder lives under ProgramData (no NSIS built-in
  ; for it - read it from the environment).
  ReadEnvStr $R0 "ProgramData"
  RMDir /r "$R0\Universal Audio\LUNA\Add Ons\Billet-LUNA-Bridge"
  Delete "$R0\Universal Audio\LUNA\Add Ons\Billet-LUNA-Bridge.lunaaddon"
  DeleteRegValue HKCU "Software\Billet Audio Works\Billet Pro" "LUNA"
SectionEnd

Section "un.FL Studio bridge" unSecFLStudio
  ; Bridge files only - FL Studio itself and loopMIDI are never
  ; uninstalled by this (loopMIDI is a separate free download).
  Delete "$INSTDIR\mcp\bridges\flstudio\device_BilletMCPGateway.py"
  Delete "$INSTDIR\mcp\bridges\flstudio\Billet_PianoRoll.pyscript"
  Delete "$INSTDIR\mcp\bridges\flstudio\LOOPMIDI_SETUP.md"
  Delete "$INSTDIR\mcp\bridges\flstudio\Install-Billet-FL-Bridge.ps1"
  RMDir "$INSTDIR\mcp\bridges\flstudio"
  ; The two scripts copied into FL's user-data folder (Documents and
  ; the OneDrive Documents variant, if that is where FL lives).
  Delete "$DOCUMENTS\Image-Line\FL Studio\Settings\Hardware\BilletMCPGateway\device_BilletMCPGateway.py"
  Delete "$DOCUMENTS\Image-Line\FL Studio\Settings\Hardware\BilletMCPPro\device_BilletMCPPro.py" ; legacy name (pre-rename)
  RMDir "$DOCUMENTS\Image-Line\FL Studio\Settings\Hardware\BilletMCPPro" ; legacy name (pre-rename)
  RMDir "$DOCUMENTS\Image-Line\FL Studio\Settings\Hardware\BilletMCPGateway"
  Delete "$DOCUMENTS\Image-Line\FL Studio\Settings\Piano roll scripts\Billet_PianoRoll.pyscript"
  Delete "$PROFILE\OneDrive\Documents\Image-Line\FL Studio\Settings\Hardware\BilletMCPGateway\device_BilletMCPGateway.py"
  Delete "$PROFILE\OneDrive\Documents\Image-Line\FL Studio\Settings\Hardware\BilletMCPPro\device_BilletMCPPro.py" ; legacy name (pre-rename)
  RMDir "$PROFILE\OneDrive\Documents\Image-Line\FL Studio\Settings\Hardware\BilletMCPPro" ; legacy name (pre-rename)
  RMDir "$PROFILE\OneDrive\Documents\Image-Line\FL Studio\Settings\Hardware\BilletMCPGateway"
  Delete "$PROFILE\OneDrive\Documents\Image-Line\FL Studio\Settings\Piano roll scripts\Billet_PianoRoll.pyscript"
  DeleteRegValue HKCU "Software\Billet Audio Works\Billet Pro" "FLStudio"
SectionEnd

Section "un.Premiere Pro bridge" unSecPremiere
  ; Bridge files only - Premiere Pro itself is never uninstalled by
  ; this. The PlayerDebugMode keys are left alone (harmless, and
  ; other unsigned CEP panels may rely on them).
  Delete "$INSTDIR\mcp\bridges\premiere\billet_premiere_bridge.jsx"
  Delete "$INSTDIR\mcp\bridges\premiere\CEP_INSTALL.md"
  Delete "$INSTDIR\mcp\bridges\premiere\UXP_MIGRATION.md"
  Delete "$INSTDIR\mcp\bridges\premiere\Install-Billet-Premiere-Bridge.ps1"
  RMDir /r "$INSTDIR\mcp\bridges\premiere\BilletPremierePanel"
  RMDir "$INSTDIR\mcp\bridges\premiere"
  RMDir /r "$APPDATA\Adobe\CEP\extensions\com.billetaudioworks.premiere"
  DeleteRegValue HKCU "Software\Billet Audio Works\Billet Pro" "Premiere"
SectionEnd

Section "un.OBS Studio" unSecOBS
  ; Bridge files only - OBS itself is never uninstalled by this
  ; (it is Fast's own install, or was downloaded by the installer).
  Delete "$INSTDIR\mcp\bridges\obs\obs_client.py"
  Delete "$INSTDIR\mcp\bridges\obs\OBS_SETUP.md"
  Delete "$INSTDIR\mcp\bridges\obs\test_obs_client.py"
  RMDir "$INSTDIR\mcp\bridges\obs"
  DeleteRegValue HKCU "Software\Billet Audio Works\Billet Pro" "OBS"
SectionEnd

Section "un.Spotify" unSecSpotify
  ; Bridge files only - the Spotify desktop app is never uninstalled
  ; by this. The OAuth tokens stay put, so a reinstall keeps working
  ; without logging in again.
  Delete "$INSTDIR\mcp\bridges\spotify\spotify_client.py"
  Delete "$INSTDIR\mcp\bridges\spotify\spotify_auth.py"
  Delete "$INSTDIR\mcp\bridges\spotify\spotify_oauth_setup.md"
  Delete "$INSTDIR\mcp\bridges\spotify\test_spotify_client.py"
  RMDir "$INSTDIR\mcp\bridges\spotify"
  DeleteRegValue HKCU "Software\Billet Audio Works\Billet Pro" "Spotify"
SectionEnd

Section "un.Pro Tools bridge" unSecProTools
  ; Bridge files only - Pro Tools itself is never uninstalled by this.
  ; The Avid certificate (~\.avid\ptsl) is Fast's own and is left alone.
  Delete "$INSTDIR\mcp\bridges\protools\billet_ptsl_bridge.py"
  Delete "$INSTDIR\mcp\bridges\protools\PTSL_SETUP.md"
  Delete "$INSTDIR\mcp\bridges\protools\generate_ptsl_stubs.py"
  Delete "$INSTDIR\mcp\bridges\protools\Install-Billet-PT-Bridge.ps1"
  Delete "$INSTDIR\mcp\bridges\protools\mock_ptsl\mock_ptsl.proto"
  Delete "$INSTDIR\mcp\bridges\protools\mock_ptsl\mock_ptsl_server.py"
  Delete "$INSTDIR\mcp\bridges\protools\mock_ptsl\run_mock_ptsl_test.py"
  Delete "$INSTDIR\mcp\bridges\protools\mock_ptsl\README.md"
  RMDir "$INSTDIR\mcp\bridges\protools\mock_ptsl"
  RMDir "$INSTDIR\mcp\bridges\protools"
  DeleteRegValue HKCU "Software\Billet Audio Works\Billet Pro" "ProTools"
SectionEnd

Section "un.Ableton Live bridge" unSecAbleton
  ; Bridge files + the installed Remote Script copy - Live itself is
  ; never uninstalled by this. Also un-pick BilletMCPGateway in Live
  ; (Preferences > Link, Tempo & MIDI > Control Surface) if it was set.
  Delete "$INSTDIR\mcp\bridges\ableton\device_BilletMCPGateway.py"
  Delete "$INSTDIR\mcp\bridges\ableton\ABLETON_SETUP.md"
  Delete "$INSTDIR\mcp\bridges\ableton\test_ableton_script.py"
  Delete "$INSTDIR\mcp\bridges\ableton\Install-Billet-Ableton-Bridge.ps1"
  RMDir "$INSTDIR\mcp\bridges\ableton"
  Delete "$DOCUMENTS\Ableton\User Library\Remote Scripts\BilletMCPGateway\device_BilletMCPGateway.py"
  Delete "$DOCUMENTS\Ableton\User Library\Remote Scripts\BilletMCPPro\device_BilletMCPPro.py" ; legacy name (pre-rename)
  RMDir "$DOCUMENTS\Ableton\User Library\Remote Scripts\BilletMCPPro" ; legacy name (pre-rename)
  RMDir "$DOCUMENTS\Ableton\User Library\Remote Scripts\BilletMCPGateway"
  DeleteRegValue HKCU "Software\Billet Audio Works\Billet Pro" "Ableton"
SectionEnd

Section "-un.Final sweep" unSecFinalSweep
  ; v1.3.14: an uninstall on a clean test machine left the Start Menu folder and ~10 files. Clear the program's own
  ; folders; the bridge folder (davinci-resolve-mcp) and your token follow the question asked above.
  Delete "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite\*.lnk"
  RMDir "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite"
  Delete "$SMPROGRAMS\Billet Audio Works\Billet MCP Suite Remote Control.lnk"
  RMDir "$SMPROGRAMS\Billet Audio Works"
  RMDir /r "$INSTDIR\bundled"
  RMDir /r "$INSTDIR\branding"
  RMDir /r "$INSTDIR\overlay"
  Delete "$INSTDIR\*.ps1"
  Delete "$INSTDIR\*.bat"
  Delete "$INSTDIR\*.vbs"
  Delete "$INSTDIR\*.py"
  Delete "$INSTDIR\*.md"
  Delete "$INSTDIR\*.txt"
  RMDir "$INSTDIR\mcp"
  RMDir "$INSTDIR"
SectionEnd

!insertmacro MUI_UNFUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecBridge} "Removes the bridge itself (installer + tray files + logs + registry). Stops the server first. Asks separately (default No) whether to remove the downloaded bridge folder. Your your projects are never touched."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecFixedToken} "Deletes the fixed token file, so Muse would need a new token sent once after reinstall. Default No - keep the same token."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecTray} "Removes the tray shortcuts (Desktop, Start Menu, Start with Windows)."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecRemoteControl} "Removes the Billet MCP Suite Remote Control files (port 8002). Stop it from the tray first if it is running."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecVirtualDisplay} "Removes the Virtual Display Driver device + driver package (the SignPath cert is left in TrustedPublisher on purpose). Your real monitor and GPU driver are never touched. Remote Control screenshots will go black again when the monitor is off, until a virtual display (or a real monitor) is back."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecBilletMCPPro} "Removes the Billet MCP Gateway files (port 8001). The gateway is not auto-started by the uninstaller - stop it from the tray first if it is running."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecBlenderAddon} "Removes the Blender MCP add-on file and the add-on from every Blender version's user addons folder + startup script. Blender itself is never uninstalled."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecComfyUI} "Clears the ComfyUI flag. ComfyUI itself is never uninstalled by this."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecAfterFX} "Removes the After Effects bridge files (installer copy + scripts allowlist copy). After Effects itself is never uninstalled by this."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecPhotoshop} "Removes the Photoshop bridge files (installer copy + scripts allowlist copy). Photoshop itself is never uninstalled by this."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecOBS} "Removes the OBS bridge files. OBS itself is never uninstalled by this."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecSpotify} "Removes the Spotify bridge files. The Spotify desktop app is never uninstalled, and the OAuth tokens are kept so a reinstall keeps working."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecProTools} "Removes the Pro Tools bridge files. Pro Tools itself is never uninstalled, and the Avid PTSL certificate is left alone."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecAbleton} "Removes the Ableton Live bridge files and the installed Remote Script copy. Live itself is never uninstalled; also un-pick BilletMCPGateway in Live Preferences if it was set."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecFLStudio} "Removes the FL Studio bridge files and the two installed scripts (device script + Piano Roll script). FL Studio itself and loopMIDI are never uninstalled."
  !insertmacro MUI_DESCRIPTION_TEXT ${unSecPremiere} "Removes the Premiere Pro bridge files and the installed CEP panel. Premiere Pro itself is never uninstalled; the PlayerDebugMode keys are left alone."
!insertmacro MUI_UNFUNCTION_DESCRIPTION_END

; Record which components were installed, so the uninstaller menu
; can pre-tick only those. Defined after all sections, like the
; functions that use ${Sec...} - NSIS only knows a section ID after
; its Section line has been parsed.
Function RecordComponents
  ${If} ${SectionIsSelected} ${SecFixedToken}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "FixedToken" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "FixedToken" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecTray}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "Tray" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "Tray" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecBilletMCPPro}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "BilletMCPPro" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "BilletMCPPro" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecRemoteControl}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "RemoteControl" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "RemoteControl" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecBlenderAddon}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "BlenderAddon" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "BlenderAddon" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecComfyUI}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "ComfyUI" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "ComfyUI" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecOBS}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "OBS" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "OBS" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecSpotify}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "Spotify" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "Spotify" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecAfterFX}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "AfterFX" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "AfterFX" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecPhotoshop}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "Photoshop" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "Photoshop" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecLUNA}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "LUNA" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "LUNA" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecProTools}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "ProTools" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "ProTools" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecAbleton}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "Ableton" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "Ableton" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecFLStudio}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "FLStudio" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "FLStudio" 0
  ${EndIf}
  ${If} ${SectionIsSelected} ${SecPremiere}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "Premiere" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "Premiere" 0
  ${EndIf}
  ; v1.3.10: record the Overlay too (it was never recorded, so the
  ; uninstaller could not tell whether it had been installed).
  ${If} ${SectionIsSelected} ${SecOverlay}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "Overlay" 1
  ${Else}
    WriteRegDWORD HKCU "Software\Billet Audio Works\Billet Pro\Components" "Overlay" 0
  ${EndIf}
FunctionEnd

Function .onInstSuccess
  ; Runs after every section, so all ${Sec...} IDs exist here.
  Call RecordComponents
  ; SILENT MODE (v1.3.1, moved here in v1.3.12): the finish page never shows in /S runs,
  ; so start Remote Control + server here - after EVERY section has copied its files -
  ; same defaults as interactive (ON), unless /NoStart was passed. Logs to finish-start.log.
  ${If} ${Silent}
    Call StartAfterInstallSilent
  ${EndIf}
FunctionEnd

Function .onInit
  SetShellVarContext current
  ; v1.3.5 BRIDGE PORT: default 8000; keep the stored port from an
  ; existing install (registry first, then bridge-port.txt), then
  ; /BridgePort=NNNN on the command line (silent installs). A stored
  ; or command-line value that is invalid / reserved is ignored with
  ; a reason in $BilletBridgePortInvalid (logged by SecBridge) and
  ; 8000 is kept - never an abort, never a hang.
  StrCpy $BilletBridgePort "8000"
  StrCpy $BilletBridgePortInvalid ""
  ; $R9 = 1 once a valid stored port is found (registry wins over the
  ; file, the file wins over the default 8000).
  StrCpy $R9 "0"
  ReadRegStr $0 HKCU "Software\Billet Audio Works\Billet Pro" "BridgePort"
  ${IfNot} ${Errors}
    Push $0
    Call CheckBridgePort
    Pop $1
    ${If} $1 == ""
      StrCpy $BilletBridgePort $0
      StrCpy $R9 "1"
    ${Else}
      StrCpy $BilletBridgePortInvalid "Stored bridge port $0 ignored: $1"
    ${EndIf}
  ${EndIf}
  ${If} $R9 == "0"
    ; IfFileExists jumps to the FIRST target when the file exists and
    ; the SECOND when it does not. First target 0 = next line (read
    ; the file); second target = skip it.
    IfFileExists "$INSTDIR\bridge-port.txt" 0 bridgePortFileDone
    FileOpen $0 "$INSTDIR\bridge-port.txt" r
    ${IfNot} ${Errors}
      FileRead $0 $1
      FileClose $0
      Push $1
      Call TrimCRLF
      Pop $1
      Push $1
      Call CheckBridgePort
      Pop $2
      ${If} $2 == ""
        StrCpy $BilletBridgePort $1
      ${Else}
        StrCpy $BilletBridgePortInvalid "Stored bridge port $1 ignored: $2"
      ${EndIf}
    ${EndIf}
  ${EndIf}
  bridgePortFileDone:
  ${GetOptions} $CMDLINE "/BridgePort=" $0
  ${IfNot} ${Errors}
    Push $0
    Call CheckBridgePort
    Pop $1
    ${If} $1 == ""
      StrCpy $BilletBridgePort $0
    ${Else}
      StrCpy $BilletBridgePortInvalid "Command-line bridge port $0 ignored: $1"
    ${EndIf}
  ${EndIf}
  ; v1.3.5 LOOK: default Skin1 Gunmetal Orange; keep the stored skin
  ; from an existing install (registry first, then tray-skin.txt), then
  ; /Skin=SkinN on the command line (silent installs). An invalid value
  ; is ignored with a reason in $BilletTraySkinInvalid (logged by
  ; SecBridge) - never an abort, never a hang.
  StrCpy $BilletTraySkin "Skin1"
  StrCpy $BilletTraySkinInvalid ""
  StrCpy $R8 "0"
  ReadRegStr $0 HKCU "Software\Billet Audio Works\Billet Pro" "TraySkin"
  ${IfNot} ${Errors}
    ${If} $0 == "Skin1"
    ${OrIf} $0 == "Skin2"
    ${OrIf} $0 == "Skin3"
    ${OrIf} $0 == "Skin4"
      StrCpy $BilletTraySkin $0
      StrCpy $R8 "1"
    ${Else}
      StrCpy $BilletTraySkinInvalid "Stored tray skin $0 ignored: not Skin1-Skin4."
    ${EndIf}
  ${EndIf}
  ${If} $R8 == "0"
    IfFileExists "$LOCALAPPDATA\Billet Audio Works\Billet Pro\tray-skin.txt" 0 skinFileDone
    FileOpen $0 "$LOCALAPPDATA\Billet Audio Works\Billet Pro\tray-skin.txt" r
    ${IfNot} ${Errors}
      FileRead $0 $1
      FileClose $0
      Push $1
      Call TrimCRLF
      Pop $1
      ${If} $1 == "Skin1"
      ${OrIf} $1 == "Skin2"
      ${OrIf} $1 == "Skin3"
      ${OrIf} $1 == "Skin4"
        StrCpy $BilletTraySkin $1
      ${Else}
        StrCpy $BilletTraySkinInvalid "Stored tray skin $1 ignored: not Skin1-Skin4."
      ${EndIf}
    ${EndIf}
  ${EndIf}
  skinFileDone:
  ${GetOptions} $CMDLINE "/Skin=" $0
  ${IfNot} ${Errors}
    ${If} $0 == "Skin1"
    ${OrIf} $0 == "Skin2"
    ${OrIf} $0 == "Skin3"
    ${OrIf} $0 == "Skin4"
      StrCpy $BilletTraySkin $0
    ${Else}
      StrCpy $BilletTraySkinInvalid "Command-line tray skin $0 ignored: not Skin1-Skin4."
    ${EndIf}
  ${EndIf}
FunctionEnd

Function un.onInit
  SetShellVarContext current
  ; Pre-tick only the components this machine actually installed.
  ; No record (an install from before v1.0.4) = tick everything,
  ; the same as the old uninstaller did.
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Billet Pro\Components" "FixedToken"
  ${If} ${Errors}
    Goto unAll
  ${EndIf}
  SectionSetFlags ${unSecFixedToken} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Billet Pro\Components" "Tray"
  SectionSetFlags ${unSecTray} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Billet Pro\Components" "BilletMCPPro"
  SectionSetFlags ${unSecBilletMCPPro} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Billet Pro\Components" "RemoteControl"
  SectionSetFlags ${unSecRemoteControl} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Billet Pro\Components" "BlenderAddon"
  SectionSetFlags ${unSecBlenderAddon} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Billet Pro\Components" "ComfyUI"
  SectionSetFlags ${unSecComfyUI} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Billet Pro\Components" "OBS"
  SectionSetFlags ${unSecOBS} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Billet Pro\Components" "Spotify"
  SectionSetFlags ${unSecSpotify} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Billet Pro\Components" "AfterFX"
  SectionSetFlags ${unSecAfterFX} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Billet Pro\Components" "Photoshop"
  SectionSetFlags ${unSecPhotoshop} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Billet Pro\Components" "LUNA"
  SectionSetFlags ${unSecLUNA} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Billet Pro\Components" "ProTools"
  SectionSetFlags ${unSecProTools} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Billet Pro\Components" "Ableton"
  SectionSetFlags ${unSecAbleton} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Billet Pro\Components" "FLStudio"
  SectionSetFlags ${unSecFLStudio} $0
  ReadRegDWORD $0 HKCU "Software\Billet Audio Works\Billet Pro\Components" "Premiere"
  SectionSetFlags ${unSecPremiere} $0
  Goto unDone
  unAll:
  SectionSetFlags ${unSecFixedToken} 1
  SectionSetFlags ${unSecTray} 1
  SectionSetFlags ${unSecBilletMCPPro} 1
  SectionSetFlags ${unSecRemoteControl} 1
  SectionSetFlags ${unSecBlenderAddon} 1
  SectionSetFlags ${unSecComfyUI} 1
  SectionSetFlags ${unSecOBS} 1
  SectionSetFlags ${unSecSpotify} 1
  SectionSetFlags ${unSecAfterFX} 1
  SectionSetFlags ${unSecPhotoshop} 1
  SectionSetFlags ${unSecLUNA} 1
  SectionSetFlags ${unSecProTools} 1
  SectionSetFlags ${unSecAbleton} 1
  SectionSetFlags ${unSecFLStudio} 1
  SectionSetFlags ${unSecPremiere} 1
  unDone:
FunctionEnd
