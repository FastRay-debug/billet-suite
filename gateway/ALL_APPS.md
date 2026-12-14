# Billet MCP Gateway — All Apps

**Fast said: add them all, and Pro Tools too. This is that list.**

One Billet MCP Gateway on the tower, port **8001**, fixed bearer token,
Tailscale only. Muse talks to one endpoint and gets Studio + Blender +
ComfyUI + **After Effects, Premiere Pro, Photoshop, Pro Tools, LUNA,
Ableton Live, FL Studio, OBS Studio, Spotify**.

> Status 2026-12-10: **live-proven on the tower: Studio bridge, Blender, ComfyUI only.** Every other app below is **built + mock-tested only, NOT live-proven** — do not claim it works until its bridge answers live with the app open on the tower. Tool counts verified on Linux: 200 tools in `tools.json` (gateway v0.6.3), no duplicates. The LUNA tools in that file were added by the parallel LUNA work and are kept here, not duplicated. Live tower findings 2026-12-10: Pro Tools launch failed WinError 740 (needs admin) and its PTSL certificate is NOT installed; Ableton / FL / Premiere / AE were "not found" because the gateway only checked standard `C:\Program Files` paths; Photoshop launch timed out at 30 s (slow start, not failure); OBS WebSocket 4455 not enabled; Spotify not authorised (no OAuth); LUNA Add On not installed (only Standalone Paradise in the Add Ons Browser); Blender now works live.

## App status 2026-12-10 — live-proven vs built-only, the one step, the link, if it is missing

A missing app is always a warning only: the install continues, and its official download link goes into `logs\manual-downloads.txt` (and the installer prompt + log). Adobe apps are never auto-downloaded — link only, install from Creative Cloud.

