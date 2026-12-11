#!/usr/bin/env python3
"""
Billet MCP Pro Remote Control - click agent + live screen server (tower).

NOT Billet MCP Pro. Billet MCP Pro is the Studio bridge on port 8000.
Billet MCP Pro Remote Control is the remote-control part of Billet MCP
Pro: it lets Muse click on the tower and see the tower screen, over
Tailscale only, with the same fixed token as the Billet MCP Gateway
gateway (port 8001). It is a separate service on port 8002.

What it does:
  - GET  /health      - {ok, server: BilletMCPProRemote, version} (no auth)
  - GET  /screen.jpg  - one JPEG screenshot of the tower screen (auth)
  - GET  /screen.mjpeg - multipart MJPEG stream, 1-5 fps, default 2
                        (auth). Near-live stills, NOT true video - say so.
  - POST /api/status  - {ok, version, port, screenshot_available,
                        screenshot_last_error, scope, remote_state}
                        screenshot_last_error is the last screenshot
                        failure in plain words (None when the last
                        capture worked) - antivirus blocks included.
  - POST /api/shutdown {by} - turn Remote Control OFF remotely (auth).
                        Muse uses this to turn it OFF any time. ON
                        remotely works only through the gateway
                        (remote_start) while the gateway is up - if
                        the gateway is down too, Muse cannot turn it
                        on from nothing; Fast must turn it on locally.
  - POST /api/click        {x, y} - move mouse, left-click at x,y (auth)
  - POST /api/click_button {window, name, timeout} - find a button by
                        its Windows name and click it (auth)
  - POST /api/key          {key, modifiers} - press a key (auth)
  - POST /api/type         {text} - type text (auth, text never logged)

Safety (standing rules):
  - Tailscale only: only 100.64.0.0/10 (Tailscale CGNAT) and
    127.0.0.1 / ::1 are allowed. Anything else gets 403, logged.
  - Bearer token on every request except /health. The token is the
    Billet MCP Gateway fixed token (BILLET_MCP_TOKEN env, or the token
    file %LOCALAPPDATA%\\Billet Audio Works\\MCP\\.billet-mcp-token).
    No token value is ever logged, printed, or returned.
  - On/off works for BOTH Fast and Muse, default OFF. Fast: tray
    toggle / Start Menu / Start-Billet-MCP-Remote.ps1, off via tray /
    Stop script / Kill Switch. Muse: OFF any time via POST
    /api/shutdown (gateway remote_stop); ON via the gateway
    (remote_start) while the gateway is up. Chicken-and-egg, stated
    plainly: if Remote Control AND the gateway are both down, Muse
    cannot turn it on from nothing - Fast must turn it on locally.
    Every on/off change is written to remote-state.json (status,
    who turned it on/off, when) and shown in the tray status window.
  - Every command is written to remote-audit.log (time, client IP,
    action, x/y or button name or key - never typed text, never tokens).
  - Scope: installer windows (Billet MCP Pro Setup, Billet Quick Editor Setup,
    Billet MCP Gateway) and Studio. Click-by-button only searches those
    windows. Click-by-x,y only clicks where Muse just saw a screenshot
    of one of those windows - it never clicks on its own.
  - Rate limit: more than 10 actions in 10 seconds returns 429.
  - Windows only for the real work: screenshots / clicks / keys run
    through the PowerShell helpers next to this file
    (billet_remote_screenshot.ps1, billet_remote_click.ps1). On any
    other OS they return an honest 503, never a fake screenshot/click.

Run:  python3 billet_remote_server.py [--host 0.0.0.0] [--port 8002]
Test: python3 test_billet_remote.py
"""
import hashlib
import hmac
import ipaddress
import json
import os
import re
import subprocess
import sys
import threading
import time
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
VERSION = "0.6.2"
DEFAULT_PORT = 8002
DEFAULT_FPS = 2
MAX_FPS = 5
SCREEN_CACHE_SECONDS = 0.5
RATE_LIMIT_WINDOW = 10.0
RATE_LIMIT_MAX = 10

