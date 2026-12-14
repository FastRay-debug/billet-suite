# Billet MCP Suite Setup

> Get Studio talking to Muse — one installer, one token, one tray app.
> • v1.3.7 • 10 December 2026 • By Billet Audio Works
>
> **GitHub PDF:** [`Billet-MCP-Pro-GitHub.pdf`](Billet-MCP-Pro-GitHub.pdf) — the full
> product description (this README says the same thing, shorter). Every Billet
> repo on GitHub always ships with that PDF, plus this README.
>
> **Private repo** (Billet Audio Works org). The built installer
> (`Billet-MCP-Suite-Setup.exe`) is **not** in this repo — it ships as a
> **GitHub Release** attached to the version tag. Build it from source with
> `makensis Billet-MCP-Pro-Setup.nsi`.

## What it does

- Installs the **Billet MCP Suite bridge** on any Windows PC with Studio 18.5+
  (free or Studio), so Muse can read your project, check timelines and
  footage, and edit in Studio — with you directing it verbally. Downloads
  Python 3.12 and Node.js LTS only if missing, runs the bridge setup only if
  it is not already done.
- **Fixed token — Muse connects automatically.** One token, made on first install,
  reused every start. Send it to Muse once.
- **System tray app** (v1.0.15) — server runs in the background, no black console
  window, single instance, right-click menu, status window, Test Connection,
  Open Latest Log, Change Bridge Port, Fix Blender add-on, gateway controls,
  Install virtual display driver.
- **Billet MCP Gateway (port 8001, v0.6.4, 202 tools)** — tickable component.
  One endpoint for Studio, Blender, ComfyUI, LUNA, Pro Tools, Ableton, FL Studio,
  Premiere Pro, After Effects, Photoshop, OBS, Spotify and FFmpeg.
- **Billet MCP Suite Remote Control (port 8002)** — tickable component, off by
  default. Click agent + live screen over your private Tailscale network.
- **Virtual display driver** — tickable component, OFF by default. Free
  Virtual Display Driver (MIT, SignPath-signed), downloaded from the official
  source at install time and signature-verified, so Remote Control screenshots
  keep working when the monitor is off. A failed install is a warning, never
  a failed install.
- **Works on everybody's system** — finds Studio generally (running process,
  standard folders on every drive, registry both views, shortcuts, PATH, custom
  folders), with a manual file picker as fallback. Nothing hard-coded.

## NEW in v1.3.7 — Write-* ordering fix (same bug class as the v1.3.6 AV failure)

- **Write-Step / Write-Ok / Write-Warn / Write-Bad moved before their first call.** They were defined at line ~925 of `Install-Billet-MCP-Pro.ps1` but called from line ~471 (bridge-port check, deps fallback). An invalid stored/requested port, or a missing `Billet-Dependencies.ps1`, died with "The term 'Write-Warn' is not recognized" and the trap killed the whole install with exit 1. Full call/definition audit in this batch: no other ordering landmine remains; AV exclusions stay warning-only (try/catch, never exit 1). Gateway text corrected to v0.6.4 (202 tools).

## NEW in v1.3.6 — Virtual display driver

- **Virtual display driver, OFF by default.** Windows has no screen to read
  when the monitor is off, so Remote Control screenshots come back black.
  Tick Virtual display driver and the installer downloads the official free
  Virtual Display Driver (VirtualDrivers, MIT, SignPath-signed), verifies its
  signature, installs it and creates the virtual display (1920x1080 @ 60 Hz
  default). A driver install needs admin (UAC prompt) and is a real system
  change, so it is off by default and you choose it knowingly. A failed
  virtual display install is a warning with Retry / Continue / Abort — it
  never fails the whole install. Uninstall removes the driver cleanly.
  One click later: tray > Install virtual display driver, or gateway
  `virtual_display_fix` (gateway v0.6.4, 202 tools). Free fallbacks
  (USBMMIdd, HDMI dummy plug) in `mcp\bridges\virtual-display\README-Virtual-Display.md`.
  Fast's tower driver is not confirmed yet.

## NEW in v1.3.5 — Bridge port setting + gateway start verified

