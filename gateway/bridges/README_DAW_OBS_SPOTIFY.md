# Billet MCP Gateway — DAWs + OBS + Spotify + ComfyUI expansion

**Bridges for Pro Tools, LUNA, Ableton Live, FL Studio, OBS Studio,
Spotify, and the ComfyUI expansion.** Gateway tools for these live in
`../daw_obs_spotify_comfy_tools.json` (40 tools — the parent
integrates them into `tools.json`; this file does not touch it).

> Status 2026-12-09: **OBS + Spotify + FL Studio are BUILT** — real clients,
> mock-tested on Linux (OBS `test_obs_client.py` 21 checks, Spotify
> `test_spotify_client.py` 29 checks, FL Studio `../test_fl_premiere.py`
> 97 checks incl. the device-script + gateway + PianoRoll tests, gateway
> suite 62 checks), gateway dispatch wired. **Not run on Windows / the
> tower yet — live test still needed, with the app open.** The other
> bridges in this file are as written before. No EXE/zip here. Every bridge
> reports what it checked and never fakes success.

## Files

| File | What it is |
|---|---|
| `protools/billet_ptsl_bridge.py` | Pro Tools bridge — PTSL gRPC (127.0.0.1:31416), falls back to an honest not-installed error if grpc / stubs / certificate are missing |
| `protools/PTSL_SETUP.md` | Avid signup + certificate install steps |
| `luna/billet_luna_addon_stub.md` | LUNA Bridge Add On build spec + Windows verification checklist |
| `luna/luna_tools_spec.json` | Exact Add On HTTP endpoints (127.0.0.1:8790) the gateway calls |
| `ableton/device_BilletMCPGateway.py` | Ableton Live Remote Script — localhost socket 127.0.0.1:9878, JSON in/out |
| `flstudio/device_BilletMCPGateway.py` | FL Studio device script — JSON mailbox, transport/mixer/channels/patterns |
| `flstudio/Billet_PianoRoll.pyscript` | FL Piano Roll script (on demand) — applies Muse's queued notes, one click |
| `flstudio/Install-Billet-FL-Bridge.ps1` | FL Studio installer — finds FL64.exe generally, copies both scripts into FL's user-data folder, verifies by hash, tries winget for loopMIDI (run by the Billet MCP Suite installer when FL Studio is ticked) |
| `flstudio/LOOPMIDI_SETUP.md` | loopMIDI install + "FL MCP" port + FL MIDI settings, step by step |
| `obs/obs_client.py` + `obs/OBS_SETUP.md` + `obs/test_obs_client.py` | OBS client — stdlib-only WebSocket (handshake + framing by hand), obs-websocket v5, 127.0.0.1:4455. The one bridge the gateway calls directly. Setup doc + mock-server test (21 checks, all passing on Linux). |
| `spotify/spotify_client.py` + `spotify/spotify_auth.py` + `spotify/spotify_oauth_setup.md` + `spotify/test_spotify_client.py` | Spotify Web API client (stdlib-only, auto token refresh, honest Premium / no-device / not-authorised errors) + one-time OAuth helper + setup doc + mock-API test (29 checks, all passing on Linux). |
| `comfyui/README.md` | ComfyUI expansion notes (gateway-side, native API — no bridge file needed) |
| `../daw_obs_spotify_comfy_tools.json` | 39 new tool definitions (MCP format, like `tools.json`) |

## Install steps (tower, per app — do only the ones Fast uses)

### Pro Tools — needs Avid signup + certificate (free, once)

1. Pro Tools 2022.9+ on the tower (any tier incl. Intro).
2. Free signup at **developer.avid.com/scripting**, download the SDK.
3. Install the certificate: `%USERPROFILE%\.avid\ptsl\client.crt` +
   `client.key` (or set `BILLET_PTSL_CERT`).
