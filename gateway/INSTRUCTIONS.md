# Billet MCP Gateway — Instruction Manual

**Very simple. Follow the pictures and the steps. One step at a time.**
**No jargon. If a word is new, it is explained right where you see it.**

> **How to use this manual**
> 1. Look at the picture / diagram first.
> 2. Do step 1. Then step 2. Then step 3.
> 3. Every action shows its shortcut right next to it.
> 4. Tooltips are ON by default. Hover over any button and a short plain-word hint pops up. Turn them off in Settings — they stay off until you turn them back on.
> 5. Stuck? Press **Ctrl+Shift+K** — the Kill Switch. It never touches Studio or your projects.

**Standing rule (all Billet software):** every product gets a manual like this, shortcuts right in the manual, and optional tooltips.

---

## What Billet MCP Gateway is — in one picture

```
  You talk to Muse
        |
        v
  Billet MCP Gateway  (port 8001, one fixed token, Tailscale only)
        |
        +-- Studio  (bridge port, default 8000)  — timelines, grades, effects
        +-- Blender           (port 9877)  — build parts, render, export
        +-- ComfyUI           (port 8188)  — queue prompts, get renders
        +-- LUNA / Pro Tools / Ableton / more — see ALL_APPS.md (Pro Tools + Ableton built, needs Windows live test)
```

**One server. One token. Muse drives all three from here. Your tower does the work.**

---

## Contents — with shortcuts right in the list

| Chapter | What you will do | Shortcut |
|---|---|---|
| 1. Start it | Turn Billet MCP Gateway on | — |
| 2. Check it is up | See all three lights green | — |
| 3. Studio — what Muse can do | Timelines, grades, effects | **~** |
| 4. Blender — what Muse can do | Build parts, render | — |
| 5. ComfyUI — what Muse can do | Qwen builds, ZImage renders | — |
| 6. The token | Send it once, reuse it | — |
| 9. All the other programs | Blender, ComfyUI, LUNA, Pro Tools, Adobe, OBS, Spotify, FFmpeg | — |
| 7. Kill Switch | Stop everything stuck | **Ctrl+Shift+K** |
| 8. If something goes wrong | Fix it in 1 minute | — |

**Locked keys — the same in every preset, in all Billet software:**
**`~` fullscreen panel · `Ctrl+~` second monitor · `Ctrl+Shift+K` Kill Switch**

---

**Installing? No app needs to be open.** You do NOT need Studio, Blender, ComfyUI, LUNA, Pro Tools, Ableton, FL Studio, Premiere Pro, After Effects, Photoshop, OBS, Spotify, or FFmpeg open to install - install with everything closed. The installer installs files, scripts, panels and bridges; every live / connection check is deferred to first launch or first use, logged as `[DEFERRED]`, never a pop-up, never a failure at install time. The one-time in-app steps (pick a control surface in Live, turn on the scripting preference in After Effects, load a panel in Premiere) happen later, inside the app, when you first use it.

---

## 1. Start it

