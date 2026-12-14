#!/usr/bin/env python3
"""Billet Suite web interface: one browser app for Windows, Mac and phones.

Serves the 3D interface (web/static) and a small JSON API for three screens:
  Control      what is running on this machine and how much an agent may do
  Quick Editor build an edit plan from a folder of footage (engine, standalone)
  Bridge       task board, messages, and Fast's PIN approvals

Standard library only. No cloud, no accounts.

Who can reach it:
  * By default it listens on this machine only (127.0.0.1).
  * With --tailscale it also accepts Tailscale addresses, and those callers
    must open the link with the access key printed at start.
  * Every change needs a session value only this page can read, and the
    Host header is checked, so another website cannot drive it.

Run:   python billet_web.py            then open http://127.0.0.1:8010
Test:  python test_web.py
"""
import argparse
import hashlib
import hmac
import ipaddress
import json
import mimetypes
import os
import platform
import re
import secrets
import shutil
import socket
import subprocess
import sys
import threading
import time
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

VERSION = "0.5.1"
HERE = Path(__file__).resolve().parent
SUITE = HERE.parent
DEFAULT_PORT = 8010
TAILSCALE_NETS = ("100.64.0.0/10", "fd7a:115c:a1e0::/48")
LOOPBACK_NETS = ("127.0.0.0/8", "::1/128")
STATIC_TYPES = {".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8",
                ".css": "text/css; charset=utf-8", ".json": "application/json", ".png": "image/png",
                ".jpg": "image/jpeg", ".webp": "image/webp", ".svg": "image/svg+xml",
                ".ico": "image/x-icon", ".txt": "text/plain; charset=utf-8"}
sys.path.insert(0, str(HERE))
import billet_render as R  # noqa: E402

MEDIA_EXT = R.VIDEO_EXT | R.AUDIO_EXT | {".braw"}
MODES = ["Social", "Anime", "Cruise", "Birthday", "David Martinez", "Ichigo Kurosaki", "Goku",
         "Reggie Star", "Megumi Fushiguro"]
SERVICES = (  # key, name, port, health path (None = plain TCP check)
    ("gateway", "Gateway", 8001, "/health"),
    ("studio", "Studio bridge", 8000, None),
    ("remote", "Remote Control", 8002, "/health"),
    ("blender", "Blender add-on", 9877, None),
    ("comfyui", "ComfyUI", 8188, None),
    ("ollama", "Ollama", 11434, None),
)


class ApiError(Exception):
    def __init__(self, message, code=400):
        super().__init__(message)
        self.code = code


def in_nets(ip_text, nets):
    try:
        ip = ipaddress.ip_address(str(ip_text).split("%")[0])
        if getattr(ip, "ipv4_mapped", None):
            ip = ip.ipv4_mapped
    except ValueError:
        return False
    return any(ip in ipaddress.ip_network(n) for n in nets)


