# Footage Faces: finds faces in every Footage Finder clip, groups the same person together,
# and writes people.js + faces\ crops next to Footage Finder.html. Read-only on the footage.
# Runs on the tower GPU through DirectML (any GPU, no CUDA setup). Resumes where it stopped.
#   faces_scan.py [--limit N] [--cpu] [--scan "E:\Rap Tyght\Book Footage Scan"]
import argparse, base64, hashlib, json, os, sys, time
import numpy as np, cv2
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ap = argparse.ArgumentParser()
ap.add_argument("--scan", default=r"E:\Rap Tyght\Book Footage Scan")
ap.add_argument("--limit", type=int, default=0)
ap.add_argument("--cpu", action="store_true")
ap.add_argument("--match", default="", help="only clips whose path contains this text (tests)")
ap.add_argument("--verbose", action="store_true")
ap.add_argument("--models", default=os.path.join(HERE, "models"))
A = ap.parse_args()
SCAN = A.scan
WORK = os.path.join(SCAN, "faces_work")           # resume data (embeddings + every good face crop)
CROPS = os.path.join(WORK, "crops")
FACES = os.path.join(SCAN, "faces")               # crops the page shows
DONE = os.path.join(WORK, "done.jsonl")
LOG = os.path.join(HERE, "faces log.txt")
def log(*a):
    s = time.strftime("%H:%M:%S ") + " ".join(str(x) for x in a); print(s, flush=True)
    with open(LOG, "a", encoding="utf-8") as f: f.write(s + "\n")

# ---------- frames (worker processes, CPU) ----------
def grab(args):
    path, secs = args
    try:
        cap = cv2.VideoCapture(path)
        if not cap.isOpened(): return path, []
        fps = cap.get(cv2.CAP_PROP_FPS) or 0; n = cap.get(cv2.CAP_PROP_FRAME_COUNT) or 0
        dur = secs or (n / fps if fps > 0 and n > 0 else 0)
        k = int(min(30, max(3, dur / 20))) if dur else 3
        times = [dur * (i + 0.5) / k for i in range(k)] if dur else [0, 1, 3]
        out = []
        for t in times:
            cap.set(cv2.CAP_PROP_POS_MSEC, t * 1000.0); ok, fr = cap.read()
            if not ok or fr is None: continue
            h, w = fr.shape[:2]; sc = 1280.0 / max(h, w)
            if sc < 1: fr = cv2.resize(fr, (int(w * sc), int(h * sc)), interpolation=cv2.INTER_AREA)
            out.append((round(t, 1), fr))
        cap.release(); return path, out
    except Exception:
        return path, []

