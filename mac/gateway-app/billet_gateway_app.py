"""Billet MCP Gateway for Mac - the menu-bar app.

One app does everything on the Mac:
  * double-click it: a gauge icon appears in the menu bar and the gateway starts (port 8001),
  * the menu turns Remote Control (port 8002) on and off, sets how much the agent may do,
    copies the connection details for the agent, opens the two macOS permission pages,
    shows which apps were found, runs a self-test, and cleans up / uninstalls,
  * the same app binary, started with --run-gateway / --run-remote, IS the gateway and
    Remote Control (so nothing needs Python installed on the Mac),
  * --selftest runs the checks without a menu and prints a report (used by the build).

Files live in ~/Library/Application Support/Billet Audio Works/MCP (token, logs, settings).
"""
import json
import os
import re
import secrets
import shutil
import signal
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

APP_NAME = "Billet MCP Gateway"
BUNDLE_ID = "com.billetaudioworks.mcpgateway"
VERSION = "0.9.0"
GATEWAY_PORT, REMOTE_PORT, STUDIO_PORT = 8001, 8002, 8000
STUDIO_BRIDGE_VERSION = "5.14.48"          # davinci-resolve-mcp (MIT), bundled


# ------------------------------------------------------------------ where things are
def resources():
    """The gateway source shipped inside the app (or the repo, when run from source)."""
    if getattr(sys, "frozen", False):
        return Path(getattr(sys, "_MEIPASS", Path(sys.executable).parent))
    return Path(__file__).resolve().parents[2]


GATEWAY_DIR = resources() / "gateway"
# the davinci-resolve-mcp package (read-only in the app) and its Python packages (mcp, pydantic, uvicorn ...)
STUDIO_SRC = Path(os.environ.get("BILLET_STUDIO_SRC") or resources() / "studio-bridge")
STUDIO_LIBS = Path(os.environ.get("BILLET_STUDIO_LIBS") or resources() / "studio-libs")
sys.path.insert(0, str(GATEWAY_DIR))
sys.path.insert(0, str(GATEWAY_DIR / "remote"))
import billet_platform as BP  # noqa: E402


def mcp_dir():
    d = BP.mcp_dir()
    d.mkdir(parents=True, exist_ok=True)
    return d


def logs_dir():
    d = mcp_dir() / "logs"
    d.mkdir(parents=True, exist_ok=True)
    return d


TOKEN_FILE_NAME = ".billet-mcp-token"
LOCAL_SETTINGS_NAME = "billet_mcp_local.json"
LAUNCH_AGENT = Path.home() / "Library" / "LaunchAgents" / (BUNDLE_ID + ".plist")


KEYCHAIN_SERVICE = BUNDLE_ID + ".token"     # login Keychain item that holds this Mac's gateway token
KEYCHAIN_ACCOUNT = "billet-mcp-gateway"
SECURITY = "/usr/bin/security"
_token_cache = {"value": None}


def _keychain_read():
    try:
        r = subprocess.run([SECURITY, "find-generic-password", "-s", KEYCHAIN_SERVICE, "-a", KEYCHAIN_ACCOUNT, "-w"],
                           capture_output=True, text=True, timeout=15)
        t = r.stdout.strip()
        return t if r.returncode == 0 and len(t) >= 32 else None
    except Exception:
        return None


def _keychain_write(value):
    """Store the token in the login Keychain. The value goes to 'security' on its standard input,
    never on a command line (so no other program can read it from the process list)."""
    if not re.fullmatch(r"[0-9a-f]{32,128}", value):
        raise ValueError("token must be hex")
    cmd = 'add-generic-password -U -s "%s" -a "%s" -l "Billet MCP Gateway token" -w %s\n' % (
        KEYCHAIN_SERVICE, KEYCHAIN_ACCOUNT, value)
    r = subprocess.run([SECURITY, "-i"], input=cmd, capture_output=True, text=True, timeout=15)
    return _keychain_read() == value


def _keychain_delete():
    try:
        r = subprocess.run([SECURITY, "delete-generic-password", "-s", KEYCHAIN_SERVICE, "-a", KEYCHAIN_ACCOUNT],
                           capture_output=True, text=True, timeout=15)
        return r.returncode == 0
    except Exception:
        return False


def _token_file():
    return mcp_dir() / TOKEN_FILE_NAME


def token_store():
    """Where the token lives right now: 'Keychain' or 'file' (only if the Keychain refused)."""
    return "Keychain" if _keychain_read() else ("file" if _token_file().exists() else "none")


def token():
    """This Mac's own gateway token: random (256 bits), made on first run, kept in the login Keychain.
    Each install makes its own; nothing is shared between Macs. 0.8.0 kept it in a file: that file
    is moved into the Keychain once and deleted."""
    if _token_cache["value"]:
        return _token_cache["value"]
    t = _keychain_read()
    f = _token_file()
    if not t:
        old = None
        try:
            old = f.read_text().strip()
        except OSError:
            pass
        t = old if old and re.fullmatch(r"[0-9a-f]{32,128}", old) else secrets.token_hex(32)
        if not _keychain_write(t):
            # Keychain locked or refused (rare: a headless session). Keep a user-only file instead.
            f.write_text(t)
            os.chmod(f, 0o600)
            _token_cache["value"] = t
            return t
    if t and f.exists():
        try:
            f.unlink()                       # the Keychain is the only copy now
        except OSError:
            pass
    _token_cache["value"] = t
    return t


def rotate_token():
    """Make a new token and revoke the old one: every agent holding the old token is locked out as soon
    as the services restart. Returns the new token's fingerprint (never the token itself)."""
    t = secrets.token_hex(32)
    if not _keychain_write(t):
        f = _token_file()
        f.write_text(t)
        os.chmod(f, 0o600)
    _token_cache["value"] = t
    return token_fingerprint(t)


def token_fingerprint(t=None):
    import hashlib
    return hashlib.sha256((t or token()).encode()).hexdigest()[:12]


def read_local():
    try:
        d = json.loads((mcp_dir() / LOCAL_SETTINGS_NAME).read_text(encoding="utf-8-sig"))
        return d if isinstance(d, dict) else {}
    except Exception:
        return {}


def write_local(d):
    (mcp_dir() / LOCAL_SETTINGS_NAME).write_text(json.dumps(d, indent=2))


FULL_SWITCHES = ("allow_code_write", "allow_launch_switches", "allow_remote_anywhere")


def full_control():
    d = read_local()
    return all(d.get(k) is True for k in FULL_SWITCHES)


def set_full_control(on):
    d = read_local()
    for k in FULL_SWITCHES:
        d[k] = bool(on)
    write_local(d)


