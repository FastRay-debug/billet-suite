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
  - Scope (v0.6.3, now enforced by this server, not just promised):
    by default clicks, keys and typing only work in the listed windows
    (WINDOW_SCOPE). A click at x,y is refused unless the window under
    that point is in scope; a key or typed text is refused unless the
    window in front is in scope. The owner of the PC can turn that off
    with "allow_remote_anywhere": true in billet_mcp_local.json - then
    the agent can click and type anywhere on the screen, and /api/status
    says so in plain words.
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
for _p in (HERE, HERE.parent):
    if str(_p) not in sys.path:
        sys.path.insert(0, str(_p))
try:
    import billet_platform as BP
except Exception:                 # Remote Control copied on its own, without the gateway next to it
    BP = None
ON_MAC = bool(BP and BP.IS_MAC)
if ON_MAC:
    import billet_remote_mac as MAC
VERSION = "0.9.0"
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
if ON_MAC:
    ALLOWED_MODIFIERS = ALLOWED_MODIFIERS | {"CMD"}      # Command, for Mac shortcuts (CMD+S, CMD+Z...)
    ALLOWED_KEYS = ALLOWED_KEYS - {"PRINTSCREEN"}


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
    if ON_MAC:
        candidates.insert(0, str(BP.mcp_dir() / ".billet-mcp-token"))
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
    """True only for Tailscale (100.64.0.0/10, fd7a:115c:a1e0::/48) and localhost."""
    try:
        ip = ipaddress.ip_address(str(ip_text).split("%")[0])
        if getattr(ip, "ipv4_mapped", None):
            ip = ip.ipv4_mapped
    except Exception:
        return False
    if ip.is_loopback:
        return True
    try:
        return any(ip in ipaddress.ip_network(n) for n in ("100.64.0.0/10", "fd7a:115c:a1e0::/48"))
    except Exception:
        return False


LOCAL_SETTINGS = r"%LOCALAPPDATA%\Billet Audio Works\MCP\billet_mcp_local.json"


def remote_anywhere(path=None):
    """True only when the owner of this PC turned on whole-screen control."""
    try:
        if path is None:
            if ON_MAC:
                path = str(BP.mcp_dir() / "billet_mcp_local.json")
            else:
                base = os.environ.get("LOCALAPPDATA") or str(Path.home() / "AppData" / "Local")
                path = os.path.join(base, "Billet Audio Works", "MCP", "billet_mcp_local.json")
        data = json.loads(Path(path).read_text(encoding="utf-8-sig"))
        return isinstance(data, dict) and data.get("allow_remote_anywhere") is True
    except Exception:
        return False


def _title_of(hwnd):
    import ctypes
    u = ctypes.windll.user32
    root = u.GetAncestor(hwnd, 2) or hwnd            # GA_ROOT: the top-level window, not a button inside it
    n = u.GetWindowTextLengthW(root)
    buf = ctypes.create_unicode_buffer(n + 2)
    u.GetWindowTextW(root, buf, n + 2)
    return buf.value


def window_title_at(x, y):
    """Title of the top-level window under a screen point. None when it cannot be told
    (not Windows, or the call failed) - callers treat None as out of scope."""
    if ON_MAC:
        return MAC.window_title_at(x, y)
    if os.name != "nt":
        return None
    try:
        import ctypes
        from ctypes import wintypes
        u = ctypes.windll.user32
        u.WindowFromPoint.restype = wintypes.HWND
        u.WindowFromPoint.argtypes = [wintypes.POINT]
        u.GetAncestor.restype = wintypes.HWND
        u.GetAncestor.argtypes = [wintypes.HWND, wintypes.UINT]
        hwnd = u.WindowFromPoint(wintypes.POINT(int(x), int(y)))
        return _title_of(hwnd) if hwnd else ""
    except Exception:
        return None


def foreground_title():
    """Title of the window in front (the one that would receive keys)."""
    if ON_MAC:
        return MAC.foreground_title()
    if os.name != "nt":
        return None
    try:
        import ctypes
        from ctypes import wintypes
        u = ctypes.windll.user32
        u.GetForegroundWindow.restype = wintypes.HWND
        u.GetAncestor.restype = wintypes.HWND
        u.GetAncestor.argtypes = [wintypes.HWND, wintypes.UINT]
        hwnd = u.GetForegroundWindow()
        return _title_of(hwnd) if hwnd else ""
    except Exception:
        return None


ON_WINDOWS = os.name == "nt"


def _dpi_aware():
    """Real pixels, the same ones the screenshot and click helpers use (see their DPI line)."""
    if not ON_WINDOWS:
        return
    try:
        import ctypes
        ctypes.windll.user32.SetProcessDPIAware()
    except Exception:
        pass


_dpi_aware()


