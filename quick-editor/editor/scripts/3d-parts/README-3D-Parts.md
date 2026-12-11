# Billet 3D Parts — ComfyUI + Blender scripts (tower-local, saves Muse usage)

**Library (PERMANENT):** `C:\Rap Tyght\AI\3D Library`
**Rule:** reuse a library part first. New parts go into the library, CATEGORIZED —
never a dump. Categories below match the library's existing folders plus the
editor's needs.

## Categories (new parts land here)

| Category | Library folder | What goes in it |
|---|---|---|
| Engine | `Engine parts\3 plugin and game ready` | engine blocks, pistons, turbos, manifolds |
| Dials | `3D Library\Dials` (new) | dial faces, rings, needles |
| Knobs | `3D Library\Knobs` (new) | control knobs, boost-controller knobs |
| Meters | `3D Library\Meters` (new) | Scope meters, VU / waveform meters |
| Panels | `3D Library\Panels` (new) | gunmetal panels, faceplates, skins |
| Effects | `3D Library\Effects` (new) | flash frames, glitch shards, speed-line wedges |
| Characters | `Characters - Umi and Kyo` (existing) | character rigs — do NOT touch without Fast |
| Worlds | `Worlds\2 loops and stills (plug-in)` | backgrounds, loops |
| Skins | `Skins and faceplates` (existing) | impala64, pitwall plates |

Existing library folders to reuse first: `Blender_Ready_Assets\meshes`,
`Engine parts\2 clean (Blender)`, `Units\3 plugin and game ready`,
`Billet 3D\Plugin models`, `Billet 3D\clean`.

## Local models — what was actually seen on the tower (2026-12-09, via MCP)

CONFIRMED checkpoint list 2026-12-09 from Fast's screenshots (exact filenames, use these — do NOT guess others):

- **Qwen** — image-to-3D. Evidence: `3D Library\Qwen_Parts_Renders`,
  `downloads\Prepare_Qwen_And_ZImage_For_Blender_20261207`,
  `Billet 3D\old - made with qwen 2.1 (do not sell)` — so Qwen 2.1 was used
  before, and those old parts must NOT be sold.
- **ZImageTurbo** — parts batch renders. Evidence:
  `3D Library\ZImage_Parts_Renders`, `downloads\ZImageTurbo_OneClick_Test`,
  `downloads\ZImageTurbo_Parts_Batch`.
- **One-click runners already on the tower** (do not rebuild them blind):
  `downloads\OneClick_ComfyUI_3D_Autopilot`,
  `downloads\3d Parts Pipeline SpecShift`,
  `AI\Build all 3D models (one click)\pictures`,
  `AI\Billet_Audio_Works_FluxSnap_Suite` (folder exists; contents not listed
  from here — see "Could not verify" below).
- **ComfyUI install location NOT found from here.** Tried
  `C:\ComfyUI` and `C:\Users\Dell\ComfyUI` — no subfolders returned.
  It may be a portable install under `downloads\OneClick_ComfyUI_3D_Autopilot`
  or elsewhere. **Fast: please confirm where ComfyUI lives and the exact
  Qwen / ZImage checkpoint filenames — CONFIRMED 2026-12-09, see below.**

## Could not verify from here (MCP limits)

- `media_storage get_files` returns `[]` for these folders — it only lists
  media files, not `.blend` / `.fbx` / `.obj` / checkpoint files. So no
  file-level inventory (no checkpoint filenames, no .blend names) was
  possible from here. Folder-level inventory only, above.
- Blender install path on the tower was not checked in this turn — the
  runner script checks the usual locations generally (see below).

## Files in this folder

- `Billet-Parts-Blender.py` — procedural Billet parts (dial, knob, meter,
  panel, bolt) in Look A gunmetal + orange glow. Run headless with Blender;
  exports `.blend` + `.fbx` into the categorized library folders.
