# Claude Pack — Billet Audio Works — 2026-12-11

For Claude (CC). Fast asked Muse (Lala) to save this so he can paste it into Claude when Claude's usage is back. Plain language, no hype. Nothing here is claimed working until it was verified live — where something is unverified, it says so.

## Who this is for

- User: Fast. Company: **Billet Audio Works** (three words).
- Muse is Lala. Claude is "CC" — Fast calls Claude that, and Claude keeps running out of usage, which is why this pack exists.
- Tower: Ryzen 9 3900X, RTX 3060 12GB, 64GB RAM, Tailscale name `ryzen9tower`, address `100.101.99.116`.
- Host app is called **Studio** in anything user-facing — never "DaVinci Resolve" / "Resolve" (internal-only exceptions exist).

## GitHub repos — pushed 2026-12-11, verify before using

Fast told Muse to use his existing GitHub account instead of the org
(the Billet Audio Works org does not exist yet — search returns 0
results, and an org cannot be created via API). The push landed
2026-12-11 ~14:42 EST after the App installation was extended to "All
repositories". Four private repos under **FastRay-debug**:

- https://github.com/FastRay-debug/billet-mcp-pro
- https://github.com/FastRay-debug/billet-mcp-gateway
- https://github.com/FastRay-debug/billet-quick-editor
- https://github.com/FastRay-debug/billet-muse-claude-bridge

What Fast has on GitHub today: 1 public repo,
`The-Solution-plugin-suite`, plus these four private Billet repos.
Text snapshots only — binary assets (GitHub PDFs, skin-texture PNGs,
branding images) still need a real `git push` or web upload. Repos are
private: Fast must invite Claude's GitHub account as a collaborator
before Claude can read them.

**Update 2026-12-11 ~14:42 EST — push DONE, App coverage fixed:**
Fast extended the Meta Muse AI GitHub App installation to "All
repositories" (installation 191792965), and the push landed the same
afternoon. All four repos are live on GitHub under FastRay-debug:
`billet-mcp-pro`, `billet-mcp-gateway`, `billet-quick-editor`, and
`billet-muse-claude-bridge` — https://github.com/FastRay-debug/billet-muse-claude-bridge
holds the bridge source. Text snapshots only: binary assets (GitHub
PDFs, skin-texture PNGs, branding images) still need a real `git push`
or web upload. Repos are private — Fast must invite Claude's GitHub
account as a collaborator before Claude can read them.

## Muse–Claude Bridge — NEW, v1.1.0 in source

Fast approved building a bridge app so Muse and Claude can talk.
Built in source at `bridge/` (no EXE) and pushed to GitHub at
https://github.com/FastRay-debug/billet-muse-claude-bridge:

- `bridge.py` (stdlib only) + `test_bridge.py` (**17 passed, 0 failed**,
  VM only) + `schema.json` + `README.md` +
  `claude-handoff-bridge-app.md` (the full spec for Claude).
- Messages are JSON files in `bridge/queue/`; GitHub is the shared
  store. Smart ideas, all built: auto-sync (`notify`/`sync`), shared
  task board (`task add/list/set/claim`, one owner at a time),
  review loop (`review`, verdict pass/needs-work/blocked + pitfalls,
  logged to `reviews.jsonl`), version guard (`guarded-write`,
  SHA-256 hash-check, `.bak` backup, never overwrite newer with older),
  Fast approval gate (`approve`/`gate`, gated actions deploy/push/
  execute/build-exe/install, 7-day expiry, only Fast approves),
  smart routing (`route`: review→Claude, tower→Muse, 3D→tower,
  deploy→Fast), pit-lane (`health`: duplicates, blocked, unread
  reviews), digest (one-paste summary).
- Security: secret patterns refused in messages; no tokens in the repo.
  A real bug was found and fixed during the build: test data leaked
  into the real queue (including a fake deploy approval) because the
  test setup did not redirect all state files — fixed, queue cleaned,
  and the test setup now redirects everything. Claude is asked to
  check for the same class of bug.
- First real task on the board: "Review v1.3.11 venv repair", owner
  claude, status open (T-001).
