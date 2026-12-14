# loopMIDI setup — FL Studio virtual MIDI port "FL MCP"

FL Studio has no external API, so the Billet device script only loads
when FL thinks it is a MIDI controller. That needs a virtual MIDI port:
loopMIDI (free, by Tobias Erichsen). One-time setup, about 5 minutes.

## Why this is needed

- FL Studio loads `device_BilletMCPGateway.py` only when it is bound to a
  MIDI port in Options > MIDI settings.
- loopMIDI creates that port. No port = the script never loads = no
  `flstudio_*` tool can reach FL (the gateway answers `ok:false` and
  says so — it never pretends FL answered).
- The port carries no music. Commands travel through the JSON mailbox
  at `%USERPROFILE%\.fl-studio-mcp\`; the port just makes FL load the
  script.

## Install

1. **Install loopMIDI** — only from the author's own site:
   `https://www.tobias-erichsen.de/software/loopmidi.html`
   (download the zip there, unzip, run `loopMIDISetup.exe`).
   Or, if winget is on the machine, one command in PowerShell:
   `winget install -e --id TobiasErichsen.loopMIDI`
   The Billet MCP Suite installer tries winget first and falls back to
   telling you to run the downloaded setup by hand — it never
   installs loopMIDI from anywhere else.
2. **Create the port:** open loopMIDI (Start menu), type `FL MCP`
   in the name field at the bottom, click the **+** button. The port
   `FL MCP` appears in the list.
   - The name is case-sensitive and must be exactly `FL MCP`.
   - **Leave loopMIDI running.** Its ports only exist while it runs
     (it minimises to the system tray — that is fine, it is still
     running). Right-click the tray icon and turn on **Autostart** so
     the port comes back after a reboot.
3. **In FL Studio:** Options > MIDI settings.
   - Find `FL MCP` in the Input list, click it, set **Enable**.
   - Set its **Controller type** to `BilletMCPGateway` (it shows as
     `BilletMCPGateway (user)`).
4. **Restart FL Studio.** Check it loaded: View > Script output —
   you should see `init ok` for BilletMCPGateway.

## Check it worked

- In FL: View > Script output shows the BilletMCPGateway tab with
  `init ok`.
- From Muse: `flstudio_status` reports the device script installed
  and `flstudio_project_info` returns the open project (tempo,
  channels, patterns). If either says the bridge is not responding,
  re-check steps 2–4 above — the usual cause is loopMIDI not running
  or the port not enabled in MIDI settings.

## If the port is missing or silent

- loopMIDI closed? Reopen it — the port disappears when loopMIDI
  closes completely. Turn on Autostart.
- Port name wrong? It must be exactly `FL MCP`. Delete the wrong one
  (select it, click the − button) and create it again.
- FL does not list `FL MCP`? Restart FL after creating the port —
  FL scans MIDI devices at start.
- Script not in Controller type? The device script file must be at
  `%USERPROFILE%\Documents\Image-Line\FL Studio\Settings\Hardware\BilletMCPGateway\device_BilletMCPGateway.py`
  (the Billet MCP Suite installer copies it there). If FL's user data
  folder is elsewhere, use that path — FL Studio > Options > File
  settings shows the user data folder.
- Port shows red / muted in loopMIDI? Something is feeding MIDI back
  into it. Make sure nothing else is sending to `FL MCP` — only FL
  Studio should have it enabled, and only as an input.
