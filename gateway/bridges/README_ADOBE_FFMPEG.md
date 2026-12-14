# Adobe + FFmpeg Bridges — Billet MCP Gateway

**Group: Adobe (After Effects, Premiere Pro, Photoshop) + FFmpeg.**
Status 2026-12-09 (gateway v0.5.0): After Effects + Photoshop + Premiere Pro
bridges are written AND wired into the gateway — AE/Photoshop with real COM
dispatch (`run_ae_bridge.ps1` / `run_photoshop_bridge.ps1` — the gateway runs
the bridge in the open app and reads the result file back; Generative Fill
polls the UXP job files), Premiere via the CEP panel (file transport —
the panel reads `premiere_job.json`, runs `billet_premiere_bridge.jsx`
with `$.evalFile()`, writes `premiere_result.json`). Syntax + gateway mock
tests pass on Linux (`python3 test_billet_mcp.py` — 62 passed, 0 failed,
incl. 24 After Effects / Photoshop dispatch checks).
**Not run on the tower yet — needs the Windows live test below.**
Premiere Pro is BUILT (gateway v0.5.0, CEP panel + `.jsx`, mock-tested on
Linux — `test_fl_premiere.py` 97 checks, incl. the 32-check Node
`.jsx` harness `bridges/premiere/test_premiere_bridge.js`). No EXE/zip.

Tool count: **29 tools** in `adobe_ffmpeg_tools.json` (see the table
below). In `tools.json` the Adobe counts are now `aftereffects_*` (15),
`premiere_*` (13) and `photoshop_*` (12) — no existing name was changed
or duplicated.

## How the gateway talks to each bridge

One pattern everywhere — **JSON job file in, JSON result file out, on
localhost only**. The gateway never talks to an Adobe app over the network,
and no bridge ever listens on a port except the Photoshop UXP bridge
(38452, `127.0.0.1` only, gateway-only) — the Premiere CEP panel talks
over files, not a socket.

```
Muse --(Tailscale, Bearer fixed token)--> gateway :8001
  gateway writes  %LOCALAPPDATA%\Billet Audio Works\MCP\jobs\<app>_job.json
  gateway runs the bridge (COM / panel / subprocess — see per app)
  bridge writes %LOCALAPPDATA%\Billet Audio Works\MCP\jobs\<app>_result.json
  gateway reads the result and returns it to Muse
```

- Job shape: `{"action": "<name>", "params": {...}}`
- Result shape: `{"ok": true|false, "action": "<name>", "result": {...},
  "error": "<message or null>"}`
- **Every bridge reports what it actually did.** A failed action returns
  `ok:false` with the reason — nothing ever pretends success.
- **Script allowlist:** bridges only run from the allowlist dirs in
  `billet_mcp_config.json` (`%LOCALAPPDATA%\Billet Audio Works\MCP\scripts\<app>`
  and `C:\Rap Tyght\AI\3D Library`). Inline code is gated OFF by default
  (`BILLET_MCP_ALLOW_CODE_EXEC=1`), same rule as `blender_exec_code`.
- **FFmpeg allowlist (strict):** only paths under the 3D Library
  (`C:\Rap Tyght\AI\3D Library`), `C:\Rap Tyght`, or the current project
  folder. Never arbitrary system paths, never `C:\Windows`, never the
  gateway's own token file. No shell — `ffmpeg`/`ffprobe` run with argv
  only, so a filename can never become a command.

## Files

| File | What it is |
|---|---|
| `bridges/aftereffects/billet_ae_bridge.jsx` | AE ExtendScript bridge (ES3) — 12 actions |
| `bridges/aftereffects/run_ae_bridge.ps1` | AE COM runner — reaches the open app via `AfterFX.Application`, runs the bridge, reads the result back (gateway v0.4.2) |
| `bridges/aftereffects/Install-Billet-AE-Bridge.ps1` | AE installer — finds AfterFX.exe generally, copies the bridge files, verifies, prints the one in-app step |
| `bridges/aftereffects/aerender_run.ps1` | Headless render wrapper — finds `aerender.exe` generally (2019–2026, incl. CC 2019) |
| `bridges/premiere/billet_premiere_bridge.jsx` | Premiere ExtendScript + QE DOM bridge — 10 actions |
| `bridges/premiere/UXP_MIGRATION.md` | CEP retires Dec 2029 — the UXP migration plan |
| `bridges/photoshop/billet_photoshop_bridge.jsx` | Photoshop ExtendScript bridge — 9 actions |
| `bridges/photoshop/run_photoshop_bridge.ps1` | Photoshop COM / UXP runner — COM for the `.jsx`, job polling for the UXP `.psjs` (gateway v0.4.2) |
| `bridges/photoshop/Install-Billet-Photoshop-Bridge.ps1` | Photoshop installer — finds Photoshop.exe generally, copies both bridges, verifies, prints the UXP step |
| `bridges/photoshop/billet_photoshop_uxp.psjs` | Photoshop UXP bridge (batchPlay) — 10 actions incl. Generative Fill |
| `adobe_ffmpeg_tools.json` | 29 new tool definitions (MCP format, same as `tools.json`) |
| `bridges/README_ADOBE_FFMPEG.md` | This file |

