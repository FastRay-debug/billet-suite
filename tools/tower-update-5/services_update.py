"""Update the Billet MCP Gateway to 0.6.12 (Studio calls: MCP session, and the Studio bridge's own token when the configured one is refused).
Each one: refuse unless the installed file is the one expected, back it up, swap it,
restart it the way it was running, check it, and put the old one back if any check fails.
A service that was switched off stays off. Plain ASCII output. No token is printed."""
import hashlib, json, os, shutil, subprocess, sys, time, urllib.request, urllib.error
from pathlib import Path

HERE = Path(__file__).resolve().parent
LOCAL = Path(os.environ.get("LOCALAPPDATA", ""))
MCP = LOCAL / "Billet Audio Works" / "Billet Pro" / "mcp"
ROOT = LOCAL / "Billet Audio Works" / "MCP"
LOGS = ROOT / "logs"
NOWIN = 0x08000000
SERVICES = [
    {"name": "Gateway", "port": 8001, "file": MCP / "billet_mcp_server.py", "new": HERE / "new_billet_mcp_server.py",
     "old_sha": "31914549c0c7552f97873b6cc2799962cd8c1852e8a231b7e3a495d58ad47799", "old_ver": "0.6.11", "new_ver": "0.6.12", "extra": [],
     "args": ["--host", "0.0.0.0", "--port", "8001"], "log": "billet-mcp-server", "post": "/mcp",
     "want": ("Token source:", "Agent control level", "Allowed networks")},
]


def say(t):
    print(t, flush=True)


def norm_sha(p):
    return hashlib.sha256(Path(p).read_bytes().replace(b"\r\n", b"\n")).hexdigest()


def health(port, timeout=3):
    try:
        with urllib.request.urlopen("http://127.0.0.1:%d/health" % port, timeout=timeout) as r:
            return json.loads(r.read().decode("utf-8", "replace"))
    except Exception:
        return None


def listener_pid(port):
    out = subprocess.run(["netstat", "-ano", "-p", "TCP"], capture_output=True, text=True, creationflags=NOWIN).stdout
    for line in out.splitlines():
        parts = line.split()
        if len(parts) >= 5 and parts[0] == "TCP" and parts[1].endswith(":%d" % port) and parts[3] == "LISTENING":
            return int(parts[4])
    return None


def exe_of(pid):
    import ctypes
    from ctypes import wintypes
    k = ctypes.windll.kernel32
    k.OpenProcess.restype = wintypes.HANDLE
    h = k.OpenProcess(0x1000, False, pid)
    if not h:
        return None
    try:
        buf = ctypes.create_unicode_buffer(1024)
        n = wintypes.DWORD(1024)
        if k.QueryFullProcessImageNameW(wintypes.HANDLE(h), 0, buf, ctypes.byref(n)):
            return buf.value
    finally:
        k.CloseHandle(wintypes.HANDLE(h))
    return None


def find_python(old_exe):
    for c in (old_exe, r"C:\Python315\python.exe", shutil.which("python"), r"C:\Python313\python.exe", r"C:\Python312\python.exe"):
        if c and os.path.isfile(c) and os.path.basename(c).lower().startswith("python"):
            return c
    return None


def stop(port, pid):
    if pid:
        subprocess.run(["taskkill", "/PID", str(pid), "/F"], capture_output=True, creationflags=NOWIN)
    for _ in range(40):
        if listener_pid(port) is None:
            return True
        time.sleep(0.25)
    return False


