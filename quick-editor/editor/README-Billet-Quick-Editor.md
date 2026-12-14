# Billet Audio Works Quick Editor — v1.0.21 (FULL SPEC)

**Status: BUILT, pending Fast's look approval. Do NOT deliver the EXE or zip
until Fast approves the look — his rule, 2026-12-09, to save Muse usage
going back and forth. Built and verified on Linux only — NOT run on
Windows yet. Do not claim it works until Fast runs it.**
**Version note: v1.0.21 (2026-12-10) — audit fixes: undefined Write-Warn call,
Get-Job shadowing the built-in, header skin dropdown not syncing on restart,
uninstaller leaving Billet-Antivirus-Exclusions.ps1 behind, wrong product name
in the antivirus steps, stale 21.0.2.4 limits text, finish-page start checkbox
black-on-black fixed (unthemed + recoloured, same bug as Pro v1.3.6).** v1.0.20
(2026-12-10) — antivirus exclusions, new orange 3D B
icon, no-plain-look fix, gateway v0.6.2 (198 tools).** v1.0.2 added smart
dependency downloads (see below). v1.0.1 added the install / uninstall menu; School Mode, Low
Graphics Mode, the 3D Exploded View, the Kill Switch, the 3D Parts
Library default, Switchable Skins, and the 3D Parts scripts are
unchanged from v1.0.0. The Billet MCP Suite tray that carries the Kill
Switch menu item is v1.0.13 (its own installer, also with smart
dependencies now).

## NEW — Smart dependency downloads (2026-12-09, v1.0.2, Fast asked for it)

The installer is now smart enough to download whatever is needed to
make it work, on **whoever's** machine — not just Fast's tower.
Shared module `scripts/Billet-Dependencies.ps1` (same file in every
Billet installer): it detects what is already there (registry both
views, PATH, all drives, running processes, versions), **skips** what
is present and good, and downloads only what is missing from the
**official source only** — Python 3.12 (python.org), FFmpeg (winget
gyan.dev), VC++ Redist + .NET 8 Desktop Runtime (Microsoft), Blender
(winget, only if 3D Parts was ticked), ComfyUI (detect +
comfy.org/download, only if Billet MCP Gateway was ticked). One retry,
signature/size check, progress in the numbered log. Offline mode
keeps going and writes `manual-downloads.txt` with the official
links. **Never auto-downloaded:** Studio, LUNA, Pro Tools, Adobe
(account / licence) — detect-only with the manual link. Full table:
`docs/DEPENDENCIES.md`. Python changed from warn-only to
download-or-fail-visibly (the engine needs it). Dependency status is
saved to `dependencies.json` for the GUI.

## NEW — Install / uninstall menu (2026-12-09, Fast asked for it)

The wizard's Components page is a real menu now — tick what to
install, each part shows its size and description, and the
uninstaller (Settings > Apps > Billet Audio Works Quick Editor >
Uninstall) shows the SAME menu so you can remove one part without
removing everything. Only the parts you ticked are pre-ticked on
uninstall (recorded in
`HKCU\Software\Billet Audio Works\Editor\Components`; an install
from before v1.0.1 has no record, so it pre-ticks everything, as
the old uninstaller did).

| Component | Size | Required? | What it installs |
|---|---|---|---|
| Billet Quick Editor | ~1 MB | Yes | GUI + engine + Kill Switch |
| Effects + Power Grades | ~3.5 MB | No | Fusion templates, .cube LUTs, CDL (Clean / Anime / Birthday / Warm Cruise / Flash) |
| Character Styles | ~4.4 MB | No | Goku, Ichigo, David, Megumi, Reggie (LUT + CDL + Fusion each) |
| Keyboard Shortcuts | ~128 KB | No | 58 actions, 7 presets + Shortcut Map |
| Skins | ~5.3 MB | No | 4 skins + look-v2/v3/v4 renders |
| School Edition (Free) | ~32 KB | No | Assignment templates, SchoolMode=1 |
| Low Graphics Mode | — | No | Flag only (LowGraphics=1) |
| 3D Parts scripts | ~32 KB | No | Blender + ComfyUI workflow + runner |
| Billet MCP Gateway (port 8001) | ~128 KB | No | Gateway + Blender add-on + ComfyUI client |
| Desktop / Start Menu / Startup / Start Now | — | No | Shortcuts / autostart |

Unticking a part simply skips its files — the PowerShell installer
only verifies what was actually installed, so an unticked part is
never reported as a failure. Uninstall asks separately (default
No) whether to also remove the Billet presets from Studio, and
never touches Studio projects or Fast's 3D Library folder
(`C:\Rap Tyght\AI\3D Library`).

