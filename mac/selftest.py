#!/usr/bin/env python3
"""Billet Suite self-test for a Mac (also runs on Windows and Linux).

Changes nothing on the computer: no installs, no settings, no network calls
except to this computer itself. It runs the test suites, starts the web
app for a few seconds, builds one edit plan from empty sample files in a
temp folder, and writes a plain report to the Desktop:

    billet-selftest-report.txt

Send that file back. It holds no passwords, tokens or personal files; it
does list which of these apps are installed: Blender, DaVinci Resolve, OBS,
Ollama, ffmpeg.
"""
import json
import os
import platform
import shutil
import socket
import subprocess
import sys
import tempfile
import time
import traceback
import urllib.request
from pathlib import Path

SUITE = Path(__file__).resolve().parent.parent
lines = []
results = []


def say(text=""):
    lines.append(str(text))
    print(text, flush=True)


def check(name, fn):
    try:
        detail = fn()
        results.append((name, True))
        say("PASS  %s%s" % (name, (" - " + str(detail)) if detail else ""))
    except Exception as e:
        results.append((name, False))
        say("FAIL  %s - %s: %s" % (name, type(e).__name__, e))
        say("      " + traceback.format_exc().strip().splitlines()[-2].strip())


def run_suite(rel):
    path = SUITE / rel
    r = subprocess.run([sys.executable, str(path)], capture_output=True, text=True, timeout=600, cwd=str(path.parent))
    tail = [l for l in ((r.stdout or "") + (r.stderr or "")).strip().splitlines() if l.strip()]
    summary = next((l.strip() for l in reversed(tail) if "passed" in l or l.strip() == "OK" or l.startswith("Ran ")),
                   tail[-1] if tail else "no output")
    if r.returncode != 0:
        fails = [l.strip() for l in tail if l.strip().startswith("FAIL")][:8]
        raise RuntimeError(summary + (" | " + " | ".join(fails) if fails else ""))
    return summary


def app_checks():
    home = Path.home()
    spots = {
        "Blender": ["/Applications/Blender.app", str(home / "Applications/Blender.app"), r"C:\Program Files\Blender Foundation"],
        "DaVinci Resolve": ["/Applications/DaVinci Resolve/DaVinci Resolve.app", r"C:\Program Files\Blackmagic Design\DaVinci Resolve"],
        "OBS": ["/Applications/OBS.app", r"C:\Program Files\obs-studio"],
        "Ollama": ["/Applications/Ollama.app", str(home / "AppData/Local/Programs/Ollama")],
    }
    for name, paths in spots.items():
        found = next((p for p in paths if os.path.exists(p)), None)
        say("      %-16s %s" % (name, "installed" if found else "not found"))
    for tool in ("ffmpeg", "ffprobe", "tailscale", "git"):
        say("      %-16s %s" % (tool, "on PATH" if shutil.which(tool) else "not on PATH"))


def system_numbers():
    sys.path.insert(0, str(SUITE / "web"))
    import billet_web as W
    s = W.SystemStats()
    s.cpu(); time.sleep(1.0)
    snap = s.snapshot()
    missing = [k for k in ("cpu", "ram") if snap.get(k) is None]
    if missing:
        raise RuntimeError("no reading for: %s (snapshot %s)" % (", ".join(missing), json.dumps(snap)))
    return json.dumps(snap)