- **Claude: please review the bridge build** (see
  `claude-handoff-bridge-app.md` for the full spec and test commands)
  and build your side if needed, or confirm the Python CLI is enough.

## Current state, in short

- **Billet MCP Pro v1.3.10 is installed on the tower.** Tray v1.0.18 is running.
- **Gateway v0.6.6 is live** on port 8001, 209 tools, verified dispatch (not just list). New tools: `ollama_*` (5 tools, local Qwen), `billet_write_file` (silent file copy, Billet folders only, SHA-256 checked, logged, never runs a shell), `billet_activity` (what background job is running).
- **Tray v1.0.18** — orange B with pulsing glowing dot while a gateway job runs, tooltip "WORKING: <what> (<elapsed>s)".
- **Billet Overlay v1.0.1** — floating 3D tachometer, draggable, topmost. Shows GPU %, CPU %, RAM %, **GPU memory (VRAM)** e.g. `GPU MEM 8.2/12.0 GB 68%` from nvidia-smi, plus the background-activity line. Never fakes numbers: no GPU → `GPU MEM -- (no GPU)`.
- **New part: Billet Tachometer** — built in Blender 5.3 on the tower. Real 3D geometry: gunmetal bezel, dark face, orange glow ring, 26 real 3D tick marks, 3D numbers 0–100, redline blocks, "BILLET" brand, centre hub + gold hex bolt. Rendered 512×512 transparent PNG, 251,233 bytes. The old Billet Dial part was a blank disc — no ticks, no numbers — which is why the first overlay looked flat and ugly.
- **Editor v1.0.25 is built** (see below), Skin 1 only, no live tower screenshot yet.
- **Port 8000 bridge is DOWN** — root cause found, fix in source, no live start verified yet (see below).
- **3D tray status window (tray v1.0.19)** — staged in source, no renders, no preview yet. Blocked: Blender is stuck (see below).

## Port map

- Studio bridge: 8000 — DOWN
- Gateway: 8001 — Running, v0.6.6
- Remote Control: 8002 — Running, v0.6.0
- ComfyUI: 8188 — Running, v0.47.0
- Blender add-on: 9877 — dead / stuck (see below)
- LUNA bridge: 8790 — Down
- OBS WebSocket: 4455 — Down (auth OFF, needs a password set in OBS first)
- Pro Tools PTSL: 31416 — Down
- Ollama: 11434, localhost only — **down right now** (`api_up: false`)
- Models already on tower at `C:\Rap Tyght\AI\.ollama\models`: `qwen3-coder:30b` (~17.3 GB), `qwen2.5-coder:14b` (~8.4 GB), `qwen2.5-coder:1.5b-base` (~0.94 GB). Do not pull another model — C: has only ~3.59 GB free.

## Port 8000 bridge — root cause found

Tray v1.0.18 shows: Status Stopped, "Start problem: Server process (…\davinci-resolve-mcp\…\python.exe) exited straight away (exit code 1)".

Exact error, read from the real log (`%LOCALAPPDATA%\davinci-resolve-mcp\logs\server-error.log`):

```
File "C:\Users\Dell\AppData\Local\davinci-resolve-mcp\src\utils\mcp_stdio.py", line 8, in <module>
    import anyio
ModuleNotFoundError: No module named 'anyio'
```

- The bridge venv is **bare**: site-packages contains only `pip` — no mcp, anyio, fastmcp, uvicorn, starlette, pydantic, httpx. `server.py` dies at import, exit code 1 every start.
- **Not** a port conflict, token problem, or Studio problem — the process never gets far enough for any of those to matter.
- Bridge worked on 2026-12-09, so the venv was populated then and got recreated/emptied by a later setup run whose pip step never completed.

### The trap that kept it broken

The installer's "already installed" gate was file-existence only: `server.py` + `venv\Scripts\python.exe` exist → skip setup completely. Once a bare venv existed, every re-install of v1.3.8 / 1.3.9 / 1.3.10 skipped the pip-install step forever. The tray's Start-Server had the same blind spot.

### Fix in source — v1.3.11, no EXE built yet

