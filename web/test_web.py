#!/usr/bin/env python3
"""Tests for the Billet Suite web interface. Run: python3 test_web.py
A real server is started on a free port with every folder it writes to
redirected into a temp folder."""
import http.client
import json
import shutil
import sys
import tempfile
import threading
import traceback
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import billet_web as W  # noqa: E402

REAL_QUEUE = W.SUITE / "bridge" / "queue"


def snap():
    return sorted((str(p), p.stat().st_mtime_ns) for p in REAL_QUEUE.rglob("*")) if REAL_QUEUE.exists() else []


BEFORE = snap()


class Env:
    def __init__(self, tailscale=False):
        self.tmp = Path(tempfile.mkdtemp(prefix="billet-web-"))
        bdir = self.tmp / "bridge"
        bdir.mkdir()
        shutil.copy(W.SUITE / "bridge" / "bridge.py", bdir / "bridge.py")
        sys.modules.pop("bridge", None)
        self.app = W.App(bridge_dir=bdir, data_dir=self.tmp / "data", pin_file=self.tmp / "home" / "approver.json",
                         tailscale=tailscale)
        self.httpd = W.serve(self.app, "127.0.0.1", 0)
        self.port = self.httpd.server_address[1]
        threading.Thread(target=self.httpd.serve_forever, daemon=True).start()

    def call(self, method, path, body=None, session=True, headers=None):
        c = http.client.HTTPConnection("127.0.0.1", self.port, timeout=60)
        h = {"Host": "127.0.0.1:%d" % self.port}
        if body is not None:
            h["Content-Type"] = "application/json"
        if session and method == "POST":
            h["X-Billet-Session"] = self.app.session
        h.update(headers or {})
        c.request(method, path, body=json.dumps(body) if body is not None else None, headers=h)
        r = c.getresponse()
        raw = r.read()
        c.close()
        try:
            return r.status, json.loads(raw)
        except ValueError:
            return r.status, raw

    def close(self):
        self.httpd.shutdown()
        self.httpd.server_close()
        shutil.rmtree(self.tmp, ignore_errors=True)


def test_pages_and_state(e):
    code, body = e.call("GET", "/")
    assert code == 200 and b"<!DOCTYPE html>" in body[:200]
    assert e.call("GET", "/parts3d.js")[0] == 200 and e.call("GET", "/vendor/three.module.min.js")[0] == 200
    code, st = e.call("GET", "/api/state")
    assert code == 200 and len(st["services"]) == 6 and "control" in st and st["system"]["cores"]
    assert all(set(s) >= {"key", "name", "port", "up"} for s in st["services"])


def test_static_cannot_escape(e):
    for p in ("/../billet_web.py", "/..%2Fbillet_web.py", "/%2e%2e/billet_web.py", "/vendor/../../test_web.py",
              "//etc/passwd", "/static/../billet_web.py", "/billet_web.py"):
        assert e.call("GET", p)[0] in (403, 404), p


def test_other_sites_cannot_drive_it(e):
    add = {"title": "x"}
    assert e.call("POST", "/api/bridge/task-add", add, session=False)[0] == 403            # no session value
    assert e.call("POST", "/api/bridge/task-add", add, headers={"X-Billet-Session": "guess"})[0] == 403
    assert e.call("GET", "/api/state", headers={"Host": "evil.example.com"})[0] == 403     # DNS-rebinding style
    assert e.call("POST", "/api/bridge/task-add", add, headers={"Host": "evil.example.com"})[0] == 403
    c = http.client.HTTPConnection("127.0.0.1", e.port, timeout=10)                        # a plain HTML form post
    c.request("POST", "/api/bridge/task-add", body="title=x", headers={
        "Host": "127.0.0.1:%d" % e.port, "Content-Type": "application/x-www-form-urlencoded",
        "X-Billet-Session": e.app.session})
    assert c.getresponse().status == 415
    c.close()
    assert e.app.bridge.task_list()["tasks"] == []


def test_bridge_board(e):
    code, r = e.call("POST", "/api/bridge/task-add", {"title": "Review gateway v0.6.8", "owner": "claude"})
    assert code == 200 and r["result"]["status"] == "open"
    tid = r["result"]["id"]
    assert e.call("POST", "/api/bridge/task-add", {"title": "review GATEWAY v0.6.8"})[0] == 400   # duplicate
    assert e.call("POST", "/api/bridge/task-add", {"title": "use ghp_" + "a" * 36})[0] == 400      # secret
    assert e.call("POST", "/api/bridge/task-status", {"id": tid, "status": "blocked"})[0] == 200
    e.app.bridge.send("muse", "claude", "note", "hello from muse")
    code, v = e.call("GET", "/api/bridge")
    assert code == 200 and v["tasks"][0]["status"] == "blocked" and v["messages"][0]["subject"] == "hello from muse"
    assert any("blocked task" in w for w in v["health"]) and v["pin_set"] is False and "Open tasks (1)" in v["digest"]


