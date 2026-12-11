# Billet Quick Editor — Keyboard Shortcuts Map

**v1.0.0 (2026-12-09). 58 actions. 7 preset sets. Look approval first for any new UI — no EXE/zip delivered with this doc.**

**Rename note (2026-12-09):** the preset formerly named **“Resolve”** (`shortcuts-resolve.json`, display name “DaVinci Resolve”) is now the **“Studio”** preset (`shortcuts-studio.json`, display name “Studio”). Name only — the 58 key bindings are byte-identical, no conflicts, and the GUI dropdown, the installer file list, and `Import-ShortcutPreset` (which loads `shortcuts-<name>.json` by lowercase preset name) all use “Studio” now. Old user copies named `shortcuts-resolve.json` are not auto-migrated; re-pick Studio in the map once. Standing rule: no “Resolve” anywhere user-facing in any Billet software.

## LOCKED — same in EVERY preset, in ALL Billet software, cannot be rebound

| Action | Keys |
|---|---|
| Fullscreen hovered/clicked panel | `~` (tilde) |
| Send panel to second monitor | `Ctrl+~` |
| KILL SWITCH — kill all Billet, restart clean (never touches Studio) | `Ctrl+Shift+K` |

These three are checked FIRST in the GUI, before any preset map is looked up. Rebinding them is refused by `Set-ShortcutBinding` and by the Shortcut Map window. That is Fast's permanent rule.

## How to use the map