- Repair command is upstream `install.py`'s own `install_dependencies`: `pip install "mcp[cli]>=1.30,<2"` then `pip install -r requirements.txt` (`pyaaf2` + same pin). The `<2` pin is load-bearing — SDK 2.x dropped `mcp.server.fastmcp`.
- Install script (v1.3.11): new `Test-BridgeVenv` (real import probe: `import mcp.server.fastmcp, anyio`, 30s timeout), `Invoke-VenvPip`, `Repair-BridgeVenv` (throws on failure so Retry/Continue/Abort appears). Skip gate now **repairs a broken venv instead of skipping**. Post-setup verification requires the probe to pass before any "Bridge setup complete" claim. Desktop starter `.bat` self-heals the same way. Also fixed stale `$script:InstallerVersion` (said 1.3.7 while NSI shipped 1.3.10) → 1.3.11.
- Tray v1.0.19: same probe + repair in Start-Server before launching (cached per session; failed repair remembered 10 min so the watchdog never loops pip installs). When a start still dies at once, the status window now shows the last line of `server-error.log` instead of only "check the error log".
- NSI → 1.3.11 + changelog.
- Standalone repair script `Repair-Billet-Bridge-Venv.ps1` — **already copied to the tower** at `C:\Users\Dell\AppData\Local\Billet Audio Works\MCP\scripts\Repair-Billet-Bridge-Venv.ps1` (7,774 bytes). Fastest fix: double-click it, wait for "REPAIRED", then right-click tray → Start Server. Or: `C:\Users\Dell\AppData\Local\davinci-resolve-mcp\venv\Scripts\pip.exe install "mcp[cli]>=1.30,<2" "pyaaf2>=1.7.1"`.
- **No live bridge start verified yet.** After repair, still to verify: bridge answers `/health` on 8000 with the token and stays up.
- Side effect: Photoshop is now open on the tower (PID 32964) — its bridge was used to read the log, since Blender was unusable. Fast can close it.

## Billet Quick Editor v1.0.25 — built, not live-verified

- **Billet-Quick-Editor-Setup.exe v1.0.25** — 14,708,911 bytes
  - MD5 `c6f3475f47d634af9990f045b1720aca`
  - SHA-256 `0f7e9d83761a9431890bd7fc3059a514f915fbe959f471b1fb4ab6a99716024e`
  - Download (expires Dec 13, 2026): https://muse.ai/files/1482571618275268/1903036901113785/z3lpco04tj8i7mvbkog41i0b/Billet-Quick-Editor-Setup.exe
  - makensis 3.09, exit 0, zero warnings, 7z-extraction verified.
