# Footage AI - free, local scans for Footage Finder (Billet Audio Works). Read-only on the footage. Nothing uploaded.
#   --setup    install what the scans need into this venv + download/verify the free models, then a small test
#   --health   CPU: playable? codec/size/fps/audio for every clip + the best few seconds of each clip
#   --search   GPU: picture "meaning" of ~1 frame every 30 s per clip, so the search box understands "drag race at night"
#   --talk     GPU: what people say (Whisper small, any language) -> talk search + subtitles
#   --nightly  CPU: scan for new footage, rebuild, places, health; then queue the GPU scans in the Tower Runner line
# Every scan resumes where it stopped and only does new clips.
import argparse, base64, glob, hashlib, io, json, os, re, shutil, subprocess, sys, time, zipfile, urllib.request
HERE = os.path.dirname(os.path.abspath(__file__))
ap = argparse.ArgumentParser()
for m in ("setup", "health", "search", "talk", "nightly"): ap.add_argument("--" + m, action="store_true")
ap.add_argument("--scan", default=r"E:\Rap Tyght\Book Footage Scan")
ap.add_argument("--limit", type=int, default=0)
ap.add_argument("--match", default="")
ap.add_argument("--cpu", action="store_true")
ap.add_argument("--log", default="")
A = ap.parse_args()
SCAN = A.scan; MODELS = os.path.join(HERE, "models"); WORK = os.path.join(SCAN, "ai_work"); os.makedirs(WORK, exist_ok=True)
LOG = A.log or os.path.join(HERE, "footage ai log.txt")
NOWIN = 0x08000000 if os.name == "nt" else 0
def log(*a):
    s = time.strftime("%Y-%m-%d %H:%M:%S ") + " ".join(str(x) for x in a); print(s, flush=True)
    with open(LOG, "a", encoding="utf-8") as f: f.write(s + "\n")
def clips():
    t = open(os.path.join(SCAN, "finder_data.js"), encoding="utf-8").read()
    rows = json.loads(t.split("window.CLIPS=", 1)[1].rstrip().rstrip(";"))
    if A.match: rows = [r for r in rows if A.match.lower() in r[0].lower()]
    return rows
def tool(name):
    for p in (shutil.which(name), os.path.expandvars(rf"%LOCALAPPDATA%\Programs\FFmpeg\{name}.exe"),
              os.path.expandvars(rf"%LOCALAPPDATA%\Billet Audio Works\Footage Finder\ffmpeg\{name}.exe")):
        if p and os.path.exists(p): return p
    try:
        import imageio_ffmpeg
        if name == "ffmpeg": return imageio_ffmpeg.get_ffmpeg_exe()
    except Exception: pass
    raise SystemExit(f"FAILED: {name} not found")
def write_js(name, var, obj):
    tmp = os.path.join(SCAN, name + ".tmp")
    with open(tmp, "w", encoding="utf-8") as f: f.write(f"window.{var}=" + json.dumps(obj, ensure_ascii=False, separators=(",", ":")) + ";\n")
    os.replace(tmp, os.path.join(SCAN, name))
def load_done(fn):
    d = {}
    p = os.path.join(WORK, fn)
    if os.path.exists(p):
        for line in open(p, encoding="utf-8"):
            try: x = json.loads(line); d[x["p"]] = x
            except Exception: pass
    return d

# ---------------------------------------------------------------- models
HF = "https://huggingface.co/Xenova/clip-vit-base-patch32/resolve/main/"
MODEL_FILES = {"clip_vision.onnx": (HF + "onnx/vision_model.onnx", "fd6e1402a588279d1723c7534d4bcba5bc0b14b47dfab0e46f8c47b8270d7d40"),
               "clip_text_q.onnx": (HF + "onnx/text_model_quantized.onnx", "73baab855d406190da9faa498cfedf65f15cf309f4cc7385b7b032e6d08e5c3a"),
               "clip_tokenizer.json": (HF + "tokenizer.json", "f7f3b7af117d467b58374797691a6438d3e6b9e9cef800dfd5dced7f697a90cd")}
