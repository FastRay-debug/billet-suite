# Billet Audio Works Quick Editor

> A professional video editor — standalone AND inside Studio.
> One-click, brainless, fast. • v1.0.21 • 10 December 2026 • By Billet Audio Works
>
> **GitHub PDF:** [`Billet-Editor-GitHub.pdf`](Billet-Editor-GitHub.pdf) — the full
> product description (this README says the same thing, shorter). Every Billet
> repo on GitHub always ships with that PDF, plus this README.
>
> **Private repo** (Billet Audio Works org). The built installer
> (`Billet-Quick-Editor-Setup.exe`) and the share pack (`Billet-Effects-Pack.zip`)
> are **not** in this repo — they ship as **GitHub Releases** attached to the
> version tag. Build the installer from source with
> `cd editor && makensis Billet-Quick-Editor-Setup.nsi`.

## What it is

Drop footage in, get a cut back — standalone, or inside Studio with the
same editor, effects and grades. Send the installer to a friend or family member
and the editor shows up in their Studio too.

## NEW in v1.0.26 — Clean Up built into the installer

- **Clean Up...** is now the third button on the Setup start page, plus a Start Menu shortcut
  "Clean Up Billet Quick Editor". It lists leftovers from earlier or failed installs first, then
  **Remove leftovers** or **Remove everything** (stops the Editor, runs the uninstaller, sweeps what is
  left, including Billet Fusion templates, scripts and LUTs in Studio). Only Editor files are touched.
- Stale version stamps fixed (bootstrap log, silent-install helper).
- Source only. Needs a tower build and test before release.

## NEW in v1.0.21 — Audit fixes (pitfall audit before build)

- **Undefined `Write-Warn` call fixed** — the installer called a function that
  does not exist (only `Warn`); it sat outside the main try, so it would have
  died with no `install-done.txt` and Setup.exe would poll 30 minutes.
- **`Get-Job` no longer shadows PowerShell's built-in** — renamed
  `Get-EditorJob` in the editor GUI.
- **Header skin dropdown now syncs on restart** — restoring a saved skin used
  to set only the left-panel dropdown; the header one stayed on Gunmetal
  Orange. Both now restore through one choice function.
- **Uninstaller removes `Billet-Antivirus-Exclusions.ps1`** (shipped since
  v1.0.20, never removed) and `editor-settings.json`.
- **Antivirus steps name the right product** — they used to say "Billet MCP Suite
  Remote Control / Billet-MCP-Suite-Setup.exe" in the Editor's own windows.
- **Finish-page start checkbox is readable** — it is a BUTTON-class control,
  so Windows visual styles drew its text black on the dark page (same bug as
  Pro v1.3.6). It is now unthemed and recoloured light-on-dark, and the finish
  page finally hooks the dark-page show function.
- **Stale 21.0.2.4 limits text** in the editor footer now says what is verified
  live on Studio 21.2.1.7.

## NEW in v1.0.20 — Antivirus exclusions + new icon + no plain look

- **Antivirus exclusions** — the installer now tries to add both Billet folders
  as Windows Defender exclusions automatically (admin + Defender on, best
  effort, logged, never fails the install) and logs the plain manual steps when
  it could not. `Billet-Antivirus-Exclusions.ps1` ships with the install and
  shows both folder paths with Open folder + Copy path buttons.
- **New orange 3D B icon** — Fast's new thumbnail (chrome 3D B, glowing orange
  ring / inner glow on dark gunmetal) is now the Editor icon
  (`branding/billet-quick-editor-b.ico`): installer icon, uninstall icon, Desktop /
  Start Menu / Startup shortcuts, and the editor window itself. The approved
  knob-B dial is kept and still ships; the Kill Switch shortcut keeps it.
- **No plain look** — the wizard pages were black-on-near-black (MUI text colour
  was never set) and the License / Components / Directory pages were default
  grey. Fixed: light text everywhere, dark inner pages, dark components treeview
  with an orange line colour. The step-failure pop-up and the Antivirus
  Exclusions window are dark Billet dialogs too.
- **DisplayVersion fixed** — the registry version was stale ("1.0.18"); it now
  reads "1.0.20".
- **The gateway is now Billet MCP Gateway v0.6.2, 198 tools** — Studio, Blender, ComfyUI,
  LUNA, Pro Tools, Ableton, FL Studio, Premiere Pro, After Effects, Photoshop,
  OBS, Spotify and FFmpeg through one endpoint (port 8001).

## What it does

- **One-click editing:** Make My Edit (M), Find The Good Bits (G), Clean Up (O),
  Sync Audio (S), Tighten It (T), Add Captions (C), Find My Song (F), Fix My Audio (A),
  Vertical (V), Export All (E), Find My Media (R), New Version (N), Post Pack (P),
  Beat Cut (B). Beat detection, best-clip picker with swap list, Never Crash Mode
  (autosave every 30s), Never Lose It (auto backup).
- **AI:** best-moment picking, beat + vocal sync, style learning, auto colour
  (log detection, skin protection), upscaling / cleanup, AI reframe, voice cleanup,
  music ducking, captions EN + ES, hook finder, thumbnail + caption writer,
  lyric pop / sync, auto music-video mode, face / eye tracking, auto B-roll,
  auto post pack, Billet vocal chain, one-click master.
