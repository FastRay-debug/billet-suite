# Billet MCP Gateway — Blender + ComfyUI + LUNA + Studio, one server

**Answer to Fast's question: yes, we can add Blender and ComfyUI access in our
MCP program — and LUNA too. This is that program.**

One Billet MCP Gateway on the tower, port **8001**, same pattern as the Studio
bridge (port 8000): fixed bearer token, `DAVINCI_MCP_HOST=0.0.0.0`-style bind,
reachable only over Tailscale, never the public internet. Muse talks to **one**
endpoint and gets Studio + Blender + ComfyUI + LUNA.

> Status 2026-12-10 (v0.6.0): **196 tools** (188 + 8 remote_* tools),
> verified on Linux only (py_compile, config/tools parse, gateway smoke
> test — `test_billet_mcp.py` 62 passed, 0 failed; `test_fl_premiere.py`
> 99 passed, 0 failed; `remote/test_billet_remote.py` 14 passed, 0 failed).
> **Not run on Windows / the tower yet.** No EXE/zip here — install is
> scripts + config only, look approval first for any new UI.
> **Installable now:** the gateway + Blender add-on + ComfyUI client
> are a tickable component ("Billet MCP Gateway", port 8001) in both installers
> — Billet Quick Editor Setup v1.0.3 and Billet MCP Suite Setup v1.2.9 — with the
> same menu on uninstall. The `mcp/` folder inside the Billet MCP Suite
> installer folder is a packaging copy of this folder (source of truth
> is here, `files/mcp/`).
>
> **New 2026-12-10: Billet MCP Suite Remote Control (port 8002).** Click
> agent + live screen (near-live stills, 1-5 fps, NOT true video),
> Tailscale only, same fixed token as the gateway. It is part of
> **Billet MCP Gateway**, not Billet MCP Suite — Billet MCP Suite stays the Studio
> bridge on port 8000. Off by default; Fast turns it on from the tray
> or Start Menu when he wants Muse testing. Full instructions:
> `remote/README-Billet-MCP-Pro-Remote-Control.md`.

## DaVinci upgrade check — 2026-12-09, Fast upgraded Studio

Fast upgraded Studio on the tower to **Studio 21.2.1.7** (was 21.0.2.4), verified live with the fixed token: MCP initialize 200, `DaVinciResolveMCP` 5.14.34, `check_version_support` reports **no unavailable gates (68 known gates, all cleared)**.

**Now WORKS on 21.2.1.7 (verified live, last clip of "Bay 8 Anime Clips" only; Timeline 1 untouched, no render, project not saved):** speed ramps (`set_speed` 150% → readback 150.0 → restored 100%), fades (12/12 → readback → restored 0/0), transitions (Cross Dissolve, 12f, left in place — no remove action), Fusion comps (Composition 1, Transform, keyframed zoom), CDL grades (Slope 1.08/1.02/0.96, Sat 1.35, probe readback — there is NO `get_cdl`), static transforms (Zoom 1.25, Pan 0.03).

**Still FAILS:** Inspector (Edit-page) keyframes — `KEYFRAME_API_UNAVAILABLE`, `GetKeyframeCount` is not in the scripting API at all. **Animated zoom must use the Fusion path** — see `FUSION.md` and the `fusion_animated_zoom` tool (punch 1.00→1.18→1.00 in ~4f, slow push-in, zoom-out, pan). **Trap:** adding a transition inserts it as a timeline item and shifts later clip indices — re-list items after every add.

**Colour pipeline still mismatched:** input Rec.709 Gamma 2.4, timeline S-Gamut3.Cine/S-Log3, output Rec.2100 HLG / ACEScc, files carry no S-Log3 tag — do NOT apply a blind log-to-Rec.709 CST.

**What is ready:** a reusable check script that runs the whole
feature matrix the moment the token is supplied in the environment
(never in a file, never printed):
`workspace/goals/home-machine-video-access-via-tailscale/hidden_files/davinci-upgrade-check.py`
— run it as
`DAVINCI_MCP_TOKEN='<fixed token>' python3 davinci-upgrade-check.py`
from inside Muse. It records the new Studio version, then tests
`set_speed` / `get_speed`, `add_transition`, `set_fades` / `get_fades`,
Inspector keyframes, Fusion comps, `set_cdl` + CDL readback, transforms
and the colour pipeline — mutating tests only on the last clip of
"Bay 8 Anime Clips", speed/fades restored after, **Timeline 1 never
touched, no render started** — and writes a timestamped JSON report.

**Features to re-test after the upgrade** (all failed on 21.0.2.4
with "requires Studio 21.1+"):
speed ramps, transitions, fades, animated keyframe zooms. Fusion
comps were also unproven on 21.0.x. Until the script runs with the
token, do **not** claim any of them work — the new version number is
still unverified. Billet MCP Gateway on port 8001 was also
probed in the same turn: empty reply, i.e. **not up yet** (expected —
it is not installed on the tower yet, it is a prototype here).

### DaVinci upgrade check, round 2 — 2026-12-09 (token supplied, live)

**Version confirmed: Studio 21.2.1.7**, MCP 5.14.34.
Speed ramps, fades, transitions, Fusion comps, CDL grades and static
transforms **all work now**. Inspector (Edit-page) keyframes **still
do not work** — `KEYFRAME_API_UNAVAILABLE`, the method is not in the
scripting API at all. **Animated zoom goes through Fusion instead —
see "Fusion operation" below.** Colour pipeline is still mismatched
(input Rec.709, timeline S-Log3, output HLG); do NOT apply a blind
log-to-Rec.709 conversion.

## Fusion operation — animated zoom works (verified live 2026-12-09)

**Plain words:** the Edit page's Inspector keyframes are closed to
Muse — Studio's scripting API does not expose them, on any version
tested. Fusion is a separate effects graph that lives *inside* a clip.
Put a Transform node in it (MediaIn -> Transform -> MediaOut) and
keyframe that node's **Size** (zoom) — and that IS open to Muse.

**Live test, last clip of "Bay 8 Anime Clips" only (Timeline 1
untouched, no render, project not saved):** Transform node "BilletZoom"
added and wired, Size keyframed 1.00 @ frame 0 -> 1.18 @ frame 4 ->
1.00 @ frame 8 (zoom punch). Read back with `get_keyframes`:
`[{0, 1.0}, {4, 1.18}, {8, 1.0}]`, and `get_input(Size, time=4)`
returned 1.18. **Animated zoom works via Fusion.**

Full detail, tool table, recipe and traps: [docs/FUSION.md](docs/FUSION.md).
Reusable presets: `editor/presets/fusion/Billet-Zoom-Punch-Animated.setting`
(1.00 -> 1.18 -> 1.00 @ 0/4/8), `Billet-Zoom-Push-In.setting`
(1.00 -> 1.15 over 24 frames), `Billet-Zoom-Pull-Out.setting`
(1.15 -> 1.00 over 24 frames). Test report:
`home-machine-video-access-via-tailscale/hidden_files/fusion-zoom-test2-20261209-195942.json`.