def start(py, svc):
    env = dict(os.environ)
    tf = ROOT / ".billet-mcp-token"
    if tf.is_file():
        tok = tf.read_text(encoding="ascii", errors="ignore").strip()
        if tok:
            env["BILLET_MCP_TOKEN"] = tok
            env["DAVINCI_MCP_TOKEN"] = tok
    LOGS.mkdir(parents=True, exist_ok=True)
    out = open(LOGS / (svc["log"] + "-out.log"), "ab")
    err = open(LOGS / (svc["log"] + "-err.log"), "ab")
    proc = subprocess.Popen([py, str(svc["file"])] + svc["args"], cwd=str(svc["file"].parent), env=env, stdin=subprocess.DEVNULL,
                            stdout=out, stderr=err, creationflags=NOWIN | 0x00000008 | 0x00000200)
    if svc["port"] == 8002:                         # the tray stops Remote Control by this number
        try:
            (LOGS / "remote.pid").write_text(str(proc.pid), encoding="ascii")
        except OSError:
            pass


def wait_version(port, want, seconds=60):
    t0 = time.time()
    while time.time() - t0 < seconds:
        h = health(port)
        if h and h.get("version") == want:
            return True
        time.sleep(0.5)
    return False


def write_like(src, dst, like):
    data = Path(src).read_bytes().replace(b"\r\n", b"\n")
    if b"\r\n" in Path(like).read_bytes()[:20000]:
        data = data.replace(b"\n", b"\r\n")
    tmp = Path(str(dst) + ".new")
    tmp.write_bytes(data)
    os.replace(tmp, dst)


def set_local(key):
    """Turn one owner switch on in this PC's settings file, keeping whatever else is there."""
    p = ROOT / "billet_mcp_local.json"
    before = p.read_bytes() if p.exists() else None
    try:
        data = json.loads(before.decode("utf-8-sig")) if before else {}
        if not isinstance(data, dict):
            data = {}
    except ValueError:
        data = {}
    data[key] = True
    p.write_text(json.dumps(data, indent=2), encoding="utf-8")
    return p, before


def update(svc):
    name, port, f = svc["name"], svc["port"], svc["file"]
    say("--- %s ---" % name)
    if not f.is_file():
        say("SKIP  not installed (%s)" % f); return 0
    h0 = health(port)
    was_running = bool(h0)
    say("Before: %s" % (("answering, version %s" % h0.get("version")) if h0 else "not answering (switched off)"))
    cur = norm_sha(f)
    if cur == norm_sha(svc["new"]) and (not was_running or h0.get("version") == svc["new_ver"]) \
            and all(not (f.parent / n).is_file() or norm_sha(f.parent / n) == norm_sha(HERE / ("new_" + n)) for n, _o in svc["extra"]):
        say("PASS  already %s - nothing to do" % svc["new_ver"]); return 0
    if cur != svc["old_sha"] and cur != norm_sha(svc["new"]):
        say("STOP  the installed file is not the %s that was expected (someone changed it). Not touched." % svc["old_ver"]); return 2
    pid = listener_pid(port)
    py = find_python(exe_of(pid) if pid else None)
    if not py:
        say("STOP  no Python found to run it with. Not touched."); return 2
    backup = f.parent / ("backup-%s-%s" % (svc["old_ver"], time.strftime("%Y%m%d-%H%M%S")))
    backup.mkdir()
    shutil.copy2(f, backup / f.name)
    extras = []
    for hname, old in svc["extra"]:
        dst, new = f.parent / hname, HERE / ("new_" + hname)
        if not dst.is_file():
            say("      helper %s is not installed here - skipped" % hname); continue
        now = norm_sha(dst)
        if now == norm_sha(new):
            continue
        if now != old:
            say("      helper %s is not the expected version (changed by someone) - left alone" % hname); continue
        shutil.copy2(dst, backup / name)
        extras.append((dst, new))
    out_log = LOGS / (svc["log"] + "-out.log")
    mark = out_log.stat().st_size if out_log.exists() else 0

    def rollback(why):
        say("FAIL  %s" % why)
        say("Rolling back to %s..." % svc["old_ver"])
        stop(port, listener_pid(port))
        shutil.copy2(backup / f.name, f)
        for dst, _new in extras:
            shutil.copy2(backup / dst.name, dst)
        if was_running:
            start(py, svc)
            ok = wait_version(port, h0.get("version"), 60)
            say("Old %s restarted: %s" % (name, "answering" if ok else "NOT ANSWERING - start it from the tray"))
        return 1

    try:
        write_like(svc["new"], f, backup / f.name)
        for dst, new in extras:
            write_like(new, dst, backup / dst.name)
            say("      helper %s updated" % dst.name)
        r = subprocess.run([py, "-c", "import ast,sys;ast.parse(open(sys.argv[1],encoding='utf-8').read())", str(f)],
                           capture_output=True, text=True, creationflags=NOWIN)
        if r.returncode != 0:
            return rollback("the new file does not load in this Python")
        if not was_running:
            say("PASS  file updated to %s; it was switched off, so it stays off" % svc["new_ver"])
            say("      backup: %s" % backup)
            return 0
        if not stop(port, pid):
            return rollback("the old one would not stop")
        start(py, svc)
        if not wait_version(port, svc["new_ver"], 60):
            return rollback("the new one did not answer as %s within 60 s" % svc["new_ver"])
        req = urllib.request.Request("http://127.0.0.1:%d%s" % (port, svc["post"]), data=b'{}',
                                     headers={"Content-Type": "application/json"}, method="POST")
        try:
            urllib.request.urlopen(req, timeout=10)
            return rollback("it answered WITHOUT a token")
        except urllib.error.HTTPError as e:
            if e.code != 401:
                return rollback("expected 401 without a token, got %d" % e.code)
        time.sleep(1.0)
        banner = out_log.read_bytes()[mark:].decode("utf-8", "replace") if out_log.exists() else ""
        lines = [l.strip() for l in banner.splitlines() if l.strip() and "fingerprint" not in l.lower()]
        src = next((l for l in lines if l.startswith("Token source:")), "")
        if not src or "ephemeral" in src:
            return rollback("it did not pick up the fixed token (%s)" % (src or "no token line"))
        say("PASS  %s is now %s and answering; no-token request refused (401)" % (name, svc["new_ver"]))
        for l in lines:
            if l.startswith(svc["want"]):
                say("      %s" % l[:200])
        say("      backup: %s" % backup)
        return 0
    except Exception as e:
        return rollback("unexpected error: %s: %s" % (type(e).__name__, e))