## New tools (29)

| App | New tools |
|---|---|
| After Effects (9) | `aftereffects_add_text_layer`, `aftereffects_add_shape_layer`, `aftereffects_add_solid`, `aftereffects_add_keyframe`, `aftereffects_set_effect`, `aftereffects_set_expression`, `aftereffects_import_media`, `aftereffects_add_to_render_queue`, `aftereffects_render_queue_start` |
| Premiere Pro (6) | `premiere_create_sequence`, `premiere_insert_clip`, `premiere_trim_clip`, `premiere_move_clip`, `premiere_add_effect`, `premiere_add_captions` |
| Photoshop (7) | `photoshop_new_document`, `photoshop_open_document`, `photoshop_add_text_layer`, `photoshop_add_adjustment_layer`, `photoshop_apply_filter`, `photoshop_resize`, `photoshop_generative_fill` |
| FFmpeg (7) | `ffmpeg_probe`, `ffmpeg_transcode`, `ffmpeg_extract_audio`, `ffmpeg_thumbnail`, `ffmpeg_concat`, `ffmpeg_trim`, `ffmpeg_convert` |

Existing tools kept as-is: `aftereffects_status/project_info/run_script/
create_comp/render/preview_frame`, `premiere_status/project_info/import_media/
timeline_edit/add_marker/export/run_script`, `photoshop_status/document_info/
run_script/export/batch_export`.

## After Effects — install