**Trap:** for `fusion_comp` calls, pass the clip nested as
`params: { "timeline_item": { "track_type": "video", "track_index": 1,
"item_index": 15 } }` — flat scope fields fail with "No active Fusion
composition". **Not yet proven:** that a Fusion comp actually renders
on 21.2.1.7 (keyframes are verified by readback; a rendered frame /
gallery still is the final proof — check before calling an effect done).

## Architecture

```
Muse (over Tailscale, Bearer fixed token)
        │
        ▼  http://100.101.99.116:8001/mcp   (streamable HTTP, MCP JSON-RPC)
┌────────────────── Billet MCP Gateway ──────────────────┐
│  billet_mcp_server.py  (Python 3.12, stdlib only)      │
│  • Bearer auth — BILLET_MCP_TOKEN (fixed, once)        │
│  • mcp-session-id, like the Studio bridge             │
│  • tools/list + tools/call, JSON-RPC 2.0               │
│  • detection: Blender / ComfyUI / Studio, generally   │
│  • job log: numbered billet-mcp-001.log …              │
└──────┬──────────────┬───────────────┬──────────────────┬───────────────┘
       │              │               │                  │
  Studio 8000   Blender 9877    ComfyUI 8188     LUNA bridge
  (existing,     (localhost only, (localhost only,  (localhost only,
   passthrough)   addon socket)    native HTTP/WS API) UA Universe Add On
                                    + Node MCP server)
```

### Why a gateway, not three open servers

- **ComfyUI has zero built-in auth** (its native API on 8188 is the same API
  its web GUI uses). Exposing 8188 directly would let anyone on the network
  queue prompts. The gateway is the only thing on the tailnet — Blender's
  socket (9877) and ComfyUI (8188) stay `127.0.0.1` only.
- **Blender cannot be driven from outside its own process.** `bpy` only
  works inside Blender. The proven pattern (used by Blender MCP,
  blender-studio-pro-mcp, Blender Open MCP) is: a small Blender **add-on**
  that runs a socket server, dispatches work on Blender's main thread via
  `bpy.app.timers`, and talks JSON to an MCP server that never imports `bpy`.
  Billet follows that pattern, with its own lightweight add-on
  (`billet_blender_addon.py`, stdlib only — Blender's bundled Python has
  neither `websockets` nor `pydantic`, so the add-on uses plain `socket`).
- **Studio stays where it is.** The gateway proxies `resolve_*` calls to
  the existing `davinci-resolve-mcp` server on port 8000, so nothing about
  the working Studio bridge changes.

### Ports (all localhost except the gateway)

| Service | Port | Bound to | Auth |
|---|---|---|---|
| Billet MCP Gateway | **8001** | `0.0.0.0` (tailnet only) | Bearer fixed token |
| Billet MCP Suite | 8000 | `0.0.0.0` (existing) | Bearer fixed token (existing) |
| Blender add-on socket | 9877 | `127.0.0.1` only | none — gateway only, never exposed |
| ComfyUI | 8188 | `127.0.0.1` only | none — gateway only, never exposed |
| LUNA Bridge Add On + Node MCP server | (local only) | `127.0.0.1` only | none — gateway only, never exposed |

## Full control — v0.4.0 (2026-12-09)

Fast: "Add any and everything you need to add in order to control these programs fully. Don't leave anything out." This is that build: **188 tools** (was 76), every program below driven through one gateway, one token.