def studio_check(label):
    """Ask the Studio bridge, through the gateway, for its offline help topics (Studio itself is not touched)."""
    tf = ROOT / ".billet-mcp-token"
    tok = tf.read_text(encoding="ascii", errors="ignore").strip() if tf.is_file() else ""
    if not tok:
        say("%s Studio call: no token file - skipped" % label); return None
    body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": {"name": "resolve_passthrough",
                       "arguments": {"tool": "knowledge", "arguments": {"action": "topics"}}}}).encode()
    req = urllib.request.Request("http://127.0.0.1:8001/mcp", data=body, method="POST", headers={
        "Content-Type": "application/json", "Authorization": "Bearer " + tok})
    try:
        with urllib.request.urlopen(req, timeout=90) as r:
            raw = r.read().decode("utf-8", "replace")
    except Exception as e:
        say("%s Studio call: gateway did not answer (%s)" % (label, e)); return False
    if "Missing session" in raw:
        say("%s Studio call: REFUSED by the Studio bridge - 'Missing session ID'" % label); return False
    if "topics" in raw and "success" in raw:
        say("%s Studio call: WORKS - the Studio bridge answered through the gateway (help topics listed)" % label); return True
    say("%s Studio call: other answer: %s" % (label, raw[:300].replace(tok, "<token>"))); return False


def main():
    say("Studio bridge port 8000: %s" % ("answering" if listener_pid(8000) else "NOT listening"))
    studio_check("BEFORE (0.6.11):")
    codes = [update(s) for s in SERVICES]
    if codes and max(codes) == 0:
        ok = studio_check("AFTER (0.6.12):")
        say("RESULT: %s" % ("PASS - Studio calls through the gateway work" if ok else "Studio check did not pass - see above"))
    return max(codes) if codes else 0


if __name__ == "__main__":
    sys.exit(main())
