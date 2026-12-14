# Billet Quick Editor — Tooltips (optional)

**Yes, tooltips are optional. Default: ON.**
**Turn them off:** Help > Tooltips ON/OFF, or tick/untick the "Show tooltips" box in the editor.
**Where it is saved:** `%LOCALAPPDATA%\Billet Audio Works\Editor\editor-settings.json` — `TooltipsEnabled: true/false`.
Off stays off until you turn it back on. On stays on until you turn it off. It is remembered per user, per machine.

**What a tooltip is:** hover your mouse over a button, box, or panel for a second. A short hint pops up, in plain words. No jargon. One sentence if possible, two at most. It never blocks the button — move the mouse away and it goes.

**Rules for every tooltip in Billet software (standing rule, all products):**
1. Plain words. A beginner must understand it.
2. Say what it DOES, not what it is called.
3. Show the shortcut, if it has one — e.g. "(M)".
4. Never lie about what it does. If it is a plan / best-effort, say so.
5. Never show a token, a password, a key, or a file path with a username in it.

## Tooltip catalog — Editor

| Control | Tooltip |
|---|---|
| KILL SWITCH | Stuck? Kill all Billet and restart clean. Never touches Studio. (Ctrl+Shift+K) |
| Billet Audio Works (header button) | Open the Billet menu — projects, effects, grades, help, and more. |
| Help / Instruction Manual | Open the full instruction manual, with pictures. (F1) |
| Tooltips ON/OFF | Turn these little hints on or off. |
| Studio project | The Studio project to edit. Example: Bay 8 Studio Miami. |
| Source bin | The bin in Studio with your clips. Example: Bay8 Fx30. |
| Source folder (Standalone) | Only if you tick Standalone — the folder on this computer with your clips. |
| Mode / template | Pick the kind of edit: Social, Anime, Cruise, Birthday, or a character style. |
| How many clips? slider | How many clips to cut. 1 to 50 — you choose, not fixed at 10. |
| Clip length | How long each clip is, in seconds. |
| Song | The song for this edit. Leave blank for Bay 8 — Three Step is the default. |
| Vertical | Make it tall, 1080x1920, for TikTok / Reels / Shorts. (V) |
| Standalone | No Studio — cut plan + EDL/CSV from local files only. |
| Fast mode | Use the GPU / CUDA + fast proxies. Makes it quicker. |
| RAM-disk cache | Point the cache at a RAM disk, if you have one set up. |
| Brainless Mode | Show only 3 panels: Footage / Timeline / Preview. (Ctrl+B) |
| School Mode | Simple + safe, free for schools. No posting, Teaching Mode on. (Ctrl+Shift+S) |
| Teaching Mode | Explain every step in plain words as it runs. (F9) |
| Low Graphics Mode | Flat look, 540p preview, proxies on. For old or weak computers. (F10) |
| Student name | The student's name, for their certificate. |
| Assignment template | Pick the class job: My First Edit, School News Clip, or Science Video. |
| Skin | Change the look. Same buttons, different colours. |
| Preview this skin | Open the skin picture, full size. |
| 3D Parts Library folder | Where your 3D parts live. Reuse a part before building a new one. |
| Exploded View | See the editor taken apart into 8 parts. (Ctrl+E) |
| Secret menu (…) | Pro / secret menu. Pro unlocks with your license file. |
| Keyboard Shortcuts… | See, search, and change every shortcut. (Ctrl+,) |
| Dry run first | Write the cut plan only. Touch nothing in Studio yet. Leave this ON until you are happy. |
| Build my edit | Make the edit. (M) |
| Find The Good Bits | Find the best moments, skip the boring bits. (G) |
| Clean Up | Tidy the project. (O) |
| Sync Audio | Line the sound up with the picture. (S) |
| Tighten It | Cut the silences and dead air. (T) |
| Captions | Add words on screen. English + Spanish. (C) |
| Find My Song | Find music that fits. (F) |
| Fix My Audio | Make the sound clean and level. (A) |
| Export All | Export every format at once. (E) |
| Find My Media | Find a clip that went missing. (R) |
| New Version | Save this as a new version. The old one stays safe. (N) |
| Post Pack | Make the thumbnail, caption, and post plan. (P) |
| Beat Cut | Cut on the beat. (B) |
| TikTok / Instagram / YouTube | Browse that site next to the timeline. Browse only — never log in here. |
| Open in browser | Open the same page in your real browser. |
| Stop Browser | Stop the page in the Social browser at once and go blank. Use this if a site keeps popping up script errors. |
| Close Browser (Ctrl+Shift+B) | Close the Social browser panel. Press Show Browser (or Ctrl+Shift+B) to bring it back. |
| Show Browser | Bring the Social browser panel back after you closed it. |
| Hide script errors | Tick this (ON by default) to stop site script errors popping up. TikTok throws them in a loop without this. |
| WebView2 runtime - check / get it | Check if the Edge WebView2 Runtime is on this computer. If it is missing, it opens the official Microsoft download page for it. |
| Footage panel | Your clips. Pick one, it lands on the timeline. Hover + ~ to make it fullscreen. |
| Timeline panel | The useful middle panel — your cut + preview. Hover + ~ to make it fullscreen. |
| Preview panel | What it looks like. Hover + ~ to make it fullscreen. |

## Tooltips — other Billet software (standing rule)

Every Billet product gets the same treatment: every button / panel / control has a short plain-word tooltip, with an ON/OFF toggle, default ON, saved per user.

- **Billet MCP Gateway:** status, Start/Stop, token, port 8001, Blender, ComfyUI, Studio — each with a one-sentence tooltip; toggle in the tray / gateway settings.
- **Billet MCP Suite / Tray:** tray icon tooltip shows status + PID; right-click menu items (Start / Stop / Restart Server / Test Connection / Open Latest Log / Kill Switch) each explain what they do in one line; toggle in the status window.
- **Future Billet software:** same rule — no control ships without a tooltip, no tooltip ships without an off switch.

## How it works in code

- `scripts/BilletHelp.ps1` — `Get-Tooltip`, `Set-TooltipsEnabled`, `Get-EditorSettings` / `Save-EditorSettings`, `Get-HelpTopic`, `Search-Help`. Settings file: `%LOCALAPPDATA%\Billet Audio Works\Editor\editor-settings.json`.
- `scripts/BilletQuickEditor.ps1` — `Apply-Tooltips` sets `ToolTip` on every named control from the catalog, and `ToolTipService.IsEnabled` follows the toggle. The toggle is a checkbox in the GUI + **Help > Tooltips ON/OFF**.
- WPF note: `ToolTipService.IsEnabled` is the global switch — when it is off, no tooltip shows, even if a control has tooltip text. That is the correct off switch, not deleting the text.