# ---------- models (main process, GPU) ----------
DST = np.array([[38.2946, 51.6963], [73.5318, 51.5014], [56.0252, 71.7366], [41.5493, 92.3655], [70.7299, 92.2041]], np.float32)
class Faces:
    def __init__(self, cpu):
        import onnxruntime as ort
        prov = ["CPUExecutionProvider"] if cpu else [p for p in ("DmlExecutionProvider", "CUDAExecutionProvider", "CPUExecutionProvider") if p in ort.get_available_providers()]
        self.det = ort.InferenceSession(os.path.join(A.models, "det_10g.onnx"), providers=prov)
        self.rec = ort.InferenceSession(os.path.join(A.models, "w600k_r50.onnx"), providers=prov)
        self.provider = self.det.get_providers()[0]
        self.things = Things(prov)
        self.adult = Adult(prov)
        self.din = self.det.get_inputs()[0].name; self.rin = self.rec.get_inputs()[0].name
        self.centers = {}
    def detect(self, img, thresh=0.5):
        h, w = img.shape[:2]; sc = 640.0 / max(h, w); nh, nw = int(h * sc), int(w * sc)
        pad = np.zeros((640, 640, 3), np.uint8); pad[:nh, :nw] = cv2.resize(img, (nw, nh))
        blob = cv2.dnn.blobFromImage(pad, 1.0 / 128, (640, 640), (127.5, 127.5, 127.5), swapRB=True)
        outs = self.det.run(None, {self.din: blob})
        outs = [o[0] if o.ndim == 3 else o for o in outs]
        boxes, scores, kpss = [], [], []
        for i, s in enumerate((8, 16, 32)):
            sc_, bb, kp = outs[i], outs[i + 3] * s, outs[i + 6] * s
            key = s
            if key not in self.centers:
                g = np.stack(np.mgrid[:640 // s, :640 // s][::-1], -1).astype(np.float32)
                self.centers[key] = np.stack([g * s] * 2, 2).reshape(-1, 2)
            c = self.centers[key]; m = sc_[:, 0] >= thresh
            if not m.any(): continue
            c, bb, kp = c[m], bb[m], kp[m]
            boxes.append(np.stack([c[:, 0] - bb[:, 0], c[:, 1] - bb[:, 1], c[:, 0] + bb[:, 2], c[:, 1] + bb[:, 3]], -1))
            scores.append(sc_[m, 0]); kpss.append((np.repeat(c, 5, 0).reshape(-1, 5, 2) + kp.reshape(-1, 5, 2)))
        if not boxes: return []
        B = np.concatenate(boxes) / sc; S = np.concatenate(scores); K = np.concatenate(kpss) / sc
        keep = cv2.dnn.NMSBoxes([[float(x1), float(y1), float(x2 - x1), float(y2 - y1)] for x1, y1, x2, y2 in B], S.tolist(), thresh, 0.4)
        return [(B[i], float(S[i]), K[i]) for i in np.array(keep).reshape(-1)]
    def embed(self, img, kps):
        M, _ = cv2.estimateAffinePartial2D(kps.astype(np.float32), DST, method=cv2.LMEDS)
        if M is None: return None, None
        face = cv2.warpAffine(img, M, (112, 112), borderValue=0)
        blob = cv2.dnn.blobFromImage(face, 1.0 / 127.5, (112, 112), (127.5, 127.5, 127.5), swapRB=True)
        e = self.rec.run(None, {self.rin: blob})[0][0]
        return e / (np.linalg.norm(e) + 1e-9), face

# ---------- pets & rides (YOLOX-s, free COCO detector) ----------
THINGS = {16: "Dog", 15: "Cat", 14: "Bird", 17: "Horse", 3: "Motorcycle", 1: "Bicycle", 36: "Skateboard",
          2: "Car", 7: "Truck", 8: "Boat", 4: "Airplane"}
class Things:
    def __init__(self, prov):
        import onnxruntime as ort
        self.s = ort.InferenceSession(os.path.join(A.models, "yolox_s.onnx"), providers=prov); self.i = self.s.get_inputs()[0].name
        g, st = [], []
        for k in (8, 16, 32):
            n = 640 // k; yv, xv = np.meshgrid(np.arange(n), np.arange(n), indexing="ij")
            gg = np.stack((xv, yv), 2).reshape(-1, 2); g.append(gg); st.append(np.full((len(gg), 1), k))
        self.g = np.concatenate(g).astype(np.float32); self.st = np.concatenate(st).astype(np.float32)
    def find(self, img):
        h, w = img.shape[:2]; r = min(640 / h, 640 / w)
        pad = np.full((640, 640, 3), 114, np.uint8); pad[:int(h * r), :int(w * r)] = cv2.resize(img, (int(w * r), int(h * r)))
        o = self.s.run(None, {self.i: pad.transpose(2, 0, 1)[None].astype(np.float32)})[0][0]
        wh = np.exp(o[:, 2:4]) * self.st; sc = o[:, 4:5] * o[:, 5:]; cls = sc.argmax(1); best = sc.max(1)
        area = wh[:, 0] * wh[:, 1] / (640 * 640)
        found = set()
        for c, name in THINGS.items():
            m = (cls == c) & (best >= (0.55 if c in (16, 15, 14, 17) else 0.65)) & (area >= 0.015)
            if m.any(): found.add(name)
        return found

# ---------- adult content (NudeNet 320n, free, local) ----------
# Only EXPOSED body parts count; bathing suits / covered = fine (Fast's rule). A clip is flagged when an exposed
# part is seen strongly (>= 0.75) or in 2+ frames (>= 0.6). Flagged clips are hidden in Footage Finder, never deleted.
EXPOSED = {2: "buttocks", 3: "breast", 4: "genitalia", 6: "anus", 14: "genitalia"}
class Adult:
    def __init__(self, prov):
        import onnxruntime as ort
        self.s = ort.InferenceSession(os.path.join(A.models, "nudenet_320n.onnx"), providers=prov); self.i = self.s.get_inputs()[0].name
    def score(self, img):
        M = max(img.shape[:2]); pad = cv2.copyMakeBorder(img, 0, M - img.shape[0], 0, M - img.shape[1], cv2.BORDER_CONSTANT)
        b = cv2.dnn.blobFromImage(pad, 1 / 255.0, (320, 320), (0, 0, 0), swapRB=True)
        o = np.transpose(np.squeeze(self.s.run(None, {self.i: b})[0]))
        return float(o[:, [4 + k for k in EXPOSED]].max()) if len(o) else 0.0

# ---------- grouping ----------
def group(recs, old_centroids):
    # Leader grouping, best faces first. Old groups keep their ids so names Fast already typed stay put.
    recs.sort(key=lambda r: -r["q"])
    C = [c.copy() for c in old_centroids]; cnt = [5] * len(C)
    for r in recs:
        e = r["e"]
        if C:
            sims = np.dot(np.asarray(C), e); j = int(np.argmax(sims))
            if sims[j] >= 0.5:
                r["g"] = j; cnt[j] += 1; c = C[j] + (e - C[j]) / cnt[j]; C[j] = c / np.linalg.norm(c); continue
        r["g"] = len(C); C.append(e.copy()); cnt.append(1)
    return C

def main():
    os.makedirs(CROPS, exist_ok=True); os.makedirs(FACES, exist_ok=True)
    js = open(os.path.join(SCAN, "finder_data.js"), encoding="utf-8").read()
    clips = json.loads(js.split("window.CLIPS=", 1)[1].rstrip().rstrip(";"))
    done = {}; things_done = {}; adult_done = {}
    if os.path.exists(DONE):
        for line in open(DONE, encoding="utf-8"):
            try:
                d = json.loads(line); done[d["p"]] = d["f"]
                if "o" in d: things_done[d["p"]] = d["o"]
                if "ad" in d: adult_done[d["p"]] = (d["ad"], d.get("a", 0))
            except Exception: pass
    todo = [(r[0], r[6] or 0) for r in clips if r[0] not in done or r[0] not in things_done or r[0] not in adult_done]
    if A.match: todo = [t for t in todo if A.match.lower() in t[0].lower()]
    if A.limit: todo = todo[:A.limit]
    F = Faces(A.cpu)
    log(f"Footage Faces: {len(clips)} clips, {len(done)} already scanned, {len(todo)} to scan now, on {F.provider}")
    t0 = time.time(); n = 0; nf = 0; unread = 0
    with open(DONE, "a", encoding="utf-8") as out, ProcessPoolExecutor(max_workers=max(2, min(8, (os.cpu_count() or 4) - 4))) as ex:
        for path, frames in ex.map(grab, todo, chunksize=2):
            recs = []; seen = set(); ad = []
            for t, fr in frames:
                try: seen |= F.things.find(fr)
                except Exception: pass
                try: ad.append(F.adult.score(fr))
                except Exception: pass
                for box, score, kps in F.detect(fr):
                    size = float(min(box[2] - box[0], box[3] - box[1]))
                    if score < 0.65 or size < 40: continue
                    e, face = F.embed(fr, kps)
                    if e is None: continue
                    cid = f"{hashlib.md5(path.encode()).hexdigest()[:12]}_{int(t*10)}_{len(recs)}.jpg"
                    cv2.imwrite(os.path.join(CROPS, cid), face, [cv2.IMWRITE_JPEG_QUALITY, 85])
                    recs.append({"t": t, "s": round(score, 3), "z": int(size), "c": cid,
                                 "e": base64.b64encode(e.astype(np.float16).tobytes()).decode()})
            amax = max(ad) if ad else 0.0
            adult = amax >= 0.75 or sum(1 for x in ad if x >= 0.6) >= 2
            if A.verbose: log(f"  {len(frames)} frames, {len(recs)} faces, {sorted(seen)}{', ADULT' if adult else ''}  {path}")
            if not frames: unread += 1; continue   # couldn't read it: try again next run
            out.write(json.dumps({"p": path, "f": recs, "o": sorted(seen), "a": round(amax, 3), "ad": adult}) + "\n"); out.flush()
            done[path] = recs; things_done[path] = sorted(seen); adult_done[path] = (adult, round(amax, 3)); n += 1; nf += len(recs)
            if n % 100 == 0 or n == len(todo):
                el = time.time() - t0; left = el / n * (len(todo) - n)
                log(f"{n}/{len(todo)} clips, {nf} faces, about {left/60:.0f} min left")
    if unread: log(f"{unread} clips could not be read (will retry next run)")
    # group every face found so far
    recs = []
    for p, fs in done.items():
        for f in fs:
            e = np.frombuffer(base64.b64decode(f["e"]), np.float16).astype(np.float32)
            recs.append({"p": p, "c": f["c"], "q": f["s"] * min(f["z"], 200), "e": e / (np.linalg.norm(e) + 1e-9)})
    cpath = os.path.join(WORK, "groups.npy")
    old = list(np.load(cpath)) if os.path.exists(cpath) else []
    C = group(recs, old)
    np.save(cpath, np.asarray(C, np.float32) if C else np.zeros((0, 512), np.float32))
    by = {}
    for r in recs: by.setdefault(r["g"], []).append(r)
    for f in os.listdir(FACES):
        if f.startswith("g") and f.endswith(".jpg"):
            try: os.remove(os.path.join(FACES, f))
            except Exception: pass
    groups = []; clip_faces = {}
    for g, rs in by.items():
        clips_in = {r["p"] for r in rs}
        if len(clips_in) < 2 and len(rs) < 5: continue          # a stranger seen once: skip
        best = sorted(rs, key=lambda r: -r["q"])[:6]; crops = []
        for r in best:
            dst = f"g{g}_{len(crops)}.jpg"
            try:
                img = cv2.imread(os.path.join(CROPS, r["c"]))
                if img is not None: cv2.imwrite(os.path.join(FACES, dst), img, [cv2.IMWRITE_JPEG_QUALITY, 85]); crops.append(dst)
            except Exception: pass
        groups.append({"id": g, "clips": len(clips_in), "faces": len(rs), "crops": crops})
        for p in clips_in: clip_faces.setdefault(p, []).append(g)
    groups.sort(key=lambda x: -x["clips"])
    with open(os.path.join(SCAN, "people.js"), "w", encoding="utf-8") as f:
        f.write("window.FACES_BUILT=" + json.dumps(time.strftime("%Y-%m-%d %H:%M")) + ";\n")
        f.write("window.FACE_GROUPS=" + json.dumps(groups, separators=(",", ":")) + ";\n")
        f.write("window.CLIP_ADULT=" + json.dumps({p: v[1] for p, v in adult_done.items() if v[0]}, ensure_ascii=False, separators=(",", ":")) + ";\n")
        f.write("window.CLIP_THINGS=" + json.dumps({p: v for p, v in things_done.items() if v}, ensure_ascii=False, separators=(",", ":")) + ";\n")
        f.write("window.CLIP_FACES=" + json.dumps(clip_faces, ensure_ascii=False, separators=(",", ":")) + ";\n")
    log(f"Adult content found in {sum(1 for v in adult_done.values() if v[0])} clips (hidden in Footage Finder, files untouched)")
    log(f"Grouped {len(recs)} faces into {len(groups)} people groups across {len(clip_faces)} clips ({len(done)} clips scanned)")
    log("DONE")

if __name__ == "__main__":
    try: main()
    except Exception as e:
        import traceback; log("FAILED:", repr(e)); log(traceback.format_exc()); sys.exit(1)
