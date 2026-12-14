# Billet Premiere CEP panel — install

The Billet Premiere bridge is a CEP panel that lives inside Premiere
Pro. It polls a job file, runs `billet_premiere_bridge.jsx` with
`$.evalFile()`, and the gateway reads the result file back. No
WebSocket, no COM — the panel and the gateway share one jobs folder:

- Job: `%LOCALAPPDATA%\Billet Audio Works\MCP\jobs\premiere_job.json`
- Result: `%LOCALAPPDATA%\Billet Audio Works\MCP\jobs\premiere_result.json`
- Panel heartbeat: `...jobs\premiere_panel_alive.json`
  (the panel writes it every 5 seconds while loaded — this is how
  `premiere_status` knows the panel is up).

## Install (the Billet MCP Suite installer does all of this)

1. Run `Billet-MCP-Suite-Setup.exe` with the **Premiere Pro** component
   ticked. It copies the whole panel folder to:
   `%APPDATA%\Adobe\CEP\extensions\com.billetaudioworks.premiere\`
   (so the panel is `...\com.billetaudioworks.premiere\CSXS\manifest.xml`
   + `index.html` + `js\` + `jsx\billet_premiere_bridge.jsx`).
2. It sets **PlayerDebugMode** so Premiere loads the unsigned panel
   (see below).
3. Restart Premiere Pro. Open **Window > Extensions > Billet Premiere**.
   The panel shows "Ready — waiting for jobs" and its heartbeat makes
   `premiere_status` report `panel_alive: true`.

## Install by hand (if not using the installer)

1. Copy the folder `bridges/premiere/BilletPremierePanel/` to
   `%APPDATA%\Adobe\CEP\extensions\com.billetaudioworks.premiere\`
   (the folder you copy must contain `CSXS\manifest.xml` directly).
2. Copy `bridges/premiere/billet_premiere_bridge.jsx` into
   `...\com.billetaudioworks.premiere\jsx\` as well (the panel looks
   there first; it falls back to
   `%LOCALAPPDATA%\Billet Audio Works\MCP\bridges\premiere\`).
   Keep both copies identical — the installer overwrites the panel
   copy with the canonical one.
3. Set PlayerDebugMode (below), restart Premiere, open
   Window > Extensions > Billet Premiere.

## PlayerDebugMode (unsigned panel)

The panel is not signed by Adobe, so Premiere ignores it unless
debug mode is on. The CEP version depends on the Premiere version,
and Adobe does not publish a clean mapping — so set it for every
version from CC 2018 to current. In PowerShell (no admin needed,
HKCU):

```powershell
foreach ($v in 9,10,11,12,13) {
  reg add "HKCU\Software\Adobe\CSXS.$v" /v PlayerDebugMode /t REG_SZ /d 1 /f
}
```

(CC 2018 ≈ CSXS.9, CC 2019 ≈ CSXS.10, 2021–2024 ≈ CSXS.11,
2025 ≈ CSXS.12, 2026 ≈ CSXS.13. Setting all five is harmless —
the key that matches the installed Premiere takes effect.)
Restart Premiere after setting them.

## Check it worked

- The panel appears under **Window > Extensions > Billet Premiere**.
  If it is missing: PlayerDebugMode is off, the folder is in the
  wrong place, or the manifest does not cover the installed Premiere
  version (it covers 12.0–99.9, i.e. CC 2018 and newer).
- The panel shows Premiere's version in the Bridge card — press
  **Test panel ↔ Premiere** if it shows "?".
- From Muse: `premiere_status` reports `panel.installed: true` and
  `panel_alive: true`; `premiere_project_info` returns the open
  project. If a tool says `premiere_bridge_not_responding`, the panel
  is not loaded (or Premiere is stuck on a dialog) — the action was
  NOT applied, re-run it after opening the panel.

## Notes

- **Jobs written before the panel opens are ignored.** The panel
  records a pre-existing job file as seen and never runs it — the
  gateway already reported that call as not-responding. Re-run the
  tool to make a fresh job.
- **Premiere must be open with a project.** There is no headless
  mode and no CLI. A modal dialog (missing media, plugin prompt)
  stalls the bridge until someone clicks it.
- **Debugging the panel:** a `.debug` file is included — with
  Premiere running, open `http://127.0.0.1:8088` in Chrome for
  DevTools on the panel.
- **CEP retires December 2029.** The UXP migration plan (same tool
  names, same job files, panel side swaps) is in `UXP_MIGRATION.md`.