- **See it:** Billet Quick Editor > **Keyboard Shortcuts… (Ctrl+,)** — a searchable list of every action, its keys, and its category.
- **Change it:** click an action in the map, press the new key(s), click Save. A conflict (two actions on the same key) is refused with the name of the action already using it — or tick Force to unbind the old one.
- **Reset:** Reset to Defaults restores the Billet preset.
- **Export / Import:** Export saves your `shortcuts.json`; Import loads a set someone sent you (his son can import Fast's set). The file lives at `%LOCALAPPDATA%\Billet Audio Works\Editor\shortcuts.json` and is shipped in the installer + share pack.
- **Presets:** pick a preset in the map (dropdown) and the whole editor remaps to that famous editor's shortcuts. Picking a preset never changes the three locked keys.

## Billet (default) — full map

| Action | Keys | Category |
|---|---|---|
| Apply Billet grade | `Ctrl+G` | Colour |
| Beat Cut | `B` | Editing |
| Blade / cut at playhead | `X` | Editing |
| Delete clip | `Delete` | Editing |
| Deselect all | `Ctrl+Shift+A` | Editing |
| Duplicate clip | `Ctrl+D` | Editing |
| Mark In | `I` | Editing |
| Mark Out | `Alt+O` | Editing |
| Next clip | `PageDown` | Editing |
| Nudge clip left 1 frame | `,` | Editing |
| Nudge clip right 1 frame | `.` | Editing |
| Previous clip | `PageUp` | Editing |
| Redo | `Ctrl+Y` | Editing |
| Ripple delete | `Shift+Delete` | Editing |
| Save project | `Ctrl+S` | Editing |
| Select all | `Ctrl+A` | Editing |
| Split at playhead | `Ctrl+K` | Editing |
| Undo | `Ctrl+Z` | Editing |
| Add title / text pop | `Ctrl+T` | Effects |
| Add transition | `Ctrl+Shift+T` | Effects |
| Apply Flash Frame effect | `Ctrl+3` | Effects |
| Apply Glitch / RGB effect | `Ctrl+4` | Effects |
| Apply Shake effect | `Ctrl+2` | Effects |
| Apply Zoom Punch effect | `Ctrl+1` | Effects |
| Export All formats | `E` | Export |
| Vertical 9:16 | `V` | Export |
| Toggle Low Graphics Mode | `F10` | Modes |
| Toggle School Mode | `Ctrl+Shift+S` | Modes |
| Toggle Teaching Mode | `F9` | Modes |
| Add Captions | `C` | One-click |
| Clean Up My Project | `O` | One-click |
| Find My Media | `R` | One-click |
| Find My Song | `F` | One-click |
| Find The Good Bits | `G` | One-click |
| Fix My Audio | `A` | One-click |
| Make My Edit | `M` | One-click |
| New Version | `N` | One-click |
| Sync Audio | `S` | One-click |
| Tighten It (cut silences) | `T` | One-click |
| Make My Post Pack | `P` | Social |
| Toggle social browser panel | `Ctrl+Shift+B` | Social |
| Next character style | `]` | Styles |
| Previous character style | `[` | Styles |
| KILL SWITCH — kill all Billet, restart clean | `Ctrl+Shift+K` | System (LOCKED) |
| Go to end | `End` | Transport |
| Go to start | `Home` | Transport |
| Play / Pause | `Space` | Transport |
| Play forward (shuttle) | `L` | Transport |
| Play reverse (shuttle) | `J` | Transport |
| Stop / Pause | `K` | Transport |
| Open Exploded View | `Ctrl+E` | View |
| Open Keyboard Shortcuts map | `Ctrl+,` | View |
| Toggle Brainless Mode (3 panels) | `Ctrl+B` | View |
| Zoom timeline in | `Ctrl++` | View |
| Zoom timeline out | `Ctrl+-` | View |
| Zoom timeline to fit | `Shift+Z` | View |
| Fullscreen hovered/clicked panel | `OemTilde` | View (LOCKED) |
| Send panel to second monitor | `Ctrl+OemTilde` | View (LOCKED) |

## Preset sets — what changes vs Billet

### Adobe Premiere Pro (`shortcuts-premiere.json`)

Premiere-style transport/editing: C = Blade (razor), I/O = Mark In/Out, Ctrl+M = Export. Billet one-click actions move to Shift+letter where their letter is a native Premiere key.

- Clean Up My Project: Billet `O` → Adobe Premiere Pro `Shift+O`
- Sync Audio: Billet `S` → Adobe Premiere Pro `Shift+S`
- Tighten It (cut silences): Billet `T` → Adobe Premiere Pro `Shift+T`
- Add Captions: Billet `C` → Adobe Premiere Pro `Shift+C`
- Export All formats: Billet `E` → Adobe Premiere Pro `Ctrl+M`
- Beat Cut: Billet `B` → Adobe Premiere Pro `Shift+B`
- Mark Out: Billet `Alt+O` → Adobe Premiere Pro `O`
- Blade / cut at playhead: Billet `X` → Adobe Premiere Pro `C`
- Zoom timeline in: Billet `Ctrl++` → Adobe Premiere Pro `+`
- Zoom timeline out: Billet `Ctrl+-` → Adobe Premiere Pro `-`

### Studio (`shortcuts-studio.json`)

Studio-style: B = Blade, I/O = Mark In/Out, Space = play, Ctrl+=/- = zoom. Billet one-click actions move to Shift+letter where needed.

- Clean Up My Project: Billet `O` → Studio `Shift+O`
- Sync Audio: Billet `S` → Studio `Shift+S`
- Tighten It (cut silences): Billet `T` → Studio `Shift+T`
- Add Captions: Billet `C` → Studio `Shift+C`
- Fix My Audio: Billet `A` → Studio `Shift+A`
- Beat Cut: Billet `B` → Studio `Shift+B`
- Mark Out: Billet `Alt+O` → Studio `O`
- Blade / cut at playhead: Billet `X` → Studio `B`
- Split at playhead: Billet `Ctrl+K` → Studio `Ctrl+X`

### Final Cut Pro (`shortcuts-finalcut.json`)

Final Cut-style: B = Blade, I/O = Mark In/Out, Space = play, Z = zoom tool (kept as Shift+Z here for Zoom to Fit). Billet actions move to Shift+letter where needed.

- Clean Up My Project: Billet `O` → Final Cut Pro `Shift+O`
- Sync Audio: Billet `S` → Final Cut Pro `Shift+S`
- Tighten It (cut silences): Billet `T` → Final Cut Pro `Shift+T`
- Add Captions: Billet `C` → Final Cut Pro `Shift+C`
- Beat Cut: Billet `B` → Final Cut Pro `Shift+B`
- Mark Out: Billet `Alt+O` → Final Cut Pro `O`
- Blade / cut at playhead: Billet `X` → Final Cut Pro `B`
- Split at playhead: Billet `Ctrl+K` → Final Cut Pro `Ctrl+X`

### Adobe After Effects (`shortcuts-aftereffects.json`)

After Effects-style: Space = play/preview, I/O = Mark In/Out, Ctrl+D = duplicate, U = reveal keyframes (kept for effects). Billet actions move to Shift+letter where needed.

- Clean Up My Project: Billet `O` → Adobe After Effects `Shift+O`
- Sync Audio: Billet `S` → Adobe After Effects `Shift+S`
- Tighten It (cut silences): Billet `T` → Adobe After Effects `Shift+T`
- Add Captions: Billet `C` → Adobe After Effects `Shift+C`
- Mark Out: Billet `Alt+O` → Adobe After Effects `O`
- Blade / cut at playhead: Billet `X` → Adobe After Effects `Ctrl+Shift+C`
- Split at playhead: Billet `Ctrl+K` → Adobe After Effects `Ctrl+Shift+D`

### Vegas Pro (`shortcuts-vegas.json`)

Vegas-style: S = Split, I/O = Mark In/Out, Space/Enter = play, Ctrl+Z/Y undo/redo. Billet Sync moves to Shift+S.

- Clean Up My Project: Billet `O` → Vegas Pro `Shift+O`
- Sync Audio: Billet `S` → Vegas Pro `Shift+S`
- Tighten It (cut silences): Billet `T` → Vegas Pro `Shift+T`
- Add Captions: Billet `C` → Vegas Pro `Shift+C`
- Mark Out: Billet `Alt+O` → Vegas Pro `O`
- Blade / cut at playhead: Billet `X` → Vegas Pro `S`
- Split at playhead: Billet `Ctrl+K` → Vegas Pro `Ctrl+X`

### CapCut (`shortcuts-capcut.json`)

CapCut-style: Ctrl+B = split, Space = play, I/O = mark. Billet actions move to Shift+letter where needed; one-click fixes stay one key where CapCut leaves them free.

- Clean Up My Project: Billet `O` → CapCut `Shift+O`
- Sync Audio: Billet `S` → CapCut `Shift+S`
- Tighten It (cut silences): Billet `T` → CapCut `Shift+T`
- Add Captions: Billet `C` → CapCut `Shift+C`
- Beat Cut: Billet `B` → CapCut `Shift+B`
- Mark Out: Billet `Alt+O` → CapCut `O`
- Blade / cut at playhead: Billet `X` → CapCut `C`
- Split at playhead: Billet `Ctrl+K` → CapCut `Ctrl+X`

## Notes / honest limits

- Transport / mark / blade keys (Space, I, O, J, K, L, X, etc.) are registered in the GUI and shown in the map. In the launcher GUI they set the preview/status and are logged to the run log; in Studio mode they are the keys you press in the Studio timeline. The one-click engine actions (M/G/O/S/T/C/F/A/V/E/R/N/P/B) run the engine.
- Preset mappings are the standard defaults of each famous editor, as documented in their own shortcut lists. If a famous editor changes a default, rebind it in the map — that is what Custom is for.
- `shortcuts.json` (active set) is the file to send his son, alongside `Billet-Effects-Pack.zip`.