| App | Status 2026-12-10 | One-time setup step (in the app) | Download (official) | If not installed |
|---|---|---|---|---|
| Studio | **Live-proven** (bridge, 2026-12-09/10 — speed ramps, fades, transitions, Fusion zoom verified live) | Open with a project loaded. Preferences > System > General > External scripting using = Local. | https://www.blackmagicdesign.com/products/davinciresolve | Warning only, install continues; bridge setup is the real test. Link in manual-downloads.txt. |
| Blender | **Live-proven 2026-12-10** (add-on server answering on 9877) | Nothing by hand — installer / tray Fix Blender add-on installs + enables the add-on. Open Blender and its 9877 server auto-starts. | https://www.blender.org/download/ | Warning only, install continues. Link in manual-downloads.txt. |
| ComfyUI | **Live-proven 2026-12-10** (answers on 8188) | Use port 8188 (installer fix script, or Comfy Desktop > Builds > Startup arguments > --port 8188). Start Comfy Desktop. | https://www.comfy.org/ | Warning only, install continues. Link in manual-downloads.txt. |
| LUNA | Built + mock-tested only (13/13 MockEngine), **NOT live-proven**. Tower 2026-12-10: Add On NOT installed. | Install the Billet LUNA Bridge Add On from the existing SDK (never re-download it). In LUNA check Add Ons > Windows > Billet LUNA Bridge, then run Start-Billet-LUNA-Bridge.ps1. | https://www.uaudio.com/luna | Warning only, install continues. Link in manual-downloads.txt. |
| Pro Tools | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: launch failed WinError 740, PTSL certificate NOT installed. | Free Avid signup + install the PTSL certificate once (developer.avid.com/scripting), generate the stubs, then ALWAYS launch Pro Tools as admin (tray: Launch app as admin). | https://www.avid.com/pro-tools | Warning only, install continues. Link in manual-downloads.txt. Pro Tools is never downloaded. |
| Ableton Live | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: was "not found" (gateway checked only standard paths). | In Live: Preferences > Link, Tempo & MIDI > Control Surface > pick BilletMCPGateway, then restart Live. | https://www.ableton.com/en/live/ | Warning only, install continues. Link in manual-downloads.txt. Live is never downloaded. |
| FL Studio | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: was "not found". | In loopMIDI create a port named "FL MCP" and leave loopMIDI running. In FL: Options > MIDI settings — enable the "FL MCP" port, Controller type BilletMCPGateway, restart FL Studio. | https://www.image-line.com/fl-studio-download/ | Warning only, install continues. Link in manual-downloads.txt. FL Studio is never downloaded. |
| Premiere Pro | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: was "not found". | CEP panel Billet Premiere installed (PlayerDebugMode set). In Premiere: Window > Extensions > Billet Premiere. | https://www.adobe.com/products/premierepro.html | Warning only, install continues. Link in manual-downloads.txt. Adobe apps are never auto-downloaded. |
| After Effects | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: was "not found". | In After Effects: Edit > Preferences > Scripting & Expressions > Allow Scripts to Write Files and Access Network ON. | https://www.adobe.com/products/aftereffects.html | Warning only, install continues. Link in manual-downloads.txt. Adobe apps are never auto-downloaded. |
| Photoshop | Built + mock-tested only, **NOT live-proven**. Tower 2026-12-10: launch timed out at 30 s (slow start, not failure). | Just open Photoshop (Creative Cloud sign-in). Generative Fill only: load billet_photoshop_uxp.psjs in the UXP Developer Tool. | https://www.adobe.com/products/photoshop.html | Warning only, install continues. Link in manual-downloads.txt. Adobe apps are never auto-downloaded. |
| OBS Studio | Built + mock-tested only (21 checks), **NOT live-proven**. Tower 2026-12-10: WebSocket 4455 NOT enabled. | In OBS: Tools > WebSocket Server Settings — enable the server, port 4455, set a password (the gateway reads it from OBS's own config file — nothing else to set). | https://obsproject.com/download | Warning only, install continues. Link in manual-downloads.txt. |
| Spotify | Built + mock-tested only (29 checks), **NOT live-proven**. Tower 2026-12-10: NOT authorised (no OAuth). | One-time OAuth: run mcp\bridges\spotify\spotify_auth.py and log in. Premium needed for playback. | https://www.spotify.com/download/ | Warning only, install continues. Link in manual-downloads.txt. |

## The matrix

| Software | Official API? | What Muse CAN do | What it CANNOT do | Next step |
|---|---|---|---|---|
| **Studio** | Yes — Python scripting API + existing `davinci-resolve-mcp` bridge, port 8000 | Everything the bridge already does: projects, timelines, clips, grades, render. Passthrough, unchanged. | Speed ramps / transitions / fades via MCP on Studio 21.0.2.4 (needs 21.1+). | **Live-proven 2026-12-09/10.** One-time setup: open with a project loaded; Preferences > System > General > External scripting using = Local. Download: https://www.blackmagicdesign.com/products/davinciresolve — if not installed: warning only, install continues. |
| **Blender** | No official MCP; `bpy` only inside Blender | Scene info, run allowlisted scripts, render, export FBX/OBJ/glTF, list library parts. | Nothing outside Blender's own process — needs the Billet add-on socket (127.0.0.1:9877). | Nothing by hand: installer installs + enables the add-on, server auto-starts on Blender open. If broken, `blender_fix_addon` / tray Fix Blender add-on. |
| **ComfyUI** | Yes — native HTTP/WS API, port 8188, **zero built-in auth** | Queue prompts, poll history, download outputs, list real checkpoint filenames, interrupt, system stats. | Nothing without ComfyUI running; model names must be confirmed, never guessed. | Run `comfyui_list_models`. |
| **After Effects** | No official MCP. ExtendScript (.jsx, ES3) + `aerender` CLI. Adobe local MCP in private beta early 2027. | Create comps, text/shape layers, keyframes, expressions, effects by match name, render queue, `aerender` headless render, preview a frame. | Interactive tools with no scripting hooks (Roto Brush / Object Matte), third-party plugin dialogs, modal dialogs that stall a bridge. `.aep` is an undocumented binary — never edit it without AE. | Enable Preferences > Scripting & Expressions > Allow Scripts to Write Files and Access Network. Billet AE bridge runs allowlisted `.jsx` via COM on Windows (`run_ae_bridge.ps1`, gateway v0.4.2) — **BUILT 2026-12-09, needs a live Windows test**. |
| **Premiere Pro** | No official MCP. ExtendScript via CEP panel + QE DOM; UXP API officially in 25.6. | Import media, bins, sequences, insert/trim/move/remove clips, markers, effects, captions from .srt/.vtt, export via Media Encoder. | Change a timeline clip's speed or direction (no setter in ExtendScript or UXP), remove an effect via script, Generative Media / Generative Extend via script, run headless (no CLI — Premiere must be open). | **BUILT 2026-12-09 (gateway v0.5.0, mock-tested on Linux).** Install Billet CEP bridge panel (file transport — job/result JSON in the jobs folder), PlayerDebugMode for the unsigned panel. Live test still needed with Premiere open on the tower. **Plan the UXP migration before CEP is removed from new versions, Dec 2029** (disabled by default in AE Dec 2028). |
| **Photoshop** | UXP (modern JS, 22.0+, `.psjs`) is current; ExtendScript (`.jsx`) legacy but still works; cloud Photoshop API is cloud-only. No stable HTTP API for the desktop app. | Documents, layers, text, masks, selections, filters, adjustments, Smart Objects, artboards, Generative Fill / Expand / Upscale (via UXP bridge), batch export of PSDs (thumbnails / covers). | Nothing without Photoshop open; `batchPlay` / Neural Filters need the UXP bridge plugin loaded; Generative features spend Firefly credits. | Billet bridges: UXP scripts + ExtendScript via COM on Windows (`run_photoshop_bridge.ps1`); UXP bridge on 127.0.0.1:38452 — **BUILT 2026-12-09 (gateway v0.4.2), needs a live Windows test**. |
| **Pro Tools** | **Yes — official.** Pro Tools Scripting SDK (PTSL), gRPC on 127.0.0.1:31416, language-independent, all tiers incl. Intro, since 2022.9/2022.12. 159 commands (PTSL 2026). | Open/close/save sessions, query session, tracks, clips, playback state, create tracks, import audio, timeline edits, memory locations, trigger playback/record, export/bounce stems in various formats. | Deep parameter editing for every AAX plugin (PTSL covers session/timeline/transport/export, not every plugin knob). No work without Pro Tools open and the PTSL server running. | **Blocker: free Avid developer signup + certificate** at developer.avid.com/scripting. Sign up once, install the certificate on the tower, then the gateway can talk to Pro Tools. |
| **LUNA** | Builder SDK (beta, `@uaudio/luna-builder-sdk`, Node 22+). Add Ons run inside LUNA or in a browser page talking to LUNA on the same machine. LUNA Free on Windows since 21 May 2024; LUNA 3.0 Sep 2026. | Sessions, transport, tracks, controls, buses, playlists, clips, MIDI, automation, renders, recording — implemented and tested against a live LUNA (per the SDK). | Stream audio out of LUNA to Muse (SDK carries MIDI/control only, not audio). Any control without the Add On installed and LUNA open. | **BUILT 2026-12-09 (gateway v0.5.0):** Billet LUNA Bridge Add On + Node bridge server (`bridges/luna/`, 13/13 MockEngine tests, full HTTP bridge test against the mock). Fast's LUNA is **3.1.2.4699** (meets the 3.1.2+ floor) and the SDK is already installed on the tower — detected, never downloaded again. Tick **LUNA Bridge** in the Billet MCP Suite installer, then in LUNA check Add Ons > Windows > Billet LUNA Bridge and run `Start-Billet-LUNA-Bridge.ps1`. Render to completion still needs a live Windows test. |
| **Ableton Live** | No official API. Routes: Python MIDI Remote Script opening a localhost socket (community `ableton-mcp` pattern); Max for Live device (Suite only); AbletonOSC UDP 11000; Extensions SDK (`.ablx`, beta, Suite 12.4.5+). | Session scaffolding, MIDI clips, device loading, parameter tweaks, transport, fire clips, tempo, track volume/pan. | Nothing without the Remote Script / Max device loaded in Live; arbitrary Python in Live is powerful — keep it behind the same allowlist/gating as `blender_exec_code`. | Install Billet Remote Script in `%USERPROFILE%\Documents\Ableton\User Library\Remote Scripts\BilletMCPGateway`, socket **127.0.0.1:9878** (9877 is Blender's — Billet assigns Ableton 9878 to avoid the clash). |
| **FL Studio** | No external API. Only Python *inside* FL: MIDI Controller Scripting API (14 modules, 427+ functions) + Piano Roll scripts (`.pyscript`, on demand) + Edison scripts. | Transport, mixer (volume/pan/mute/solo, EQ, routing), channels, patterns, playlist, tempo, device control. | Piano-roll note edits only from an on-demand script — Muse queues the notes, Fast applies them with one click in FL (Tools > Scripts > Billet PianoRoll). No direct file/API access from outside FL. | **BUILT 2026-12-09 (gateway v0.5.0, mock-tested on Linux).** Install `device_BilletMCPGateway.py` + virtual MIDI cable (loopMIDI, port "FL MCP") + JSON mailbox at `%USERPROFILE%\.fl-studio-mcp\`. Live test still needed with FL open on the tower. |
| **OBS Studio** | **Yes — official.** obs-websocket v5, bundled in OBS 28+, `ws://127.0.0.1:4455`, password auth (SHA-256 challenge). | Scenes, sources, inputs, filters, transitions, start/stop stream & record, replay buffer, stats (bitrate, FPS, dropped frames). 100+ requests. | Nothing without OBS open and the WebSocket server enabled; no video editing — OBS records/streams, it does not cut. | **Built + mock-tested 2026-12-09.** Live test on Windows: enable Tools > WebSocket Server Settings in OBS, set a password, store it only on the tower (`bridges/obs/OBS_SETUP.md`). No panel/add-on needed. |
| **Spotify** | **Yes — official, but cloud.** Spotify Web API (`https://api.spotify.com/v1`) + Web Playback SDK. OAuth 2.0. | Search the catalogue, playback (play/pause/skip/seek/volume), queue, library, playlists, create playlists. | Playback control **requires Premium + an active device**. It cannot play audio through the gateway itself — it tells Spotify which device to play on. No offline use. | **Built + mock-tested 2026-12-09.** Live test on Windows: create a Spotify developer app, do the one-time OAuth on the tower (`python bridges/spotify/spotify_auth.py`), store the refresh token **only on the tower**, never in this repo. |

## Ports — all localhost except the gateway (8001)

| Service | Port | Bound to | Auth / notes |
|---|---|---|---|
| Billet MCP Gateway | **8001** | `0.0.0.0` (tailnet only) | Bearer fixed token |
| Billet MCP Suite | 8000 | `0.0.0.0` (existing) | Bearer fixed token (existing) |
| Blender add-on socket | 9877 | `127.0.0.1` only | none — gateway only |
| ComfyUI | 8188 | `127.0.0.1` only | none — gateway only (zero built-in auth) |
| After Effects bridge | — (COM) | local | `.jsx` allowlist; inline code gated OFF |
| Premiere CEP bridge | — (file transport) | local files | Panel inside Premiere reads `premiere_job.json`, runs the `.jsx`, writes `premiere_result.json` |
| Photoshop UXP bridge | 38452 | `127.0.0.1` only | COM on Windows; UXP panel for batchPlay |
| Pro Tools PTSL | 31416 | `127.0.0.1` only | gRPC + Avid certificate |
| LUNA bridge server | 8790 | `127.0.0.1` only | Node server loads the SDK, talks to LUNA engine on 4718 (the Add On panel is a web page and cannot listen on a port) |
| Ableton Remote Script | **9878** | `127.0.0.1` only | Billet-assigned (9877 is Blender's) |
| FL Studio bridge | virtual MIDI "FL MCP" + JSON mailbox | local | loopMIDI on Windows |
| OBS WebSocket v5 | 4455 | `127.0.0.1` only | password (SHA-256 challenge) |
| Spotify Web API | `https://api.spotify.com/v1` | **cloud** | OAuth, refresh token on tower only |

## Tool sets (in `tools.json` — 188 tools total, v0.5.0)

- `aftereffects_*` (15): status, project_info, run_script, create_comp, render, preview_frame + add_text_layer, add_shape_layer, add_solid, add_keyframe, set_effect, set_expression, import_media, add_to_render_queue, render_queue_start
- `premiere_*` (13): status, project_info, import_media, timeline_edit, add_marker, export, run_script + create_sequence, insert_clip, trim_clip, move_clip, add_effect, add_captions
- `photoshop_*` (12): status, document_info, run_script, export, batch_export + new_document, open_document, add_text_layer, add_adjustment_layer, apply_filter, resize, generative_fill
- `protools_*` (15): status, session_info, open_session, close_session, save_session, create_track, delete_track, set_track, import_audio, transport, get_playback_state, add_memory_location, timeline_edit, export_stems, bounce_mix
- `luna_*` (19): status, session_info, session_brief, transport, track_list, set_track, render, export_stems, list_sessions, open_session, plugin_shootout, midi_edit, close_session, save_session, create_track, set_tempo, add_clip, automation, launch
- `ableton_*` (11): status, ping, set_info, get_session_info, transport, fire_clip, set_tempo, create_midi_clip, set_device_param, set_track_volume_pan, add_track
- `flstudio_*` (10): status, project_info, transport, set_tempo, mixer_set, program_pattern + create_pattern, add_channel, set_mixer, export
- `obs_*` (11): status, get_version, scene_list, set_scene, get_source_list, record, stream, stats, set_source_filter_enabled, set_current_transition, replay_buffer
- `spotify_*` (11): status, search, playback, queue, playlist_create, playlist_add, devices, currently_playing, set_volume, seek, library
- `fusion_*` (12): add_comp, list_comps, add_transform, set_node, add_keyframe, get_keyframes, delete_keyframe, probe_comp, render_frame, animated_zoom, apply_setting, export_setting
- `studio_*` (10): speed, transition, fades, cdl, transform, keyframe_check, render_job, verify_output, snapshot, lint
- `ffmpeg_*` (7): probe, transcode, extract_audio, thumbnail, concat, trim, convert
- `app_launch` + `app_open` (2): launch any app by key, open an app with a file/session
- Plus the existing `billet_*` (2), `resolve_passthrough` (1), `blender_*` (24), `comfyui_*` (13).

Every `*_run_script` / inline-code path follows the Blender rule: script
files from an allowlist only, inline code gated OFF by default
(`BILLET_MCP_ALLOW_CODE_EXEC=1` on the tower, only for a task Fast
authorised). Every `*_status` tool reports **what was checked** — install
candidates, registry keys, ports — and never pretends success.

## General detection — Fast's standing rule

Never hard-code one install path, username, drive, or version. Config
(`billet_mcp_config.json`) holds **candidate lists**, checked in order,
for every app:

- **Adobe (AE / Premiere / Photoshop):** `C:\Program Files\Adobe\Adobe <App> 2019–2026\…` (After Effects CC 2019 and Photoshop 2023 are the tower's installs), registry `HKLM\SOFTWARE\Adobe\<App>`, Creative Cloud install location, custom path override in config.
- **Pro Tools:** `C:\Program Files\Avid\Pro Tools\ProTools.exe`, `C:\Program Files (x86)\…`, registry `HKLM\SOFTWARE\Avid\Pro Tools`, PTSL port 31416 ping, certificate presence check.
- **LUNA:** `C:\Program Files\Universal Audio\LUNA\LUNA.exe`, `%LOCALAPPDATA%\Universal Audio\LUNA\`, UA Connect location, Add On folder check.
- **Ableton:** `C:\Program Files\Ableton\Live 12/11 Suite|Standard\Program\…`, `%USERPROFILE%\AppData\Local\Ableton\…`, User Library / Remote Scripts folder.
- **FL Studio:** `C:\Program Files\Image-Line\FL Studio 2026/2025/2024/21\FL64.exe`, `C:\Program Files (x86)\…`, user data folder, loopMIDI port list.
- **OBS:** `C:\Program Files\obs-studio\bin\64bit\obs64.exe`, `C:\Program Files (x86)\…`, WebSocket port 4455 ping.
- **Spotify:** desktop app path + Web API OAuth token presence (fingerprint only, never the token value).
- If a check fails: show what was checked, offer a manual pick / fallback
  (config `custom_paths`), never silently abort or pretend success.

## Priority — build order

**Tier 0 — done / in progress:** Studio, Blender, ComfyUI.

**Top 3 to build first after Tier 0:**
1. **Pro Tools** — the only music app here with a real official SDK (PTSL/gRPC). Fast's music, "Three Step", vocal chain, stems — this is the one that unlocks professional audio properly. **BUILT 2026-12-09 (gateway v0.4.2, mock-tested on Linux)** — the bridge, stub generator and installer component are done; the remaining step is the one free Avid signup + certificate, then a live Windows test.
2. **LUNA** — Fast's actual DAW (his "Three Step" file is a LUNA export). The Builder SDK is beta and needs a Windows check, but if it works it is the shortest path from his existing sessions to Muse control.
3. **Ableton Live** — the Remote Script socket pattern is proven (community servers use it today), and it is the best live / beat-making complement to Pro Tools/LUNA. **BUILT 2026-12-09 (gateway v0.4.2, mock-tested on Linux)** — the Remote Script, installer copy and gateway dispatch are done; the remaining step is picking BilletMCPGateway as a control surface once in Live, then a live Windows test. FL Studio is the same pattern — **BUILT 2026-12-09 (gateway v0.5.0, mock-tested on Linux)** — device script + PianoRoll script + loopMIDI; the remaining step is the one in-app MIDI setup, then a live Windows test.

**Then:** OBS Studio (easiest quick win — official WebSocket, no panel, unlocks recording/streaming for the 1M-followers goal), Spotify (cloud OAuth, last — it is not a tower app, and playback needs Premium). **Photoshop + After Effects are BUILT already (gateway v0.4.2, real COM dispatch), and FL Studio + Premiere Pro are BUILT already (gateway v0.5.0)** — they still need the live Windows test with the app open on the tower.

**Quickest wins if Fast wants momentum first:** OBS, Spotify, Pro Tools
(in that order — OBS needs only a password, Spotify only an OAuth login,
Pro Tools only the Avid certificate).

## What Fast needs to confirm / do

- **Pro Tools:** Avid developer signup + PTSL certificate installed on the tower (free, developer.avid.com/scripting). Which Pro Tools tier/version is on the tower?
- **LUNA:** **BUILT 2026-12-09 (gateway v0.5.0)** — Billet LUNA Bridge Add On + Node bridge server, 13/13 MockEngine tests. Fast's LUNA is **3.1.2.4699** (meets the 3.1.2+ floor) and the SDK is already installed on the tower. Still to confirm from Fast: where the SDK installed, whether he built/installed any Add On yet, whether LUNA shows the Add On. Live Windows test still needed (checklist in `bridges/luna/README-Billet-LUNA-Bridge.md`).
- **Adobe:** CONFIRMED on the tower 2026-12-09 — After Effects CC 2019, Photoshop 2023 (Premiere year still unconfirmed). Creative Cloud login is Fast's — Muse never asks for it.
- **Ableton / FL Studio:** which one does Fast actually use for beats (if either)? Which edition/version?
- **OBS:** is OBS installed? Set the WebSocket password once (Tools > WebSocket Server Settings).
- **Spotify:** Premium? Create the developer app + one-time OAuth on the tower.

## Security (same as the core gateway)

- Gateway 8001 is the only thing on the tailnet. Every app bridge binds
  `127.0.0.1` only (Spotify excepted — it is a cloud API, OAuth token on
  the tower only).
- No token, password, certificate, or OAuth refresh token value in any
  file in this repo, in chat, or in logs — fingerprints only.
- Kill Switch kills the gateway + Blender + ComfyUI + OBS/bridges and
  restarts clean. It never kills the Studio app / Pro Tools / LUNA while
  a session is open unless Fast says so, and never touches projects.
- Numbered logs: `billet-mcp-001.log`, … in
  `%LOCALAPPDATA%\Billet Audio Works\MCP\logs\`.

## Sources (research 2026-12-09)

- After Effects: ExtendScript + aerender; community `ae-mcp` / `mcp-aftereffects`; Adobe local MCP private beta early 2027; CEP retirement Dec 2029, UXP beta AE 27.1.
- Premiere Pro: CEP panel + ExtendScript/QE (`premiere-pro-mcp`, `premiere-cli`); UXP API in 25.6; no headless/CLI; speed-change and effect-removal gaps.
- Photoshop: Adobe developer docs — UXP (22.0+, `.psjs`), ExtendScript legacy, cloud Photoshop API; community `photoshop-mcp` (COM on Windows, UXP bridge 38452).
- Pro Tools: Avid — Pro Tools Scripting SDK, PTSL gRPC port 31416, free signup + certificate, 159 commands (PTSL 2026); community `ptsl-mcp-server`.
- LUNA: UA — LUNA Builder SDK (beta, Node 22+, sessions/transport/tracks/clips/MIDI/renders, no audio streaming); LUNA Free on Windows since 21 May 2024, LUNA 3.0 Sep 2026.
- Ableton Live: Remote Script socket / Max for Live / AbletonOSC UDP 11000 / Extensions SDK beta (Suite 12.4.5+); no official API.
- FL Studio: Image-Line MIDI Controller Scripting API (14 modules, 427+ functions); Flapi / `fl-studio-mcp` (virtual MIDI + JSON mailbox); piano-roll edits are on-demand only.
- OBS Studio: obs-websocket v5, bundled OBS 28+, `ws://127.0.0.1:4455`, password auth.
- Spotify: Spotify Web API / Player API / Web Playback SDK; OAuth; Premium required for playback control.

## Full-control additions (v0.4.0–v0.5.0, 2026-12-09)

112 new tools on top of the original 76, all wired into the gateway (`billet_mcp_server.py` dispatch, not just listed) — 188 tools total in v0.5.0. The counts below are **category totals in v0.5.0** (not "new since v0.3.x"), counted from `tools.json` plus the per-app tool files; they sum to 188 together with the 4 gateway tools (`billet_status`, `billet_detect`, `app_launch`, `app_open`):
- **Studio/Fusion (23 total):** `fusion_add_comp`, `fusion_list_comps`, `fusion_add_transform`, `fusion_set_node`, `fusion_add_keyframe`, `fusion_get_keyframes`, `fusion_delete_keyframe`, `fusion_probe_comp`, `fusion_render_frame`, `fusion_animated_zoom` (punch / slow_push_in / zoom_out / pan), `fusion_apply_setting`, `fusion_export_setting`, `studio_speed`, `studio_transition`, `studio_fades`, `studio_cdl`, `studio_transform`, `studio_keyframe_check`, `studio_render_job` (unverified — refuses), `studio_verify_output`, `studio_snapshot` (unverified — refuses, use `project_manager snapshot`), `studio_lint`, plus `resolve_passthrough` (forwards to the Billet MCP Suite bridge on port 8000). See `FUSION.md`.
- **Blender (24 total):** `blender_create_object`, `blender_delete_object`, `blender_duplicate_object`, `blender_set_object_transform`, `blender_set_material`, `blender_add_modifier`, `blender_set_render_settings`, `blender_render_animation`, `blender_render`, `blender_import_file`, `blender_export`, `blender_list_materials`, `blender_list_parts`, `blender_set_camera`, `blender_set_light`, `blender_save_blend`, `blender_open_blend`, `blender_list_collections`, `blender_append_from_library`, `blender_scene_info`, `blender_exec_code`, `blender_run_script`, `blender_launch`, `blender_status` (+ headless runner `bridges/blender_headless.py`).
- **Adobe/FFmpeg (47 total):** After Effects (15 — comps, text/shape/solid layers, keyframes, effects, expressions, import, preview, project info, render queue, run script, status), Premiere Pro (13 — sequences, insert/trim/move clips, markers, effects, captions, export, import, project info, run script, status, timeline edit), Photoshop (12 — documents, text/adjustment layers, filters, resize, export, batch export, generative fill, run script, status), FFmpeg (7 — probe/transcode/extract-audio/thumbnail/concat/trim/convert). Bridges in `bridges/aftereffects/`, `bridges/premiere/`, `bridges/photoshop/`; see `bridges/README_ADOBE_FFMPEG.md`.
- **DAWs/OBS/Spotify/ComfyUI (90 total):** Pro Tools (15), LUNA (19: 18 bridge + launch), Ableton (11), FL Studio (10), OBS (11 — status/version/scenes/sources/record/stream/stats/filter/transition/replay-buffer), Spotify (11 — status/search/playback/queue/playlists/devices/now-playing/volume/seek/library), ComfyUI (13). Bridges in `bridges/protools/`, `bridges/luna/`, `bridges/ableton/`, `bridges/flstudio/`, `bridges/obs/`, `bridges/spotify/`, `bridges/comfyui/`; see `bridges/README_DAW_OBS_SPOTIFY.md`.

Gateway dispatch is real for: Fusion/Studio (passthrough), Blender (add-on socket), ComfyUI (native API), FFmpeg (argv subprocess, allowlist), OBS (stdlib WebSocket client, mock-tested), Spotify (Web API client, auto token refresh, mock-tested), LUNA (Add On HTTP 8790), Pro Tools (PTSL bridge subprocess), Ableton (socket 9878), FL Studio (mailbox job — real dispatch, honest ok:false + install step when the device script is not listening), Premiere Pro (CEP panel file transport — real dispatch, honest ok:false + install step when the panel is not running), Adobe After Effects + Photoshop (real COM dispatch on Windows — `run_ae_bridge.ps1` / `run_photoshop_bridge.ps1` run the `.jsx` in the open app and read the result file back; Generative Fill polls the UXP job files; honest ok:false + install step anywhere else — never faked). Verification (2026-12-09, Linux): `python3 test_billet_mcp.py` — **62 passed, 0 failed**; OBS mock `bridges/obs/test_obs_client.py` — **21 passed, 0 failed**; Spotify mock `bridges/spotify/test_spotify_client.py` — **29 passed, 0 failed**; Pro Tools mock `bridges/protools/mock_ptsl/run_mock_ptsl_test.py` — **15 passed, 0 failed**; Ableton mock `bridges/ableton/test_ableton_script.py` — **22 passed, 0 failed**; LUNA mock `bridges/luna/tests/billet-luna.test.js` — **13 passed, 0 failed** (plus a full HTTP bridge test against the mock engine — render/shootout start verified with `wait:false`, completion is live-LUNA-only); FL Studio + Premiere Pro mock `test_fl_premiere.py` — **99 passed, 0 failed** (device script with stubbed FL API, gateway mailbox + panel round-trips, PianoRoll staging + apply, export paths, status tools, HTTP smoke test, plus the 32-check Node `.jsx` harness `bridges/premiere/test_premiere_bridge.js`). None of that is a Windows live test — OBS, Spotify, After Effects, Photoshop, Pro Tools, Ableton Live, LUNA, FL Studio and Premiere Pro still need one, with the app open on the tower.