## NEW — Instruction Manual + Tooltips (2026-12-09, STANDING RULE for ALL Billet software)

Fast: "Instruction manual will have screenshots and actual pictures of the things being done. Make it very simple." + "That goes for all of our software."

- **Instruction Manual — `docs/INSTRUCTIONS.md`** (print-ready Markdown, shipped in the installer + share pack): full, detailed, searchable, step-by-step for EVERYTHING — getting started, importing footage, Make My Edit, Find Good Bits, anime mode, clean mode, grades, effects, character styles, exports (vertical etc.), shortcuts, tilde / Ctrl+tilde, Kill Switch, School Mode, Low Graphics Mode, skins dropdown, Billet button menu, Billet MCP Gateway, Blender / ComfyUI 3D parts, install/uninstall selection. **Very simple:** plain language, short steps, one action per step, big pictures first. A beginner can follow it just by looking at the pictures.
- **Screenshots / real pictures included (7):** Skin 1 Gunmetal Orange (Chapter 1), look-v3 smart UI 3-panel view (Chapter 2), look-v3 fullscreen (Chapters 3 + 11), Skin 2 Carbon Gold (Chapter 13), Skin 3 Blueprint Cyan 3D (Chapter 13), Skin 4 Bunker Dark (Chapter 13), look-v4 exploded view (Chapter 13), look-v4 School Mode (Chapter 14). All are real renders already shipped with the editor (skins-v3, look-v3, look-v4) — no fake screenshots, no new images generated for the manual. The `@studiobeats` profile / studio footage in the mockups are PLACEHOLDERS, as elsewhere.
- **Keyboard shortcuts are RIGHT IN the manual:** every action shows its key next to it (e.g. Make My Edit — **M**, Find Good Bits — **G**), plus a full Shortcuts chapter (Chapter 10) listing all 58 actions + the 7 presets (Billet, Premiere, Studio, Final Cut, After Effects, Vegas, CapCut, Custom). Open it in the editor: **Help > Instruction Manual (F1 / Ctrl+H)** — searchable topic list + full text + Print / Export (opens the same .md file).
- **Tooltips — optional, yes: ON by default, toggleable, saved.** Every button / panel / control has a short plain-word tooltip (see `docs/TOOLTIPS.md` for the full catalog — 40+ controls). Toggle: **Help > Tooltips ON/OFF** or the "Show tooltips" checkbox in the GUI. Saved to `%LOCALAPPDATA%\Billet Audio Works\Editor\editor-settings.json` (`TooltipsEnabled`). Off stays off until you turn it back on. Code: `scripts/BilletHelp.ps1` (`Get-Tooltip`, `Set-TooltipsEnabled`, `Get-HelpTopic`, `Search-Help`) + `Apply-Tooltips` in `BilletQuickEditor.ps1` (uses `ToolTipService.IsEnabled` as the global switch — text is kept, so turning it back on restores every tooltip at once).
- **Applies to ALL Billet software (standing rule):** Billet Quick Editor (this manual), **Billet MCP Gateway** (`mcp/INSTRUCTIONS.md` — gateway, Studio, Blender, ComfyUI, token, Kill Switch), **Billet MCP Suite / Tray** (`INSTRUCTIONS-Billet-MCP-Pro-Tray.md` in the home-machine files — tray menu, token, logs), and any future Billet software. Each product gets its own detailed manual, with its own shortcuts right in the menu, and tooltips optional (on/off toggle, default on).

## What it is

A professional video editor by Billet Audio Works — **both standalone
AND inside Studio**. Standalone: open it, drop footage in, it
cuts, grades, adds effects, exports — no Studio needed. Studio mode:
same editor, same effects and grades, installed into Studio (presets,
Fusion templates, LUTs) and driving Studio timelines through the MCP
bridge we already built. Send `Billet-Quick-Editor-Setup.exe` to his son — he
installs it, and the editor shows up in his Studio too.

## Everything Fast approved (2026-12-09) — all in

- **Beat detection** — cuts on the beat / snare / drop (BPM grid, ffmpeg
  when available; the engine says which method it used, it does not fake
  an onset list).
- **Best-clip picker with swap list** — high-motion / sharp moments first,
  alternates listed so any clip can be swapped.
- **One-click vertical 1080x1920 + Smart Reframe** — offered in the GUI.
  Honest note: on Studio 21.0.2.4 the timeline resize call returns
  `success:false`; vertical needs manual Timeline Settings + Smart
  Reframe per clip until the 21.1+ path is used.
