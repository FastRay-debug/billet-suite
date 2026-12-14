# Billet Audio Works Quick Editor — School Mode + Low Graphics Mode + 3D Explodable Parts

**Version:** 1.0.0 (School Mode addition, 2026-12-09)
**Status:** Built, verified on Linux only. **NOT run on Windows yet, NOT delivered — Fast's look approval comes first.**

## 1. School Mode — FREE

One switch, "School Mode" ON = simple and safe.

### What it turns on
- **Teacher dashboard** — per-class summary written to `teacher-dashboard.json` in the output folder: roster (student names from job files), assignment progress per student, who finished / who is stuck, certificates issued. No student data leaves the school machine — nothing is uploaded.
- **Classroom mode** — one installer installs a whole lab (multi-seat, no per-seat key). Same editor, School Mode pre-enabled by registry flag.
- **Assignments** — classroom assignment templates in `presets/school/` (teachers can edit the JSON):
  - **My First Edit** — 5 clips x 6s, Social mode. Pick 5 best clips, on the beat, one title.
  - **School News Clip** — 8 clips x 8s, Social mode. Intro, story, outro; captions on (must work with sound off).
  - **Science Video** — 10 clips x 8s, Cruise mode. Setup → what happened → what it means; captions required.
  - Template defaults fill in ONLY what the job/teacher did not set — a teacher's explicit clip count / mode wins.
- **Certificates** — a completion certificate per student/project: `certificate-<Student>.json` + `.txt` in the output folder. It records what was actually built (clips, mode, assignment, date). It is not a graded qualification and never claims to be one. Issued when a student name is given (`--student "Ana"` or the GUI Student box); no name, no certificate, and the log says so.
- **Safe mode (enforced in the engine, not just the GUI)** — NO posting to social, ever, in School Mode. The Post Pack becomes a draft only (`status: blocked — School Mode safe mode: no posting`). The social browser panel is locked to teacher-approved profiles/trends only (`presets/school/teacher-approved.json` — a teacher approves a profile/trend by adding it there). Random browsing needs teacher approval.
- **Simplified Brainless Mode UI** — 3 panels (Footage / Timeline / Preview), big plain-word buttons. No giant B in the middle — the centre panel is the useful one.
- **Teaching Mode ON by default in School Mode** — every step is explained in plain words as it runs (what it did, why, what to press next). Can be turned off; the default is ON.
- **Runs on regular school computers** — Low Graphics Mode auto-enables when the hardware is weak (see §2).

### Pricing
- **School Mode = FREE** for schools / teachers / students.
- **Pro = paid.** Pricing to be confirmed by Fast. **No price lives in code** — the secret menu (Pro unlock) is unlocked by the Billet license file (`BilletAudioWorks-License.txt`) next to the editor, never by a price typed in code.

### Installer
- Component: **"School Edition (Free)"** in `Billet-Quick-Editor-Setup.nsi` — installs the same editor with School Mode pre-enabled.
- Registry flag: `HKCU\Software\Billet Audio Works\Editor` → `SchoolMode` (DWORD) `= 1`. The GUI reads it on start and pre-checks School Mode.
- Lab install: `-LabInstall` switch (recorded in the log + registry `LabInstall=1`) — one installer for a whole lab, multi-seat, no per-seat key. No key is ever asked for.
- Engine flag: `--school-mode` (+ `--student`, `--assignment`, `--teaching-mode`). Job JSON fields: `school_mode`, `teaching_mode`, `student`, `assignment`.
- Post-install verify: school assignment templates must be present or install fails.

## 2. Low Graphics Mode — auto + manual

### Auto-detect (first run + install time)
The hardware check logs what was actually found — **GPU name, VRAM, RAM, CUDA** — and the decision (auto vs manual) goes into the numbered install log and the run log. Where a field cannot be read it says `unknown`, never guesses.

