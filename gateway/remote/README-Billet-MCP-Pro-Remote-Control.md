# Billet MCP Suite Remote Control

Click on the tower + see the tower screen live, so Muse can test
installers and software on Fast's Windows machine instead of only
parse-checking them on Linux.

## Names — do not mix them up

| Product | What it is | Port |
|---|---|---|
| **Billet MCP Suite** | Studio bridge + tray. Muse works in Studio through it. | 8000 |
| **Billet MCP Gateway** | Gateway (port 8001) + all 13 app bridges. | 8001 |
| **Billet MCP Suite Remote Control** | THIS. Click agent + live screen, on the tower. | 8002 |

Remote Control is part of **Billet MCP Suite**, not the Billet MCP Gateway. It reuses
the Billet MCP Gateway fixed token. It never touches the Billet MCP Suite (Studio bridge) token.

## Combined or standalone (v1.3.1)

**Combined (default):** install Billet MCP Gateway + Remote Control together. Remote Control shares
the Billet MCP Gateway fixed token, and the gateway `remote_*` tools work.
**Standalone:** install ONLY Remote Control (its own component group in Billet-MCP-Suite-Setup.exe).
No Billet MCP Gateway needed. It generates its own fixed token once (same file, same secure
method, user-only, never logged), works direct on port 8002 via Tailscale + that token, and
other people can use it the same way: install just Remote Control, turn it on, share the token
(tray: Copy Remote Control Token) with their own Muse / assistant. No gateway on 8001 is needed
to click or stream the screen.

## What Muse can do with it (when it is ON)

- See the screen: `GET /screen.jpg` (one JPEG still) or
  `GET /screen.mjpeg?fps=2` (multipart MJPEG stream, 1-5 fps).
  **Near-live stills, not true video.** Say so plainly.
- Click at x,y: `POST /api/click {"x": 123, "y": 456}`
- Click a button by name: `POST /api/click_button {"window": "Billet MCP Suite Setup", "name": "Retry"}`
- Press a key: `POST /api/key {"key": "ENTER", "modifiers": ["CTRL"]}`
- Type text: `POST /api/type {"text": "..."}`
- Check it: `POST /api/status`

After every action Muse fetches `/screen.jpg` again to see the result.
Muse never clicks without a command, and never clicks on its own.

Scope to start with: installer windows (Billet MCP Suite Setup, Billet
Editor Setup, Billet MCP Gateway) and Studio. Click-by-button only
searches those windows. Click-by-x,y only clicks where Muse just saw
a screenshot of one of those windows.

## What Muse CANNOT do with it

- See the screen live as true video. It is 1-5 stills a second.
- Click when Remote Control is off. It only runs when Fast turns it on.
- Click without the token, from anywhere that is not Tailscale.
- Type a password and have it logged: typed text is never logged,
  only its length. Tokens are never logged.
- Turn itself ON remotely from nothing. Chicken-and-egg, stated
  plainly: Muse turns it OFF any time (see below), and turns it ON
  through the gateway (`remote_start`) while the gateway is up. If
  Remote Control AND the gateway are both down, Muse cannot turn it
  on from nothing — Fast must turn it on locally.
- Do anything faster than 10 actions in 10 seconds (rate limit: 429).

## Turn it ON / OFF — both Fast and Muse, default OFF

**Fast (local):**
- ON: tray > right-click > **Billet MCP Suite Remote Control - Start**,
  or Start Menu > Billet Audio Works > Billet MCP Suite Remote Control,
  or run `mcp\remote\Start-Billet-MCP-Remote.ps1`
- OFF: tray > **Billet MCP Suite Remote Control - Stop**, or
  `mcp\remote\Stop-Billet-MCP-Remote.ps1`, or Billet Kill Switch
  (`Ctrl+Shift+K`) — kills Remote Control too, instantly

**Muse (remote, over Tailscale, token required):**
- OFF any time it is running: gateway tool `remote_stop`
  (`POST /api/shutdown`). Always works while Remote Control is up.
- ON: gateway tool `remote_start` — works only while the Billet MCP
  Pro gateway (port 8001) is up. Chicken-and-egg: if Remote Control
  AND the gateway are both down, Muse cannot turn it on from
  nothing — Fast must turn it on locally.

Status: the tray status window shows **Remote Control (8002): ON/OFF
— last change by Fast/Muse at <time> via <tray / gateway / remote-api
/ kill-switch>**, from
`%LOCALAPPDATA%\Billet Audio Works\MCP\logs\remote-state.json`.
Every on/off change is also written to `remote-audit.log`.

Rule: turn it on when you want Muse testing, turn it off when you
don't. It is off by default after install — installing it does NOT
start it.

## First run

1. Install Billet MCP Suite v1.2.9+ and tick Billet MCP Suite Remote Control.
2. Start the Billet MCP Gateway once (`mcp\Start-Billet-MCP.ps1`).
   It generates the fixed token once. Remote Control reuses that
   token — it never generates its own.
3. Start Remote Control (see ON above).
4. Check it: open `http://127.0.0.1:8002/health` on the tower.
   It should say `BilletMCPProRemote`.
5. Send the Billet MCP Gateway token to Muse once (the tray shows it).
   Muse connects over Tailscale to port 8002 with that token.

No host app needs to be open to start Remote Control. Studio is
never touched by starting or stopping it.

## Safety

- Tailscale only: only `100.64.0.0/10` (Tailscale) and localhost
  are allowed. Any other IP gets 403 and is logged.
