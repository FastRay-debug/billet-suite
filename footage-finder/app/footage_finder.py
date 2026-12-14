# Footage Finder for Windows - Billet Audio Works
# A window around the Footage Finder page with a private local server (127.0.0.1 only) that:
#   - serves the catalogue, thumbnails and face pictures from the scan folder
#   - streams any clip with seeking; camera formats browsers can't play (.MTS, .MXF, .AVI, .MOV ProRes...) are
#     converted on the fly by the bundled FFmpeg
#   - saves picks, notes and people names to a real file (%APPDATA%\Billet Audio Works\Footage Finder\saved.json)
#   - shows a clip in Explorer, and rebuilds the catalogue
import json, os, re, subprocess, sys, threading, time, urllib.parse, mimetypes
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler

VERSION = "1.1.4"
APP = os.path.dirname(os.path.abspath(sys.executable if getattr(sys, "frozen", False) else __file__))
RES = getattr(sys, "_MEIPASS", APP)
DATA = os.path.join(os.environ.get("APPDATA", os.path.expanduser("~")), "Billet Audio Works", "Footage Finder")
SAVED = os.path.join(DATA, "saved.json")
SETTINGS = os.path.join(DATA, "settings.json")
os.makedirs(DATA, exist_ok=True)
NOWIN = 0x08000000 if os.name == "nt" else 0

def settings():
    s = {"scan": r"E:\Rap Tyght\Book Footage Scan"}
    try: s.update(json.load(open(SETTINGS, encoding="utf-8")))
    except Exception: pass
    return s
def save_settings(s): json.dump(s, open(SETTINGS, "w", encoding="utf-8"), indent=1)
def ffmpeg():
    for p in (os.path.join(APP, "ffmpeg", "ffmpeg.exe"), os.path.join(RES, "ffmpeg", "ffmpeg.exe")):
        if os.path.exists(p): return p
    import shutil
    return shutil.which("ffmpeg")

PLAYABLE = {".mp4", ".m4v", ".webm", ".mov", ".ogv"}   # .mov tried as-is first; the page asks for /convert if it fails
_known = set()
def known_paths():
    # Only files that are in the catalogue may be streamed (the server never serves arbitrary paths).
    global _known
    if not _known:
        try:
            t = open(os.path.join(settings()["scan"], "finder_data.js"), encoding="utf-8").read()
            _known = {r[0].lower() for r in json.loads(t.split("window.CLIPS=", 1)[1].rstrip().rstrip(";"))}
        except Exception: _known = set()
    return _known

