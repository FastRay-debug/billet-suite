# Billet Audio Works Quick Editor — Instruction Manual

**Very simple. Follow the pictures. One step at a time.**
**No jargon. If a word is new, it is explained right where you see it.**

> **How to use this manual**
> 1. Look at the picture first.
> 2. Do step 1. Then step 2. Then step 3.
> 3. Every button shows its keyboard shortcut right next to it — for example **Make My Edit — M**.
> 4. Stuck? Press **F1** or **Ctrl+H** in the editor — this manual opens inside the editor. Search it.
> 5. Tooltips are ON by default. Hover over any button and a short plain-word hint pops up. Turn them off in **Help > Tooltips ON/OFF** (or Settings). They stay off until you turn them back on.

**Print this file:** it is plain Markdown, print-ready. In the editor: **Help > Instruction Manual > Print / Export** opens this same file.

---

## Contents — with shortcuts right in the list

| Chapter | What you will do | Shortcut |
|---|---|---|
| 1. Your first edit in 5 steps | Make a finished edit, fast | **M** |
| 2. The 3 panels | Know where everything is | **~** |
| 3. One-click buttons | Fix the 13 things editors hate | **M G O S T C F A V E R N P B** |
| 4. Import footage | Bring your clips in | — |
| 5. Clean mode | A clean, professional edit | **M** |
| 6. Anime mode + character styles | Fast cuts, pops, and styles | **B** |
| 7. Grades and effects | Make it look good | **Ctrl+G**, **Ctrl+1–4** |
| 8. Exports — vertical and more | Send it to TikTok, Reels, YouTube | **V**, **E** |
| 9. Captions, song, social, post pack | Words, music, and posting | **C**, **F**, **P** |
| 10. Keyboard shortcuts — all 58 | Every key, in one place | **Ctrl+,** |
| 11. Tilde — fullscreen and 2nd monitor | Make a panel big | **~**, **Ctrl+~** |
| 12. Kill Switch | Stop everything stuck, restart clean | **Ctrl+Shift+K** |
| 13. Skins, Billet button, secret menu | Change the look, find everything | **Ctrl+E** |
| 14. School Mode + Low Graphics + Teaching | Simple, safe, and for old computers | **Ctrl+Shift+S**, **F9**, **F10** |
| 15. Install / uninstall menu | Pick what to install, pick what to remove | — |
| 16. Billet MCP Gateway + 3D parts | Blender, ComfyUI, Studio — together | — |
| 17. If something goes wrong | Fix it in 1 minute | **Ctrl+Shift+K** |

**Locked keys — the same in every preset, in all Billet software, and you cannot change them:**
**`~` fullscreen panel · `Ctrl+~` second monitor · `Ctrl+Shift+K` Kill Switch**

---

## 1. Your first edit in 5 steps

![The editor — Gunmetal Orange skin, 3 panels](../branding/skins-v3/media-generation-billet-quick-editor-skin-1-gunmetal-0-04bdc017-d3ae-42a4-815f-171f0df15076.webp)
*Picture: the editor, Skin 1 Gunmetal Orange. Left = Footage. Middle = Timeline + Preview (the useful one). Right = Preview / Social. No giant B in the middle.*

1. **Open the editor.** Double-click **Billet Quick Editor** on the Desktop.
2. **Pick your project.** Type the project name — for example `Bay 8 Studio Miami`.
3. **Pick your bin.** Type the bin name — for example `Bay8 Fx30`.
4. **Pick how many clips.** Move the slider. 1 to 50. Start with **10**.
5. **Press Build my edit — M.**
   - The editor writes a cut plan first (dry run is ON by default — nothing is touched yet).
   - Look at the plan. Happy? Untick **Dry run** and press **Build my edit — M** again.

Done. That is a whole edit. The rest of this manual is just details.

---

## 2. The 3 panels — where everything is