Detection (engine `detect_hardware()`, installer mirrors it in PowerShell):
- GPU: `nvidia-smi` first (name + VRAM + CUDA), then `lspci` (Linux) / `Win32_VideoController` (Windows).
- RAM: `psutil`, then `/proc/meminfo` (Linux) / `Win32_ComputerSystem` (Windows).
- Dedicated vs integrated: name heuristic (GeForce/Quadro/Radeon/RTX/GTX/Arc = dedicated; Intel/UHD/Iris/Vega/Microsoft Basic = integrated; anything else = `unknown`, logged as such).

### Thresholds — auto-enable when ANY of these is true
| Check | Threshold |
|---|---|
| Dedicated GPU | none detected / integrated graphics |
| RAM | under **8 GB** |
| CUDA | not available |

Manual switch wins over auto: `--low-graphics` / GUI checkbox / installer component / registry `LowGraphics=1`. The GUI pre-reads the registry flag on start.

### What changes when ON
- **UI:** flat panels — no 3D glow, no animated previews.
- **Preview resolution:** 960x540 (instead of 1920x1080).
- **Proxies:** always on.
- **Effect previews:** stills, not live.
- **Still fast** — it is the fast path for old school computers: fewer pixels to push, proxies pre-rendered, stills instead of live previews.
- **NOT default on powerful machines** (RTX 3060 etc.) — only when the hardware check says so, or the user flips the switch.

## 3. 3D Explodable Parts — REUSED, not rebuilt (Fast's call, 2026-12-09)

The editor is designed as another 3D explodable plugin in the Billet suite (transmission-diagnostics / hardware-plugin look, **Look A gunmetal orange**, approved by Fast 2026-12-09).

**Fast's rule for this build: reuse the 3D parts that already exist — do NOT rebuild more from scratch.** Every exploded part below maps to an asset that already exists. **No new image was generated in this build.** The look-v4 images (3D exploded + school mode) were made by the parent agent in a 2-image batch and are NOT regenerated here. Only make a new image if an existing part genuinely cannot do the job, and keep it to a small batch.

### The exploded diagram
The "Exploded View" diagram is the existing look-v4 render — verified by looking at it: top plate, three knobs with glowing orange rings, timeline/preview screen with an orange waveform, circuit board, base plate, gold screws, on black. It is the file the GUI "Open the exploded render" button opens:
- `editor/branding/look-v4/media-generation-billet-quick-editor-look-v4-3d-explo-0-bf356329-aa7a-4c19-ab99-bbd574277439.webp`

The School Mode look reference is the other look-v4 image (3-panel UI: Footage / Timeline with Teaching Mode + lesson steps + waveform / Preview & Teacher Dashboard with class list, assignments, certificates, safe content library):
- `editor/branding/look-v4/media-generation-billet-quick-editor-look-v4-school-m-0-9d338562-4660-4ebe-8fe7-9c8d32e8ce33.webp`

### Honest statement
The "Exploded View" is a **rendered / image-based layered diagram** in the GUI — **NOT a real-time 3D engine**, and nothing in the code, GUI, installer, or README claims it is one. The diagram and every part in it are reused existing renders/icons (see mapping).