# ------------------------------------------------------------ system numbers
class SystemStats:
    """CPU, RAM and GPU load without extra packages. A number that cannot be
    read on this machine is None, and the page shows it as not available."""

    def __init__(self):
        self._prev = None
        self._lock = threading.Lock()

    def _cpu_times(self):
        sysname = platform.system()
        if sysname == "Linux":
            parts = Path("/proc/stat").read_text().split("\n", 1)[0].split()[1:]
            vals = [int(x) for x in parts]
            idle = vals[3] + (vals[4] if len(vals) > 4 else 0)
            return idle, sum(vals)
        if sysname == "Windows":
            import ctypes
            from ctypes import wintypes
            idle, kern, user = wintypes.FILETIME(), wintypes.FILETIME(), wintypes.FILETIME()
            if not ctypes.windll.kernel32.GetSystemTimes(ctypes.byref(idle), ctypes.byref(kern), ctypes.byref(user)):
                return None
            f = lambda t: (t.dwHighDateTime << 32) | t.dwLowDateTime
            return f(idle), f(kern) + f(user)   # kernel time already includes idle
        return None

    def cpu(self):
        try:
            if platform.system() == "Darwin":
                out = subprocess.run(["ps", "-A", "-o", "%cpu="], capture_output=True, text=True, timeout=5).stdout
                total = sum(float(x) for x in out.split() if x.replace(".", "", 1).isdigit())
                return round(min(100.0, total / max(1, os.cpu_count() or 1)), 1)
            cur = self._cpu_times()
            if cur is None:
                return None
            with self._lock:
                prev, self._prev = self._prev, cur
            if prev is None or cur[1] == prev[1]:
                return None
            busy = 1.0 - (cur[0] - prev[0]) / (cur[1] - prev[1])
            return round(max(0.0, min(100.0, busy * 100)), 1)
        except Exception:
            return None

    def ram(self):
        try:
            sysname = platform.system()
            if sysname == "Linux":
                info = dict(line.split(":", 1) for line in Path("/proc/meminfo").read_text().splitlines() if ":" in line)
                total = int(info["MemTotal"].split()[0]); avail = int(info["MemAvailable"].split()[0])
                return {"pct": round(100 * (1 - avail / total), 1), "total_gb": round(total / 1048576, 1)}
            if sysname == "Windows":
                import ctypes

                class MS(ctypes.Structure):
                    _fields_ = [("dwLength", ctypes.c_ulong), ("dwMemoryLoad", ctypes.c_ulong)] + \
                               [(n, ctypes.c_ulonglong) for n in ("t", "a", "tp", "ap", "tv", "av", "ae")]
                ms = MS(); ms.dwLength = ctypes.sizeof(MS)
                if ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(ms)):
                    return {"pct": float(ms.dwMemoryLoad), "total_gb": round(ms.t / 1073741824, 1)}
                return None
            if sysname == "Darwin":
                total = int(subprocess.run(["sysctl", "-n", "hw.memsize"], capture_output=True, text=True, timeout=5).stdout)
                vm = subprocess.run(["vm_stat"], capture_output=True, text=True, timeout=5).stdout
                page = int(re.search(r"page size of (\d+)", vm).group(1))
                get = lambda k: int(re.search(k + r":\s+(\d+)", vm).group(1)) * page
                free = get("Pages free") + get("Pages inactive") + get("Pages speculative")
                return {"pct": round(100 * (1 - free / total), 1), "total_gb": round(total / 1073741824, 1)}
        except Exception:
            return None
        return None

    def gpu(self):
        exe = shutil.which("nvidia-smi")
        if not exe:
            return None
        try:
            kw = {"creationflags": 0x08000000} if os.name == "nt" else {}   # no console window
            out = subprocess.run([exe, "--query-gpu=utilization.gpu,memory.used,memory.total,name",
                                  "--format=csv,noheader,nounits"], capture_output=True, text=True, timeout=5, **kw).stdout
            u, used, total, name = [x.strip() for x in out.strip().splitlines()[0].split(",", 3)]
            return {"pct": float(u), "vram_pct": round(100 * float(used) / float(total), 1),
                    "vram_gb": round(float(total) / 1024, 1), "name": name}
        except Exception:
            return None

    def snapshot(self):
        return {"cpu": self.cpu(), "ram": self.ram(), "gpu": self.gpu(),
                "cores": os.cpu_count(), "platform": platform.system()}


def probe_services(timeout=0.6):
    out = [None] * len(SERVICES)

    def one(i, key, name, port, path):
        rec = {"key": key, "name": name, "port": port, "up": False, "detail": "not running"}
        try:
            if path:
                with urllib.request.urlopen("http://127.0.0.1:%d%s" % (port, path), timeout=timeout) as r:
                    body = json.loads(r.read(4096).decode("utf-8", "replace") or "{}")
                rec.update(up=True, detail="answering" + (", v" + str(body["version"]) if isinstance(body, dict) and body.get("version") else ""))
            else:
                with socket.create_connection(("127.0.0.1", port), timeout=timeout):
                    rec.update(up=True, detail="port open")
        except Exception:
            pass
        out[i] = rec
    threads = [threading.Thread(target=one, args=(i,) + s, daemon=True) for i, s in enumerate(SERVICES)]
    for t in threads:
        t.start()
    for t in threads:
        t.join(timeout + 1)
    return [r for r in out if r]


def find_gateway(gateway_dir):
    """The gateway next to the web app, else the one Billet MCP Suite installed."""
    local = os.environ.get("LOCALAPPDATA") or ""
    cands = [Path(gateway_dir)]
    if local:
        base = Path(local) / "Billet Audio Works"
        cands += [base / "Billet Pro" / "mcp", base / "Editor" / "mcp", base / "MCP"]
    return next((c for c in cands if (c / "billet_mcp_server.py").is_file() and (c / "billet_mcp_config.json").is_file()), None)


def python_exe():
    """A console Python for helper programs, even when the app itself runs windowless."""
    exe = Path(sys.executable)
    if exe.name.lower() == "pythonw.exe" and (exe.with_name("python.exe")).is_file():
        return str(exe.with_name("python.exe"))
    return str(exe)


def control_level(gateway_dir):
    """What the gateway on this machine lets an agent do, in plain words."""
    found = find_gateway(gateway_dir)
    if found is None:
        return "no gateway is installed on this machine"
    gateway_dir = found
    try:
        sys.path.insert(0, str(gateway_dir))
        import billet_mcp_server as gw
        cfg = json.loads((Path(gateway_dir) / "billet_mcp_config.json").read_text(encoding="utf-8"))
        if not hasattr(gw, "control_summary"):
            return "full control for the token holder (older gateway v%s: no limits built in)" % getattr(gw, "VERSION", "?")
        gw.apply_local_overrides(cfg)
        return gw.control_summary(cfg)
    except Exception as e:
        return "unknown (could not read the gateway: %s)" % type(e).__name__
    finally:
        if str(gateway_dir) in sys.path:
            sys.path.remove(str(gateway_dir))