1. **Copy the `mcp/` folder** to `%LOCALAPPDATA%\Billet Audio Works\MCP\` on the tower (one time).
2. **Blender add-on — nothing to do by hand.** The installer (Billet MCP Suite Setup, Blender add-on ticked) installs the add-on into every Blender version, enables it and verifies it. Open Blender and its 127.0.0.1:9877 server starts itself. If it ever stops working, one click fixes it: tray right-click > **Fix Blender add-on**, or the gateway tool `blender_fix_addon`.
3. **Start ComfyUI.** Leave it running.
4. **Run `Start-Billet-MCP.ps1`.** It finds Python, generates the fixed token once, and starts the gateway hidden on port **8001**.
5. **Send the token it prints to Muse — once.** Muse reuses it. Never put the token in a file, a chat log, or a screenshot.

Log: numbered `billet-mcp-001.log`, `billet-mcp-002.log`, … in the MCP folder.

---

## 2. Check it is up

1. **Ask Muse:** "Check Billet MCP Gateway status."
2. **You should see:** Studio green, Blender green, ComfyUI green — one call, `billet_status`.
3. **If one is red:** the status tells you what was checked — which path, which port — and what to do next. It never pretends it is up when it is not.

---

## 3. Studio — what Muse can do

- **Timelines:** list, make a new one, never touch Timeline 1.
- **Grades:** CDL / LUTs, per clip. Verify with a gallery still.
- **Effects:** Fusion templates, Zoom Punch, Shake, Flash, Glitch.
- **Speed / transitions / fades / keyframes:** need Studio 21.1+. On 21.0.2.4 they fail — that is a Studio limit, not a Billet bug. Fast upgraded to 21.2.1.7 — re-check the run log for what works now.

---

## 4. Blender — what Muse can do

- **Scene info:** what is in the scene, right now.
- **Run a script:** only allowlisted script files — for example `Billet-Parts-Blender.py`. No random code.
- **Render:** make the picture / video of the part.
- **Export:** `.fbx` / `.obj` / `.gltf`.
- **List parts:** check the library first — reuse a part before building a new one. Library: `C:\Rap Tyght\AI\3D Library`.

**Blender cannot be driven from outside its own process** — that is why there is an add-on. The add-on runs a small socket on port 9877, localhost only, and does the work on Blender's main thread. Since add-on v0.3.0 the server auto-starts when Blender opens — there is no Start Server button to click any more (the sidebar button is still there if you ever stop it by hand).

---

## 5. ComfyUI — what Muse can do

- **Queue a prompt:** send a job to ComfyUI.
- **Get the output:** the render comes back, saved categorised into the library.
- **List models:** this is how your exact checkpoint names get confirmed — **no guessing**.
- **Interrupt:** stop a job that is going wrong.
- **System stats:** is ComfyUI busy, how much memory is it using?

**Pipeline — remember this:**
- **Qwen** builds the 3D shape (slow, structural).
- **ZImageTurbo** renders it beautifully (fast, few steps, great quality).
- **Qwen builds, ZImage renders.**

**Model names are PLACEHOLDERS until Fast confirms them.** Never run with a guessed checkpoint.

**Security:** ComfyUI has **zero built-in auth** — its native API is the same API its web page uses. That is why the gateway is the only front door. ComfyUI on port 8188 binds localhost only. Never expose it to the internet.

---

## 6. The token

1. **Generated once** by `Start-Billet-MCP.ps1`.
2. **Stored only on the tower:** `%LOCALAPPDATA%\Billet Audio Works\MCP\.billet-mcp-token`, user-only.
3. **No token value in any file here, in chat, or in logs** — only a fingerprint.
4. **Wrong / no token → 401.** That means the token is wrong, or the old server is running again. Restart the tray/server with the fixed token and send it again.

---

## 7. Kill Switch — Ctrl+Shift+K

1. **Press Ctrl+Shift+K** — or the red KILL SWITCH button, or Start Menu > Billet Kill Switch.
2. It kills the gateway + Blender + ComfyUI + Billet MCP Suite Remote Control.
3. It restarts clean, one copy.
4. **It NEVER kills Resolve.exe. It NEVER touches projects.**

---

## 7b. Billet MCP Suite Remote Control — click + live screen (port 8002)

This is **Billet MCP Gateway**, not Billet MCP Suite. Billet MCP Suite is the Studio
bridge on the configured bridge port (default 8000 - the installer Bridge Port page or the tray Change Bridge Port setting; the tray status window shows the current port, and the gateway passthrough dials it). Remote Control is the click agent + live screen
on port 8002, and it reuses the Billet MCP Gateway fixed token.

1. **Tick it** in Billet-MCP-Suite-Setup.exe: Billet MCP Suite Remote Control.
   Installing it does NOT start it.
2. **Turn it ON** when you want Muse testing on your screen: tray
   right-click > Billet MCP Suite Remote Control - Start, or Start Menu >
   Billet Audio Works > Billet MCP Suite Remote Control, or
   `mcp\remote\Start-Billet-MCP-Remote.ps1`.
3. **Turn it OFF** when you don't: tray right-click > Billet MCP Suite
   Remote Control - Stop, or `mcp\remote\Stop-Billet-MCP-Remote.ps1`,
   or Kill Switch (Ctrl+Shift+K).
4. **What Muse can do with it:** see your screen as near-live stills
   (1-5 pictures a second — NOT true video), click installer windows
   and Studio, click a button by name (e.g. Retry), press a key, type
   text. After every click Muse looks at a new screenshot to see what
   happened.
5. **What Muse cannot do:** see true video, click when it is off,
   click without the token, or click from anywhere that is not
   Tailscale. Every command is written to `remote-audit.log` — read
   it any time to see exactly what Muse did. Typed text is never
   logged. No host app needs to be open to start it.
6. **Screenshot blocked by antivirus (v0.6.1):** Windows Defender may
   flag the screenshot helper — a network service taking screenshots
   looks like a remote-access tool, even though the helper is plain
   .NET screen capture (no downloads, no encoded commands, no
   obfuscation). Remote Control does NOT fail silently: `/screen.jpg`
   and the gateway `remote_screenshot` return "SCREENSHOT BLOCKED BY
   ANTIVIRUS" with whitelist steps, and `remote_status` /
   `/api/status` report `screenshot_last_error` in plain words.
   Whitelist `%LOCALAPPDATA%\Billet Audio Works` in Windows Security
   > Virus and threat protection > Exclusions (or restore it from
   Protection history > Quarantine), then restart Remote Control.

Full instructions: `mcp\remote\README-Billet-MCP-Pro-Remote-Control.md`.
Gateway tools: `remote_status`, `remote_screenshot`, `remote_click`,
`remote_click_button`, `remote_key`, `remote_type`, plus `remote_start` / `remote_stop` for on/off (209 tools total,
gateway v0.6.6). **Not live-tested on Windows yet.**

### 7c. Remote Control — combined or standalone (v1.3.1)

**Combined (default):** install Billet MCP Gateway + Remote Control together. Remote Control shares
the MCP token and the gateway `remote_*` tools above work.
**Standalone:** install ONLY Remote Control (its own component group in Billet-MCP-Suite-Setup.exe,
no gateway needed). It generates its own fixed token once, works direct on port 8002
(Tailscale + token), and other people can use it the same way: install just Remote Control,
turn it on, share the token (tray: Copy Remote Control Token) with their own Muse / assistant.
No gateway on 8001 is needed to click or stream the screen.

### 7d. TOP RULE — it should always be able to continue, and just work (Fast, 2026-12-10)

Installer / tray / gateway / Remote Control must NEVER get stuck, die, or do anything weird.
Every step gets a timeout, logs the real reason, and continues with the rest — never hang forever,
never exit 1 on a first failure, never grey out Cancel, never die silently, never pretend success.
Every service that dies gets a watchdog / restart attempt + a clear tray status + log.
Silent install (`Setup.exe /S`) also starts Remote Control + server by default (`/NoStart` to
skip, `/StartRemote` / `/StartServer` for one only). Antivirus cannot be fixed in code — it is
detected plainly (tray shows the reason + `tray-server.log` + whitelist steps).

### 7e. Virtual display — so Remote Control screenshots work with the monitor off (v0.6.4)

**Why:** Windows has no screen to read when the monitor is off, so Remote
Control screenshots come back black. A virtual display driver gives Windows
a screen that is always on, even with no monitor plugged in.

1. **Tick it** in Billet-MCP-Suite-Setup.exe: Virtual display driver.
   It is **OFF by default** on purpose — installing a driver needs admin
   (UAC prompt) and is a real system change, so you choose it knowingly.
   It is free (Virtual Display Driver, MIT licence, SignPath-signed —
   no test-signing mode, no reboot needed on most PCs).
2. **Or one click later:** tray right-click > Install virtual display
   driver, or gateway tool `virtual_display_fix`. The tray status
   window shows a Virtual display line (present + OK / NOT installed).
3. **What it does:** downloads the official driver-only package from
   GitHub, checks its SignPath signature, installs it, creates the
   virtual display (default 1920x1080 @ 60 Hz, plus 2560x1440 and
   3840x2160 modes), and checks the device reports OK.
4. **If it fails:** the install keeps going — a virtual display failure
   is a warning, never a failed install. Retry / Continue / Abort.
   The log is `logs\virtual-display-install-*.log`.
5. **Uninstall:** uninstalling Billet MCP Suite removes the driver and
   the virtual display cleanly.
6. **Manual fallback:** download it yourself from
   https://github.com/VirtualDrivers/Virtual-Display-Driver/releases
   — or, if that driver does not suit your PC, Amyuni USBMMIdd
   (https://www.amyuni.com/downloads/usbmmidd_v2.zip, free, WHQL-signed)
   or a $4-7 HDMI / DisplayPort dummy plug (a plug that pretends to be
   a monitor — the most reliable option, works before Windows boots).
   Full comparison: `mcp\bridges\virtual-display\README-Virtual-Display.md`.
   **Fast's tower driver is not confirmed yet** — the tower has some
   virtual display driver installed, but which one is still to be
   checked in Device Manager > Display adapters / Monitors.

Gateway tools: `virtual_display_status`, `virtual_display_fix`.

---

## 8. If something goes wrong

| Problem | Do this |
|---|---|
| Gateway on 8001: empty reply | It is not installed / not started yet. Run `Start-Billet-MCP.ps1` on the tower. |
| 401 unauthorised | Token is wrong or the old server is running. Restart with the fixed token, send it again. |
| Blender: not connected | Open Blender once (server auto-starts on open). Still not connected? Tray right-click > Fix Blender add-on, or gateway `blender_fix_addon`. `blender_status` says plainly whether the add-on is installed. |
| ComfyUI: no models listed | ComfyUI is not running, or the checkpoint names are still placeholders. Confirm the exact filenames with Fast. |
| Something stuck | **Kill Switch — Ctrl+Shift+K.** Then start again, one step at a time. |
| Still stuck? | Send the newest numbered log (`billet-mcp-001.log` …). It never contains a token. |

---

## Glossary — plain words

| Word | Means |
|---|---|
| MCP | The bridge that lets Muse drive an app on your tower. |
| Gateway | The one front door. Everything goes through it. |
| Token | A secret password for the server. Send it once, reuse it. Never share a screenshot of it. |
| Port | A door number on the computer. 8002 = Billet MCP Suite Remote Control, 8001 = Billet MCP Gateway, 8000 = Billet MCP Suite (Studio bridge, default - configurable, see below), 8188 = ComfyUI, 9877 = Blender. |
| Tailscale | The private network between Muse and your tower. Not the public internet. |
| Tooltip | A short hint that pops up when you hover over a button. |

---

*Manual v1.0 — 2026-12-09, updated 2026-12-10. Billet MCP Gateway v0.6.7. Full tool list: `tools.json` (209 tools, including 8 remote_* tools, blender_fix_addon, virtual_display_status / virtual_display_fix and the 5 ollama_* tools). Full app matrix: `ALL_APPS.md`. Remote Control: `remote/README-Billet-MCP-Pro-Remote-Control.md`.*

---

## 9. All the other programs — full control (v0.6.7)

Billet MCP Gateway now drives **14 programs** from the one gateway, one token. **209 tools.**

1. **Check what is up first** — run `billet_status`. It lists every program, what was found, what was checked, and what is missing. Nothing is claimed working until its bridge answers.
2. **Studio** — timelines, speed, transitions, fades, grades, Fusion animated zoom. Inspector keyframes do not work — use `fusion_animated_zoom` instead. See `FUSION.md`.
3. **Blender** — build parts, materials, cameras, lights, render. Reuse a library part first (`blender_append_from_library`).
4. **ComfyUI** — Qwen builds the part, ZImage renders it. Check model names first (`comfyui_list_models`) — never guess a checkpoint.
5. **LUNA / Pro Tools / Ableton Live / FL Studio** — your music. **LUNA is built (gateway v0.5.0, Billet LUNA Bridge Add On + Node bridge server, 13/13 MockEngine tests):** tick its component in the Billet MCP Suite installer, then in LUNA check Add Ons > Windows > Billet LUNA Bridge and run `bridges/luna/Start-Billet-LUNA-Bridge.ps1`. The UA LUNA Builder SDK is already on the tower — detected, never downloaded again. Fast's LUNA is 3.1.2.4699, which meets the 3.1.2+ floor. Render to completion still needs a live Windows test (checklist in `bridges/luna/README-Billet-LUNA-Bridge.md`). Pro Tools is built (gateway v0.4.2, PTSL bridge): tick its component in the Billet MCP Suite installer, then do the free Avid signup + certificate once and generate the stubs (`bridges/protools/PTSL_SETUP.md`), then ALWAYS launch Pro Tools as admin (tray right-click > Launch app as admin, or the Start Menu Launch Pro Tools as admin shortcut — WinError 740 otherwise). Ableton Live is built too (Remote Script, socket 9878): tick its component, then in Live pick BilletMCPGateway as a control surface once (Preferences > Link, Tempo & MIDI) and restart Live (`bridges/ableton/ABLETON_SETUP.md`). **FL Studio is built too (gateway v0.5.0, device script + PianoRoll script + loopMIDI):** tick its component, then open loopMIDI, create a port named "FL MCP" and leave loopMIDI running; in FL Studio go to Options > MIDI settings, enable the "FL MCP" port, set its Controller type to BilletMCPGateway, and restart FL Studio (`bridges/flstudio/LOOPMIDI_SETUP.md`). All four still need a live Windows test with the app open.
6. **Adobe** — After Effects and Photoshop are built (gateway v0.4.2, real COM dispatch): tick their components in the Billet MCP Suite installer, open the app, do the one step (After Effects: Edit > Preferences > Scripting & Expressions > Allow Scripts to Write Files and Access Network; Photoshop: nothing for most tools — Generative Fill only needs the `.psjs` loaded in the UXP Developer Tool), then Muse can work in it. **Premiere Pro is built too (gateway v0.5.0, CEP panel + `.jsx`, file transport):** tick its component in the Billet MCP Suite installer, restart Premiere, then Window > Extensions > Billet Premiere (`bridges/premiere/CEP_INSTALL.md`). Still needs a live Windows test with Premiere open.
7. **OBS** — record / stream. Built + mock-tested on Linux; on the tower enable the WebSocket server in OBS first, set the password once (`bridges/obs/OBS_SETUP.md`), then live-test `obs_status`.
8. **Spotify** — search and play. Built + mock-tested on Linux; needs the one-time OAuth on the tower (`python bridges/spotify/spotify_auth.py`), and Premium for playback — then live-test `spotify_status`.
9. **Passwords / Connections (gateway v0.6.3)** — one place for every secret: run `passwords_status`. It says, for OBS, Spotify, Pro Tools, LUNA, Blender, ComfyUI, Studio and the gateway, what each secret is for, whether it is set, and how to set it. Statuses only — no password, token or certificate value is ever shown. OBS: the gateway reads the WebSocket password from OBS's own config file (nothing else to set); `passwords_set_obs` saves a fallback password on the tower only. OBS auth is never silently disabled. The tray has the same list: right-click the tray icon > Passwords / Connections, with Set OBS password there.
10. **FFmpeg** — probe, transcode, thumbnails, trim. Only files under `C:\Rap Tyght` / the 3D Library / project folders — other paths are refused on purpose.
11. **Virtual display (gateway v0.6.4)** — so Remote Control screenshots work with the monitor off. Run `virtual_display_status` to see if a virtual display driver is present; `virtual_display_fix` installs the free Virtual Display Driver in one click. Also in the installer (OFF by default) and the tray (Install virtual display driver). See section 7e above and `bridges/virtual-display/README-Virtual-Display.md`.
12. **Ollama — local AI coding help (gateway v0.6.6; app_launch added v0.6.7)** — the tower's own local model, no cloud, no API key, no usage charged. `ollama_status` says if Ollama is up and which models are installed (`qwen3-coder:30b` is already downloaded — never pull it again); `ollama_chat` / `ollama_generate` talk to it silently, no terminal window and no typing on Fast's screen; `ollama_review_code` asks it to review a Billet file. `app_launch` with app `ollama` starts it (`ollama serve`, OLLAMA_MODELS pointed at the first existing models dir in config so it serves the already-downloaded models). Qwen Code (the terminal app) is the same model for Fast to type to — the gateway never drives it by typing. First reply after idle can take ~3.5 minutes while the 17 GB model loads, so the default timeout is 600 s. Its findings are a second opinion — verify before acting on them. See `bridges/ollama/README.md`.

13. **Silent file copy (gateway v0.6.6)** — `billet_write_file` copies a file onto the tower through the gateway itself: no visible PowerShell, no typing on Fast's screen. Only Billet folders are allowed (3D Library, Billet scripts, Billet Audio Works data, Billet-Review, gateway dir); anything else is refused. Max 10 MB per file, SHA-256 verified when given, existing files refused unless overwrite=true (old file backed up first), every copy logged to `logs/file-copies.log`. It never runs a shell and never executes what it writes.

14. **Background-activity indicator (gateway v0.6.6 + tray v1.0.17)** — `billet_activity` reports what background work is running right now (job, plain-language summary, started time) plus the last 10 finished jobs. The gateway also writes `activity.json` next to itself while any long tool runs. The tray polls it every 2 s: while a job runs the tray icon lights up orange / pulses with a glowing dot, the tooltip says "WORKING: <what> (<elapsed>s)", and a menu item + status line show the same. Idle = the normal orange B icon. If activity.json is stale (>30 s old while busy) the tray assumes the gateway died mid-job and goes back to idle — never stuck lit.

15. **Billet Overlay — floating 3D tachometer (v1.0.0, installer component)** — a small draggable window that floats on top of everything, showing GPU / CPU / RAM + the same background activity. The gauge face is the real Billet Dial part render from the 3D Library (falls back to the shipped Billet Knob render). Start it from the tray menu ("Floating tachometer (show)") or the Start Menu. Needs Python 3.10+ with tkinter. Full manual: `overlay/INSTRUCTIONS.md`.

**If a tool says `ok: false` and names a bridge that is not running — that is the truth, not a failure.** Follow the install step it names, then try again. The gateway never pretends an app action worked.

### App status 2026-12-10 — what is live-proven, the one step, the link, if it is missing

Live-proven on the tower 2026-12-10: **Studio bridge, Blender, ComfyUI only.** Everything else is **built + mock-tested only, NOT live-proven** — do not claim it works until its bridge answers live with the app open. A missing app is always a warning only: the install continues, and its official download link goes into `logs\manual-downloads.txt`. Adobe apps are never auto-downloaded — link only, install from Creative Cloud.

| App | Status 2026-12-10 | One-time setup step (in the app) | Download (official) | If not installed |
|---|---|---|---|---|
| Studio | **Live-proven** (bridge, 2026-12-09/10) | Open with a project loaded. Preferences > System > General > External scripting using = Local. | https://www.blackmagicdesign.com/products/davinciresolve | Warning only, install continues. |
| Blender | **Live-proven 2026-12-10** (add-on server answering on 9877) | Nothing by hand — installer / tray Fix Blender add-on installs + enables the add-on. Open Blender and its 9877 server auto-starts. | https://www.blender.org/download/ | Warning only, install continues. |
| ComfyUI | **Live-proven 2026-12-10** (answers on 8188) | Use port 8188 (installer fix script, or Comfy Desktop > Builds > Startup arguments > --port 8188). Start Comfy Desktop. | https://www.comfy.org/ | Warning only, install continues. |
| LUNA | Built + mock-tested only (13/13 MockEngine), **NOT live-proven**. Tower 2026-12-10: Add On NOT installed. | Install the Billet LUNA Bridge Add On from the existing SDK (never re-download it). In LUNA check Add Ons > Windows > Billet LUNA Bridge, then run Start-Billet-LUNA-Bridge.ps1. | https://www.uaudio.com/luna | Warning only, install continues. |
| Pro Tools | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: launch failed WinError 740, PTSL certificate NOT installed. | Free Avid signup + install the PTSL certificate once (developer.avid.com/scripting), generate the stubs, then ALWAYS launch Pro Tools as admin (tray: Launch app as admin). | https://www.avid.com/pro-tools | Warning only, install continues. Pro Tools is never downloaded. |
| Ableton Live | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: was "not found" (gateway checked only standard paths). | In Live: Preferences > Link, Tempo & MIDI > Control Surface > pick BilletMCPGateway, then restart Live. | https://www.ableton.com/en/live/ | Warning only, install continues. Live is never downloaded. |
| FL Studio | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: was "not found". | In loopMIDI create a port named "FL MCP" and leave loopMIDI running. In FL: Options > MIDI settings — enable the "FL MCP" port, Controller type BilletMCPGateway, restart FL Studio. | https://www.image-line.com/fl-studio-download/ | Warning only, install continues. FL Studio is never downloaded. |
| Premiere Pro | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: was "not found". | CEP panel Billet Premiere installed (PlayerDebugMode set). In Premiere: Window > Extensions > Billet Premiere. | https://www.adobe.com/products/premierepro.html | Warning only, install continues. Adobe apps are never auto-downloaded. |
| After Effects | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: was "not found". | In After Effects: Edit > Preferences > Scripting & Expressions > Allow Scripts to Write Files and Access Network ON. | https://www.adobe.com/products/aftereffects.html | Warning only, install continues. Adobe apps are never auto-downloaded. |
| Photoshop | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: launch timed out at 30 s (slow start, not failure). | Just open Photoshop (Creative Cloud sign-in). Generative Fill only: load billet_photoshop_uxp.psjs in the UXP Developer Tool. | https://www.adobe.com/products/photoshop.html | Warning only, install continues. Adobe apps are never auto-downloaded. |
| OBS Studio | Built + mock-tested only (21 checks), **NOT live-proven**. Tower 2026-12-10: WebSocket 4455 NOT enabled. | In OBS: Tools > WebSocket Server Settings — enable the server, port 4455, set a password (the gateway reads it from OBS's own config file — nothing else to set). | https://obsproject.com/download | Warning only, install continues. |
| Spotify | Built + mock-tested only (29 checks), **NOT live-proven**. Tower 2026-12-10: NOT authorised (no OAuth). | One-time OAuth: run mcp\bridges\spotify\spotify_auth.py and log in. Premium needed for playback. | https://www.spotify.com/download/ | Warning only, install continues. |

You can check all 12 at once from the tray: right-click the tray icon > **Check all apps**. It lists each app as Found / Not found, with its setup step and download link.

## 10. Opening an app — Billet MCP Gateway can start it for you

If ComfyUI, Blender or LUNA is not open, Muse can open it — ask it to, and
it will. It checks first if the app is already running, so it never opens a
second copy. If the app is not on your computer at all, it will tell you
what it checked and what to install, instead of pretending it worked.

- ComfyUI — opens Comfy Desktop, waits until it answers on port 8188.
- Blender — opens Blender. The Billet add-on server auto-starts when Blender opens (add-on v0.3.0) — no button to click. If the add-on was never installed, `blender_fix_addon` installs + enables it first.
- LUNA — opens LUNA. The Billet Add On inside LUNA only answers once LUNA
  is open with a session, and the bridge server (`Start-Billet-LUNA-Bridge.ps1`)
  must be running on 127.0.0.1:8790.
- After Effects / Photoshop — open with `app_launch`. The bridge runs in
  the open app through COM, so the app must be open first; then the one
  in-app step (After Effects scripting preference, Photoshop UXP load for
  Generative Fill only).
