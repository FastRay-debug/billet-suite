# Billet-Fix-ComfyUI-Port-8188.py
# Billet Audio Works — Fix ComfyUI Desktop port 8000 -> 8188.
#
# Run from Studio: Workspace > Scripts > Utility >
#   Billet-Fix-ComfyUI-Port-8188
#
# WHY: ComfyUI Desktop uses port 8000 by default. Billet MCP Suite already
# uses port 8000 (pythonw.exe — CORRECT, do not kill it, do not move it).
# So ComfyUI pops up "Port already in use — Port 8000 is already in use
# by pythonw.exe". Do NOT click "Use next available port" — that moves
# ComfyUI to a random port Billet MCP Gateway will not look at.
# The fix: move COMFYUI to port 8188 (the classic ComfyUI port, and the
# port Billet MCP Gateway expects). Port 8000 stays Billet MCP Suite.
#
# WHAT THIS SCRIPT DOES (same as Fix-ComfyUI-Port-8188.ps1, in Python):
#   1. Checks port 8000 is held (Billet MCP Suite) and does NOT touch it.
#   2. Refuses to edit while Comfy Desktop is running (it would overwrite
#      the edit on exit). Close Comfy Desktop first, then run this again.
#   3. Backs up every config file it touches (.bak-<timestamp>).
#   4. Searches, generally, every place ComfyUI Desktop can store its
#      port — Legacy Desktop AND new Comfy Desktop (builds) — and changes
#      an existing "--port 8000" / port 8000 to "--port 8188" / 8188.
#      Only a port value that is actually there is replaced; no new key
#      is invented in a file whose format is unknown.
#   5. Prints exactly what it checked / changed / could NOT change.
#      New Comfy Desktop (v1.x) stores build startup arguments in the
#      app itself, not a plain-text file — if no editable file is found,
#      the script prints the 3-click manual fix instead of pretending
#      it worked.
#   6. Never deletes a config, never kills pythonw.exe, never touches
#      your models / workflows / projects / timeline.
#
# AFTER IT RUNS: start ComfyUI Desktop again. It should open on
#   http://127.0.0.1:8188 with no "Port already in use" popup.
#   Manual fix, if the script says it is needed:
#     New Comfy Desktop: Builds > click build "ComfyUI" > Startup
#       arguments tab > Raw arguments: --port 8188 (replace --port 8000)
#       > "If port is busy" = Ask what to do > restart the build.
#     Legacy Desktop: Settings > Server Config > Port: 8000 -> 8188,
#       Listen stays 127.0.0.1, restart ComfyUI Desktop.
#
# Plain Python stdlib only. No Studio API is used, so this runs as a
# Fusion Utility script. Log is also written to:
#   %LOCALAPPDATA%\Billet Audio Works\Billet Pro\logs\ComfyUI-Port-Fix-<stamp>.log

import os
import re
import shutil
import socket
import sys
import time


def log(msg, logfile=None):
    line = "[%s] %s" % (time.strftime("%H:%M:%S"), msg)
    print(line)
    sys.stdout.flush()
    if logfile:
        try:
            with open(logfile, "a", encoding="utf-8") as fh:
                fh.write(line + "\n")
        except Exception:
            pass


def port_open(port):
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        s.settimeout(0.5)
        s.connect(("127.0.0.1", port))
        s.close()
        return True
    except Exception:
        return False


def comfy_running():
    # Best effort: look for a ComfyUI process via tasklist. Never kill it.
    try:
        import subprocess
        out = subprocess.check_output(
            ["tasklist", "/FO", "CSV", "/NH"], stderr=subprocess.STDOUT
        ).decode("utf-8", "ignore")
        for line in out.splitlines():
            low = line.lower()
            if "comfyui" in low or "comfy desktop" in low:
                return line.strip()
    except Exception:
        pass
    return None


