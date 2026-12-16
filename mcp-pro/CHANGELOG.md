# Billet MCP Suite Setup - Changelog

## v1.3.15 (2026-12-16)

**Fix: fresh-machine bridge setup** (mini PC test)
- The fixed token no longer creates the bridge folder before setup runs. That folder looked
  "non-managed" to setup, which stalled and the bridge step was skipped. The token now waits
  safely and is restored after setup.
- A partial bridge folder is moved aside (never deleted) before the first setup attempt, and
  setup can no longer hang waiting for keyboard input.

**Fix: silent install starts the server**
- `Setup.exe /S` now waits for the server start and launches services detached, so the gateway,
  Remote Control and tray stay up after Setup exits. `/NoStart` still skips both.

**Fix: dependency installer busy (1618)** retries once after 60 seconds instead of failing.

## v1.3.14 (2026-12-14)

**New name: Billet MCP Suite** (was Billet MCP Pro)
- Setup file is now `Billet-MCP-Suite-Setup.exe`. The installer pages, Start Menu, tray, desktop shortcut and
  Apps & Features all say Billet MCP Suite. Old "Billet MCP Pro" shortcuts are removed on install and uninstall,
  and Clean Up finds both names.
- Install folders, registry keys and the token are unchanged, so it installs cleanly over 1.3.13 and Muse/Lala
  keep the same token.

**Everything inside the installer**
- **FFmpeg is included** (gyan.dev essentials build, checksum-checked when the installer is built). Used before any
  download, so a fresh PC gets FFmpeg even with no internet.
- **The Studio bridge is pinned**: davinci-resolve-mcp 5.14.48 (the version verified on the tower and the Mac) ships
  inside the installer. Setup no longer fetches whatever npm has that day.
- Gateway and Remote Control 0.8.0 (from billet-suite gateway/, the one official source), including the Studio
  session and token fixes.

**Tested** on a clean GitHub Windows machine: silent install, services, FFmpeg, bridge, token check, uninstall and
leftovers check (see the release notes for the run).


## v1.3.13 (2026-12-13)

**Fix: bridge venv repair works after the venv has been moved**
- The repair now runs `<venv python> -m pip` instead of `venv\Scripts\pip.exe`. pip.exe has the venv's original
  Python path baked in, so after the installer moved the venv out of the trailing-space folder the repair died with
  "Fatal error in launcher" - on exactly the tower history that needed it. Same fix in the installer, the tray
  (v1.0.22), the standalone Repair-Billet-Bridge-Venv.ps1 and the Desktop starter's self-heal.
- pip arguments with spaces are quoted. Windows PowerShell 5.1 does not quote Start-Process list items, so
  `-r <requirements path>` split in two for any Windows user name with a space.
- A missing pip module is restored with `ensurepip` instead of failing straight away.
- The installer writes its own pip logs (`billet-install-venv-pip-*.log`) so it no longer overwrites the tray's; Clean Up
  removes both.
- From the T-001 review on the Muse-Claude bridge. Needs a tower test before release.

## v1.3.12 (2026-12-13)

**New: Clean Up built into the installer**
- Third button on the Setup start page, "Clean Up...", plus a Start Menu shortcut "Clean Up Billet MCP Pro".
- Scans for leftovers from earlier or failed installs and shows the list first: temp pip logs, dead
  bridge-update folders, a stale tray.pid, old rotated server logs, cancelled-install markers, old install logs,
  old tray backups, the pre-rename "Resolve MCP" folder (its uninstaller is never run - it would remove the
  shared bridge), pre-rename and broken shortcuts, and orphaned uninstall entries.
- **Remove leftovers** deletes only that list. **Remove everything** backs up your tokens to your user folder,
  stops Billet MCP Pro, runs the normal uninstaller, then removes what it left behind.
- Only Billet MCP Pro files. Billet Suite, Quick Editor, AI Stems and other Billet apps are never touched.

**Gateway and Remote Control 0.8.0** (from the billet-suite gateway, the one official source)
- Studio calls through the gateway open the MCP session the Resolve bridge needs. Same gateway as the Mac app.
- Your control level (billet_mcp_local.json) is kept: verified FULL CONTROL after the upgrade.

**Fixes**
- Silent install (Setup.exe /S) never worked: the silent-mode arguments were added twice and PowerShell refused
  to start the installer script. Fixed.
- Setup could loop forever if PowerShell was slow to start (the retry relaunched with no arguments). Fixed;
  start-up wait is now 90 s.
- Upgrades now take effect right away: an install over a running gateway / Remote Control restarts them when the
  running version differs from the installed files (it used to keep the old one until a reboot).
- The installer's own "start the gateway / Remote Control" step never worked (a PowerShell argument bug); the
  tray's watchdog was doing it. Fixed.
- Silent installs start the services after every file is copied (they raced the copy before).
- Gateway 0.8.0 needs billet_platform.py; it is now installed (it crashed at start without it).
- "Bridge venv is missing its Python packages and the last repair failed" was a false alarm (unquoted venv check,
  lost pip exit code). Fixed in the tray (v1.0.21), the installer and Repair-Billet-Bridge-Venv.ps1.
- Tray menu skin works again. The tray sets DAVINCI_MCP_ALLOWED_HOSTS so the bridge keeps DNS-rebinding
  protection on and accepts Tailscale Serve.
- Run-Billet-Silent-Install.ps1 reads the right log folder and the real exit code.
- Install log lines append instead of overwriting; silent uninstall keeps the bridge folder and token.

**Tested on Ryzen9Tower (2026-12-13)**
- Silent install over the running v1.3.12 test build: exit 0 in 58 s, 0 failed steps.
- Gateway 0.6.12 -> 0.8.0 and Remote Control 0.6.4 -> 0.8.0 restarted automatically; a Studio call through the
  gateway works; FULL CONTROL kept.
- Bridge 8000 MCP handshake PASS (local and Tailscale Serve :10000, Resolve MCP 5.14.48); Serve :443 and :8443 200.
- Gateway test suites: 158 + 95 + 9 + 16 + 20 passed.

Setup SHA-256: b6d97bbe6ab9b3de9a9adae213116723276bf32dc38e8671f40a9b4822365eef

## v1.3.11 (2026-12-11)
- Bridge venv repair: real import probe + repair instead of skipping a broken venv. Tray v1.0.19, gateway v0.6.7.