### Exploded parts list (8 parts, 6 layers) — with the reused asset for each
| # | Part | Layer | Reused asset (already exists) |
|---|---|---|---|
| 1 | Top panel | 1 | look-v4 3D exploded render (top plate in the image) + `branding/looks/media-generation-look-a-gunmetal-orange-0-66dc8838-712b-4f8e-ac1c-4e7eb3ef49cf.webp` (Look A, approved) |
| 2 | Dial 1 — Cut | 2 | `branding/icons/media-generation-billet-icon-knob-b-0-50464163-ef8d-4505-93f6-6dcd0c946ac5.webp` (**approved final dial: 3D B in the dial**) + `branding/04-vcm-boost-controller.jpg` (boost-controller knobs as the effect-control style) |
| 3 | Dial 2 — Grade | 2 | Same approved knob-B dial + VCM boost-controller knobs |
| 4 | Dial 3 — Sound | 2 | Same approved knob-B dial + VCM boost-controller knobs |
| 5 | Timeline track | 3 | look-v4 exploded render (orange waveform screen) + `branding/03-the-scope.jpg` (Scope meters as waveform/beat meters) + `branding/icons/media-generation-billet-icon-waveform-0-f2699631-a6d8-49ca-aac2-41e3b19c3c92.webp` (waveform icon) |
| 6 | Preview screen | 4 | `editor/branding/look-v3/media-generation-billet-quick-editor-look-v3-smart-ui-0-8c2cb88a-374f-4cc1-bd68-4a9a8eea919b.jpg` (smart UI) + look-v4 school-mode render |
| 7 | Base plate | 5 | `branding/01-velocity-audio-hypercar.jpg` (hypercar / engine parts) + `branding/05-library-grid.jpg` (transmission diagnostics screens) + `editor/branding/hero.jpg` |
| 8 | Screws (4x) | 6 | `branding/icons/media-generation-billet-icon-bolt-0-bfdee139-ddab-46ce-98f5-8ce366710468.webp` (bolt icon, reused as the screw part) |

Other existing assets in the reuse pool (not needed for a specific part, kept as reference): `branding/02-the-bunker-sub-sculptor.jpg`, `branding/icons/media-generation-billet-icon-knob-0-78f58b62-0237-404e-b95c-daf4ce8d3849.webp` (plain knob), Look B (`branding/looks/media-generation-look-b-carbon-gold-0-e6a1c3c8-2e8a-46ce-b744-c750f637c75c.webp`), Look C (`branding/looks/media-generation-look-c-blueprint-cyan-0-ab41ad46-4948-4a7b-b17f-c556187ef85e.webp`), `editor/branding/hero.webp`, `billet.ico`, `welcome/header.bmp`.

### What ships in the installer
The installer ships the editor's own look images so the installed app can open them: `branding/look-v2/*.jpg`, `branding/look-v3/*.jpg`, `branding/look-v4/*.webp`, and the approved knob-B dial webp (`branding/icons/`). The suite branding JPGs (01–05) and Look A/B/C stay in the company `branding/` folder as reference — they are named in this spec and in the engine's `EXPLODED_VIEW_ASSETS`, not copied into the installer.

### Behaviour
- GUI button **"Exploded View — see the editor taken apart (3D, Look A)"** toggles a panel listing the parts by layer, each named with the asset it reuses.
- GUI button **"Open the exploded render (look-v4)"** opens the look-v4 webp in the default image viewer.
- Animation (when the rendered images land): parts separate into layers 1–6 with labels, then slide back into the working editor.
- Engine: `exploded_view_spec()` in `BilletQuickEditor-Engine.py` returns the parts list (each with its `asset` field) + `EXPLODED_VIEW_ASSETS` + the rendering note; it is recorded in every `cut-plan.json`.

## 4. KILL SWITCH — PERMANENT RULE (all Billet software, 2026-12-09)

If anything Billet gets stuck: one button / one key kills everything Billet and restarts it cleanly. This is for **all** Billet software, not just the editor.

### How to reach it (all four, always)
| Where | How |
|---|---|
| Editor GUI | Red **KILL SWITCH** button at the top, always visible |
| Editor hotkey | **Ctrl+Shift+K** |
| Start Menu | **Billet Kill Switch** shortcut (works even when the UI is frozen) |
| Tray | Billet MCP Suite tray right-click > **Kill Switch — kill all Billet + restart clean** (tray v1.0.3) |
| Direct | Run `Billet-Kill-Switch.ps1` — needs no GUI at all |

