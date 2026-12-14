# Billet Suite

The official source for Billet Audio Works tools. Anything that ships or
goes on the tower is built from this repo.

| Folder | What it is |
| --- | --- |
| `bridge/` | Muse-Claude message bridge with the Fast approval gate |
| `gateway/` | Billet MCP Gateway and Remote Control. The only copy. |
| `mcp-pro/` | Billet MCP Suite installer, tray app and overlay |
| `quick-editor/` | Billet Quick Editor, its presets, branding and 3D parts |
| `web/` | The browser interface for all of it (Windows, Mac, phone), built from live 3D parts |
| `mac/` | Mac test kit: self-test and a double-click starter |
| `tools/` | Build helpers |

## Rules

- The gateway is edited in `gateway/` only. Before building an installer,
  run `python tools/stage_gateway.py` to copy it into `mcp-pro/mcp` and
  `quick-editor/mcp`. Those copies are git-ignored build output.
- Muse's original repos (`billet-mcp-pro`, `billet-mcp-gateway`,
  `billet-quick-editor`, `billet-muse-claude-bridge`) are reference only.
  Nothing ships from them. Muse proposes changes as bridge messages.
- No tokens, passwords or keys in this repo, ever. No EXE files either.
- Deploy, push, install, execute and EXE builds need Fast's approval.

## Where this came from

First commit is Muse's code as pushed on 2026-12-11, unchanged apart
from keeping one gateway copy:

- billet-mcp-gateway `3cb7c6c`
- billet-mcp-pro `a92d610`
- billet-quick-editor `fc29d07`

Every later commit is a change made here.

## Tests

    cd bridge  && python test_bridge.py
    cd gateway && python test_billet_mcp.py && python test_fl_premiere.py
    cd gateway && python remote/test_billet_remote.py && python test_security.py
    cd web     && python test_web.py
    python mac/selftest.py        # everything above in one go, writes a report to the Desktop