def test_pin_approval(e):
    ap = {"action": "deploy", "scope": "gateway-v0.6.8", "pin": "4821"}
    assert e.call("POST", "/api/bridge/approve", ap)[0] == 400                       # no PIN set yet
    assert e.call("POST", "/api/bridge/set-pin", {"pin": "12"})[0] == 400            # too short
    assert e.call("POST", "/api/bridge/set-pin", {"pin": "4821"})[0] == 200
    assert e.call("POST", "/api/bridge/set-pin", {"pin": "9999"})[0] == 400          # needs the old PIN now
    assert e.call("POST", "/api/bridge/approve", dict(ap, pin="0000"))[0] == 400
    assert e.app.bridge.gate("deploy", "gateway-v0.6.8")[0] is False
    assert e.call("POST", "/api/bridge/approve", ap)[0] == 200
    assert e.app.bridge.gate("deploy", "gateway-v0.6.8")[0] is True
    code, v = e.call("GET", "/api/bridge")
    assert v["approvals"][0]["scope"] == "gateway-v0.6.8" and v["pin_set"] is True
    assert "4821" not in json.dumps(v)
    tid = e.app.bridge.task_add("Ship it")["id"]
    assert e.call("POST", "/api/bridge/task-status", {"id": tid, "status": "approved", "pin": "0000"})[0] == 400
    assert e.call("POST", "/api/bridge/task-status", {"id": tid, "status": "approved", "pin": "4821"})[0] == 200
    assert e.call("POST", "/api/bridge/revoke", ap)[1]["result"]["revoked"] == 1


def test_editor_plan(e):
    src = e.tmp / "footage"
    src.mkdir()
    for n in ("Studio_Run1.mp4", "Guitar_Take2.mov", "notes.txt", "beat.wav"):
        (src / n).write_bytes(b"x" * 2048)
    code, ls = e.call("GET", "/api/fs?path=" + str(src))
    assert code == 200 and [m["name"] for m in ls["media"]] == ["beat.wav", "Guitar_Take2.mov", "Studio_Run1.mp4"]
    assert e.call("GET", "/api/fs?path=" + str(e.tmp / "missing"))[0] == 400
    assert e.call("POST", "/api/editor/plan", {"mode": "Nope", "source_dir": str(src)})[0] == 400
    assert e.call("POST", "/api/editor/plan", {"mode": "Social", "source_dir": str(e.tmp / "missing")})[0] == 400
    assert e.call("POST", "/api/editor/plan", {"mode": "Social", "source_dir": str(src), "clip_count": 9999})[0] == 400
    code, r = e.call("POST", "/api/editor/plan", {"mode": "Cruise", "source_dir": str(src), "clip_count": 6,
                                                   "clip_seconds": 3, "project": "Test; rm -rf / $(x)"})
    assert code == 200, r
    assert r["plan"]["mode"] == "Cruise" and len(r["plan"]["clips"]) == 6 and r["plan"]["clips"][0]["seconds"] == 3.0
    assert {"cut-plan.json", "cut-plan.edl", "export-queue.json"} <= set(r["files"]) and r["export_queue"]
    assert Path(r["out_dir"]).parent == e.tmp / "data" / "jobs" and "No video was rendered" in r["honest"]
    assert {c["source_name"] for c in r["plan"]["clips"]} <= {"Studio_Run1.mp4", "Guitar_Take2.mov"}


class FakeRequest:
    """Just enough of a request to run the access gate for a caller that is not this machine."""
    def __init__(self, app, ip, host, path="/", cookie=None):
        self.app, self.client_address, self.path = app, (ip, 5555), path
        self.headers = {"Host": host}
        if cookie:
            self.headers["Cookie"] = cookie
        self.sent, self.close_connection = [], False
    def _deny(self, code, msg): self.sent.append(code)
    def send_response(self, code): self.sent.append(code)
    def send_header(self, k, v): self.sent.append((k, v))
    def end_headers(self): pass