- **One-click render queue (individual clips)** — Deliver jobs as
  individual 5–10s clips, not one long file. No render starts without
  Fast confirming.
- **Preset sharing as a single pack** — `Billet-Effects-Pack.zip` (built
  by the installer). Same presets, same grades for his son.
- **Auto-caption / title pops** — title-pop templates; Fusion Text+
  insertion is best-effort via MCP and is reported as such.
- **Templates** — Social / Anime / Cruise / Birthday, in the GUI.
- **Safe mode** — never touches Timeline 1. All work is in a new timeline.
- **SELECTABLE clip count — 1 to 50, default 10.** A slider in the GUI.
  It is NOT fixed at 10. Same for clip length (seconds box).
- **All 20 forum hates fixed** — see `forum-hates-research.md`. One-key
  macros: `M` Make My Edit, `G` Find The Good Bits, `O` Clean Up My
  Project, `S` Sync Audio, `T` Tighten It, `C` Add Captions, `F` Find My
  Song, `A` Fix My Audio, `V` Vertical, `E` Export All, `R` Find My
  Media, `N` New Version, `P` Post Pack, `B` Beat Cut. Plus Never Crash
  Mode (autosave every 30s, background render, quarantine bad clips),
  Never Lose It, Make It Fast (smart proxies, RAM cache, GPU).
- **AI features** — best-moment picker, beat+vocal sync, style learning
  (`user-style.json` records Fast's preferred grade/cut length and
  reuses it), auto color (log detection, skin protection), upscaling/
  cleanup plan, AI reframe, voice cleanup, music ducking, captions
  EN+ES, hook finder, thumbnail + caption writer, lyric pop. Where an
  AI step needs an external model/ffmpeg, the engine says which method
  it used and falls back gracefully — it never fakes a transcript or
  an onset list.
- **Social** — built-in social browser panel next to the timeline
  (TikTok / Instagram / YouTube, browse only, no login), trending
  sounds list, auto post + schedule plan, analytics plan.
- **Exports** — Vertical button 9:16 1080x1920, plus 1:1, 4:5, 16:9;
  MP4 / MOV / ProRes; presets TikTok / Reels / Shorts / YouTube /
  Facebook; background export queue; auto-naming
  `Project_Date_Platform_Version`.
- **Character styles (one-click)** — David Martinez / Neon Overdrive,
  Ichigo Kurosaki / Moon Fang, Goku / Aura Blast (flagship, build
  first), Megumi Fushiguro / Ten Shadows. **Reggie Star IS a character
  style (JJK Paper Trick)** — see below. Ship names are generic
  (Neon Overdrive, Moon Fang, Aura Blast, Ten Shadows, Paper Trick);
  character names are internal working titles only.
- **Speed** — GPU/CUDA + NVENC detection (logs what was actually
  found, CPU fallback stated), RAM-disk cache plan, smart proxies on
  import, multi-core, pre-render heavy effects, background queue.
- **Security (ALL Billet software)** — SHA256 preset manifest
  (tampering is detectable), license check (status only, key never
  printed). Honest: nothing is 100% un-reverse-engineerable — this
  makes it hard / not worth it.
- **UI** — Brainless Mode: 3 panels only (Footage / Timeline /
  Preview), useful centre panel, **NO giant B in the middle**.
  `~` (hover/click a panel first) = that panel fullscreen,
  `Ctrl+~` = second monitor — in ALL Billet software.

## NEW — Keyboard Shortcuts system (2026-12-09)

Fast's rule: **~ fullscreen, Ctrl+~ second monitor, Ctrl+Shift+K Kill
Switch are in the build, guaranteed, in ALL Billet software.** They are
checked FIRST in the GUI, before any preset map, and cannot be rebound —
`Set-ShortcutBinding` and the Shortcut Map window both refuse them.

