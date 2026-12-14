#!/usr/bin/env python3
"""Scope tests for Remote Control v0.7.0. Run: python3 test_remote_scope.py
No screen is touched: the window lookups are replaced with pretend ones."""
import http.client
import json
import os
import shutil
import sys
import tempfile
import threading
from http.server import ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import billet_remote_server as S  # noqa: E402

tmp = Path(tempfile.mkdtemp(prefix="billet-sec-remote-"))
os.environ["LOCALAPPDATA"] = str(tmp)               # audit log and settings go to temp
settings = tmp / "Billet Audio Works" / "MCP" / "billet_mcp_local.json"
settings.parent.mkdir(parents=True)
passed = failed = 0


def check(name, ok, detail=""):
    global passed, failed
    if ok:
        passed += 1
    else:
        failed += 1
        print("FAIL %s %s" % (name, detail))


class H(S.Handler):
    def log_message(self, *a):
        pass


S.RATE_LIMIT_MAX = 10000            # this test is about scope, not the rate limit
S.ON_WINDOWS = True                 # pretend, so "cannot tell which window" counts as out of scope
H.remote = S.RemoteServer("t" * 40)
H.remote.log_path = tmp / "remote-audit.log"
clicks = []
H.remote.run_click_helper = lambda args: (clicks.append(args) or True, "OK pretend")
httpd = ThreadingHTTPServer(("127.0.0.1", 0), H)
threading.Thread(target=httpd.serve_forever, daemon=True).start()


def post(path, body, token="t" * 40):
    c = http.client.HTTPConnection("127.0.0.1", httpd.server_address[1], timeout=10)
    c.request("POST", path, body=json.dumps(body), headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"})
    r = c.getresponse()
    data = json.loads(r.read() or b"{}")
    c.close()
    return r.status, data


screen = {"under": "Billet MCP Suite Setup", "front": "Billet MCP Suite Setup"}
S.window_title_at = lambda x, y: screen["under"]
S.foreground_title = lambda: screen["front"]

# locked (default): in-scope windows work
check("no settings file means locked", S.remote_anywhere() is False)
check("click in an installer window", post("/api/click", {"x": 10, "y": 10})[0] == 200)
check("key with an installer window in front", post("/api/key", {"key": "ENTER"})[0] == 200)
check("type with Studio in front", (screen.update(front="DaVinci Resolve Studio - Project"), post("/api/type", {"text": "hi"}))[1][0] == 200)
n = len(clicks)
# locked: anything else is refused and nothing is sent to the helper
for under in ("Windows PowerShell", "Start", "", None, "Program Manager", "Task Manager"):
    screen["under"] = under
    code, body = post("/api/click", {"x": 5, "y": 1070})
    check("click refused on %r" % under, code == 403 and "out of scope" in body["error"], body)
for front in ("Windows PowerShell", "Run", "", None, "cmd.exe"):
    screen["front"] = front
    check("key refused with %r in front" % front, post("/api/key", {"key": "R", "modifiers": ["CTRL"]})[0] == 403)
    check("type refused with %r in front" % front, post("/api/type", {"text": "calc"})[0] == 403)
check("refused actions never reached the click helper", len(clicks) == n)
audit = (tmp / "remote-audit.log").read_text()
check("refusals are in the audit log", audit.count("REFUSED-OUT-OF-SCOPE") == 16, audit.count("REFUSED-OUT-OF-SCOPE"))
check("typed text is not in the audit log", "calc" not in audit)
code, st = post("/api/status", {})
check("status says listed windows only", code == 200 and st["scope_mode"].startswith("listed windows only") and st["version"] == "0.8.0")
check("bad token still refused", post("/api/click", {"x": 1, "y": 1}, token="wrong")[0] == 401)
# the owner turns on whole-screen control
for bad in ('{"allow_remote_anywhere": "yes"}', "{broken", '["x"]', '{"allow_remote_anywhere": 1}'):
    settings.write_text(bad)
    check("settings %r do not unlock it" % bad, S.remote_anywhere() is False)
settings.write_text(json.dumps({"allow_remote_anywhere": True, "allow_code_write": True}))
screen.update(under="Windows PowerShell", front="Anything At All")
check("owner setting unlocks the whole screen", S.remote_anywhere() is True)
check("click anywhere now works", post("/api/click", {"x": 5, "y": 1070})[0] == 200)
check("type anywhere now works", post("/api/type", {"text": "hello"})[0] == 200)
check("status says WHOLE SCREEN", post("/api/status", {})[1]["scope_mode"].startswith("WHOLE SCREEN"))
check("key rules still apply (no WIN key)", post("/api/key", {"key": "R", "modifiers": ["WIN"]})[0] == 400)
check("tailscale v6 accepted, LAN refused", S.is_tailscale_or_local("fd7a:115c:a1e0::5") and S.is_tailscale_or_local("::ffff:100.86.204.118")
      and not S.is_tailscale_or_local("192.168.1.20") and not S.is_tailscale_or_local("::ffff:192.168.1.20"))
settings.unlink(); S.ON_WINDOWS = False; screen["under"] = None
if S.ON_MAC:
    # A Mac can always tell the window under a point, so an unlisted one is refused.
    check("on a Mac an unlisted window is refused", post("/api/click", {"x": 1, "y": 1})[0] == 403)
else:
    check("off Windows an unknown window falls through to the helper's honest answer", post("/api/click", {"x": 1, "y": 1})[0] == 200)
check("in_scope(None) is False", S.in_scope(None) is False and S.in_scope("") is False)
httpd.shutdown()
shutil.rmtree(tmp, ignore_errors=True)
print("%d passed, %d failed" % (passed, failed))
sys.exit(1 if failed else 0)
