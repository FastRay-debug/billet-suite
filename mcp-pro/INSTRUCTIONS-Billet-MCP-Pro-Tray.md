# Billet MCP Suite / Tray — Instruction Manual

**Very simple. One step at a time. No jargon.**

> **How to use this manual**
> 1. Do step 1. Then step 2. Then step 3.
> 2. Every action shows its shortcut right next to it.
> 3. Tooltips are ON by default. Hover over the tray icon — it shows status + PID. Hover over a menu item — one line says what it does. Turn tooltips off in the status window — they stay off until you turn them back on.
> 4. Stuck? **Kill Switch — Ctrl+Shift+K**, or tray right-click > Kill Switch. It never touches Studio or your projects.

**Standing rule (all Billet software):** every product gets a manual like this, shortcuts right in the manual, and optional tooltips.

---

## What it is

Billet MCP Suite lets Muse work in Studio on your tower, over Tailscale.
The **Tray** is the little icon by the clock. It runs the server in the background — no black window stays open.

```
  Muse (Tailscale, fixed token)
        |
        v
  Billet MCP Suite  (port 8000, host 0.0.0.0)
        |
        v
  Studio — your project, your timeline
```

---

**Installing Billet MCP Suite? You do NOT need Studio open to install.** The installer installs the bridge files with Studio closed; the Studio connection check is deferred to the first tray start, and the tray runs it then (it tests port 8000 when it starts). Same rule for every Billet app bridge: no host app needs to be open at install time.

## 1. Start it

1. **Double-click Billet MCP Suite Tray** on the Desktop (or Start Menu).
2. **Wait for the tray icon** by the clock.
3. **Left-click the icon** — the status window opens. It should say **Running**.
4. **If it says Stopped:** right-click > **Restart Server (use fixed token)**.

---

## 2. The tray menu — right-click the icon

| Menu item | What it does, in plain words |
|---|---|
| Show Status | Open the status window. It shows "Bridge port: NNN" plainly - that is the port Muse connects on - and "Gateway (8001): Running/Stopped". |
| Billet MCP Suite Gateway - Start / Stop / Restart | Start, stop, or restart the Billet MCP Gateway on port 8001 (the front door for Blender / ComfyUI / LUNA / OBS). Stopping it never touches the bridge (8000) or Remote Control (8002). |
| Change Bridge Port... | Change the bridge port (see below). |
| Start Server | Start the MCP server. Also starts the gateway on port 8001 when it is installed and not already running. |
| Stop Server | Stop just the MCP server. |
| Restart Server (use fixed token) | Stop it, start it again with the fixed token. Use this if the token stops working. |
| Test Connection | Check Muse can reach the server. Should say PASS. |
| Show / Copy / Regenerate Token | Show the fixed token, copy it, or make a new one. Send it to Muse once. |
| Open Latest Log | Open the newest numbered log. Send this file if something fails — it never contains a token. |
| Kill Switch — Ctrl+Shift+K | Kill all Billet, restart clean. Never touches Studio. |
| Passwords / Connections... | Every password and token in one window: OBS, Spotify, Pro Tools, LUNA, Blender/ComfyUI, Studio + gateway. Set / Missing / Not needed, how to set, what breaks. Statuses only — no value is ever shown. Set OBS password writes the tower-only fallback file. |
| Look (skin) | Switch the tray look: Skin 1 Gunmetal Orange (Look A, approved), Skin 2 Carbon Gold, Skin 3 Blueprint Cyan, Skin 4 Bunker Dark. Saved, applies live to the menu, status window, services panel glow dots and every dialog. |
| Close / Exit | Close the tray. The server keeps running unless you stop it first. |

**Left-click = status window. Right-click = menu.** If right-click just opens the window, the old tray is still running — kill it with the Kill Switch and start the new one.

---

## 3. The fixed token

1. **Generated once** at install, stored only on the tower: `%LOCALAPPDATA%\davinci-resolve-mcp\.mcp-token`, user-only.
2. **Send it to Muse once.** Muse reuses it.
3. **Old per-session tokens stop working** after the fixed token takes over — that is normal.
4. **401 unauthorised?** The token is wrong, or the old manual server is still running. Restart with the fixed token and send it again.