# ------------------------------------------------------------------ the services
def child_argv(role, port):
    if getattr(sys, "frozen", False):
        base = [sys.executable, "--run-" + role]
    else:
        base = [sys.executable, os.path.abspath(__file__), "--run-" + role]
    # 0.9.0: never every network. "tailnet" = this Mac (127.0.0.1, ::1) + its Tailscale addresses only.
    # The Resolve server is a third-party program that takes one address, so it listens on 127.0.0.1
    # and the app forwards this Mac's Tailscale addresses to it (see --run-studio).
    if role == "gateway":
        return base + ["--host", "tailnet", "--port", str(port)]
    if role == "studio":
        return base + ["--transport", "streamable-http", "--host", "127.0.0.1", "--port", str(port)]
    return base + ["--host", "tailnet", "--port", str(port), "--by", "Owner", "--via", "menu"]


def health(port, timeout=2):
    try:
        with urllib.request.urlopen("http://127.0.0.1:%d/health" % port, timeout=timeout) as r:
            return json.loads(r.read().decode() or "{}")
    except Exception:
        return None


def answering(port, timeout=2):
    """True when something speaks HTTP on this port (a 401/404 counts: it is up)."""
    if health(port, timeout):
        return True
    try:
        urllib.request.urlopen("http://127.0.0.1:%d/mcp" % port, timeout=timeout)
        return True
    except urllib.error.HTTPError:
        return True
    except Exception:
        return False


def studio_env(extra=None):
    """Environment for the bundled DaVinci Resolve server: same fixed token, its state and log
    in the Billet folder (never inside the app), no self-update (the app is updated as a whole)."""
    env = {"DAVINCI_MCP_TOKEN": token(),
           "DAVINCI_RESOLVE_MCP_STATE_DIR": str(mcp_dir() / "studio-state"),
           "RESOLVE_MCP_LOG_FILE": str(logs_dir() / "studio-bridge.log"),
           "DAVINCI_RESOLVE_MCP_UPDATE_CHECK": "0", "DAVINCI_RESOLVE_MCP_UPDATE_MODE": "never"}
    env.update(extra or {})
    return env


def pids_on_port(port):
    try:
        r = subprocess.run(["/usr/sbin/lsof", "-nP", "-iTCP:%d" % port, "-sTCP:LISTEN", "-t"],
                           capture_output=True, text=True, timeout=10)
        return [int(x) for x in r.stdout.split()]
    except Exception:
        return []


def is_ours(pid):
    try:
        r = subprocess.run(["/bin/ps", "-p", str(pid), "-o", "command="], capture_output=True, text=True, timeout=5)
        return any(f in r.stdout for f in ("--run-gateway", "--run-remote", "--run-studio"))
    except Exception:
        return False


def stop_port(port):
    """Stop the Billet service on this port (only ours: never someone else's program)."""
    stopped = []
    for pid in pids_on_port(port):
        if is_ours(pid):
            try:
                os.kill(pid, signal.SIGTERM)
                stopped.append(pid)
            except OSError:
                pass
    for _ in range(30):
        if not pids_on_port(port):
            break
        time.sleep(0.2)
    return stopped


def start(role, port=None, extra_env=None):
    port = port or {"gateway": GATEWAY_PORT, "remote": REMOTE_PORT, "studio": STUDIO_PORT}[role]
    if (answering(port) if role == "studio" else health(port)):
        return True, "already running"
    env = dict(os.environ, BILLET_MCP_TOKEN=token(), DAVINCI_MCP_TOKEN=token())
    if role == "studio":
        env.update(studio_env())
    env.update(extra_env or {})
    name = {"gateway": "billet-mcp-server", "remote": "remote-server", "studio": "studio-bridge-console"}[role]
    out = open(logs_dir() / (name + "-out.log"), "ab")
    err = open(logs_dir() / (name + "-err.log"), "ab")
    subprocess.Popen(child_argv(role, port), env=env, stdin=subprocess.DEVNULL, stdout=out, stderr=err,
                     start_new_session=True, close_fds=True)
    for _ in range(400 if role == "studio" else 60):          # the Resolve server takes a few seconds to load
        if role == "studio" and answering(port):
            return True, "started"
        h = health(port) if role != "studio" else None
        if h:
            return True, "started (version %s)" % h.get("version", "?")
        time.sleep(0.25)
    return False, "did not answer on port %d in time - see %s" % (port, logs_dir() / (name + "-err.log"))


def tailscale_ip():
    """This Mac's Tailscale address (100.64.0.0/10), read from the network interfaces."""
    try:
        r = subprocess.run(["/sbin/ifconfig"], capture_output=True, text=True, timeout=5)
        for ip in re.findall(r"inet (100\.\d+\.\d+\.\d+)", r.stdout):
            a, b = int(ip.split(".")[0]), int(ip.split(".")[1])
            if a == 100 and 64 <= b <= 127:
                return ip
    except Exception:
        pass
    return None


def mcp_call(port, method, params=None, tok=None, timeout=60):
    body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": method, "params": params or {}}).encode()
    req = urllib.request.Request("http://127.0.0.1:%d/mcp" % port, data=body, method="POST",
                                 headers={"Content-Type": "application/json", "Accept": "application/json",
                                          "Authorization": "Bearer " + (tok or token())})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read().decode())


def tool(port, name, args=None, tok=None, timeout=120):
    res = mcp_call(port, "tools/call", {"name": name, "arguments": args or {}}, tok, timeout)
    content = (res.get("result") or {}).get("content") or [{}]
    try:
        return json.loads(content[0].get("text") or "{}")
    except Exception:
        return {"raw": content}


def studio_runtime_dir():
    """The Resolve server writes logs and settings next to its own files, and the app must
    stay unchanged (its signature covers every file), so it runs from a copy in the Billet folder.
    Made once per version; an old copy is replaced."""
    dst = mcp_dir() / "studio-bridge" / STUDIO_BRIDGE_VERSION
    marker = dst / ".billet-copied"
    if not marker.exists():
        parent = dst.parent
        if parent.exists():
            for old in parent.iterdir():
                if old.name != STUDIO_BRIDGE_VERSION:
                    shutil.rmtree(old, ignore_errors=True)
        shutil.rmtree(dst, ignore_errors=True)
        shutil.copytree(STUDIO_SRC, dst, symlinks=False)
        marker.write_text(VERSION)
    return dst


# ------------------------------------------------------------------ Adobe set-up (Mac)
PREMIERE_PANEL_ID = "com.billetaudioworks.premiere"


def setup_adobe():
    """Copy the Billet Premiere panel into Adobe's CEP folder and let unsigned panels load
    (PlayerDebugMode for CEP 9-12), as the Windows installer does. After Effects and Photoshop
    need nothing copied: the gateway hands them the bridge scripts directly."""
    done = []
    src = GATEWAY_DIR / "bridges" / "premiere" / "BilletPremierePanel"
    dst = Path.home() / "Library" / "Application Support" / "Adobe" / "CEP" / "extensions" / PREMIERE_PANEL_ID
    if src.is_dir():
        shutil.rmtree(dst, ignore_errors=True)
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copytree(src, dst)
        jsx = GATEWAY_DIR / "bridges" / "premiere" / "billet_premiere_bridge.jsx"
        if jsx.exists():
            (dst / "jsx").mkdir(exist_ok=True)
            shutil.copy2(jsx, dst / "jsx" / jsx.name)
        done.append("Premiere panel copied to " + str(dst))
    for n in (9, 10, 11, 12):
        subprocess.run(["/usr/bin/defaults", "write", "com.adobe.CSXS.%d" % n, "PlayerDebugMode", "1"], capture_output=True)
    done.append("unsigned Adobe panels allowed (PlayerDebugMode, CEP 9-12)")
    (mcp_dir() / "jobs").mkdir(parents=True, exist_ok=True)
    return done