def sha(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""): h.update(b)
    return h.hexdigest()
def get_models():
    os.makedirs(MODELS, exist_ok=True)
    for name, (url, want) in MODEL_FILES.items():
        p = os.path.join(MODELS, name)
        if os.path.exists(p) and sha(p) == want: continue
        log("downloading", name); urllib.request.urlretrieve(url, p + ".part")
        if sha(p + ".part") != want: raise SystemExit(f"FAILED: checksum {name}")
        os.replace(p + ".part", p)
    log("models OK (CLIP ViT-B/32, MIT license)")

def setup():
    pk = ["onnxruntime-directml", "opencv-python-headless", "numpy", "faster-whisper", "nvidia-cublas-cu12", "nvidia-cudnn-cu12==9.*"]
    r = subprocess.run([sys.executable, "-m", "pip", "install", "-q", "--disable-pip-version-check"] + pk, capture_output=True, text=True)
    log("pip:", (r.stdout + r.stderr)[-600:] or "ok")
    get_models()
    log("Whisper GPU check:", whisper_device())

# ---------------------------------------------------------------- health + best part (CPU)
def fps_of(v):
    try:
        n, d = (v.get("r_frame_rate") or "0/1").split("/"); return round(float(n) / float(d), 2) if float(d) else 0
    except Exception: return 0