| Program | Full control now means | Bridge (tower, localhost only) |
|---|---|---|
| Studio 21.2.1.7 | Speed, transitions, fades, CDL, transforms, Fusion comps + Transform keyframes (animated zoom), snapshot/lint, render-job guard (unverified — never guessed) | Existing bridge port 8000, passthrough |
| Blender 4.3/5.3 | Create/delete/duplicate objects, transforms, materials, modifiers, cameras, lights, render settings + animation, import, save/open, collections, reuse-first library append, headless runner | Add-on socket 9877 + `bridges/blender_headless.py` |
| ComfyUI | Queue prompts, ZImage + Qwen workflows, get image (saved categorised), list queue/history, upload image, list real model names, interrupt, stats | Native API 8188 |
| After Effects | Comps, text/shape/solid layers, keyframes, effects, expressions, import, render queue, aerender headless | COM runner + `.jsx` bridge + `aerender_run.ps1` (gateway v0.4.2, BUILT — needs Windows live test) |
| Premiere Pro | Sequences, insert/trim/move clips, markers, effects, captions, Media Encoder export | CEP panel + `.jsx` bridge, file transport (gateway v0.5.0, BUILT — needs Windows live test; UXP migration planned, CEP retires Dec 2029) |
| Photoshop | Documents, text/adjustment layers, filters, resize, export, batch export, Generative Fill (UXP, Firefly credits) | COM runner + ExtendScript `.jsx` + UXP `.psjs` 38452 (gateway v0.4.2, BUILT — needs Windows live test) |
| Pro Tools | Sessions, tracks, mixer, transport, memory locations, timeline edits, bounce/stems | PTSL gRPC 31416 — needs free Avid signup + certificate (gateway v0.4.2, BUILT — needs Windows live test) |
| LUNA | Sessions, transport, tracks, tempo, clips, MIDI, automation, render, stems, plugin shootout | Builder SDK Add On 8790 (BUILT + mock-tested 13/13, NOT live-proven — needs Windows live test; one-time setup: install the Add On from the existing SDK, check Add Ons > Windows > Billet LUNA Bridge, run Start-Billet-LUNA-Bridge.ps1) |
| Ableton Live | Session info, transport, tempo, fire clips, MIDI clips, device params, track volume/pan, add tracks | Remote Script socket 9878 (gateway v0.4.2, BUILT — needs Windows live test) |
| FL Studio | Transport, tempo, patterns, channels, mixer, export (CLI); piano-roll notes queued, one click in FL | Device script + JSON mailbox + PianoRoll `.pyscript` (gateway v0.5.0, BUILT — needs Windows live test) |
| OBS Studio | Scenes, sources, filters, transitions, record/stream/replay buffer, stats — real WebSocket client | Official obs-websocket v5, 4455, password (BUILT + mock-tested, NOT live-proven — one-time setup: enable the WebSocket server in OBS, port 4455, set a password — the gateway reads it from OBS's own config file) |
| Spotify | Search, devices, playback, queue, volume, seek, playlists, library | Official Web API (cloud) — OAuth on tower, Premium for playback (BUILT + mock-tested, NOT live-proven — one-time setup: one-time OAuth via spotify_auth.py) |
| FFmpeg | Probe (ffprobe), transcode, extract audio, thumbnail, concat, trim, convert — argv only, allowlist paths only | Native binary, already on the tower |

**What still cannot be controlled (honest limits):** Inspector keyframes (no API — use Fusion); removing a transition / removing a Premiere effect via script; Premiere clip speed change; AE Roto Brush / Object Matte and any modal dialog; Pro Tools deep AAX plug-in knobs; LUNA audio streaming / DSP plug-ins; FL piano-roll direct edits (queued, one click); Spotify playback without Premium + active device; anything without that app open and its bridge installed. A tool whose bridge is not running returns `ok:false` with the install step — never a fake success. See `ALL_APPS.md` and `FUSION.md`.

## App status 2026-12-10 — live-proven vs built-only, the one step, the link, if it is missing

Live-proven on the tower 2026-12-10: **Studio bridge, Blender, ComfyUI only.** Everything else is **built + mock-tested only, NOT live-proven** — do not claim it works until its bridge answers live with the app open. A missing app is always a warning only: the install continues, and its official download link goes into `logs\manual-downloads.txt` (and the installer prompt + log). Adobe apps are never auto-downloaded — link only, install from Creative Cloud. Full table (same in `ALL_APPS.md`):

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
| Virtual display | Built only (gateway v0.6.4), **NOT live-proven**. Tower 2026-12-10: some virtual display driver is installed, but which one is **not confirmed** — check Device Manager > Display adapters / Monitors. | Tick Virtual display driver in the installer (OFF by default — driver install needs admin), or tray > Install virtual display driver, or gateway `virtual_display_fix`. | https://github.com/VirtualDrivers/Virtual-Display-Driver/releases | Warning only, install continues. Fallbacks: Amyuni USBMMIdd or a $4-7 HDMI dummy plug — see `bridges/virtual-display/README-Virtual-Display.md`. |
| Ollama (local LLM) | Live-proven on the tower 2026-12-11: `ollama_status` + `ollama_review_code` dispatched, models `qwen3-coder:30b` (~17.3 GB) and `qwen2.5-coder:14b` listed, Qwen Code v0.29.8 installed and verified. `app_launch` ollama added in gateway v0.6.7 (`ollama serve` with OLLAMA_MODELS pointed at the downloaded models). | Open the Ollama desktop app on the tower, or `app_launch` ollama, then `ollama_status` / `ollama_chat`. No download — models are already there. | https://ollama.com/download | Warning only, install continues. Local only, no cloud, no API key. See `bridges/ollama/README.md`. |

## Virtual display — Remote Control screenshots with the monitor off (v0.6.4)

Windows has no screen to read when the monitor is off, so Remote Control
screenshots come back black. The installer offers the **Virtual Display
Driver** (VirtualDrivers, free, MIT, SignPath-signed, Win 10/11, up to 8K)
as an **optional component, OFF by default** — a driver install needs admin
(UAC prompt) and is a real system change, so the user chooses it knowingly.
It downloads the official driver-only package at install time, verifies its
signature, installs it, creates the virtual display (1920x1080 @ 60 Hz
default) and checks the device reports OK. A failed virtual display install
is a warning with Retry / Continue / Abort — it never fails the whole
install. Uninstall removes the driver and the display cleanly. Gateway
tools: `virtual_display_status`, `virtual_display_fix` (209 tools total, gateway v0.6.7).
Full free-options comparison (USBMMIdd, Parsec VDD, ZakoDisplay / SudoVDA,
ge9 IddSampleDriver, HDMI dummy plug, and why Windows has no built-in
virtual monitor): `bridges/virtual-display/README-Virtual-Display.md`.

## Tools

### Blender (`blender_*`) — via the add-on, live session preferred, headless fallback

| Tool | What it does |
|---|---|
| `blender_status` | Blender found? version? live add-on connected? headless available? What was checked. |
| `blender_scene_info` | Objects, collections, active object, render settings, from the live session. |
| `blender_run_script` | Run a **script file from the allowlist** (library / Billet scripts dir) in Blender — e.g. `Billet-Parts-Blender.py`. Headless batch if no live session. |
| `blender_exec_code` | Run inline `bpy` code. **Gated OFF by default** — only when `BILLET_MCP_ALLOW_CODE_EXEC=1` on the tower, and only for a Muse task Fast authorised. Never on by default. |
| `blender_render` | Render current scene / a `.blend` file (engine, resolution, output path). Output lands in the library, categorised. |
| `blender_export` | Export `.blend` → `.fbx` / `.obj` / `.gltf`, categorised into the library. |
| `blender_list_parts` | List library parts by category (Dials / Knobs / Meters / Panels / Effects / Engine) — **reuse first**, only generate when no part will do. |

### ComfyUI (`comfyui_*`) — native ComfyUI API, via the gateway

ComfyUI's native API is already complete (docs.comfy.org — Server API):
`POST /prompt` queues a workflow, `GET /history/{prompt_id}` gives results,
`GET /view?filename=…` downloads the image, `ws:///ws?clientId=…` streams
progress, plus `/queue`, `/interrupt`, `/system_stats`, `/upload/image`,
`/object_info`. The gateway wraps those, it does not re-implement generation.

| Tool | What it does |
|---|---|
| `comfyui_status` | ComfyUI up? version? GPU/VRAM from `/system_stats`? What was checked. |
| `comfyui_queue_prompt` | Queue a workflow JSON (API format) — prompt text, model, seed. Returns `prompt_id`. |
| `comfyui_get_output` | Poll `/history/{prompt_id}`, download via `/view`, save **categorised** into `C:\Rap Tyght\AI\3D Library` (never a dump). |
| `comfyui_list_models` | List checkpoints / diffusion models / loras / VAE from the models dir — **this is how Fast's exact checkpoint names get confirmed**, no guessing. |
| `comfyui_interrupt` | Stop the running prompt. |
| `comfyui_system_stats` | RAM / VRAM / versions. |

### Pipeline — Qwen + ZImageTurbo + TripoSG

- **Qwen** — image-to-3D geometry. Makes the mesh from a reference image.
  Slower, structural.
- **TripoSG** — also image-to-3D (in ComfyUI's `diffusers/` models folder).
  Alternative to Qwen for geometry.
- **ZImageTurbo** — fast high-quality renders. Hero images, part renders,
  skin previews, product shots. Fast got really good renders out of it.
- **Pipeline: Qwen / TripoSG builds the part → ZImage renders it beautifully.**
  ZImage also works standalone for 2D hero / skin renders from a prompt.
- Model slots in `Billet-Parts-ComfyUI-Workflow.json` are still **placeholders**
  — model names CONFIRMED 2026-12-09 from Fast's screenshots: Qwen `qwen_image_2512_fp8_e4m3fn.safetensors`, ZImageTurbo `z_image_turbo_int8_convrot.safetensors` (both diffusion_models), Hunyuan3D v2.1 `hunyuan_3d_v2.1.safetensors` (checkpoints). `flux-2-klein-4b.safetensors.part` is incomplete — do NOT use. `comfyui_list_models` still lists them live when ComfyUI is up.

### LUNA (`luna_*`) — via a Billet LUNA Add On (UA Universe)

**The honest answer first: LUNA used to have no way in at all — no scripting
API like Studio, no HTTP server, nothing. That changed in November 2026.**
Universal Audio launched **UA Universe**, a public-beta developer platform
for LUNA, with the free open-source **LUNA Builder SDK**
(`@uaudio/luna-builder-sdk`, Apache 2.0, TypeScript, Node 22+). Add Ons built
with it run inside LUNA — or unchanged in a browser page talking to LUNA on
the same machine — and can read and change the live session. This is real,
not a hack: the SDK covers **sessions, transport, tracks, controls, buses,
playlists, clips, MIDI, automation, renders and recording**, tested against a
live LUNA, and every action an Add On makes is logged in LUNA's undo history,
so it can be undone like a manual edit.

**The pattern is already proven by someone else.** The community Add On
**Spark MCP** (universe.uaudio.com) is a LUNA panel for picking plug-ins by
ear that *also runs as an MCP server*, so Claude Code or any MCP agent can
set up the same shootouts. Its tools: `session_brief` (tracks, inserts,
markers, tempo, loop), `find_plugins`, `analyze`, `shootout`,
`shootout_status`, `taste`. Billet follows that exact pattern: a **Billet
LUNA Bridge** Add On (`.lunaaddon`, double-click to install, opens from
**Add Ons > Windows**) plus a small Node MCP server on the tower (localhost
only — the gateway on 8001 is its only front door, same fixed-token auth).

**STATUS (2026-12-09): BUILT, MockEngine-tested, needs a live Windows test.**
The Billet LUNA Bridge Add On is real code now — `bridges/luna/`:
`manifest.json`, `index.html`, `logic.js`, `main.js`, `vendor/luna.global.js`
(the SDK script-tag bundle, Apache 2.0), the Node bridge server
`server/luna-bridge-server.mjs` (+ bundled SDK in `server/vendor-sdk/`),
`Start-Billet-LUNA-Bridge.ps1`, `Install-Billet-LUNA-Addon.ps1`,
`Build-Billet-LUNA-Addon.ps1`, 13 Vitest tests (`tests/billet-luna.test.js`,
all passing against `Luna.MockEngine`), and the exact HTTP contract in
`luna_tools_spec.json`. Full write-up: `bridges/luna/README-Billet-LUNA-Bridge.md`.

One correction to the earlier design: the Add On panel is a **web page — it
cannot listen on a port**. The Node bridge server is what serves
127.0.0.1:8790: it loads the SDK, connects to LUNA's engine on localhost:4718,
and serves the endpoints for the gateway only (the Spark MCP pattern).
`ua-builder serve` also defaults to 8790 — that is the dev server for the
panel page, do not run it at the same time as the bridge.

**The SDK is already on the tower — do not reinstall it.** Fast confirmed
2026-12-09 that the UA LUNA Builder SDK is already downloaded and installed
(Claude Code installed it, then Fast did it in the terminal). The installer
and scripts detect it generally (`BILLET_LUNA_SDK` env var, then
`%USERPROFILE%\luna-builder-sdk`, Documents/Downloads/Desktop, `C:\`,
`D:\`, `%LOCALAPPDATA%`, npm global) and never download it again. Still to
confirm from Fast: where exactly it installed, whether he built/installed
any Add On yet, and whether LUNA shows the Add On.

Requires **LUNA 3.1.2 or later** (19 Nov 2026 release notes). Fast's LUNA
is **3.1.2.4699** on the tower — meets the requirement.

| Tool | What it does |
|---|---|
| `luna_status` | `GET /health` on the bridge — bridge up? LUNA connected? Session open? |
| `luna_session_brief` | Tracks, inserts, free slots, markers, tempo, loop — the Spark MCP shape. |
| `luna_session_info` | Session, tracks, clips, tempo, transport, sample rate. |
| `luna_transport` | Play / stop / record / loop on-off, go to marker. |
| `luna_track_list` | Track names, type, level, pan, mute, solo, colour. |
| `luna_set_track` | Set fader / pan / mute / solo on a track. |
| `luna_render` | Bounce the mix (or a selection) to audio — lands in the exports folder, named, never a dump. `wait:false` returns as soon as the bounce starts. |
| `luna_export_stems` | Export all versions at once — mix, instrumental, acapella, TV mix, stems. Instrumental = all tracks except ones named vocal/vox/voice/lead; acapella = only those. |
| `luna_close_session` | Close the session (optional save first). |
| `luna_save_session` | Save the session. |
| `luna_create_track` | Create an audio / midi / instrument / bus track. |
| `luna_set_tempo` | Set tempo, 20–300 BPM. |
| `luna_add_clip` | Add an audio clip (import path + insert) or MIDI notes. |
| `luna_automation` | Read/write volume + pan automation. Other parameters return `parameter_not_found` honestly. |
| `luna_list_sessions` | List recent `.luna` sessions (from LUNA's recent list) with tempo / track count where readable. |
| `luna_open_session` | Open a `.luna` session in LUNA, by path or package uid. |
| `luna_plugin_shootout` | Spark-style: load up to 3 UADx plug-in candidates on a track, print each, let Fast pick by ear in the panel. |
| `luna_midi_edit` | Edit MIDI notes on a track (the SDK carries live MIDI). |

**Billet Add On ideas worth building first (plain-words prompts, UA's own
example is "Create an ideal one-knob vocal chain"):**
- **Billet Vocal Chain** — one-knob vocal chain Add On (Fast's Billet vocal
  chain from the editor spec, inside LUNA).
- **"Three Step" template** — Fast Ray session template, ready to record over.

#### What LUNA can NOT do — honest limits, do not claim otherwise

- **No streaming audio through the SDK.** It controls and edits a session
  (clips, notes, parameters, transport) and carries live MIDI messages —
  it does not carry audio. An Add On cannot hear live input (the Phase Align
  Add On notes the same limit), so no live level metering or live listening
  from an Add On.
- **No instruments or processing plug-ins.** Add Ons are workflow tools, not
  DSP — UA forbids building instruments / plug-ins with the SDK.
- **Windows is unproven for the MCP pattern.** LUNA 3.0+ runs on Windows and
  the 3.1.2 release notes include Windows fixes, and the SDK docs mention
  Windows explicitly — but the flagship community MCP example (Spark MCP)
  and several Add Ons say **macOS only**. The Billet LUNA bridge must be
  **tested live on Fast's Windows tower** before anyone claims it works
  there. If the SDK's browser-page route works on Windows, the bridge works;
  if not, the MCU fallback below is the Windows-safe route.
- **LUNA 2 sessions are encrypted on disk** (a converter vendor documents
  this); LUNA 3 projects are readable. Session files (`.luna`) are bundles
  containing audio + settings.
- **No file picker in LUNA 3.1.0** (SDK docs) — the bridge must be given
  paths, not ask LUNA to browse.

#### Fallbacks if the Add On route stalls on Windows

1. **MCU (Mackie Control Universal) — the solid fallback.** LUNA supports
   MCU control surfaces (up to 6): volume, pan, mute, solo, record enable,
   input monitor, transport, loop/click, automation modes (read/touch/
   latch). A virtual MIDI port speaking MCU gives Muse transport + mixer
   control with no SDK at all. Limited to mixer/transport — no plug-in,
   clip or MIDI editing.
2. **File watch.** Watch `.luna` bundles and the exports folder for new
   bounces / stems; read tempo, track names and markers from LUNA 3
   session files where readable.
3. **UI automation — last resort only.** Brittle, breaks on every LUNA
   update, not recommended, not in the build.

### Claude — not an app to control, an AI to work with

**Claude is not software Muse controls via MCP.** Claude (and Gemini, and
Muse) is an AI assistant — a *client* of MCP servers, not a target app.
You do not add "Claude" as a `claude_*` tool. What you **can** add:

- **Claude Code as a second pair of hands on the same Billet MCP Gateway server.**
  Claude Code connects to any MCP server (`claude mcp add billet-mcp …`),
  so Fast can ask Claude Code to drive Studio / Blender / ComfyUI / LUNA
  through the same gateway Muse uses. Two AIs, one tower, same tools.
- **Claude Code builds LUNA Add Ons — that is UA's intended workflow.**
  UA Universe's getting-started page is literally: install the LUNA Builder
  Tools plugin in Claude Code
  (`/plugin marketplace add uaudio-labs/luna-builder-sdk`,
  `/plugin install ua-luna-builder@luna-builder-sdk`), then describe the
  Add On in plain words and Claude Code builds and installs it into LUNA.
  That is how the Billet LUNA Bridge Add On should be built.
- **Claude as a reviewer.** Send a draft, a doc, a mix note or a lyric
  sheet to Claude (or Gemini) for a second opinion — via its API/chat, not
  via MCP control. Same for Muse: Fast already uses Gemini and Claude and
  calls Claude "CC".

### What other software should we add? — prioritised for Fast

Based on what Fast actually does: music in LUNA, video in Studio, 3D in
Blender/ComfyUI, social growth to 1M, Billet plugins/editor, daughter's
cartoon. **Top 3 next:**

| # | Software | How it connects | What it unlocks for Fast | Effort |
|---|---|---|---|---|
| 1 | **OBS Studio** | Built-in obs-websocket v5 (port 4455, password) — no plugin needed in OBS 28+. MCP servers exist (`obs-mcp-server`, `obs-controller`, 100+ tools). | Record / stream studio sessions, capture clips for social, scene switching, start/stop recording by voice. Direct feed into the social-clips machine. | Easy — **do this first** |
| 2 | **After Effects** | ExtendScript / UXP scripting. Billet COM bridge (`run_ae_bridge.ps1` + `.jsx`): comps, layers, effects, renders. | Motion graphics, anime titles, glitch/RGB-split effects for the anime edits — the stuff Billet MCP Suite can't do (no Fusion proof on 21.0.x). | Medium — **BUILT 2026-12-09** (gateway v0.4.2), needs a live Windows test. Tower has After Effects CC 2019. |
| 3 | **FFmpeg** | Command line. `ffmpeg-mcp-server` exists. **Already on the tower** — the installer logs found ffmpeg OK. | Transcode, thumbnails, concat, audio extract — the boring glue for every video job. | Trivial — free, already there |

**Also worth it, later:** Photoshop — **BUILT 2026-12-09** (COM + UXP — thumbnails, posters,
cartoon art; tower has Photoshop 2023, needs a live Windows test), Premiere Pro (UXP/ExtendScript — same family as After Effects;
pick AE first, the anime effects are the need), Spotify (Muse connector
already exists — playback / playlists), GitHub (Fast has it — version
control for Billet code), Google Drive / Docs (connectors already exist).

**Skip:** CapCut (no public API), FL Studio / Ableton Live as a second DAW
(LUNA is his DAW; LUNA already has an InterDAW Add On that imports Ableton
sets — use that instead of a second DAW), Audacity (mod-script-pipe exists
but niche — LUNA covers audio).

### Studio (`resolve_*`) — passthrough, unchanged

`resolve_passthrough` forwards a call to the existing Billet MCP Suite server on
port 8000 with its own fixed token. All existing Studio tools keep working
exactly as before. The gateway never touches a Studio project or timeline
unless a tool explicitly asks it to.

### Meta

| Tool | What it does |
|---|---|
| `billet_status` | One call: Studio + Blender + ComfyUI status, versions, what was checked, what is missing. |
| `billet_detect` | Re-run general detection and return the full checked list. |

## General detection — Fast's standing rule

Never hard-code one install path, username, drive, or version. The gateway
(`detection` in `billet_mcp_server.py`) checks, in order, and **reports what
it checked**:

- **Blender:** registry (both views) `Blender Foundation`, `C:\Program Files\Blender Foundation\Blender *\blender.exe`, `C:\Program Files (x86)\…`, `%LOCALAPPDATA%\Blender Foundation\…`, custom path from config `blender.exe`, `PATH`, running `blender.exe` processes. Versions 4.3 and 5.3 confirmed on the tower 2026-12-09; accept 4.0+.
- **ComfyUI:** Comfy Desktop `%LOCALAPPDATA%\Comfy-Desktop`, `C:\ComfyUI`, `%USERPROFILE%\ComfyUI`, `C:\Users\Dell\Documents\ComfyUI` (user data / models), portable installs under `C:\Rap Tyght\AI\downloads\OneClick_ComfyUI_3D_Autopilot`, config override, running process on port 8188. Confirmed 2026-12-09: Comfy Desktop + user data at `Documents\ComfyUI`.
- **Models:** `models/checkpoints`, `models/diffusion_models` (incl. "on D drive"),
  `models/diffusers/TripoSG`, `models/loras`, `models/vae`, `models/controlnet`,
  `models/clip`, `models/text_encoders` — under every ComfyUI data dir found.
  If a model folder is empty / missing, say so, do not invent a checkpoint.
- **Library:** `C:\Rap Tyght\AI\3D Library` (permanent, from Fast), config
  override, env `BILLET_3D_LIBRARY`. Categories: Dials / Knobs / Meters /
  Panels / Effects / Engine / Characters / Worlds / Skins.
- **Studio:** existing bridge on port 8000, same check as the installer.
- If a check fails: show what was checked, offer a manual pick / fallback
  (config `custom_paths`), never silently abort or pretend success.

## Security

- **Fixed token, once.** `BILLET_MCP_TOKEN` — generated once at install,
  stored only on the tower at
  `%LOCALAPPDATA%\Billet Audio Works\MCP\.billet-mcp-token` (user-only ACL),
  reused on restart. Same pattern as the Studio fixed token. **No token
  value in any file in this repo, in chat, or in logs.**
- **Local / tailnet only.** Gateway binds `0.0.0.0:8001` so Tailscale can
  reach it; it is not exposed to the public internet. Blender (9877),
  ComfyUI (8188) and the LUNA Bridge bind `127.0.0.1` only and are reachable
  only through the gateway. No Cloudflare tunnel, no port-forward.
- **LUNA Add Ons are scanned by UA** (community catalogue checks for
  network calls / remote code) — the Billet LUNA Bridge makes no network
  calls of its own; it talks to the gateway on localhost only.
- **No arbitrary code by default.** `blender_exec_code` is OFF unless
  `BILLET_MCP_ALLOW_CODE_EXEC=1` is set on the tower. `blender_run_script`
  only runs script files under the allowlist (library + Billet scripts dir),
  never an arbitrary path a caller invents. ComfyUI prompts are workflow
  JSON only — no shell, no `os` node.
- **Kill switch.** The Billet Kill Switch (`Billet-Kill-Switch.ps1`) kills
  the gateway, Blender, and ComfyUI and restarts clean. It never kills
  the Studio app and never touches projects.
- **Logs, numbered.** `billet-mcp-001.log`, `…-002.log`, … in
  `%LOCALAPPDATA%\Billet Audio Works\MCP\logs\`, plus `billet-mcp-latest.txt`.

## Files in this folder

| File | What it is |
|---|---|
| `README.md` | This file — design, tools, security, install, test checklist. |
| `billet_mcp_server.py` | The gateway. Python 3.12, **stdlib only** (no `pip install` needed). Streamable HTTP, Bearer auth, session id, detection, Blender socket client, ComfyUI HTTP client, Studio passthrough. |
| `billet_blender_addon.py` | Blender add-on v0.3.0. Stdlib only. Socket server on `127.0.0.1:9877`, main-thread dispatch via `bpy.app.timers`, sidebar panel with Start/Stop. Auto-starts on Blender open — no manual start. Install: automatic, see `Install-Billet-Blender-Addon.ps1`. |
| `billet_mcp_config.json` | Config — ports, token env/file, detection search paths, library, model slots (CONFIRMED 2026-12-09: Qwen `qwen_image_2512_fp8_e4m3fn.safetensors`, ZImageTurbo `z_image_turbo_int8_convrot.safetensors`, Hunyuan3D v2.1 `hunyuan_3d_v2.1.safetensors`), allowlist. |
| `tools.json` | Tool definitions (name, description, input schema) — the contract the gateway serves from `tools/list`. |
| `Start-Billet-MCP.ps1` | Tower launcher. Finds Python generally, generates the fixed token once if missing, starts the gateway hidden on 8001, logs numbered. Run on the tower, not here. |
| `test_billet_mcp.py` | Linux test — no Blender/ComfyUI/Studio needed. Checks config parses, tools parse, server imports, auth rejects without a token, detection reports what it checked. |
| `bridges/luna/` **(built 2026-12-09)** | Billet LUNA Bridge Add On (LUNA Builder SDK) + Node bridge server (127.0.0.1:8790, gateway only). 13/13 MockEngine tests pass. See `bridges/luna/README-Billet-LUNA-Bridge.md` — Windows live test still needed. |

## Install (tower, Fast — one time)

1. Copy this `mcp/` folder to the tower, e.g.
   `%LOCALAPPDATA%\Billet Audio Works\MCP\`.
2. Blender add-on — nothing to do by hand. Run the Billet MCP Suite
   installer (Blender add-on ticked) or `Install-Billet-Blender-Addon.ps1`:
   it installs the add-on into every Blender version, enables it and
   verifies it. Open Blender and the server auto-starts on
   `127.0.0.1:9877`. If it ever breaks, tray right-click > **Fix Blender
   add-on**, or gateway tool `blender_fix_addon`.
3. Start ComfyUI (Comfy Desktop) — it MUST listen on `127.0.0.1:8188`.
   **Port rule (2026-12-09): ComfyUI Desktop defaults to port 8000, NOT
   8188 — and port 8000 is already Billet MCP Suite (pythonw.exe, correct, do
   not kill it, do not move it).** So ComfyUI Desktop pops up "Port
   already in use" if its port is still 8000. Fix it once with the
   one-click script already installed on the tower — Studio > Workspace >
   Scripts > Utility > **Billet-Fix-ComfyUI-Port-8188** (close Comfy
   Desktop first, run it, then start ComfyUI again) — or by hand:
   new Comfy Desktop: Builds > build "ComfyUI" > Startup arguments >
   `--port 8188`; Legacy Desktop: Settings > Server Config > Port
   8000 → 8188, Listen stays `127.0.0.1`. Never click "Use next
   available port" — that moves ComfyUI to a random port Billet MCP Gateway
   will not look at. Fix files: `bridges/comfyui/Fix-ComfyUI-Port-8188.ps1`
   (+ `.bat`) and `bridges/comfyui/Billet-Fix-ComfyUI-Port-8188.py`.
   If it runs on a different port, set it in `billet_mcp_config.json`.
4. Run `Start-Billet-MCP.ps1` — it generates the fixed token once, starts
   the gateway on 8001, and prints the token **once** in the status window.
   Send that token to Muse once, like the Studio fixed token.
5. Muse connects: `http://100.101.99.116:8001/mcp` over the Tailscale proxy
   (port 3130), Bearer token, `Accept: application/json, text/event-stream`,
   capture `mcp-session-id` from initialize and send it as `Mcp-Session-Id`.
6. Checkpoint names CONFIRMED 2026-12-09 (see above); `comfyui_list_models` re-lists them live when ComfyUI is up — that lists the real
   filenames on disk. Fill them into `billet_mcp_config.json` model slots and
   into `Billet-Parts-ComfyUI-Workflow.json`. Do not guess.

## Test checklist

- [ ] Linux: `python3 -m py_compile billet_mcp_server.py billet_blender_addon.py test_billet_mcp.py` — clean.
- [ ] Linux: `python3 test_billet_mcp.py` — config/tools parse, auth 401 without token, detection reports checked paths, gateway serves `tools/list` locally.
- [ ] Tower: `Start-Billet-MCP.ps1` — gateway up on 8001, token generated once, numbered log written, no console window left open.
- [ ] Tower: Blender add-on — open Blender, `blender_status` returns version + connected (server auto-starts, no Start Server click).
- [ ] Tower: ComfyUI up — `comfyui_status` returns version + VRAM, `comfyui_list_models` returns real checkpoint filenames.
- [ ] Tower: `blender_run_script` — Billet-Parts-Blender.py builds Dials/Knobs/Meters/Panels/Bolts into the library, categorised.
- [ ] Tower: `comfyui_queue_prompt` + `comfyui_get_output` — ZImage render lands categorised in the library.
- [ ] Tower: Muse over Tailscale — initialize 200 on 8001, `billet_status` shows all three green.
- [ ] Tower: Kill Switch — kills gateway + Blender + ComfyUI, restarts clean, Studio untouched.
- [ ] Tower: wrong token → 401; no token → 401; Blender/ComfyUI ports not reachable from the tailnet directly (only 8001).
- [ ] Tower: LUNA **3.1.2.4699 confirmed** — Billet LUNA Bridge built
  2026-12-09 (13/13 MockEngine tests, full HTTP bridge test against the
  mock engine). Live test still needed: SDK already installed on the
  tower (detect it, never re-download); Add On installs to
  `%ProgramData%\Universal Audio\LUNA\Add Ons`, opens from **Add Ons >
  Windows**, `luna_status` returns version + session, then run the
  checklist in `bridges/luna/README-Billet-LUNA-Bridge.md` — transport
  moves the playhead, fader move shows in the mixer, and a full
  `luna_render` (wait) produces a WAV in `C:\Rap Tyght\LUNA Exports`.
  **Do not claim the LUNA bridge works on Windows until this passes.**
  If it fails, fall back to MCU (virtual MIDI port, transport + mixer
  only) and record that.
- [ ] Tower: OBS — **built + mock-tested on Linux 2026-12-09 (21 checks).**
  Live test still needed: obs-websocket enabled (Tools > WebSocket Server
  Settings, port 4455, password set), `obs_status` returns scenes, start/
  stop recording works.
- [ ] Tower: Spotify — **built + mock-tested on Linux 2026-12-09 (29 checks).**
  Live test still needed: developer app + one-time OAuth
  (`python bridges/spotify/spotify_auth.py`), Premium account,
  `spotify_status` reports Premium + an active device, playback works.

## What Fast needs to confirm

- ~~Exact ZImage + Qwen checkpoint filenames~~ — CONFIRMED 2026-12-09: Qwen `qwen_image_2512_fp8_e4m3fn.safetensors`, ZImageTurbo `z_image_turbo_int8_convrot.safetensors`, Hunyuan3D v2.1 `hunyuan_3d_v2.1.safetensors` (TripoSG exact file still unconfirmed, optional)
  — `comfyui_list_models` will list them once the gateway is running; until
  then they are placeholders, do not guess.
- **Blender exe path** — detection finds 4.3 / 5.3 generally, but confirm
  which one he wants as default (5.3 is the newest on the tower).
- **ComfyUI port** — must be **8188**. ComfyUI Desktop defaults to 8000,
  which clashes with Billet MCP Suite on 8000 (fixed 2026-12-09 with
  `Billet-Fix-ComfyUI-Port-8188`, see Install step 3). Confirm ComfyUI
  opens on http://127.0.0.1:8188 after the fix.
- Whether `blender_exec_code` should ever be enabled, or stay off and use
  script files only (recommended: stay off).
- **LUNA version on the tower** — needs **3.1.2 or later** for Add Ons.
  Check LUNA > About, and whether the Windows build runs Add Ons (live
  test, see checklist).
- **Adobe — CONFIRMED on the tower 2026-12-09:** After Effects CC 2019,
  Photoshop 2023 (Premiere year still unconfirmed). After Effects,
  Photoshop, Premiere Pro and FL Studio bridges are built (gateway
  v0.5.0) and need the live Windows test. Creative Cloud login is
  Fast's — Muse never asks for it.
- **OBS installed?** — if not, install OBS Studio (free) for top-3 #1.

## Sources (research 2026-12-09)

- LUNA / UA Universe — universe.uaudio.com; LUNA Builder SDK
  (`@uaudio/luna-builder-sdk`, Apache 2.0, Node 22+, `npx ua-builder`),
  public beta, LUNA 3.1.2+ (release notes 19 Nov 2026, help.uaudio.com);
  SDK covers sessions/transport/tracks/controls/buses/playlists/clips/MIDI/
  automation/renders/recording, no streaming audio; Spark MCP Add On
  (universe.uaudio.com/discover/gh_com.cp.spark) — the proven MCP-server
  pattern, macOS noted; MCU control surfaces — help.uaudio.com
  ("Using MCU Control Surfaces with LUNA", up to 6 surfaces); LUNA 2
  sessions encrypted — WG DAW Converter docs (wg-apps.com/daw).
- OBS Studio — obs-websocket built into OBS 28+ (Tools > WebSocket Server
  Settings, port 4455); `obs-mcp-server`, `obs-controller` (PyPI, 100+
  tools, Claude Code integration).
- After Effects / Premiere Pro — ExtendScript / UXP scripting;
  `after-effects-mcp` (`npx -y after-effects-mcp`).
- Blender MCP pattern — socket add-on + main-thread dispatch, stdlib-only
  add-on: `blender-mcp` / Blender MCP Server, `blender-studio-pro-mcp`
  (socket 9877, search+execute), Blender Open MCP (TCP 9876). Billet's
  add-on follows the same architecture, own code, no paid licence.
- ComfyUI native API — docs.comfy.org, Server API Examples:
  `POST /prompt`, `GET /history/{prompt_id}`, `GET /view`,
  `ws:///ws?clientId=…`, `/queue`, `/interrupt`, `/system_stats`,
  `/upload/image`, `/object_info`. Port 8188, **zero built-in auth** —
  hence the gateway as the auth front door.


## All Apps — After Effects, Premiere, Photoshop, Pro Tools, LUNA, Ableton, FL Studio, OBS, Spotify

Fast said: add them all, and Pro Tools too. Full matrix, tool sets,
detection, ports and build order are in
[`ALL_APPS.md`](sandbox://workspace/goals/billet-audio-works-plugin-company/files/mcp/ALL_APPS.md).

Short version:

| App | API? | Verdict |
|---|---|---|
| After Effects | ExtendScript + aerender, no official MCP (Adobe beta early 2027) | **BUILT (v0.4.2):** real control via COM runner + allowlisted `.jsx` + aerender — needs a live Windows test |
| Premiere Pro | CEP + ExtendScript/QE, UXP from 25.6, no official MCP, no headless | **BUILT (v0.5.0):** real control via CEP panel + `.jsx` bridge (file transport) — needs a live Windows test; build on UXP, CEP retires Dec 2029 |
| Photoshop | UXP (current) + ExtendScript/COM | **BUILT (v0.4.2):** real control, thumbnails/covers/batch — needs a live Windows test |
| Pro Tools | **Official PTSL SDK, gRPC 31416** | **BUILT (v0.4.2):** PTSL bridge + stub generator, mock-tested on Linux — needs free Avid signup + certificate + live Windows test |
| LUNA | Builder SDK (beta), Add On | Fast's actual DAW — verify Windows Add On support first |
| Ableton Live | No official API; Remote Script socket | **BUILT (v0.4.2):** Remote Script socket 9878 (9877 is Blender's), mock-tested on Linux — needs the one in-app step + live Windows test |
| FL Studio | No external API; Python inside FL + virtual MIDI | **BUILT (v0.5.0):** real control via device script + JSON mailbox — needs a live Windows test; piano-roll notes are staged, one click in FL |
| OBS Studio | **Official obs-websocket v5, 4455** | Easiest quick win — scenes, record, stream |
| Spotify | **Official Web API (cloud), OAuth** | Playback/search/playlists; Premium required for playback |

**Top 3 to build first after Studio/Blender/ComfyUI: 1) Pro Tools,
2) LUNA, 3) Ableton Live.** Pro Tools and Ableton Live are BUILT
already (gateway v0.4.2) — they still need the live Windows test.
Then OBS, Spotify. (Photoshop + After Effects are BUILT
already — gateway v0.4.2 — and FL Studio + Premiere Pro are BUILT
already — gateway v0.5.0 — they all still need the live Windows test.)
Quickest wins if Fast wants momentum first: OBS, Spotify, Pro Tools.

## GitHub PDF — standing rule (2026-12-09, Fast)

Every Billet Audio Works software repo on GitHub always ships with a product
description PDF in the repo (root / `docs/`), plus a matching `README.md` with the
same description. The PDF tells everything the software does.
- PDF: `docs/Billet-MCP-Pro-GitHub.pdf` (188 tools, v0.5.0)
- Matching GitHub README: `docs/GITHUB-README.md` (copy to the repo root as `README.md`)
- Template + rule: `files/GITHUB-PDF-TEMPLATE.md`

## Instruction Manual + Tooltips — standing rule, all Billet software

Fast 2026-12-09: "That goes for all of our software." Every Billet product gets a detailed Instruction Manual (with screenshots / real pictures, very simple, one action per step) with keyboard shortcuts right in the manual, AND optional tooltips on every control (default ON, toggleable, saved).

- Billet MCP Gateway: `mcp/INSTRUCTIONS.md` — start, status check, Studio / Blender / ComfyUI, token, Kill Switch (**Ctrl+Shift+K**), troubleshooting. Locked keys `~` / `Ctrl+~` / `Ctrl+Shift+K` are in the manual.
- Billet Quick Editor: `editor/docs/INSTRUCTIONS.md` + `editor/docs/TOOLTIPS.md` + `scripts/BilletHelp.ps1`.
- Billet MCP Suite / Tray: `INSTRUCTIONS-Billet-MCP-Pro-Tray.md` in the home-machine files.

## Smart dependency downloads — standing rule, all Billet installers

Fast 2026-12-09: "The installer needs to be smart enough to be able to go download whatever you need to make it work, for whoever system is dealing with." Shared module `Billet-Dependencies.ps1` (identical copies in `editor/scripts/`, the Billet MCP Suite installer folder, and `mcp/`): detects generally, skips what is present and good, downloads only what is missing from the official source only (Python 3.12, Node 26 LTS, FFmpeg, VC++ Redist, .NET 8 Desktop Runtime, Blender via winget, ComfyUI via comfy.org/download, OBS via winget, Spotify via winget), one retry, signature/size check, progress in the numbered log. Offline mode keeps going and writes `manual-downloads.txt`. Studio / LUNA / Pro Tools / Adobe are **never** auto-downloaded (account / licence). Full table: `editor/docs/DEPENDENCIES.md` (copies in the Billet MCP Suite folder and `mcp/docs/`). The Billet MCP Gateway launcher (`Start-Billet-MCP.ps1`) downloads Python instead of failing, and reports Blender / ComfyUI status — it never silently pulls a ~350 MB Blender or ~2 GB ComfyUI on launch.

## Launch — Billet MCP Gateway can open an app if it is needed (v0.4.1, 2026-12-09)

**Yes.** If ComfyUI / Blender / LUNA (or any other Billet MCP Gateway app) is not
running, the gateway can launch it when needed. New tools (188 total):
`comfyui_launch`, `blender_launch`, `luna_launch`, plus generic
`app_launch` (any app by key: blender, comfyui, luna, protools, ableton,
flstudio, aftereffects, premiere, photoshop, obs, spotify, studio) and
`app_open` (launch an app with a file/session, e.g. a .blend in Blender).

Safety, in order: (1) if the app is already running — bridge port answers,
or its process is in tasklist — **no second copy is started**, the tool
returns `already_running: true`; (2) the exe is found by general detection
(config candidates, custom path first, never one hard-coded path) — if none
is found it returns `ok: false` + everything checked, never a fake launch;
(3) launch is detached (no console held open), stdout/stderr go to a
numbered log in the gateway log dir; (4) health check: the bridge port is
polled for up to `wait_seconds` (default 30). A process that is alive but
whose bridge is not answering yet is reported as launched **with a warning**,
not as a failure and not as a success; if the process exits immediately it
returns `ok: false` with the log tail.

ComfyUI is a folder, not one exe: the launcher looks for a Comfy Desktop
launcher exe inside the install dir, else `main.py` run with Python
(`--listen 127.0.0.1 --port 8188`). Blender launches the GUI exe (5.3, else
4.3); its add-on socket on 9877 only answers once Blender is open — the
server auto-starts on open since add-on v0.3.0, and `blender_fix_addon`
installs + enables the add-on if it was never installed.
LUNA launches the LUNA exe; its Add On on 8790 only answers once LUNA is
open with a session (LUNA 3.1.2+ required — Fast's tower is 3.1.2.4699).

`comfyui_list_models` now prefers the **live ComfyUI API** (`/object_info`)
when ComfyUI is up — the exact checkpoint names the loaders can load —
and falls back to listing the models folders on disk when it is down.
That is how the ZImage + Qwen checkpoint filenames get confirmed, with no
guessing.

Verified on Linux only: `python3 test_billet_mcp.py` — **62 passed, 0 failed**
(includes: launch refuses an unknown app / refuses honestly with no app
installed, and refuses a second copy when 8188 answers). Not run on the
tower yet — the gateway is prototype-only and is not installed there.

## Live test while ComfyUI, Blender, LUNA were open — 2026-12-09

Fast said all three were open. Live probe from this VM, same run as the
launch build (full report:
`workspace/goals/home-machine-video-access-via-tailscale/hidden_files/live-test-open-apps-20261209.json`):

- **Studio (port 8000): works.** MCP initialize 200, DaVinciResolveMCP
  5.14.34, Studio 21.2.1.7, current project Bay 8 Studio Miami.
- **Billet MCP Gateway (port 8001): NOT reachable from here.** Empty
  reply — it is prototype-only and is not installed on the tower yet.
- **ComfyUI (8188), LUNA Add On (8790), Blender socket (9877): NOT
  reachable from here.** Every non-8000 port returned the same empty reply
  after ~8s (curl exit 52), while 8000 answered 401 instantly. That is the
  tunnel proxy only forwarding port 8000 from this VM — it is **not** proof
  the apps are closed on the tower. So `comfyui_list_models` could **not**
  confirm the ZImage + Qwen checkpoint filenames in this run; they are now CONFIRMED (2026-12-09) and no longer
  placeholders. Do **not** queue a ZImage/Qwen prompt with a guessed name.
- Consequence, honest: from this VM, Muse can only reach the tower through
  the port-8000 bridge today. To test/control ComfyUI, Blender and LUNA
  from here, the Billet MCP Gateway (8001) must be installed on the
  tower **and** reachable — either the tunnel proxy must also forward 8001,
  or the gateway must be reached through the 8000 bridge. Until then, the
  launch/status tools above run tower-side in the gateway; they cannot be
  exercised from here. Fast, or the parent agent, needs to arrange the
  8001 route before the live ComfyUI/Blender/LUNA test can be re-run.