def remove_adobe_setup():
    dst = Path.home() / "Library" / "Application Support" / "Adobe" / "CEP" / "extensions" / PREMIERE_PANEL_ID
    out = []
    if dst.exists():
        shutil.rmtree(dst, ignore_errors=True)
        out.append("removed the Billet Premiere panel")
    return out


# ------------------------------------------------------------------ clean up / uninstall
def cleanup_leftovers():
    """Old logs, finished jobs, stray Billet processes from an earlier run or a crash."""
    removed = []
    for port in (GATEWAY_PORT, REMOTE_PORT, STUDIO_PORT):
        h = health(port) if port != STUDIO_PORT else (True if answering(port) else None)
        if h is None:
            for pid in pids_on_port(port):
                if is_ours(pid):
                    os.kill(pid, signal.SIGKILL)
                    removed.append("stuck Billet process %d" % pid)
    cutoff = time.time() - 14 * 86400
    for d in (logs_dir(), mcp_dir() / "jobs", mcp_dir() / "outputs"):
        if d.is_dir():
            for f in d.rglob("*"):
                try:
                    if f.is_file() and f.stat().st_mtime < cutoff:
                        f.unlink()
                        removed.append(str(f))
                except OSError:
                    pass
    for f in mcp_dir().glob("*.tmp"):
        f.unlink(missing_ok=True)
        removed.append(str(f))
    return removed


def uninstall_everything(app_path=None, keep_token=False):
    """Stop everything and remove every file this app made, then the app itself (to the Trash)."""
    done = []
    for port in (REMOTE_PORT, STUDIO_PORT, GATEWAY_PORT):
        if stop_port(port):
            done.append("stopped the service on port %d" % port)
    done.extend(remove_adobe_setup())
    if LAUNCH_AGENT.exists():
        subprocess.run(["/bin/launchctl", "bootout", "gui/%d" % os.getuid(), str(LAUNCH_AGENT)], capture_output=True)
        LAUNCH_AGENT.unlink(missing_ok=True)
        done.append("removed start-at-login")
    blender = BP.support_root() / "Blender"
    if blender.is_dir():
        for f in list(blender.glob("*/scripts/addons/billet_blender_addon.py")) + \
                list(blender.glob("*/scripts/startup/billet_mcp_startup.py")):
            f.unlink(missing_ok=True)
            done.append("removed " + str(f))
    if not keep_token and _keychain_delete():
        done.append("removed the gateway token from the Keychain")
    mcp = BP.mcp_dir()
    if mcp.exists():
        if keep_token and (mcp / TOKEN_FILE_NAME).exists():
            for item in mcp.iterdir():
                if item.name != TOKEN_FILE_NAME:
                    shutil.rmtree(item, ignore_errors=True) if item.is_dir() else item.unlink(missing_ok=True)
        else:
            shutil.rmtree(mcp, ignore_errors=True)
        done.append("removed " + str(mcp))
    billet = BP.billet_dir()
    try:
        if billet.exists() and not any(billet.iterdir()):
            billet.rmdir()
    except OSError:
        pass
    for p in (Path.home() / "Library" / "Preferences" / (BUNDLE_ID + ".plist"),
              Path.home() / "Library" / "Caches" / BUNDLE_ID,
              Path.home() / "Library" / "Saved Application State" / (BUNDLE_ID + ".savedState"),
              Path.home() / "Library" / "HTTPStorages" / BUNDLE_ID):
        if p.exists():
            shutil.rmtree(p, ignore_errors=True) if p.is_dir() else p.unlink(missing_ok=True)
            done.append("removed " + str(p))
    for service in ("ScreenCapture", "Accessibility"):
        subprocess.run(["/usr/bin/tccutil", "reset", service, BUNDLE_ID], capture_output=True)
    done.append("reset the Screen Recording and Accessibility permissions")
    if app_path and app_path.endswith(".app") and os.path.isdir(app_path):
        try:
            from Foundation import NSFileManager, NSURL
            ok, _url, err = NSFileManager.defaultManager().trashItemAtURL_resultingItemURL_error_(
                NSURL.fileURLWithPath_(app_path), None, None)
        except Exception as exc:
            ok, err = False, exc
        done.append("moved the app to the Trash" if ok else
                    "could not move the app to the Trash (%s) - drag it there" % err)
    return done


def set_start_at_login(on, app_path):
    if not on:
        if LAUNCH_AGENT.exists():
            subprocess.run(["/bin/launchctl", "bootout", "gui/%d" % os.getuid(), str(LAUNCH_AGENT)], capture_output=True)
            LAUNCH_AGENT.unlink(missing_ok=True)
        return
    import plistlib
    LAUNCH_AGENT.parent.mkdir(parents=True, exist_ok=True)
    LAUNCH_AGENT.write_bytes(plistlib.dumps({
        "Label": BUNDLE_ID, "ProgramArguments": ["/usr/bin/open", "-a", app_path],
        "RunAtLoad": True, "ProcessType": "Interactive"}))