- **Anime mode + clean mode:** fast cuts, zoom punches, flash / impact frames,
  glitch / RGB split, shake, chromatic aberration, speed lines, text pops — plus a
  clean professional mode.
- **Character styles (one-click):** Goku / Aura Blast, Ichigo / Moon Fang,
  David Martinez / Neon Overdrive, Megumi / Ten Shadows, Reggie Star / Paper Trick.
- **Colour + effects:** Power Grades / colour grades library, effects library in a
  Billet Audio Works Effects folder — 10 CDL presets, 9 .cube LUTs, 9 Fusion templates.
  Footage is checked first (codec, bit depth, colour space, log gamma). No blind
  log-to-Rec.709 conversion.
- **Social:** built-in social browser panel (TikTok / Instagram / YouTube, browse only),
  trending sounds, auto post + schedule, analytics.
- **Exports:** Vertical 9:16 1080×1920, plus 1:1, 4:5, 16:9. MP4 / MOV / ProRes.
  TikTok / Reels / Shorts / YouTube / Facebook presets, background queue,
  one-click render of individual clips.

## Keyboard shortcuts — 58 actions

Full map: Help > Keyboard Shortcuts… (Ctrl+,). Rebind any key, reset, export / import.
**Locked in ALL Billet software:** `~` fullscreen panel, `Ctrl+~` second monitor,
`Ctrl+Shift+K` Kill Switch.
**Preset sets:** Billet, Premiere Pro, Studio, Final Cut Pro, After Effects,
Vegas Pro, CapCut, plus Custom. (The Studio preset was renamed from its old name
on 2026-12-09 — same 58 bindings, name only. See `shortcuts/SHORTCUTS.md`.)

## Instruction manual + tooltips

Help > Instruction Manual — very detailed, searchable, with the keyboard shortcut
for each action shown right in the menu. Tooltips on every button, optional
(on / off, default on). Standing rule for ALL Billet software.

## Skins

Four switchable skins in a dropdown: Gunmetal Orange (default), Carbon Gold,
Blueprint Cyan (3D), Bunker Dark.

## School Mode (free) + Low Graphics Mode

School Mode: one switch, simple + safe — teacher dashboard, assignments,
certificates, Teaching Mode on by default, no posting to social. One installer
covers a whole lab. Low Graphics Mode: auto-detects weak hardware, flat UI,
540p preview, proxies always on.

## Kill Switch

Red KILL SWITCH button, Ctrl+Shift+K, Start Menu, or tray menu. Kills every Billet
process and restarts clean. Never kills Studio, never touches projects.

## Install / uninstall

Installer wizard has a Components menu — tick what to install (Editor, Effects +
Power Grades, Character Styles, Shortcuts, Skins, School Edition, Low Graphics Mode,
3D Parts scripts, Billet MCP Gateway). The uninstaller shows the same menu. Never touches Studio projects
or the 3D Library. A failed step stops and asks Retry / Continue / Abort, with the
official download link in the prompt, the log and `manual-downloads.txt`.

## Smart dependency downloads (v1.0.2, still current)

The installer downloads whatever is needed to make it work, on **whoever's**
machine — not just Fast's tower. It detects what is already there (registry both
views, PATH, all drives, running processes, versions), **skips** what is present
and good, and downloads only what is missing from the **official source only** —
Python 3.12 (python.org), FFmpeg (winget / gyan.dev), VC++ Redist + .NET 8 Desktop
Runtime (Microsoft), Blender (winget, only if 3D Parts was ticked), ComfyUI
(detect + comfy.org/download, only if Billet MCP Gateway was ticked). One retry,
signature / size check, progress in the numbered log. Offline mode keeps going
and writes `manual-downloads.txt` with the official links. **Never
auto-downloaded:** Studio, LUNA, Pro Tools, Adobe (account / licence) — detect-only
with the manual link. Full table: `docs/DEPENDENCIES.md`.

## Honest limits

Built and verified on Linux only (2026-12-09) — **not run on Windows yet**.
On Studio 21.2.1.7 (verified live 2026-12-09) speed ramps, fades, Cross Dissolve
transitions, Fusion comps, CDL grade and static transforms work. Inspector /
Edit-page keyframes for animated zoom remain unavailable — animated zoom must
use the Fusion path. Grades are applied per tool return only (no CDL readback).
Fusion comps are not proven to render on 21.0.x. The editor never quotes a bitrate.

## Version

v1.0.21 (2026-12-10) — audit fixes (undefined Write-Warn, Get-Job shadowing,
header skin sync on restart, uninstaller leftovers, wrong product name in the
antivirus steps, finish-page checkbox black-on-black, stale 21.0.2.4 limits
text). v1.0.20 (2026-12-10) — antivirus exclusions, new orange 3D B icon, no-plain-look
fix, gateway v0.6.2 (198 tools). Installer `Billet-Quick-Editor-Setup.exe` (NSIS).
Share pack `Billet-Effects-Pack.zip` (38 files). Status: built, pending look approval.