![The 3 panels — smart view](../branding/look-v3/media-generation-billet-quick-editor-look-v3-smart-ui-0-8c2cb88a-374f-4cc1-bd68-4a9a8eea919b.jpg)
*Picture: the 3-panel Brainless Mode view. Footage on the left, Timeline + Preview in the middle, Preview on the right.*

| Panel | What it is | What you do there |
|---|---|---|
| **Footage** (left) | Your clips. | Pick a clip. It lands on the timeline. |
| **Timeline + Preview** (middle) | **The useful one.** Your cut + what it looks like. | This is where you work. Hover here and press **~** to make it big. |
| **Preview / Social** (right) | What it looks like + browse TikTok / Instagram / YouTube. | Check the look. Browse only — never log in here. |

**Brainless Mode — Ctrl+B:** shows only these 3 panels. Nothing else. That is the point.

---

## 3. One-click buttons — fix the 13 things editors hate

![One-click buttons — look for the grid of buttons under "Build my edit"](../branding/look-v3/media-generation-billet-quick-editor-look-v3-smart-fu-0-cfbec904-d2b9-42ef-8255-b1ccbec95efc.jpg)
*Picture: the fullscreen view. The one-click buttons are the grid under the big orange Build button. Each one does one job, in one click.*

Press the button — or press the key. Same thing.

| Button | Key | What it does, in plain words |
|---|---|---|
| Make My Edit | **M** | Makes the whole edit for you. |
| Find The Good Bits | **G** | Finds the best moments, skips the boring bits. |
| Clean Up | **O** | Tidy the project. No mess. |
| Sync Audio | **S** | Lines the sound up with the picture. |
| Tighten It | **T** | Cuts the silences and dead air. |
| Captions | **C** | Adds words on screen. English + Spanish. |
| Find My Song | **F** | Finds music that fits. |
| Fix My Audio | **A** | Makes the sound clean and level. |
| Vertical | **V** | Makes it tall — 1080x1920 for TikTok / Reels / Shorts. |
| Export All | **E** | Exports every format at once. |
| Find My Media | **R** | Finds a clip that went missing. |
| New Version | **N** | Saves this as a new version. Old one stays safe. |
| Post Pack | **P** | Makes the thumbnail, caption, and post plan. |
| Beat Cut | **B** | Cuts on the beat. |

Honest note: some of these are plans in the engine — the run log says which ones, and it never claims a step worked when it did not.

---

## 4. Import footage

1. **Open Studio.** Open your project.
2. **Put your clips in a bin.** For example: `Bay8 Fx30` for Bay 8, `Royal Caribbean` for the cruise, `Blazer Bday` for the birthday.
3. **In the editor, type that bin name** in **Source bin**.
4. **Standalone (no Studio)?** Tick **Standalone** and type the folder on your computer instead.
5. **Press Build my edit — M.**

**Safe rule, always:** the editor never touches **Timeline 1**. It always makes a new timeline. Your original dump stays safe.

---

## 5. Clean mode — a clean, professional edit

1. **Mode / template:** pick **Social**.
2. **Clips:** 10. **Length:** 8 seconds each.
3. **Song:** leave blank for Bay 8 — **Three Step** by Fast Ray is the default there.
4. **Press Build my edit — M.**
5. **Grade:** it uses the Clean Social grade — soft, professional, not loud.

Clean = steady cuts, clean colour, no flash. Good for social clips you want to look professional.

---

## 6. Anime mode + character styles — fast cuts, pops, and styles

1. **Mode / template:** pick **Anime**.
2. **Clips:** pick 10 to 25. **Length:** 3 to 5 seconds each — short is the point.
3. **Press Beat Cut — B** to cut on the beat.
4. **Add a punch:** **Zoom Punch — Ctrl+1**, **Shake — Ctrl+2**, **Flash — Ctrl+3**, **Glitch — Ctrl+4**.

### Character styles — pick one, it does the look for you