# ------------------------------------------------------------------ self-test
def selftest(report_path=None):
    """Every check that can run on this Mac, on spare ports, nothing clicked. Returns (passed, total, text)."""
    import tempfile
    lines, results = [], []

    def check(name, fn):
        try:
            detail = fn()
            lines.append("PASS  %s - %s" % (name, detail)); results.append(True)
        except Exception as exc:
            lines.append("FAIL  %s - %s: %s" % (name, type(exc).__name__, str(exc)[:400])); results.append(False)

    lines.append("Billet MCP Gateway %s self-test on %s (%s), macOS %s" % (
        VERSION, socket.gethostname(), os.uname().machine,
        (subprocess.run(["/usr/bin/sw_vers", "-productVersion"], capture_output=True, text=True).stdout.strip()
         if os.path.exists("/usr/bin/sw_vers") else "(not a Mac)")))
    gport, rport = 18001, 18002
    tmp_support = Path(tempfile.mkdtemp(prefix="billet-selftest-"))
    test_token = secrets.token_hex(32)
    # Test copies use their own empty settings folder, so Remote Control is in locked mode
    # (listed windows only) whatever the owner chose, and nothing of the real setup is touched.
    env = {"BILLET_SUPPORT_ROOT": str(tmp_support), "BILLET_MCP_TOKEN": test_token, "DAVINCI_MCP_TOKEN": test_token}
    procs = []

    def spawn(role, port):
        e = dict(os.environ, **env)
        log = open(tmp_support / ("%s.log" % role), "w+b")
        p = subprocess.Popen(child_argv(role, port), env=e, stdin=subprocess.DEVNULL,
                             stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
        procs.append(p)
        for _ in range(80):
            if health(port):
                return p
            if p.poll() is not None:
                log.seek(0)
                raise RuntimeError("exited: " + log.read().decode(errors="replace")[-600:])
            time.sleep(0.25)
        raise RuntimeError("did not answer on port %d" % port)

    try:
        def c_gateway():
            spawn("gateway", gport)
            h = health(gport)
            assert h.get("version") == VERSION, h
            return "answers on port %d, version %s" % (gport, h.get("version"))
        check("gateway starts", c_gateway)

        def c_auth():
            req = urllib.request.Request("http://127.0.0.1:%d/mcp" % gport, data=b"{}", method="POST",
                                         headers={"Content-Type": "application/json"})
            try:
                urllib.request.urlopen(req, timeout=5)
                raise AssertionError("answered WITHOUT a token")
            except urllib.error.HTTPError as e:
                assert e.code == 401, e.code
            bad = urllib.request.Request("http://127.0.0.1:%d/mcp" % gport, data=b"{}", method="POST",
                                         headers={"Content-Type": "application/json", "Authorization": "Bearer wrong"})
            try:
                urllib.request.urlopen(bad, timeout=5)
                raise AssertionError("answered a WRONG token")
            except urllib.error.HTTPError as e:
                assert e.code == 401, e.code
            return "no token and a wrong token are both refused (401)"
        check("gateway refuses callers without the token", c_auth)

        def c_tools():
            init = mcp_call(gport, "initialize", {"protocolVersion": "2025-03-26", "capabilities": {},
                                                  "clientInfo": {"name": "selftest", "version": "1"}}, test_token)
            assert init.get("result", {}).get("serverInfo", {}).get("name") == "BilletMCPGateway", init
            tl = mcp_call(gport, "tools/list", {}, test_token)
            n = len(tl.get("result", {}).get("tools", []))
            assert n >= 200, n
            return "%d tools listed" % n
        check("MCP handshake and tool list", c_tools)

        def c_status():
            st = tool(gport, "billet_status", {}, test_token)
            assert st.get("ok") is not False, st
            return "billet_status answered"
        check("billet_status", c_status)

        def c_detect():
            found = []
            for key in sorted(BP.MAC_APPS):
                app, _ = BP.find_mac_app(key)
                if app:
                    found.append("%s (%s)" % (key, os.path.basename(app)))
            res = tool(gport, "app_launch", {"app": "photoshop", "wait_seconds": 1}, test_token) \
                if not BP.find_mac_app("photoshop")[0] else {"ok": True}
            assert res.get("ok") is True or "not found" in str(res.get("error", "")) \
                or "not installed" in str(res.get("install_warning", "")), res
            return ("apps found on this Mac: " + (", ".join(found) if found else "none of the Billet apps") +
                    "; a missing app gives an honest 'not installed' answer")
        check("finding apps on this Mac", c_detect)

        def c_write():
            target = tmp_support / "Billet Audio Works" / "selftest.txt"
            res = tool(gport, "billet_write_file", {"path": str(target), "content": "billet"}, test_token)
            assert res.get("ok") and target.read_text() == "billet", res
            out = tool(gport, "billet_write_file", {"path": "/etc/billet-selftest.txt", "content": "x"}, test_token)
            assert out.get("ok") is False, out
            return "writes inside the Billet folder, refuses /etc"
        check("file copy stays inside the Billet folder", c_write)

        def c_remote():
            spawn("remote", rport)
            req = urllib.request.Request("http://127.0.0.1:%d/api/status" % rport, data=b"{}", method="POST",
                                         headers={"Content-Type": "application/json", "Authorization": "Bearer " + test_token})
            st = json.loads(urllib.request.urlopen(req, timeout=10).read().decode())
            assert st.get("platform") == "mac" and st.get("version") == VERSION, st
            assert str(st.get("scope_mode", "")).startswith("listed windows only"), st.get("scope_mode")
            state["perm"] = st.get("mac_permissions") or {}
            return "Remote Control %s answers, locked to Billet windows; permissions now: Screen Recording %s, Accessibility %s" % (
                st.get("version"), "ON" if state["perm"].get("screen_recording") else "off",
                "ON" if state["perm"].get("accessibility") else "off")
        state = {}
        check("Remote Control starts (Mac)", c_remote)

        def c_screen():
            req = urllib.request.Request("http://127.0.0.1:%d/screen.jpg" % rport,
                                         headers={"Authorization": "Bearer " + test_token})
            try:
                data = urllib.request.urlopen(req, timeout=30).read()
            except urllib.error.HTTPError as e:
                msg = json.loads(e.read().decode() or "{}").get("error", "")
                if not state.get("perm", {}).get("screen_recording"):
                    assert e.code == 503 and "SCREEN RECORDING" in msg, (e.code, msg)
                    return "Screen Recording is off, and it says so plainly (turn it on in the menu)"
                raise AssertionError("screenshot failed with permission on: %s" % msg)
            assert data[:2] == b"\xff\xd8", "not a JPEG"
            import struct
            i, w, h = 2, 0, 0
            while i < len(data) - 9:
                if data[i] != 0xFF:
                    i += 1; continue
                marker = data[i + 1]
                if marker in (0xC0, 0xC1, 0xC2):
                    h, w = struct.unpack(">HH", data[i + 5:i + 9]); break
                i += 2 + struct.unpack(">H", data[i + 2:i + 4])[0]
            import billet_remote_mac as M
            sw, sh = M.screen_pixels()
            assert (w, h) == (sw, sh), "picture %dx%d, screen %dx%d" % (w, h, sw, sh)
            return "screenshot %dx%d = the whole main screen in real pixels (scale %.1f)" % (w, h, M.scale())
        check("screenshot", c_screen)

        def c_screen_log():
            logs = list(tmp_support.rglob("remote-audit.log"))
            assert logs, "no access log was written"
            text = logs[0].read_text()
            assert ("SCREENSHOT" in text), "the screenshot was not logged: %r" % text[-300:]
            if "SCREENSHOT-FAILED" not in text:
                act = list(tmp_support.rglob("screen-activity.json"))
                assert act, "no screen indicator file"
                a = json.loads(act[0].read_text())
                assert a.get("scope") == "allowed windows only", a
                return "screenshot logged, menu-bar indicator fed (%s, %s)" % (a.get("kind"), a.get("scope"))
            return "failed screenshot logged as SCREENSHOT-FAILED (Screen Recording off)"
        check("screen access is logged and lights the indicator", c_screen_log)

        def c_listen():
            bad = []
            for port in (gport, rport):
                r = subprocess.run(["/usr/sbin/lsof", "-nP", "-iTCP:%d" % port, "-sTCP:LISTEN"],
                                   capture_output=True, text=True, timeout=10)
                addrs = re.findall(r"TCP (\S+):%d \(LISTEN\)" % port, r.stdout)
                assert addrs, "nothing listening on %d" % port
                import billet_listen as BLs
                for a in addrs:
                    a = a.strip("[]")
                    if not (a in ("127.0.0.1", "::1") or BLs.is_tailscale(a)):
                        bad.append("%s:%d" % (a, port))
            assert not bad, "listening on other networks: %s" % ", ".join(bad)
            return "gateway and Remote Control listen only on this Mac (and Tailscale when connected)"
        check("listeners: this Mac + Tailscale only, not every network", c_listen)

        def c_keychain():
            global KEYCHAIN_SERVICE
            real = KEYCHAIN_SERVICE
            KEYCHAIN_SERVICE = real + ".selftest"
            try:
                t1 = secrets.token_hex(32)
                if not _keychain_write(t1):
                    return "Keychain not available in this session (the app falls back to a user-only file)"
                assert _keychain_read() == t1, "read back differs"
                t2 = secrets.token_hex(32)
                assert _keychain_write(t2) and _keychain_read() == t2, "replace failed"
                assert _keychain_delete() and _keychain_read() is None, "delete failed"
                return "token stored, replaced (rotate) and removed in the login Keychain"
            finally:
                _keychain_delete()
                KEYCHAIN_SERVICE = real
        check("token in the Keychain (store, rotate, revoke)", c_keychain)

        def c_lock():
            import billet_remote_mac as M
            sw, sh = M.screen_pixels()
            pt = (sw - 4, sh - 4)                    # bottom-right corner: Dock or desktop, never a Billet window
            title = M.window_title_at(*pt)
            req = urllib.request.Request("http://127.0.0.1:%d/api/click" % rport,
                                         data=json.dumps({"x": pt[0], "y": pt[1]}).encode(), method="POST",
                                         headers={"Content-Type": "application/json", "Authorization": "Bearer " + test_token})
            try:
                urllib.request.urlopen(req, timeout=10)
                raise AssertionError("the click outside a Billet window was NOT refused")
            except urllib.error.HTTPError as e:
                assert e.code == 403, e.code
            return "a click outside the Billet windows (on %r) was refused with 403 and nothing was clicked" % (title or "the desktop")
        check("window lock (locked mode)", c_lock)

        def c_studio():
            # The bundled DaVinci Resolve server, on a spare port, with the test token.
            e = dict(os.environ, **env)
            e.update({"DAVINCI_MCP_TOKEN": test_token,                       # test token only: the real
                      "DAVINCI_RESOLVE_MCP_STATE_DIR": str(tmp_support / "studio-state"),   # setup is untouched
                      "RESOLVE_MCP_LOG_FILE": str(tmp_support / "studio.log"),
                      "DAVINCI_RESOLVE_MCP_UPDATE_CHECK": "0", "DAVINCI_RESOLVE_MCP_UPDATE_MODE": "never"})
            log = open(tmp_support / "studio-console.log", "w+b")
            p = subprocess.Popen(child_argv("studio", sport), env=e, stdin=subprocess.DEVNULL, stdout=log,
                                 stderr=subprocess.STDOUT, start_new_session=True)
            procs.append(p)
            for _ in range(600):                      # first start copies and loads a large server
                if answering(sport):
                    break
                if p.poll() is not None:
                    log.seek(0)
                    raise RuntimeError("exited: " + log.read().decode(errors="replace")[-900:])
                time.sleep(0.25)
            else:
                raise RuntimeError("did not answer on port %d within 150 s" % sport)
            req = urllib.request.Request("http://127.0.0.1:%d/mcp" % sport, data=b"{}", method="POST",
                                         headers={"Content-Type": "application/json"})
            try:
                urllib.request.urlopen(req, timeout=10)
                raise AssertionError("answered WITHOUT a token")
            except urllib.error.HTTPError as ex:
                assert ex.code == 401, ex.code
            body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
                "protocolVersion": "2025-03-26", "capabilities": {}, "clientInfo": {"name": "selftest", "version": "1"}}}).encode()
            req = urllib.request.Request("http://127.0.0.1:%d/mcp" % sport, data=body, method="POST", headers={
                "Content-Type": "application/json", "Accept": "application/json, text/event-stream",
                "Authorization": "Bearer " + test_token})
            with urllib.request.urlopen(req, timeout=30) as r:
                raw = r.read().decode(errors="replace")
            assert "serverInfo" in raw, raw[:300]
            name = re.search(r'"name"\s*:\s*"([^"]+)"', raw[raw.find("serverInfo"):])
            return ("DaVinci Resolve server %s answers on port %d, refuses no-token (401), MCP handshake OK (%s)"
                    % (STUDIO_BRIDGE_VERSION, sport, name.group(1) if name else "server"))
        sport = 18000
        check("DaVinci Resolve (Studio) bridge starts", c_studio)

        def c_adobe():
            # After Effects / Photoshop / Premiere are not on a build machine: the tools must say so
            # plainly (nothing run, nothing launched), and the bridge scripts must be in the app.
            for f in ("aftereffects/billet_ae_bridge.jsx", "photoshop/billet_photoshop_bridge.jsx",
                      "premiere/billet_premiere_bridge.jsx", "premiere/BilletPremierePanel/js/main.js"):
                assert (GATEWAY_DIR / "bridges" / f).is_file(), f
            res = tool(gport, "aftereffects_project_info", {}, test_token)
            assert res.get("ok") is False and ("not open" in json.dumps(res) or "not installed" in json.dumps(res)), res
            res2 = tool(gport, "photoshop_document_info", {}, test_token)
            assert res2.get("ok") is False, res2
            return "After Effects / Photoshop tools answer honestly when the app is not open (%s)" % (
                (res.get("error") or "")[:80])
        check("Adobe bridges wired (Mac)", c_adobe)

        def c_front():
            import billet_remote_mac as M
            t = M.foreground_title()
            assert t is not None
            return "front app is %r" % t
        check("front-window lookup", c_front)
    finally:
        for p in procs:
            try:
                p.terminate(); p.wait(timeout=5)
            except Exception:
                try:
                    p.kill()
                except Exception:
                    pass
        shutil.rmtree(tmp_support, ignore_errors=True)
    passed, total = sum(results), len(results)
    lines.append("RESULT: %d of %d checks passed" % (passed, total))
    text = "\n".join(lines) + "\n"
    if report_path:
        Path(report_path).write_text(text)
    return passed, total, text