---

## 3b. Change the bridge port (v1.3.5)

The bridge port is **8000 by default**. Change it only if 8000 is already taken on your machine.

- **In the tray:** right-click the tray icon > **Change Bridge Port...**, or open the status window
  and click **Change Port...**. Type the new port (1024-65535). Do NOT use 8001 (gateway), 8002
  (Remote Control), 8188 (ComfyUI) or 9877 (Blender) - the tray warns you and keeps the current
  port instead. If something is already listening on the new port, it asks before switching.
- The tray stops the server, saves the new port, and restarts the server on it. **The token does
  not change** - you do not need to send a new token to Muse.
- **After changing it, tell Muse the new port.** The status window shows "Bridge port: NNN" -
  that is the port Muse must connect on (`http://127.0.0.1:NNN/mcp`).
- **At install:** the Bridge Port page (after Directory) has the same setting; silent installs use
  `Setup.exe /S /BridgePort=NNNN`. A bad port warns in the install log and keeps 8000.

## 3c. The gateway on port 8001 (v1.3.5)

The gateway is the front door for Blender, ComfyUI, LUNA, OBS, and the other Billet MCP Gateway apps.
It binds `0.0.0.0` so Muse can reach it over Tailscale, with the same fixed token as the bridge.

- **Status window:** "Gateway (8001): Running" / "Stopped" / "not installed". If it says
  "not installed", tick Billet MCP Gateway in Billet-MCP-Suite-Setup.exe and run it again.
- **Start / Stop / Restart:** right-click the tray icon > **Billet MCP Suite Gateway - Start** /
  **Stop** / **Restart**. Start Server also starts the gateway when it is installed and not
  already answering. Starting it never starts a second copy - if 8001 already answers, the
  tray just uses it.
- **If it will not start:** the tray log says the real reason. Common ones: the gateway files
  are missing (not installed), or port 8001 is already held by an old black gateway window -
  close that window (or stop python.exe on port 8001 in Task Manager) and try again. The full
  reason is in `mcp\logs\billet-mcp-server-err.log`.
- **Kill Switch:** kills the gateway and does NOT restart it - a killed gateway stays off until
  you or Muse start it again. The watchdog only retries a gateway it saw running this session.

## 3d. Passwords / Connections (v1.3.5)

Right-click the tray icon > **Passwords / Connections...** One window for
every password and token:

- **OBS Studio WebSocket** — whether OBS auth is on, and where the password comes from (OBS's own config file, env var, or the tower credentials file). If auth is off in OBS, no password is needed. Set OBS password writes the tower-only fallback file — then set the SAME password in OBS (Tools > WebSocket Server Settings) and restart OBS.
- **Spotify** — OAuth set or missing (run `spotify_auth.py` once).
- **Pro Tools** — PTSL certificate set or missing (Avid developer signup once).
- **LUNA, Blender, ComfyUI** — no password, nothing to set. It says so plainly.
- **Studio + gateway tokens** — Set or Missing (status only, the value is never shown).

No password, token or certificate value is ever shown, logged or copied
here. The gateway has the same list as a tool (`passwords_status`) so
Muse sees the same statuses. OBS auth is never turned off by the gateway
or the tray — that switch lives in OBS only.

## 3e. Look — the tray skin (v1.3.5)

The tray is Look A Gunmetal Orange by default (approved). Switch it any
time: right-click the tray icon > **Look (skin)**, or the Skin picker in
the status window. Skin 1 Gunmetal Orange (#FF6B1A, panels #1C1C22),
Skin 2 Carbon Gold (#D4AF37, #211D15), Skin 3 Blueprint Cyan (#35E0E6,
#173A5E), Skin 4 Bunker Dark (#A78BFA, #1D1830). The choice is saved and
applies live to the menu, status window, services panel glow dots
(green = answering, red = down, grey = not installed) and every dialog.
The installer picks the starting skin on its Look page.

The tray icon is Fast's new orange 3D B (chrome B, glowing orange ring,
dark gunmetal tile). The old knob-B dial icon is kept, not deleted.

## 4. If something goes wrong

| Problem | Do this |
|---|---|
| Status: Stopped, server will not start | Tray right-click > Open Latest Log. Send the newest log: `%LOCALAPPDATA%\davinci-resolve-mcp\logs\tray-server.log`. |
| Many copies in Alt-Tab | Kill Switch — **Ctrl+Shift+K**. Only one tray should ever run. |
| Tray icon missing | Double-click **Billet MCP Suite Tray** on the Desktop. |
| Token stops working | Tray right-click > Restart Server (use fixed token). Send the token to Muse again. |
| Still stuck? | Kill Switch, then start the tray again, one step at a time. |

**The tray runs as `powershell.exe` running `Billet-MCP-Pro-Tray.ps1` in Task Manager — not as "Billet MCP Suite Tray". The server is `python.exe` running `server.py`. That is normal.**

**Never delete a Studio project to fix the tray. Never.**

---

## Glossary — plain words

| Word | Means |
|---|---|
| Tray | The little icon by the clock. |
| Bridge / Server | The program that lets Muse talk to Studio. |
| Token | A secret password for the server. Send it once, reuse it. |
| Bridge port | The door the bridge listens on. Default 8000 - change it on the installer Bridge Port page, or in the tray (Change Bridge Port). The token does not change. Muse must connect on the port the status window shows. |
| Tailscale | The private network between Muse and your tower. Not the public internet. |
| Tooltip | A short hint that pops up when you hover over something. |

---

## Antivirus exclusions (Defender)

Windows Defender sometimes blocks Billet scripts as a false positive — Remote Control screenshots were blocked this way on 2026-12-10 until the folders were whitelisted.

- Automatic: the installer and the tray try to add both folders as Defender exclusions automatically (needs admin + Defender on). If it worked, you do nothing.
- By hand: right-click the tray icon > **Antivirus exclusions...** — the window shows both folder paths (`%LOCALAPPDATA%\davinci-resolve-mcp` and `%LOCALAPPDATA%\Billet Audio Works`) with **Open folder** and **Copy path** buttons per folder, and an **Add exclusions automatically** button. Copy the path and paste it into Windows Security > Virus and threat protection > Manage settings > Exclusions > Add an exclusion > Folder. Then restart Remote Control from the tray.
- The same window is in the Start Menu (Billet Audio Works > Billet MCP Suite > Antivirus Exclusions - Open Folders) and as `Billet-Antivirus-Exclusions.ps1` in the install folder.
- If a screenshot or click is blocked, Remote Control says "SCREENSHOT BLOCKED BY ANTIVIRUS" / "CLICK HELPER BLOCKED BY ANTIVIRUS" plainly, with these steps, instead of failing silently.

*Manual v1.0 — 2026-12-09. Billet MCP Suite / Tray v1.0.4. Full installer guide: `README-Billet-MCP-Pro-Installer.md`.*


## If Setup gets stuck or you want to stop it (v1.2.7)

- **Cancel is enabled during install.** Click Cancel on the Installing page at any time - Setup asks for confirmation, then stops the installer and logs "cancelled by you". It stops the PowerShell installer and its npx / node children, so nothing keeps running in the background. No exit-1 error, no log Notepad on a cancel.
- **Bridge setup timeout:** the one-time bridge setup (`npx davinci-resolve-mcp setup`) is killed after 10 minutes without finishing, or after 5 minutes with no new output in `bridge-setup.log`. Setup then asks Retry / Continue / Abort in a pop-up in front. Check your internet connection, then Retry. The full output is in `bridge-setup.log` in the install logs folder.
- **Fallback if Setup ever hangs anyway (old version, or Windows itself):** Ctrl+Shift+Esc (Task Manager) > find **Billet-MCP-Suite-Setup.exe** > End task, then also end the `powershell.exe` running `Install-Billet-MCP-Pro.ps1` if it is still there. Your fixed token is safe - it is backed up to the logs folder before any bridge repair. Then re-run Setup.exe; it is safe to re-run.
- **Kill Switch does NOT stop Setup.exe.** Ctrl+Shift+K / Start Menu > Billet Kill Switch kills the Editor and the tray / server only - use Task Manager above for a stuck Setup.