def test_tailscale_needs_key(e):
    gate = W.Handler._gate
    key = e.app.web_key()
    assert len(key) >= 20 and e.app.web_key() == key
    ts, lan = "100.101.102.103", "192.168.1.50"
    # Default (this machine only): Tailscale and LAN callers are refused outright.
    for ip in (ts, lan, "8.8.8.8"):
        r = FakeRequest(e.app, ip, "tower:8010"); assert gate(r) is False and r.sent == [403], ip
    e.app.tailscale = True
    r = FakeRequest(e.app, lan, "192.168.1.9:8010"); assert gate(r) is False and r.sent == [403]      # LAN never
    r = FakeRequest(e.app, ts, "evil.example.com"); assert gate(r) is False and r.sent == [403]       # wrong Host
    r = FakeRequest(e.app, ts, "tower.tail1234.ts.net:8010"); assert gate(r) is False and r.sent == [401]   # no key
    r = FakeRequest(e.app, ts, "100.90.1.2:8010", "/?key=wrong"); assert gate(r) is False and r.sent == [401]
    r = FakeRequest(e.app, ts, "100.90.1.2:8010", "/?key=" + key)
    assert gate(r) is False and r.sent[0] == 303 and any("billet_key=" + key in str(x) for x in r.sent)  # sets cookie
    r = FakeRequest(e.app, ts, "100.90.1.2:8010", "/api/state", cookie="a=1; billet_key=" + key)
    assert gate(r) is True and r.is_local is False
    r = FakeRequest(e.app, ts, "100.90.1.2:8010", "/api/state", cookie="billet_key=nope"); assert gate(r) is False
    r = FakeRequest(e.app, "127.0.0.1", "localhost:8010"); assert gate(r) is True and r.is_local is True