# ------------------------------------------------------------------ screen indicator + access log
SCREEN_INDICATOR_SECONDS = 4      # a screenshot keeps the red dot on this long; a stream refreshes it
SCREEN_NOTIFY_GAP = 60            # a new notification only after a minute with no viewing


def log_token_event(what, detail=""):
    try:
        with open(logs_dir() / "remote-audit.log", "a", encoding="utf-8") as f:
            f.write("%s this-mac TOKEN-%s %s\n" % (time.strftime("%Y-%m-%d %H:%M:%S"), what, detail))
    except Exception:
        pass


def access_log_text(limit=400):
    """The newest lines of the Remote Control access log: every screenshot, stream, click, key,
    refusal and token change, newest first. Never a token (the log never holds one)."""
    f = logs_dir() / "remote-audit.log"
    try:
        lines = f.read_text(encoding="utf-8", errors="replace").splitlines()
    except OSError:
        lines = []
    if not lines:
        return "Nothing yet: no screenshot, stream, click, key or refusal has been logged on this Mac."
    lines = lines[-limit:][::-1]
    head = "Newest first. %d entries shown (file: %s)\n\n" % (len(lines), f)
    return head + "\n".join(lines)


def show_access_log_window():
    from AppKit import (NSAlert, NSApp, NSScrollView, NSTextView, NSMakeRect, NSFont, NSBezelBorder)
    alert = NSAlert.alloc().init()
    alert.setMessageText_("Screen and Remote Access Log")
    alert.setInformativeText_("Every time the agent looked at the screen (screenshot or live stream), "
                              "clicked, pressed a key, or was refused, and every token change.")
    sv = NSScrollView.alloc().initWithFrame_(NSMakeRect(0, 0, 720, 380))
    sv.setHasVerticalScroller_(True)
    sv.setBorderType_(NSBezelBorder)
    tv = NSTextView.alloc().initWithFrame_(NSMakeRect(0, 0, 700, 380))
    tv.setEditable_(False)
    tv.setFont_(NSFont.userFixedPitchFontOfSize_(11))
    tv.setString_(access_log_text())
    sv.setDocumentView_(tv)
    alert.setAccessoryView_(sv)
    alert.addButtonWithTitle_("Close")
    alert.addButtonWithTitle_("Open Logs Folder")
    NSApp.activateIgnoringOtherApps_(True)
    if alert.runModal() == 1001:
        subprocess.run(["/usr/bin/open", str(logs_dir())])