- **58 actions, every major function has a shortcut:** M Make My Edit,
  G Find Good Bits, O Clean Up, S Sync Audio, T Tighten It, C Captions,
  F Find My Song, A Fix My Audio, V Vertical, E Export All, R Find My
  Media, N New Version, P Post Pack, B Beat Cut, Space Play/Pause,
  J/K/L shuttle, I/O Mark In/Out, Home/End, PageUp/PageDown prev/next
  clip, X Blade, Ctrl+K split, Ctrl+Z/Y undo/redo, Ctrl+S save,
  Ctrl+D duplicate, Ctrl+=/- timeline zoom, Shift+Z zoom to fit,
  ]/[ next/prev style, Ctrl+G grade, Ctrl+1-4 effects, Ctrl+T title,
  Ctrl+Shift+T transition, Ctrl+B Brainless, Ctrl+Shift+S School,
  F9 Teaching, F10 Low Graphics, Ctrl+E Exploded View, plus more.
  Full map: `shortcuts/SHORTCUTS.md`.
- **Shortcut Map (Ctrl+,):** see every shortcut, search it, click an
  action and press the new key(s) to rebind it, reset to defaults,
  export/import a shortcut set (`shortcuts.json` — send it to his son,
  he imports it). Conflicts are refused and name the action already
  using that key; Force unbinds the old one.
- **Preset shortcut sets (select as a preset/template):** Billet
  (default), **Premiere Pro, Studio, Final Cut Pro, After
  Effects, Vegas Pro, CapCut**, plus Custom (make your own). Picking a
  preset remaps all 58 actions to that famous editor's standard keys
  (e.g. Premiere: C = Blade, Ctrl+M = Export; Studio: B = Blade;
  Vegas: S = Split; CapCut: Ctrl+B = split) — locked keys never
  change. Files: `shortcuts/shortcuts-<preset>.json`, validated
  conflict-free on Linux. Preset mappings are those editors' standard
  defaults; rebind anything in the map if a default has changed.
- **Persists:** active set is saved to
  `%LOCALAPPDATA%\Billet Audio Works\Editor\shortcuts.json` and is
  shipped by the installer + in `Billet-Effects-Pack.zip`.

## Reggie Star — CORRECTION (Fast confirmed 2026-12-09)

Reggie Star IS the **Jujutsu Kaisen character** — Contractual Re-Creation /
Paper Trick: burn a receipt to materialise anything, paper armour,
trickster, calm then sudden ambush. **NOT the TikTok editor.** The
TikTok-editor format preset (team-pick grid / VS cards, @reggievfx1 +
@reggiewillclips) was **dropped and deleted** — `presets/formats/` is
empty on purpose. Do not use any TikTok creator's name/handle/footage
in Billet marketing.
- **Grade — Paper Trick:** slope 1.08/1.06/1.00, offset 0.02/0.01/0.00,
  power 1.00/1.00/1.02, saturation 1.15 — paper-cream / sepia / ink-black.
- **Cut pattern:** calm hold 1–2s (receipt / contract on screen,
  typewriter text pop) → burn the receipt (flash frame + object fly-in,
  Zoom punch 1.15) → 0.3s burst (shake, hard cut) → heal flash /
  verdict card.
- Files: `presets/cdl/Billet-Reggie-Star.json`,
  `presets/luts/Billet-Reggie-Star.cube`,
  `presets/fusion/Billet-Reggie-Star.setting`.
  Megumi is purple/violet per research (slope 1.02/0.98/1.16, sat 1.30),
  not dark blue-black.

## NEW — School Mode + Low Graphics Mode + 3D Explodable Parts (2026-12-09)

Full spec: `school-mode-spec.md`.

- **School Mode (FREE for schools / teachers / students)** — one switch
  ON = simple + safe: teacher dashboard (per-class progress, written to
  `teacher-dashboard.json`, nothing uploaded), classroom mode, assignments
  (templates in `presets/school/`: My First Edit, School News Clip,
  Science Video), completion certificates per student/project
  (`certificate-<Student>.json` + `.txt`), safe mode (NO posting to
  social — Post Pack is a draft only, enforced in the engine; social
  browser locked to teacher-approved profiles/trends in
  `presets/school/teacher-approved.json`), Teaching Mode ON by default
  (plain-word explanations as it runs), simplified Brainless 3-panel UI.
  Runs on regular school computers — Low Graphics auto-on if hardware
  is weak. Installer component: **"School Edition (Free)"** — same
  editor with School Mode pre-enabled (registry
  `HKCU\Software\Billet Audio Works\Editor SchoolMode=1`); one
  installer covers a whole lab (multi-seat, no per-seat key).
  **Pro is paid — pricing to be confirmed by Fast (no price in code).**
  The secret menu (GUI "..." button) unlocks Pro via the Billet
  license file next to the editor.
- **Low Graphics Mode (auto + manual)** — auto-detects weak hardware at
  first run and at install (logs GPU name, VRAM, RAM, CUDA) and
  auto-enables below threshold: no dedicated GPU, under 8 GB RAM, or
  no CUDA. Manual toggle in the GUI + installer component + registry
  `LowGraphics=1`. When ON: flat UI (no 3D glow, no animated previews),
  540p preview, proxies always on, effect previews as stills. Still
  the fast path for old school computers. NOT default on powerful
  machines (RTX 3060 etc.).
- **3D Explodable Parts** — the editor is designed as another 3D
  explodable plugin in the Billet suite (Look A gunmetal orange):
  GUI "Exploded View" button shows the editor taken apart into 8
  labelled parts (top panel, 3x dials, timeline track, preview screen,
  base plate, 4x screws) and opens the exploded render. **Honest: it
  is a rendered / image-based exploded diagram, NOT a real-time 3D
  engine** — nothing claims otherwise. **Reused, not rebuilt (Fast's
  call 2026-12-09):** the diagram is the existing look-v4 exploded
  render, the dials are the APPROVED knob-B dial, knobs reuse the VCM
  boost-controller style, meters reuse the Scope, panels reuse the
  hypercar / transmission-diagnostics art, screws reuse the bolt icon.
  No new 3D image was generated for this. Full asset mapping:
  `school-mode-spec.md` §3.

## NEW — Kill Switch (PERMANENT, all Billet software, 2026-12-09)

If anything Billet gets stuck: one button / one key kills everything
Billet and restarts it cleanly. For ALL Billet software, not just the
editor. Full spec: `school-mode-spec.md` §4.

- **Reach it:** red **KILL SWITCH** button at the top of the GUI
  (always visible) · hotkey **Ctrl+Shift+K** · Start Menu >
  **Billet Kill Switch** (works even when the UI is frozen) · Studio
  MCP tray right-click > **Kill Switch** (tray v1.0.3) · run
  `Billet-Kill-Switch.ps1` directly (needs no GUI).
- **Kills (exact script name in the process command line, never bare
  process names):** `powershell.exe` running `BilletQuickEditor.ps1`
  (editor, all copies) · `powershell.exe` running
  `Billet-MCP-Pro-Tray.ps1` (tray, all copies) · `python.exe` /
  `pythonw.exe` running `server.py` under `davinci-resolve-mcp`
  (MCP server) · `python.exe` / `pythonw.exe` running
  `BilletQuickEditor-Engine.py`. Kills are verified (survivors are logged
  with their PID, never claimed when they did not happen).
- **NEVER kills Studio itself (`Resolve.exe`) — never. NEVER
  touches projects, timelines, or media.**
- **Restart (default):** ONE Billet Quick Editor (single instance — the GUI
  mutex refuses a second copy, no duplicates) + the MCP tray if it was
  running. The MCP server is NOT auto-started — restart it from the
  tray (right-click > Restart Server) so a half-started server never
  pretends to be up.
- **Log:** numbered `kill-001.log`, `kill-002`, … in
  `%LOCALAPPDATA%\Billet Audio Works\Editor\logs`.

## NEW — 3D Parts Library (PERMANENT, 2026-12-09)

**Reuse parts from Fast's 3D library directory first. Do NOT generate /
rebuild a 3D part when a library part will do.** Permanent, for all
Billet software. Full spec: `school-mode-spec.md` §5.

- **Path (permanent default — never guess another path):
  `C:\Rap Tyght\AI\3D Library`.** Confirmed + inventoried live
  2026-12-09: `Agera_Cartoon_RigReady`, `Blender_Ready_Assets`,
  `Characters - Umi and Kyo`, `Engine parts`, `Qwen_Parts_Renders`,
  `Skins and faceplates`, `Units`, `Worlds`, `ZImage_Parts_Renders`.
- Setting precedence: `--parts-library` / job field >
  `parts-library.json` > env `BILLET_3D_PARTS_LIBRARY` > the default.
  The GUI shows the path; the installer writes it to registry
  `3DPartsLibrary` + `mode-flags.json`.
- **File-level inventory is NOT available from here** — the media
  listing only returns media files, not `.blend` / `.fbx` / `.obj` /
  checkpoint files. **No individual file names are claimed.** If a
  file list is needed, the tower must share a dir listing.
- Lookup order per part: library first (Engine parts / 3 plugin and
  game ready for the dial/panel assembly, `Blender_Ready_Assets/meshes`
  for meshes, Skins and faceplates for panel skins, Worlds loops/stills
  for backgrounds), bundled branding assets as fallback.

## NEW — Switchable Skins (2026-12-09)

Four skins, same 3-panel layout, useful centre timeline/preview, no
giant B, smart visuals (AI Best Moment, beat waveform, Hook Score 87,
effect previews), School Mode badge, social browser. Only the look
changes — never the shortcuts or the panels. Full spec:
`school-mode-spec.md` §6.

- **Skin 1 Gunmetal Orange** (Look A, default, accent `#FF6B1A`) ·
  **Skin 2 Carbon Gold** (gold `#D4A017`, carbon fiber, gold
  engine parts) · **Skin 3 Blueprint Cyan** (cyan `#2DD4E6`,
  blueprint grid, Scope meters) · **Skin 4 Bunker Dark** (amber
  `#E8A04C`, VCM boost knobs, sub-sculptor meter).
- Switch in the GUI (Skin dropdown — recolors live; "Preview this
  skin" opens the render) or `--skin "Carbon Gold"`. Saved
  to `skin.json`, recorded in every `cut-plan.json`.
- **PLACEHOLDERS:** the `@studiobeats` profile and studio footage in
  the mockups are NOT Fast's real profile/footage.
- **Artifact error:** the footer keys printed on the Skin 3 render
  are a generated-image error. The real shortcut is hover/click +
  `~` fullscreen, `Ctrl+~` second monitor. The render's footer keys
  are never copied into the app — they appear nowhere in code or docs.

## NEW — 3D Parts scripts (tower-local, 2026-12-09)

In `scripts/3d-parts/`, shipped by the installer, run on Fast's tower
so his computer does the work and Muse usage stays low. Full spec:
`school-mode-spec.md` §7.

- **`Billet-Parts-Blender.py`** — procedural parts (dial, knob, meter,
  panel, bolt), Look A gunmetal + orange glow, from primitives.
  Headless: `blender -b --python Billet-Parts-Blender.py -- <library>`.
  Exports `.blend` + `.fbx`, categorized Dials / Knobs / Meters /
  Panels / Effects.
- **`Billet-Parts-ComfyUI-Workflow.json`** — image-to-3D / render
  workflow. **Model slots are PLACEHOLDERS — confirm the Qwen /
  ZImage checkpoint names with Fast. Do NOT run with a guessed
  checkpoint.** Evidence: Qwen 2.1 used before (old parts marked "do
  not sell" must NOT be sold), ZImageTurbo parts batches.
- **`Run-Billet-Parts.ps1`** — finds Blender generally (registry /
  Program Files / custom paths / PATH), runs the Blender script,
  logs to the library.
- **ComfyUI install location NOT confirmed** (`C:\ComfyUI` and
  `C:\Users\Dell\ComfyUI` returned nothing; may be portable under
  `downloads\OneClick_ComfyUI_3D_Autopilot`). **Fast: please confirm
  where ComfyUI lives + the exact checkpoint filenames.**

## 3D look — for Fast's approval (v2)

Look A Gunmetal Orange, 3D — not flat. **New v2 drafts**
(`branding/look-v2/`, made here with image generation in one small
batch, NOT the tower — Fast said that was up to me): 3-panel
Brainless Mode UI with a useful centre timeline/preview panel (no
giant B), social browser panel on the right, small 3D dials with
glowing orange rings, and a fullscreen second-monitor view with the
`~` / `Ctrl+~` hints. The approved dial icon with the 3D B is used
for the installer, shortcuts and Add/Remove Programs
(`branding/billet.ico`).

**Fast must approve this look before the build is finalised.**
No EXE / zip is delivered until he does.
**Look v3 + v4 (2026-12-09):** `branding/look-v3/` (smart UI +
fullscreen) and `branding/look-v4/` — the 3D exploded render (top
plate, 3 glowing-ring knobs, orange-waveform screen, circuit board,
base plate, gold screws) and the School Mode render (3-panel UI:
Footage / Timeline with Teaching Mode + lesson steps / Preview &
Teacher Dashboard with class list, assignments, certificates, safe
content library). Both look-v4 images were viewed and confirmed to
match the exploded-parts mapping in `school-mode-spec.md` §3. The
installer ships look-v2, look-v3, look-v4 and the approved knob-B
dial webp so the installed editor can open them.

## Honest limits — read before you trust a timeline

Verified live 2026-12-09 on Studio 21.0.2.4 + MCP 5.14.34:

- **MCP CANNOT do on 21.0.2.4** (all fail "requires 21.1+"):
  `set_speed`, `add_transition`, `set_fades`, `get_speed`, `get_fades`,
  keyframes. So there are **no real speed ramps, transitions, fades or
  animated zooms via the bridge**. The editor approximates them with
  the cut pattern (short → shorter → hold before a drop) + static
  punch transforms (Zoom 1.0 / 1.15 / 1.30, Pan ±0.04, Rotation ±1.5°).
  Upgrade to Studio 21.1+ for the real ones.
- **Grades are applied per tool return only.** MCP has NO GetCDL
  readback, so a CDL is "applied" not "CDL-value verified". Verify
  with a gallery still / rendered frame.
- **Fusion comps are not proven to render on 21.0.x** (MCP docs: a wired
  comp rendered bit-identical to the no-comp baseline on 21.0.4).
  Never claim a Fusion effect exists from comp readback alone.
- **Bit rate is NOT exposed in Studio clip properties.** The editor
  never quotes a bitrate. It reads codec, bit depth, resolution, fps,
  colour space / gamma tags that ARE exposed.
- **Colour pipeline — DO NOT double-convert.** Fast's project has
  timeline S-Gamut3.Cine/S-Log3 with input Rec.709 Gamma 2.4 and
  output Rec.2100 HLG / ACEScc, while the FX30 files carry NO S-Log3
  tag. The engine CHECKS this first and STOPS grading, writing
  `COLOR-DECISION.txt`, asking for a human Color-page decision.
  Do not apply a log-to-Rec.709 CST blindly.
- **Footage (verified):** Bay 8 FX30 H.264 10-bit 4096x2160 23.976,
  Gamma 2.4, no log tag. Cruise H.264 10-bit, mixed fps 119.88 /
  59.94 / 23.976, Rec.709 Scene. Blazer B day H.264 8-bit 3840x2160
  — gentle grades only, or it will band.
- **Power Grades (.drx) are NOT fabricated.** The installer ships
  `.cube` LUTs, CDL JSON presets and Fusion `.setting` templates
  (the verified path). Create a real Power Grade in Studio:
  Color page > grab a still > right-click > Save as Power Grade.

## What the installer installs

- `BilletQuickEditor.ps1` — WPF GUI (single instance, named mutex
  `BilletQuickEditorApp`), `%LOCALAPPDATA%\Billet Audio Works\Editor\`
- `BilletQuickEditor-Engine.py` — MCP engine (Python 3.10+), standalone
  `--standalone` mode included (cut plan + EDL/CSV + export queue,
  no MCP)
- Presets → `%APPDATA%\Blackmagic Design\DaVinci Resolve\Support\`
  - Fusion templates → `Fusion\Templates\Edit\Billet Audio Works\`
  - LUTs → `LUT\Billet-*.cube`
  - CDL JSON → Editor presets folder (applied by the engine)
  - School templates → `presets\school\` (My First Edit, School News
    Clip, Science Video + `teacher-approved.json` for the Social lock)
  - `school-mode-spec.md` → install dir (School Mode + Low Graphics +
    Exploded View + Kill Switch + Parts Library + Skins + 3D Parts spec)
  - Kill Switch → `Billet-Kill-Switch.ps1` + Start Menu shortcut
  - Skins → `branding\skins\` (4 renders) + `skin.json` (saved choice)
  - 3D parts scripts → `scripts\3d-parts\` (Blender + ComfyUI + runner
    + README); 3D Parts Library path → registry `3DPartsLibrary` +
    `parts-library.json` (default `C:\Rap Tyght\AI\3D Library`)
- `Billet-Effects-Pack.zip` — the share pack (33 files incl. school templates)
- Desktop / Start Menu / optional Startup shortcuts (targets verified
  before creation), Add/Remove Programs entry, real uninstaller.
  Uninstall asks about removing the Studio presets (default No) and
  never touches Studio projects.

## Use

1. Open Billet Quick Editor. 2. Pick project, bin, mode (9 modes incl. the
   5 styles). 3. Set **how many clips (1–50)** and clip length.
   4. Pick a song (optional). 5. Dry run is on by default — it writes
   `cut-plan.json` first. 6. Untick dry run to build the timeline in
   Studio. 7. Confirm, then Deliver > Individual clips for the
   separate 5–10s files. Standalone: tick "Standalone (no Studio)".

## Verification (Linux only, 2026-12-09)

- `makensis` 3.09 compiled clean; Setup.exe is PE32 NSIS, 7.9 MB,
  21 install sections / 12 uninstall sections, v1.0.1 everywhere
  (engine/GUI/NSI aligned — v1.0.1 is the component-menu build;
  the old 3.8 MB v1.0.0 EXE is replaced).
- Engine `py_compile` OK; GUI XAML parses, all 9 modes listed.
- Dry runs, exit 0: Anime 25 clips, Goku 7 clips (grade from
  preset file, `style_name=Aura Blast`), Reggie 6 clips (grade from
  preset file, `style_name=Paper Trick` — JJK character, confirmed).
  Standalone dry run exit 0 (cut-plan + EDL/CSV + export queue +
  post-pack + presets manifest, 33 files SHA256 incl. school templates).
- All 10 CDL JSON parse; all 9 `.cube` LUTs are 32,772 lines (32³);
  all 9 Fusion `.setting` files non-empty; `presets/formats/` is
  empty on purpose (old Reggie format preset deleted 2026-12-09).
- **School Mode dry run exit 0 (2026-12-09):** `--school-mode --student
  "Ana" --assignment "My First Edit"` — 5 clips x 6s from the template,
  certificate written, Post Pack blocked (safe mode), Low Graphics
  AUTO-ON on the weak Linux VM (7.8 GB RAM, no GPU — correct).
  **Low Graphics manual dry run exit 0:** Goku 7 clips, source manual,
  540p / proxies always on / stills. Exploded view: 8 parts in every
  cut-plan.json, rendering honestly labelled image-based, not real-time,
  library path `C:\Rap Tyght\AI\3D Library` recorded (not present on
  Linux — fallback used, no path guessed).
  **Skin dry run exit 0:** `--skin "Carbon Gold"` — skin
  recorded in cut-plan.json (accent `#D4A017`, asset exists); unknown
  skin falls back to Gunmetal Orange and logs it.
- **Kill Switch check (Linux):** PS1 brace balance 0; matching logic
  reviewed (exact script names in command lines, `Resolve.exe`
  explicitly skipped, own PID excluded). NOT run on Windows yet —
  the kill + restart path needs a live Windows run.
- **Skins check (2026-12-09):** all 4 renders viewed directly; accent
  colors in code match the renders; the wrong footer keys on the Skin
  3 render appear nowhere in code or docs (grep).
- **Not run on Windows yet.** PS1 files could not be run through a
  real PowerShell parser here (no `pwsh` on this Linux box) — brace
  balance + XAML parse are the only checks. NSIS marquee animation
  needs Windows message pumping to visibly move.

## Files in this folder

- `Billet-Quick-Editor-Setup.exe` — the installer (NSIS 3.09, **v1.0.1**,
  7.9 MB, 21 install sections / 12 uninstall sections) — **built,
  pending look approval, NOT delivered yet**
- `Billet-Effects-Pack.zip` — the share pack (33 files, incl. school
  templates) — **built, pending look approval, NOT delivered yet**
- `school-mode-spec.md` — School Mode + Low Graphics Mode + 3D
  Explodable Parts + Kill Switch + 3D Parts Library + Skins + 3D Parts
  spec (pricing: School free, Pro pricing TBD by Fast)
- `scripts/Billet-Kill-Switch.ps1` — Kill Switch (permanent rule)
- `scripts/3d-parts/` — Blender parts script + ComfyUI workflow
  (model slots are placeholders) + tower runner + README-3D-Parts.md
- `branding/skins/` — 4 switchable skin renders (Gunmetal Orange,
  Carbon Gold, Blueprint Cyan, Bunker Dark)
- `presets/school/` — assignment templates + teacher-approved list
- `Billet-Quick-Editor-Setup.nsi` — installer source
- `scripts/` — GUI, engine, installer script, LUT generator
- `scripts/generate-character-luts.py` — LUT generator (identity grid)
- `presets/` — LUTs (.cube), CDL JSON, Fusion (.setting), formats/
- `presets/CHARACTER-STYLES.md` — per-style palette/effects/pacing
- `character-styles-research.md` — full style research + sources
- `forum-hates-research.md` — 20 forum hates + one-click fixes
- `branding/` — 3D hero, welcome/header bitmaps, billet.ico
- `branding/look-v2/` — look drafts for approval (UI + fullscreen)
- `branding/look-v3/` — smart UI + fullscreen look drafts
- `branding/look-v4/` — 3D exploded render + School Mode render
  (the exploded-view diagram and the School Mode look reference;
  both viewed and confirmed against the parts mapping)
- `README-Billet-Quick-Editor.md` — this file

## GitHub PDF — standing rule (2026-12-09, Fast)

Every Billet Audio Works software repo on GitHub always ships with a product
description PDF in the repo (root / `docs/`), plus a matching `README.md` with the
same description. The PDF tells everything the software does.
- PDF: `docs/Billet-Editor-GitHub.pdf` (5 pages, with the Gunmetal Orange skin)
- Matching GitHub README: `docs/GITHUB-README.md` (copy to the repo root as `README.md`)
- Template + rule: `files/GITHUB-PDF-TEMPLATE.md`