| Style | Key to try next / prev | Look |
|---|---|---|
| Goku — Aura Blast | **]** next, **[** prev | Gold, fast, big flash. Built first. |
| Ichigo — Moon Fang | **]** / **[** | Black, white, deep red. |
| David Martinez — Neon Overdrive | **]** / **[** | Neon, glitch, speed lines. |
| Megumi — Ten Shadows | **]** / **[** | Purple shadows, quiet, then a hit. |
| Reggie Star — Paper Trick | **]** / **[** | Paper-cream, sepia, ink-black. Calm, then a snap. |

**Reggie Star is the Jujutsu Kaisen character** — Paper Trick, not a TikTok editor. That old format was deleted on purpose.

**On Studio 21.0.2.4:** speed ramps, transitions, fades, and keyframes do NOT work through the bridge (needs 21.1+). The editor uses fast cuts + static punch transforms instead, and tells you that. After Fast upgraded to **21.2.1.7**, those features are being re-checked — see the run log for what works now.

---

## 7. Grades and effects — make it look good

1. **Pick a grade first.** Mode / template picks the grade for you (Clean, Anime Pop, Warm Cruise, Birthday Gentle, Flash Impact).
2. **Or apply a grade by hand:** **Apply Billet grade — Ctrl+G**.
3. **Check the footage first.** The editor checks codec, bit depth, and colour before it grades.
   - Bay 8 FX30: 10-bit, 4096x2160 — grades well.
   - Blazer B day: 8-bit — gentle grades only, or it will band (stripes in smooth colour).
   - **Bit rate is never quoted** — Studio does not show it. The editor never guesses it.
   - **Do NOT double-convert colour.** If the timeline is S-Log3 but the files have no S-Log3 tag, the editor stops grading and writes `COLOR-DECISION.txt`. Ask a human on the Color page. Never apply a log-to-Rec.709 change blindly.
4. **Save a grade for your son:** grades live in the Billet Audio Works Effects folder, in the share pack. He installs the same pack, he gets the same grades.

### Effects — one key each

| Effect | Key |
|---|---|
| Zoom Punch | **Ctrl+1** |
| Shake | **Ctrl+2** |
| Flash Frame | **Ctrl+3** |
| Glitch / RGB split | **Ctrl+4** |
| Add title / text pop | **Ctrl+T** |
| Add transition | **Ctrl+Shift+T** |

---

## 8. Exports — vertical and more

1. **Vertical — V:** makes it tall, 1080x1920, for TikTok / Reels / Shorts.
2. **Export All — E:** exports every format at once — 9:16, 1:1, 4:5, 16:9; MP4 / MOV / ProRes; TikTok / Reels / Shorts / YouTube / Facebook presets.
3. **One clip at a time:** Deliver jobs are individual 5–10 second clips, not one long file.
4. **No render starts without you confirming.** Dry run first, check the plan, then run it live.

**Vertical note on old Studio:** on 21.0.2.4 the timeline resize call returns `success:false` — vertical needs manual Timeline Settings + Smart Reframe per clip. On 21.2+, re-check the run log.

---

## 9. Captions, song, social, post pack

| Job | Key | Steps |
|---|---|---|
| Captions | **C** | 1. Press **C**. 2. Pick English or Spanish. 3. Check the words on the preview. |
| Song | **F** | 1. Press **Find My Song — F**. 2. Pick a track. 3. Bay 8 always uses **Three Step** by Fast Ray — do not swap it. |
| Social browser | **Ctrl+Shift+B** | 1. Press it. 2. Pick TikTok / Instagram / YouTube. 3. Browse next to the timeline. Never log in here. The browser starts EMPTY — it only loads a site when you click one. |
| Script-error pop-up loop | **Stop Browser** | If a site (TikTok does this) keeps popping up "An error has occurred in the script on this page" and Yes / No never stops it: press **Stop Browser** (or **Close Browser**, or **Ctrl+Shift+B**). That stops the page at once and goes blank. Script errors are hidden by default — leave "Hide script errors" ticked. If the whole editor is frozen, use the red **KILL SWITCH** (Ctrl+Shift+K), or Start Menu > Billet Kill Switch. |
| Post Pack | **P** | 1. Press **P**. 2. It makes the thumbnail + caption + post plan. 3. In School Mode this is a draft only — no posting. |

---

## 10. Keyboard shortcuts — all 58, right here in the manual

**Open the live map in the editor:** **Keyboard Shortcuts… — Ctrl+,**
Search it. Click an action. Press the new key(s). Done.
A conflict is refused and it names the action already using that key.
**Reset to Defaults** puts Billet back. **Export… / Import…** sends a set to your son — he imports it.

### Locked — cannot be changed, in any preset

| Action | Key |
|---|---|
| Fullscreen hovered / clicked panel | **~** |
| Send panel to second monitor | **Ctrl+~** |
| KILL SWITCH | **Ctrl+Shift+K** |

### One-click (see Chapter 3)

**M** Make My Edit · **G** Find Good Bits · **O** Clean Up · **S** Sync Audio · **T** Tighten It · **C** Captions · **F** Find My Song · **A** Fix My Audio · **V** Vertical · **E** Export All · **R** Find My Media · **N** New Version · **P** Post Pack · **B** Beat Cut

### Editing

| Action | Key |
|---|---|
| Blade / cut at playhead | **X** |
| Split at playhead | **Ctrl+K** |
| Mark In | **I** |
| Mark Out | **Alt+O** |
| Select all / Deselect all | **Ctrl+A** / **Ctrl+Shift+A** |
| Duplicate clip | **Ctrl+D** |
| Delete clip / Ripple delete | **Delete** / **Shift+Delete** |
| Nudge clip left / right 1 frame | **,** / **.** |
| Undo / Redo | **Ctrl+Z** / **Ctrl+Y** |
| Save project | **Ctrl+S** |
| Previous / Next clip | **PageUp** / **PageDown** |

### Transport

| Action | Key |
|---|---|
| Play / Pause | **Space** |
| Play reverse / Stop / Play forward (shuttle) | **J** / **K** / **L** |
| Go to start / end | **Home** / **End** |

### Effects, colour, styles, view, modes, social

| Action | Key |
|---|---|
| Apply Billet grade | **Ctrl+G** |
| Zoom Punch / Shake / Flash / Glitch | **Ctrl+1** / **Ctrl+2** / **Ctrl+3** / **Ctrl+4** |
| Add title / text pop | **Ctrl+T** |
| Add transition | **Ctrl+Shift+T** |
| Next / Previous character style | **]** / **[** |
| Open Exploded View | **Ctrl+E** |
| Open Keyboard Shortcuts map | **Ctrl+,** |
| Toggle Brainless Mode | **Ctrl+B** |
| Zoom timeline in / out / to fit | **Ctrl++** / **Ctrl+-** / **Shift+Z** |
| Toggle School Mode | **Ctrl+Shift+S** |
| Toggle Teaching Mode | **F9** |
| Toggle Low Graphics Mode | **F10** |
| Toggle social browser panel | **Ctrl+Shift+B** |
| Open Instruction Manual | **F1** / **Ctrl+H** |

### Preset shortcut sets — pick a famous editor's keys

| Preset | What changes |
|---|---|
| **Billet** (default) | One-letter, one-click keys. |
| **Premiere Pro** | C = Blade, I/O = Mark, Ctrl+M = Export. Billet one-clicks move to Shift+letter. |
| **Studio** | B = Blade, I/O = Mark. Billet one-clicks move to Shift+letter. |
| **Final Cut Pro** | B = Blade, I/O = Mark. Billet one-clicks move to Shift+letter. |
| **After Effects** | Space = preview, I/O = Mark. Billet one-clicks move to Shift+letter. |
| **Vegas Pro** | S = Split, I/O = Mark. |
| **CapCut** | C = Blade, Ctrl+B = split. |
| **Custom** | Make your own — any rebind you save becomes Custom. |

Pick a preset in the Shortcut Map dropdown. The whole editor remaps. **Locked keys never change.**
Full file: `shortcuts/SHORTCUTS.md`. Files: `shortcuts/shortcuts-<preset>.json`.

---

## 11. Tilde — fullscreen and 2nd monitor

![Fullscreen — hover a panel, press tilde](../branding/look-v3/media-generation-billet-quick-editor-look-v3-smart-fu-0-cfbec904-d2b9-42ef-8255-b1ccbec95efc.jpg)
*Picture: a panel fullscreen. Hover the panel you want first, then press the key.*

1. **Hover your mouse over a panel.** Or click it once.
2. **Press `~` (tilde).** That panel goes fullscreen.
3. **Press `~` again.** All panels come back.
4. **Press `Ctrl+~`.** That panel goes to the second monitor. (If you only have one monitor, it tells you so — it does not crash.)

**This works in ALL Billet software.** Same keys, everywhere. You cannot rebind them.

---

## 12. Kill Switch — when something is stuck

**Red KILL SWITCH button at the top — or Ctrl+Shift+K.**

1. **Press it.** It kills every Billet process: Editor, MCP tray, MCP server, engine.
2. **It checks they are really gone.** Survivors are logged with their PID.
3. **It restarts ONE editor, clean.** No duplicates.

**It NEVER kills Studio itself. It NEVER touches projects or timelines.**

Also works when the screen is frozen: **Start Menu > Billet Kill Switch**, or tray right-click **> Kill Switch**, or run `Billet-Kill-Switch.ps1` directly.
Log: `%LOCALAPPDATA%\Billet Audio Works\Editor\logs\kill-001.log`, `kill-002.log`, …

---

## 13. Skins, Billet button, secret menu

### Skins — change the look, in one click

![Skin 2 — Carbon Gold](../branding/skins-v3/media-generation-billet-quick-editor-skin-2-carbon-go-0-ef68c6e3-c4f1-42dd-9fb0-224514c03963.webp)
*Picture: Skin 2 Carbon Gold. Same panels, same shortcuts — only the look changes.*

![Skin 3 — Blueprint Cyan, 3D](../branding/skins-v3/media-generation-billet-quick-editor-skin-3-blueprint-0-968c3e35-6c9a-4869-9ce5-1557a9cf71c8.webp)
*Picture: Skin 3 Blueprint Cyan, remade in 3D — chunky dials, raised meters, depth and shadows.*

![Skin 4 — Bunker Dark](../branding/skins-v3/media-generation-billet-quick-editor-skin-4-bunker-da-0-5772b918-5dcc-4123-8845-acaea837f225.webp)
*Picture: Skin 4 Bunker Dark. Dark, moody, minimal glow. No VCM branding — VCM was just a boost-controller example, not needed here.*

1. **Skin dropdown, top-right.** Pick one: Gunmetal Orange (default) · Carbon Gold · Blueprint Cyan · Bunker Dark.
2. **It changes at once.** Same panels, same shortcuts — only the look changes.
3. **Preview this skin** opens the picture above, full size.
4. Your choice is saved to `skin.json`.

The header says **BILLET AUDIO WORKS** — small, at the top. It does not say the skin name in a giant banner. The skin name lives in the dropdown, where it belongs.

### Billet Audio Works button — the useful menu

**The Billet Audio Works header is a BUTTON.** Click it. You get:

- Home / My Projects
- Effects Library + Power Grades
- Character Styles
- School Mode on/off
- Kill Switch
- Shortcut Map — **Ctrl+,**
- Instruction Manual — **F1**
- Teaching Mode
- Check for Updates / Support

### Secret menu — Pro

**The small `...` button.** Pro is unlocked by the Billet license file next to the editor. Pro is paid — pricing to be confirmed by Fast. School Mode stays FREE either way.

### Exploded View — Ctrl+E

![Exploded view — the editor, taken apart](../branding/look-v4/media-generation-billet-quick-editor-look-v4-3d-explo-0-bf356329-aa7a-4c19-ab99-bbd574277439.webp)
*Picture: the editor taken apart into 8 labelled parts — top panel, 3 dials, timeline, preview screen, base plate, screws. A rendered diagram, not a real-time 3D engine. Every part reuses an asset that already exists.*

1. Press **Exploded View — Ctrl+E**.
2. Read the 8 parts.
3. **Open the exploded render** opens the picture above, full size.

---

## 14. School Mode + Low Graphics + Teaching

![School Mode](../branding/look-v4/media-generation-billet-quick-editor-look-v4-school-m-0-9d338562-4660-4ebe-8fe7-9c8d32e8ce33.webp)
*Picture: School Mode — 3 panels, Teaching Mode with lesson steps in the middle, Teacher Dashboard on the right.*

### School Mode — Ctrl+Shift+S — FREE for schools

1. **Tick School Mode.** One switch = simple + safe.
2. **Teaching Mode turns ON by itself.** It explains every step in plain words.
3. **Safe mode is ON:** no posting to social. Post Pack is a draft only. The Social browser only shows teacher-approved profiles.
4. **Pick an assignment:** My First Edit · School News Clip · Science Video.
5. **Type the student name.** They get a completion certificate.

One installer covers a whole lab. No per-seat key.

### Low Graphics Mode — F10

1. **Tick Low Graphics Mode** — or it turns itself on if the computer is weak (no dedicated GPU, under 8 GB RAM, or no CUDA).
2. **What changes:** flat UI, 540p preview, proxies always on, effect previews as stills.
3. **Still fast.** Still the same edits.

### Teaching Mode — F9

1. **Press F9.** Plain-word explanations as it runs.
2. **ON by default in School Mode.**

---

## 15. Install / uninstall menu — pick what to install, pick what to remove

**Install:** the wizard shows a checklist. Tick what you want. Each part shows its size and what it does.

**You do NOT need Studio open to install.** Install with Studio closed - the Studio check is deferred to first launch, logged as `[DEFERRED]`, never a pop-up, never a failure. The editor works standalone; Studio mode is checked again when it first runs.
**Install:** the wizard shows a checklist. Tick what you want. Each part shows its size and what it does.

| Component | Size | Required? |
|---|---|---|
| Billet Quick Editor | ~1 MB | Yes |
| Effects + Power Grades | ~3.5 MB | No |
| Character Styles | ~4.4 MB | No |
| Keyboard Shortcuts | ~128 KB | No |
| Skins | ~5.3 MB | No |
| School Edition (Free) | ~32 KB | No |
| Low Graphics Mode | — | No |
| 3D Parts scripts | ~32 KB | No |
| Billet MCP Gateway (port 8001) | ~128 KB | No |
| Instruction Manual + Tooltips | ~64 KB | No |
| Desktop / Start Menu / Startup / Start Now | — | No |

**Uninstall:** Settings > Apps > Billet Audio Works Quick Editor > Uninstall — the SAME menu. Only the parts you installed are pre-ticked. Remove one part without removing everything.
It asks separately (default **No**) whether to remove the Billet presets from Studio. **It never touches Studio projects or your 3D Library.**

---

## 16. Billet MCP Gateway + 3D parts — Blender, ComfyUI, Studio, together

**Billet MCP Gateway** is the one server that lets Muse drive Studio + Blender + ComfyUI from here, over Tailscale, with one fixed token. Port **8001**. Full manual: `mcp/INSTRUCTIONS.md`.

1. **Studio** (port 8000) — timelines, grades, effects. Already working.
2. **Blender** — run scripts, build parts, render, export. Via the Blender add-on.
3. **ComfyUI** — queue prompts, list real checkpoint names, get renders back.
   - **Qwen** builds the 3D shape. **ZImageTurbo** renders it beautifully. Qwen builds, ZImage renders.
   - **Model names are placeholders until Fast confirms them.** Never run with a guessed checkpoint.

### 3D parts — your tower does the work

1. **Library first:** `C:\Rap Tyght\AI\3D Library` — reuse a part before you build a new one.
2. **Blender script:** `scripts/3d-parts/Billet-Parts-Blender.py` — dials, knobs, meters, panels, bolts. Look A, gunmetal + orange.
3. **One click in Studio:** Workspace > Scripts > Utility > **Billet-Start-3D-Parts** — starts Blender in the background.
4. **Log:** `C:\Rap Tyght\AI\3D Library\Billet-Parts-Build.log`.

---

## 17. If something goes wrong — fix it in 1 minute

| Problem | Do this |
|---|---|
| Editor frozen / stuck | **Kill Switch — Ctrl+Shift+K**, or Start Menu > Billet Kill Switch. |
| Editor already running? | Check the taskbar / tray. Only one copy runs at a time — that is on purpose. |
| Python not found | Install Python 3.10+ or run the installer again. |
| Skin render not found | Reinstall, or check `branding\skins\`. |
| Grade looks wrong | Check `COLOR-DECISION.txt` in the output folder. Do not double-convert colour. |
| Shortcut does not work | Open the Shortcut Map — **Ctrl+,** — search the action. Is it the right preset? Locked keys (`~`, `Ctrl+~`, `Ctrl+Shift+K`) never change. |
| Tooltips in the way? | **Help > Tooltips ON/OFF.** Off stays off until you turn it back on. |
| Server stopped? | Tray right-click > **Restart Server (use fixed token)**. Check the tray log: `%LOCALAPPDATA%\davinci-resolve-mcp\logs\tray-server.log`. |
| Still stuck? | Send the newest numbered log from `%LOCALAPPDATA%\Billet Audio Works\Editor\logs\`. It never contains a token. |

**Never delete Timeline 1. Never delete a project to fix an edit. Ask first.**

---

## Glossary — plain words

| Word | Means |
|---|---|
| Bin | A folder inside Studio, for clips. |
| Timeline | Your edit, in order, on tracks. |
| Grade / LUT / CDL | Colour. A LUT is a colour file. A CDL is colour numbers. A Power Grade is a saved colour in Studio. |
| Fusion | Effects inside Studio. |
| Render / Export | Make the finished video file. |
| Dry run | Write the plan only. Touch nothing yet. |
| Preset | A saved set of choices you can pick in one click. |
| Skin | Just the look. Same buttons, different colours. |
| MCP | The bridge that lets Muse drive an app on your tower. |
| Tooltip | A short hint that pops up when you hover over a button. |

---

*Manual v1.0 — 2026-12-09. Billet Audio Works Quick Editor v1.0.1. Screenshots are the real skin / look renders shipped with the editor (skins-v3, look-v3, look-v4). The `@studiobeats` profile and studio footage in the mockups are PLACEHOLDERS, not Fast's real profile/footage.*


## If Setup gets stuck or you want to stop it (v1.0.12)

- **Cancel is enabled during install.** Click Cancel on the Installing page at any time - Setup asks for confirmation, then stops the installer and logs "cancelled by you". It stops the PowerShell installer and its children, so nothing keeps running in the background. No exit-1 error, no log Notepad on a cancel.
- **Timeout:** if the installer stops responding with no finish after 30 minutes, Setup stops it and asks Retry / Cancel in a pop-up in front.
- **Fallback if Setup ever hangs anyway (old version, or Windows itself):** Ctrl+Shift+Esc (Task Manager) > find **Billet-Quick-Editor-Setup.exe** > End task, then also end the `powershell.exe` running `Install-Billet-Editor.ps1` if it is still there. Then re-run Setup.exe; it is safe to re-run.
- **Kill Switch does NOT stop Setup.exe.** Ctrl+Shift+K / Start Menu > Billet Kill Switch kills the Editor and the tray / server only - use Task Manager above for a stuck Setup.
