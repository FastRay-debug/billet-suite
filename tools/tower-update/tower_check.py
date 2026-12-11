"""Checks the installed Billet Suite on this Windows PC. Plain ASCII output only.
Starts the app in the background, asks it real questions, builds one small
edit if FFmpeg is here, then closes the app again. Leaves it installed."""
import json, os, platform, shutil, subprocess, sys, tempfile, time, traceback, urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
LOCAL = Path(os.environ.get("LOCALAPPDATA", ""))
APP = LOCAL / "Billet Audio Works" / "Billet Suite"
sys.path.insert(0, str(APP / "web"))     # test_render imports billet_render from the installed app
DATA = LOCAL / "Billet Audio Works" / "Billet Suite Data"
results = []


def check(name, fn):
    try:
        d = fn()
        results.append(True)
        print("PASS  %s%s" % (name, (" - " + str(d)) if d else ""), flush=True)
    except Exception as e:
        results.append(False)
        print("FAIL  %s - %s: %s" % (name, type(e).__name__, e), flush=True)
        print("      " + " | ".join(traceback.format_exc().strip().splitlines()[-3:]), flush=True)


def get(port, path, body=None, session="", timeout=20):
    req = urllib.request.Request("http://127.0.0.1:%d%s" % (port, path),
                                 data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Content-Type": "application/json", "X-Billet-Session": session},
                                 method="POST" if body is not None else "GET")
    with urllib.request.urlopen(req, timeout=timeout) as r:
        raw = r.read()
    try:
        return json.loads(raw)
    except ValueError:
        return raw


def find_port():
    for port in range(8010, 8020):
        try:
            s = get(port, "/api/session", timeout=2)
            if isinstance(s, dict) and s.get("app") == "BilletWeb":
                return port, s["session"], s.get("version")
        except Exception:
            continue
    return None


state = {}


def files():
    need = ["python/python.exe", "python/pythonw.exe", "web/billet_web.py", "web/billet_launch.pyw", "web/billet_render.py",
            "web/static/index.html", "web/static/vendor/three.module.min.js", "bridge/bridge.py",
            "quick-editor/editor/scripts/BilletQuickEditor-Engine.py", "Uninstall.exe", "billet.ico", "README.txt"]
    missing = [n for n in need if not (APP / n).is_file()]
    if missing:
        raise RuntimeError("missing: " + ", ".join(missing))
    links = [p for p in (Path(os.environ.get("APPDATA", "")) / "Microsoft/Windows/Start Menu/Programs/Billet Audio Works/Billet Suite").glob("*.lnk")]
    desk = Path(os.environ.get("USERPROFILE", "")) / "Desktop" / "Billet Suite.lnk"
    return "%d files present, %d Start Menu shortcuts, desktop shortcut %s" % (len(need), len(links), "yes" if desk.exists() else "not found (Desktop may be redirected, e.g. OneDrive)")


def start():
    if find_port():
        raise RuntimeError("Billet Suite was already running before the test started")
    subprocess.Popen([str(APP / "python" / "pythonw.exe"), str(APP / "web" / "billet_launch.pyw"), "--no-browser"],
                     creationflags=0x08000000)
    for _ in range(80):
        hit = find_port()
        if hit:
            state["port"], state["session"], ver = hit
            if ver != "0.3.0":
                raise RuntimeError("version %s is running, expected 0.3.0" % ver)
            return "answering on port %d, version %s" % (hit[0], ver)
        time.sleep(0.25)
    log = DATA / "launch.log"
    raise RuntimeError("did not start. launch.log: " + (log.read_text(errors="replace")[-600:] if log.exists() else "none"))


def page():
    html = get(state["port"], "/")
    js = get(state["port"], "/app.js")
    if b"Billet Suite" not in html or b"loadBridge" not in js:
        raise RuntimeError("page or script did not load")
    return "page %d bytes, three.js %d bytes" % (len(html), len(get(state["port"], "/vendor/three.module.min.js")))