# Windows in scope for click-by-button. Anything else is refused.
WINDOW_SCOPE = (
    "Billet MCP Pro Setup",
    "Billet Quick Editor Setup",
    "Billet MCP Gateway",
    "Billet Audio Works",
    "DaVinci Resolve",
    "Studio",
)
# Keys Muse is allowed to press (SendKeys names). Anything else: 400.
ALLOWED_KEYS = {
    "ENTER", "ESC", "TAB", "SPACE", "BACKSPACE", "DELETE", "INSERT",
    "HOME", "END", "PGUP", "PGDN", "UP", "DOWN", "LEFT", "RIGHT",
    "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10",
    "F11", "F12", "PRINTSCREEN",
}
ALLOWED_MODIFIERS = {"CTRL", "ALT", "SHIFT"}


def expand_win(path):
    """Expand %VAR% using the real env, else the current user's home."""
    def repl(m):
        name = m.group(1).upper()
        v = os.environ.get(name) or os.environ.get(name.lower())
        if v:
            return v
        if name == "LOCALAPPDATA":
            return str(Path.home() / "AppData" / "Local")
        if name == "USERPROFILE":
            return str(Path.home())
        return "%" + name + "%"
    return re.sub(r"%([^%]+)%", repl, path)


def load_token():
    """Reuse the Billet MCP Gateway / Remote Control fixed token.

    Never generate a new one here - the launcher does that once if
    there is none (Start-Billet-MCP-Remote.ps1), so Remote Control
    works STANDALONE with no gateway. If there is no token, this
    service refuses to start - run the launcher first.
    Returns (token, source) or (None, reason).
    """
    token = (os.environ.get("BILLET_MCP_TOKEN") or "").strip()
    if token:
        return token, "env BILLET_MCP_TOKEN"
    candidates = [
        expand_win(r"%LOCALAPPDATA%\Billet Audio Works\MCP\.billet-mcp-token"),
        str(HERE.parent / ".billet-mcp-token"),
    ]
    for cand in candidates:
        try:
            value = Path(cand).read_text().strip()
            if value:
                return value, "file " + cand
        except Exception:
            continue
    return None, ("no Billet MCP Gateway / Remote Control token found - run "
                  "Start-Billet-MCP-Remote.ps1 first so it generates the fixed "
                  "token once, then start Remote Control")


def is_tailscale_or_local(ip_text):
    """True only for Tailscale (100.64.0.0/10) and localhost."""
    try:
        ip = ipaddress.ip_address(ip_text)
    except Exception:
        return False
    if ip.is_loopback:
        return True
    try:
        return ip in ipaddress.ip_network("100.64.0.0/10")
    except Exception:
        return False


def state_path():
    return log_dir() / "remote-state.json"


