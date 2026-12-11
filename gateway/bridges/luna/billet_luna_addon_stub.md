# Billet LUNA Bridge Add On — SUPERSEDED, the real build is here

**This stub is no longer the plan — the Add On is BUILT.** Do not build
from this file. Everything it specified now exists as real code in this
folder:

- `manifest.json`, `index.html`, `logic.js`, `main.js` — the Add On panel
- `server/luna-bridge-server.mjs` — the Node bridge server (127.0.0.1:8790)
- `Start-Billet-LUNA-Bridge.ps1`, `Install-Billet-LUNA-Addon.ps1`,
  `Build-Billet-LUNA-Addon.ps1` — tower scripts
- `tests/billet-luna.test.js` — 13 MockEngine tests, all passing
- `luna_tools_spec.json` — the exact HTTP contract
- `README-Billet-LUNA-Bridge.md` — **start here**: what was built, what
  was verified, and the Windows checklist that still has to pass

One correction from the original stub: the Add On panel is a web page and
**cannot listen on a port** — the Node bridge server is what serves
127.0.0.1:8790 (it loads the SDK and talks to LUNA's engine on 4718).
That is the Spark MCP pattern, verified against the real SDK.

Status: built, MockEngine-tested, **not yet tested live on Windows**.