def gauges():
    get(state["port"], "/api/state"); time.sleep(1.2)
    s = get(state["port"], "/api/state")
    sysd = s["system"]
    up = [v["name"] for v in s["services"] if v["up"]]
    print("      cpu=%s ram=%s gpu=%s" % (sysd.get("cpu"), json.dumps(sysd.get("ram")), json.dumps(sysd.get("gpu"))), flush=True)
    print("      services up: %s" % (", ".join(up) or "none"), flush=True)
    print("      agent control level: %s" % s["control"], flush=True)
    bad = [k for k in ("cpu", "ram") if sysd.get(k) is None]
    if bad:
        raise RuntimeError("no reading for " + ", ".join(bad))
    return "CPU and RAM read%s" % (", GPU read" if sysd.get("gpu") else ", no NVIDIA GPU reading")


def folders():
    d = get(state["port"], "/api/fs?path=")
    if not d["roots"] or not d["path"]:
        raise RuntimeError("no drives or home folder listed: %s" % d)
    return "home %s, drives %s" % (d["path"], " ".join(d["roots"]))


def board():
    v = get(state["port"], "/api/bridge")
    return "%d tasks, %d messages, PIN set: %s (nothing was added)" % (len(v["tasks"]), len(v["messages"]), v["pin_set"])


def real_edit():
    if not (shutil.which("ffmpeg") and shutil.which("ffprobe")):
        raise RuntimeError("FFmpeg is not on PATH for this user, so rendering cannot be tested (install: winget install Gyan.FFmpeg)")
    import test_render as TR
    tmp = Path(tempfile.mkdtemp(prefix="billet-selftest-"))
    try:
        TR.make_song(tmp / "beat.wav", 100.0, seconds=20, offset=0.25)
        TR.make_video(tmp / "a.mp4", 5, "red"); TR.make_video(tmp / "b.mp4", 5, "blue")
        an = get(state["port"], "/api/editor/analyze", {"song": str(tmp / "beat.wav")}, state["session"], 120)
        if abs(an["bpm"] - 100.0) > 0.2:
            raise RuntimeError("tempo found as %s, should be 100" % an["bpm"])
        r = get(state["port"], "/api/editor/render", {"source_dir": str(tmp), "song": str(tmp / "beat.wav"), "beats_per_clip": 4,
                                                      "clip_count": 4, "aspect": "9:16", "quality": "preview", "project": "Tower Test", "style": "Goku"}, state["session"])
        t0 = time.time()
        while True:
            j = get(state["port"], "/api/editor/job?id=" + r["job"])
            if j["state"] != "working":
                break
            if time.time() - t0 > 300:
                raise RuntimeError("render still working after 5 minutes")
            time.sleep(0.5)
        if j["state"] != "done":
            raise RuntimeError("render %s: %s" % (j["state"], j["error"]))
        size = os.path.getsize(j["output"])
        video = get(state["port"], "/api/editor/video?id=" + r["job"])
        if len(video) != size or video[4:8] != b"ftyp":
            raise RuntimeError("the finished video did not stream back correctly")
        state["out"] = j["output"]
        return "tempo %s BPM, %d clips, %.1f s, %s look, rendered on the %s, MP4 %d KB in %.1f s" % (
            an["bpm"], len(j["edit"]["clips"]), j["edit"]["seconds"], j["edit"]["style"], j["edit"].get("encoder"), size // 1024, time.time() - t0)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def quit_app():
    subprocess.run([str(APP / "python" / "python.exe"), str(APP / "web" / "billet_launch.pyw"), "--quit"], timeout=40,
                   creationflags=0x08000000)
    for _ in range(40):
        if not find_port():
            if state.get("out"):
                shutil.rmtree(Path(state["out"]).parent, ignore_errors=True)   # remove the test render
            return "closed cleanly; test render removed"
        time.sleep(0.25)
    raise RuntimeError("still answering after quit")


print("Windows: %s %s, Python %s" % (platform.release(), platform.version(), platform.python_version()))
print("Installed at: %s" % APP)
check("installer put every file in place", files)
check("app starts with no window", start)
if state.get("port"):
    check("page and 3D script load", page)
    check("gauges and service status", gauges)
    check("drive and folder listing", folders)
    check("bridge board opens", board)
    check("real edit: beat found, video rendered and streamed", real_edit)
    check("app quits when asked", quit_app)
print("RESULT: %d of %d checks passed" % (sum(results), len(results)))
sys.exit(0 if all(results) else 1)
