# Footage Places: reads the GPS spot phones, drones and action cams store inside each clip, and turns it into a place
# name (city, state/country) with the free GeoNames city list - all offline, nothing uploaded. Read-only on the footage.
# Writes places.js next to Footage Finder.html. Re-run any time; it only reads new clips.
import json, os, re, shutil, subprocess, sys, time, urllib.request, zipfile, io
from concurrent.futures import ThreadPoolExecutor
import numpy as np
SCAN = sys.argv[1] if len(sys.argv) > 1 else r"E:\Rap Tyght\Book Footage Scan"
HERE = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.join(SCAN, "places_work.json"); GEO = os.path.join(HERE, "geonames")
LOG = os.path.join(HERE, "report.txt")
def log(*a):
    s = time.strftime("%H:%M:%S ") + " ".join(str(x) for x in a); print(s, flush=True)
    open(LOG, "a", encoding="utf-8").write(s + "\n")
def ffprobe():
    for p in (shutil.which("ffprobe"), os.path.expandvars(r"%LOCALAPPDATA%\Programs\FFmpeg\ffprobe.exe"),
              os.path.expandvars(r"%LOCALAPPDATA%\Billet Audio Works\Footage Finder\ffmpeg\ffprobe.exe")):
        if p and os.path.exists(p): return p
    raise SystemExit("FAILED: ffprobe not found")
ISO = re.compile(r"([+-]\d{1,2}(?:\.\d+)?)([+-]\d{1,3}(?:\.\d+)?)")
def gps(args):
    fp, path = args
    try:
        out = subprocess.run([fp, "-v", "error", "-show_entries", "format_tags:stream_tags", "-of", "json", path],
                             capture_output=True, text=True, timeout=30, creationflags=0x08000000 if os.name == "nt" else 0).stdout
        d = json.loads(out or "{}"); tags = dict(d.get("format", {}).get("tags", {}))
        for st in d.get("streams", []): tags.update(st.get("tags", {}) or {})
        for k, v in tags.items():
            if "location" in k.lower() or "gps" in k.lower() or k.lower().endswith("xyz"):
                m = ISO.search(str(v))
                if m:
                    lat, lon = float(m.group(1)), float(m.group(2))
                    if abs(lat) <= 90 and abs(lon) <= 180 and not (lat == 0 and lon == 0): return path, [round(lat, 5), round(lon, 5)]
        return path, None
    except Exception:
        return path, None
def cities():
    os.makedirs(GEO, exist_ok=True); cz = os.path.join(GEO, "cities15000.txt"); ad = os.path.join(GEO, "admin1CodesASCII.txt")
    if not os.path.exists(cz):
        log("Downloading the free GeoNames city list (about 3 MB)...")
        z = urllib.request.urlopen("https://download.geonames.org/export/dump/cities15000.zip", timeout=120).read()
        zipfile.ZipFile(io.BytesIO(z)).extract("cities15000.txt", GEO)
    if not os.path.exists(ad):
        open(ad, "wb").write(urllib.request.urlopen("https://download.geonames.org/export/dump/admin1CodesASCII.txt", timeout=120).read())
    a1 = {}
    for l in open(ad, encoding="utf-8"):
        p = l.rstrip("\r\n").split("\t")
        if len(p) > 1: a1[p[0]] = p[1]
    names, lat, lon = [], [], []
    for l in open(cz, encoding="utf-8"):
        p = l.rstrip("\r\n").split("\t")
        cc, adm = p[8], p[10]
        region = adm if cc == "US" else a1.get(f"{cc}.{adm}", "")
        names.append(", ".join(x for x in (p[1], region, cc) if x)); lat.append(float(p[4])); lon.append(float(p[5]))
    return names, np.radians(np.array(lat)), np.radians(np.array(lon))
def main():
    open(LOG, "w").close()
    t = open(os.path.join(SCAN, "finder_data.js"), encoding="utf-8").read()
    clips = [r[0] for r in json.loads(t.split("window.CLIPS=", 1)[1].rstrip().rstrip(";"))]
    cache = json.load(open(CACHE, encoding="utf-8")) if os.path.exists(CACHE) else {}
    todo = [p for p in clips if p not in cache]
    fp = ffprobe(); log(f"Footage Places: {len(clips)} clips, {len(todo)} to read")
    n = 0
    with ThreadPoolExecutor(8) as ex:
        for path, g in ex.map(gps, [(fp, p) for p in todo]):
            cache[path] = g; n += 1
            if n % 1000 == 0: log(f"{n}/{len(todo)} read"); json.dump(cache, open(CACHE, "w", encoding="utf-8"))
    json.dump(cache, open(CACHE, "w", encoding="utf-8"))
    names, la, lo = cities()
    places = {}; inlib = set(clips)
    for p, g in cache.items():
        if not g or p not in inlib: continue
        y, x = np.radians(g[0]), np.radians(g[1])
        d = np.sin((la - y) / 2) ** 2 + np.cos(y) * np.cos(la) * np.sin((lo - x) / 2) ** 2
        i = int(np.argmin(d)); km = 2 * 6371 * np.arcsin(np.sqrt(d[i]))
        places[p] = {"place": names[i] if km < 60 else f"{g[0]:.3f}, {g[1]:.3f}", "lat": g[0], "lon": g[1]}
    with open(os.path.join(SCAN, "places.js"), "w", encoding="utf-8") as f:
        f.write("window.CLIP_PLACES=" + json.dumps(places, ensure_ascii=False, separators=(",", ":")) + ";\n")
    top = {}
    for v in places.values(): top[v["place"]] = top.get(v["place"], 0) + 1
    log(f"{len(places)} clips have a GPS spot. Top places: " + "; ".join(f"{k} ({c})" for k, c in sorted(top.items(), key=lambda kv: -kv[1])[:15]))
    log("DONE")
if __name__ == "__main__":
    try: main()
    except SystemExit as e: log(str(e))
    except Exception as e:
        import traceback; log("FAILED:", repr(e)); log(traceback.format_exc())