- `Billet-Parts-ComfyUI-Workflow.json` — ComfyUI image-to-3D / render
  workflow. Model slots are CONFIRMED 2026-12-09 (Fast's screenshots):
  Qwen `qwen_image_2512_fp8_e4m3fn.safetensors` (diffusion_models),
  ZImageTurbo `z_image_turbo_int8_convrot.safetensors` (diffusion_models),
  Hunyuan3D v2.1 `hunyuan_3d_v2.1.safetensors` (checkpoints).
  `flux-2-klein-4b.safetensors.part` is INCOMPLETE — do NOT use it.
  Do not run it with a guessed checkpoint.
- `Run-Billet-Parts.ps1` — tower runner: finds Blender generally
  (registry / Program Files / custom paths), runs the Blender script,
  logs to the library. Run it on the tower, not here — that is the point:
  his computer does the work all day, Muse usage stays low.

## How to use (tower, Fast — nothing for you to do in chat)

1. Qwen / ZImage checkpoint names CONFIRMED 2026-12-09 (see above) + ComfyUI location confirmed.
2. Fill the two model slots in `Billet-Parts-ComfyUI-Workflow.json`.
3. Run `Run-Billet-Parts.ps1` — it builds the new parts and drops them,
   categorized, into `C:\Rap Tyght\AI\3D Library`.
4. Reuse first: before making a new part, check the library categories
   above + `Billet 3D\Plugin models` / `clean`.

## STEP TWO (2026-12-10) — render the library parts in all 4 skins + wire into the Editor

**Reuse first (Fast's rule):** the parts below already exist in the library —
do NOT rebuild them. The render run loads their `.blend` files and renders
them. Anything else already in the library is also reused before anything
new is built (see the folders table at the top of this file).

| Part reused | Library location | Used for |
|---|---|---|
| Billet-Dial | `3D Library\Dials\Billet-Dial.blend` + `.fbx` | Dial hero render per skin |
| Billet-Knob | `3D Library\Knobs\Billet-Knob.blend` + `.fbx` | **GUI knob faces** `knob-1..4.png` (CUT/GRADE/SOUND dials + header dial) |
| Billet-Meter | `3D Library\Meters\Billet-Meter.blend` + `.fbx` | Meter hero render per skin |
| Billet-Panel | `3D Library\Panels\Billet-Panel.blend` + `.fbx` | **GUI panel textures** `skin1..4-panel.png` (tiled on all 3 panels + header) |
| Billet-Bolt | `3D Library\Effects\Billet-Bolt.blend` + `.fbx` | Bolt hero render per skin |
| Pre-existing library | `Blender_Ready_Assets\meshes`, `Engine parts\2 clean (Blender)`, `Units\3 plugin and game ready`, `Billet 3D\Plugin models`, `Billet 3D\clean`, `Skins and faceplates` (impala64, pitwall plates), `ZImage_Parts_Renders`, `Qwen_Parts_Renders` | Reuse before building anything new. **Tower inventory of these folders was NOT listed in this turn** (no tower token in this session) — run `blender_list_parts` on the gateway first and check a folder before rebuilding a part that may already be there. |

**Files (this folder):**
- `Billet-Parts-Render-Skins.py` — Blender EEVEE renders, tower headless.
  Loads each library `.blend`, recolors its materials to each skin palette
  (same palettes as `BilletQuickEditor.ps1` `$skins`), renders transparent
  PNGs. Skips a part with no `.blend` — never rebuilds. Outputs:
  `Renders\Skins\Skin<n>-<SkinName>\` (hero renders) and
  `Renders\Skins\gui\` (`knob-1..4.png`, `skin1..4-panel.png`,
  `dial-`, `meter-`, `bolt-<n>.png`).
- `Billet-Parts-ComfyUI-Polish.py` — ZImageTurbo img2img polish via the
  ComfyUI HTTP API (127.0.0.1:8188). Reads `/object_info` from the LIVE
  ComfyUI and picks the loader / text-encoder / VAE names it reports —
  no node names guessed. Model: `z_image_turbo_int8_convrot.safetensors`
  (confirmed). Skips plainly (exit 0) if ComfyUI is down or the model
  cannot be loaded — Blender renders stand as the GUI textures.
- `Run-Billet-Parts-Render.ps1` — tower runner: pre-checks the 5 library
  parts exist (reuse), Blender renders, ComfyUI polish (optional), then
  wires the final textures into the Editor install
  (`%LOCALAPPDATA%\Billet Audio Works\Editor\branding\skin-textures\`)
  with the SAME filenames the GUI already loads — no code change needed.
  Backs up the old files first. Logs to
  `Renders\Skins\render-run.log`; any stop shows a topmost pop-up (what
  stopped, why, what to do next, 120 s timeout, run continues).

**GUI wire-in (already in source, v1.0.23 fix):** `BilletQuickEditor.ps1`
`Set-SkinTextures` loads `branding\skin-textures\skin<N>-panel.png` as the
tiled panel background and `knob-<N>.png` as the 3D knob faces. Bug found
2026-12-10: `Apply-Skin` set the flat panel colour AFTER
`Set-SkinTextures`, overwriting the baked texture — flat colour now runs
BEFORE it, so the baked texture wins and flat is only the fallback. This
fix is in source only (v1.0.23) — it ships with the NEXT Editor build,
not v1.0.22.

**To run on the tower (parent agent — this session has no tower token):**
1. Gateway `blender_list_parts` — confirm the 5 parts + pre-existing
   library folders; do not rebuild anything already there.
2. Gateway `comfyui_status` — ComfyUI up on 8188 (polish is optional).
3. Gateway `blender_run_script` with
   `C:\Users\Dell\AppData\Local\Billet Audio Works\Editor\scripts\3d-parts\Billet-Parts-Render-Skins.py`
   — or run `Run-Billet-Parts-Render.ps1` on the tower (does all 3 steps).
   Success = `BILLET RENDERS DONE` + 8 GUI textures in
   `Renders\Skins\gui\`.
4. Restart the Editor, switch all 4 skins, screenshot each — panels and
   dials must show the real 3D renders, not flat colours.

## UPDATE 2026-12-09 — Blender + ComfyUI CONFIRMED, launcher installed, ZImage added

- **Blender CONFIRMED:** `C:\Program Files\Blender Foundation\Blender 4.3` and `Blender 5.3` both installed (5.3 has datafiles / extensions / python / scripts — standard layout; the exe filename itself could not be confirmed because media_storage get_files returns `[]` for every folder).
- **ComfyUI CONFIRMED:** Comfy Desktop at `C:\Users\Dell\AppData\Local\Comfy-Desktop` (ComfyUI-Cache, ComfyUI-Installs, ComfyUI-Shared), user data at `C:\Users\Dell\Documents\ComfyUI` with a full models tree: checkpoints, diffusion_models (incl. a subfolder "on D drive"), diffusers/TripoSG, loras, vae, controlnet, clip, text_encoders, etc. Exact checkpoint FILENAMES CONFIRMED 2026-12-09 from Fast's screenshots: diffusion_models `qwen_image_2512_fp8_e4m3fn.safetensors` (Qwen) and `z_image_turbo_int8_convrot.safetensors` (ZImageTurbo); checkpoints `hunyuan_3d_v2.1.safetensors` (Hunyuan3D v2.1). Also present: acestep_v1.5_turbo, longcat-avatar-1.6, ltx-2.5-22b, pixal3d, pixal3d_multiview, trellis_2, wan2.2_s2v_14b, wan2.2_ti2v_5B, Wan2.1-12V-14B-480p, plus folder 'on D drive'. `flux-2-klein-4b.safetensors.part` is incomplete — do NOT use.
- **ZImageTurbo — YES, use it too.** Fast got really good renders out of it. ZImage vs Qwen: Qwen builds the 3D GEOMETRY (the mesh, image-to-3D), ZImage does FAST HIGH-QUALITY RENDERS (hero images, part renders, skin previews, product shots). Pipeline: Qwen builds the part, ZImage renders it beautifully. ZImage is also good standalone for 2D hero/skin renders from a prompt. Added to Billet-Parts-ComfyUI-Workflow.json as node 3 (model slot CONFIRMED 2026-12-09: `z_image_turbo_int8_convrot.safetensors` — do not run with a guessed checkpoint).
- **STARTED — one-click launcher installed on the tower.** Muse cannot launch Blender/ComfyUI directly from here — the MCP bridge is Studio-only, and script_plugin execute was removed in v3.0.0, so there is no remote OS shell. What WAS done: a one-click launcher was installed via the bridge (verified read-back, 10,012 chars) at `C:\Users\Dell\AppData\Roaming\Blackmagic Design\DaVinci Resolve\Support\Fusion\Scripts\Utility\Billet-Start-3D-Parts.py` — run it from Studio: **Workspace > Scripts > Utility > Billet-Start-3D-Parts**. One click, no restart needed. It writes the Blender parts script into the library, finds Blender generally (4.3/5.3), and launches Blender HEADLESS detached in the background, logging to `C:\Rap Tyght\AI\3D Library\Billet-Parts-Build.log`. It never touches the Studio project/timeline, and it will not start a second build if one started <2h ago. Kill it with the Billet Kill Switch if needed. First parts out: Dials / Knobs / Meters / Panels / Effects (Billet-Dial, Billet-Knob, Billet-Meter, Billet-Panel, Billet-Bolt), Look A gunmetal orange, `.blend` + `.fbx`, categorized into the library.
- **ZImage/ComfyUI batch NOT started yet** — checkpoint filenames are now CONFIRMED (2026-12-09), so the batch can be queued once ComfyUI is up on port 8188. Do not run with guessed checkpoints.