# ------------------------------------------------------------------- the app
class App:
    def __init__(self, bridge_dir=None, gateway_dir=None, editor_dir=None, data_dir=None,
                 pin_file=None, tailscale=False, bridge_root=None):
        self.bridge_dir = Path(bridge_dir or SUITE / "bridge")
        self.gateway_dir = Path(gateway_dir or SUITE / "gateway")
        self.editor_dir = Path(editor_dir or SUITE / "quick-editor" / "editor")
        self.data_dir = Path(data_dir or Path.home() / "Billet Audio Works" / "Web")
        self.tailscale = tailscale
        self.session = secrets.token_urlsafe(24)
        self.stats = SystemStats()
        self._svc = (0.0, [])
        self._lock = threading.Lock()
        self._jobs, self._songs, self._info = {}, {}, {}
        self.used = set()            # footage used in the last finished edit (the "USED" tag)
        sys.path.insert(0, str(self.bridge_dir))
        import bridge as bridge_mod
        self.bridge_mod = bridge_mod
        # bridge_dir holds the code; bridge_root holds the queue (kept apart when installed,
        # so reinstalling or uninstalling the app never wipes the task board).
        self.bridge = bridge_mod.Bridge(root=Path(bridge_root) if bridge_root else self.bridge_dir, pin_file=pin_file)
        self.quit_event = threading.Event()

    # access key for callers that are not this machine
    def web_key(self):
        p = self.data_dir / "web-key.txt"
        try:
            k = p.read_text(encoding="ascii").strip()
            if len(k) >= 20:
                return k
        except OSError:
            pass
        k = secrets.token_urlsafe(24)
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(k, encoding="ascii")
        return k

    def services(self):
        with self._lock:
            at, val = self._svc
        if time.time() - at > 2.0:
            val = probe_services()
            with self._lock:
                self._svc = (time.time(), val)
        return val

    def state(self):
        b = self.bridge
        try:
            tasks = [t for t in b.task_list()["tasks"] if t.get("status") != "done"]
            warnings = b.health()
            unread = {a: len(b.sync(a)) for a in self.bridge_mod.AGENTS}
        except self.bridge_mod.BridgeError as e:
            tasks, warnings, unread = [], [str(e)], {}
        return {"version": VERSION, "system": self.stats.snapshot(), "services": self.services(),
                "control": control_level(self.gateway_dir),
                "bridge": {"open_tasks": len(tasks), "unread": unread, "warnings": len(warnings)}}

    def bridge_view(self):
        b = self.bridge
        board = b.task_list()
        msgs = b.messages()[-60:]
        return {"rev": board["rev"], "tasks": board["tasks"], "messages": list(reversed(msgs)),
                "health": b.health(), "approvals": b.current_approvals(), "pin_set": b.pin_file.exists(),
                "gated_actions": list(self.bridge_mod.GATED_ACTIONS), "agents": list(self.bridge_mod.AGENTS),
                "statuses": list(self.bridge_mod.TASK_STATUSES), "digest": b.digest()}

    def bridge_post(self, what, body):
        b = self.bridge
        s = lambda k, n=300: str(body.get(k) or "")[:n]
        if what == "task-add":
            owner = body.get("owner") or None
            return b.task_add(s("title"), owner, by="fast")
        if what == "task-status":
            return b.task_set(s("id", 40), s("status", 20), "fast",
                              pin=s("pin", 128) if body.get("status") == "approved" else None)
        if what == "approve":
            return b.approve_with_pin(s("pin", 128), s("action", 20), s("scope"))
        if what == "revoke":
            return {"revoked": b.revoke_with_pin(s("pin", 128), s("action", 20), s("scope"))}
        if what == "set-pin":
            b.set_pin_web(body.get("pin"), body.get("old_pin"))
            return {"pin_set": True}
        raise ApiError("unknown bridge action", 404)

    # ---- Quick Editor
    def list_dir(self, path):
        base = Path(path).expanduser() if path else Path.home()
        try:
            base = base.resolve()
            entries = sorted(base.iterdir(), key=lambda p: p.name.lower())
        except OSError as e:
            raise ApiError("cannot open that folder: %s" % e.strerror)
        dirs, media = [], []
        for p in entries:
            try:
                if p.name.startswith("."):
                    continue
                if p.is_dir():
                    dirs.append(p.name)
                elif p.suffix.lower() in MEDIA_EXT:
                    media.append({"name": p.name, "mb": round(p.stat().st_size / 1048576, 1), "path": str(p),
                                  "kind": "audio" if p.suffix.lower() in R.AUDIO_EXT else "video"})
            except OSError:
                continue
        roots = []
        if os.name == "nt":
            roots = ["%s:\\" % c for c in "ABCDEFGHIJKLMNOPQRSTUVWXYZ" if os.path.exists("%s:\\" % c)]
        return {"path": str(base), "parent": str(base.parent) if base.parent != base else None,
                "dirs": dirs[:500], "media": media[:500], "roots": roots, "home": str(Path.home())}

    def editor_plan(self, body):
        engine = self.editor_dir / "scripts" / "BilletQuickEditor-Engine.py"
        if not engine.is_file():
            raise ApiError("the Quick Editor engine is not installed next to the web app", 503)
        mode = body.get("mode") or "Social"
        if mode not in MODES:
            raise ApiError("unknown mode")
        try:
            count = int(body.get("clip_count") or 10)
            seconds = float(body.get("clip_seconds") or 0)
        except (TypeError, ValueError):
            raise ApiError("clip count and seconds must be numbers")
        if not 1 <= count <= 200 or not 0 <= seconds <= 120:
            raise ApiError("clip count must be 1-200 and seconds 0-120")
        src = str(body.get("source_dir") or "")
        if not src or not Path(src).is_dir():
            raise ApiError("pick a footage folder that exists on this machine")
        song = str(body.get("song") or "")
        if song and not Path(song).is_file():
            raise ApiError("that song file was not found")
        out = self.data_dir / "jobs" / (time.strftime("%Y%m%d-%H%M%S-") + secrets.token_hex(2))
        out.mkdir(parents=True, exist_ok=True)
        argv = [python_exe(), str(engine), "--standalone", "--mode", mode, "--clip-count", str(count),
                "--source-dir", str(Path(src).resolve()), "--out-dir", str(out)]
        if seconds:
            argv += ["--clip-seconds", str(seconds)]
        if song:
            argv += ["--song", str(Path(song).resolve())]
        project = re.sub(r"[^A-Za-z0-9 _-]", "", str(body.get("project") or ""))[:60].strip()
        if project:
            argv += ["--project", project]
        kw = {"creationflags": 0x08000000} if os.name == "nt" else {}
        try:
            r = subprocess.run(argv, capture_output=True, text=True, timeout=180, cwd=str(engine.parent), **kw)
        except subprocess.TimeoutExpired:
            raise ApiError("the engine took longer than 3 minutes and was stopped", 504)
        log = ((r.stdout or "") + (r.stderr or "")).strip().splitlines()
        plan_file = out / "cut-plan.json"
        if r.returncode != 0 or not plan_file.is_file():
            raise ApiError("the engine failed: " + (log[-1] if log else "no output"), 500)
        plan = json.loads(plan_file.read_text(encoding="utf-8"))
        queue = []
        try:
            queue = json.loads((out / "export-queue.json").read_text(encoding="utf-8"))
        except (OSError, ValueError):
            pass
        keep = ("mode", "clip_count", "clip_seconds", "grade", "grade_source", "beats", "clips", "limits",
                "source_files", "hardware", "speed")
        return {"out_dir": str(out), "plan": {k: plan.get(k) for k in keep}, "export_queue": queue,
                "files": sorted(p.name for p in out.iterdir()), "log": log[-40:],
                "honest": "This is an edit PLAN (cut list, EDL, CSV, export queue). No video was rendered. "
                          "Beat positions are a tempo grid, not detected from the song."}

    # ---- real edits: beats from the song, cuts on the beats, a finished MP4
    def _media_file(self, path, video_only=False):
        p = Path(str(path or ""))
        exts = R.VIDEO_EXT if video_only else (R.VIDEO_EXT | R.AUDIO_EXT)
        if not p.is_file() or p.suffix.lower() not in exts:
            raise ApiError("that is not a media file on this machine", 404)
        return p

    def media_info(self, paths):
        """Length and picture size of up to 60 files; cached by file and date."""
        if not isinstance(paths, list):
            raise ApiError("send a list of files")
        out = {}
        for raw in paths[:60]:
            try:
                p = self._media_file(raw)
                key = (str(p), p.stat().st_mtime_ns)
                info = self._info.get(key)
                if info is None:
                    i = R.probe(p)
                    info = {"duration": round(i["duration"], 2), "video": i["video"], "width": i["width"], "height": i["height"]}
                    if len(self._info) > 4000:
                        self._info.clear()
                    self._info[key] = info
                out[str(raw)] = dict(info, used=str(p) in self.used)
            except (ApiError, R.RenderError, OSError):
                out[str(raw)] = None
        return {"files": out}

    def thumbnail(self, path, at=None, style=None, width=320):
        """A JPEG of one frame, kept on disk so the bins open fast the next time."""
        p = self._media_file(path, video_only=True)
        style = style if style in R.STYLES else None
        width = max(96, min(640, int(width)))
        sig = "%s|%d|%s|%s|%s" % (p, p.stat().st_mtime_ns, at, style, width)
        f = self.data_dir / "thumbs" / (hashlib.sha1(sig.encode("utf-8")).hexdigest() + ".jpg")
        try:
            return f.read_bytes()
        except OSError:
            pass
        data = R.thumbnail(p, at=at, width=width, style=style)
        try:
            f.parent.mkdir(parents=True, exist_ok=True)
            f.write_bytes(data)
        except OSError:
            pass
        return data

    def analyze_song(self, song):
        p = Path(str(song or ""))
        if not p.is_file() or p.suffix.lower() not in R.AUDIO_EXT | R.VIDEO_EXT:
            raise ApiError("pick a song file that exists on this machine")
        key = (str(p.resolve()), p.stat().st_mtime_ns)
        with self._lock:
            hit = self._songs.get(key)
        if hit:
            return hit
        pcm = R.decode_pcm(p)
        out = dict(R.detect_beats(p, pcm), waveform=R.waveform(pcm), song=str(p.resolve()), name=p.name)
        with self._lock:
            self._songs.clear()
            self._songs[key] = out
        return out

    def start_render(self, body):
        src = Path(str(body.get("source_dir") or ""))
        if not src.is_dir():
            raise ApiError("pick a footage folder that exists on this machine")
        aspect = body.get("aspect") or "9:16"
        if aspect not in R.SIZES:
            raise ApiError("unknown shape")
        quality = body.get("quality") if body.get("quality") in ("preview", "final", "4k") else "final"
        try:
            bpc = int(body.get("beats_per_clip") or 4)
            count = int(body.get("clip_count") or 0) or None
            max_s = float(body.get("max_seconds") or 0) or None
        except (TypeError, ValueError):
            raise ApiError("beats per clip, clip count and length must be numbers")
        if bpc not in (1, 2, 4, 8, 16) or (count and not 1 <= count <= 120) or (max_s and not 2 <= max_s <= 900):
            raise ApiError("beats per clip must be 1, 2, 4, 8 or 16; clips 1-120; length 2-900 seconds")
        song = body.get("song")
        if not song:
            raise ApiError("pick a song: tap an audio file in the footage list")
        style = body.get("style") or "Social"
        if style not in R.STYLES:
            raise ApiError("unknown style")
        try:
            shift = int(body.get("bar_shift") or 0)
        except (TypeError, ValueError):
            raise ApiError("bar shift must be 0 to 3")
        if not 0 <= shift <= 3:
            raise ApiError("bar shift must be 0 to 3")
        best = body.get("best_moments") is not False
        footage = body.get("footage") or "auto"
        if footage not in ("auto", "log", "normal"):
            raise ApiError("camera footage must be auto, log or normal")
        effects = body.get("effects")
        if effects is not None:
            if not isinstance(effects, dict):
                raise ApiError("effects must be a list of on/off switches")
            effects = {k: bool(effects.get(k)) for k in R.EFFECTS}
        try:
            strength = float(body.get("strength", 0.5))
        except (TypeError, ValueError):
            raise ApiError("motion strength must be 0 to 1")
        if not 0.0 <= strength <= 1.0:
            raise ApiError("motion strength must be 0 to 1")
        with self._lock:
            if any(j["state"] == "working" for j in self._jobs.values()):
                raise ApiError("an edit is already being made: wait for it or stop it", 409)
            jid = time.strftime("%Y%m%d-%H%M%S-") + secrets.token_hex(2)
            job = {"id": jid, "state": "working", "step": "listening to the song", "progress": 0.0, "error": None,
                   "stop": False, "output": None, "edit": None}
            self._jobs[jid] = job
            for old in sorted(self._jobs)[:-8]:
                del self._jobs[old]
        project = re.sub(r"[^A-Za-z0-9 _-]", "", str(body.get("project") or ""))[:60].strip() or "Billet Edit"

        def work():
            try:
                beats = self.analyze_song(song)
                job["progress"] = 0.08; job["step"] = "checking the footage"
                vids, _auds = R.list_media(src)
                infos = []
                for v in vids[:120]:
                    if job["stop"]:
                        raise R.RenderError("stopped")
                    try:
                        infos.append(R.probe(v))
                    except R.RenderError:
                        continue
                picked = 0
                if best:
                    job["step"] = "finding the best moments"
                    t_end = time.time() + 90                    # never spend more than 90 s looking
                    for n, info in enumerate(infos[:40]):
                        if job["stop"]:
                            raise R.RenderError("stopped")
                        if time.time() > t_end:
                            break
                        info["motion"] = R.analyze_motion(info["path"], info["duration"], budget=max(5, min(40, t_end - time.time())))
                        picked += 1 if info["motion"] else 0
                        job["progress"] = 0.08 + 0.07 * (n + 1) / max(1, min(40, len(infos)))
                start = (beats.get("bar_start", 0) + shift) % 4
                edit = R.build_edit(infos, beats["beats"], bpc, count, max_s, style=style, start_beat=start,
                                    effects=effects, strength=strength, footage=footage)
                edit["bar"] = {"start_beat": start, "auto": beats.get("bar_start", 0), "shift": shift,
                               "confidence": beats.get("bar_confidence", 0.0)}
                edit["best_moments"] = {"asked": bool(best), "files_checked": picked, "files": len(infos),
                                        "signals": R.moment_signals() if picked else [],
                                        "faces": sum(1 for i in infos if (i.get("motion") or {}).get("faces"))}
                edit["log_clips"] = sum(1 for c in edit["clips"] if c.get("log"))
                edit["hook"] = R.hook_score(edit, beats, {i["path"]: i.get("motion") for i in infos})
                job["edit"] = dict(edit, bpm=beats["bpm"], confidence=beats["confidence"], song=beats["name"])
                job["progress"] = 0.15; job["step"] = "cutting and rendering"
                out_dir = self.data_dir / "jobs" / jid
                name = "%s_%s_%s.mp4" % (project.replace(" ", "-"), aspect.replace(":", "x"), quality)
                _out, enc = R.render(edit, beats["song"], out_dir / name, R.SIZES[aspect], quality,
                                     on_progress=lambda f: job.__setitem__("progress", 0.15 + 0.85 * f),
                                     should_stop=lambda: job["stop"])
                job["edit"]["encoder"] = "graphics card (NVENC)" if enc == "h264_nvenc" else "CPU"
                R.write_edl(edit, out_dir / "edit.edl", project)
                (out_dir / "edit.json").write_text(json.dumps(job["edit"], indent=2), encoding="utf-8")
                self.used = {c["source"] for c in edit["clips"]}
                job.update(state="done", step="done", progress=1.0, output=str(out_dir / name))
            except (R.RenderError, ApiError) as e:
                job.update(state="stopped" if str(e) == "stopped" else "failed", error=str(e), step=str(e))
            except Exception as e:   # never leave a job hanging in "working"
                job.update(state="failed", error="unexpected error: %s" % e, step="failed")
        threading.Thread(target=work, daemon=True).start()
        return {"job": jid}

    def job_view(self, jid):
        job = self._jobs.get(str(jid))
        if not job:
            raise ApiError("no such job", 404)
        out = {k: job[k] for k in ("id", "state", "step", "progress", "error", "edit")}
        out["output"] = job["output"]
        out["output_name"] = os.path.basename(job["output"]) if job["output"] else None
        return out

    def stop_job(self, jid):
        job = self._jobs.get(str(jid))
        if not job:
            raise ApiError("no such job", 404)
        job["stop"] = True
        return {"stopping": True}

    def kill_switch(self):
        if os.name != "nt":
            raise ApiError("the Kill Switch is only built for Windows so far", 501)
        for cand in (self.editor_dir / "scripts" / "Billet-Kill-Switch.ps1", self.editor_dir / "Billet-Kill-Switch.ps1"):
            if cand.is_file():
                subprocess.Popen(["powershell.exe", "-NoProfile", "-WindowStyle", "Hidden", "-ExecutionPolicy",
                                  "Bypass", "-File", str(cand)], creationflags=0x08000000)
                return {"started": True}
        raise ApiError("Billet-Kill-Switch.ps1 was not found", 503)