4. `pip install grpcio grpcio-tools`, generate stubs from the SDK's
   `ptsl.proto` into `bridges\protools\ptsl\` (Avid's files, tower only).
5. Open Pro Tools; test:
   `echo '{"command": "probe"}' | python bridges\protools\billet_ptsl_bridge.py`
   Full steps: [`protools/PTSL_SETUP.md`](sandbox://workspace/goals/billet-audio-works-plugin-company/files/mcp/bridges/protools/PTSL_SETUP.md)

### LUNA — needs Windows verification first

1. LUNA **3.1.2 or later** (About menu — record the exact version).
2. Node 22+ on the tower.
3. Build the Billet LUNA Bridge Add On with Claude Code + the LUNA
   Builder Tools plugin (`/plugin marketplace add
   uaudio-labs/luna-builder-sdk`), per
   [`luna/billet_luna_addon_stub.md`](sandbox://workspace/goals/billet-audio-works-plugin-company/files/mcp/bridges/luna/billet_luna_addon_stub.md)
4. Double-click the `.lunaaddon` to install; open from Add Ons > Windows;
   serve on `127.0.0.1:8790`.
5. Run the Windows verification checklist in the stub doc **before
   claiming it works on Windows**. If it fails: MCU fallback
   (transport + mixer only, virtual MIDI port).

### Ableton Live — Remote Script install

1. Copy `ableton/device_BilletMCPGateway.py` into a folder named
   `BilletMCPGateway` under
   `%USERPROFILE%\Documents\Ableton\User Library\Remote Scripts\`.
2. Live > Preferences > Link, Tempo & MIDI > Control Surface:
   pick **BilletMCPGateway** (Input/Output: None).
3. Restart Live. Socket opens on `127.0.0.1:9878`
   (9877 is Blender's — Billet assigns Ableton 9878).
4. Any edition works (Standard and Suite both load Remote Scripts);
   Max for Live is NOT needed.

### FL Studio — device script + virtual MIDI + mailbox

**BUILT 2026-12-09 (gateway v0.5.0, mock-tested on Linux — see
`../test_fl_premiere.py`).** Tick the **FL Studio bridge** component in
the Billet MCP Suite installer (v1.2.0+): it runs
`Install-Billet-FL-Bridge.ps1`, which finds FL Studio generally, copies
both scripts into FL's user-data folder and verifies them by hash, and
tries winget for loopMIDI. By hand, the same steps are:

1. Copy `flstudio/device_BilletMCPGateway.py` into a folder named
   `BilletMCPGateway` under
   `%USERPROFILE%\Documents\Image-Line\FL Studio\Settings\Hardware\`.
2. Install **loopMIDI** (free) and create a virtual port named **"FL MCP"**.
3. FL Studio > Options > MIDI settings: enable "FL MCP", Controller
   type **BilletMCPGateway**. Restart FL.
4. Copy `flstudio/Billet_PianoRoll.pyscript` to
   `%USERPROFILE%\Documents\Image-Line\FL Studio\Settings\Piano roll scripts\`
   — it appears under Tools > Scripts in the Piano Roll window.
5. Mailbox: `%USERPROFILE%\.fl-studio-mcp\` (created by the script).

Full steps: [`flstudio/LOOPMIDI_SETUP.md`](sandbox://workspace/goals/billet-audio-works-plugin-company/files/mcp/bridges/flstudio/LOOPMIDI_SETUP.md). Export renders through FL's command-line render on a saved project — FL Studio must be **closed** while it runs (an open FL swallows the command).

### OBS Studio — easiest one, password only

1. OBS 28+ on the tower (obs-websocket v5 is built in). Tick **OBS
   Studio** in the Billet MCP Suite installer and it downloads OBS from the
   official source only if it is missing.
2. OBS > Tools > WebSocket Server Settings: enable, port **4455**,
   set a password.
3. Set `OBS_WS_PASSWORD` on the tower (env var for the gateway) —
   never in this repo. No panel, no add-on needed.
4. Check it: `echo '{"command": "status"}' | python
   bridges\obs\obs_client.py` — or ask Muse: `obs_status`.
   Full steps: [`obs/OBS_SETUP.md`](sandbox://workspace/goals/billet-audio-works-plugin-company/files/mcp/bridges/obs/OBS_SETUP.md)

### Spotify — developer app + one-time OAuth on the tower

1. Tick **Spotify** in the Billet MCP Suite installer and it downloads the
   Spotify desktop app from the official source only if it is missing.
   (Premium is still needed for playback control — the installer
   cannot buy that.)
2. Create an app at **developer.spotify.com/dashboard**,
   Redirect URI exactly `http://127.0.0.1:8888/callback`.
3. Run the gateway's Spotify auth helper once on the tower
   (`python bridges\spotify\spotify_auth.py`); Fast logs in and
   approves. Refresh token stays on the tower only.
4. Check it: ask Muse `spotify_status` — it reports authorised,
   Premium, and the active device (no token value ever).