1. Run the Billet MCP Suite installer with the **After Effects bridge**
   component ticked, or run `bridges/aftereffects/
   Install-Billet-AE-Bridge.ps1` by hand. It finds AfterFX.exe generally
   (registry both views, Program Files 2019–2026 + CC 2019 — the tower's
   install — PATH, or `-AfterFXPath`) and copies `billet_ae_bridge.jsx` +
   `run_ae_bridge.ps1` + `aerender_run.ps1` to
   `%LOCALAPPDATA%\Billet Audio Works\MCP\scripts\aftereffects\`
   (an allowlist dir), verifying each copy. If After Effects is not
   found it prints every path it checked and exits 1 — it never pretends
   the bridge is installed.
2. In After Effects: **Edit > Preferences > Scripting & Expressions**,
   turn ON **"Allow Scripts to Write Files and Access Network"**.
   Without it the bridge cannot read its job file or write its result
   file, and it will say so in the result.
3. The gateway runs the bridge through COM
   (`AfterFX.Application` → `app.DoScriptFile(bridge path)`) via
   `run_ae_bridge.ps1`, then reads the result file back. After
   Effects must be open with a project for every action except
   `project_info` (which reports "no project" honestly).
4. Headless renders: `bridges/aftereffects/aerender_run.ps1` finds
   `aerender.exe` itself (registry both views, `C:\Program Files\Adobe\
   Adobe After Effects 2023–2026\Support Files\`, any other version
   folder, PATH). Run it with `-Project`, `-Comp`, `-Output`. If it
   cannot find `aerender.exe` it prints every path it checked and exits
   1. Pass `-AerenderPath` with the exact exe as a manual fallback.

### What works / what cannot be controlled

Works: project info, create comps, text/shape/solid layers, keyframes,
effects by match name (e.g. `ADBE Gaussian Blur 2`) with parameters,
expressions, media import, render queue add/start, `aerender` headless
render, preview a frame to PNG.

**Cannot:** Roto Brush / Object Matte (no scripting hooks at all — hand
work in the UI); third-party plugin dialogs or any modal dialog (stalls
the bridge until someone clicks it); the `.aep` file itself (undocumented
binary — never edited without AE); interactive tools (paint, puppet pins
by hand, camera moves by hand).

## Premiere Pro — install

1. Tick the **Premiere Pro bridge** component in the Billet MCP Suite
   installer (v1.2.0+). It copies the CEP panel
   (`BilletPremierePanel/`) to
   `%APPDATA%\Adobe\CEP\extensions\com.billetaudioworks.premiere\`
   and sets PlayerDebugMode for CSXS.9 through CSXS.13, or run
   `bridges/premiere/Install-Billet-Premiere-Bridge.ps1` by hand from
   the bridge folder. The panel ships in this repo — the gateway
   also keeps a copy of `billet_premiere_bridge.jsx` at
   `bridges/premiere/` as the fallback the panel reads if its own
   `jsx/` copy is missing. The panel lives inside Premiere and talks
   to the gateway over **files, not a socket**: it polls
   `premiere_job.json` in the jobs folder, runs the bridge with
   `$.evalFile()`, and writes `premiere_result.json` back. It also
   writes a heartbeat (`premiere_panel_alive.json`) every 5 seconds
   so `premiere_status` can tell whether the panel is loaded.
2. **PlayerDebugMode (unsigned panel):** the panel is unsigned, so enable
   debug mode once on the tower. The installer does this for you; by
   hand, run in PowerShell:
   ```powershell
   foreach ($v in 9,10,11,12,13) {
     reg add "HKCU\Software\Adobe\CSXS.$v" /v PlayerDebugMode /t REG_SZ /d 1 /f
   }
   ```
   (CSXS.9 = Premiere CC 2018, CSXS.10 = CC 2019, CSXS.11 = 2021–2024,
   CSXS.12 = 2025, CSXS.13 = 2026. Set all five; the one that matches
   the installed version takes effect.) Restart Premiere.
   Without it, Premiere refuses to load the unsigned panel and
   `premiere_status` will report "panel not loaded" — with the registry
   keys it checked.
4. Premiere must be open with a project and an active sequence for
   timeline actions. **Premiere has no headless mode and no CLI** — it
   cannot render or edit with the app closed.
5. Sequences need a preset: `premiere_create_sequence` takes a preset
   name (searched under `...\Adobe Premiere Pro 2023–2026\Settings\
   SequencePresets`) or a full `.sqpreset` path. Exports need a Media
   Encoder preset (`.epr`, searched under the AME presets folders) —
   export queues into Adobe Media Encoder; the file appears when AME
   finishes.

### What works / what cannot be controlled

Works: project info, import media (into a bin), create sequence, insert /
overwrite clips, trim, move, markers, add effects by Effects-panel name
with parameters where reachable, caption tracks from `.srt`/`.vtt`,
export via Media Encoder queue.

**Cannot:** change a timeline clip's **speed or direction** (no setter in
ExtendScript or UXP); **remove an effect** via script (no API — delete it
by hand in Effect Controls); Generative Media / Generative Extend via
script; run headless.

### UXP migration

CEP retires **December 2029**. The UXP API is official from Premiere
25.6. Plan, gaps to verify, and the phase-by-phase switch are in
`bridges/premiere/UXP_MIGRATION.md`. The gateway is insulated: it only
ever writes a job file and reads a result file, so the tool names and
Fast's workflow do not change when the panel swaps from CEP to UXP.

## Photoshop — install

1. Run the Billet MCP Suite installer with the **Photoshop bridge** component
   ticked, or run `bridges/photoshop/
   Install-Billet-Photoshop-Bridge.ps1` by hand. It finds Photoshop.exe
   generally (registry both views, Program Files 2022–2026 — the tower
   has Photoshop 2023 — PATH, or `-PhotoshopPath`) and copies both
   bridges + the runner to
   `%LOCALAPPDATA%\Billet Audio Works\MCP\scripts\photoshop\`,
   verifying each copy.
2. ExtendScript bridge: gateway runs it via COM
   (`Photoshop.Application` → `app.DoJavaScriptFile`) through
   `run_photoshop_bridge.ps1`. Photoshop must be open. No special
   preference needed.
3. UXP bridge: the optional Billet UXP bridge panel on
   `127.0.0.1:38452` loads the `.psjs` and hands it jobs. Without the
   panel, load the `.psjs` in the UXP Developer Tool — it reads its own
   job file (`photoshop_uxp_job.json`) and writes its own result file.
   UXP file access needs the plugin to have file permissions (Developer
   Tool load grants it; an installed plugin needs the right manifest).
   If access is denied, the script reports it instead of pretending.
4. **Generative Fill** (`photoshop_generative_fill`, UXP only) needs
   **all of**: Photoshop 24.0+, Fast signed in to Creative Cloud inside
   Photoshop, an **active selection** on the layer, and **Firefly
   generative credits** left. It spends credits on every use. If any of
   those is missing the tool returns `ok:false` with the reason.

### What works / what cannot be controlled

Works (both bridges): document info, new/open documents, text layers,
adjustment layers (levels, curves, hue/saturation, color balance,
black & white, photo filter, channel mixer, gradient map, invert,
threshold, posterize, selective color, vibrance, solid/gradient/pattern
fill), filters (Gaussian blur, unsharp mask, sharpen, high pass, median,
add noise, motion blur, blur, despeckle, dust & scratches, average),
canvas resize, export PNG/JPG/PSD, batch export of a PSD folder.
UXP only: Generative Fill (with the conditions above), Neural Filters
(needs the filter's model downloaded in Photoshop).

**Cannot:** anything without Photoshop open; Generative Fill / Neural
Filters through the ExtendScript bridge (UXP only); Generative features
without sign-in + credits; batchPlay / Neural Filters without the UXP
bridge panel loaded.

## FFmpeg — install

Nothing to install — **ffmpeg is already on the tower** (the installer
logs found it). The gateway runs `ffmpeg` / `ffprobe` as a subprocess
(argv only, no shell). If the gateway cannot find `ffmpeg` on PATH it
reports what it checked (`ffmpeg_probe` / `ffmpeg_status` style) and
never pretends a transcode worked. Detection candidates (gateway):
`ffmpeg` on PATH, then the usual Windows install spots.

Works: probe, transcode (h264/h265/vp9/av1/prores), extract audio,
thumbnails, concat (demuxer for matching codecs, re-encode for mixed
files), trim, convert (mp4/mov/webm/gif/mp3/wav/png/jpg).

## What Fast must install / enable on the tower

- [ ] **After Effects CC 2019** (confirmed on the tower 2026-12-09) +
      Preferences > Scripting & Expressions > **Allow Scripts to Write
      Files and Access Network** ON. (AE CC 2019 is ExtendScript-era:
      the `.jsx` + COM path is the one used; UXP-beta features from
      AE 27.1 do not apply to it.)
- [ ] **Premiere Pro 2023–2026** + the Billet CEP panel installed +
      **PlayerDebugMode** registry keys set (see above) + Premiere
      restarted.
- [ ] **Photoshop 2023** (confirmed on the tower 2026-12-09; check the
      exact version in Photoshop > About — Generative Fill needs 24.0+)
      + UXP Developer Tool load of the `.psjs` (or the Billet UXP bridge
      panel) for the UXP actions; Creative Cloud sign-in + Firefly
      credits for Generative Fill.
- [ ] Confirm whether **Creative Cloud** is logged in — Muse never
      asks for Fast's Adobe login.
- [ ] Nothing new for FFmpeg — already on the tower.
- [ ] Copy the `bridges/` files above into the allowlist dirs on the
      tower (the installer / parent does this; no EXE, no zip).

## Test checklist (tower)

- [ ] AE: `aftereffects_status` finds the install + scripting enabled;
      `aftereffects_create_comp` + `aftereffects_add_text_layer` +
      `aftereffects_preview_frame` returns a real PNG Fast can see.
- [ ] AE: `aerender_run.ps1 -Project … -Comp … -Output …` renders a
      real file; run it with a bad comp name and confirm it fails
      honestly.
- [ ] Premiere: CEP panel loads (PlayerDebugMode), `premiere_status`
      green; `premiere_create_sequence` + `premiere_insert_clip` +
      `premiere_export` queues a real job in Media Encoder.
- [ ] Premiere: `premiere_trim_clip` / `premiere_move_clip` move a real
      clip; `premiere_add_captions` with a real `.srt` shows captions.
- [ ] Photoshop: `photoshop_new_document` + `photoshop_add_text_layer` +
      `photoshop_export` writes a real PNG; `photoshop_batch_export` on
      a folder of PSDs exports every file and lists any failures.
- [ ] Photoshop UXP: `.psjs` loads in the Developer Tool;
      `photoshop_generative_fill` with no selection returns the honest
      "needs a selection" error (no fake fill).
- [ ] FFmpeg: `ffmpeg_probe` on a real Bay 8 clip returns real codec/
      duration; `ffmpeg_thumbnail` writes a real PNG; `ffmpeg_transcode`
      with a path outside the allowlist is refused.