def web_app():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0)); port = s.getsockname()[1]
    tmp = Path(tempfile.mkdtemp(prefix="billet-selftest-"))
    try:
        (tmp / "bridge").mkdir()
        shutil.copy(SUITE / "bridge" / "bridge.py", tmp / "bridge" / "bridge.py")
        env = dict(os.environ, BRIDGE_PIN_FILE=str(tmp / "pin.json"))
        p = subprocess.Popen([sys.executable, str(SUITE / "web" / "billet_web.py"), "--port", str(port),
                              "--bridge-dir", str(tmp / "bridge"), "--data-dir", str(tmp / "data")],
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env)
        try:
            last = None
            for _ in range(40):
                try:
                    with urllib.request.urlopen("http://127.0.0.1:%d/api/state" % port, timeout=3) as r:
                        st = json.loads(r.read())
                    break
                except Exception as e:
                    last = e; time.sleep(0.25)
            else:
                raise RuntimeError("web app did not answer: %s" % last)
            with urllib.request.urlopen("http://127.0.0.1:%d/" % port, timeout=5) as r:
                page = r.read()
            if b"Billet Suite" not in page:
                raise RuntimeError("the page did not load")
            src = tmp / "footage"; src.mkdir()
            for n in ("clip_one.mp4", "clip_two.mov", "song.wav"):
                (src / n).write_bytes(b"0" * 4096)
            with urllib.request.urlopen("http://127.0.0.1:%d/api/session" % port, timeout=5) as r:
                session = json.loads(r.read())["session"]
            req = urllib.request.Request("http://127.0.0.1:%d/api/editor/plan" % port, method="POST",
                                         data=json.dumps({"mode": "Social", "source_dir": str(src), "clip_count": 4}).encode(),
                                         headers={"Content-Type": "application/json", "X-Billet-Session": session})
            with urllib.request.urlopen(req, timeout=240) as r:
                plan = json.loads(r.read())
            clips = plan["plan"]["clips"]
            if len(clips) != 4 or any(c["source_name"] == "song.wav" for c in clips):
                raise RuntimeError("edit plan is wrong: %s" % [c["source_name"] for c in clips])
            return "page ok, %d services listed, edit plan with %d clips, %d export jobs" % (
                len(st["services"]), len(clips), len(plan["export_queue"]))
        finally:
            p.terminate()
            try:
                p.wait(5)
            except Exception:
                p.kill()
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    say("Billet Suite self-test")
    say("When:     " + time.strftime("%Y-%m-%d %H:%M:%S %Z"))
    say("System:   %s %s (%s)" % (platform.system(), platform.release(), platform.machine()))
    if platform.system() == "Darwin":
        say("macOS:    " + platform.mac_ver()[0])
        try:
            chip = subprocess.run(["sysctl", "-n", "machdep.cpu.brand_string"], capture_output=True, text=True, timeout=5).stdout.strip()
            say("Chip:     " + chip)
        except Exception:
            pass
    say("Python:   %s at %s" % (platform.python_version(), sys.executable))
    say("Cores:    %s" % os.cpu_count())
    say()
    if sys.version_info < (3, 9):
        say("FAIL  Python 3.9 or newer is needed. Install it from https://www.python.org/downloads/ and run this again.")
        results.append(("python version", False))
    else:
        check("bridge tests", lambda: run_suite("bridge/test_bridge.py"))
        check("web app tests", lambda: run_suite("web/test_web.py"))
        check("beat detection and video render tests", lambda: run_suite("web/test_render.py"))
        check("gateway security tests", lambda: run_suite("gateway/test_security.py"))
        check("remote control scope tests", lambda: run_suite("gateway/remote/test_remote_scope.py"))
        check("gateway tool tests", lambda: run_suite("gateway/test_billet_mcp.py"))
        check("CPU and RAM readings", system_numbers)
        check("web app starts, page loads, editor builds a plan", web_app)
    say()
    say("Apps and tools on this computer:")
    app_checks()
    say()
    bad = [n for n, ok in results if not ok]
    say("RESULT: %d of %d checks passed%s" % (len(results) - len(bad), len(results), (". Failed: " + ", ".join(bad)) if bad else ""))
    say("Not covered by this test: the 3D look in a browser (open it and look), Remote Control clicks, installers.")
    out = Path.home() / "Desktop"
    if not out.is_dir():
        out = Path.home()
    report = out / "billet-selftest-report.txt"
    report.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\nReport saved to: %s" % report)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