- Bearer token on every request except `/health` (which returns
  only the server name and version).
- Every command is written to
  `%LOCALAPPDATA%\Billet Audio Works\MCP\logs\remote-audit.log`
  (time, client IP, action, x/y or button name or key — never typed
  text, never tokens). Read it any time to see exactly what Muse did.
- The click / screenshot work runs through PowerShell helpers
  (`billet_remote_screenshot.ps1`, `billet_remote_click.ps1`) using
  .NET `Graphics.CopyFromScreen`, UIAutomation, and `SendKeys`.
  On a non-Windows machine they return an honest 503, never a fake
  screenshot or a fake click.

## Screenshot blocked by antivirus (v0.6.2)

Windows Defender / AMSI may block `billet_remote_screenshot.ps1` —
a network service taking screenshots is what remote-access tools do,
so the BEHAVIOUR trips it even though the helper is plain .NET screen
capture (no downloads, no encoded commands, no obfuscation, no inline
C#). Do NOT "fix" it by adding obfuscation or encoded commands — that
would make it look MORE malicious, not less. (This happened for real
on 2026-12-10: the screenshot came back 503 until Fast added the
exclusions below, then it worked.)

Automatic (v1.3.5): the installer, the tray, and the Remote launcher
all TRY to add both folders as Defender exclusions automatically
(`Add-MpPreference -ExclusionPath`, needs admin + Defender on, best
effort, logged, never fails the install). If it could not run, do it
by hand — and you do not have to type the paths:

- Right-click the Billet tray icon > **Antivirus exclusions...** (or
  Start Menu > Billet Audio Works > Billet MCP Suite > **Antivirus
  Exclusions - Open Folders**, or run `Billet-Antivirus-Exclusions.ps1`).
  The window shows both folder paths with **Open folder** and
  **Copy path** buttons per folder, and an **Add exclusions
  automatically** button. Copy the path and paste it straight into
  the exclusion dialog.
- Or by hand: Windows Security > Virus and threat protection >
  Manage settings > Exclusions > Add an exclusion > Folder, and add
  BOTH folders: `%LOCALAPPDATA%\davinci-resolve-mcp` and
  `%LOCALAPPDATA%\Billet Audio Works`. Or restore a quarantined file
  from Protection history > Quarantine. Then restart Remote Control
  from the tray.

When it happens, Remote Control says so plainly instead of failing
silently: `/screen.jpg` / `/screen.mjpeg` return 503
"SCREENSHOT BLOCKED BY ANTIVIRUS" with the whitelist steps, the
message is printed to the server log, and `/api/status` (gateway
`remote_status`) reports it in `screenshot_last_error`, plus
`antivirus_blocked`, `exclusion_folders`, and `antivirus_steps`.
The same check covers the click helper.

## Files

| File | What it is |
|---|---|
| `billet_remote_server.py` | The server, port 8002, Python stdlib only, no pip install |
| `billet_remote_screenshot.ps1` | Screenshot helper (Windows, .NET) |
| `billet_remote_click.ps1` | Click / button / key / type helper (Windows) |
| `Start-Billet-MCP-Remote.ps1` | Launcher (reuses the MCP token, finds Python generally) |
| `Stop-Billet-MCP-Remote.ps1` | Stopper (Remote Control only) |
| `test_billet_remote.py` | Tests — 16 tests, run on Linux, no Windows needed |

## Gateway tools

The Billet MCP Gateway (port 8001) also has Remote Control tools,
so Muse can click through the gateway it already uses:
`remote_status`, `remote_screenshot`, `remote_click`,
`remote_click_button`, `remote_key`, `remote_type`, plus
`remote_start` (Muse turns it ON while the gateway is up) and
`remote_stop` (Muse turns it OFF any time). They proxy to
`127.0.0.1:8002` on the tower and return honest `ok:false` when
Remote Control is not running. `remote_screenshot` saves the frame to
`%LOCALAPPDATA%\Billet Audio Works\MCP\logs\remote-screen-<time>.jpg`
on the tower and returns that path.

## Live test checklist (tower, Windows)

- [ ] Start Remote Control, `/health` answers `BilletMCPProRemote`
- [ ] `/screen.jpg` with the token returns a real JPEG of the screen;
      without the token returns 401; from a non-Tailscale IP returns 403
- [ ] `/screen.mjpeg?fps=2` streams frames at about 2 fps
- [ ] `remote_click_button` clicks Retry in Billet MCP Suite Setup (button
      found by name, not by guessed coordinates)
- [ ] `remote_click` at x,y from a screenshot clicks where expected
- [ ] `remote_key` ENTER works in the installer; WIN is refused (400)
- [ ] `remote-audit.log` lists every command, with no typed text
      and no token value in it
- [ ] Tray Stop, Stop script, and Kill Switch all stop it; it does
      NOT restart itself
- [ ] `remote_stop` turns it OFF from Muse; `remote_start` turns it
      back ON while the gateway is up; tray shows ON/OFF + who + when
- [ ] If Defender blocks the screenshot helper, `/screen.jpg` says
      "SCREENSHOT BLOCKED BY ANTIVIRUS" with whitelist steps, and
      `/api/status` reports it in `screenshot_last_error`
- [ ] Billet MCP Suite (8000) and the gateway (8001) keep working while
      Remote Control starts and stops

Status: built in source, 14/14 tests pass on Linux. **Not live-tested
on Windows yet.** Nothing here is claimed working on the tower until
that checklist passes.