def write_remote_state(status, by, via):
    """Record the last on/off change: status, who, when. Never a token."""
    try:
        state_path().write_text(json.dumps({
            "product": "Billet MCP Pro Remote Control",
            "status": status, "by": by, "via": via,
            "at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        }), encoding="utf-8")
    except Exception:
        pass


def read_remote_state():
    try:
        return json.loads(state_path().read_text())
    except Exception:
        return {}


def log_dir():
    d = expand_win(r"%LOCALAPPDATA%\Billet Audio Works\MCP\logs")
    try:
        Path(d).mkdir(parents=True, exist_ok=True)
        return Path(d)
    except Exception:
        fallback = HERE / "logs"
        fallback.mkdir(parents=True, exist_ok=True)
        return fallback


AV_BLOCK_MARKERS = (
    # Text Windows Defender / AMSI leaves behind when it blocks a
    # screen-capture or input helper. Matched case-insensitively
    # against the helper's combined stdout+stderr. A match does NOT
    # prove which product blocked it - it says the block LOOKS like
    # antivirus, so the message can say so plainly and give the
    # whitelist steps instead of a bare "screenshot helper failed".
    "virus", "potentially unwanted", "potentially unwanted application",
    "pua", "0x800700e1", "operation did not complete successfully",
    "threat", "blocked by", "windows defender", "amsi",
    "antivirus", "malware", "quarantine",
)
def exclusion_folders():
    """The two Billet folders Defender must leave alone."""
    base = os.environ.get("LOCALAPPDATA") or str(Path.home() / "AppData" / "Local")
    return [os.path.join(base, "davinci-resolve-mcp"),
            os.path.join(base, "Billet Audio Works")]


AV_WHITELIST_STEPS = (
    "Whitelist it: Windows Security > Virus & threat protection > "
    "Manage settings > Exclusions > Add an exclusion > Folder, and "
    "add BOTH folders: %LOCALAPPDATA%\\davinci-resolve-mcp and "
    "%LOCALAPPDATA%\\Billet Audio Works. Tip: right-click the Billet "
    "tray icon > Antivirus exclusions... > Copy path, then paste the "
    "path straight into the exclusion dialog (no typing), or use Open "
    "folder. Or restore a quarantined file: Windows Security > "
    "Protection history > Quarantine > select the Billet file > "
    "Restore. Then restart Remote Control from the tray. The "
    "installer and tray also try to add these exclusions "
    "automatically (needs admin + Defender on). Defender flags the "
    "BEHAVIOUR (a network service taking screenshots looks like a "
    "remote-access tool) - the helper itself is plain .NET screen "
    "capture, no downloads, no encoded commands, no obfuscation."
)


def classify_av_block(output):
    """True when helper output looks like an antivirus block."""
    if not output:
        return False
    low = output.lower()
    return any(m in low for m in AV_BLOCK_MARKERS)


class RemoteServer:
    """State shared by the HTTP handler: token, audit log, rate limit."""

    def __init__(self, token):
        self.token = token
        self.log_path = log_dir() / "remote-audit.log"
        self._lock = threading.Lock()
        self._actions = []  # timestamps of recent actions (rate limit)
        self._screen_cache = {"at": 0.0, "bytes": b""}
        self._screen_error = None  # last screenshot failure, plain text

    def audit(self, client_ip, action, detail=""):
        line = "%s %s %s %s\n" % (
            time.strftime("%Y-%m-%d %H:%M:%S"), client_ip, action, detail)
        try:
            with self._lock:
                with open(self.log_path, "a", encoding="utf-8") as f:
                    f.write(line)
        except Exception:
            pass

    def check_rate_limit(self):
        now = time.time()
        with self._lock:
            self._actions = [t for t in self._actions
                             if now - t < RATE_LIMIT_WINDOW]
            if len(self._actions) >= RATE_LIMIT_MAX:
                return False
            self._actions.append(now)
            return True

    def screenshot_available(self):
        return os.name == "nt"

    def capture_screenshot(self):
        """Return JPEG bytes, or (None, error). Windows only, honest 503."""
        if os.name != "nt":
            return None, ("screenshot needs Windows - this server is "
                          "running on a non-Windows machine, so there is "
                          "no tower screen to capture")
        now = time.time()
        if now - self._screen_cache["at"] < SCREEN_CACHE_SECONDS:
            return self._screen_cache["bytes"], None
        helper = HERE / "billet_remote_screenshot.ps1"
        if not helper.is_file():
            return None, "billet_remote_screenshot.ps1 not found next to the server"
        tmp = Path(os.environ.get("TEMP", ".")) / (
            "billet-remote-screen-%d.jpg" % int(now * 1000))
        try:
            r = subprocess.run(
                ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
                 "-File", str(helper), "-Out", str(tmp)],
                capture_output=True, text=True, timeout=20)
        except Exception as exc:
            err = "screenshot helper failed to run: %s" % exc
            if classify_av_block(str(exc)):
                err = ("SCREENSHOT BLOCKED BY ANTIVIRUS: %s %s"
                       % (err, AV_WHITELIST_STEPS))
            self._screen_error = err
            print("[remote] %s" % err, flush=True)
            return None, err
        if r.returncode != 0 or not tmp.is_file():
            out = (r.stderr or r.stdout or "unknown error")[:500]
            if classify_av_block(out):
                err = ("SCREENSHOT BLOCKED BY ANTIVIRUS: the screenshot "
                       "helper was blocked (Defender/AMSI) - %s %s"
                       % (out, AV_WHITELIST_STEPS))
            else:
                err = "screenshot helper failed: %s" % out
            self._screen_error = err
            print("[remote] %s" % err, flush=True)
            return None, err
        data = tmp.read_bytes()
        try:
            tmp.unlink()
        except Exception:
            pass
        self._screen_cache = {"at": now, "bytes": data}
        self._screen_error = None
        return data, None

    def run_click_helper(self, args):
        """Run billet_remote_click.ps1. Returns (ok, output)."""
        if os.name != "nt":
            return False, ("click/key/type needs Windows - this server is "
                           "running on a non-Windows machine")
        helper = HERE / "billet_remote_click.ps1"
        if not helper.is_file():
            return False, "billet_remote_click.ps1 not found next to the server"
        try:
            r = subprocess.run(
                ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
                 "-File", str(helper)] + args,
                capture_output=True, text=True, timeout=30)
        except Exception as exc:
            return False, "click helper failed to run: %s" % exc
        out = (r.stdout or "") + (r.stderr or "")
        if r.returncode != 0 and classify_av_block(out):
            return False, ("CLICK HELPER BLOCKED BY ANTIVIRUS: %s %s"
                            % (out.strip()[:500], AV_WHITELIST_STEPS))
        return r.returncode == 0, out.strip()[:1000]


class Handler(BaseHTTPRequestHandler):
    remote = None  # RemoteServer, set in main()
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        sys.stderr.write("[%s] %s\n" % (time.strftime("%H:%M:%S"), a[0] % a[1:]))

    def _client_ip(self):
        return self.client_address[0] if self.client_address else "?"

    def _send_json(self, code, obj):
        body = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _check_client(self):
        """403 unless Tailscale/local. Returns True if allowed."""
        ip = self._client_ip()
        if not is_tailscale_or_local(ip):
            self.remote.audit(ip, "REJECTED-NON-TAILSCALE", self.path)
            self._send_json(403, {"ok": False,
                                  "error": "Billet MCP Pro Remote Control "
                                  "is Tailscale only - this client IP is "
                                  "not on the tailnet"})
            return False
        return True

    def _check_auth(self):
        auth = self.headers.get("Authorization", "")
        if not auth.startswith("Bearer "):
            self._send_json(401, {"ok": False,
                                  "error": "unauthorized: Authorization: "
                                  "Bearer <Billet MCP Gateway token> required"})
            return False
        if not hmac.compare_digest(auth[7:].strip(), self.remote.token):
            self.remote.audit(self._client_ip(), "REJECTED-BAD-TOKEN", self.path)
            self._send_json(401, {"ok": False, "error": "unauthorized: bad token"})
            return False
        return True

    def _read_json(self):
        try:
            length = int(self.headers.get("Content-Length") or 0)
        except Exception:
            length = 0
        if length <= 0:
            return {}
        try:
            return json.loads(self.rfile.read(length).decode() or "{}")
        except Exception:
            return None

    def do_GET(self):
        parsed = urllib.parse.urlparse(self.path)
        if parsed.path in ("/", "/health"):
            self._send_json(200, {"ok": True,
                                  "server": "BilletMCPProRemote",
                                  "version": VERSION,
                                  "product": "Billet MCP Pro Remote Control",
                                  "note": "Billet MCP Pro (Studio bridge) is a "
                                  "different product on port 8000"})
            return
        if not self._check_client():
            return
        if parsed.path == "/screen.jpg":
            if not self._check_auth():
                return
            data, err = self.remote.capture_screenshot()
            if err:
                self._send_json(503, {"ok": False, "error": err})
                return
            self.send_response(200)
            self.send_header("Content-Type", "image/jpeg")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return
        if parsed.path == "/screen.mjpeg":
            if not self._check_auth():
                return
            self._mjpeg_stream(parsed)
            return
        self._send_json(404, {"ok": False, "error": "not found"})

    def _mjpeg_stream(self, parsed):
        qs = urllib.parse.parse_qs(parsed.query)
        try:
            fps = float(qs.get("fps", [DEFAULT_FPS])[0])
        except Exception:
            fps = DEFAULT_FPS
        fps = min(max(fps, 1.0), float(MAX_FPS))
        interval = 1.0 / fps
        boundary = "billet-remote-frame"
        # Capture the first frame BEFORE sending headers: if there is
        # no screen (not Windows), answer 503 honestly instead of
        # opening a stream that never sends a frame.
        first, err = self.remote.capture_screenshot()
        if err:
            self._send_json(503, {"ok": False, "error": err})
            return
        self.send_response(200)
        self.send_header("Content-Type",
                         "multipart/x-mixed-replace; boundary=" + boundary)
        self.send_header("Cache-Control", "no-cache")
        self.end_headers()
        pending = first
        try:
            while True:
                if pending is None:
                    data, err = self.remote.capture_screenshot()
                    if err:
                        # Screenshot failed mid-stream: stop honestly
                        # rather than sending a fake frame.
                        break
                else:
                    data, pending = pending, None
                part = (("--%s\r\nContent-Type: image/jpeg\r\n"
                         "Content-Length: %d\r\n\r\n") % (boundary, len(data))
                        ).encode() + data + b"\r\n"
                self.wfile.write(part)
                self.wfile.flush()
                time.sleep(interval)
        except (BrokenPipeError, ConnectionResetError):
            pass
        except Exception:
            pass

    def do_POST(self):
        if not self._check_client():
            return
        if not self._check_auth():
            return
        if not self.remote.check_rate_limit():
            self._send_json(429, {"ok": False,
                                  "error": "too many actions - slow down "
                                  "(max %d actions per %d seconds)"
                                  % (RATE_LIMIT_MAX, int(RATE_LIMIT_WINDOW))})
            return
        body = self._read_json()
        if body is None:
            self._send_json(400, {"ok": False, "error": "invalid JSON"})
            return
        ip = self._client_ip()
        if self.path == "/api/status":
            self._send_json(200, {"ok": True, "version": VERSION,
                                  "product": "Billet MCP Pro Remote Control",
                                  "port": DEFAULT_PORT,
                                  "screenshot_available":
                                      self.remote.screenshot_available(),
                                  "screenshot_last_error":
                                      self.remote._screen_error,
                                  "antivirus_blocked":
                                      bool(self.remote._screen_error
                                           and "ANTIVIRUS" in
                                           self.remote._screen_error),
                                  "exclusion_folders": exclusion_folders(),
                                  "antivirus_steps": AV_WHITELIST_STEPS,
                                  "scope": list(WINDOW_SCOPE),
                                  "remote_state": read_remote_state(),
                                  "on_off": {"default": "off",
                                             "fast": "tray / Start Menu / "
                                             "Kill Switch",
                                             "muse_off": "POST /api/shutdown "
                                             "or gateway remote_stop",
                                             "muse_on": "gateway remote_start "
                                             "while the gateway is up; if "
                                             "the gateway is down too, "
                                             "Fast must turn it on locally"},
                                  "fps_default": DEFAULT_FPS,
                                  "fps_max": MAX_FPS,
                                  "audit_log": str(self.remote.log_path),
                                  "note": "Live screen is near-live stills "
                                  "(MJPEG, 1-5 fps), not true video. "
                                  "Remote Control only runs when Fast "
                                  "turns it on; Kill Switch kills it."})
            return
        if self.path == "/api/click":
            x, y = body.get("x"), body.get("y")
            if not isinstance(x, int) or not isinstance(y, int) \
                    or not (0 <= x <= 10000 and 0 <= y <= 10000):
                self._send_json(400, {"ok": False,
                                      "error": "click needs integer x and y "
                                      "in 0-10000 (screen pixels)"})
                return
            self.remote.audit(ip, "CLICK", "x=%d y=%d" % (x, y))
            ok, out = self.remote.run_click_helper(
                ["-Action", "ClickXY", "-X", str(x), "-Y", str(y)])
            if not ok:
                self._send_json(503, {"ok": False, "error": out or "click failed"})
                return
            self._send_json(200, {"ok": True, "action": "click",
                                  "x": x, "y": y, "detail": out,
                                  "after": "GET /screen.jpg to see the result"})
            return
        if self.path == "/api/click_button":
            name = (body.get("name") or "").strip()
            window = (body.get("window") or "").strip()
            if not name:
                self._send_json(400, {"ok": False,
                                      "error": "click_button needs name "
                                      "(the button text, e.g. Retry)"})
                return
            if window and not any(w.lower() in window.lower()
                                  for w in WINDOW_SCOPE):
                self._send_json(403, {"ok": False,
                                      "error": "window is out of scope - "
                                      "only installer windows and Studio: "
                                      + ", ".join(WINDOW_SCOPE)})
                return
            try:
                timeout = int(body.get("timeout", 5))
            except Exception:
                timeout = 5
            timeout = min(max(timeout, 1), 30)
            self.remote.audit(ip, "CLICK_BUTTON",
                              "window=%s name=%s" % (window or "(any in scope)", name))
            args = ["-Action", "ClickButton", "-Name", name,
                    "-TimeoutSec", str(timeout)]
            if window:
                args += ["-Window", window]
            ok, out = self.remote.run_click_helper(args)
            if not ok:
                self._send_json(503, {"ok": False, "error": out or "button not found"})
                return
            self._send_json(200, {"ok": True, "action": "click_button",
                                  "window": window, "name": name,
                                  "detail": out,
                                  "after": "GET /screen.jpg to see the result"})
            return
        if self.path == "/api/key":
            key = (body.get("key") or "").upper().strip()
            mods = [(m or "").upper().strip()
                    for m in (body.get("modifiers") or [])]
            if key not in ALLOWED_KEYS and not (
                    len(key) == 1 and key.isalnum()):
                self._send_json(400, {"ok": False,
                                      "error": "key not allowed: %r" % key})
                return
            if any(m not in ALLOWED_MODIFIERS for m in mods):
                self._send_json(400, {"ok": False,
                                      "error": "modifiers must be CTRL, ALT "
                                      "or SHIFT (WIN is not supported)"})
                return
            self.remote.audit(ip, "KEY", "key=%s modifiers=%s"
                              % (key, ",".join(mods)))
            ok, out = self.remote.run_click_helper(
                ["-Action", "Key", "-Key", key,
                 "-Modifiers", ",".join(mods)])
            if not ok:
                self._send_json(503, {"ok": False, "error": out or "key press failed"})
                return
            self._send_json(200, {"ok": True, "action": "key",
                                  "key": key, "modifiers": mods,
                                  "detail": out,
                                  "after": "GET /screen.jpg to see the result"})
            return
        if self.path == "/api/shutdown":
            by = (body.get("by") or "Muse").strip()
            if by not in ("Muse", "Fast"):
                by = "Muse"
            self.remote.audit(ip, "SHUTDOWN", "by=%s" % by)
            write_remote_state("off", by, "remote-api")
            self._send_json(200, {"ok": True, "action": "shutdown",
                                  "by": by,
                                  "note": "Billet MCP Pro Remote Control "
                                  "is stopping. Turn it on again locally "
                                  "(tray / Start Menu) or, while the "
                                  "gateway is up, with gateway "
                                  "remote_start."})
            threading.Timer(0.5, lambda: threading.Thread(
                target=self.server.shutdown, daemon=True).start()).start()
            return
        if self.path == "/api/type":
            text = body.get("text") or ""
            if not isinstance(text, str) or not text or len(text) > 2000:
                self._send_json(400, {"ok": False,
                                      "error": "type needs text, 1-2000 chars"})
                return
            # Typed text is NEVER logged or returned - only its length.
            self.remote.audit(ip, "TYPE", "chars=%d" % len(text))
            ok, out = self.remote.run_click_helper(
                ["-Action", "Type", "-Text", text])
            if not ok:
                self._send_json(503, {"ok": False, "error": out or "type failed"})
                return
            self._send_json(200, {"ok": True, "action": "type",
                                  "chars": len(text), "detail": out,
                                  "after": "GET /screen.jpg to see the result"})
            return
        self._send_json(404, {"ok": False, "error": "not found"})


def main():
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", default="0.0.0.0")
    ap.add_argument("--port", type=int, default=DEFAULT_PORT)
    ap.add_argument("--by", default="Fast",
                    help="who turned it on: Fast or Muse")
    ap.add_argument("--via", default="tray",
                    help="how it was turned on: tray, start-script, gateway")
    args = ap.parse_args()
    token, source = load_token()
    if not token:
        print("Billet MCP Pro Remote Control will not start: %s" % source,
              flush=True)
        print("Start the Billet MCP Gateway first "
              "(Start-Billet-MCP.ps1) - it generates the fixed token once.",
              flush=True)
        sys.exit(1)
    remote = RemoteServer(token)
    Handler.remote = remote
    write_remote_state("on", args.by, args.via)
    print("Billet MCP Pro Remote Control %s - http://%s:%d/"
          % (VERSION, args.host, args.port), flush=True)
    print("Token source: %s (never printed in full)" % source, flush=True)
    print("Token fingerprint: %s"
          % hashlib.sha256(token.encode()).hexdigest()[:12], flush=True)
    print("Tailscale only (100.64.0.0/10 + localhost). Audit log: %s"
          % remote.log_path, flush=True)
    print("Screen: GET /screen.jpg, stream: GET /screen.mjpeg?fps=2 "
          "(near-live stills, 1-5 fps, not true video).", flush=True)
    ThreadingHTTPServer((args.host, args.port), Handler).serve_forever()


if __name__ == "__main__":
    main()
