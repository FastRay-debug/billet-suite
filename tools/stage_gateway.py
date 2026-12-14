#!/usr/bin/env python3
"""Copy the one gateway source into the two installer trees.

The gateway lives ONCE in this repo, in gateway/. Billet MCP Suite Setup
(mcp-pro) expects a copy in a folder named mcp/ (the Quick Editor no longer ships the gateway, v1.0.27), so run
this before building either Setup.exe. The mcp/ copies are build output:
they are git-ignored and must never be edited by hand.

    python tools/stage_gateway.py          # copy
    python tools/stage_gateway.py --check  # exit 1 if a copy is stale
"""
import filecmp
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "gateway"
TARGETS = {
    ROOT / "mcp-pro" / "mcp": ROOT / "mcp-pro" / "installer-extras" / "mcp-README.md",
}
SKIP = shutil.ignore_patterns("__pycache__", "*.pyc", "logs", "jobs", "activity.json", ".gitignore", "claude-pack-*.md",
                              "*token*", "billet_mcp_local.json", "*.log")   # never ship run state or secrets


def same(a, b):
    c = filecmp.dircmp(a, b, ignore=["__pycache__", "logs", ".gitignore", "README.md"])
    stack = [c]
    while stack:
        d = stack.pop()
        left = [n for n in d.left_only if not n.startswith("claude-pack-") and not n.endswith(".pyc")]
        if left or d.right_only or d.diff_files or d.funny_files:
            return False
        stack.extend(d.subdirs.values())
    return True


def main():
    check = "--check" in sys.argv
    stale = 0
    for dest, readme in TARGETS.items():
        if check:
            ok = dest.is_dir() and same(SRC, dest)
            print("%s: %s" % (dest.relative_to(ROOT), "up to date" if ok else "STALE - run tools/stage_gateway.py"))
            stale += 0 if ok else 1
            continue
        if dest.exists():
            shutil.rmtree(dest)
        shutil.copytree(SRC, dest, ignore=SKIP)
        shutil.copyfile(readme, dest / "README.md")
        print("staged %s" % dest.relative_to(ROOT))
    return 1 if stale else 0


if __name__ == "__main__":
    sys.exit(main())
