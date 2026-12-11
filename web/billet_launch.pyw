"""Start Billet Suite without a console window and open it in the browser.

Used by the Windows shortcuts. If Billet Suite is already running it only
opens the browser. `--quit` closes a running copy (the installer and
uninstaller use that before touching files). `--no-browser` starts it quietly.
"""
import json
import os
import sys
import time
import urllib.request
import webbrowser
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
PORTS = range(8010, 8020)


def data_dir():
    base = os.environ.get("LOCALAPPDATA") or str(Path.home())
    return Path(base) / "Billet Audio Works" / "Billet Suite Data"


def ask(port, path="/api/session", body=None, session=None, timeout=1.5):
    req = urllib.request.Request("http://127.0.0.1:%d%s" % (port, path),
                                 data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Content-Type": "application/json", "X-Billet-Session": session or ""},
                                 method="POST" if body is not None else "GET")
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read().decode("utf-8"))


def running():
    """(port, session) of a Billet Suite already answering on this machine, else None."""
    for port in PORTS:
        try:
            s = ask(port)
            if s.get("app") == "BilletWeb":
                return port, s.get("session")
        except Exception:
            continue
    return None


def log(text):
    try:
        d = data_dir(); d.mkdir(parents=True, exist_ok=True)
        with open(d / "launch.log", "a", encoding="utf-8") as f:
            f.write("%s %s\n" % (time.strftime("%Y-%m-%d %H:%M:%S"), text))
    except OSError:
        pass


def main(argv):
    live = running()
    if "--quit" in argv:
        if live:
            try:
                ask(live[0], "/api/quit", {}, live[1])
            except Exception as e:
                log("quit failed: %s" % e)
            for _ in range(40):
                if not running():
                    break
                time.sleep(0.25)
        return 0
    if live:
        if "--no-browser" not in argv:
            webbrowser.open("http://127.0.0.1:%d" % live[0])
        return 0
    import socket
    port = None
    for cand in PORTS:
        with socket.socket() as s:
            try:
                s.bind(("127.0.0.1", cand)); port = cand; break
            except OSError:
                continue
    if port is None:
        log("no free port between 8010 and 8019")
        return 1
    d = data_dir()
    args = ["--port", str(port), "--data-dir", str(d), "--bridge-root", str(d / "bridge"),
            "--bridge-dir", str(HERE.parent / "bridge"), "--editor-dir", str(HERE.parent / "quick-editor" / "editor"),
            "--gateway-dir", str(HERE.parent / "gateway")]
    log("starting on port %d" % port)
    if "--no-browser" not in argv:
        import threading
        threading.Timer(1.2, lambda: webbrowser.open("http://127.0.0.1:%d" % port)).start()
    try:
        import billet_web
        return billet_web.main(args)
    except Exception as e:      # windowless: a crash must leave a trace somewhere
        import traceback
        log("crashed: %s\n%s" % (e, traceback.format_exc()))
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
