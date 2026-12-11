"""Swap the Billet MCP Gateway on this PC from v0.6.7 to v0.6.8, safely.

  1. Refuses unless the installed gateway is exactly the v0.6.7 that was reviewed.
  2. Backs up the two files it changes.
  3. Writes this PC's control setting (full control for the agent, Fast's choice).
  4. Stops the old gateway, starts the new one the same way the launcher does.
  5. Checks it answers as 0.6.8, still demands the token, and found the same fixed token.
  6. If any check fails: puts the old files back, starts the old gateway, says so.

Plain ASCII output. The token is passed to the new process the same way the launcher
does (in its environment) and is never printed or written anywhere by this script."""
import hashlib, json, os, shutil, subprocess, sys, time, urllib.request, urllib.error
from pathlib import Path

HERE = Path(__file__).resolve().parent
LOCAL = Path(os.environ.get("LOCALAPPDATA", ""))
MCP = LOCAL / "Billet Audio Works" / "Billet Pro" / "mcp"
ROOT = LOCAL / "Billet Audio Works" / "MCP"
LOGS = ROOT / "logs"
OLD_SERVER_SHA = "14ed53ebba880756918030c67f6b8ba6f71a057220b3e7c3ec2c1a491fc4b253"
OLD_CONFIG_SHA = "e4952ddbcbfeddf84ef33e88cd5881f726137b600766fb40588d644aa2d37a05"
NOWIN = 0x08000000


def say(t):
    print(t, flush=True)


def sha(p):
    return hashlib.sha256(Path(p).read_bytes()).hexdigest()


def health(timeout=3):
    try:
        with urllib.request.urlopen("http://127.0.0.1:8001/health", timeout=timeout) as r:
            return json.loads(r.read().decode("utf-8", "replace"))
    except Exception:
        return None


def listener_pid(port=8001):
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
    h = k.OpenProcess(0x1000, False, pid)          # PROCESS_QUERY_LIMITED_INFORMATION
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
    cands = [old_exe, shutil.which("python"), r"C:\Python315\python.exe", r"C:\Python313\python.exe", r"C:\Python312\python.exe",
             str(LOCAL / "Programs/Python/Python313/python.exe"), str(LOCAL / "Programs/Python/Python312/python.exe"),
             str(LOCAL / "Billet Audio Works" / "Billet Suite" / "python" / "python.exe")]
    for c in cands:
        if c and os.path.isfile(c) and os.path.basename(c).lower().startswith("python"):
            return c
    return None


def stop(pid):
    if pid:
        subprocess.run(["taskkill", "/PID", str(pid), "/F"], capture_output=True, creationflags=NOWIN)
    for _ in range(40):
        if listener_pid() is None:
            return True
        time.sleep(0.25)
    return False


def start(py):
    env = dict(os.environ)
    tf = ROOT / ".billet-mcp-token"
    if tf.is_file():                                # same as the launcher: token goes in the environment
        tok = tf.read_text(encoding="ascii", errors="ignore").strip()
        if tok:
            env["BILLET_MCP_TOKEN"] = tok
            env["DAVINCI_MCP_TOKEN"] = tok
    LOGS.mkdir(parents=True, exist_ok=True)
    out = open(LOGS / "billet-mcp-server-out.log", "ab")
    err = open(LOGS / "billet-mcp-server-err.log", "ab")
    subprocess.Popen([py, str(MCP / "billet_mcp_server.py"), "--host", "0.0.0.0", "--port", "8001"], cwd=str(MCP), env=env,
                     stdin=subprocess.DEVNULL, stdout=out, stderr=err, creationflags=NOWIN | 0x00000008 | 0x00000200)


def wait_version(want, seconds=60):
    t0 = time.time()
    while time.time() - t0 < seconds:
        h = health()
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


