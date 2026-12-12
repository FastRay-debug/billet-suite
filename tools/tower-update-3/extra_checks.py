"""Checks on this PC that the test kit cannot do anywhere else. Plain ASCII output.
1. OpenCV in the installed Billet Suite: loads, and has its face model.
2. Best moments on Fast's real footage (Bay 8 Miami): faces, focus, movement.
3. A real edit from that footage to one of his beats, every effect on, on the graphics card,
   plus a short 4K export. Four stills are saved next to this file for checking; videos are deleted.
4. Remote Control's window lock on real Windows, with nothing clicked: a test window titled
   "Billet Audio Works" is shown for a few seconds; a copy of Remote Control in locked mode
   (on a spare port, with its own empty settings) must refuse a click outside it.
5. Display scaling: the screenshot helper and the window lookup use the same pixels."""
import ctypes, json, os, secrets, shutil, subprocess, sys, tempfile, time, urllib.error, urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
LOCAL = Path(os.environ["LOCALAPPDATA"])
APP = LOCAL / "Billet Audio Works" / "Billet Suite"
PRO_REMOTE = LOCAL / "Billet Audio Works" / "Billet Pro" / "mcp" / "remote"
FOOTAGE = Path(r"E:\Rap Tyght\Bay 8 Studio session Miami 2025")
BEATS = Path(r"E:\Rap Tyght\2025 Exports\2025 TAGGED BEATS")
NOWIN = 0x08000000
sys.path.insert(0, str(APP / "web"))
import billet_render as R  # noqa: E402

results = []


def check(name, fn):
    try:
        detail = fn()
        print("PASS  %s - %s" % (name, detail), flush=True); results.append(True)
    except Exception as e:
        print("FAIL  %s - %s: %s" % (name, type(e).__name__, str(e)[:300]), flush=True); results.append(False)


def c_opencv():
    assert R._cv2 is not None, "OpenCV did not load in the installed Python"
    assert R._face_finder() is not None, "the face model is missing"
    return "OpenCV %s, signals: %s" % (R._cv2.__version__, ", ".join(R.moment_signals()))


state = {}


def c_footage():
    vids, _a = R.list_media(FOOTAGE)
    assert vids, "no video found in %s" % FOOTAGE
    vids = sorted(vids, key=lambda p: -os.path.getsize(p))[:5]
    lines, infos = [], []
    for v in vids:
        info = R.probe(v)
        t0 = time.time()
        info["motion"] = R.analyze_motion(v, info["duration"], budget=90)
        m = info["motion"]
        if m:
            best = R.best_window(m, 2.0, info["duration"], [])
            lines.append("%s: %.0f s, faces in %d of %d samples, best 2 s starts at %.1f s (%.1f s to read)"
                         % (Path(v).name, info["duration"], m["faces"], len(m["scores"]), best or 0, time.time() - t0))
        else:
            lines.append("%s: could not be read" % Path(v).name)
        infos.append(info)
    state["infos"] = [i for i in infos if i.get("video")]
    for l in lines:
        print("      " + l, flush=True)
    return "%d files scored" % len(lines)


def _still(path, t, out):
    subprocess.run([R.tool("ffmpeg"), "-nostdin", "-v", "error", "-y", "-ss", "%.2f" % t, "-i", str(path), "-frames:v", "1",
                    "-vf", "scale=-2:640", str(out)], capture_output=True, creationflags=NOWIN, timeout=60)


def c_real_edit():
    songs = sorted(p for p in BEATS.iterdir() if p.suffix.lower() in R.AUDIO_EXT)
    assert songs, "no beat found in %s" % BEATS
    song = songs[0]
    beats = dict(R.detect_beats(song))
    beats["waveform"] = R.waveform(R.decode_pcm(song))
    fx = {k: True for k in R.EFFECTS}
    edit = R.build_edit(state["infos"], beats["beats"], 4, 8, style="Goku", start_beat=beats.get("bar_start", 0),
                        effects=fx, strength=0.6)
    hook = R.hook_score(edit, beats, {i["path"]: i.get("motion") for i in state["infos"]})
    tmp = Path(tempfile.mkdtemp(prefix="billet-check-"))
    try:
        t0 = time.time()
        out, enc = R.render(edit, song, tmp / "edit.mp4", R.SIZES["9:16"], "final")
        took = time.time() - t0
        info = R.probe(out)
        assert abs(info["duration"] - edit["seconds"]) < 0.15, "length %.2f, expected %.2f" % (info["duration"], edit["seconds"])
        for n, c in enumerate(edit["clips"][:4]):
            _still(out, c["start"] + 0.05, HERE / ("still-%d.jpg" % (n + 1)))
        small = R.build_edit(state["infos"], beats["beats"], 4, 2, style="Social", effects={"zoom": True})
        t1 = time.time()
        big, enc4 = R.render(small, song, tmp / "edit4k.mp4", R.SIZES["16:9"], "4k")
        w = R.probe(big)["width"]
        assert w == 3840, "4K came out %d wide" % w
        best = sum(1 for c in edit["clips"] if c["best_moment"])
        return ("%s at %.2f BPM, %d clips, %.1f s, every effect on, %s in %.1f s; hook score %d %s; %d of %d clips from best moments; "
                "4K 3840x2160 on %s in %.1f s; stills saved" % (song.name, beats["bpm"], len(edit["clips"]), edit["seconds"],
                "graphics card (NVENC)" if enc == "h264_nvenc" else "CPU", took, hook["score"], json.dumps(hook["parts"]),
                best, len(edit["clips"]), "NVENC" if enc4 == "h264_nvenc" else "CPU", time.time() - t1))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def _post(port, path, body, token):
    req = urllib.request.Request("http://127.0.0.1:%d%s" % (port, path), data=json.dumps(body).encode(),
                                 headers={"Content-Type": "application/json", "Authorization": "Bearer " + token}, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=15) as r:
            return r.status, json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read().decode() or "{}")


