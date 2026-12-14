# Billet MCP Gateway — v0.6.6 (209 tools)

> One gateway, every app — Studio, Blender, ComfyUI, LUNA, Pro Tools and more.
> • v0.6.6 • 209 tools • 10 December 2026
>
> **GitHub PDF:** [`Billet-MCP-Gateway-GitHub.pdf`](Billet-MCP-Gateway-GitHub.pdf) — the full
> product description (this README says the same thing, shorter). Every Billet
> repo on GitHub always ships with that PDF, plus this README.

## What it is

One gateway on the tower, port **8001**, same pattern as the Billet MCP Suite bridge
(port 8000): fixed bearer token, reachable only over Tailscale, never the public
internet. Muse talks to one endpoint and gets Studio + Blender + ComfyUI + LUNA.

It was called Billet MCP Suite; renamed **Billet MCP Gateway** on 2026-12-10 to stop the name confusion with Billet MCP Suite (the Studio bridge).

## NEW in v0.6.6 — silent file copy + background-activity indicator (209 tools, was 207)

Tower work can now run fully behind the scenes — no visible PowerShell,
no typing on Fast's screen. `billet_write_file` copies a file onto the
tower through the gateway itself: text or base64, SHA-256 verified when
given, max 10 MB, and it only writes into allowlisted Billet folders
(3D Library, Billet scripts, Billet Audio Works data, Billet-Review,
gateway dir) — any other path is refused, existing files are refused
unless overwrite=true (old file backed up first), and every copy is
logged to `logs/file-copies.log`. It never runs a shell and never
executes what it writes. `billet_activity` reports what background work
is running right now (job, plain-language summary, started time) plus
the last 10 finished jobs. The gateway also writes the same data to
`activity.json` next to itself while any long tool runs (Blender render,
file copy, Ollama chat, install...), so the tray can poll it without a
tool call. The tray (v1.0.17) lights its icon up orange / pulses with a
glowing dot while a job runs, with a tooltip and status line saying
what is running — back to normal when idle. And the new **Billet
Overlay** (v1.0.0, tickable installer component) is a small draggable
floating 3D tachometer showing GPU / CPU / RAM + the same background
activity; its gauge face is the real Billet Dial part render from the
3D Library. Built + mock-tested in the VM suite (158 passed, 0 failed);
live tower test still needed after the v1.3.9 installer deploys it.

## NEW in v0.6.5 — Ollama, the local LLM (207 tools, was 202)

Ollama on the tower (127.0.0.1:11434, localhost only, no cloud, no API
key) is now a gateway app. `ollama_chat` / `ollama_generate` talk to
the local `qwen3-coder:30b` model silently through Ollama's HTTP API —
no terminal window, no typing on Fast's screen. `ollama_review_code`
asks it to review a Billet file. Qwen Code (the terminal app) is the
same model for Fast to type to; the gateway never drives it by typing.
Models are already downloaded — never pull them again. First reply
after idle can take ~3.5 minutes while the 17 GB model loads. Built +
mock-tested in the VM suite; live tower test still needed.

## NEW in v0.6.4 — Virtual display (202 tools, was 200)

Windows has no screen to read when the monitor is off, so Remote Control
screenshots come back black. New tools: `virtual_display_status` (is a
virtual display driver present — lists display adapters + monitors, and
says plainly whether screenshots will go black) and `virtual_display_fix`
(one click: downloads the official free Virtual Display Driver,
VirtualDrivers, MIT, SignPath-signed, verifies its signature, installs
it and checks the device reports OK). Also in the installer (OFF by
default — a driver install needs admin) and the tray (Install virtual
display driver). A failed virtual display install is a warning, never a
failed install. Full free-options comparison (USBMMIdd, Parsec VDD,
ZakoDisplay / SudoVDA, ge9 IddSampleDriver, HDMI dummy plug):
`bridges/virtual-display/README-Virtual-Display.md`. Fast's tower driver
is not confirmed yet — candidates + how to confirm are in that README.

## NEW in v0.4.1 — Launch (187 tools, was 182)

If an app is not running, the gateway can launch it when needed. New tools:
`comfyui_launch`, `blender_launch`, `luna_launch`, plus generic `app_launch`
(any app by key) and `app_open` (launch an app with a file / session).
Safety, in order: already running → no second copy is started; exe found by
general detection or an honest `ok: false` with everything checked, never a fake
launch; detached launch with a numbered log; bridge port polled up to
`wait_seconds` (default 30). Verified on Linux: `python3 test_billet_mcp.py` —
**62 passed, 0 failed**. Not run on the tower yet.

## Tools — 209 in total (v0.6.6)

Counts from `tools.json`:

