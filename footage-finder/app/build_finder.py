# Builds "Footage Finder.html" (+ finder_data.js) next to the footage scan, so Fast can browse and search
# every clip with pictures in any browser. Read-only on the footage. Run again after any new scan.
import json, os, re, sys, time
OUT = r"E:\Rap Tyght\Book Footage Scan" if len(sys.argv) < 2 else sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__))
idx = json.load(open(os.path.join(OUT, "footage_index.json"), encoding="utf-8"))
# Folders Fast never wants in the page (one folder name per line, any drive, any depth). Edit "hidden folders.txt" to add more.
HIDE_FILE = os.environ.get("FF_HIDDEN") or os.path.join(HERE, "hidden folders.txt")
hidden = {l.strip().lower() for l in open(HIDE_FILE, encoding="utf-8") if l.strip() and not l.startswith("#")} if os.path.exists(HIDE_FILE) else set()
def is_hidden(p):
    return any(seg.lower() in hidden for seg in p.split("\\")[:-1])
gone = [p for p in idx if is_hidden(p)]
for p in gone: idx.pop(p)
# Proxy copies (a "Proxies"/"Proxy" folder) are left out when the original clip is still in the folder above,
# so the hours aren't counted twice. A proxy whose original is gone stays in (it's the only copy).
def _stem(f):
    s = re.sub(r"[_\- ]*(\d[_\- ]*)?proxy$", "", os.path.splitext(f)[0].lower())
    return re.sub(r"_s\d{3}$", "", s)
def _proxy_base(folder):
    seg = folder.split("\\"); hit = [i for i, x in enumerate(seg) if x.lower() in ("proxies", "proxy")]
    return None if not hit else "\\".join(seg[:hit[0]]).lower()
orig = {}
for p, v in idx.items():
    if _proxy_base(v["folder"]) is None:
        orig.setdefault((v["root"], v["folder"].lower()), set()).add(_stem(v["file"]))
proxy_gone = 0; proxy_secs = 0.0
for p in list(idx):
    v = idx[p]; b = _proxy_base(v["folder"])
    if b is None: continue
    st = _stem(v["file"]); found = False
    for (drv, fo), stems in orig.items():
        if drv == v["root"] and (fo == b or fo.startswith(b + "\\")) and (st in stems or any(x.startswith(st) for x in stems)):
            found = True; break
    if found:
        if not v.get("duplicate_of"): proxy_gone += 1; proxy_secs += v.get("seconds") or 0
        idx.pop(p)
dups = {}
for p, v in idx.items():
    if v.get("duplicate_of"): dups[v["duplicate_of"]] = dups.get(v["duplicate_of"], 0) + 1
NOW = int(time.strftime("%Y"))
def guess_year(v):
    # 1) a year in a folder name ("2018 Media", "PR 2018"), 2) a camera/phone date in the file name (20180314_...),
    # 3) the file date. Only years 1995..this year count, so long ID numbers don't turn into fake years.
    for part in reversed(v["folder"].split("\\")):
        for m in re.finditer(r"(?<!\d)(19\d\d|20\d\d)(?!\d)", part):
            if 1995 <= int(m.group(1)) <= NOW: return m.group(1)
    m = re.search(r"(?<!\d)(20[0-2]\d)(0[1-9]|1[0-2])([0-2]\d|3[01])(?!\d{3,})", v["file"])
    if m and 2000 <= int(m.group(1)) <= NOW: return m.group(1)
    y = v["modified"][:4]
    return y if y.isdigit() and 1995 <= int(y) <= NOW else "unknown"
rows = []
for p, v in idx.items():
    if v.get("duplicate_of"): continue
    year = guess_year(v)
    rows.append([p, v["root"][0], v["folder"], v["file"], v["bytes"], v["modified"], v["seconds"], v.get("thumb") or "",
                 dups.get(p, 0), year])
rows.sort(key=lambda r: r[5], reverse=True)
with open(os.path.join(OUT, "finder_data.js"), "w", encoding="utf-8") as f:
    f.write("window.BUILT=" + json.dumps(time.strftime("%Y-%m-%d %H:%M")) + ";\nwindow.CLIPS=")
    json.dump(rows, f, ensure_ascii=False, separators=(",", ":"))
    f.write(";\n")
# where each duplicate copy lives (for the Duplicates view)
dup_paths = {}
for p, v in idx.items():
    if v.get("duplicate_of") and v["duplicate_of"] in idx: dup_paths.setdefault(v["duplicate_of"], []).append([p, v.get("bytes") or 0])
with open(os.path.join(OUT, "finder_dups.js"), "w", encoding="utf-8") as f:
    f.write("window.DUPS=" + json.dumps(dup_paths, ensure_ascii=False, separators=(",", ":")) + ";\n")
html = open(os.path.join(HERE, "Footage Finder.html"), encoding="utf-8").read()
open(os.path.join(OUT, "Footage Finder.html"), "w", encoding="utf-8").write(html)
print(f"Proxy copies left out (original still there): {proxy_gone} clips, {proxy_secs/3600:.1f} hours")
print(f"Hidden folders left out: {len(gone)} clips ({', '.join(sorted(hidden))})")
print(f"Footage Finder built: {len(rows)} clips ({sum(dups.values())} duplicates folded in) -> {OUT}\\Footage Finder.html")
# Carry Fast's picks, notes and people names (saved inside Chrome/Edge) into my_picks.js so a shared copy shows them.
try:
    sys.path.insert(0, HERE); import read_picks
    merged = {"picks": {}, "notes": {}, "names": {}, "tags": {}, "removed": {}, "adult": {}, "places": {}, "flags": {}, "flagdefs": {}, "marks": {}, "boards": {}, "anam": {}}
    for db, rec in read_picks.find_all():
        for k, kk in (("ff_picks", "picks"), ("ff_notes", "notes"), ("ff_people_names", "names"), ("ff_tags", "tags"), ("ff_removed", "removed"), ("ff_adult", "adult"), ("ff_places", "places"), ("ff_flags", "flags"), ("ff_flagdefs", "flagdefs"), ("ff_marks", "marks"), ("ff_boards", "boards"), ("ff_anam", "anam")):
            if isinstance(rec.get(k), dict): merged[kk].update(rec[k])
    merged["saved"] = time.strftime("%Y-%m-%d %H:%M")
    with open(os.path.join(OUT, "my_picks.js"), "w", encoding="utf-8") as f:
        f.write("window.SAVED=" + json.dumps(merged, ensure_ascii=False) + ";\n")
    print(f"Saved from your browser: {len(merged['picks'])} picks, {len(merged['notes'])} notes, {len(merged['names'])} people names -> my_picks.js")
except Exception as e:
    print("Could not read picks from the browser:", repr(e))