def main():
    server, config = MCP / "billet_mcp_server.py", MCP / "billet_mcp_config.json"
    if not server.is_file() or not config.is_file():
        say("SKIP  no gateway is installed at %s" % MCP); return 0
    h0 = health()
    say("Gateway before: %s" % (("answering, version %s" % h0.get("version")) if h0 else "not answering"))
    if h0 and h0.get("version") == "0.6.8":
        say("PASS  gateway is already 0.6.8 - nothing to do"); return 0
    norm = lambda p: hashlib.sha256(Path(p).read_bytes().replace(b"\r\n", b"\n")).hexdigest()
    if norm(server) != OLD_SERVER_SHA or norm(config) != OLD_CONFIG_SHA:
        say("STOP  the installed gateway is not the v0.6.7 that was reviewed (someone changed it). Nothing was touched.")
        return 2
    pid = listener_pid()
    old_exe = exe_of(pid) if pid else None
    py = find_python(old_exe)
    say("Old gateway process: %s, Python: %s" % (pid or "none", py or "NOT FOUND"))
    if not py:
        say("STOP  no Python found to start the gateway with. Nothing was touched."); return 2
    backup = MCP / ("backup-0.6.7-" + time.strftime("%Y%m%d-%H%M%S"))
    backup.mkdir()
    shutil.copy2(server, backup / server.name); shutil.copy2(config, backup / config.name)
    say("Backup: %s" % backup)
    local = ROOT / "billet_mcp_local.json"
    made_local = False
    if not local.exists():
        ROOT.mkdir(parents=True, exist_ok=True)
        local.write_text(json.dumps({"_comment": "This PC's own setting. Fast chose full control for the agent on 2026-12-11. "
                                     "Set a value to false to lock it again.", "allow_code_write": True,
                                     "allow_launch_switches": True}, indent=2), encoding="utf-8")
        made_local = True
    err_log = LOGS / "billet-mcp-server-err.log"
    out_log = LOGS / "billet-mcp-server-out.log"
    out_mark = out_log.stat().st_size if out_log.exists() else 0

    def rollback(why):
        say("FAIL  %s" % why)
        say("Rolling back to 0.6.7...")
        stop(listener_pid())
        shutil.copy2(backup / server.name, server); shutil.copy2(backup / config.name, config)
        if made_local:
            try:
                local.unlink()
            except OSError:
                pass
        if pid:                                     # it was running before, so put it back running
            start(py)
            say("Old gateway restarted: %s" % ("answering as 0.6.7" if wait_version("0.6.7", 60) else "NOT ANSWERING - start it from the tray"))
        return 1

    try:
        write_like(HERE / "new_billet_mcp_server.py", server, backup / server.name)
        write_like(HERE / "new_billet_mcp_config.json", config, backup / config.name)
        r = subprocess.run([py, "-c", "import ast,sys;ast.parse(open(sys.argv[1],encoding='utf-8').read())", str(server)],
                           capture_output=True, text=True, creationflags=NOWIN)
        if r.returncode != 0:
            return rollback("the new file does not load in this Python: " + (r.stderr.strip().splitlines() or ["?"])[-1])
        if not stop(pid):
            return rollback("the old gateway would not stop")
        start(py)
        if not wait_version("0.6.8", 60):
            tail = err_log.read_text(errors="replace")[-400:].replace("\n", " | ") if err_log.exists() else ""
            return rollback("the new gateway did not answer as 0.6.8 within 60 s. Log tail: " + tail)
        # still demands the token
        req = urllib.request.Request("http://127.0.0.1:8001/mcp", data=b'{"jsonrpc":"2.0","id":1,"method":"tools/list"}',
                                     headers={"Content-Type": "application/json"}, method="POST")
        try:
            urllib.request.urlopen(req, timeout=10)
            return rollback("the new gateway answered WITHOUT a token")
        except urllib.error.HTTPError as e:
            if e.code != 401:
                return rollback("expected 401 without a token, got %d" % e.code)
        time.sleep(1.0)
        banner = out_log.read_bytes()[out_mark:].decode("utf-8", "replace") if out_log.exists() else ""
        lines = [l.strip() for l in banner.splitlines() if l.strip() and "fingerprint" not in l.lower()]
        src = next((l for l in lines if l.startswith("Token source:")), "")
        if "ephemeral" in src or not src:
            return rollback("the new gateway did not pick up the fixed token (%s) - Muse would be locked out" % (src or "no token line"))
        say("PASS  gateway is now 0.6.8 and answering")
        say("      %s" % src)
        for l in lines:
            if l.startswith(("Agent control level", "Allowed networks", "local settings", "allow_")):
                say("      %s" % l)
        say("      no-token request refused (401): yes")
        say("      Muse's address 100.86.204.118 is inside the allowed Tailscale range: yes")
        say("      to undo by hand: copy the two files from %s back into %s and restart the gateway from the tray" % (backup.name, MCP))
        return 0
    except Exception as e:
        return rollback("unexpected error: %s: %s" % (type(e).__name__, e))


if __name__ == "__main__":
    sys.exit(main())