- **Bridge port is now configurable, default 8000.** A Bridge Port page in the
  wizard (after Directory, before Install) shows the port in a text box,
  prefilled from the existing install or 8000. Silent installs use
  `Setup.exe /S /BridgePort=NNNN`. The tray shows "Bridge port: NNN" and has
  Change Bridge Port in the menu. A bad port warns plainly and keeps 8000 —
  never hangs, never aborts. Existing installs keep 8000 unless you change it.
- **Gateway start is now VERIFIED, not assumed.** The finish boxes / silent `/S`
  gateway start poll port 8001 for 60 s and report the real reason from
  `billet-mcp-server-err.log` on failure. The gateway launcher never starts a
  second copy.
- **Blender future-proof, zero manual steps.** The installer now runs
  `Install-Billet-Blender-Addon.ps1` (installs the add-on into every Blender
  version, enables it headless, verifies it); add-on v0.3.0 auto-starts its
  9877 server on register and after every .blend load; the tray has Fix Blender
  add-on + a Blender (9877) status line; the gateway has `blender_fix_addon`
  (198 tools total).
- **ComfyUI 8188** — the installer checks whether port 8188 actually answers
  after the port fix, instead of assuming it.
- **Remote Control** says plainly when Defender blocks the screenshot helper
  (SCREENSHOT BLOCKED BY ANTIVIRUS + whitelist steps).
- **Antivirus exclusions** — the installer tries to add both Billet folders as
  Defender exclusions automatically (best effort, logged, never fails the
  install); `Billet-Antivirus-Exclusions.ps1` shows both folder paths with
  Open folder + Copy path buttons.

## Version history

- **v1.3.7** (2026-12-10) — Write-* ordering fix (same top-down bug as the v1.3.6 AV failure); gateway text corrected to v0.6.4 (202 tools); `File /r` excludes `__pycache__`.
- **v1.3.6** (2026-12-10) — Virtual display driver (OFF by default); gateway
  v0.6.4 (202 tools); tray v1.0.15.
- **v1.3.5** (2026-12-10) — Bridge Port setting; gateway start verified; Blender
  future-proof; ComfyUI 8188 check; antivirus exclusions.
- **v1.3.4** — trailing-CR abort fix (marker files read through TrimCRLF).
- **v1.3.3** — poll-loop fall-through fix; Remote Control not-installed path;
  tray upgrade takeover.
- **v1.3.2** — slow space-folder move + NSIS premature stop + tray Test Connection.
- **v1.3.1** — silent start + antivirus detection + never-stuck rule + standalone Remote.
- **v1.3.0** — renamed installer to **Billet MCP Suite Setup**
  (`Billet-MCP-Suite-Setup.exe`); finish tick boxes to start Remote Control and
  the server, both ON by default.
- **v1.2.9** — Billet MCP Suite Remote Control (port 8002, click + live screen).
- **v1.2.7** — Cancel stays enabled during install; bridge setup timeout.
- **v1.2.6** — silent mode `/S` (opt-in); no host app needs to be open to install.
- **v1.2.5** — error pop-ups open in front (TopMost); partial-bridge-folder repair.
- **v1.2.4** — a failed step stops and asks Retry / Continue / Abort, with the
  official download link in the prompt, the log and `manual-downloads.txt`.
- **v1.2.1** — PS 5.1 parser fix + Uninstall button + log on failure.
- **v1.1.1** (2026-12-09) — smart dependency downloads: Python 3.12, Node 26 LTS,
  FFmpeg, VC++ Redist, .NET 8 Desktop Runtime, Blender (if ticked), ComfyUI
  (if ticked), OBS (if ticked). Already installed = skipped. Offline mode keeps
  going and writes `manual-downloads.txt`. Studio / LUNA / Pro Tools / Adobe are
  never auto-downloaded. Full table: `DEPENDENCIES.md`.
- **v1.1.0** (2026-12-09) — renamed to Billet MCP Suite. **v1.0.4** — install /
  uninstall menu. **v1.0.3** — Kill Switch tray menu item. **v1.0.2** — tray fixes.

## Tray app (v1.0.13)

Left-click: status window (Running / Stopped, bridge port, version, PID, token
status, Studio path, Gateway (8001) status, Blender (9877) status, Test
Connection, Copy Token, Change Port button). Right-click: Start / Stop / Restart
Server, Restart Server (use fixed token), Regenerate Token, Show Token / Status,
Billet MCP Suite Gateway Start / Stop / Restart, Fix Blender add-on, Change Bridge
Port, Open Latest Log, Open Studio, Kill Switch, Quit.