### Exact processes it kills (command-line match, never bare process names)
| Process | Match |
|---|---|
| Billet Quick Editor GUI, all copies | `powershell.exe` running `BilletQuickEditor.ps1` |
| Billet MCP Suite tray, all copies | `powershell.exe` running `Billet-MCP-Pro-Tray.ps1` |
| MCP server | `python.exe` / `pythonw.exe` running `server.py` under `davinci-resolve-mcp` |
| Editor engine runs | `python.exe` / `pythonw.exe` running `BilletQuickEditor-Engine.py` |

Matching is by exact script name in the command line — **never** by bare `powershell.exe` / `python.exe`, so unrelated PowerShell/Python windows are safe. The script waits 2s first (so a calling GUI can close gracefully), kills, waits, then **verifies** each target is actually gone and logs any survivor with its PID instead of claiming a kill that did not happen.

### NEVER killed / NEVER touched
- **Studio itself (`Resolve.exe`) — never.** The script explicitly skips it.
- **No projects, timelines, or media are touched or deleted.** It only stops Billet processes.

### Restart (default; `-NoRestart` kills only)
Starts **ONE** Billet Quick Editor (single instance — the GUI's named mutex refuses a second copy, so no duplicates pile up) and restarts the MCP tray if it was running. The MCP **server** itself is NOT auto-started: restart it from the tray (right-click > Restart Server) so a half-started server never pretends to be up.

### Log
Numbered `kill-001.log`, `kill-002`, … in `%LOCALAPPDATA%\Billet Audio Works\Editor\logs` (same folder as the install logs). Falls back to `%TEMP%\Billet-Kill-Switch-logs` if the editor folder does not exist yet.

## 5. 3D PARTS LIBRARY — PERMANENT RULE (all Billet software, 2026-12-09)

**Reuse parts from Fast's 3D library directory first. Do NOT generate / rebuild a 3D part when a library part will do.** That is permanent.

### The library (confirmed + inventoried live, 2026-12-09)
- **Path (permanent default — never guess another path): `C:\Rap Tyght\AI\3D Library`**
- Setting locations (precedence): `--parts-library` / job field > `parts-library.json` next to the engine/install dir > env `BILLET_3D_PARTS_LIBRARY` > the default above. The GUI shows the path in the 3D Parts Library box and saves it to `parts-library.json` on run; the installer writes it to registry `HKCU\Software\Billet Audio Works\Editor` → `3DPartsLibrary` and to `mode-flags.json`.
- Top-level subfolders (verified): `Agera_Cartoon_RigReady`, `Blender_Ready_Assets` (meshes, source_renders), `Characters - Umi and Kyo` (1 raw (image-to-3D), 3 plugin and game ready), `Engine parts` (1 raw (image-to-3D), 2 clean (Blender), 2 clean (sellable), 3 plugin and game ready), `Qwen_Parts_Renders`, `Skins and faceplates` (impala64, pitwall_plate_front, pitwall_plate_left, pitwall_plate_right), `Units` (1 raw, 2 clean (Blender), 3 plugin and game ready, The Pit Wall), `Worlds` (1 raw renders, 2 loops and stills (plug-in)), `ZImage_Parts_Renders`.
- **File-level inventory is NOT available from here** — the media listing returns `[]` for these folders; it only lists media files, not `.blend` / `.fbx` / `.obj` / checkpoint files. **No individual file names are claimed anywhere.** If Fast needs a file list, the tower must share a dir listing. The engine's lookup only reports files it actually finds on disk on the machine that runs it.
- Extra folders named in `scripts/3d-parts/README-3D-Parts.md` (reuse first): `Billet 3D\Plugin models`, `Billet 3D\clean`.

### Lookup order per exploded part (engine `resolve_part_asset()`)
1. The library directory, in the mapped subfolders: **Engine parts / 3 plugin and game ready** for the exploded dial/panel assembly; **Blender_Ready_Assets/meshes** for reusable meshes; **Skins and faceplates** for panel skins; **Worlds / 2 loops and stills (plug-in)** for backgrounds.
2. Bundled branding asset (hypercar, VCM, Scope, dial, bolt, waveform, look-v2/v3/v4) as the fallback.
3. On a machine without the library (e.g. Linux), the engine logs that plainly and uses the fallback — no other path is guessed.

## 6. SWITCHABLE SKINS (4, existing renders only)

Same 3-panel layout, useful centre timeline/preview, no giant B, smart visuals (AI Best Moment, beat waveform, Hook Score 87, effect previews), School Mode badge, social browser. Only the look changes — never the shortcuts or the panels.

| # | Skin | Look | Accent | Render |
|---|---|---|---|---|
| 1 | Gunmetal Orange (default) | Look A (approved) | `#FF6B1A` orange | `branding/skins/media-generation-billet-quick-editor-skin-1-gunmetal-0-dcfb3194-1828-4bd7-9c3e-bc3120256e22.webp` — brushed gunmetal, orange glow, dial knob, orange beat waveform, Hook Score 87 dial |
| 2 | Carbon Gold | Look B Carbon Gold | `#D4A017` gold | `branding/skins/media-generation-billet-quick-editor-skin-2-carbon-go-0-914a7057-f229-4983-a5a7-df473d97aafa.webp` — carbon fiber, gold engine parts, gold waveform + gold gears/knobs, "Performance Mode" |
| 3 | Blueprint Cyan | Look C Blueprint Cyan | `#2DD4E6` cyan | `branding/skins/media-generation-billet-quick-editor-skin-3-blueprint-0-c620ece2-7849-419b-95c5-650555e7dcc2.webp` — blueprint grid, cyan Scope meters (SCOPE: 12.4mV, FREQ: 44.1kHz), cyan waveform |
| 4 | Bunker Dark | Bunker / VCM | `#E8A04C` amber | `branding/skins/media-generation-billet-quick-editor-skin-4-bunker-vc-0-2f669591-fc20-4534-89d4-cfece861b847.webp` — dark riveted bunker metal, VCM boost knobs (VCM BOOST 42%), sub-sculptor meter (-18dB), BOOST/THRESHOLD knobs |

- **Switching:** GUI Skin dropdown (recolors title, Run button, centre-panel border, window background live) + "Preview this skin" button (opens the render). Choice is saved to `skin.json` and recorded in every `cut-plan.json` (`skin` field). Engine flag: `--skin "Carbon Gold"`. Unknown skin name falls back to Skin 1 and logs it.
- **PLACEHOLDERS:** the `@studiobeats` profile and the studio footage in all four mockups are **not** Fast's real profile/footage. Do not treat them as real.
- **Artifact error:** the footer keys printed on the Skin 3 render are a generated-image error. The real shortcut is hover/click + `~` fullscreen, `Ctrl+~` second monitor. The render's footer keys are **never copied into the app** — they appear nowhere in the code, GUI, or docs.

## 7. 3D PARTS SCRIPTS (tower-local, in `scripts/3d-parts/`)

Built to run on Fast's tower so his computer does the work and Muse usage stays low. Shipped by the installer; nothing here runs in chat.

- **`Billet-Parts-Blender.py`** — procedural Billet parts (dial, knob, meter, panel, bolt) in Look A gunmetal + orange glow, built from primitives so they run on any Blender. Run headless: `blender -b --python Billet-Parts-Blender.py -- <library-root>`. Exports `.blend` + `.fbx` per part, categorized into `Dials / Knobs / Meters / Panels / Effects` under the library. (Note: the bolt is categorized under Effects in that script, as written.)
- **`Billet-Parts-ComfyUI-Workflow.json`** — ComfyUI image-to-3D / render workflow. **Model slots are PLACEHOLDERS** (`QWEN_MODEL — CONFIRM`, `ZIMAGE_MODEL — CONFIRM`). Fill in Fast's confirmed checkpoint names before running. **Do NOT run it with a guessed checkpoint.** Evidence on the tower (2026-12-09, folder names only): Qwen image-to-3D (Qwen 2.1 used before — old parts marked "do not sell" must NOT be sold) and ZImageTurbo parts batches.
- **`Run-Billet-Parts.ps1`** — tower runner: finds Blender generally (registry / Program Files / custom paths / PATH), runs the Blender script headless, logs to the library. Run it on the tower, not here.
- **`README-3D-Parts.md`** — categories, library path, model evidence, and what could not be verified.
- **Could NOT be verified from here:** ComfyUI install location — `C:\ComfyUI` and `C:\Users\Dell\ComfyUI` returned no subfolders; it may be a portable install under `downloads\OneClick_ComfyUI_3D_Autopilot` or elsewhere. **Fast: please confirm where ComfyUI lives and the exact Qwen / ZImage checkpoint filenames.** Blender's tower install path was not checked in this turn — the runner checks generally.
- **New-part categories** (new parts land here, never a dump): Engine → `Engine parts\3 plugin and game ready`; Dials → `3D Library\Dials` (new); Knobs → `3D Library\Knobs` (new); Meters → `3D Library\Meters` (new); Panels → `3D Library\Panels` (new); Effects → `3D Library\Effects` (new); Characters → `Characters - Umi and Kyo` (do NOT touch without Fast); Worlds → `Worlds\2 loops and stills (plug-in)`; Skins → `Skins and faceplates`.

## Standing rules (kept — see README)
Tilde fullscreen (hover/click a panel + `~`, `Ctrl+~` second monitor) in ALL Billet software; no giant B in the middle; selectable clip count 1–50; standalone + Studio mode; GPU/CUDA + RAM-cache fast; security honest ("nothing is 100% un-reverse-engineerable", SHA256 preset manifest); general detection (multiple paths, registry both views, Free + Studio 18.5+); numbered logs; moving progress indicator; single-instance; no broken shortcuts; post-install verify; real uninstaller.

## Verification (Linux, 2026-12-09)
- Engine `py_compile` OK. School Mode dry run exit 0: 5 clips x 6s from "My First Edit", certificate written for the student, Post Pack blocked, Low Graphics AUTO-ON on the weak Linux VM (7.8 GB RAM, no GPU — correct behaviour). Low Graphics manual dry run exit 0: Goku 7 clips, `source: manual`, 540p / proxies always on / stills.
- GUI XAML parses; all 9 new controls present; PS1 brace balance 0.
- Installer script brace balance 0; school template JSONs parse.
- **NOT run on Windows yet.** The installer, GUI, registry flags, and hardware auto-detect on a real school PC still need a live Windows run + Fast's look approval.
- **Reuse check (2026-12-09):** no new 3D image was generated in this build. The look-v4 exploded + school-mode images were viewed directly and confirmed to match the mapping (exploded render: top plate, 3 glowing-ring knobs, orange-waveform screen, circuit board, base plate, gold screws; school render: 3-panel UI with Teaching Mode, lesson steps, teacher dashboard, certificates, safe content library). Every exploded part names an existing asset in `exploded_view_spec()` / §3 above.
- **Skins check (2026-12-09):** all 4 skin renders were viewed directly. Same 3-panel layout, centre timeline/preview, no giant B, Hook Score 87, School Mode badge, social browser in each. Accent colors in code match the renders (orange / gold / cyan / amber). The wrong footer keys on the Skin 3 render were NOT copied anywhere — grep confirms the wrong keys appear nowhere in code or docs.
- **Kill Switch check (Linux):** PS1 brace balance 0; process-matching logic reviewed (exact script names in command lines, `Resolve.exe` explicitly skipped, own PID excluded). NOT run on Windows yet — the kill + restart path needs a live Windows run.
- **3D parts scripts check:** `Billet-Parts-Blender.py` read (procedural dial/knob/meter/panel/bolt, Look A, `.blend` + `.fbx` categorized); ComfyUI workflow JSON parses, model slots are placeholders; runner PS1 reads generally. None of them were run here (they run on the tower).