def in_scope(title):
    return bool(title) and any(w.lower() in title.lower() for w in WINDOW_SCOPE)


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
    d = str(BP.mcp_dir() / "logs") if ON_MAC else expand_win(r"%LOCALAPPDATA%\Billet Audio Works\MCP\logs")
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

    def screen_seen(self, client_ip, kind):
        """Tell the menu-bar app the screen is being looked at right now (it shows a red indicator
        while this is fresh). Who, what kind, when - never a picture, never a token."""
        try:
            (log_dir() / "screen-activity.json").write_text(json.dumps({
                "at": time.time(), "ip": client_ip, "kind": kind,
                "scope": "whole screen" if remote_anywhere() else "allowed windows only"}))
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
        if ON_MAC:
            return MAC.AVAILABLE and MAC.permissions()["screen_recording"]
        return os.name == "nt"

    def capture_screenshot(self):
        """Return JPEG bytes, or (None, error). Windows or Mac, honest 503 elsewhere."""
        if ON_MAC:
            now = time.time()
            whole = remote_anywhere()
            if now - self._screen_cache["at"] < SCREEN_CACHE_SECONDS and self._screen_cache.get("whole") == whole:
                return self._screen_cache["bytes"], None
            # 0.9.0: the picture follows the same scope as clicks and keys. Unless the owner allowed
            # the whole screen, only the allowed windows are visible; the rest is black.
            data, err = MAC.screenshot_jpeg(None if whole else in_scope)
            self._screen_error = err
            if err:
                return None, err
            self._screen_cache = {"at": now, "bytes": data, "whole": whole}
            return data, None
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
        """Run billet_remote_click.ps1 (Windows) or the Mac equivalent. Returns (ok, output)."""
        if ON_MAC:
            return self._mac_action(args)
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


    def _mac_action(self, args):
        """The same -Action arguments the Windows helper takes, done on a Mac."""
        a = {args[i].lstrip("-").lower(): args[i + 1] for i in range(0, len(args) - 1, 2)}
        try:
            act = a.get("action", "")
            if act == "ClickXY":
                return MAC.click(int(a["x"]), int(a["y"]))
            if act == "Key":
                mods = [m for m in (a.get("modifiers") or "").split(",") if m]
                return MAC.key(a["key"], mods)
            if act == "Type":
                return MAC.type_text(a["text"])
            if act == "ClickButton":
                return MAC.click_button(a["name"], a.get("window", ""), int(a.get("timeoutsec", 5)))
            return False, "unknown action %s" % act
        except Exception as exc:
            return False, "Mac action failed: %s" % exc