# ------------------------------------------------------------------ the menu-bar app
def run_menu():
    import rumps
    import billet_remote_mac as M

    app_path = None
    if getattr(sys, "frozen", False):
        p = Path(sys.executable).resolve()
        for parent in p.parents:
            if parent.suffix == ".app":
                app_path = str(parent)
                break

    icon = str(resources() / "menubar.png") if (resources() / "menubar.png").exists() else None

    class Menu(rumps.App):
        def __init__(self):
            super().__init__(APP_NAME, icon=icon, template=True, quit_button=None)
            self.i_gateway = rumps.MenuItem("Gateway: starting...")
            self.i_remote = rumps.MenuItem("Remote Control: off")
            self.i_level = rumps.MenuItem("Agent control: -")
            self.i_studio = rumps.MenuItem("DaVinci Resolve bridge: -")
            self.b_studio = rumps.MenuItem("Turn DaVinci Resolve Bridge Off", callback=self.toggle_studio)
            self.b_adobe = rumps.MenuItem("Set Up Adobe Bridges (Premiere panel)...", callback=self.adobe)
            self.b_gateway = rumps.MenuItem("Stop Gateway", callback=self.toggle_gateway)
            self.b_remote = rumps.MenuItem("Turn Remote Control On", callback=self.toggle_remote)
            self.b_copy = rumps.MenuItem("Copy Connection Details for the Agent", callback=self.copy_connection)
            self.b_full = rumps.MenuItem("Full Control for the Agent", callback=self.toggle_full)
            self.b_screen = rumps.MenuItem("Allow Screen Recording...", callback=self.allow_screen)
            self.b_access = rumps.MenuItem("Allow Accessibility (clicks and typing)...", callback=self.allow_access)
            self.b_apps = rumps.MenuItem("Apps on This Mac...", callback=self.show_apps)
            self.b_test = rumps.MenuItem("Run Self-Test...", callback=self.run_test)
            self.b_logs = rumps.MenuItem("Open Logs Folder", callback=self.open_logs)
            self.b_login = rumps.MenuItem("Start at Login", callback=self.toggle_login)
            self.b_awake = rumps.MenuItem("Keep This Mac Awake (so the agent can reach it)", callback=self.toggle_awake)
            self.awake = None
            self.i_seen = rumps.MenuItem("Screen: not being viewed")
            self.b_log = rumps.MenuItem("Screen and Remote Access Log...", callback=self.show_access_log)
            self.b_rotate = rumps.MenuItem("New Token (Locks Out the Old One)...", callback=self.rotate)
            self.seen_since = 0.0
            self.b_clean = rumps.MenuItem("Clean Up Leftovers", callback=self.clean)
            self.b_uninstall = rumps.MenuItem("Uninstall Billet MCP Gateway...", callback=self.uninstall)
            self.menu = [self.i_gateway, self.i_remote, self.i_studio, self.i_level, self.i_seen, None,
                         self.b_gateway, self.b_remote, self.b_studio, self.b_copy, self.b_rotate, self.b_log, None,
                         self.b_full, self.b_screen, self.b_access, None,
                         self.b_apps, self.b_adobe, self.b_test, self.b_logs, self.b_login, self.b_awake, None,
                         self.b_clean, self.b_uninstall, None,
                         rumps.MenuItem("Quit (stops the gateway, Remote Control and the Resolve bridge)", callback=self.quit)]
            self.i_gateway.set_callback(None); self.i_remote.set_callback(None); self.i_level.set_callback(None)
            self.i_studio.set_callback(None); self.i_seen.set_callback(None)
            self.b_login.state = LAUNCH_AGENT.exists()
            if read_local().get("keep_awake"):
                self.awake = subprocess.Popen(["/usr/bin/caffeinate", "-ims", "-w", str(os.getpid())])
                self.b_awake.state = True
            cleanup_leftovers()
            ok, msg = start("gateway")
            if not ok:
                rumps.notification(APP_NAME, "The gateway did not start", msg)
            if not read_local().get("studio_off"):
                import threading
                threading.Thread(target=start, args=("studio",), daemon=True).start()
            self.timer = rumps.Timer(self.refresh, 3)
            self.timer.start()
            self.seen_timer = rumps.Timer(self.screen_watch, 1)     # the screen indicator: every second
            self.seen_timer.start()
            self.refresh(None)
            if not (mcp_dir() / ".welcomed").exists():
                (mcp_dir() / ".welcomed").write_text(VERSION)
                rumps.Timer(self.welcome, 1).start()

        def welcome(self, timer):
            timer.stop()
            r = rumps.alert(
                title="Billet MCP Gateway is running",
                message=("It lives in the menu bar (the gauge icon, top right).\n\n"
                         "So the agent can see and use this Mac, macOS needs two permissions, once: "
                         "Screen Recording (to see the screen) and Accessibility (to click and type). "
                         "Press Allow Now and turn on Billet MCP Gateway in each page that opens.\n\n"
                         "Remote Control stays off until you turn it on in the menu."),
                ok="Allow Now", cancel="Later")
            if r == 1:
                M.ask_permissions()
                M.open_settings("screen")

        def refresh(self, _):
            gh, rh = health(GATEWAY_PORT, 1), health(REMOTE_PORT, 1)
            ip = tailscale_ip()
            self.i_gateway.title = ("Gateway: running on %s:%d" % (ip or "this Mac", GATEWAY_PORT)) if gh else "Gateway: stopped"
            self.b_gateway.title = "Stop Gateway" if gh else "Start Gateway"
            self.i_remote.title = "Remote Control: ON (port %d)" % REMOTE_PORT if rh else "Remote Control: off"
            self.b_remote.title = "Turn Remote Control Off" if rh else "Turn Remote Control On"
            sh = answering(STUDIO_PORT, 1)
            self.i_studio.title = ("DaVinci Resolve bridge: ON (port %d)" % STUDIO_PORT) if sh else "DaVinci Resolve bridge: off"
            self.b_studio.title = "Turn DaVinci Resolve Bridge Off" if sh else "Turn DaVinci Resolve Bridge On"
            full = full_control()
            self.i_level.title = "Agent control: FULL (whole screen, scripts, launch options)" if full else \
                "Agent control: SAFE (Billet windows only)"
            self.b_full.state = full
            perm = M.permissions()
            self.b_screen.state = perm["screen_recording"]
            self.b_access.state = perm["accessibility"]
            if not ip:
                self.i_gateway.title += "  (Tailscale not connected)"

        def screen_watch(self, _):
            """Red dot in the menu bar while the agent has taken a screenshot in the last few seconds
            or a live screen stream is running; a notification when a new viewing starts."""
            try:
                a = json.loads((logs_dir() / "screen-activity.json").read_text())
            except Exception:
                a = {}
            now = time.time()
            live = bool(a) and now - float(a.get("at", 0)) < SCREEN_INDICATOR_SECONDS
            if live:
                self.title = "\U0001F534 SCREEN"
                self.i_seen.title = "\U0001F534 Screen being viewed: %s from %s (%s)" % (
                    a.get("kind", "?"), a.get("ip", "?"), a.get("scope", "?"))
                if now - self.seen_since > SCREEN_NOTIFY_GAP:
                    rumps.notification(APP_NAME, "The agent is viewing your screen",
                                       "%s from %s (%s). Menu: Screen and Remote Access Log." % (
                                           a.get("kind", "?"), a.get("ip", "?"), a.get("scope", "?")))
                self.seen_since = now
            else:
                if self.title:
                    self.title = None
                last = a.get("at")
                self.i_seen.title = "Screen: not being viewed" + (
                    "  (last: %s)" % time.strftime("%H:%M:%S", time.localtime(float(last))) if last else "")

        def show_access_log(self, _):
            show_access_log_window()

        def rotate(self, _):
            r = rumps.alert("Make a new token?",
                            "The old token stops working right away: every agent that has it is locked out. "
                            "The gateway, Remote Control and the Resolve bridge restart with the new one. "
                            "Then use Copy Connection Details and give the new details only to the agent you trust.",
                            ok="New Token", cancel="Cancel")
            if r != 1:
                return
            was = {"gateway": bool(health(GATEWAY_PORT, 1)), "remote": bool(health(REMOTE_PORT, 1)),
                   "studio": answering(STUDIO_PORT, 1)}
            fp = rotate_token()
            stop_port(REMOTE_PORT); stop_port(STUDIO_PORT); stop_port(GATEWAY_PORT)
            for role in ("gateway", "studio", "remote"):
                if was[role]:
                    start(role)
            log_token_event("ROTATED", "new fingerprint " + fp)
            self.refresh(None)
            rumps.alert("New token made", "The old token no longer works. New token fingerprint: %s\n\n"
                        "Use Copy Connection Details to give it to your agent." % fp)

        def toggle_gateway(self, _):
            if health(GATEWAY_PORT, 1):
                stop_port(REMOTE_PORT); stop_port(GATEWAY_PORT)
            else:
                ok, msg = start("gateway")
                if not ok:
                    rumps.alert("The gateway did not start", msg)
            self.refresh(None)

        def toggle_studio(self, _):
            d = read_local()
            if answering(STUDIO_PORT, 1):
                stop_port(STUDIO_PORT); d["studio_off"] = True
            else:
                d["studio_off"] = False
                ok, msg = start("studio")
                if not ok:
                    rumps.alert("The DaVinci Resolve bridge did not start", msg)
            write_local(d)
            self.refresh(None)

        def adobe(self, _):
            done = setup_adobe()
            rumps.alert("Adobe bridges are set up",
                        "\n".join(done) + "\n\nPremiere Pro: quit and reopen it, then open Window > Extensions > "
                        "Billet Premiere (keep that panel open).\n\nAfter Effects: Settings > Scripting & "
                        "Expressions > turn on 'Allow Scripts to Write Files and Access Network'.\n\nThe first "
                        "time the agent uses After Effects or Photoshop, macOS asks to let Billet MCP Gateway "
                        "control it: press OK.")

        def toggle_remote(self, _):
            if health(REMOTE_PORT, 1):
                stop_port(REMOTE_PORT)
            else:
                if not health(GATEWAY_PORT, 1):
                    start("gateway")
                perm = M.permissions()
                ok, msg = start("remote")
                if not ok:
                    rumps.alert("Remote Control did not start", msg)
                elif not (perm["screen_recording"] and perm["accessibility"]):
                    rumps.alert("Remote Control is on, but macOS still blocks part of it",
                                "Turn on Billet MCP Gateway in: " +
                                ", ".join(n for n, k in (("Screen Recording", "screen_recording"),
                                                         ("Accessibility", "accessibility")) if not perm[k]) +
                                ". Use the two Allow items in the Billet menu.")
            self.refresh(None)

        def copy_connection(self, _):
            ip = tailscale_ip()
            text = ("Billet MCP Gateway on %s\nURL: http://%s:%d/mcp\nToken: %s\n"
                    "Remote Control: http://%s:%d (same token)\n" % (
                        socket.gethostname(), ip or "<Tailscale IP of this Mac>", GATEWAY_PORT, token(),
                        ip or "<Tailscale IP of this Mac>", REMOTE_PORT))
            subprocess.run(["/usr/bin/pbcopy"], input=text.encode())
            rumps.notification(APP_NAME, "Copied", "Connection details are on the clipboard. Paste them only to "
                               "the agent you trust: the token is the key to this Mac." +
                               ("" if ip else " Tailscale is not connected yet, so the address is a placeholder."))

        def toggle_full(self, _):
            on = not full_control()
            if on:
                r = rumps.alert("Give the agent full control?",
                                "The agent will be able to click and type in ANY window, write scripts into the "
                                "Billet folders and start apps with options. Only callers on your Tailscale with "
                                "the token can use it.", ok="Give Full Control", cancel="Cancel")
                if r != 1:
                    return
            set_full_control(on)
            restart_remote = bool(health(REMOTE_PORT, 1))
            stop_port(REMOTE_PORT); stop_port(GATEWAY_PORT)
            start("gateway")
            if restart_remote:
                start("remote")
            self.refresh(None)

        def allow_screen(self, _):
            M.ask_permissions(); M.open_settings("screen")

        def allow_access(self, _):
            M.ask_permissions(); M.open_settings("accessibility")

        def show_apps(self, _):
            rows = []
            for key in sorted(BP.MAC_APPS):
                app, _c = BP.find_mac_app(key)
                rows.append(("✓ " if app else "– ") + key + (": " + os.path.basename(app) if app else ": not installed"))
            rumps.alert("Apps the gateway can start on this Mac", "\n".join(rows))

        def run_test(self, _):
            report = Path.home() / "Desktop" / "Billet Gateway Self-Test.txt"
            passed, total, _t = selftest(report)
            subprocess.run(["/usr/bin/open", str(report)])
            rumps.notification(APP_NAME, "Self-test: %d of %d passed" % (passed, total), "The report is on the Desktop.")

        def open_logs(self, _):
            subprocess.run(["/usr/bin/open", str(logs_dir())])

        def toggle_login(self, sender):
            if not app_path:
                rumps.alert("Start at Login works from the installed app in Applications.")
                return
            set_start_at_login(not sender.state, app_path)
            sender.state = LAUNCH_AGENT.exists()

        def toggle_awake(self, sender):
            if self.awake and self.awake.poll() is None:
                self.awake.terminate()
                self.awake = None
            else:
                # caffeinate (built into macOS) keeps the Mac from sleeping while this app runs; the
                # screen may still turn off. It stops by itself when the app quits.
                self.awake = subprocess.Popen(["/usr/bin/caffeinate", "-ims", "-w", str(os.getpid())])
            sender.state = bool(self.awake)
            d = read_local(); d["keep_awake"] = bool(self.awake); write_local(d)

        def clean(self, _):
            removed = cleanup_leftovers()
            rumps.alert("Clean up done", ("Removed %d leftover items (old logs and jobs, stuck processes)." % len(removed))
                        if removed else "Nothing to clean: no leftovers found.")

        def uninstall(self, _):
            r = rumps.alert("Uninstall Billet MCP Gateway?",
                            "This stops the gateway and Remote Control and removes everything it put on this "
                            "Mac: its folder (token, logs, settings), start-at-login, the Blender add-on copies, "
                            "its permissions, and the app itself (to the Trash).",
                            ok="Uninstall", cancel="Cancel")
            if r != 1:
                return
            done = uninstall_everything(app_path)
            rumps.alert("Billet MCP Gateway is uninstalled", "\n".join(done))
            rumps.quit_application()

        def quit(self, _):
            if self.awake and self.awake.poll() is None:
                self.awake.terminate()
            stop_port(REMOTE_PORT); stop_port(STUDIO_PORT); stop_port(GATEWAY_PORT)
            rumps.quit_application()

    Menu().run()