class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def _send(self, code, body=b"", ctype="text/plain; charset=utf-8", extra=None):
        self.send_response(code); self.send_header("Content-Type", ctype); self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        for k, v in (extra or {}).items(): self.send_header(k, v)
        self.end_headers()
        if self.command != "HEAD": self.wfile.write(body)
    def _file(self, path, ctype=None):
        try: size = os.path.getsize(path)
        except OSError: return self._send(404, b"not found")
        ctype = ctype or mimetypes.guess_type(path)[0] or "application/octet-stream"
        rng = self.headers.get("Range"); start, end = 0, size - 1
        m = re.match(r"bytes=(\d*)-(\d*)", rng or "")
        if m:
            if m.group(1): start = int(m.group(1)); end = int(m.group(2)) if m.group(2) else size - 1
            else: start = max(0, size - int(m.group(2)))
            end = min(end, size - 1)
            self.send_response(206); self.send_header("Content-Range", f"bytes {start}-{end}/{size}")
        else: self.send_response(200)
        self.send_header("Content-Type", ctype); self.send_header("Accept-Ranges", "bytes"); self.send_header("Content-Length", str(end - start + 1))
        self.end_headers()
        if self.command == "HEAD": return
        with open(path, "rb") as f:
            f.seek(start); left = end - start + 1
            try:
                while left > 0:
                    b = f.read(min(1 << 20, left))
                    if not b: break
                    self.wfile.write(b); left -= len(b)
            except (ConnectionError, OSError): pass
    def do_HEAD(self): self.do_GET()
    def do_GET(self):
        u = urllib.parse.urlparse(self.path); q = urllib.parse.parse_qs(u.query); p = urllib.parse.unquote(u.path)
        scan = settings()["scan"]
        if p in ("/", "/index.html"):
            return self._send(200, open(os.path.join(RES, "page.html"), "rb").read(), "text/html; charset=utf-8")
        if p == "/app.js":
            js = "window.APP=" + json.dumps({"version": VERSION, "scan": scan, "ffmpeg": bool(ffmpeg())}) + ";"
            return self._send(200, js.encode(), "text/javascript")
        if p == "/saved.js":
            d, ver = load_saved()
            return self._send(200, ("window.APP_SAVED=" + json.dumps(d) + ";window.APP_SAVED_VER=" + json.dumps(ver) + ";").encode(), "text/javascript")
        if p in ("/finder_data.js", "/finder_dups.js", "/people.js", "/places.js", "/my_picks.js", "/health.js", "/talk.js"):
            f = os.path.join(scan, p[1:])
            return self._file(f, "text/javascript") if os.path.exists(f) else self._send(200, b"", "text/javascript")
        if p.startswith("/thumbs/") or p.startswith("/faces/"):
            rel = p[1:].replace("/", os.sep)
            if ".." in rel: return self._send(403)
            return self._file(os.path.join(scan, rel))
        if p == "/probe":
            path = (q.get("p") or [""])[0]
            if path.lower() not in known_paths(): return self._send(403)
            ff = ffmpeg(); fp = ff and os.path.join(os.path.dirname(ff), "ffprobe.exe" if os.name == "nt" else "ffprobe")
            try:
                out = subprocess.run([fp if fp and os.path.exists(fp) else "ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                                     capture_output=True, text=True, timeout=20, creationflags=NOWIN).stdout.strip()
                return self._send(200, json.dumps({"seconds": float(out)}).encode(), "application/json")
            except Exception: return self._send(200, b'{"seconds":0}', "application/json")
        if p == "/viewer":
            return self._send(200, VIEWER_HTML.encode(), "text/html; charset=utf-8")
        if p == "/playable":
            path = (q.get("p") or [""])[0]
            if path.lower() not in known_paths(): return self._send(403)
            return self._send(200, json.dumps(playable(path)).encode(), "application/json")
        if p in ("/video", "/convert"):
            path = (q.get("p") or [""])[0]
            if path.lower() not in known_paths(): return self._send(403, b"not in the catalogue")
            if p == "/video": return self._file(path, "video/mp4" if path.lower().endswith((".mov", ".m4v")) else None)
            return self._convert(path, float((q.get("t") or ["0"])[0] or 0))
        return self._send(404, b"not found")
    def _convert(self, path, t, phone=False):
        ff = ffmpeg()
        if not ff: return self._send(500, b"FFmpeg is missing - reinstall Footage Finder")
        enc = h264_encoder()
        vq = (["-c:v", "h264_nvenc", "-preset", "p4", "-cq", "26" if phone else "23"] if enc == "h264_nvenc" else ["-c:v", "libx264", "-preset", "veryfast", "-crf", "26" if phone else "22"])
        cmd = [ff, "-v", "error", "-threads", "0", "-ss", str(t), "-i", path, "-map", "0:v:0", "-map", "0:a:0?",
               "-vf", ("scale=-2:'min(720,ih)'" if phone else "scale=-2:'min(1080,ih)'") + ":flags=fast_bilinear,format=yuv420p"] + vq + ["-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "160k",
               "-movflags", "frag_keyframe+empty_moov+default_base_moof", "-f", "mp4", "pipe:1"]
        pr = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, creationflags=NOWIN)
        self.send_response(200); self.send_header("Content-Type", "video/mp4"); self.send_header("Cache-Control", "no-store"); self.end_headers()
        try:
            while True:
                b = pr.stdout.read(1 << 16)
                if not b: break
                self.wfile.write(b)
        except (ConnectionError, OSError): pass
        finally:
            try: pr.kill()
            except Exception: pass
    def do_POST(self):
        n = int(self.headers.get("Content-Length") or 0); body = self.rfile.read(n) if n else b"{}"
        try: d = json.loads(body or b"{}")
        except Exception: return self._send(400, b"bad json")
        if self.path == "/api/save":
            return self._send(200, json.dumps(save_merged(d)).encode(), "application/json")
        if self.path == "/api/saved":
            dd, ver = load_saved(); return self._send(200, json.dumps({"d": dd, "ver": ver}).encode(), "application/json")
        if self.path == "/api/ver":
            return self._send(200, json.dumps({"ver": load_saved()[1]}).encode(), "application/json")
        if self.path == "/api/phone":
            st = settings()
            if "on" in d:
                st["phone"] = bool(d["on"]);
                if st["phone"] and not st.get("phone_token"): import secrets; st["phone_token"] = secrets.token_urlsafe(18)
                save_settings(st); phone_autostart(st["phone"])
                if st["phone"]: start_phone()
            on = bool(st.get("phone"))
            return self._send(200, json.dumps({"on": on, "running": PHONE["up"], "url": phone_url() if on else "", "error": PHONE["err"]}).encode(), "application/json")
        if self.path in ("/api/move", "/api/unmove", "/api/moves"):
            return self._send(200, json.dumps(moves_api(self.path, d)).encode(), "application/json")
        if self.path in ("/api/export", "/api/still", "/api/proxy", "/api/resolve", "/api/pack"):
            kind = self.path.rsplit("/", 1)[1]
            paths = [d.get("p")] if kind not in ("resolve", "pack") else ([it.get("p") for it in d.get("items", [])] if kind == "resolve" else d.get("paths", []))
            if not all(x and x.lower() in known_paths() for x in paths): return self._send(403, b"not in the catalogue")
            fn = {"export": do_export, "still": do_still, "proxy": do_proxy, "resolve": do_resolve, "pack": do_pack}[kind]
            j = job(kind, lambda jj: fn(jj, d)); return self._send(200, json.dumps(j).encode(), "application/json")
        if self.path == "/api/ai":
            try: return self._send(200, json.dumps(ai_search((d.get("q") or "").strip()[:200])).encode(), "application/json")
            except Exception as e: return self._send(200, json.dumps({"ready": False, "error": str(e)[:200]}).encode(), "application/json")
        if self.path == "/api/similar":
            try: return self._send(200, json.dumps(ai_similar(d.get("p", ""))).encode(), "application/json")
            except Exception as e: return self._send(200, json.dumps({"ready": False, "error": str(e)[:200]}).encode(), "application/json")
        if self.path == "/api/srt":
            try: out = write_srt(d.get("p", "")); return self._send(200, json.dumps({"out": out}).encode(), "application/json")
            except Exception as e: return self._send(200, json.dumps({"error": str(e)[:200]}).encode(), "application/json")
        if self.path == "/api/jobs":
            return self._send(200, json.dumps(list(JOBS.values())[-30:]).encode(), "application/json")
        if self.path == "/api/showfile":
            f = d.get("f", "")
            if f.startswith(exports_dir()) or f.startswith(DEFAULT_EXPORTS) or (f.lower() in known_paths()): subprocess.Popen(["explorer", "/select,", f], creationflags=NOWIN)
            return self._send(200, b"{}", "application/json")
        if self.path == "/api/settings":
            st = settings()
            if "tag_audio" in d: st["tag_audio"] = d["tag_audio"]; save_settings(st)
            if "exports" in d:
                e = (d["exports"] or "").strip()
                if e:
                    try: os.makedirs(e, exist_ok=True); st["exports"] = e
                    except Exception: return self._send(200, b'{"error":"cannot use that folder"}', "application/json")
                else: st.pop("exports", None)
                save_settings(st)
            out = {k: st.get(k) for k in ("scan", "tag_audio")}; out["exports"] = exports_dir()
            return self._send(200, json.dumps(out).encode(), "application/json")
        if self.path == "/api/openexports":
            subprocess.Popen(["explorer", exports_dir()], creationflags=NOWIN); return self._send(200, b"{}", "application/json")
        if self.path == "/api/openfolder":
            path = d.get("p", "")
            if path.lower() in known_paths() and os.path.isdir(os.path.dirname(path)): subprocess.Popen(["explorer", os.path.dirname(path)], creationflags=NOWIN)
            return self._send(200, b"{}", "application/json")
        if self.path == "/api/reveal":
            path = d.get("p", "")
            if path.lower() in known_paths(): subprocess.Popen(["explorer", "/select,", path], creationflags=NOWIN)
            return self._send(200, b"{}", "application/json")
        if self.path == "/api/share":
            # write my_picks.js next to the page so a zip of the scan folder carries Fast's picks
            try:
                s = json.load(open(SAVED, encoding="utf-8")); s["saved"] = time.strftime("%Y-%m-%d %H:%M")
                open(os.path.join(settings()["scan"], "my_picks.js"), "w", encoding="utf-8").write("window.SAVED=" + json.dumps(s, ensure_ascii=False) + ";\n")
                return self._send(200, b'{"ok":true}', "application/json")
            except Exception as e: return self._send(200, json.dumps({"ok": False, "error": str(e)}).encode(), "application/json")
        if self.path == "/api/rebuild":
            global _known
            out = subprocess.run([sys.executable, "--rebuild"] if getattr(sys, "frozen", False) else [sys.executable, __file__, "--rebuild"],
                                 capture_output=True, text=True, creationflags=NOWIN)
            _known = set(); return self._send(200, json.dumps({"log": (out.stdout + out.stderr)[-3000:]}).encode(), "application/json")
        if self.path == "/api/folder":
            new = d.get("scan", "")
            if new and (os.path.exists(os.path.join(new, "finder_data.js")) or os.path.exists(os.path.join(new, "footage_index.json"))):
                s = settings(); s["scan"] = new; save_settings(s); _known.clear(); return self._send(200, b'{"ok":true}', "application/json")
            return self._send(200, b'{"ok":false}', "application/json")
        return self._send(404)

# ---- moving adult clips into a hidden folder (same drive = instant rename; nothing is ever deleted) ----
MOVES = os.path.join(DATA, "moves.json")
def _moves():
    try: return json.load(open(MOVES, encoding="utf-8"))
    except Exception: return []
def moves_api(path, d):
    log = _moves()
    if path == "/api/moves":
        return {"moved": {m["from"]: m["to"] for b in log for m in b["files"] if not b.get("undone")}}
    if path == "/api/move":
        batch = {"at": time.strftime("%Y-%m-%d %H:%M:%S"), "files": []}; skipped = []
        for src in d.get("paths", []):
            if src.lower() not in known_paths() or not os.path.isfile(src): skipped.append(src); continue
            drive, rest = os.path.splitdrive(src)
            dst = os.path.join(drive + os.sep, "Hidden Footage", rest.lstrip("\\/"))
            base, ext = os.path.splitext(dst); k = 1
            while os.path.exists(dst): dst = f"{base} ({k}){ext}"; k += 1
            try:
                os.makedirs(os.path.dirname(dst), exist_ok=True); os.rename(src, dst)   # same drive only: no copying, no risk
                batch["files"].append({"from": src, "to": dst})
            except Exception as e: skipped.append(src)
        if batch["files"]:
            log.append(batch); json.dump(log, open(MOVES, "w", encoding="utf-8"), indent=1)
            hid = os.path.join(DATA, "hidden folders.txt")
            try:
                t = open(hid, encoding="utf-8").read() if os.path.exists(hid) else open(os.path.join(RES, "hidden folders.txt"), encoding="utf-8").read()
                if "hidden footage" not in t.lower(): open(hid, "w", encoding="utf-8").write(t.rstrip() + "\nHidden Footage\n")
            except Exception: pass
        return {"moved": {m["from"]: m["to"] for m in batch["files"]}, "skipped": skipped}
    if path == "/api/unmove":
        back = []
        for b in reversed(log):
            if b.get("undone"): continue
            for m in b["files"]:
                try:
                    if os.path.exists(m["to"]) and not os.path.exists(m["from"]):
                        os.makedirs(os.path.dirname(m["from"]), exist_ok=True); os.rename(m["to"], m["from"]); back.append(m["from"])
                except Exception: pass
            b["undone"] = time.strftime("%Y-%m-%d %H:%M:%S"); break
        json.dump(log, open(MOVES, "w", encoding="utf-8"), indent=1)
        return {"back": back}
    return {}

# ---- editing tools: export clip, grab still, proxy, Send to Resolve (background jobs) ----
DEFAULT_EXPORTS = os.path.join(os.path.expanduser("~"), "Videos", "Footage Finder Exports")
def exports_dir():
    e = settings().get("exports") or DEFAULT_EXPORTS
    try: os.makedirs(e, exist_ok=True); return e
    except Exception: return DEFAULT_EXPORTS
JOBS = {}; _jid = [0]
def job(kind, fn):
    _jid[0] += 1; j = {"id": _jid[0], "kind": kind, "state": "running", "msg": "", "out": "", "at": time.strftime("%H:%M:%S")}; JOBS[j["id"]] = j
    def run():
        try: j["out"] = fn(j) or ""; j["state"] = "done"
        except Exception as e: j["state"] = "failed"; j["msg"] = str(e)[:400]
    threading.Thread(target=run, daemon=True).start(); return j
def safe_name(s): return re.sub(r'[^\w\-. ]+', "_", s).strip()[:80] or "clip"
def ff(args, timeout=None):
    f = ffmpeg()
    if not f: raise RuntimeError("FFmpeg is missing")
    r = subprocess.run([f, "-v", "error", "-y"] + args, capture_output=True, text=True, timeout=timeout, creationflags=NOWIN)
    if r.returncode: raise RuntimeError(r.stderr.strip()[-300:] or "ffmpeg failed")
def probe(path):
    f = ffmpeg(); fp = os.path.join(os.path.dirname(f), "ffprobe.exe" if os.name == "nt" else "ffprobe") if f else "ffprobe"
    if not os.path.exists(fp): import shutil as _sh; fp = _sh.which("ffprobe") or fp
    out = subprocess.run([fp, "-v", "error", "-show_entries", "format=duration:stream=codec_type,width,height,r_frame_rate", "-of", "json", path],
                         capture_output=True, text=True, timeout=30, creationflags=NOWIN).stdout
    d = json.loads(out or "{}"); v = next((x for x in d.get("streams", []) if x.get("codec_type") == "video"), {})
    num, den = (v.get("r_frame_rate") or "25/1").split("/"); fps = float(num) / float(den or 1) if float(den or 1) else 25.0
    return {"dur": float(d.get("format", {}).get("duration") or 0), "w": v.get("width") or 1920, "h": v.get("height") or 1080,
            "fps": fps if 1 < fps < 241 else 25.0, "audio": any(x.get("codec_type") == "audio" for x in d.get("streams", []))}
def do_export(j, d):
    p = d["p"]; a = float(d.get("in") or 0); b = float(d.get("out") or 0); vert = bool(d.get("vertical")); tag = d.get("tag")
    an = float(d.get("ana") or 1); desq = f"scale=trunc(iw*{an}/2)*2:ih,setsar=1," if an != 1 else ""
    pr = probe(p); b = b if b > a else pr["dur"]
    sub = "Vertical 9x16" if vert else "Clips"; os.makedirs(os.path.join(exports_dir(), sub), exist_ok=True)
    out = os.path.join(exports_dir(), sub, f"{safe_name(os.path.splitext(os.path.basename(p))[0])} {int(a)}-{int(b)}s{' 9x16' if vert else ''}.mp4")
    args = ["-ss", f"{a:.3f}", "-to", f"{b:.3f}", "-i", p]
    vf = desq + ("scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,setsar=1" if vert else "scale='min(3840,iw)':-2")
    if tag and os.path.exists(tag):
        args += ["-i", tag]
        if pr["audio"]:
            fc = f"[0:v]{vf}[v];[1:a]adelay=2000|2000,volume=0.9[t];[0:a][t]amix=inputs=2:duration=first:normalize=0[a]"
        else:
            fc = f"[0:v]{vf}[v];[1:a]adelay=2000|2000,apad[a]"
        args += ["-filter_complex", fc, "-map", "[v]", "-map", "[a]"]
    else:
        args += ["-vf", vf, "-map", "0:v:0", "-map", "0:a:0?"]
    args += ["-t", f"{b - a:.3f}", "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", out]
    j["msg"] = "exporting…"; ff(args); return out
def do_still(j, d):
    p = d["p"]; t = float(d.get("t") or 0)
    from PIL import Image, ImageFilter, ImageStat
    import tempfile, glob
    tmp = tempfile.mkdtemp(); best = (None, -1)
    an = float(d.get("ana") or 1)
    ff(["-ss", f"{max(0, t - 0.5):.3f}", "-i", p, "-t", "1", "-vf", (f"scale=trunc(iw*{an}/2)*2:ih,setsar=1," if an != 1 else "") + "fps=10", os.path.join(tmp, "f%03d.png")])
    for f in sorted(glob.glob(os.path.join(tmp, "*.png"))):
        im = Image.open(f).convert("L"); im.thumbnail((960, 960))
        sharp = ImageStat.Stat(im.filter(ImageFilter.FIND_EDGES)).var[0]
        if sharp > best[1]: best = (f, sharp)
    if not best[0]: raise RuntimeError("could not read a frame there")
    os.makedirs(os.path.join(exports_dir(), "Stills"), exist_ok=True)
    out = os.path.join(exports_dir(), "Stills", f"{safe_name(os.path.splitext(os.path.basename(p))[0])} at {t:.1f}s.png")
    import shutil as _sh; _sh.copy2(best[0], out); _sh.rmtree(tmp, ignore_errors=True); return out
def do_proxy(j, d):
    p = d["p"]; folder = os.path.join(os.path.dirname(p), "Proxies"); os.makedirs(folder, exist_ok=True)
    out = os.path.join(folder, os.path.splitext(os.path.basename(p))[0] + "_proxy.mp4")
    if os.path.exists(out): return out
    j["msg"] = "making proxy…"
    ff(["-i", p, "-map", "0:v:0", "-map", "0:a:0?", "-vf", "scale=-2:'min(720,ih)'", "-c:v", "libx264", "-preset", "veryfast", "-crf", "23",
        "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "128k", out]); return out
def do_resolve(j, d):
    # FCPXML 1.9 timeline: Resolve > File > Import > Timeline. Notes become markers; in/out points are kept.
    from xml.sax.saxutils import quoteattr
    items = d.get("items", []); name = safe_name(d.get("name") or "Footage Finder")
    if not items: raise RuntimeError("no clips")
    fps = 30; fr = f"100/{fps * 100}s"
    tc = lambda sec: f"{int(round(sec * fps * 100))}/{fps * 100}s"
    res, spine, off = [], [], 0.0
    for i, it in enumerate(items):
        j["msg"] = f"reading clip {i + 1}/{len(items)}"
        pr = probe(it["p"]); a = float(it.get("in") or 0); b = float(it.get("out") or 0) or pr["dur"]
        if b <= a: b = pr["dur"]
        dur = max(0.04, b - a); uri = "file:///" + urllib.parse.quote(it["p"].replace("\\", "/").lstrip("/"), safe="/:")
        res.append(f'<format id="f{i}" frameDuration="{fr}" width="{pr["w"]}" height="{pr["h"]}"/>')
        res.append(f'<asset id="a{i}" name={quoteattr(os.path.basename(it["p"]))} start="0s" duration="{tc(pr["dur"])}" hasVideo="1" hasAudio="{1 if pr["audio"] else 0}" format="f{i}"><media-rep kind="original-media" src={quoteattr(uri)}/></asset>')
        mk = f'<marker start="{tc(a)}" duration="{fr}" value={quoteattr(it["note"][:250])}/>' if it.get("note") else ""
        spine.append(f'<asset-clip ref="a{i}" name={quoteattr(os.path.basename(it["p"]))} offset="{tc(off)}" start="{tc(a)}" duration="{tc(dur)}" format="f{i}">{mk}</asset-clip>')
        off += dur
    xml = (f'<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE fcpxml>\n<fcpxml version="1.9"><resources><format id="tl" frameDuration="{fr}" width="1920" height="1080"/>'
           + "".join(res) + f'</resources><library><event name={quoteattr(name)}><project name={quoteattr(name)}><sequence format="tl" duration="{tc(off)}" tcStart="0s">'
           + f'<spine>{"".join(spine)}</spine></sequence></project></event></library></fcpxml>\n')
    os.makedirs(os.path.join(exports_dir(), "Resolve"), exist_ok=True)
    out = os.path.join(exports_dir(), "Resolve", name + ".fcpxml"); open(out, "w", encoding="utf-8").write(xml); return out

def do_pack(j, d):
    # A share pack: the Footage Finder page with only these clips (+ their pictures, faces, notes), and optionally the
    # videos themselves in a clips\ folder so it plays on any PC. Adult clips never go in.
    import zipfile
    scan = settings()["scan"]; paths = set(d.get("paths", []))
    t = open(os.path.join(scan, "finder_data.js"), encoding="utf-8").read()
    rows = [r for r in json.loads(t.split("window.CLIPS=", 1)[1].rstrip().rstrip(";")) if r[0] in paths]
    try: saved = json.load(open(SAVED, encoding="utf-8"))
    except Exception: saved = {}
    adult = saved.get("adult", {}); auto = {}
    try:
        pj = open(os.path.join(scan, "people.js"), encoding="utf-8").read(); i = pj.index("window.CLIP_ADULT=") + 18; auto = json.loads(pj[i:pj.index(";\n", i)])
    except Exception: pass
    rows = [r for r in rows if not (adult[r[0]] if r[0] in adult else r[0] in auto)]
    keep = {r[0] for r in rows}
    sub = lambda m: {k: v for k, v in (m or {}).items() if k in keep}
    out_saved = {"picks": sub(saved.get("picks")), "notes": sub(saved.get("notes")), "names": saved.get("names", {}), "tags": sub(saved.get("tags")),
                 "places": sub(saved.get("places")), "flags": sub(saved.get("flags")), "flagdefs": saved.get("flagdefs", {}), "marks": sub(saved.get("marks"))}
    name = safe_name(d.get("name") or "Footage pack"); os.makedirs(os.path.join(exports_dir(), "Share packs"), exist_ok=True)
    out = os.path.join(exports_dir(), "Share packs", name + ".zip"); tmp = out + ".part"
    with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as z:
        if d.get("clips"):
            used = set()
            for k, r in enumerate(rows):
                j["msg"] = f"copying clip {k + 1}/{len(rows)}"
                rel = "clips/" + safe_name(os.path.splitext(r[3])[0]) + os.path.splitext(r[3])[1].lower()
                n = 1
                while rel in used: rel = f"clips/{safe_name(os.path.splitext(r[3])[0])} ({n}){os.path.splitext(r[3])[1].lower()}"; n += 1
                used.add(rel)
                try: z.write(r[0], rel, compress_type=zipfile.ZIP_STORED)
                except Exception: continue
                for m in ("picks", "notes", "tags", "places", "flags", "marks"):
                    if r[0] in out_saved[m]: out_saved[m][rel] = out_saved[m].pop(r[0])
                r[0] = rel
        z.writestr("finder_data.js", "window.BUILT=" + json.dumps(time.strftime("%Y-%m-%d %H:%M")) + ";\nwindow.CLIPS=" + json.dumps(rows, ensure_ascii=False) + ";\n")
        z.writestr("my_picks.js", "window.SAVED=" + json.dumps(out_saved, ensure_ascii=False) + ";\n")
        z.write(os.path.join(RES, "Footage Finder.html"), "Footage Finder.html")
        for r in rows:
            if r[7] and os.path.exists(os.path.join(scan, "thumbs", r[7])): z.write(os.path.join(scan, "thumbs", r[7]), "thumbs/" + r[7])
        z.writestr("README.txt", f"{name}\r\n\r\nUnzip, then open Footage Finder.html in Chrome or Edge.\r\n{len(rows)} clips. Made with Footage Finder (Billet Audio Works).\r\n")
    os.replace(tmp, out); return out

# ---- AI search (meaning of the pictures), find similar, subtitles: uses files the tower's Footage AI scans write ----
_AI = {"stamp": None}
def ai_load():
    scan = settings()["scan"]; ef = os.path.join(scan, "search_emb.npy")
    if not os.path.exists(ef): return None
    st = os.path.getmtime(ef)
    if _AI["stamp"] != st:
        import numpy as np, onnxruntime as ort
        from tokenizers import Tokenizer
        E = np.load(ef).astype(np.float32); idx = json.load(open(os.path.join(scan, "search_index.json"), encoding="utf-8"))
        tok = Tokenizer.from_file(os.path.join(scan, "clip_tokenizer.json")); tok.enable_padding(length=77, pad_id=49407); tok.enable_truncation(77)
        txt = ort.InferenceSession(os.path.join(scan, "clip_text_q.onnx"), providers=["CPUExecutionProvider"])
        by = {}
        for k, (p, t) in enumerate(idx): by.setdefault(p, []).append(k)
        _AI.update(stamp=st, E=E, idx=idx, tok=tok, txt=txt, by=by)
    return _AI
def ai_search(q, n=600):
    import numpy as np
    A = ai_load()
    if not A: return {"ready": False}
    ids = np.array([A["tok"].encode("a photo of " + q).ids], np.int64)
    e = A["txt"].run(None, {"input_ids": ids})[0][0]; e = e / np.linalg.norm(e)
    sc = A["E"] @ e; best = {}
    for k in np.argsort(-sc)[: n * 6]:
        p, t = A["idx"][k]
        if p not in best: best[p] = (float(sc[k]), t)
        if len(best) >= n: break
    top = max((v[0] for v in best.values()), default=0)
    return {"ready": True, "hits": [[p, round(v[0], 4), v[1]] for p, v in best.items() if v[0] >= top - 0.07]}
def ai_similar(path, n=120):
    import numpy as np
    A = ai_load()
    if not A or path not in A["by"]: return {"ready": bool(A), "hits": []}
    q = A["E"][A["by"][path]].mean(0); q /= np.linalg.norm(q); sc = A["E"] @ q; best = {}
    for k in np.argsort(-sc)[: n * 8]:
        p, t = A["idx"][k]
        if p != path and p not in best: best[p] = (float(sc[k]), t)
        if len(best) >= n: break
    return {"ready": True, "hits": [[p, round(v[0], 4), v[1]] for p, v in best.items()]}
def write_srt(path):
    t = open(os.path.join(settings()["scan"], "talk.js"), encoding="utf-8").read(); T = json.loads(t.split("=", 1)[1].rstrip().rstrip(";"))
    segs = T.get(path) or []
    if not segs: raise RuntimeError("no speech found in this clip")
    f = lambda x: f"{int(x // 3600):02}:{int(x % 3600 // 60):02}:{int(x % 60):02},{int(x * 1000 % 1000):03}"
    os.makedirs(os.path.join(exports_dir(), "Subtitles"), exist_ok=True)
    out = os.path.join(exports_dir(), "Subtitles", os.path.splitext(os.path.basename(path))[0] + ".srt")
    open(out, "w", encoding="utf-8").write("\n".join(f"{i}\n{f(a)} --> {f(b)}\n{tx}\n" for i, (a, b, tx) in enumerate(segs, 1))); return out

# ---- saving with sync: the PC window and the phone both save here; changes are merged key by key ----
KEYS = ("picks", "notes", "names", "tags", "removed", "adult", "places", "flags", "flagdefs", "marks", "boards", "anam")
_save_lock = threading.Lock()
def load_saved():
    try: d = json.load(open(SAVED, encoding="utf-8")); ver = os.stat(SAVED).st_mtime_ns
    except Exception: d, ver = None, 0
    return d, ver
def save_merged(d):
    with _save_lock:
        cur, ver = load_saved(); cur = cur or {}
        mine = {k: d.get(k, {}) for k in KEYS}; base = d.get("_base"); bver = d.get("_ver")
        if base is None or bver == ver or not cur:
            out = mine
        else:   # someone else saved since this device last synced: apply only this device's changes on top
            out = {}
            for k in KEYS:
                c, m, b = cur.get(k, {}) or {}, mine.get(k, {}) or {}, (base.get(k, {}) or {})
                if isinstance(m, dict) and "list" in m or isinstance(c, dict) and "list" in c:
                    out[k] = m if json.dumps(m, sort_keys=True) != json.dumps(b, sort_keys=True) else c; continue
                r = dict(c)
                for key in set(m) | set(b):
                    if key not in m: r.pop(key, None)
                    elif json.dumps(m.get(key), sort_keys=True) != json.dumps(b.get(key), sort_keys=True): r[key] = m[key]
                out[k] = r
        tmp = SAVED + ".tmp"; json.dump(out, open(tmp, "w", encoding="utf-8"), ensure_ascii=False); os.replace(tmp, SAVED)
        nv = os.stat(SAVED).st_mtime_ns
        return {"ver": nv, "merged": out if out != mine else None}

# ---- phone access: a second door, only for Tailscale devices, with a private token ----
import ipaddress
PHONE = {"up": False, "err": ""}; PHONE_PORT = 8765
TAILNET = [ipaddress.ip_network(n) for n in ("127.0.0.0/8", "::1/128", "100.64.0.0/10", "fd7a:115c:a1e0::/48")]
def phone_url():
    st = settings(); host = st.get("phone_host") or "ryzen9tower.tailf1d39e.ts.net"
    return f"http://{host}:{PHONE_PORT}/?t={st.get('phone_token', '')}"
class PH(H):
    def _ok(self):
        try: ip = ipaddress.ip_address(self.client_address[0].replace("::ffff:", ""))
        except Exception: return False
        if not any(ip in n for n in TAILNET): self._send(403, b"Footage Finder phone access works only over Tailscale"); return False
        tok = settings().get("phone_token") or ""
        u = urllib.parse.urlparse(self.path); q = urllib.parse.parse_qs(u.query)
        if tok and (q.get("t") or [""])[0] == tok:
            self.send_response(302); self.send_header("Set-Cookie", f"ff_t={tok}; Max-Age=315360000; Path=/; HttpOnly; SameSite=Lax"); self.send_header("Location", "/"); self.end_headers(); return False
        if not tok or f"ff_t={tok}" not in (self.headers.get("Cookie") or ""):
            self._send(401, "<html><body style='background:#0e0f12;color:#eee;font:18px sans-serif;padding:30px'>Open the phone link from Footage Finder on your PC (📱 Phone button) once – after that this phone stays signed in.</body></html>".encode(), "text/html; charset=utf-8"); return False
        return True
    def do_GET(self):
        if not self._ok(): return
        u = urllib.parse.urlparse(self.path)
        if u.path == "/video":   # phones get a light 720p stream for big camera files
            path = (urllib.parse.parse_qs(u.query).get("p") or [""])[0]
            try:
                if path.lower() in known_paths() and os.path.getsize(path) / max(1, probe_dur(path)) > 1_500_000:
                    return self._convert(path, 0, phone=True)
            except Exception: pass
        if u.path == "/convert":
            q = urllib.parse.parse_qs(u.query); path = (q.get("p") or [""])[0]
            if path.lower() not in known_paths(): return self._send(403)
            return self._convert(path, float((q.get("t") or ["0"])[0] or 0), phone=True)
        if u.path == "/app.js":
            js = "window.APP=" + json.dumps({"version": VERSION, "scan": settings()["scan"], "ffmpeg": bool(ffmpeg()), "phone": True}) + ";"
            return self._send(200, js.encode(), "text/javascript")
        return H.do_GET(self)
    def do_POST(self):
        if not self._ok(): return
        if self.path in ("/api/reveal", "/api/openfolder", "/api/showfile", "/api/openexports", "/api/rebuild", "/api/folder", "/api/phone"):
            return self._send(200, b'{"phone":true}', "application/json")   # PC-only actions
        return H.do_POST(self)
_durs = {}
def probe_dur(path):
    if path not in _durs:
        try: _durs[path] = probe(path)["dur"] or 1
        except Exception: _durs[path] = 1
    return _durs[path]
def phone_autostart(on):
    # Starts the phone door with Windows (hidden), so the phone works even when the Footage Finder window is closed.
    if os.name != "nt" or not getattr(sys, "frozen", False): return
    lnk = os.path.join(os.environ.get("APPDATA", ""), r"Microsoft\Windows\Start Menu\Programs\Startup\Footage Finder phone access.lnk")
    if not on:
        try: os.remove(lnk)
        except Exception: pass
        return
    ps = f"$s=(New-Object -ComObject WScript.Shell).CreateShortcut('{lnk}');$s.TargetPath='{sys.executable}';$s.Arguments='--server';$s.WindowStyle=7;$s.Save()"
    subprocess.run(["powershell", "-NoProfile", "-WindowStyle", "Hidden", "-Command", ps], creationflags=NOWIN)
    if not PHONE["up"]: subprocess.Popen([sys.executable, "--server"], creationflags=NOWIN)
def start_phone():
    if PHONE["up"] or not settings().get("phone"): return
    try:   # IPv4: Tailscale gives the tower a 100.x address; the door checks every caller is on Tailscale
        srv = ThreadingHTTPServer(("0.0.0.0", PHONE_PORT), PH)
        threading.Thread(target=srv.serve_forever, daemon=True).start(); PHONE["up"] = True; PHONE["err"] = ""
    except OSError as e:
        PHONE["err"] = "port 8765 is busy (the background Footage Finder phone server may already be running - that's fine)" if "in use" in str(e).lower() or getattr(e, "winerror", 0) == 10048 else str(e)

# ---- can the built-in player show this file as it is? (FX30 XAVC HS/S-I = 10-bit 4:2:2 HEVC/H.264: no -> convert) ----
_PLAY = {}
def playable(path):
    if path in _PLAY: return _PLAY[path]
    ff = ffmpeg(); fp = os.path.join(os.path.dirname(ff), "ffprobe.exe" if os.name == "nt" else "ffprobe") if ff else "ffprobe"
    if not os.path.exists(fp): import shutil as _sh; fp = _sh.which("ffprobe") or fp
    info = {"direct": False, "dur": 0, "why": ""}
    try:
        out = subprocess.run([fp, "-v", "error", "-show_entries", "format=duration,format_name:stream=codec_type,codec_name,pix_fmt,profile", "-of", "json", path],
                             capture_output=True, text=True, timeout=30, creationflags=NOWIN).stdout
        d = json.loads(out or "{}"); v = next((x for x in d.get("streams", []) if x.get("codec_type") == "video"), {})
        a = next((x for x in d.get("streams", []) if x.get("codec_type") == "audio"), None)
        fmt = d.get("format", {}).get("format_name", ""); info["dur"] = float(d.get("format", {}).get("duration") or 0)
        vc, pf = v.get("codec_name", ""), v.get("pix_fmt", "")
        ok_v = (vc == "h264" and pf in ("yuv420p", "yuvj420p")) or (vc in ("vp8", "vp9", "av1") and pf == "yuv420p")
        ok_a = a is None or a.get("codec_name") in ("aac", "mp3", "opus", "vorbis")
        ok_c = any(x in fmt for x in ("mp4", "mov", "webm", "matroska"))
        info["direct"] = bool(ok_v and ok_a and ok_c)
        info["why"] = "" if info["direct"] else f"{vc} {pf} {a.get('codec_name') if a else ''}".strip()
    except Exception as e: info["why"] = "probe failed"
    _PLAY[path] = info; return info
_ENC = {}
def h264_encoder():
    # NVIDIA's video encoder chip (if there) keeps converting smooth even for 4K 10-bit; falls back to x264
    if "e" not in _ENC:
        _ENC["e"] = "libx264"
        try:
            ff = ffmpeg(); r = subprocess.run([ff, "-v", "error", "-f", "lavfi", "-i", "color=c=black:s=256x144:d=0.2", "-c:v", "h264_nvenc", "-f", "null", "-"],
                                              capture_output=True, timeout=20, creationflags=NOWIN)
            if r.returncode == 0: _ENC["e"] = "h264_nvenc"
        except Exception: pass
    return _ENC["e"]

def rebuild():
    hid = os.path.join(DATA, "hidden folders.txt")
    if not os.path.exists(hid):
        import shutil; shutil.copy2(os.path.join(RES, "hidden folders.txt"), hid)
    os.environ["FF_HIDDEN"] = hid
    sys.argv = [sys.argv[0], settings()["scan"]]
    sys.path.insert(0, RES); import runpy
    runpy.run_path(os.path.join(RES, "build_finder.py"), run_name="__main__")
    if os.path.exists(SAVED):   # the app's own saves are the real ones: carry them into the shareable copy
        s = json.load(open(SAVED, encoding="utf-8")); s["saved"] = time.strftime("%Y-%m-%d %H:%M")
        open(os.path.join(settings()["scan"], "my_picks.js"), "w", encoding="utf-8").write("window.SAVED=" + json.dumps(s, ensure_ascii=False) + ";\n")
        print(f"App saves carried into my_picks.js: {len(s.get('picks', {}))} picks, {len(s.get('names', {}))} people names, {len(s.get('tags', {}))} clips tagged by hand")

VIEWER_HTML = """<!DOCTYPE html><html><head><meta charset="utf-8"><style>html,body{margin:0;height:100%;background:#000;overflow:hidden;cursor:none}
video{width:100%;height:100%;object-fit:contain;background:#000}#h{position:fixed;top:12px;right:16px;color:#888;font:13px sans-serif;opacity:.0;transition:opacity .4s}
body:hover #h{opacity:1}</style></head><body><video id="v" autoplay playsinline></video><div id="h">Esc closes · Space play/pause · ← → 10 s</div><script>
const q=new URLSearchParams(location.search),p=q.get("p"),t=+q.get("t")||0,an=+q.get("ana")||1,v=document.getElementById("v");
let off=0,conv=false;const conv0=s=>{conv=true;off=s;v.src="/convert?p="+encodeURIComponent(p)+"&t="+s.toFixed(1);v.play().catch(()=>{})};
if(an!==1){v.style.objectFit="fill";const fit=()=>{if(!v.videoWidth)return;const ar=v.videoWidth/v.videoHeight*an;let w=innerWidth,h=w/ar;if(h>innerHeight){h=innerHeight;w=h*ar}
v.style.width=w+"px";v.style.height=h+"px";v.style.margin=((innerHeight-h)/2)+"px auto";v.style.display="block"};v.addEventListener("loadedmetadata",fit);addEventListener("resize",fit)}
fetch("/playable?p="+encodeURIComponent(p)).then(r=>r.json()).then(j=>{if(!j.direct)conv0(t);else{v.src="/video?p="+encodeURIComponent(p);v.onloadedmetadata=()=>{v.currentTime=t;v.play().catch(()=>{})}}});
const pos=()=>conv?off+v.currentTime:v.currentTime;
addEventListener("keydown",e=>{if(e.key==="Escape"||e.code==="Backquote"){window.pywebview&&window.pywebview.api.close_viewer()}
else if(e.key===" "){e.preventDefault();v.paused?v.play():v.pause()}else if(e.key==="ArrowRight"||e.key==="ArrowLeft"){const n=Math.max(0,pos()+(e.key==="ArrowRight"?10:-10));conv?conv0(n):v.currentTime=n}});
</script></body></html>"""
VIEWER = {"w": None}; BASE = {"url": ""}
class Api:   # functions the page can call through pywebview
    def second_screen(self, path, t=0, ana=1):
        # Ctrl+~ : play this clip full screen on the second monitor (the main window keeps working)
        import webview
        if path.lower() not in known_paths(): return "not in catalogue"
        scr = webview.screens if hasattr(webview, "screens") else []
        if len(scr) < 2: return "one screen"
        self.close_viewer()
        url = f"{BASE['url']}viewer?p={urllib.parse.quote(path)}&t={float(t):.1f}&ana={float(ana)}"
        VIEWER["w"] = webview.create_window("Footage Finder - second screen", url, screen=scr[1], fullscreen=True, background_color="#000000", js_api=self)
        return "ok"
    def close_viewer(self):
        w = VIEWER.get("w")
        if w:
            VIEWER["w"] = None
            try: w.destroy()
            except Exception: pass
        return True
    def fullscreen(self, on=True):
        import webview
        w = webview.windows[0]
        if bool(on) != bool(getattr(self, "_fs", False)): w.toggle_fullscreen(); self._fs = bool(on)
        return self._fs
    def pick_file(self):
        import webview
        r = webview.windows[0].create_file_dialog(webview.OPEN_DIALOG, file_types=("Audio (*.wav;*.mp3;*.m4a;*.aif;*.aiff;*.flac)", "All files (*.*)"))
        return r[0] if r else ""
    def pick_folder(self):
        import webview
        r = webview.windows[0].create_file_dialog(webview.FOLDER_DIALOG)
        return r[0] if r else ""

def main():
    if "--rebuild" in sys.argv: return rebuild()
    start_phone()
    if "--server" in sys.argv:   # background phone server (starts with Windows when phone access is on)
        if not PHONE["up"]: return
        while True: time.sleep(3600)
    srv = ThreadingHTTPServer(("127.0.0.1", 0), H); port = srv.server_address[1]
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    url = f"http://127.0.0.1:{port}/"; BASE["url"] = url
    if "--serve" in sys.argv:   # test mode: just the server
        print(url, flush=True); open(os.path.join(DATA, "test_port.txt"), "w").write(str(port))
        while True: time.sleep(3600)
    import webview
    webview.create_window(f"Footage Finder {VERSION} - Billet Audio Works", url, width=1500, height=950, min_size=(900, 600),
                          background_color="#0e0f12", js_api=Api())
    webview.start(private_mode=False, storage_path=os.path.join(DATA, "webview"))

if __name__ == "__main__":
    main()
