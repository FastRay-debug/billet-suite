# Billet LUNA Bridge — Add On + Node bridge server

**Status: BUILT. MockEngine-tested here (13 unit tests + full HTTP bridge test against the mock engine). NOT yet tested live on Windows / in LUNA — that is the one step left, and it needs Fast on the tower. Do not claim it works on Windows until the checklist below passes.**

LUNA is Universal Audio's DAW. Fast has **LUNA 3.1.2.4699** on the tower — that meets the 3.1.2+ requirement for Add Ons.

## What it is

Two parts, both built:

1. **The Add On panel** — `manifest.json`, `index.html`, `logic.js`, `main.js`, `vendor/luna.global.js`.
   A floating window in LUNA (Add Ons > Windows > Billet LUNA Bridge; also movable to the browser panel). Transport buttons, live track list with mute/solo, bridge status. It is the human UI.
2. **The Node bridge server** — `server/luna-bridge-server.mjs` (+ `server/vendor-sdk/` — the SDK build bundled with Billet, Apache 2.0).
   Loads the LUNA Builder SDK, connects to LUNA's engine on localhost:4718, and serves the HTTP endpoints in `luna_tools_spec.json` on **127.0.0.1:8790** for the Billet MCP Gateway only. This is the machine API — the gateway's `luna_*` tools call it.

## Why two parts (read this before "fixing" it)

A LUNA Add On panel is a **web page. It cannot listen on a port.** That is why the earlier design ("the Add On serves 127.0.0.1:8790") was wrong in detail, and why this build corrects it:

- LUNA's engine listens on **4718**. The SDK talks to it over WebSocket (`Luna.connect()`).
- The bridge server is a small Node process that loads the SDK and talks to the engine — the same shape as UA's own **Spark MCP** example, whose `server/` folder is a Node MCP server that loads the SDK from `vendor/`.
- `ua-builder serve` ALSO defaults to port 8790 — that is the **dev server** for the panel page. Do not run `ua-builder serve` and the bridge server at the same time; the bridge owns 8790 in production.

## Files

| File | What it is |
|---|---|
| `manifest.json` | What LUNA reads: id `com.billetaudioworks.luna-bridge`, title, window 900×600, targets window + browser, categories AI Tools / Workflow / Mixing & Mastering / Import & Export, min LUNA 3.1.2, network `127.0.0.1:8790` (so the panel can check the bridge) |
| `index.html` | The panel page (Billet look: near-black, burnt-orange accent) |
| `logic.js` | ALL engine logic, no DOM — shared by the panel and the bridge server, so both do exactly the same thing |
| `main.js` | Panel DOM wiring only |
| `vendor/luna.global.js` | The SDK as a script-tag bundle (built from `@uaudio/luna-builder-sdk`, Apache 2.0; refreshed by `ua-builder pack`) + `LICENSE-UA-SDK.txt` |
| `server/luna-bridge-server.mjs` | The Node HTTP bridge (127.0.0.1:8790), SDK resolution, all 17 endpoints + `/health` |
| `server/vendor-sdk/index.js` | Bundled SDK build so the server works even if the tower SDK is somewhere else |
| `Start-Billet-LUNA-Bridge.ps1` | Start the bridge server (single-instance, Node 22+ check, logs) |
| `Install-Billet-LUNA-Addon.ps1` | Install the Add On into LUNA (detects the SDK, never re-downloads it) |
| `Build-Billet-LUNA-Addon.ps1` | Build + test + pack `Billet-LUNA-Bridge.lunaaddon` from source |
| `tests/billet-luna.test.js` | 13 Vitest tests against `Luna.MockEngine` |
| `luna_tools_spec.json` | The exact HTTP contract (gateway tool ↔ endpoint) |
| `billet_luna_addon_stub.md` | SUPERSEDED — the spec it held is now built; kept only so old links land somewhere true |

## The SDK — already installed on the tower, do NOT reinstall it

Fast said: the UA LUNA Builder SDK is **already downloaded and installed on the tower** — Claude Code installed it, then Fast did it in the terminal.