# ------------------------------------------------------------------ entry
def python_like(argv):
    """Inside the app there is no separate python: a helper that starts 'sys.executable -c ...',
    '-m module' or 'script.py' (the Resolve server does for background jobs) gets this same app,
    which then behaves like Python instead of opening a second menu-bar icon."""
    import runpy
    args = list(argv)
    while args and args[0] in ("-u", "-I", "-B", "-E", "-s", "-S", "-O", "-X") :
        args.pop(0)
    if not args:
        return False
    for pth in (str(STUDIO_LIBS), os.getcwd()):          # python puts the current folder first for -c / -m
        if os.path.isdir(pth) and pth not in sys.path:
            sys.path.insert(0, pth)
    if args[0] == "-c" and len(args) > 1:
        sys.argv = ["-c"] + args[2:]
        exec(compile(args[1], "<string>", "exec"), {"__name__": "__main__"})
        return True
    if args[0] == "-m" and len(args) > 1:
        sys.argv = [args[1]] + args[2:]
        runpy.run_module(args[1], run_name="__main__", alter_sys=True)
        return True
    if args[0].endswith(".py") and os.path.isfile(args[0]):
        sys.argv = args
        sys.path.insert(0, os.path.dirname(os.path.abspath(args[0])))
        runpy.run_path(args[0], run_name="__main__")
        return True
    return False