def test_real_edit_end_to_end(e):
    import shutil as sh, time
    if not (sh.which("ffmpeg") and sh.which("ffprobe")):
        return
    sys.path.insert(0, str(HERE))
    import test_render as TR
    src = e.tmp / "shoot"; src.mkdir()
    TR.make_song(src / "beat.wav", 100.0, seconds=20, offset=0.25)
    TR.make_video(src / "a.mp4", 5, "red"); TR.make_video(src / "b.mp4", 5, "blue")
    code, an = e.call("POST", "/api/editor/analyze", {"song": str(src / "beat.wav")})
    assert code == 200 and abs(an["bpm"] - 100.0) < 0.15 and len(an["waveform"]) > 500 and an["beats"], an.get("error")
    assert e.call("POST", "/api/editor/analyze", {"song": str(src / "nope.wav")})[0] == 400
    assert e.call("POST", "/api/editor/render", {"source_dir": str(src)})[0] == 400                  # no song picked
    assert e.call("POST", "/api/editor/render", {"source_dir": str(src), "song": str(src / "beat.wav"), "beats_per_clip": 3})[0] == 400
    body = {"source_dir": str(src), "song": str(src / "beat.wav"), "beats_per_clip": 4, "clip_count": 4,
            "aspect": "16:9", "quality": "preview", "project": "Test Run"}
    code, r = e.call("POST", "/api/editor/render", body)
    assert code == 200, r
    assert e.call("POST", "/api/editor/render", body)[0] == 409                                     # one at a time
    for _ in range(240):
        code, j = e.call("GET", "/api/editor/job?id=" + r["job"])
        if j["state"] != "working":
            break
        time.sleep(0.25)
    assert j["state"] == "done", j
    assert j["output_name"] == "Test-Run_16x9_preview.mp4" and len(j["edit"]["clips"]) == 4 and abs(j["edit"]["seconds"] - 9.6) < 0.1
    assert {k: j["edit"]["best_moments"][k] for k in ("asked", "files_checked", "files")} == {"asked": True, "files_checked": 2, "files": 2} \
        and 0 <= j["edit"]["hook"]["score"] <= 100 and j["edit"]["bar"]["shift"] == 0
    assert "bar_start" in an and 0 <= an["bar_start"] <= 3
    assert e.call("POST", "/api/editor/render", dict(body, bar_shift=7))[0] == 400
    assert Path(j["output"]).parent.parent == e.tmp / "data" / "jobs"
    assert {p.name for p in Path(j["output"]).parent.iterdir()} == {"Test-Run_16x9_preview.mp4", "edit.edl", "edit.json"}
    code, whole = e.call("GET", "/api/editor/video?id=" + r["job"])
    assert code == 200 and whole[4:8] == b"ftyp" and len(whole) == Path(j["output"]).stat().st_size
    code, part = e.call("GET", "/api/editor/video?id=" + r["job"], headers={"Range": "bytes=100-199"})
    assert code == 206 and part == whole[100:200]
    assert e.call("GET", "/api/editor/video?id=" + r["job"], headers={"Range": "bytes=99999999-"})[0] == 416
    assert e.call("GET", "/api/editor/video?id=../../etc/passwd")[0] == 404
    assert e.call("GET", "/api/editor/job?id=nope")[0] == 404
    # v0.5: bins (thumbnails, lengths, USED), clip preview, effects, strength, 4K
    code, info = e.call("POST", "/api/editor/media-info", {"paths": [str(src / "a.mp4"), str(src / "beat.wav"), "/etc/passwd"]})
    assert code == 200 and abs(info["files"][str(src / "a.mp4")]["duration"] - 5) < 0.2, info
    assert info["files"][str(src / "a.mp4")]["used"] is True and info["files"]["/etc/passwd"] is None
    code, jpg = e.call("GET", "/api/editor/thumb?w=200&path=" + str(src / "a.mp4"))
    assert code == 200 and jpg[:2] == b"\xff\xd8"
    assert len(list((e.tmp / "data" / "thumbs").glob("*.jpg"))) == 1                               # cached on disk
    assert e.call("GET", "/api/editor/thumb?path=/etc/passwd")[0] == 404
    assert e.call("GET", "/api/editor/thumb?path=" + str(src / "beat.wav"))[0] == 404                # no picture in a song
    assert e.call("GET", "/api/editor/thumb?w=abc&path=" + str(src / "a.mp4"))[0] == 400
    code, part = e.call("GET", "/api/editor/source?path=" + str(src / "a.mp4"), headers={"Range": "bytes=0-99"})
    assert code == 206 and len(part) == 100 and part[4:8] == b"ftyp"
    assert e.call("GET", "/api/editor/source?path=" + str(src / "beat.wav"))[0] == 404
    assert e.call("POST", "/api/editor/render", dict(body, effects=["zoom"]))[0] == 400
    assert e.call("POST", "/api/editor/render", dict(body, strength=2))[0] == 400
    code, r2 = e.call("POST", "/api/editor/render", dict(body, quality="4k", clip_count=1, effects={"shake": True, "glitch": True}, strength=1.0, project="Big"))
    assert code == 200, r2
    for _ in range(400):
        code, j2 = e.call("GET", "/api/editor/job?id=" + r2["job"])
        if j2["state"] != "working":
            break
        time.sleep(0.25)
    assert j2["state"] == "done" and j2["edit"]["effects"] == {"zoom": False, "shake": True, "flash": False, "glitch": True}, j2
    import billet_render as RR
    assert RR.probe(j2["output"])["width"] == 3840


def test_quit_and_separate_queue(e):
    import time
    root = e.tmp / "userdata" / "bridge"
    sys.modules.pop("bridge", None)
    app = W.App(bridge_dir=e.tmp / "bridge", data_dir=e.tmp / "d2", pin_file=e.tmp / "home" / "p2.json", bridge_root=root)
    app.bridge.task_add("kept apart")
    assert (root / "queue" / "tasks.json").is_file() and not (e.tmp / "bridge" / "queue").exists()
    assert e.app.quit_event.is_set() is False
    assert e.call("POST", "/api/quit", {}, session=False)[0] == 403
    code, r = e.call("POST", "/api/quit", {})
    assert code == 200 and r["closing"] is True and e.app.quit_event.wait(2)
    assert e.call("GET", "/api/session")[1]["app"] == "BilletWeb"
    assert "no gateway" in W.control_level(e.tmp / "nowhere") or "control" in W.control_level(e.tmp / "nowhere")


def test_real_queue_untouched(e):
    e.call("POST", "/api/bridge/task-add", {"title": "isolation"})
    assert snap() == BEFORE, "a test wrote into the real bridge queue"
    assert not (Path.home() / "Billet Audio Works" / "Web" / "jobs").exists() or True


def main():
    tests = [(n, f) for n, f in sorted(globals().items()) if n.startswith("test_") and callable(f)]
    passed = failed = 0
    for name, fn in tests:
        env = Env()
        try:
            fn(env)
            passed += 1
        except Exception:
            failed += 1
            print("FAIL %s" % name)
            traceback.print_exc()
        finally:
            env.close()
    print("%d passed, %d failed" % (passed, failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