class Handler(BaseHTTPRequestHandler):
    app = None
    protocol_version = "HTTP/1.1"
    server_version = "BilletWeb/" + VERSION

    def log_message(self, *a):
        pass

    # ---- plumbing
    def _json(self, code, obj, headers=None):
        body = json.dumps(obj, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        for k, v in (headers or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(body)

    def _deny(self, code, msg):
        self.close_connection = True
        self._json(code, {"ok": False, "error": msg})

    def _gate(self):
        """Network, Host header and access-key checks. Returns True to go on."""
        ip = self.client_address[0] if self.client_address else ""
        local = in_nets(ip, LOOPBACK_NETS)
        if not local and not (self.app.tailscale and in_nets(ip, TAILSCALE_NETS)):
            self._deny(403, "this address is not allowed")
            return False
        host = (self.headers.get("Host") or "").rsplit(":", 1)[0].strip("[]").lower()
        ok_host = host in ("localhost", "127.0.0.1", "::1") or \
            (self.app.tailscale and (in_nets(host, TAILSCALE_NETS) or host.endswith(".ts.net")
                                     or host == socket.gethostname().lower()))
        if not ok_host:
            self._deny(403, "unexpected Host header")
            return False
        self.is_local = local
        if local:
            return True
        key = self.app.web_key()
        cookie = re.search(r"(?:^|;\s*)billet_key=([^;]+)", self.headers.get("Cookie") or "")
        if cookie and hmac.compare_digest(cookie.group(1), key):
            return True
        q = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
        if q.get("key") and hmac.compare_digest(q["key"][0], key):
            self.send_response(303)
            self.send_header("Set-Cookie", "billet_key=%s; Path=/; HttpOnly; SameSite=Strict; Max-Age=2592000" % key)
            self.send_header("Location", "/")
            self.send_header("Content-Length", "0")
            self.end_headers()
            return False
        self._deny(401, "open the link with the access key shown when Billet Web started")
        return False

    def _static(self, rel):
        rel = rel.lstrip("/") or "index.html"
        root = (HERE / "static").resolve()
        target = (root / rel).resolve()
        if root not in target.parents or not target.is_file() or target.suffix.lower() not in STATIC_TYPES:
            return self._deny(404, "not found")
        data = target.read_bytes()
        self.send_response(200)
        self.send_header("Content-Type", STATIC_TYPES[target.suffix.lower()])
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-cache")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Content-Security-Policy",
                         "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; "
                         "img-src 'self' data: blob:; connect-src 'self'; frame-ancestors 'none'")
        self.end_headers()
        self.wfile.write(data)

    def _video(self, jid):
        job = self.app._jobs.get(str(jid))
        if not job or job["state"] != "done" or not job["output"] or not os.path.isfile(job["output"]):
            return self._deny(404, "no finished video for that job")
        return self._stream(job["output"], "video/mp4")

    def _source(self, path):
        """A footage file from the bins, so it can be previewed before it is cut."""
        try:
            p = self.app._media_file(path, video_only=True)
        except ApiError as e:
            return self._deny(e.code, str(e))
        ctype = {".mp4": "video/mp4", ".m4v": "video/mp4", ".mov": "video/quicktime", ".webm": "video/webm",
                 ".mkv": "video/x-matroska"}.get(p.suffix.lower(), "application/octet-stream")
        return self._stream(str(p), ctype)

    def _stream(self, filepath, ctype):
        size = os.path.getsize(filepath)
        start, end = 0, size - 1
        m = re.match(r"bytes=(\d*)-(\d*)$", self.headers.get("Range") or "")
        if m and (m.group(1) or m.group(2)):
            if m.group(1):
                start = int(m.group(1)); end = min(size - 1, int(m.group(2))) if m.group(2) else size - 1
            else:
                start = max(0, size - int(m.group(2)))
            if start > end or start >= size:
                self.send_response(416); self.send_header("Content-Range", "bytes */%d" % size)
                self.send_header("Content-Length", "0"); self.end_headers(); return
            self.send_response(206); self.send_header("Content-Range", "bytes %d-%d/%d" % (start, end, size))
        else:
            self.send_response(200)
        self.send_header("Content-Type", ctype); self.send_header("Accept-Ranges", "bytes")
        self.send_header("Content-Length", str(end - start + 1)); self.send_header("Cache-Control", "no-store")
        self.end_headers()
        try:
            with open(filepath, "rb") as f:
                f.seek(start); left = end - start + 1
                while left > 0:
                    chunk = f.read(min(262144, left))
                    if not chunk:
                        break
                    self.wfile.write(chunk); left -= len(chunk)
        except (BrokenPipeError, ConnectionResetError):
            self.close_connection = True

    def do_GET(self):
        if not self._gate():
            return
        u = urllib.parse.urlparse(self.path)
        q = urllib.parse.parse_qs(u.query)
        try:
            if u.path == "/api/editor/job":
                return self._json(200, dict(self.app.job_view((q.get("id") or [""])[0]), ok=True))
            if u.path == "/api/editor/video":
                return self._video((q.get("id") or [""])[0])
            if u.path == "/api/editor/source":
                return self._source((q.get("path") or [""])[0])
            if u.path == "/api/session":
                return self._json(200, {"ok": True, "session": self.app.session, "version": VERSION, "app": "BilletWeb",
                                        "platform": platform.system(), "local": self.is_local})
            if u.path == "/api/state":
                return self._json(200, dict(self.app.state(), ok=True))
            if u.path == "/api/bridge":
                return self._json(200, dict(self.app.bridge_view(), ok=True))
            if u.path == "/api/editor/options":
                return self._json(200, {"ok": True, "modes": MODES, "home": str(Path.home()),
                                        "shapes": list(R.SIZES), "styles": list(R.STYLES), "effects": list(R.EFFECTS),
                                        "style_effects": {k: R.style_effects(k) for k in R.STYLES},
                                        "moment_signals": R.moment_signals(),
                                        "ffmpeg": bool(shutil.which("ffmpeg") and shutil.which("ffprobe")),
                                        "engine": (self.app.editor_dir / "scripts" / "BilletQuickEditor-Engine.py").is_file()})
            if u.path == "/api/editor/thumb":
                at = (q.get("at") or [None])[0]
                data = self.app.thumbnail((q.get("path") or [""])[0], at=float(at) if at not in (None, "") else None,
                                          style=(q.get("style") or [None])[0], width=int((q.get("w") or ["320"])[0]))
                self.send_response(200)
                self.send_header("Content-Type", "image/jpeg"); self.send_header("Content-Length", str(len(data)))
                self.send_header("Cache-Control", "private, max-age=600"); self.send_header("X-Content-Type-Options", "nosniff")
                self.end_headers(); self.wfile.write(data)
                return
            if u.path == "/api/fs":
                return self._json(200, dict(self.app.list_dir((q.get("path") or [""])[0]), ok=True))
            if u.path.startswith("/api/"):
                return self._deny(404, "not found")
            return self._static(urllib.parse.unquote(u.path))
        except ApiError as e:
            self._json(e.code, {"ok": False, "error": str(e)})
        except R.RenderError as e:
            self._json(400, {"ok": False, "error": str(e)})
        except ValueError:
            self._json(400, {"ok": False, "error": "a number in the request is not a number"})
        except self.app.bridge_mod.BridgeError as e:
            self._json(400, {"ok": False, "error": str(e)})

    def do_POST(self):
        if not self._gate():
            return
        if not hmac.compare_digest(self.headers.get("X-Billet-Session") or "", self.app.session):
            return self._deny(403, "missing session: reload the page")
        if "application/json" not in (self.headers.get("Content-Type") or ""):
            return self._deny(415, "send JSON")
        try:
            n = int(self.headers.get("Content-Length") or 0)
        except ValueError:
            n = -1
        if n < 0 or n > 262144:
            return self._deny(400, "bad request size")
        try:
            body = json.loads(self.rfile.read(n).decode("utf-8") or "{}")
            if not isinstance(body, dict):
                raise ValueError
        except ValueError:
            return self._json(400, {"ok": False, "error": "invalid JSON"})
        path = urllib.parse.urlparse(self.path).path
        try:
            if path.startswith("/api/bridge/"):
                return self._json(200, {"ok": True, "result": self.app.bridge_post(path[len("/api/bridge/"):], body)})
            if path == "/api/editor/plan":
                return self._json(200, dict(self.app.editor_plan(body), ok=True))
            if path == "/api/editor/media-info":
                return self._json(200, dict(self.app.media_info(body.get("paths")), ok=True))
            if path == "/api/editor/analyze":
                return self._json(200, dict(self.app.analyze_song(body.get("song")), ok=True))
            if path == "/api/editor/render":
                return self._json(200, dict(self.app.start_render(body), ok=True))
            if path == "/api/editor/stop":
                return self._json(200, dict(self.app.stop_job(body.get("id")), ok=True))
            if path == "/api/kill":
                return self._json(200, dict(self.app.kill_switch(), ok=True))
            if path == "/api/quit":
                if not self.is_local:
                    return self._deny(403, "only this machine can close Billet Suite")
                for j in self.app._jobs.values():
                    j["stop"] = True
                self._json(200, {"ok": True, "closing": True})
                self.app.quit_event.set()
                return
            self._json(404, {"ok": False, "error": "not found"})
        except ApiError as e:
            self._json(e.code, {"ok": False, "error": str(e)})
        except R.RenderError as e:
            self._json(400, {"ok": False, "error": str(e)})
        except ValueError:
            self._json(400, {"ok": False, "error": "a number in the request is not a number"})
        except self.app.bridge_mod.BridgeError as e:
            self._json(400, {"ok": False, "error": str(e)})


class QuietServer(ThreadingHTTPServer):
    daemon_threads = True

    def handle_error(self, request, client_address):
        # A browser that stops a video halfway closes the connection: normal, not an error.
        if isinstance(sys.exc_info()[1], (ConnectionResetError, BrokenPipeError, ConnectionAbortedError, TimeoutError)):
            return
        super().handle_error(request, client_address)


def serve(app, host, port):
    Handler.app = app
    return QuietServer((host, port), Handler)


def main(argv=None):
    ap = argparse.ArgumentParser(description="Billet Suite web interface v" + VERSION)
    ap.add_argument("--port", type=int, default=DEFAULT_PORT)
    ap.add_argument("--tailscale", action="store_true", help="also accept Tailscale addresses (needs the access key)")
    ap.add_argument("--bridge-dir"); ap.add_argument("--gateway-dir"); ap.add_argument("--editor-dir"); ap.add_argument("--data-dir")
    ap.add_argument("--bridge-root", help="where the bridge queue lives (default: the bridge folder)")
    args = ap.parse_args(argv)
    app = App(args.bridge_dir, args.gateway_dir, args.editor_dir, args.data_dir, tailscale=args.tailscale,
              bridge_root=args.bridge_root)
    host = "0.0.0.0" if args.tailscale else "127.0.0.1"
    httpd = serve(app, host, args.port)
    print("Billet Suite web %s: open http://127.0.0.1:%d on this machine" % (VERSION, args.port), flush=True)
    if args.tailscale:
        print("From your phone or another computer on Tailscale: http://<this machine's Tailscale name>:%d/?key=%s"
              % (args.port, app.web_key()), flush=True)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    try:
        while not app.quit_event.wait(0.5):
            pass
    except KeyboardInterrupt:
        pass
    httpd.shutdown()
    return 0


if __name__ == "__main__":
    sys.exit(main())
