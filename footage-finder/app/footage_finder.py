# Footage Finder for Windows - Billet Audio Works
# A window around the Footage Finder page with a private local server (127.0.0.1 only) that:
#   - serves the catalogue, thumbnails and face pictures from the scan folder
#   - streams any clip with seeking; camera formats browsers can't play (.MTS, .MXF, .AVI, .MOV ProRes...) are
#     converted on the fly by the bundled FFmpeg
#   - saves picks, notes and people names to a real file (%APPDATA%\Billet Audio Works\Footage Finder\saved.json)
#   - shows a clip in Explorer, and rebuilds the catalogue
import json, os, re, subprocess, sys, threading, time, urllib.parse, mimetypes
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler

VERSION = "1.0.0"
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
            try: d = json.load(open(SAVED, encoding="utf-8"))
            except Exception: d = None
            return self._send(200, ("window.APP_SAVED=" + json.dumps(d) + ";").encode(), "text/javascript")
        if p in ("/finder_data.js", "/people.js", "/places.js", "/my_picks.js"):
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
        if p in ("/video", "/convert"):
            path = (q.get("p") or [""])[0]
            if path.lower() not in known_paths(): return self._send(403, b"not in the catalogue")
            if p == "/video": return self._file(path, "video/mp4" if path.lower().endswith((".mov", ".m4v")) else None)
            return self._convert(path, float((q.get("t") or ["0"])[0] or 0))
        return self._send(404, b"not found")
    def _convert(self, path, t):
        ff = ffmpeg()
        if not ff: return self._send(500, b"FFmpeg is missing - reinstall Footage Finder")
        cmd = [ff, "-v", "error", "-ss", str(t), "-i", path, "-map", "0:v:0", "-map", "0:a:0?", "-vf", "scale=-2:'min(1080,ih)'",
               "-c:v", "libx264", "-preset", "veryfast", "-crf", "22", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "160k",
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
            tmp = SAVED + ".tmp"; json.dump({k: d.get(k, {}) for k in ("picks", "notes", "names", "tags", "removed", "adult", "places", "flags", "flagdefs")}, open(tmp, "w", encoding="utf-8"), ensure_ascii=False)
            os.replace(tmp, SAVED); return self._send(200, b"{}", "application/json")
        if self.path in ("/api/move", "/api/unmove", "/api/moves"):
            return self._send(200, json.dumps(moves_api(self.path, d)).encode(), "application/json")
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

class Api:   # functions the page can call through pywebview
    def pick_folder(self):
        import webview
        r = webview.windows[0].create_file_dialog(webview.FOLDER_DIALOG)
        return r[0] if r else ""

def main():
    if "--rebuild" in sys.argv: return rebuild()
    srv = ThreadingHTTPServer(("127.0.0.1", 0), H); port = srv.server_address[1]
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    url = f"http://127.0.0.1:{port}/"
    if "--serve" in sys.argv:   # test mode: just the server
        print(url, flush=True); open(os.path.join(DATA, "test_port.txt"), "w").write(str(port))
        while True: time.sleep(3600)
    import webview
    webview.create_window(f"Footage Finder {VERSION} - Billet Audio Works", url, width=1500, height=950, min_size=(900, 600),
                          background_color="#0e0f12", js_api=Api())
    webview.start(private_mode=False, storage_path=os.path.join(DATA, "webview"))

if __name__ == "__main__":
    main()