def main():
    stamp = time.strftime("%Y%m%d-%H%M%S")
    local_app = os.environ.get("LOCALAPPDATA", "")
    appdata = os.environ.get("APPDATA", "")
    userprofile = os.environ.get("USERPROFILE", "")
    log_dir = os.path.join(local_app, "Billet Audio Works", "Billet Pro", "logs")
    try:
        os.makedirs(log_dir)
    except Exception:
        log_dir = os.environ.get("TEMP", ".")
    logfile = os.path.join(log_dir, "ComfyUI-Port-Fix-%s.log" % stamp)

    log("=== Billet - Fix ComfyUI Desktop port: 8000 -> 8188 ===", logfile)
    log("Log: %s" % logfile, logfile)
    log("", logfile)

    # 1. Port 8000 stays. Check only, never touch.
    if port_open(8000):
        log("CHECK: port 8000 is OPEN (Billet MCP Suite, pythonw.exe). Leaving it alone.", logfile)
    else:
        log("CHECK: port 8000 is not answering right now. Billet MCP Suite may be stopped - this script still will not start or move it.", logfile)
    if port_open(8188):
        log("NOTE: port 8188 is already in use - ComfyUI may already be on 8188, or another copy is running.", logfile)

    # 2. Refuse while Comfy Desktop is running.
    running = comfy_running()
    if running:
        log("STOP: Comfy Desktop is still running: %s" % running, logfile)
        log("Close Comfy Desktop completely, then run this script again.", logfile)
        log("Nothing was changed. No config was edited.", logfile)
        return 2
    log("CHECK: Comfy Desktop is not running - safe to edit its config.", logfile)

    # 3. Candidate config folders, generally.
    roots = []
    for cand in [
        os.path.join(appdata, "ComfyUI"),
        os.path.join(appdata, "Comfy Desktop"),
        os.path.join(appdata, "comfy-desktop"),
        os.path.join(local_app, "Comfy-Desktop"),
        os.path.join(userprofile, "Documents", "ComfyUI"),
        "C:\\ComfyUI",
        os.path.join(userprofile, "ComfyUI"),
    ]:
        if cand and os.path.isdir(cand):
            roots.append(cand)
    log("CHECKED folders: %s" % (" | ".join(roots) if roots else "(none found)"), logfile)

    changed = []
    checked = 0
    # 4. Search plain-text config files only. Skip binary stores.
    for root in roots:
        for dirpath, _dirnames, filenames in os.walk(root):
            for name in filenames:
                if not name.lower().endswith((".json", ".yaml", ".yml", ".txt")):
                    continue
                path = os.path.join(dirpath, name)
                try:
                    if os.path.getsize(path) > 5 * 1024 * 1024:
                        continue
                    with open(path, "r", encoding="utf-8", errors="ignore") as fh:
                        text = fh.read()
                except Exception:
                    continue
                checked += 1
                hit = bool(re.search(r"--port[= ]+8000", text)) or bool(
                    re.search(r"""["']port["']\s*[:=]\s*["']?8000""", text)
                )
                if not hit:
                    continue
                backup = "%s.bak-%s" % (path, stamp)
                try:
                    shutil.copy2(path, backup)
                    new_text = re.sub(r"--port[= ]+8000", "--port 8188", text)
                    new_text = re.sub(
                        r"""(["']port["']\s*[:=]\s*["']?)8000""", r"\g<1>8188", new_text
                    )
                    with open(path, "w", encoding="utf-8") as fh:
                        fh.write(new_text)
                    changed.append(path)
                    log("CHANGED: %s (backup: %s)" % (path, backup), logfile)
                    log("  --port 8000 -> --port 8188 (or \"port\": 8000 -> 8188)", logfile)
                except Exception as exc:
                    log("FAILED to edit %s: %s" % (path, exc), logfile)

    log("", logfile)
    log("=== RESULT ===", logfile)
    log("Files checked: %d" % checked, logfile)
    if changed:
        log("Files changed: %d" % len(changed), logfile)
        for c in changed:
            log("  - %s" % c, logfile)
        log("NEXT: start ComfyUI Desktop again. It should open on http://127.0.0.1:8188 with no 'Port already in use' popup.", logfile)
        log("VERIFY: open http://127.0.0.1:8188 in your browser - ComfyUI should load. Port 8000 stays Billet MCP Suite.", logfile)
        return 0

    log("No editable config file with a port of 8000 was found.", logfile)
    log("That is normal on new Comfy Desktop (v1.x): build startup arguments live in the app itself, not in a plain-text file I can safely edit.", logfile)
    log("", logfile)
    log("=== MANUAL FIX (3 clicks, in Comfy Desktop) ===", logfile)
    log("New Comfy Desktop (builds):", logfile)
    log("  1. Sidebar > Builds > click the build named 'ComfyUI'.", logfile)
    log("  2. Startup arguments tab > gear / Raw arguments: make it say --port 8188", logfile)
    log("     (replace --port 8000 if it is there; add --port 8188 if no --port is there).", logfile)
    log("  3. 'If port is busy' = Ask what to do. Restart the build.", logfile)
    log("Legacy Desktop:", logfile)
    log("  1. Settings > Server Config > Port: change 8000 to 8188.", logfile)
    log("  2. Listen stays 127.0.0.1 (do NOT set 0.0.0.0). Restart ComfyUI Desktop.", logfile)
    log("Do NOT click 'Use next available port' - that moves ComfyUI to a random port Billet MCP Gateway will not look at.", logfile)
    log("Do NOT kill pythonw.exe and do NOT move port 8000 - that is Billet MCP Suite.", logfile)
    return 3


if __name__ == "__main__":
    sys.exit(main())