def health():
    ffp, ff = tool("ffprobe"), tool("ffmpeg"); rows = clips(); done = load_done("health.jsonl")
    todo = [r for r in rows if r[0] not in done]
    if A.limit: todo = todo[:A.limit]
    log(f"Health + best part: {len(rows)} clips, {len(todo)} to check")
    import numpy as np
    from concurrent.futures import ThreadPoolExecutor
    def one(r):
        p = r[0]; info = {"p": p}
        try:
            out = subprocess.run([ffp, "-v", "error", "-show_entries", "format=duration,bit_rate:stream=codec_type,codec_name,width,height,r_frame_rate",
                                  "-of", "json", p], capture_output=True, text=True, timeout=60, creationflags=NOWIN)
            d = json.loads(out.stdout or "{}"); v = next((s for s in d.get("streams", []) if s.get("codec_type") == "video"), None)
            a = next((s for s in d.get("streams", []) if s.get("codec_type") == "audio"), None)
            dur = float(d.get("format", {}).get("duration") or 0)
            info.update({"vc": v and v.get("codec_name"), "w": v and v.get("width"), "h": v and v.get("height"),
                         "fps": fps_of(v),
                         "ac": a and a.get("codec_name"), "br": int(d.get("format", {}).get("bit_rate") or 0), "dur": round(dur, 1)})
            if not v or dur <= 0 or out.returncode: info["bad"] = (out.stderr or "no video stream / no length").strip()[-160:]; return info
            # keyframes only (fast): sharpness + motion per keyframe; audio loudness per second
            k = subprocess.run([ff, "-v", "info", "-skip_frame", "nokey", "-i", p, "-map", "0:v:0", "-vf", "scale=96:54,format=gray,showinfo",
                                "-fps_mode", "passthrough", "-f", "rawvideo", "-"], capture_output=True, timeout=900, creationflags=NOWIN)
            ts = [float(x) for x in re.findall(rb"pts_time:([\d.]+)", k.stderr)]
            fr = np.frombuffer(k.stdout, np.uint8); n = len(fr) // (96 * 54); fr = fr[: n * 96 * 54].reshape(n, 54, 96).astype(np.float32)
            ts = ts[:n]
            if n == 0: info["best"] = None; return info
            lap = np.abs(fr[:, 1:-1, 1:-1] * 4 - fr[:, :-2, 1:-1] - fr[:, 2:, 1:-1] - fr[:, 1:-1, :-2] - fr[:, 1:-1, 2:]).mean(axis=(1, 2))
            mot = np.r_[0, np.abs(np.diff(fr, axis=0)).mean(axis=(1, 2))]
            bright = fr.mean(axis=(1, 2)); ok = ((bright > 25) & (bright < 235)).astype(np.float32)
            loud = np.zeros(n, np.float32)
            if a:
                au = subprocess.run([ff, "-v", "error", "-i", p, "-map", "0:a:0", "-ac", "1", "-ar", "4000", "-f", "s16le", "-"], capture_output=True, timeout=900, creationflags=NOWIN).stdout
                s = np.frombuffer(au[: len(au) // 2 * 2], np.int16).astype(np.float32)
                if len(s) >= 4000:
                    rms = np.sqrt((s[: len(s) // 4000 * 4000].reshape(-1, 4000) ** 2).mean(1) + 1)
                    loud = np.array([rms[min(int(t), len(rms) - 1)] for t in ts], np.float32)
            z = lambda x: (x - x.mean()) / (x.std() + 1e-6) if len(x) > 1 else x * 0
            score = z(lap) + 0.8 * z(mot) + 0.6 * z(loud) + 1.5 * (ok - 1)
            W = 8.0; best = (-1e9, 0.0)
            for i, t0 in enumerate(ts):
                m = [score[j] for j in range(i, n) if ts[j] < t0 + W]
                sc = sum(m) / max(1, len(m)) + 0.15 * len(m) ** 0.5
                if sc > best[0]: best = (sc, t0)
            st = max(0.0, min(best[1], dur - W)) if dur > W else 0.0
            info["best"] = [round(st, 1), round(min(dur, st + W), 1)]
        except Exception as e:
            info["bad"] = "could not read: " + str(e)[:120]
        return info
    with open(os.path.join(WORK, "health.jsonl"), "a", encoding="utf-8") as out, ThreadPoolExecutor(6) as ex:
        for i, info in enumerate(ex.map(one, todo), 1):
            out.write(json.dumps(info) + "\n"); out.flush(); done[info["p"]] = info
            if i % 250 == 0: log(f"  {i}/{len(todo)} checked")
    inlib = {r[0] for r in clips()} if not A.match else set(done)
    H = {p: {k: v for k, v in x.items() if k != "p" and v not in (None, 0, "")} for p, x in done.items() if p in inlib}
    write_js("health.js", "CLIP_HEALTH", H)
    log(f"Health done: {sum(1 for x in H.values() if x.get('bad'))} unreadable, {sum(1 for x in H.values() if x.get('best'))} with a best part")

# ---------------------------------------------------------------- AI search (GPU): CLIP picture meaning
def search():
    import numpy as np, cv2, onnxruntime as ort
    get_models()
    prov = ["CPUExecutionProvider"] if A.cpu else [p for p in ("DmlExecutionProvider", "CPUExecutionProvider") if p in ort.get_available_providers()]
    v = ort.InferenceSession(os.path.join(MODELS, "clip_vision.onnx"), providers=prov)
    M = np.array([0.48145466, 0.4578275, 0.40821073], np.float32); SD = np.array([0.26862954, 0.26130258, 0.27577711], np.float32)
    def prep(bgr):
        h, w = bgr.shape[:2]; s = 224 / min(h, w); im = cv2.resize(bgr, (max(224, round(w * s)), max(224, round(h * s))), interpolation=cv2.INTER_CUBIC)
        y = (im.shape[0] - 224) // 2; x = (im.shape[1] - 224) // 2; im = im[y:y + 224, x:x + 224, ::-1].astype(np.float32) / 255
        return ((im - M) / SD).transpose(2, 0, 1)
    rows = clips(); done = load_done("search.jsonl"); todo = [r for r in rows if r[0] not in done]
    if A.limit: todo = todo[:A.limit]
    log(f"AI search scan: {len(rows)} clips, {len(todo)} to look at, on {v.get_providers()[0]}")
    from concurrent.futures import ThreadPoolExecutor
    def frames(r):
        p, dur = r[0], r[6] or 0
        try:
            cap = cv2.VideoCapture(p)
            if not cap.isOpened(): return r, []
            if not dur:
                fps = cap.get(cv2.CAP_PROP_FPS) or 0; n = cap.get(cv2.CAP_PROP_FRAME_COUNT) or 0; dur = n / fps if fps > 0 else 0
            k = int(min(40, max(2, dur / 30))) if dur else 2
            out = []
            for i in range(k):
                t = dur * (i + 0.5) / k if dur else i; cap.set(cv2.CAP_PROP_POS_MSEC, t * 1000); ok, fr = cap.read()
                if ok and fr is not None: out.append((round(t, 1), prep(fr)))
            cap.release(); return r, out
        except Exception: return r, []
    with open(os.path.join(WORK, "search.jsonl"), "a", encoding="utf-8") as out, ThreadPoolExecutor(6) as ex:
        for i, (r, fs) in enumerate(ex.map(frames, todo), 1):
            if not fs: continue
            emb = v.run(None, {"pixel_values": np.stack([f[1] for f in fs])})[0]
            emb = emb / np.linalg.norm(emb, axis=1, keepdims=True)
            out.write(json.dumps({"p": r[0], "t": [f[0] for f in fs], "e": base64.b64encode(emb.astype(np.float16).tobytes()).decode()}) + "\n"); out.flush()
            done[r[0]] = 1
            if i % 200 == 0: log(f"  {i}/{len(todo)} clips looked at")
    pack_search()
def pack_search():
    import numpy as np
    inlib = {r[0] for r in clips()}; idx, embs = [], []
    for line in open(os.path.join(WORK, "search.jsonl"), encoding="utf-8"):
        try: x = json.loads(line)
        except Exception: continue
        if x["p"] not in inlib: continue
        e = np.frombuffer(base64.b64decode(x["e"]), np.float16).reshape(-1, 512)
        for t, row in zip(x["t"], e): idx.append([x["p"], t]); embs.append(row)
    if not embs: return log("AI search: nothing to pack")
    np.save(os.path.join(SCAN, "search_emb.npy"), np.stack(embs).astype(np.float16))
    json.dump(idx, open(os.path.join(SCAN, "search_index.json"), "w", encoding="utf-8"))
    for f in ("clip_text_q.onnx", "clip_tokenizer.json"): shutil.copy2(os.path.join(MODELS, f), os.path.join(SCAN, f))
    log(f"AI search ready: {len(embs)} frames from {len({i[0] for i in idx})} clips")

# ---------------------------------------------------------------- talk (GPU): Whisper
def whisper_device():
    try:
        for pkg in ("nvidia/cublas/bin", "nvidia/cudnn/bin"):
            for sp in [p for p in sys.path if p.endswith("site-packages")]:
                d = os.path.join(sp, *pkg.split("/"))
                if os.path.isdir(d):
                    os.add_dll_directory(d) if hasattr(os, "add_dll_directory") else None; os.environ["PATH"] = d + os.pathsep + os.environ["PATH"]
        import ctranslate2
        return "cuda" if (not A.cpu and ctranslate2.get_cuda_device_count() > 0) else "cpu"
    except Exception as e: return "cpu (" + str(e)[:80] + ")"
def talk():
    dev = whisper_device(); dev = "cuda" if dev == "cuda" else "cpu"
    from faster_whisper import WhisperModel
    model = WhisperModel(os.environ.get("FF_WHISPER", "small"), device=dev, compute_type="int8_float16" if dev == "cuda" else "int8", download_root=os.path.join(MODELS, "whisper"))
    rows = [r for r in clips() if (r[6] or 0) >= 3]; done = load_done("talk.jsonl")
    try: H = json.loads(open(os.path.join(SCAN, "health.js"), encoding="utf-8").read().split("=", 1)[1].rstrip().rstrip(";"))
    except Exception: H = {}
    todo = [r for r in rows if (r[0] not in done or done[r[0]].get("lang") == "error") and not (r[0] in H and not H[r[0]].get("ac"))]
    if A.limit: todo = todo[:A.limit]
    ff = tool("ffmpeg")
    log(f"Talk scan: {len(todo)} clips with sound to listen to, on {dev}")
    with open(os.path.join(WORK, "talk.jsonl"), "a", encoding="utf-8") as out:
        for i, r in enumerate(todo, 1):
            segs = []; lang = ""
            try:
                import numpy as np   # decode the sound with FFmpeg ourselves (works with every camera format)
                pcm = subprocess.run([ff, "-v", "error", "-i", r[0], "-map", "0:a:0", "-ac", "1", "-ar", "16000", "-f", "f32le", "-"], capture_output=True, timeout=7200, creationflags=NOWIN).stdout
                audio = np.frombuffer(pcm[: len(pcm) // 4 * 4], np.float32)
                if len(audio) < 16000: out.write(json.dumps({"p": r[0], "lang": "", "s": []}) + "\n"); out.flush(); continue
                it, info = model.transcribe(audio, vad_filter=True, beam_size=1, condition_on_previous_text=False)
                lang = info.language
                for s in it:
                    tx = s.text.strip()
                    if tx and s.no_speech_prob < 0.6 and not re.fullmatch(r"[\W_]*|(thank you|thanks for watching)[.!]*", tx, re.I): segs.append([round(s.start, 1), round(s.end, 1), tx])
            except Exception as e:
                segs = []; lang = "error"; log("   could not listen to", os.path.basename(r[0]), "-", str(e)[:200])
                continue   # not marked done: tried again next run
            out.write(json.dumps({"p": r[0], "lang": lang, "s": segs}, ensure_ascii=False) + "\n"); out.flush()
            if i % 50 == 0: log(f"  {i}/{len(todo)} listened")
    done = load_done("talk.jsonl"); inlib = {r[0] for r in clips()} if not A.match else set(done)
    T = {p: x["s"] for p, x in done.items() if x.get("s") and p in inlib}
    write_js("talk.js", "CLIP_TALK", T)
    log(f"Talk done: speech found in {len(T)} clips")

# ---------------------------------------------------------------- nightly
def nightly():
    py = sys.executable; base = os.path.dirname(HERE)
    steps = [("scan for new footage", [py, os.path.join(base, "Scan Footage For Books", "scan_footage.py")]),
             ("rebuild Footage Finder", [py, os.path.join(base, "Make Footage Finder", "build_finder.py")]),
             ("places", [py, os.path.join(base, "Footage Places Scan", "places_scan.py")]),
             ("health + best part", [py, __file__, "--health"])]
    for name, cmd in steps:
        log("nightly:", name); r = subprocess.run(cmd, capture_output=True, text=True, creationflags=NOWIN)
        log("   ", (r.stdout + r.stderr).strip().splitlines()[-1:] or "ok")
    q = os.path.join(base, "Tower Runner", "queue")
    for job in ("Footage Faces Scan", "Footage Search Scan", "Footage Talk Scan"):
        open(os.path.join(q, f"nightly-{job.replace(' ', '-').lower()}-{time.strftime('%Y%m%d')}.txt"), "w").write(f"run {job}\r\n")
    log("nightly: GPU scans queued in the Tower Runner line (faces, search, talk). DONE")

if __name__ == "__main__":
    try:
        if A.setup: setup()
        if A.health: health()
        if A.search: search()
        if A.talk: talk()
        if A.nightly: nightly()
        log("DONE")
    except SystemExit as e: log(str(e))
    except Exception as e:
        import traceback; log("FAILED:", repr(e)); log(traceback.format_exc())