def main():
    argv = sys.argv[1:]
    if argv[:1] == ["--run-gateway"]:
        sys.argv = [str(GATEWAY_DIR / "billet_mcp_server.py")] + argv[1:]
        import runpy
        runpy.run_path(str(GATEWAY_DIR / "billet_mcp_server.py"), run_name="__main__")
        return
    if argv[:1] == ["--run-remote"]:
        sys.argv = [str(GATEWAY_DIR / "remote" / "billet_remote_server.py")] + argv[1:]
        import runpy
        runpy.run_path(str(GATEWAY_DIR / "remote" / "billet_remote_server.py"), run_name="__main__")
        return
    if argv[:1] == ["--run-studio"]:
        root = studio_runtime_dir()
        # like 'python src/server.py' run from the package folder
        for pth in (str(STUDIO_LIBS), str(root), str(root / "src")):
            if pth not in sys.path:
                sys.path.insert(0, pth)
        os.chdir(root)
        try:
            sport = int(argv[argv.index("--port") + 1]) if "--port" in argv else STUDIO_PORT
            if "127.0.0.1" in argv:
                import billet_listen
                billet_listen.forward_tailnet(sport)
        except Exception as exc:
            print("Tailscale forwarder for the Resolve bridge did not start: %s" % exc, flush=True)
        sys.argv = [str(root / "src" / "server.py")] + argv[1:]
        import runpy
        runpy.run_path(str(root / "src" / "server.py"), run_name="__main__")
        return
    if python_like(argv):
        return
    if argv[:1] == ["--selftest"]:
        out = argv[1] if len(argv) > 1 else None
        passed, total, text = selftest(out)
        print(text, end="")
        sys.exit(0 if passed == total else 1)
    if argv[:1] == ["--setup-adobe"]:
        print("\n".join(setup_adobe()))
        return
    if argv[:1] == ["--rotate-token"]:
        fp = rotate_token()
        log_token_event("ROTATED", "new fingerprint %s (command line)" % fp)
        print("New token made and stored in the %s. Fingerprint: %s. Restart the app so the services use it."
              % (token_store(), fp))
        return
    if argv[:1] == ["--token-info"]:
        print("Token store: %s. Fingerprint: %s" % (token_store(), token_fingerprint()))
        return
    if argv[:1] == ["--access-log"]:
        print(access_log_text())
        return
    if argv[:1] == ["--uninstall"]:
        print("\n".join(uninstall_everything(None)))
        return
    run_menu()


if __name__ == "__main__":
    main()