class Handler(BaseHTTPRequestHandler):
    remote = None  # RemoteServer, set in main()
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        ip = self.client_address[0] if self.client_address else "?"
        sys.stderr.write("[%s] %s %s\n" % (time.strftime("%H:%M:%S"), ip, a[0] % a[1:]))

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
            self.close_connection = True
            self.remote.audit(ip, "REJECTED-NON-TAILSCALE", self.path)
            self._send_json(403, {"ok": False,
                                  "error": "Billet MCP Pro Remote Control "
                                  "is Tailscale only - this client IP is "
                                  "not on the tailnet"})
            return False
        return True

    def _check_auth(self):
        auth = self.headers.get("Authorization", "")
        self.close_connection = True       # on a refusal the request body is left unread
        if not auth.startswith("Bearer "):
            self._send_json(401, {"ok": False,
                                  "error": "unauthorized: Authorization: "
                                  "Bearer <Billet MCP Gateway token> required"})
            return False
        if not hmac.compare_digest(auth[7:].strip(), self.remote.token):
            self.remote.audit(self._client_ip(), "REJECTED-BAD-TOKEN", self.path)
            self._send_json(401, {"ok": False, "error": "unauthorized: bad token"})
            return False
        self.close_connection = False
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

    def _scope_ok(self, title, what):
        """Enforce the window scope unless the owner allowed the whole screen."""
        if remote_anywhere():
            return True
        if title is None and not ON_WINDOWS and not ON_MAC:
            return True     # no screen here at all: the helper answers with an honest 503
        if in_scope(title):
            return True
        self.remote.audit(self._client_ip(), "REFUSED-OUT-OF-SCOPE", what)
        self._send_json(403, {"ok": False,
                              "error": "out of scope: %s. Remote Control on this PC only "
                              "works in these windows: %s. The owner can allow the whole "
                              "screen with allow_remote_anywhere in billet_mcp_local.json."
                              % (("the window there is '%s'" % title[:80]) if title else
                                 "could not tell which window that is", ", ".join(WINDOW_SCOPE))})
        return False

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
            ip = self._client_ip()
            self.remote.audit(ip, "SCREENSHOT" if not err else "SCREENSHOT-FAILED",
                              ("whole screen" if remote_anywhere() else "allowed windows only")
                              + ("" if not err else " - " + str(err)[:120]))
            if err:
                self._send_json(503, {"ok": False, "error": err})
                return
            self.remote.screen_seen(ip, "screenshot")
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
        ip = self._client_ip()
        self.remote.audit(ip, "STREAM-START", "fps=%g %s" % (fps, "whole screen" if remote_anywhere()
                                                          else "allowed windows only"))
        self.send_response(200)
        self.send_header("Content-Type",
                         "multipart/x-mixed-replace; boundary=" + boundary)
        self.send_header("Cache-Control", "no-cache")
        self.end_headers()
        pending = first
        frames = 0
        started = time.time()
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
                frames += 1
                self.remote.screen_seen(ip, "live stream")
                time.sleep(interval)
        except (BrokenPipeError, ConnectionResetError):
            pass
        except Exception:
            pass
        self.remote.audit(ip, "STREAM-END", "%d frames, %ds" % (frames, int(time.time() - started)))

    def do_POST(self):
        if not self._check_client():
            return
        if not self._check_auth():
            return
        if not self.remote.check_rate_limit():
            self.close_connection = True   # the request body is left unread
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
                                  "platform": "mac" if ON_MAC else ("windows" if ON_WINDOWS else "other"),
                                  "mac_permissions": MAC.permissions() if ON_MAC else None,
                                  "scope_mode": ("WHOLE SCREEN: the owner turned on "
                                                 "allow_remote_anywhere, so clicks, keys and "
                                                 "typing work in any window") if remote_anywhere()
                                  else ("listed windows only (enforced); on a Mac the screenshot shows "
                                        "only those windows too, the rest is black" if ON_MAC
                                        else "listed windows only (enforced)"),
                                  "remote_state": read_remote_state(),
                                  "on_off": {"default": "off",
                                             "fast": ("the Billet menu (menu bar)" if ON_MAC else
                                                      "tray / Start Menu / Kill Switch"),
                                             "muse_off": "POST /api/shutdown "
                                             "or gateway remote_stop",
                                             "muse_on": "gateway remote_start "
                                             "while the gateway is up; if "
                                             "the gateway is down too, "
                                             "the owner must turn it on locally"},
                                  "fps_default": DEFAULT_FPS,
                                  "fps_max": MAX_FPS,
                                  "audit_log": str(self.remote.log_path),
                                  "note": "Live screen is near-live stills "
                                  "(MJPEG, 1-5 fps), not true video. "
                                  "Remote Control only runs when the owner "
                                  + ("turns it on in the Billet menu." if ON_MAC else
                                     "turns it on; Kill Switch kills it.")})
            return
        if self.path == "/api/click":
            x, y = body.get("x"), body.get("y")
            if not isinstance(x, int) or not isinstance(y, int) \
                    or not (0 <= x <= 10000 and 0 <= y <= 10000):
                self._send_json(400, {"ok": False,
                                      "error": "click needs integer x and y "
                                      "in 0-10000 (screen pixels)"})
                return
            if not self._scope_ok(window_title_at(x, y) if not remote_anywhere() else "", "click x=%d y=%d" % (x, y)):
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
                                      "error": "modifiers must be "
                                      + ("CMD, CTRL, ALT (Option) or SHIFT" if ON_MAC else
                                         "CTRL, ALT or SHIFT (WIN is not supported)")})
                return
            if not self._scope_ok(foreground_title() if not remote_anywhere() else "", "key=%s" % key):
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
                                  + ("(the Billet menu) " if ON_MAC else "(tray / Start Menu) ")
                                  + "or, while the gateway is up, with gateway remote_start."})
            threading.Timer(0.5, lambda: threading.Thread(
                target=self.server.shutdown, daemon=True).start()).start()
            return
        if self.path == "/api/type":
            text = body.get("text") or ""
            if not isinstance(text, str) or not text or len(text) > 2000:
                self._send_json(400, {"ok": False,
                                      "error": "type needs text, 1-2000 chars"})
                return
            if not self._scope_ok(foreground_title() if not remote_anywhere() else "", "type chars=%d" % len(text)):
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
    ap.add_argument("--host", default="tailnet" if ON_MAC else "0.0.0.0")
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
              + ("(the Billet menu-bar app)" if ON_MAC else "(Start-Billet-MCP.ps1)")
              + " - it generates the fixed token once.",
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
    print("Scope: %s" % ("WHOLE SCREEN (owner turned on allow_remote_anywhere)" if remote_anywhere()
                         else "listed windows only, enforced: " + ", ".join(WINDOW_SCOPE)), flush=True)
    print("Screen: GET /screen.jpg, stream: GET /screen.mjpeg?fps=2 "
          "(near-live stills, 1-5 fps, not true video).", flush=True)
    if args.host == "tailnet":
        import billet_listen
        billet_listen.serve(Handler, args.port, args.host)
    else:
        ThreadingHTTPServer((args.host, args.port), Handler).serve_forever()


if __name__ == "__main__":
    main()