## Install / uninstall

Wizard pages: Welcome, License, Components (all groups expanded by default —
tick what to install), Bridge Port (default 8000), Install location, Install,
Finish (both start boxes checked by default). Silent: `Setup.exe /S`, with
`/BridgePort=NNNN`, `/NoStart`, `/StartRemote`, `/StartServer`.
Uninstaller (Settings > Apps > Billet MCP Suite Setup > Uninstall) shows the same
menu. Uninstall asks separately (default No) about removing the bridge folder
and the token file. Your projects are never touched.

## More apps — what ships vs what is still manual

Ticking **Billet MCP Gateway** copies the bridge files for the apps onto the
tower (`mcp/bridges/…`). FL Studio, Premiere Pro, LUNA, OBS, Spotify, After
Effects, Photoshop, Pro Tools and Ableton are **real** tickable components — but
**none of them is claimed working until its own app-side setup is done by hand
and it passes a live Windows test with the app open.**

| App | Ships with the gateway | Still needed (manual) |
|---|---|---|
| LUNA | Billet LUNA Bridge Add On — **built** (13/13 MockEngine tests), installs into LUNA's Add Ons folder | Open LUNA with a session and verify on Windows. LUNA 3.1.2+ required; the Builder SDK is detected on the tower, never downloaded again. |
| Pro Tools | PTSL bridge script + setup doc | Free Avid developer signup + PTSL certificate on the tower + grpc stubs generated from the SDK. Open Pro Tools as administrator (PTSL needs admin). |
| Ableton Live | Remote Script | Install it in Ableton as a control surface (Remote Scripts folder), pick BilletMCPGateway, restart Live. |
| FL Studio | Device script + Piano Roll script | Install in FL Studio + loopMIDI cable + JSON mailbox. |
| Premiere Pro | CEP bridge panel | Install the panel + PlayerDebugMode; UXP migration planned before CEP retires Dec 2029. |
| After Effects | Bridge script + aerender wrapper | Enable scripting in After Effects prefs; gateway runs the script via COM. |
| Photoshop | Bridge scripts (UXP) | Load the UXP bridge in Photoshop; Photoshop must be open. |
| OBS Studio | OBS client | Enable obs-websocket v5 (port 4455) in OBS. |
| Spotify | Setup doc + client | Spotify developer app + one-time OAuth on the tower. |
| FFmpeg | — | Already on the tower. |

## The token

Created once, saved only on the tower in the bridge folder under
`%LOCALAPPDATA%` (user-only). Tray > Show Status >
Copy Token, send it to Muse once. Only reachable over your private Tailscale network.
The token is never in this repo, never in a log, never sent anywhere by itself.

## Kill Switch

Tray right-click > Kill Switch, or Ctrl+Shift+K, or Start Menu. Kills every Billet
process and restarts clean. Never kills Studio, never touches projects.

## Instruction manual + tooltips

Every Billet product ships with a very detailed instruction manual
(Help > Instruction Manual), with keyboard shortcuts shown right in the menu,
and optional tooltips (on / off, default on). Standing rule for all Billet software.

## If it fails

Install logs: `%LOCALAPPDATA%\Billet Audio Works\Billet Pro\logs\` —
`install-001.log`, `install-002.log`, … Send Muse the highest numbered log.
Server and tray logs live with the bridge files under `%LOCALAPPDATA%` — open them
from the tray: right-click > Open Latest Log. Logs never contain a token.
Running Setup.exe again is safe — it skips what is already installed.
A failed step stops and asks Retry / Continue / Abort — it never kills the
whole install with an exit error on the first failure.

## Honest limits

It does not download or install Studio, does not change your Studio
projects or timelines, does not send the token anywhere by itself, and does not
start editing anything. It only gets the bridge installed and the server running.
Verified live 2026-12-09: the bridge connects end-to-end over Tailscale with the
fixed token (MCP initialize 200, bridge server 5.14.34, Studio 21.0.2.4 at the
time — Fast has since upgraded Studio to 21.2.1.7; the upgrade check for the new
version's features is in progress).