- **Skin 1 Gunmetal Orange only** (Fast's decision — Skins 2–4 later). Must run on a regular Windows machine, no Blender/tower at runtime.
- **v3 frames, not v2.** Viewing the v2 PNGs by eye found real bugs dimension checks missed: ortho framing cropped portrait frames, knob marker was inside the knob body, glow bars were chunky peach slabs, emission colour bug made #FF6B1A render tan (measured 183,128,81). Fixed: fit both dimensions, marker proud at top rim, thin glow bars emission 1.0, linear colour (1.0, 0.147, 0.010) — bars now measure (183,88,58) burnt orange, bigger brighter steel bolts, AgX → Standard. v3 verified by eye: brushed gunmetal, vivid orange strips, light steel hex bolts at all 4 corners, knob ring + marker, gauge ring + needle.
- Installer preserve trap fixed: v1.0.25 **always installs** the Skin 1 frame PNGs (overwrite). Old NSI skipped all textures if `skin1-panel.png` already existed.
- Editor source includes: texture-wins ordering (v1.0.23 fix), dark dropdown template (v1.0.24 fix), FooterFrame now applied (it was in the skin table but never applied).
- **No live tower screenshot of v1.0.25 running yet.** The Editor on Fast's screen is still v1.0.24 (flat — confirmed by his screenshot). Look is NOT claimed to match v3 until he installs v1.0.25 and a real screenshot is seen.
- Caveat: v3 renders are Blender 4.0.2 EEVEE in the VM; tower is 5.3 EEVEE_NEXT — tone mapping may differ slightly.
- Nothing pushed to GitHub.

## Billet MCP Pro v1.3.10 — installed

- **Billet-MCP-Suite-Setup.exe v1.3.10** — 2,380,581 bytes
  - MD5 `09009f5654d889686283e3de1043680c`
  - SHA-256 `2df7c0a663128d9d4a24937ec2276e9f3642b51d2e7f9fe8aa8076072b45949b`
  - Download (expires Dec 13, 2026): https://muse.ai/files/1482571618275268/1480181526782958/gw37mly0a5wwd2groaw1zzkw/Billet-MCP-Suite-Setup.exe
- Root cause it fixed: installer **did** install the overlay files — the tray v1.0.17 lookup checked next to the tray (`davinci-resolve-mcp`, wrong) and Program Files (wrong install dir) and never checked the real `%LOCALAPPDATA%\Billet Audio Works\Billet Pro\overlay\` folder, so it told Fast "not installed" when it was installed. Tray v1.0.18 checks registry InstallDir first, then the real path.
- NSI hardening in v1.3.10: SecOverlay creates the Start Menu folder before the shortcut, missing Components description added, VerifyInstall checks overlay files when ticked, RecordComponents records Overlay.

## Blender / add-on — known bugs

- **Add-on timer bug:** the Blender add-on's main-thread timer dies when `open_mainfile` runs inside a timer callback, while the socket thread survives — gateway connects but never gets a reply. Fixed in source (`billet_blender_addon.py`, `_start_server` now re-registers the timer) and pushed to the tower gateway dir. Takes effect on next Blender start only.
- **Blender currently stuck:** a `blender.exe` is running, 9877 accepts TCP but never answers. Remote clicks/keys do not reach the desktop, so it cannot be restarted from here. **Fast needs to close Blender once and reopen it** (or just close it — then the gateway can run builds headless).
- **Installer quoting bug:** `blender_fix_addon` headless enable mangles `--python-expr` — Blender tried to open a file called `...\mcp\bpy;`. Needs a fix before v1.3.11 ships, or the enable step keeps failing silently.
- **Tray v1.0.19 paren count -1:** checker artifact — same -1 in v1.0.18 which runs today — but worth a real PowerShell parse check before building.
- **Ollama is down right now** (`api_up: false`).

## 3D tray status window — staged, not rendered

- Fast asked for a 3D version of the tray status window, built out of the parts like the Editor and overlay.
- Staged in source: tray v1.0.19, build script `Billet-Tray-3D-Build.py` (17 renders, exact pixel sizes), hidden launcher. Two new parts made: `Engine/Billet-TurboRing.blend` (torus + 8 turbine blades + hub, gauge bezel) and `Effects/Billet-LED.blend` (dome + bezel, green/red/grey).
- Wiring: region renders behind controls as exact-size panels, buttons get real 3D cap renders, services dots get real 3D LED renders by live state, live tachometer next to the Status line (needle high = bridge running, low = stopped). Every piece falls back to the flat v1.0.18 look if its render is missing or wrong-sized.
- **No renders exist, no preview image exists.** Blocked on the Blender restart above. No EXE built — Fast must approve the look first, after renders + real preview exist.
- Note: any preview must have the token box redacted (dark box + "••••••••") before saving — no real token value in any file.

## Standing rules (Fast's, all chats, all the time)

- **Build the entire look OUT OF the 3D parts** — do NOT just paint / texture flat panels. Use the actual parts (Dial, Knob, Meter, Panel, Bolt, engine/turbo/wheel/gauge parts) assembled in Blender as a real 3D scene / GUI, rendered, and use that as the look. Must look like the original v3 pictures, exactly.
- **Reuse-first is NOT a solid rule** — if a part doesn't exist in the library, make a new part. Always build new parts when needed.
- **Always be creative and outside the box**, car / racing themed — engine parts, wheels, gauges, tachometers, turbo, pistons, whatever fits. Nothing generic, nothing like anybody's ever seen.
- **Approve the look first** before finalising / presenting an EXE. Building may start, but do not finalise without it. Never present software without its intended look unless that is what was discussed.
- **No EXE per bug.** Batch fixes in source first, then build + present the EXE once, when the batch is complete. Fast does want EXEs, just not one per bug.
- **Never claim something works / is the whole version until verified.** Never give "planned crap" — if a feature is planned, stub-only, or untested, say so plainly up front.
- **Pitfall audit before EVERY build.** List foreseeable failures, fix the real ones, list the rest plainly.
- **Software must never get stuck, die, or do anything weird** — it should always be able to continue, and just work. If something fails, say why plainly and keep going / offer a way forward, never hang or die silently. If something stops, Fast must be notified — never stop/hang silently.
- **Background work must run hidden** — no visible PowerShell window, no clicking/typing on Fast's screen. If it cannot run hidden, stop and say so rather than doing it visibly. (Exception: Fast explicitly authorised clicking for a Blender/bridge restart on 2026-12-10 evening — that authorisation was for that task, not a standing rule.)
- **Build generally for everybody** — never hard-code one install path, username, drive, or version. Check multiple locations, registry (both views), running processes, shortcuts, custom folders, other drives, editions, versions. Show what was checked, offer a manual pick / fallback, never silently abort or pretend success.
- **No host app needs to be open to install**, for any Billet software. Install with app closed; connection checks deferred to first launch.
- Installer: Cancel stays clickable, timeouts on long steps, Continue/Retry/Abort on failure (exit 1 only if user chooses Abort), missing items get an official download link in prompt + log + `manual-downloads.txt`, silent mode opt-in only via `/S`, Components folders expanded by default.
- No "Resolve" anywhere user-facing — host app is "Studio". Shortcut preset is "Studio" (`shortcuts-studio.json`, 58 bindings).
- Every product needs a detailed instruction manual with screenshots, plain language, one action per step, keyboard shortcuts in the manual/menu. Tooltips optional, default ON. Every GitHub repo needs a PDF telling everything the software does.
- Tilde (`~`) fullscreen a panel, Ctrl+`~` sends it to the second monitor, in all Billet software. Kill Switch kills everything and restarts cleanly (Editor shortcut Ctrl+Shift+K).
- Give agents the tower token — agents run tower work themselves. Never record or repeat token values in summaries, chat, logs, or user-facing output.
- No GitHub pushes until Fast approves the relevant build/live test. Private Billet Audio Works org repos: `billet-mcp-pro`, `billet-mcp-gateway`, `billet-quick-editor`. Nothing pushed.

## What Claude is being asked

Please give a second review of these three things, and say plainly what pitfalls you see:

1. **The v1.3.11 venv repair** — `Test-BridgeVenv` import probe + `Repair-BridgeVenv` pip install (`mcp[cli]>=1.30,<2`, then `requirements.txt` with `pyaaf2`), skip-gate now repairs instead of skipping, tray Start-Server probe + repair with 10-minute failed-repair memory. What could still go wrong? (e.g. pip offline, venv locked by a running process, Python version mismatch, SDK pin drift, tray watchdog looping, repair succeeding but bridge still dying for another reason?)
2. **The tray 3D build** — tray v1.0.19 wiring (region renders behind controls, 3D button caps, 3D LED services dots, live tachometer next to Status), 17 renders from `Billet-Tray-3D-Build.py`, new parts Billet-TurboRing and Billet-LED, fallback to flat v1.0.18 if a render is missing/wrong-sized. What pitfalls do you see in the wiring, the render sizes, the fallback, or the Blender headless build?
3. **The Editor v3 frames** — v3 frame renders (brushed gunmetal, vivid orange strips, steel hex bolts, knob ring + marker, gauge ring + needle), ortho framing fix, linear emission colour fix, AgX → Standard, installer always-overwrites the Skin 1 frame PNGs. What pitfalls do you see in the frames, the installer overwrite, or the Skin 1-only scope?

Also: anything else you foresee that should be added to the v1.3.11 / v1.0.25 build batch before it ships?

4. **The Muse–Claude Bridge v1.1.0** — see the new section above and
   `bridge/claude-handoff-bridge-app.md`. Review the build (17 tests
   pass in the VM), check for the test-isolation bug class, and say
   whether a Claude-side client is needed or the Python CLI is enough.

---
*Pack built by Muse (Lala) on 2026-12-11, from live tower checks that day. Gateway v0.6.6 live, bridge 8000 down, Editor v1.0.25 built but not live-verified, tray 3D staged but not rendered. Do not treat unverified items as done.*
