# Reads the Footage Finder picks + notes that Chrome/Edge saved for file:// pages (read-only copy of the browser's Local Storage).
import glob, json, os, shutil, struct, tempfile
def varint(b, i):
    r = s = 0
    while True:
        c = b[i]; i += 1; r |= (c & 0x7f) << s; s += 7
        if c < 0x80: return r, i
def snappy(b):
    n, i = varint(b, 0); out = bytearray()
    while i < len(b):
        t = b[i]; i += 1; k = t & 3
        if k == 0:
            L = t >> 2
            if L >= 60:
                nb = L - 59; L = int.from_bytes(b[i:i+nb], "little"); i += nb
            L += 1; out += b[i:i+L]; i += L; continue
        if k == 1: L = ((t >> 2) & 7) + 4; off = ((t >> 5) << 8) | b[i]; i += 1
        elif k == 2: L = (t >> 2) + 1; off = int.from_bytes(b[i:i+2], "little"); i += 2
        else: L = (t >> 2) + 1; off = int.from_bytes(b[i:i+4], "little"); i += 4
        st = len(out) - off
        for j in range(L): out.append(out[st + j])
    return bytes(out)
def block_entries(d):
    nr = struct.unpack("<I", d[-4:])[0]; end = len(d) - 4 - 4 * nr; i = 0; last = b""
    while i < end:
        sh, i = varint(d, i); ns, i = varint(d, i); vl, i = varint(d, i)
        k = last[:sh] + d[i:i+ns]; i += ns; v = d[i:i+vl]; i += vl; last = k; yield k, v
def read_block(f, off, size):
    f.seek(off); d = f.read(size + 5)
    return snappy(d[:size]) if d[size] == 1 else d[:size]
def ldb(path):
    with open(path, "rb") as f:
        f.seek(-48, 2); ft = f.read(48); i = 0
        _, i = varint(ft, i); _, i = varint(ft, i); io_, i = varint(ft, i); isz, i = varint(ft, i)
        for _, h in block_entries(read_block(f, io_, isz)):
            o, j = varint(h, 0); s, j = varint(h, j)
            for k, v in block_entries(read_block(f, o, s)):
                if len(k) >= 8:
                    tag = struct.unpack("<Q", k[-8:])[0]; yield k[:-8], tag >> 8, tag & 0xff, v
def log(path):
    d = open(path, "rb").read(); recs = bytearray(); out = []; i = 0
    while i + 7 <= len(d):
        blk_left = 32768 - (i % 32768)
        if blk_left < 7: i += blk_left; continue
        ln, typ = struct.unpack("<H", d[i+4:i+6])[0], d[i+6]
        if typ == 0 and ln == 0: i += blk_left; continue
        recs += d[i+7:i+7+ln]; i += 7 + ln
        if typ in (1, 4): out.append(bytes(recs)); recs = bytearray()
        elif typ not in (2, 3): recs = bytearray()
    for r in out:
        if len(r) < 12: continue
        seq = struct.unpack("<Q", r[:8])[0]; n = struct.unpack("<I", r[8:12])[0]; j = 12
        try:
            for c in range(n):
                t = r[j]; j += 1; kl, j = varint(r, j); k = r[j:j+kl]; j += kl; v = b""
                if t == 1: vl, j = varint(r, j); v = r[j:j+vl]; j += vl
                yield k, seq + c, t, v
        except Exception: pass
def val(v):
    if not v: return None
    return v[1:].decode("latin-1") if v[0] == 1 else v[1:].decode("utf-16-le", "ignore")
def find_all():
    la = os.environ.get("LOCALAPPDATA", "")
    dbs = glob.glob(os.path.join(la, r"Google\Chrome\User Data\*\Local Storage\leveldb")) + \
          glob.glob(os.path.join(la, r"Microsoft\Edge\User Data\*\Local Storage\leveldb")) + \
          glob.glob(os.path.join(la, r"BraveSoftware\Brave-Browser\User Data\*\Local Storage\leveldb"))
    found = []
    for db in dbs:
        tmp = tempfile.mkdtemp()
        for p in glob.glob(os.path.join(db, "*")):
            if p.endswith((".ldb", ".log")):
                try: shutil.copy2(p, tmp)
                except Exception: pass
        best = {}
        for p in glob.glob(os.path.join(tmp, "*")):
            try: it = ldb(p) if p.endswith(".ldb") else log(p)
            except Exception: continue
            try:
                for k, seq, t, v in it:
                    if not k.startswith(b"_file://"): continue
                    name = k.split(b"\x00", 1)[-1][1:]
                    if name in (b"ff_picks", b"ff_notes", b"ff_people_names", b"ff_tags", b"ff_removed", b"ff_adult", b"ff_places", b"ff_flags", b"ff_flagdefs", b"ff_marks", b"ff_boards", b"ff_anam") and (name not in best or seq > best[name][0]):
                        best[name] = (seq, t, v)
            except Exception: continue
        shutil.rmtree(tmp, ignore_errors=True)
        rec = {}
        for name, (seq, t, v) in best.items():
            if t == 1:
                try: rec[name.decode()] = json.loads(val(v))
                except Exception: pass
        if rec: found.append((db, rec))
    return found