| Program | Tools | Notes |
|---|---|---|
| Studio | 11 | Passthrough to the Billet MCP Suite bridge (port 8000) + speed, transition, fades, CDL, transform, Fusion tools |
| Blender | 24 | Scene, render, export, reuse-first library parts; add-on socket 127.0.0.1:9877 |
| ComfyUI | 13 | Queue prompts, ZImage + Qwen workflows, list real model names, interrupt, stats |
| Fusion (Studio effects) | 12 | Fusion comps, animated zoom punch, push in / out |
| After Effects | 15 | Comps, layers, keyframes, effects, expressions, render queue, aerender |
| Premiere Pro | 13 | Sequences, clips, markers, effects, captions, Media Encoder export |
| Photoshop | 12 | Documents, layers, filters, export, batch export, Generative Fill (UXP) |
| Pro Tools | 15 | Sessions, tracks, mixer, transport, bounce / stems — official PTSL SDK |
| LUNA | 19 | Sessions, transport, tracks, MIDI, automation, render, stems — Builder SDK Add On |
| Ableton Live | 11 | Session, transport, clips, devices — Remote Script socket |
| FL Studio | 10 | Transport, patterns, mixer, export — piano-roll notes queued, one click in FL |
| OBS Studio | 11 | Scenes, sources, record / stream — official obs-websocket v5 |
| Spotify | 11 | Search, playback, queue, playlists — official Web API, OAuth on tower |
| FFmpeg | 7 | Probe, transcode, extract audio, thumbnail — argv only, allowlist paths only |
| App launch | 2 | `app_launch` + `app_open` |
| Virtual display | 2 | `virtual_display_status` + `virtual_display_fix` — Remote Control screenshots with the monitor off |
| Ollama (local LLM) | 5 | `ollama_status`, `ollama_list_models`, `ollama_chat`, `ollama_generate`, `ollama_review_code` — local qwen3-coder:30b, no cloud, no key, silent API (no screen typing) |
| Billet (meta) | 2 | Gateway status + general detection report |

- **Blender:** `blender_status`, `blender_scene_info`, `blender_run_script`
  (allowlisted scripts only), `blender_render`, `blender_export` (.fbx / .obj / .gltf),
  `blender_list_parts` (reuse first). `blender_exec_code` is gated OFF by default.
- **ComfyUI:** `comfyui_status`, `comfyui_queue_prompt`, `comfyui_get_output`
  (saved categorised into the 3D Library), `comfyui_list_models` (lists the real
  checkpoint filenames — never guessed), `comfyui_interrupt`, `comfyui_system_stats`.
  **Pipeline: Qwen / TripoSG builds the 3D geometry → ZImageTurbo renders it.**
  Checkpoint names **confirmed 2026-12-09 from Fast's screenshots**: Qwen
  `qwen_image_2512_fp8_e4m3fn.safetensors`, ZImageTurbo
  `z_image_turbo_int8_convrot.safetensors`, Hunyuan3D v2.1
  `hunyuan_3d_v2.1.safetensors`. Verify live with `comfyui_list_models` before queuing.
- **LUNA:** `luna_status`, `luna_session_brief`, `luna_transport`, `luna_track_list`,
  `luna_set_track`, `luna_render`, `luna_export_stems`, `luna_list_sessions`,
  `luna_open_session`, `luna_plugin_shootout`, `luna_midi_edit` — via a Billet LUNA
  Bridge Add On (UA Universe / LUNA Builder SDK, LUNA 3.1.2+).

## All apps

After Effects, Premiere Pro, Photoshop, Pro Tools (official PTSL SDK),
LUNA, Ableton Live, FL Studio, OBS Studio (official obs-websocket),
Spotify (official Web API), FFmpeg. Full matrix in `ALL_APPS.md`.
Top 3 to build first after Studio / Blender / ComfyUI: Pro Tools, LUNA, Ableton Live.
Claude is not an app to control — it is an AI client of MCP servers, like Muse.

## Bridge files ship — app-side setup is still manual

The Billet MCP Suite installer ships the bridge files for every app above inside its
Billet MCP Gateway component (`mcp/bridges/`). The setup **inside** each app
is still manual and not done yet: LUNA Bridge Add On is built 2026-12-09
(gateway v0.5.0, 13/13 MockEngine tests) but still needs installing in LUNA
and a live Windows test, Pro Tools
still needs the free Avid signup + PTSL certificate + generated stubs, Ableton /
FL Studio scripts still have to be installed in the apps, Premiere / After Effects /
Photoshop bridges still have to be installed in the apps, OBS still needs
obs-websocket v5 enabled, Spotify still needs a developer app + one-time OAuth.
Nothing for those apps is claimed working until it is tested live on Windows.

## Security

Fixed token once, stored only on the tower (user-only ACL), never in the repo,
in chat, or in logs. Gateway binds 0.0.0.0:8001 for Tailscale only; Blender (9877),
ComfyUI (8188) and the LUNA Bridge bind 127.0.0.1 only. Kill Switch kills the
gateway, Blender and ComfyUI and restarts clean — never Studio, never projects.

## General detection

Never hard-code one install path, username, drive, or version. The gateway checks
multiple locations, registry views, running processes, custom paths, drives and
versions, reports what it checked, and offers a manual fallback.

## Instruction manual + tooltips

Every Billet product ships with a very detailed instruction manual
(Help > Instruction Manual), with keyboard shortcuts shown right in the menu,
and optional tooltips (on / off, default on). Standing rule for all Billet software.

## Install

Copy `mcp/` to `%LOCALAPPDATA%\Billet Audio Works\MCP\`, install the Blender
add-on, start ComfyUI, run `Start-Billet-MCP.ps1` (generates the fixed token once),
send that token to Muse once. Also a tickable component in Billet Quick Editor Setup
v1.0.3 and Billet MCP Suite Setup v1.2.0.

## Honest limits

Design + prototype, verified on Linux only — **not run on Windows / the tower yet**.
ComfyUI checkpoint names are confirmed (see above) — verify them live before queuing.
LUNA Bridge Add On is **built 2026-12-09** (gateway v0.5.0, 13/13 MockEngine tests) and a real component in Billet MCP Suite Setup; Windows support must still be tested live.