def c_scope():
    sys.path.insert(0, str(PRO_REMOTE))
    import billet_remote_server as RS
    assert RS.VERSION == "0.6.4", "Remote Control on this PC is %s" % RS.VERSION
    form = ("Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.Form; "
            "$f.Text = 'Billet Audio Works scope test'; $f.StartPosition = 'Manual'; "
            "$f.Location = New-Object System.Drawing.Point(60, 60); $f.Size = New-Object System.Drawing.Size(460, 280); "
            "$f.TopMost = $true; $f.ShowInTaskbar = $false; $t = New-Object System.Windows.Forms.Timer; $t.Interval = 9000; "
            "$t.Add_Tick({ $f.Close() }); $t.Start(); [void]$f.ShowDialog()")
    ps = Path(os.environ["SystemRoot"]) / "System32" / "WindowsPowerShell" / "v1.0" / "powershell.exe"
    p = subprocess.Popen([str(ps), "-NoProfile", "-WindowStyle", "Hidden", "-Command", form], creationflags=NOWIN)
    tmp = Path(tempfile.mkdtemp(prefix="billet-scope-"))
    srv = None
    try:
        time.sleep(3.0)
        dpi = ctypes.windll.user32.GetDpiForSystem() if hasattr(ctypes.windll.user32, "GetDpiForSystem") else 96
        scale = dpi / 96.0
        cx, cy = int((60 + 230) * scale), int((60 + 140) * scale)       # the middle of the test window, in real pixels
        inside = RS.window_title_at(cx, cy)
        assert inside and RS.in_scope(inside), "the test window was not found at %d,%d (got %r)" % (cx, cy, inside)
        W, H = ctypes.windll.user32.GetSystemMetrics(0), ctypes.windll.user32.GetSystemMetrics(1)
        outside_pt = (W - 3, H - 3)                                       # the taskbar corner: never a Billet window
        outside = RS.window_title_at(*outside_pt)
        assert not RS.in_scope(outside), "%r counted as in scope" % outside
        # a real locked-mode Remote Control on a spare port, with an empty settings folder
        env = dict(os.environ, LOCALAPPDATA=str(tmp), BILLET_MCP_TOKEN=secrets.token_urlsafe(24))
        token = env["BILLET_MCP_TOKEN"]
        srv = subprocess.Popen([sys.executable, str(PRO_REMOTE / "billet_remote_server.py"), "--host", "127.0.0.1",
                                "--port", "8092", "--by", "test", "--via", "check"], env=env, cwd=str(PRO_REMOTE),
                               stdout=subprocess.PIPE, stderr=subprocess.STDOUT, creationflags=NOWIN)
        for _ in range(40):
            try:
                code, st = _post(8092, "/api/status", {}, token)
                if code == 200:
                    break
            except Exception:
                time.sleep(0.25)
        assert st["scope_mode"].startswith("listed windows only"), st.get("scope_mode")
        code, r = _post(8092, "/api/click", {"x": outside_pt[0], "y": outside_pt[1]}, token)
        assert code == 403 and "out of scope" in r.get("error", ""), (code, r)
        # the same check through the real server for the inside point, without clicking: status only
        return ("display scaling %d%%; window lookup found the test window (%r) and it is in scope; the taskbar (%r) is not; "
                "a locked Remote Control refused the outside click with 403 and clicked nothing"
                % (round(scale * 100), inside, outside))
    finally:
        if srv:
            srv.kill()
        p.kill()
        shutil.rmtree(tmp, ignore_errors=True)


def c_dpi():
    tmp = Path(tempfile.mkdtemp(prefix="billet-shot-"))
    try:
        out = tmp / "s.jpg"
        ps = Path(os.environ["SystemRoot"]) / "System32" / "WindowsPowerShell" / "v1.0" / "powershell.exe"
        r = subprocess.run([str(ps), "-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden", "-ExecutionPolicy", "Bypass",
                            "-File", str(PRO_REMOTE / "billet_remote_screenshot.ps1"), "-Out", str(out)],
                           capture_output=True, text=True, timeout=60, creationflags=NOWIN)
        assert out.is_file(), "no screenshot: %s" % (r.stdout + r.stderr)[-300:]
        img = R._cv2.imread(str(out))
        h, w = img.shape[:2]
        ctypes.windll.user32.SetProcessDPIAware()
        vw, vh = ctypes.windll.user32.GetSystemMetrics(78), ctypes.windll.user32.GetSystemMetrics(79)
        assert (w, h) == (vw, vh), "screenshot %dx%d but the screen is %dx%d" % (w, h, vw, vh)
        return "screenshot %dx%d = the whole screen in real pixels" % (w, h)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


check("OpenCV and face model in Billet Suite", c_opencv)
check("best moments on real Bay 8 footage", c_footage)
if state.get("infos"):
    check("real edit, every effect, graphics card, and 4K", c_real_edit)
check("Remote Control window lock on real Windows (nothing clicked)", c_scope)
check("display scaling: screenshot and clicks use the same pixels", c_dpi)
print("RESULT: %d of %d extra checks passed" % (sum(results), len(results)), flush=True)
sys.exit(0 if all(results) else 1)
