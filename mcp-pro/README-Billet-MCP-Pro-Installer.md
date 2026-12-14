# Billet MCP Suite — Installer (for any Windows PC)

**By Billet Audio Works — Look A, Gunmetal Orange** (dark almost-black,
brushed gunmetal, burnt-orange glow, gold accents). Icon: Fast's new
orange 3D B (chrome B, glowing orange ring, dark gunmetal tile). The old
knob-B dial icon is kept as `branding\billet-knob.ico`, not deleted.

**Version 1.3.7** (2026-12-10) — Write-* ordering fix (Write-Step / Write-Ok /
Write-Warn / Write-Bad moved before their first call — same top-down bug as the
v1.3.6 AV failure: an invalid stored/requested port, or a missing
Billet-Dependencies.ps1, killed the install with exit 1); gateway text corrected
to v0.6.4 (202 tools); `File /r` excludes `__pycache__`. v1.3.6 — Virtual display
driver (OFF by default), Look-page black-text fix (UnthemeControl on all radios,
Start buttons and finish checkboxes), AV exclusions moved before their call +
try/catch so AV can never kill the install. v1.3.5 — Bridge Port setting
(configurable, default 8000), gateway start verified (60 s poll), Blender
future-proof (add-on auto-install), ComfyUI 8188 answering check, antivirus
exclusions, OBS password auto-read from OBS's own config file + Passwords /
Connections in the tray and gateway, Look page (pick the tray's starting skin)
and the 4 switchable tray skins, orange 3D B icon. Earlier:
v1.1.2 (2026-12-09) — v1.1.1 + no-log fix (the installer
always writes a log now, even if PowerShell fails to start) + **OBS
Studio and Spotify are REAL installable components** (built, mock-tested
on Linux; live Windows test still needed — see below). No more
“More apps (planned)” on the menu.

## TOP RULE (2026-12-10, Fast, voice call) - it should always be able to continue, and just work

The installer / tray / gateway / Remote Control must NEVER get stuck, die, or do anything weird.
Every step gets a timeout, logs the real reason, and continues with the rest - never hang forever,
never exit 1 on a first failure, never grey out Cancel, never die silently, never pretend success.
Every long step (bridge setup, dependencies, gateway, tray start) gets a timeout + progress check +
Retry / Continue / Abort (or auto-Continue in silent mode). Every service that dies (tray, bridge,
gateway, Remote Control) gets a watchdog / restart attempt + a clear tray status + log.
If something fails, say why plainly and keep going / offer a way forward.

## Silent install - v1.3.1

`Billet-MCP-Suite-Setup.exe /S` runs with no pages and no pop-ups. It now ALSO starts Remote Control
and the server by default (same ON defaults as the interactive finish page). `Setup.exe /S /NoStart`
skips both; `/StartRemote` / `/StartServer` start only one. What was started is in
`logs\finish-start.log`, and `Run-Billet-Silent-Install.ps1` reports it in `silent-result.json`.

## Gateway start - verified, not assumed (v1.3.5)

The gateway on port 8001 is the front door for Blender / ComfyUI / LUNA / OBS - and it was never
running on the tower, because the installer aborted before the finish boxes could start it. Now:
the finish boxes (checked by default) and silent `/S` start it, and the start is VERIFIED - the
helper polls port 8001 for up to 60 seconds (Python startup is slow; the old single check after
2 seconds cried failure on a healthy start) and logs plainly whether it answers. On a real
failure it logs the REAL reason from `billet-mcp-server-err.log` (traceback / bind error), not
just "not answering yet". The gateway binds `0.0.0.0` so Tailscale can reach it, fixed token,
numbered logs, never hangs. The tray can start / stop / restart the gateway (menu items +
"Gateway (8001): Running/Stopped" in the status window), and Start Server also starts the
gateway when it is installed and not already answering. The launcher itself never starts a
second copy - if 8001 already answers, it uses it and exits 0.

## Blender - future-proof, zero manual steps (v1.3.5)

Fast: "future proof this so users won't have to do all this." Before this, the installer only copied `billet_blender_addon.py` into the install folder and told the user to do Preferences > Add-ons > Install from Disk > enable > sidebar Start Server by hand. Now:

- The installer runs `Install-Billet-Blender-Addon.ps1` (NSIS Blender section on a fresh install, and the installer PS on a re-run). It finds every Blender install generally (registry both views, Program Files / (x86), %LOCALAPPDATA%, %USERPROFILE%, PATH, running process — never one hard-coded path/version), copies the add-on into every version's user addons folder plus `billet_mcp_startup.py` into its startup folder, enables it headless (`blender --background --python-expr addon_enable + save_userpref`), and VERIFIES it with a fresh headless run. Log: `logs\blender-addon-install-*.log`.
- The add-on v0.3.0 auto-starts its 127.0.0.1:9877 socket server in `register()` and again after every .blend load (load_post handler). Opening Blender is enough — no Start Server click, ever. The sidebar Start/Stop buttons are still there for manual control.
- If Blender was open during install, the open Blender may overwrite the saved preferences on exit — the log says so plainly, and the startup script re-enables the add-on on the next launch.
- If it ever breaks, one click fixes it: tray right-click > **Fix Blender add-on**, or gateway tool `blender_fix_addon` (197 tools total now). `blender_status` now reports `addon_installed`, `addon_startup_installed`, the files checked, and a plain `fix` line — it never claims Blender works when the add-on is not live.
- A failed add-on install is a WARNING in the installer log, never a silent success and never an install abort.

## Other apps - same principle, where the app allows it

- **ComfyUI:** port 8188 is set by the installer and verified answering (see below).
- **LUNA / OBS / Pro Tools / Ableton / FL / Premiere / After Effects / Photoshop / Spotify:** their bridges are installed by the installer, but each app still needs its own one-time in-app step the app itself controls (LUNA Add On panel, OBS WebSocket password, Live control surface, After Effects scripting preference, Premiere CEP panel, Spotify OAuth). Those cannot be auto-enabled from outside the app, so the installer and `billet_status` say the step plainly instead of claiming the app works. Blender and ComfyUI are the two that can be made fully automatic, and now are.

## ComfyUI 8188 - config edited AND answering, checked (v1.3.5)

Exit 0 from the port-fix script only proves the config was edited. The installer now also checks
whether ComfyUI actually ANSWERS on 8188 after the fix (NSIS section + installer PS). Not
answering because Comfy Desktop is not running yet is an honest INFO, not a failure: start (or
restart) Comfy Desktop and it uses 8188 - port 8000 stays Billet MCP Suite, never kill pythonw.exe.

## Antivirus - detected plainly, not fixed in code

No installer can fix antivirus. If pythonw.exe / venv Python gets quarantined, the tray detects it
(venv gone while server.py is still there, a Windows Defender detection, or a virus note in the
error log) and shows the reason + `tray-server.log` + whitelist steps in the status window.
Whitelist `%LOCALAPPDATA%\davinci-resolve-mcp` and `%LOCALAPPDATA%\Billet Audio Works` in
Windows Security > Virus and threat protection > Exclusions, then re-run Setup.
No internet and the ComfyUI in-app port are the same: plain warning + manual fix, never pretended.

## Virtual display driver - Remote Control screenshots with the monitor off (v1.3.6)

Windows has no screen to read when the monitor is off, so Remote Control
screenshots come back black. The installer offers the **Virtual Display
Driver** (VirtualDrivers, free, MIT licence, SignPath-signed — no
test-signing mode, no reboot needed on most PCs) as an **optional
component, OFF by default** — a driver install needs admin (UAC prompt)
and is a real system change, so the user chooses it knowingly.

- **Install time:** tick Virtual display driver. The installer downloads
  the official driver-only package from GitHub, checks its SignPath
  signature (and logs the ZIP SHA-256), installs it, creates the virtual
  display (1920x1080 @ 60 Hz default, plus 2560x1440 and 3840x2160
  modes) and checks the device reports OK. A driver binary is never
  bundled in the installer — always downloaded from the official source
  and verified.
- **If it fails:** a warning with Retry / Continue / Abort — it never
  fails the whole install. The log is `logs\virtual-display-install-*.log`.
  The official link goes into `logs\manual-downloads.txt` too.
- **Later:** tray right-click > Install virtual display driver (one
  click, elevated), or gateway `virtual_display_fix`. The tray status
  window shows a Virtual display line (present + OK / NOT installed).
- **Uninstall:** uninstalling Billet MCP Suite removes the driver and the
  virtual display cleanly (device + driver package; the SignPath
  certificate stays in TrustedPublisher on purpose — it is a public
  publisher cert, not a secret).
- **Free fallbacks:** Amyuni USBMMIdd (free, WHQL-signed,
  https://www.amyuni.com/downloads/usbmmidd_v2.zip) or a $4-7 HDMI /
  DisplayPort dummy plug. Full comparison:
  `mcp\bridges\virtual-display\README-Virtual-Display.md`.
- **Fast's tower driver is not confirmed yet** — the tower has some
  virtual display driver installed, but which one is still to be
  checked in Device Manager > Display adapters / Monitors.

## Billet MCP Suite Remote Control - combined or standalone (v1.3.1)

Remote Control is its own top-level component group in the installer. **Combined (default):** tick
the Billet MCP Gateway group + Remote Control - it shares the MCP token and the gateway
`remote_*` tools work. **Standalone:** tick ONLY Remote Control - no gateway needed. It generates
its own fixed token once, works direct on port 8002 (Tailscale + token), and other people can use
it the same way: install just Remote Control, turn it on, share the token (tray: Copy Remote
Control Token) with their own Muse / assistant.

## Bridge port - configurable, default 8000 (v1.3.5)

The Billet MCP Suite bridge port is configurable now (Fast: "why can't Billet MCP Suite just use a different
port instead" + "yes port config setting on install and in tray but leave it on 8000 default").
**Default is 8000 everywhere, and existing installs keep 8000 unless the user changes it.**

- **At install:** a Bridge Port page (after Directory, before InstFiles) shows the port in a text
  box, prefilled from the existing install or 8000. Silent installs: `Setup.exe /S /BridgePort=NNNN`.
- **In the tray:** the status window shows "Bridge port: NNN" plainly, with a Change Port button;
  the tray menu has Change Bridge Port. Changing it stops the server, saves the new port, and
  restarts the server on the new port. **The token does not change.**
- **Validation:** 1024-65535, and not a reserved Billet port (8001 gateway, 8002 Remote Control,
  8188 ComfyUI, 9877 Blender, 9878 Ableton, 4455 OBS, 31416 Pro Tools, 4718 LUNA engine, 8790
  LUNA bridge, 38452 Photoshop, 80/443 system). A bad port warns plainly and keeps 8000 - never
  hangs, never aborts.
- **Stored:** registry `HKCU\Software\Billet Audio Works\Billet Pro\BridgePort` + `bridge-port.txt`
  in the install folder (registry wins, file is the fallback). Everything that connects reads it:
  installer checks, tray status / Test Connection / server start, the gateway passthrough
  (`resolve_passthrough` dials the configured port), the finish-page starter, and the Desktop
  starter (reads `bridge-port.txt` at run time, so a tray port change never leaves a stale port).
- **Muse connects on the configured port:** `http://127.0.0.1:<port>/mcp`. If the port was changed,
  the tray status window says the new port plainly - that is the port Muse must use.

**Version 1.1.1** (2026-12-09) — v1.1.0 + **smart dependency
downloads** (Fast asked for it). The installer now downloads what is
missing on whoever's machine, from the official source only — Python
3.12, Node 26 LTS, FFmpeg, VC++ Redist, .NET 8 Desktop Runtime,
Blender (if ticked), ComfyUI (if ticked), OBS (if ticked), Spotify
(if ticked). Already installed = skipped. Offline mode keeps going and
writes `manual-downloads.txt`. Studio / LUNA / Pro Tools / Adobe are
never auto-downloaded. Full table: `DEPENDENCIES.md`.

## Look — installer is Look A, tray skin is switchable (v1.3.5)

No plain / default Windows look anywhere. The installer is Look A
Gunmetal Orange throughout: near-black background (#0E0E12), light text
(#EDEDEF), branded welcome / finish bitmaps, the components tree in
gunmetal with light text, and the custom Start / Bridge Port / Look
pages coloured the same way. The tray icon and the Add/Remove icon are
Fast's new orange 3D B.

The wizard has a **Look page** (after Bridge Port, before Install):
pick the tray's starting skin — Skin 1 Gunmetal Orange (Look A,
approved, #FF6B1A / #1C1C22), Skin 2 Carbon Gold (#D4AF37 / #211D15),
Skin 3 Blueprint Cyan (#35E0E6 / #173A5E, header #2A5A8A), Skin 4
Bunker Dark (#A78BFA / #1D1830). All four match the editor v3 renders.
Silent installs use `Setup.exe /S /Skin=SkinN` (invalid values are
ignored with a log line, never an abort). The tray switches skins live
(right-click the tray icon > Look (skin), or the picker in the status
window) and saves the choice to registry `TraySkin` + `tray-skin.txt`.

## Install / uninstall menu (v1.0.4)

The wizard's Components page is a real menu now — tick what to
install, each part shows its size and description, and the
uninstaller (Settings > Apps > Billet MCP Suite > Uninstall)
shows the SAME menu so you can remove one part without removing
everything. Only the parts you ticked are pre-ticked on uninstall
(recorded in `HKCU\Software\Billet Audio Works\Billet Pro
Bridge\Components`; an install from before v1.0.4 has no record, so
it pre-ticks everything, as the old uninstaller did).

| Component | Size | Required? | What it installs |
|---|---|---|---|
| Billet MCP Suite | ~256 KB | Yes | Bridge files + tray app files, runs the Billet installer |
| Fixed token (recommended) | — | No | One token, reused every start, Muse connects automatically |
| System Tray App | ~64 KB | No | Tray app (no black console window) |
| Billet MCP Gateway (port 8001) | ~110 KB | No | Gateway server + config + tools + Start script (Studio + Blender + ComfyUI + OBS + Spotify) |
| Blender MCP add-on | ~16 KB | No | `billet_blender_addon.py` + `Install-Billet-Blender-Addon.ps1` — installer installs it into every Blender version, enables it and verifies it. Open Blender and its 127.0.0.1:9877 server starts itself; tray Fix Blender add-on is the one-click repair. |
| ComfyUI | — | No | Flag only — gateway connects to ComfyUI on 127.0.0.1:8188 (already on the tower) |
| OBS Studio | ~40 KB | No | `bridges\obs\` — obs-websocket v5 client + setup doc + mock test. Downloads OBS itself from the official source only if missing (winget OBSProject.OBSStudio). One step left in OBS: Tools > WebSocket Server Settings, port 4455, set a password (the gateway reads it from OBS's own config file). Built + mock-tested; live Windows test still needed. |
| Spotify | ~50 KB | No | `bridges\spotify\` — Web API client (auto token refresh) + one-time OAuth helper + setup doc + mock test. Downloads the Spotify desktop app from the official source only if missing (winget SpotifyAB.SpotifyMusic). Still needed: Premium + developer app + one-time OAuth (`spotify_auth.py`). Built + mock-tested; live Windows test still needed. |
| Desktop / Start Menu / Startup / Start Now | — | No | Tray shortcuts / autostart |
| LUNA Bridge | ~2.6 MB | No | `bridges\\luna\\` — Billet LUNA Bridge Add On panel + Node bridge server (127.0.0.1:8790, gateway only). The UA LUNA Builder SDK is already on the tower — detected, never downloaded again. Still needed: in LUNA check Add Ons > Windows > Billet LUNA Bridge, then run `Start-Billet-LUNA-Bridge.ps1`. Built + MockEngine-tested (13/13); live Windows test still needed. |
| Pro Tools / Ableton Live / FL Studio / Premiere Pro / After Effects / Photoshop | ~16–20 KB each | No | **Real components now** (each installs its bridge files + install script; each still needs its one in-app step + a live Windows test — see the app status table below). Pro Tools: PTSL bridge + stub generator; Ableton: Remote Script; FL: device script + PianoRoll script; Premiere: CEP panel; After Effects: COM runner + `.jsx`; Photoshop: COM runner + `.jsx` + UXP `.psjs`. |

### More apps — what ships vs what is still manual (2026-12-10)

Ticking **Billet MCP Gateway** copies the bridge files for the apps below onto the tower (`mcp\bridges\…`). **Live-proven on the tower 2026-12-10: Studio bridge, Blender, ComfyUI only.** Every other app is built + mock-tested only, NOT live-proven — each one still needs its own app-side setup, done by hand, and a live Windows test before anyone claims it works. A missing app is always a warning only: the install continues, and its official download link goes into `logs\manual-downloads.txt`. Adobe apps are never auto-downloaded — link only, install from Creative Cloud.

| App | Ships with the gateway component | Still needed (manual, on the tower / in the app) |
|---|---|---|
| LUNA | `bridges\luna\` — Add On panel (`manifest.json`, `index.html`, `logic.js`, `main.js`) + Node bridge server (`server\luna-bridge-server.mjs`, bundled SDK) + install/start/build scripts (**real component now** — tick LUNA Bridge on the Components page) | In LUNA check Add Ons > Windows > Billet LUNA Bridge, then run `bridges\luna\Start-Billet-LUNA-Bridge.ps1` (bridge on 127.0.0.1:8790). Run the Windows checklist in `bridges\luna\README-Billet-LUNA-Bridge.md`. LUNA 3.1.2.4699 on the tower meets the floor; SDK already installed, never downloaded again. MockEngine-tested on Linux (13/13); render to completion needs a live Windows test. |
| Pro Tools | `bridges\protools\billet_ptsl_bridge.py` + `PTSL_SETUP.md` | Free Avid developer signup (developer.avid.com/scripting) + PTSL certificate installed (`%USERPROFILE%\.avid\ptsl\client.crt` + `client.key`), `pip install grpcio`, generate PTSL stubs from the SDK, then ALWAYS launch Pro Tools as admin (tray: Launch app as admin, or the Start Menu Launch Pro Tools as admin shortcut — WinError 740 otherwise). Tower 2026-12-10: launch failed WinError 740, certificate NOT installed. Built + mock-tested only, NOT live-proven. |
| Ableton Live | `bridges\ableton\device_BilletMCPGateway.py` (Remote Script) | Copy into a `BilletMCPGateway` folder under `Documents\Ableton\User Library\Remote Scripts\`, enable as a control surface (socket 127.0.0.1:9878). Lower priority — LUNA already imports Ableton sets. |
| FL Studio | `bridges\flstudio\device_BilletMCPGateway.py` + `Billet_PianoRoll.pyscript` | Install the device script in FL Studio, set up a virtual MIDI cable (loopMIDI, port “FL MCP”) + JSON mailbox at `%USERPROFILE%\.fl-studio-mcp\`; piano-roll notes apply with one click in FL. |
| Premiere Pro | `bridges\premiere\billet_premiere_bridge.jsx` + `UXP_MIGRATION.md` | Install the Billet CEP bridge panel (file transport — job/result JSON in the jobs folder) + PlayerDebugMode for the unsigned panel; then Window > Extensions > Billet Premiere. Plan the UXP migration before CEP retires Dec 2029. Premiere must be open. Built + mock-tested only, NOT live-proven. |
| After Effects | `bridges\aftereffects\billet_ae_bridge.jsx` + `aerender_run.ps1` | Enable Preferences > Scripting & Expressions > Allow Scripts to Write Files and Access Network; gateway runs the allowlisted `.jsx` via COM. Only worth finishing if Fast has Creative Cloud. |
| Photoshop | `bridges\photoshop\billet_photoshop_bridge.jsx` + `billet_photoshop_uxp.psjs` | Load the UXP bridge (127.0.0.1:38452) for batchPlay / Generative Fill, or run the ExtendScript bridge via COM; Photoshop must be open. |
| OBS Studio | `bridges\obs\obs_client.py` + `OBS_SETUP.md` + `test_obs_client.py` (**real component now** — tick OBS Studio on the Components page) | Enable obs-websocket v5 in OBS (Tools > obs-websocket Settings, port 4455, 127.0.0.1 only), set a password (the gateway reads it from OBS's own config file), open OBS, live-test `obs_status`. Mock-tested on Linux (21 checks); live Windows test still needed. |
| Spotify | `bridges\spotify\spotify_client.py` + `spotify_auth.py` + `spotify_oauth_setup.md` + `test_spotify_client.py` (**real component now** — tick Spotify on the Components page) | Create a Spotify developer app + one-time OAuth on the tower (`python bridges\spotify\spotify_auth.py`); Premium needed for playback. A Muse connector for Spotify also exists for playback/playlists — the tower component is for gateway control. Mock-tested on Linux (29 checks); live Windows test still needed. |
| FFmpeg | — (no bridge file needed) | Already on the tower; the editor and gateway use it as-is. |

### App status 2026-12-10 — what is live-proven, the one step, the link, if it is missing

Live-proven on the tower 2026-12-10: **Studio bridge, Blender, ComfyUI only.** Everything else is **built + mock-tested only, NOT live-proven** — do not claim it works until its bridge answers live with the app open. A missing app is always a warning only: the install continues, a failed app-bridge install asks Retry / Continue / Abort (Abort only if you choose it), and its official download link goes into `logs\manual-downloads.txt` (and the installer prompt + log). Adobe apps are never auto-downloaded — link only, install from Creative Cloud.

| App | Status 2026-12-10 | One-time setup step (in the app) | Download (official) | If not installed |
|---|---|---|---|---|
| Studio | **Live-proven** (bridge, 2026-12-09/10) | Open with a project loaded. Preferences > System > General > External scripting using = Local. | https://www.blackmagicdesign.com/products/davinciresolve | Warning only, install continues. |
| Blender | **Live-proven 2026-12-10** (add-on server answering on 9877) | Nothing by hand — installer / tray Fix Blender add-on installs + enables the add-on. Open Blender and its 9877 server auto-starts. | https://www.blender.org/download/ | Warning only, install continues. |
| ComfyUI | **Live-proven 2026-12-10** (answers on 8188) | Use port 8188 (installer fix script, or Comfy Desktop > Builds > Startup arguments > --port 8188). Start Comfy Desktop. | https://www.comfy.org/ | Warning only, install continues. |
| LUNA | Built + mock-tested only (13/13 MockEngine), **NOT live-proven**. Tower 2026-12-10: Add On NOT installed. | Install the Billet LUNA Bridge Add On from the existing SDK (never re-download it). In LUNA check Add Ons > Windows > Billet LUNA Bridge, then run Start-Billet-LUNA-Bridge.ps1. | https://www.uaudio.com/luna | Warning only, install continues. |
| Pro Tools | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: launch failed WinError 740, PTSL certificate NOT installed. | Free Avid signup + install the PTSL certificate once (developer.avid.com/scripting), generate the stubs, then ALWAYS launch Pro Tools as admin (tray: Launch app as admin, or the Start Menu Launch Pro Tools as admin shortcut). | https://www.avid.com/pro-tools | Warning only, install continues. Pro Tools is never downloaded. |
| Ableton Live | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: was "not found" (gateway checked only standard paths). | In Live: Preferences > Link, Tempo & MIDI > Control Surface > pick BilletMCPGateway, then restart Live. | https://www.ableton.com/en/live/ | Warning only, install continues. Live is never downloaded. |
| FL Studio | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: was "not found". | In loopMIDI create a port named "FL MCP" and leave loopMIDI running. In FL: Options > MIDI settings — enable the "FL MCP" port, Controller type BilletMCPGateway, restart FL Studio. | https://www.image-line.com/fl-studio-download/ | Warning only, install continues. FL Studio is never downloaded. |
| Premiere Pro | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: was "not found". | CEP panel Billet Premiere installed (PlayerDebugMode set). In Premiere: Window > Extensions > Billet Premiere. | https://www.adobe.com/products/premierepro.html | Warning only, install continues. Adobe apps are never auto-downloaded. |
| After Effects | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: was "not found". | In After Effects: Edit > Preferences > Scripting & Expressions > Allow Scripts to Write Files and Access Network ON. | https://www.adobe.com/products/aftereffects.html | Warning only, install continues. Adobe apps are never auto-downloaded. |
| Photoshop | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: launch timed out at 30 s (slow start, not failure). | Just open Photoshop (Creative Cloud sign-in). Generative Fill only: load billet_photoshop_uxp.psjs in the UXP Developer Tool. | https://www.adobe.com/products/photoshop.html | Warning only, install continues. Adobe apps are never auto-downloaded. |
| OBS Studio | Built + mock-tested only (21 checks), **NOT live-proven**. Tower 2026-12-10: WebSocket 4455 NOT enabled. | In OBS: Tools > WebSocket Server Settings — enable the server, port 4455, set a password (the gateway reads it from OBS's own config file — nothing else to set). | https://obsproject.com/download | Warning only, install continues. |
| Spotify | Built + mock-tested only (29 checks), **NOT live-proven**. Tower 2026-12-10: NOT authorised (no OAuth). | One-time OAuth: run mcp\bridges\spotify\spotify_auth.py and log in. Premium needed for playback. | https://www.spotify.com/download/ | Warning only, install continues. |

You can check all 12 at once from the tray: right-click the tray icon > **Check all apps** (tray v1.0.13). It lists each app as Found / Not found, with its setup step and download link. The tray also has **Launch app as admin** — pick an app (Pro Tools first) and it launches elevated.

Uninstall stops the server first, then asks separately (default
No) whether to remove the downloaded bridge folder and whether to
delete the fixed token file. Your Studio projects are
never touched, and ComfyUI / LUNA / your 3D Library are never
uninstalled by this.

**Version 1.0.3** (2026-12-09) — v1.0.2 + Kill Switch tray menu item only.
Everything else is v1.0.2 unchanged.

**Version 1.0.2** (2026-12-09) — see "What was fixed in v1.0.2" below.
The installer title, the status window and the tray tooltip all say
v1.0.2, so you can tell the new build from the old `Billet-MCP-Pro-Setup
(2).exe` (v1.0.0) and from v1.0.1.

Why v1.0.2 exists: v1.0.1 installed and finished, but in the field the
OLD tray was still the one running — v1.0.1 kept the newest tray
process, which was an old pre-1.0.1 copy, and the new tray then exited
silently. So right-click still just opened another status window, and
after "Restart Server (use fixed token)" the status showed Stopped
with the server never coming back up. v1.0.2 kills ALL old tray copies
first and starts exactly one new tray.

This installer works on **any Windows system with Studio 18.5+
(free or Studio)** — not just one machine. It finds Studio generally
(running process, standard folders on every drive, registry, shortcuts,
PATH, custom folders) and lets you pick Resolve.exe by hand if it is
installed somewhere unusual. No usernames, drives, or install folders
are hard-coded.

## If Studio is installed somewhere unusual

The installer now finds Studio itself — you normally do nothing:

1. It first checks for a **running Studio** process and uses its exact
   location (most reliable).
2. Then standard folders on **every drive** (`C:\`, `D:\`, `E:\`, …),
   `Program Files` and `Program Files (x86)`, custom folders under
   `<drive>:\Blackmagic Design`, the registry (App Paths and Uninstall
   keys, 64- and 32-bit views), Start Menu / Desktop shortcuts, and
   `Resolve.exe` on PATH.
3. It accepts **both the free edition and Studio, 18.5+**. Free
   Studio reaches the bridge through the in-app bridge instead of
   external scripting — that is a warning, not a failure.
4. If it still cannot find Studio, a **file picker appears** — browse
   to your `Resolve.exe` and the install continues. To find it
   yourself: right-click the Billet MCP Suite icon > **Open file location**,
   or Task Manager > `Resolve.exe` > **Open file location**.
5. If the bridge is **already installed** (or a server is already
   answering on port 8000), the installer **continues anyway** even
   when Resolve.exe's folder cannot be found — the tray and server
   work when Studio is open. It only stops when there is no bridge
   and no Studio at all, after the picker.

The install log lists every location that was checked, so a failure
is never a guessing game.

## What was fixed in v1.0.2 (2026-12-09) — v1.0.1 did NOT fix it in the field

1. **Kill ALL old trays first.** v1.0.1's cleanup kept the newest tray
   process — which was an OLD pre-1.0.1 tray (no mutex, modal window,
   Click on both buttons) — and the new tray then saw it and exited
   silently, so Fast kept running OLD code. v1.0.2 closes EVERY tray
   powershell process (any version) at the start of the install, logs
   how many it closed, and starts exactly ONE new tray at the end.
   The new tray also kills any old-version tray copies it finds when
   it starts. Studio and the Billet MCP Suite server are never touched by this.
2. **No console window at all.** The old launcher used
   `start "" /min powershell ...`, which still creates a minimized
   console window per launch — those are the "~20 Billet MCP Suite windows"
   in Alt-Tab. Shortcuts now launch `powershell.exe` directly with
   `-WindowStyle Hidden` (no .bat), and the .bat itself hands off to a
   new `Start-Billet-MCP-Pro-Tray.vbs` (wscript) that launches hidden
   powershell and returns at once. Nothing stays in Alt-Tab.
3. **Global mutex + bring to front.** The mutex is now
   `Global\BilletProTrayApp`, held for the tray's lifetime. A second
   copy sets a `Global\BilletProTrayShowStatus` event — the running
   tray sees it on its timer and brings its status window to the
   front — then the second copy exits. It never opens a window itself.
4. **Status window singleton race fixed.** The form is now assigned
   to the singleton variable IMMEDIATELY after it is created, before
   any slow call (token read / server check). The old code did the
   slow calls first and only assigned at the end, so a second click
   during that window made a second form.
5. **Right-click menu stays open.** The `MouseClick` handler is gone
   entirely — it fired for both buttons and the window it opened
   stole focus and closed the menu after a couple of seconds. Only
   `MouseUp` is used now: Right = show the menu manually at the
   cursor, Left = status window only. Balloon tips and pop-ups are
   suppressed while the menu is open.
6. **Server no longer ends up Stopped after Restart (use fixed
   token).** The old code slept 1 second after stopping the old
   server — not enough. The old server was still answering, so
   Start-Server thought "a server is already running", returned true
   without starting anything, and the old server then died. Now
   Restart waits up to 10 seconds until port 8000 is actually free
   before starting, and Start-Server retries once after 2 seconds
   (port in TIME_WAIT) and copes with a log file still locked by the
   dying server (it uses a timestamped log instead of failing). If
   it still cannot start, the REAL reason is shown in the status
   window and written to `tray-server.log`.
7. **No more auto-pop-up window after a menu pick.** Restart Server
   (use fixed token) and Regenerate Token used to call Show-StatusForm
   unconditionally at the end — that is why the window kept popping
   up by itself. Now they only show it if it was already open.
8. **Start failures are visible.** Every server start attempt and
   failure reason is written to
   `%LOCALAPPDATA%\davinci-resolve-mcp\logs\tray-server.log`, and the
   status window shows the reason under the Test line when the status
   is Stopped.

## What was fixed in v1.0.1 (2026-12-09)

1. **Numbered install logs.** Every run now writes its own log —
   `install-001.log`, `install-002.log`, … — in
   `%LOCALAPPDATA%\Billet Audio Works\Billet Pro\logs\`, never
   overwriting the last run. `install-latest.txt` in the same folder
   names the newest one, and `install-latest.log` is a copy of it. The
   error pop-up and the Finish page show the EXACT numbered log path
   for that run. After a failure, send Muse the HIGHEST numbered log
   (or the latest file). The last 20 logs are kept; older ones are
   pruned. If the install folder is not writable, the fallback is
   `%TEMP%\Billet-MCP-Pro-logs\install-NNN.log`.
2. **Visible progress indicator.** The progress bar now moves
   (marquee) while the long PowerShell step runs, and the details list
   shows each phase live as it happens — Studio check, Python, Node,
   ffmpeg, fixed token, bridge setup, doctor, tray install, start
   server. The page says the step can take 2–5 minutes and not to
   click Cancel. If you do click Cancel, it asks for confirmation
   first, and the log records it as "cancelled by user" (a file called
   `install-cancelled.txt` is left in the logs folder) — not as a
   failure.
3. **Duplicate windows fixed.** The tray is a proper single instance
   (named mutex + a check for another powershell.exe running
   `Billet-MCP-Pro-Tray.ps1`): a second copy just exits, it never opens
   another window. The status window is a singleton too — clicking
   the tray icon again just brings the open window to the front — and
   it has no separate Alt-Tab entry, so Alt-Tab can never pile up
   ~20 Billet MCP Suite windows again. Close / X / Escape close the window
   only; the tray and the server keep running. The new installer
   cleans up the orphans left by the old build on first run: it closes
   duplicate tray processes (keeping the newest one) without touching
   Studio or the Billet MCP Suite server.
4. **Fixed-token switchover.** The tray used to see the old manual
   server on port 8000 and leave it alone, so the fixed token NEVER
   took effect. New tray menu item: **Restart Server (use fixed
   token)**. With a Yes/No confirmation, it stops the old manual
   server and starts the tray server with the fixed token, then shows
   "Fixed token active" in the status window. Nothing kills the old
   server silently on install — only that explicit menu choice does.
5. **Tray clicks work.** Right-click = the context menu (Start / Stop
   / Restart / Restart Server (use fixed token) / Regenerate Token /
   Show Token / Show Status / Open Latest Log / Open Studio / Quit).
   Left-click = the status window only. The window never blocks the
   UI thread, so Close and all buttons respond.
6. **Status window extras.** A **Test Connection** button checks the
   server on port 8000 with the fixed token and shows PASS / PARTIAL /
   FAIL in the window. It also shows the version (v1.0.1), the server
   PID, the token status (fixed token active / session token), and the
   Studio path. **Open Latest Log** in the tray menu opens the newest
   numbered install log in Notepad.
7. **Post-install verify.** Before Finish, the installer checks the
   files really landed, the fixed token file exists, and — if Start
   Now was ticked — that the server answers on port 8000. If anything
   fails it shows the exact numbered log path and what failed; it
   never says success when it is not.
8. **Inverted file check fixed.** The old "belt and braces" check in
   the installer showed the failure box when the tray file EXISTS
   (the jump was backwards). It now uses an unambiguous label jump.
   The installer also no longer creates a second set of shortcuts:
   Setup.exe owns the shortcuts, and the PowerShell script skips its
   own shortcut step when run from Setup.exe.
9. **Edition detection fixed.** Studio 21.0.2.4 was wrongly labelled
   "Free" — it is Studio. The installer now checks the registry
   Uninstall DisplayName for the matching install location ("Studio edition" vs "free edition") and says "Unknown" instead
   of guessing Free.
10. **Quieter checks.** The port-8000 check no longer throws a noisy
    `unauthorized` error into the log (silent TCP check instead), and
    the token-file lock now uses a proper .NET ACL instead of an
    `icacls` call with an invalid `(R,W)` parameter. The token is
    still created even if locking fails.

## What was fixed in the earlier builds (2026-12-09)

Two real bugs from Fast's install.log, both fixed in the bundled files:

1. **Studio detection matched the installer itself.** The running-process
   check matched any process name starting with "Resolve", so while
   Setup.exe was running it found `C:\Downloads\Billet-MCP-Pro-Setup (2).exe`
   and called it "Studio Free v1.0.0". Now it matches the EXACT process
   name `Studio` only, only accepts a file literally named `Resolve.exe`
   whose product is Studio, and checks the standard path
   `C:\Program Files\Blackmagic Design\DaVinci Resolve\Resolve.exe`
   FIRST, explicitly, before any process search.
2. **Token generation crashed on Windows PowerShell 5.1.**
   `RandomNumberGenerator::Fill` does not exist in .NET Framework 4.x —
   it threw `MethodNotFound` and the install died with exit code 1 at the
   fixed-token step. Now it uses `Create()` + `GetBytes()`, which works
   in PowerShell 5.1 and 7. Fixed in both the installer and the tray app
   (Regenerate Token had the same bug).
3. **File picker could not show under the installer.** It needs an STA
   thread; the installer ran PowerShell MTA, so the picker always threw.
   Setup.exe now launches PowerShell with `-STA`, and the script checks
   the apartment first and logs clearly instead of throwing.
4. **Doctor check is no longer fatal.** A doctor failure used to throw
   "Install finished with failures" at the summary even when all the
   files checked out. Doctor and the Studio-detection result are now
   informational only; only a real operation failure stops the install.

## ⚠️ WHAT TO RUN — read this first

**ONLY run `Billet-MCP-Suite-Setup.exe`. That is the installer.**

- **Do NOT run** the Desktop shortcut called **"Billet Pro Installer"**
  — that was the v1.0.0 bug. It ran the PowerShell script directly, the
  black window flashed and vanished, and nothing happened. The fixed
  installer **removes that shortcut** and never creates it again.
- **Do NOT run** `Install-Billet-MCP-Pro.bat` as the installer — same
  problem. It is only for advanced manual re-runs, and it now pauses
  instead of vanishing.
- If you still see a **"Billet Pro Installer"** shortcut on your
  Desktop from the broken v1.0.0 install, **delete it** (right-click >
  Delete). It points at nothing useful. Also delete the broken
  **"Billet Pro Tray"** shortcut if clicking it says "can't locate
  the file" — the fixed Setup.exe will make a new, working one.
- Then run the **new `Billet-MCP-Suite-Setup.exe`** (v1.0.2).
  It is safe to re-run over the broken install — it skips what is
  already installed and fixes what is missing. Your old manual server
  is still running and working; the fixed installer will **not kill
  it** — the tray app will use it instead of starting a second server.

## What the wizard should look like

Double-click `Billet-MCP-Suite-Setup.exe` on the tower. You should see a
proper wizard, NOT a black window:

1. **Welcome** — what it installs, and what it does not.
2. **License** — the Billet Audio Works licence.
3. **Components** — tick or untick what you want:
   - **Billet MCP Suite (required)** — installs the files and runs
     the installer. Pulls Python 3.12 and Node.js LTS only if they are
     missing, and runs the bridge setup only if it is not already done.
   - **Fixed token — Muse connects automatically (recommended, on)** —
     makes one strong token on first install and reuses it every start.
     See "The token — send it to Muse once" below.
   - **System Tray App (on)** — runs the server in the background, no
     black window.
   - **Desktop Shortcut / Start Menu Shortcut (on)** — Billet MCP Suite Tray
     shortcuts, plus an Uninstall shortcut in the Start Menu.
   - **Start Tray App with Windows (on)** — tray (and server) start when
     Windows starts.
   - **Start the server now after install (on)** — starts everything as
     soon as setup finishes.
4. **Install location** — you can change the folder. Default is
   `%LOCALAPPDATA%\Billet Audio Works\Billet Pro`.
5. **Install** — a progress page. The bar KEEPS MOVING while the
   installer works (it can take 2–5 minutes — that is normal, it is
   not stuck), and the details list shows each step as it happens.
   If this fails, the wizard STOPS with a visible error and tells you
   the exact numbered log path — it no longer pretends it worked and
   jumps to Finish. Before Finish, it verifies the files landed, the
   fixed token file exists, and the server answers on port 8000.
6. **Finish** — done. Open Studio with your project loaded.

If you ever see only a black window that flashes and disappears,
you did NOT run Setup.exe — you ran the old .bat / script. Close it
and run `Billet-MCP-Suite-Setup.exe` instead.

## How to tell it worked

- A tray icon appears by the clock (bottom-right): the Billet knob
  icon — dark gunmetal dial, orange glowing ring, 3D gold B in the
  center. If you do not see it, click the little up-arrow (^) by the
  clock to show hidden tray icons.
- Left-clicking the tray icon opens the status window (dark, orange
  accents) with Running / Stopped, port 8000, and the token with a
  **Copy Token** button. It also shows the version (v1.0.1), the
  server PID, the token status, the Studio path, and a **Test
  Connection** button.
- Right-clicking the tray icon shows the menu — including
  **Restart Server (use fixed token)** (use this once to switch from
  the old manual server to the fixed token) and **Open Latest Log**.
- If the server cannot start, the tray app now SHOWS you the error
  (a pop-up with the reason and the log path) instead of silently
  having no icon.
- If a server is already running (your old manual black-window
  server), the tray says so and uses it — it does not kill it and
  does not fail.

## If it fails — where the log is (NUMBERED logs, v1.0.1)

- Install logs: `%LOCALAPPDATA%\Billet Audio Works\Billet Pro\logs\`
  - `install-001.log`, `install-002.log`, … — one file per run, never
    overwritten. The last 20 are kept.
  - `install-latest.txt` — names the newest numbered log.
  - `install-latest.log` — a copy of the newest numbered log.
  - `install-progress.txt` — one line per phase, with timestamps.
  - `install-cancelled.txt` — only present if you clicked Cancel.
  - Fallback if the install folder is not writable:
    `%TEMP%\Billet-MCP-Pro-logs\install-NNN.log`.
- Server log: `%LOCALAPPDATA%\davinci-resolve-mcp\logs\server.log`
- Server error log: `%LOCALAPPDATA%\davinci-resolve-mcp\logs\server-error.log`
- Tray / server-start log (v1.0.2): `%LOCALAPPDATA%\davinci-resolve-mcp\logs\tray-server.log` — every start attempt and failure reason, so a "Status: Stopped" is never unexplained. If the server will not start, send this file (it never contains a token).
- **Send Muse the HIGHEST numbered log** (or the latest file) after a
  failure — or a screenshot of the error pop-up, which shows the exact
  numbered log path. Running Setup.exe again after fixing it is safe.
  You can also open the newest log from the tray: right-click the tray
  icon > **Open Latest Log**.

## The token — send it to Muse once

The installer creates **one fixed token** on first install and saves it
only on the tower, at
`%LOCALAPPDATA%\davinci-resolve-mcp\.mcp-token`, with user-only
permissions. The server uses that same token every time it starts, so:

1. After installing, click the tray icon (bottom-right, by the clock)
   and open **Show Status**.
2. Press **Copy Token** and send it to Muse **once**.
3. After that, Muse remembers it and connects automatically. You do
   **not** need to send it again — not after a restart, not after a
   reinstall.

That token lives only in two places: on your tower, and in Muse's secure
store. It is only reachable over your private Tailscale network — it is
not on the internet, and it is never written into the installer files,
never logged, and never sent anywhere by itself.

- **Regenerate Token** (right-click the tray icon): makes a brand-new
  fixed token and restarts the server. Send the new one to Muse once.
- **If you unticked the fixed-token option** during setup, the server
  makes a new token every start instead, and you have to send the fresh
  one each time (the old behaviour).
- **Uninstalling** asks whether to delete the token file — the default
  is **No**, so a reinstall keeps the same token and Muse still connects.

## The tray app — how to find it and use it

Look in the **system tray, bottom-right by the clock**, for the Billet
knob icon (dark gunmetal dial, orange glowing ring, 3D gold B in the
center). If you do not see it, click the little up-arrow (^) by the
clock to show hidden tray icons.

- **Left-click or double-click** the icon: opens the status window
  (dark, orange accents) with Running / Stopped, port 8000, the project
  note, and the current token — with a **Copy Token** button. The
  window also shows the version (v1.0.1), the server PID, the token
  status, and the Studio path, and has a **Test Connection** button.
  Clicking the icon again just brings the open window to the front —
  it never opens a second one. Close / X / Escape close the window
  only; the tray and the server keep running.
- **Right-click** the icon for the menu:
  - **Start Server** / **Stop Server** / **Restart Server**
  - **Restart Server (use fixed token)** — stops the old manual
    server (with confirmation) and starts the tray server with the
    fixed token. Use this once to switch over from the old server.
  - **Regenerate Token** — new fixed token, restarts the server
  - **Show Token** / **Show Status** — opens the status window
  - **Open Latest Log** — opens the newest numbered install log
  - **Open Studio**
  - **Kill Switch — kill all Billet + restart clean** (v1.0.3, permanent
    rule for all Billet software) — runs the Billet Quick Editor's
    `Billet-Kill-Switch.ps1`: kills the editor, the tray, the MCP
    server and any engine runs, verifies they are gone, then restarts
    ONE editor + the tray cleanly. NEVER kills Studio itself
    and NEVER touches projects. If the Billet Quick Editor is not installed,
    it stops just the MCP server and says so. Same Kill Switch as the
    editor's red button / Ctrl+Shift+K and the Start Menu shortcut.
  - **Quit** — closes the tray app only. The server keeps running.
    Use Stop Server first if you want the server stopped too.
    (If the server was started outside the tray app — the old black
    window — Stop Server will tell you to close that window instead.
    The tray app never kills a server it did not start, except for the
    explicit "Restart Server (use fixed token)" choice above.)
- **Finding the tray in Task Manager:** it runs as **powershell.exe**
  (Windows PowerShell), NOT as "Billet MCP Suite Tray" — the tray process
  is the powershell.exe whose Command line contains
  `Billet-MCP-Pro-Tray.ps1` (Details tab, add the Command line column).
  The tray PID is shown in its tooltip and on the status window, and
  written to `%LOCALAPPDATA%\davinci-resolve-mcp\logs\tray.pid`.
  The MCP server itself is **pythonw.exe running server.py**. Kill ALL
  tray copies at once with:
  `Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*Billet-MCP-Pro-Tray*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }`
  (v1.0.2 does this automatically at install time — run it by hand
  only if you need to clear a stuck tray yourself. It never touches
  Studio or the server.)
- The server runs in the background with **no black console window**.
- If the tray icon is ever missing, double-click the **Billet MCP Suite Tray**
  shortcut on the Desktop (or in the Start Menu). The tray app starts
  the server by itself when it launches.
- To stop it starting with Windows, delete **Billet MCP Suite Tray** from
  the Startup folder (press Win+R, type `shell:startup`, Enter).

## Uninstall

Settings > Apps > **Billet MCP Suite** >
Uninstall — or the **Uninstall** shortcut in the Start Menu under
Billet Audio Works > Billet MCP Suite. The uninstaller stops the
server, removes the tray app, shortcuts, Startup entry and registry
entry, then asks:

- **Remove the downloaded bridge folder?** Default **No** — keeping it
  makes a reinstall fast. Your Studio projects are never
  touched either way.
- If you keep the bridge folder, it also asks about the **token file**.
  Default **No**, so a reinstall keeps the same token.

## After the install, every time you want Muse to edit

1. In Studio: **Preferences > System tab > General > "External scripting
   using" = Local.** (One-time setting, but check it if the connection
   ever stops working.)
2. Open Studio with your project loaded, for example **Bay 8 Studio Miami**.
3. The tray app should already be running (it starts with Windows).
   If it is not, double-click **Billet MCP Suite Tray** on the Desktop.
4. Muse connects automatically with the fixed token. No need to send
   anything again.

## The files in this folder

- `Billet-MCP-Suite-Setup.exe` — **the installer. Double-click this.**
- `Billet-MCP-Pro-Setup.nsi` — the installer script it was built from
  (NSIS 3.09, `makensis Billet-MCP-Pro-Setup.nsi`).
- `Install-Billet-MCP-Pro.ps1` — the installer logic the Setup.exe runs.
  You do not need to run it yourself.
- `Billet-MCP-Pro-Tray.ps1` — the system tray app. The installer copies it
  into the bridge folder.
- `Start-Billet-MCP-Pro-Tray.bat` / `Start-Billet-MCP-Pro-Tray.vbs` /
  `Start-Billet-MCP-Pro.bat` — starters the installer copies into place.
  The .vbs (v1.0.2) launches the tray with no console window at all;
  the shortcuts launch hidden powershell.exe directly and do not use
  the .bat. `Install-Billet-MCP-Pro.bat` is the old
  wrapper — do not use it as the installer, use Setup.exe. It now
  pauses instead of vanishing if you do run it.
- `Stop-Billet-MCP-Pro.ps1` — helper the uninstaller uses to stop the server.
- `BilletAudioWorks-License.txt` — the licence shown in the wizard.
- `branding/` — Look A artwork: `welcome.bmp` + `header.bmp` (wizard),
  `hero.jpg` (tray status window), `billet.ico` (installer, tray and
  shortcut icon — the APPROVED 3D knob icon, orange ring, 3D gold B),
  `look-a-approved.webp` (the look Fast approved).
  The wordmark is text only — no logo file exists yet. If Fast sends
  his logo file / brand colours, they can be swapped in.
- All finished files live in this goal folder (one place per project)
  so Fast does not have to dig back through conversations to find them.

## If something goes wrong

- **Running Setup.exe again is safe.** It skips anything that is
  already installed and only fixes what is missing.
- If Python or Node will not install, right-click PowerShell, choose
  **Run as administrator**, and run Setup.exe again from there.
- If the server starts but Muse cannot reach it, check that Studio is
  open with your project, and that the tray icon shows Running.
- If the token stops working (for example after Regenerate Token),
  copy the current token from the tray status window and send it to
  Muse once.

## What it does NOT do

- It does not download or install Studio.
- It does not change your projects or timelines.
- It does not send the token anywhere by itself — the tower cannot push
  a message into Muse chat. You send the token once, Muse remembers it.
- It does not start editing anything. It only gets the bridge installed
  and the server running. You still tell Muse what to edit, and Muse
  does the edit.

## GitHub PDF — standing rule (2026-12-09, Fast)

Every Billet Audio Works software repo on GitHub always ships with a product
description PDF in the repo (root / `docs/`), plus a matching `README.md` with the
same description. The PDF tells everything the software does.
- PDF: `docs/Billet-MCP-Pro-GitHub.pdf` (3 pages)
- Matching GitHub README: `docs/GITHUB-README.md` (copy to the repo root as `README.md`)
- Template + rule: `files/GITHUB-PDF-TEMPLATE.md` (in the Billet Audio Works goal folder)

## Instruction Manual + Tooltips — standing rule, all Billet software

Fast 2026-12-09: every Billet product gets a detailed Instruction Manual (screenshots / real pictures, very simple) with shortcuts right in it, and optional tooltips (default ON, toggleable, saved). For the tray/bridge, see `INSTRUCTIONS-Billet-MCP-Pro-Tray.md` in this folder — tray menu, fixed token, logs, Kill Switch (**Ctrl+Shift+K**). Tray icon tooltip shows status + PID; every menu item explains itself in one line.

## Instruction Manual + Tooltips — standing rule, all Billet software

Fast 2026-12-09: every Billet product gets a detailed Instruction Manual (screenshots / real pictures, very simple) with shortcuts right in it, and optional tooltips (default ON, toggleable, saved). For the tray/bridge, see `INSTRUCTIONS-Billet-MCP-Pro-Tray.md` in this folder — tray menu, fixed token, logs, Kill Switch (**Ctrl+Shift+K**). Tray icon tooltip shows status + PID; every menu item explains itself in one line.