3. Full steps + scopes:
   [`spotify/spotify_oauth_setup.md`](sandbox://workspace/goals/billet-audio-works-plugin-company/files/mcp/bridges/spotify/spotify_oauth_setup.md)

### ComfyUI expansion — no install, gateway-side

ComfyUI's native API already covers it (`/prompt`, `/history`,
`/view`, `/queue`, `/interrupt`, `/system_stats`, `/upload/image`).
The 6 new tools are gateway wrappers — no bridge file, no new
install. Model names must still be confirmed with
`comfyui_list_models` first, never guessed (ZImage / Qwen / TripoSG
slots are placeholders until then). See
[`comfyui/README.md`](sandbox://workspace/goals/billet-audio-works-plugin-company/files/mcp/bridges/comfyui/README.md)

## What works — per app

| App | Works (once installed) |
|---|---|
| Pro Tools | Session open/close/save, session info, create/delete tracks, import audio, set volume/pan/mute/solo/record-arm, transport, playback state, memory locations, timeline cut/copy/paste, export stems, bounce mix |
| LUNA | Session brief/info, transport, track list/set, render, export stems, MIDI edit, plug-in shootout (existing UADx plug-ins), close/save session, create track, tempo, add clip, automation |
| Ableton | Set/session info, transport, fire clips, tempo, MIDI clips, device parameters, track volume/pan, add tracks |
| FL Studio | Project info, transport, tempo, mixer, create pattern, add channel, program pattern (queued), export via FL command-line render |
| OBS | Version, scenes + sources, set scene, record, stream, stats, source filters, transitions, replay buffer |
| Spotify | Search, playback, queue, playlists (create/add), devices, currently playing, volume, seek, library |
| ComfyUI | Get image by filename, ZImageTurbo queue, Qwen/TripoSG queue, list queue, history, upload image |

## What CANNOT be controlled — per app (honest limits)

| App | Cannot be controlled |
|---|---|
| **Pro Tools** | Deep parameter editing for every AAX plug-in (PTSL covers session/timeline/transport/export, not every plug-in knob). Nothing without Pro Tools open + certificate installed. No audio streaming to Muse. |
| **LUNA** | No audio streaming out of LUNA (SDK carries MIDI/control only — no live metering, no live listening). No DSP plug-ins built with the SDK (workflow tools only; shootout loads *existing* UADx plug-ins). No file picker. Windows Add On support unproven until the checklist passes. LUNA 2 sessions are encrypted on disk. |
| **Ableton** | Nothing without the Remote Script loaded and Live open. Arbitrary Python in Live is powerful — the script only runs its fixed command set, no free-form code execution. No Max for Live device control unless the device is in the set (parameters are set through the Live API, which covers device params but not Max internals). |
| **FL Studio** | Piano-roll notes are queued only — Muse cannot write them directly; Fast applies with one click (Tools > Scripts > Billet PianoRoll). No render/export from inside a device script (the API has no export call) — export uses FL's command-line render on a saved project. No direct file/API access from outside FL. |
| **OBS** | Nothing without OBS open + WebSocket server enabled. No video editing — OBS records/streams, it does not cut. No control of OBS plug-in dialogs. |
| **Spotify** | Playback needs **Premium + an active device**. It cannot play audio through the gateway itself — it tells Spotify which device to play on. No offline use. No local-file control, no uploads. |
| **ComfyUI** | Nothing without ComfyUI running. Model names must be confirmed, never guessed. No auth on ComfyUI itself — gateway (8001) is the only front door. |

## Ports — all localhost except the gateway (8001)

| Service | Port | Bound to | Auth |
|---|---|---|---|
| Pro Tools PTSL | 31416 | 127.0.0.1 | gRPC + Avid certificate |
| LUNA Add On | 8790 | 127.0.0.1 | none — gateway only |
| Ableton Remote Script | 9878 | 127.0.0.1 | none — gateway only |
| FL Studio | virtual MIDI "FL MCP" + JSON mailbox | local | none — gateway only |
| OBS WebSocket v5 | 4455 | 127.0.0.1 | password (SHA-256 challenge) |
| Spotify Web API | https://api.spotify.com/v1 | cloud | OAuth, refresh token on tower only |
| ComfyUI | 8188 | 127.0.0.1 | none — gateway only (zero built-in auth) |

## Security (same as the core gateway)

- Gateway 8001 is the only thing on the tailnet. Every bridge binds
  `127.0.0.1` only (Spotify excepted — cloud API, OAuth token on tower).
- No token, password, certificate, or OAuth refresh token value in any
  file in this repo, in chat, or in logs — fingerprints only.
- Kill Switch never kills Pro Tools / LUNA / Live / FL Studio while a
  session is open unless Fast says so, and never touches projects.
- Inline code paths follow the Blender rule: fixed command sets only,
  no free-form code execution in any DAW bridge.