So:
- The installer and the scripts **detect** the SDK generally (env `BILLET_LUNA_SDK`, then `%USERPROFILE%\luna-builder-sdk`, `Documents\`, `Downloads\`, `Desktop\`, `C:\`, `D:\`, `%LOCALAPPDATA%`, npm global, `node_modules` next to the Add On) and **never download it again** if found.
- The bridge server does not even need the tower SDK to run — it uses the bundled `server/vendor-sdk/`. The tower SDK is needed for `ua-builder install` / `ua-builder pack` (building and installing the Add On).
- **Still to confirm from Fast:** where exactly the SDK landed on the tower (which folder), whether he built/installed any Add On yet, and whether LUNA shows the Add On. If `ua-builder` is on PATH, `ua-builder doctor` answers most of it.

## Endpoints (all 17, via the gateway's `luna_*` tools)

| Gateway tool | Endpoint | What it does |
|---|---|---|
| `luna_status` | `GET /health` | Bridge up? LUNA connected? Session open? |
| `luna_session_brief` | `GET /session_brief` | Tracks, inserts, markers, tempo, loop (Spark shape) |
| `luna_session_info` | `GET /session_info` | Session, tracks, clips, tempo, transport, sample rate |
| `luna_transport` | `POST /transport` | play / stop / record / loop on-off, go to a marker |
| `luna_track_list` | `GET /track_list` | Name, type, level, pan, mute, solo, colour |
| `luna_set_track` | `POST /set_track` | Fader / pan / mute / solo (one undo step) |
| `luna_render` | `POST /render` | Bounce main bus to WAV (`bounceMain`); MP3 = LUNA's own export (whole session) |
| `luna_export_stems` | `POST /export_stems` | Mix / instrumental / acapella / TV mix / per-track stems |
| `luna_midi_edit` | `POST /midi_edit` | Write MIDI notes on a track |
| `luna_plugin_shootout` | `POST /plugin_shootout` | Up to 3 UADx candidates, print each, Fast picks by ear |
| `luna_close_session` | `POST /close_session` | Close (optional save first) |
| `luna_save_session` | `POST /save_session` | Save |
| `luna_create_track` | `POST /create_track` | audio / midi / instrument / bus |
| `luna_set_tempo` | `POST /set_tempo` | 20–300 BPM |
| `luna_add_clip` | `POST /add_clip` | Audio (import path + insert clip) or MIDI notes |
| `luna_automation` | `POST /automation` | Read/write volume + pan automation |
| `luna_list_sessions` | `GET /list_sessions` | Recent `.luna` sessions (from LUNA's recent list) |
| `luna_open_session` | `POST /open_session` | Open by path or package uid |

Every endpoint returns `{"ok": true, ...}` or `{"ok": false, "error": "<code>", "message": "<plain words>"}`. Nothing ever fakes success. `render` / `export_stems` / `plugin_shootout` accept `"wait": false` to return as soon as the render has started (state `running`) instead of waiting for it to finish.

## How to use it on the tower (Fast)

1. Install Billet MCP Suite, tick **LUNA Bridge** on the Components page (it is a real component now, not greyed-out).
2. Open LUNA 3.1.2+ and a session.
3. Add Ons > Windows > **Billet LUNA Bridge** — it should be listed and open. If it is not there, run `Install-Billet-LUNA-Addon.ps1` (in the installed `mcp\bridges\luna\` folder) or double-click `Billet-LUNA-Bridge.lunaaddon`.
4. Start the bridge server: run `Start-Billet-LUNA-Bridge.ps1` (same folder). It logs to `%LOCALAPPDATA%\Billet Audio Works\MCP\logs\luna-bridge-*.log`.
5. In the gateway: `luna_status` should answer `ok:true` with the session name. Then `luna_session_brief`, `luna_transport`, etc. work.

## What was verified here (and what was NOT)

Verified on Linux, 2026-12-09:
- **13/13 Vitest tests pass** against `Luna.MockEngine` (`npm test`): session brief, transport play/stop + bad-action rejection, set_track, set_tempo range rejection, create_track, midi_edit, automation read/write + unsupported-parameter rejection, session_info, render start, plugin shootout start.
- **Full HTTP bridge test against the mock engine**: bridge server (`--mock`) answered `/health`, `/session_brief`, `/track_list`, `/set_track` (fader 0.75 + mute applied), `/transport` play, `/midi_edit`, `/create_track`, `/automation` read, `/save_session`, `/list_sessions`, `/render` (wait:false — bounce started, state `running`, file path returned), `/plugin_shootout` (wait:false — UA 1176 inserted, print path returned). Bad actions return `ok:false` with a code, never fake success.
- Gateway: `billet_mcp_server.py` compiles; `luna_status` now hits `/health`; `_luna_dispatch` timeout raised 15s → 60s for renders; `test_billet_mcp.py` passes (see report).
- `ua-builder` manifest rules checked against the SDK's `docs/MANIFEST.md`: Windows Add Ons folder is `%ProgramData%\Universal Audio\LUNA\Add Ons`; categories are valid SDK category names; `network` lists `127.0.0.1:8790` so the panel may check the bridge.

NOT verified (needs live LUNA on Windows):
- **Render / export / shootout to completion.** The MockEngine never advances a render from `running` to `completed` (its `/renders/start` sets `running` and stops there), so `render.done()` cannot complete against the mock. On real LUNA it should — the SDK's own live check (`examples/check-jobs.mjs`) does exactly this. This is the top live-test item.
- The Add On actually loading in Windows LUNA 3.1.2.4699, the panel opening, `ua-builder install` on the tower, the bridge connecting to the real engine on 4718.
- `export_stems` instrument/acapella split (it keys on track names containing vocal/vox/voice/lead — rename a track if the split is wrong).
- `open_session` by path (it matches LUNA's recent list; a session never opened in LUNA needs its package uid).

## Windows verification checklist (run on the tower, in order)

- [ ] LUNA version is **3.1.2.4699** (Fast confirmed) — good, meets the floor.
- [ ] Node 22+ installed? (`node --version` in PowerShell.)
- [ ] Where is the SDK? (`ua-builder doctor`, or `Get-Command ua-builder`.) Record the folder.
- [ ] `Billet-LUNA-Bridge.lunaaddon` — built? (`Build-Billet-LUNA-Addon.ps1`, or already packed.)
- [ ] Add On installs — double-click the `.lunaaddon`, no error; or `Install-Billet-LUNA-Addon.ps1`.
- [ ] LUNA → **Add Ons > Windows > Billet LUNA Bridge** — listed and opens.
- [ ] Start the bridge server — `Start-Billet-LUNA-Bridge.ps1` — it serves `127.0.0.1:8790`. Check: `Invoke-RestMethod http://127.0.0.1:8790/health` returns JSON.
- [ ] Open a real session (e.g. "Three Step") — `luna_session_brief` returns real track names, tempo, markers.
- [ ] `luna_transport` play/stop actually moves the playhead in LUNA.
- [ ] `luna_set_track` fader move is visible in LUNA's mixer.
- [ ] `luna_render` (wait, default) produces a WAV file in `C:\Rap Tyght\LUNA Exports`.
- [ ] Undo: every bridge action appears in LUNA's undo history (SDK guarantee — if an action cannot be undone, stop and report it).

**If any step fails:** record exactly which step and the error. Do not claim the bridge works until the checklist passes.

## Honest limits

- **No audio streaming.** The SDK carries MIDI and control only — it does not carry audio. An Add On / bridge cannot hear live input, so there is no live level metering and no live listening.
- **No DSP plug-ins.** Add Ons are workflow tools, not instruments or processing plug-ins — UA forbids building instruments / plug-ins with the SDK. `plugin_shootout` loads *existing* UADx plug-ins and prints them.
- **No file picker in LUNA 3.1.0** — the bridge must be given paths, not ask LUNA to browse. (3.1.2 is the floor here.)
- **LUNA 2 sessions are encrypted on disk** — LUNA 3 projects are readable.
- **Windows is untested for this bridge** until the checklist above passes. Several community Add Ons say macOS only; the SDK docs mention Windows, LUNA 3.0+ runs on Windows, and 3.1.2 includes Windows fixes — but that is not proof this bridge works there.

## Fallbacks if the Add On route stalls on Windows

1. **MCU (Mackie Control Universal)** — LUNA supports up to 6 MCU control surfaces: volume, pan, mute, solo, record enable, transport, loop/click, automation modes. A virtual MIDI port speaking MCU gives transport + mixer control with no SDK at all (no plug-in, clip or MIDI editing).
2. **File watch** — watch `.luna` bundles and the exports folder for new bounces / stems; read tempo, track names, markers from LUNA 3 session files where readable.
3. **UI automation — last resort only.** Brittle, breaks on every LUNA update, not recommended, not in the build.

## Security

- Bridge server binds `127.0.0.1:8790` only — gateway only, never the tailnet, never the public internet.
- The Add On makes no network calls of its own except checking the bridge on `127.0.0.1:8790` (declared in the manifest's `network` field, which LUNA asks the user to allow).
- No token, password, or session path is ever logged by the Add On or the bridge server.
- Kill Switch never kills LUNA while a session is open unless Fast says so.

## Sources

- UA LUNA Builder SDK: github.com/uaudio-labs/luna-builder-sdk (`@uaudio/luna-builder-sdk`, Apache 2.0, Node 22+), `npx ua-builder`, docs `QUICKSTART.md` / `MANIFEST.md` / `PROTOCOL.md` / `llms.txt`
- LUNA 3.1.2 release notes, 19 Nov 2026 (help.uaudio.com) — Add Ons, Add Ons Browser, Builder Accounts
- Spark MCP Add On (universe.uaudio.com) — the proven panel + Node server pattern this bridge follows
- MCU control surfaces in LUNA: help.uaudio.com ("Using MCU Control Surfaces with LUNA", up to 6 surfaces)
