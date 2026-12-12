#!/usr/bin/env python3
"""Billet Quick Editor: real beat detection and real rendering.

Standard library plus ffmpeg/ffprobe (already a Billet dependency).

  detect_beats(song)   finds the tempo and where the beats fall, from the audio
  waveform(song)       peak levels for drawing the song
  build_edit(...)      cuts picture clips so every cut lands on a beat
  render(...)          writes the finished MP4 with the song under it

Plain limits:
  * The beat grid assumes a steady tempo (produced music). A live take that
    speeds up and slows down will drift; the confidence number says how
    well the grid fits.
  * The bar start is worked out from the bass and from where sections change.
    Its confidence number says how sure it is; the user can shift it.
  * "Best moments" are scored from movement, brightness and, when OpenCV is
    installed, sharpness and faces. It does not understand what is happening.
"""
import json
import math
import os
import shutil
import subprocess
import time
from array import array
from operator import mul
from pathlib import Path

VIDEO_EXT = {".mp4", ".mov", ".mxf", ".avi", ".mkv", ".m4v", ".webm"}
AUDIO_EXT = {".mp3", ".wav", ".m4a", ".flac", ".aac", ".ogg", ".aif", ".aiff"}
SIZES = {"9:16": (1080, 1920), "16:9": (1920, 1080), "1:1": (1080, 1080), "4:5": (1080, 1350)}
RATE = 11025
HOP = 128
FPS_ENV = RATE / HOP
NOWINDOW = {"creationflags": 0x08000000} if os.name == "nt" else {}


class RenderError(Exception):
    pass


# Looks. The colour numbers are the Billet grade table (slope, offset, power per red/green/blue,
# then saturation). punch = how hard the zoom hit is, every = on which clips, flash = a short
# white pop on the cut.
STYLES = {
    "Clean":            {"slope": (1.0, 1.0, 1.0),    "offset": (0, 0, 0),            "power": (1, 1, 1),          "sat": 1.0,  "punch": 1.06, "every": 4, "flash": False},
    "Social":           {"slope": (1.04, 1.04, 1.04), "offset": (0.01, 0.01, 0.01),   "power": (1, 1, 1),          "sat": 1.10, "punch": 1.08, "every": 4, "flash": False},
    "Anime":            {"slope": (1.12, 1.10, 1.08), "offset": (0, 0, 0),            "power": (0.98, 1.0, 1.02),  "sat": 1.35, "punch": 1.16, "every": 2, "flash": True},
    "Cruise":           {"slope": (1.06, 1.02, 0.96), "offset": (0.01, 0, -0.01),     "power": (1, 1, 1),          "sat": 1.15, "punch": 1.0,  "every": 0, "flash": False},
    "Birthday":         {"slope": (1.02, 1.02, 1.01), "offset": (0.005, 0.005, 0.005), "power": (1, 1, 1),         "sat": 1.08, "punch": 1.05, "every": 4, "flash": False},
    "David Martinez":   {"slope": (1.05, 1.12, 1.18), "offset": (0.02, 0, 0),         "power": (1, 1, 0.98),       "sat": 1.30, "punch": 1.14, "every": 2, "flash": True},
    "Ichigo Kurosaki":  {"slope": (1.10, 0.98, 0.98), "offset": (0, 0, 0),            "power": (0.98, 1.0, 1.02),  "sat": 1.25, "punch": 1.12, "every": 3, "flash": False},
    "Goku":             {"slope": (1.16, 1.10, 0.92), "offset": (0.02, 0.01, -0.01),  "power": (1, 1, 1),          "sat": 1.30, "punch": 1.18, "every": 2, "flash": True},
    "Reggie Star":      {"slope": (1.08, 1.06, 1.00), "offset": (0.02, 0.01, 0),      "power": (1, 1, 1.02),       "sat": 1.15, "punch": 1.05, "every": 4, "flash": False},
    "Megumi Fushiguro": {"slope": (1.02, 0.98, 1.16), "offset": (0, 0, 0.02),         "power": (1, 1, 1.04),       "sat": 1.30, "punch": 1.10, "every": 3, "flash": False},
}


def grade_filter(style):
    """The look as one FFmpeg filter chain (empty for Clean)."""
    st = STYLES[style]
    if st["slope"] == (1.0, 1.0, 1.0) and st["sat"] == 1.0:
        return ""
    chan = []
    for name, sl, off, pw in zip("rgb", st["slope"], st["offset"], st["power"]):
        chan.append("%s='clip(pow(clip(val/maxval*%.4f+%.4f,0,1),%.4f)*maxval,0,maxval)'" % (name, sl, off, pw))
    return "format=rgb24,lutrgb=%s,format=yuv420p,eq=saturation=%.3f" % (":".join(chan), st["sat"])


# Camera log footage (Sony S-Log3 and the like) looks grey and flat until it is turned into
# normal video. The camera writes what it shot in a small XML file next to each clip.
def _slog3_expr(exposure=1.5):
    code = "(clip(val/maxval,0,1)*1023)"
    lin = ("if(gte(%s,171.2102946929),pow(10,(%s-420)/261.5)*0.19-0.01,(%s-95)*0.01125/76.2102946929)"
           % (code, code, code))
    # scene light -> picture: a soft highlight roll-off (Reinhard, white at 4) and display gamma
    return ("st(0,max(0,%s)*%.3f);clip(pow(clip(ld(0)*(1+ld(0)/16)/(1+ld(0)),0,1),1/2.2)*maxval,0,maxval)" % (lin, exposure))


LOG_TO_VIDEO = "format=rgb24,lutrgb=r='{e}':g='{e}':b='{e}',eq=saturation=1.28".format(e=_slog3_expr())


def camera_log(path):
    """'s-log3' when the camera's own XML says the clip was shot in S-Log3, else ''.
    Looks next to the file and, for clips cut from a camera file (a "<name>_clips" folder or a
    file named after the camera file), next to that camera file."""
    path = Path(path)
    names = {path.stem}
    if path.parent.name.endswith("_clips"):
        names.add(path.parent.name[:-6])
    for folder in (path.parent, path.parent.parent):
        try:
            xmls = [x for x in folder.iterdir() if x.suffix.lower() == ".xml"]
        except OSError:
            continue
        for x in xmls:
            stem = x.stem[:-3] if x.stem.upper().endswith("M01") else x.stem
            if not stem or not any(n == stem or n.startswith(stem + "_") or n.startswith(stem + ".") for n in names):
                continue
            try:
                text = x.read_text(encoding="utf-8", errors="ignore")[:20000].lower()
            except OSError:
                continue
            if "s-log3" in text:
                return "s-log3"
    return ""


_ENCODER = {}


def pick_encoder():
    """NVIDIA's hardware encoder when it really works on this machine, else the CPU one.
    'Really works' means a tiny test encode succeeded, not just that FFmpeg lists it."""
    if "v" in _ENCODER:
        return _ENCODER["v"]
    choice = "libx264"
    try:
        r = subprocess.run([tool("ffmpeg"), "-nostdin", "-v", "error", "-f", "lavfi", "-i", "color=c=black:s=320x240:r=30:d=0.3",
                            "-c:v", "h264_nvenc", "-f", "null", "-"], capture_output=True, timeout=25, **NOWINDOW)
        if r.returncode == 0:
            choice = "h264_nvenc"
    except Exception:
        pass
    _ENCODER["v"] = choice
    return choice


def tool(name):
    exe = shutil.which(name)
    if not exe:
        raise RenderError("%s was not found on this computer. Install FFmpeg (https://ffmpeg.org/download.html), "
                          "or run the Billet dependency installer, then try again." % name)
    return exe


def probe(path):
    """Duration and picture size of a media file."""
    r = subprocess.run([tool("ffprobe"), "-v", "error", "-print_format", "json", "-show_format", "-show_streams",
                        str(path)], capture_output=True, text=True, timeout=60, **NOWINDOW)
    try:
        info = json.loads(r.stdout or "{}")
    except ValueError:
        info = {}
    streams = info.get("streams") or []
    v = next((s for s in streams if s.get("codec_type") == "video" and s.get("avg_frame_rate") not in ("0/0", None)
              and (s.get("disposition") or {}).get("attached_pic") != 1), None)
    a = next((s for s in streams if s.get("codec_type") == "audio"), None)
    try:
        dur = float((info.get("format") or {}).get("duration") or (v or a or {}).get("duration") or 0)
    except (TypeError, ValueError):
        dur = 0.0
    if not streams or dur <= 0:
        raise RenderError("could not read %s (not a media file, or it is damaged)" % Path(path).name)
    return {"path": str(path), "duration": dur, "video": bool(v), "audio": bool(a),
            "width": int(v.get("width") or 0) if v else 0, "height": int(v.get("height") or 0) if v else 0,
            "log": camera_log(path) if v else ""}


def decode_pcm(path, max_seconds=900, bass_only=False):
    """The song as mono 16-bit samples at 11025 Hz. bass_only keeps just the kick and 808 range."""
    filt = "lowpass=f=140,lowpass=f=140" if bass_only else "highpass=f=40"
    r = subprocess.run([tool("ffmpeg"), "-nostdin", "-v", "error", "-t", str(max_seconds), "-i", str(path), "-vn",
                        "-ac", "1", "-ar", str(RATE), "-af", filt, "-f", "s16le", "-"],
                       capture_output=True, timeout=300, **NOWINDOW)
    if r.returncode != 0 or len(r.stdout) < RATE:
        raise RenderError("could not read the audio in %s" % Path(path).name)
    pcm = array("h")
    pcm.frombytes(r.stdout[: len(r.stdout) // 2 * 2])
    if pcm.itemsize != 2:
        raise RenderError("unexpected sample size on this computer")
    if os.sys.byteorder == "big":
        pcm.byteswap()
    return pcm


def waveform(pcm, buckets=900):
    n = len(pcm)
    step = max(1, n // buckets)
    out = []
    for i in range(0, n - step + 1, step):
        seg = pcm[i:i + step]
        out.append(max(max(seg), -min(seg)) / 32768.0)
    return [round(x, 3) for x in out[:buckets]]


def onset_envelope(pcm):
    """How much louder each 12 ms slice is than the one before (drum hits stand out)."""
    env = []
    for i in range(0, len(pcm) - HOP + 1, HOP):
        seg = pcm[i:i + HOP]
        env.append(math.log1p(sum(map(mul, seg, seg)) / (HOP * 2000.0)))
    flux = [0.0] + [max(0.0, env[i] - env[i - 1]) for i in range(1, len(env))]
    # take away the local average so a loud section does not drown a quiet one
    win = int(FPS_ENV * 0.6)
    out, run = [], sum(flux[:win])
    for i, f in enumerate(flux):
        lo, hi = i - win, i + win
        if hi < len(flux):
            run += flux[hi]
        if lo - 1 >= 0:
            run -= flux[lo - 1]
        span = min(len(flux) - 1, hi) - max(0, lo) + 1
        out.append(max(0.0, f - run / span))
    return out


def _fold_score(peaks, period, bins=48):
    """Stack every strong hit onto one beat length. A right tempo piles them into one spot."""
    hist = [0.0] * bins
    for t, w in peaks:
        hist[int((t % period) / period * bins) % bins] += w
    sm = [hist[i - 1] * 0.5 + hist[i] + hist[(i + 1) % bins] * 0.5 for i in range(bins)]
    best = max(range(bins), key=sm.__getitem__)
    total = sum(hist) or 1.0
    return sm[best] / total, (best + 0.5) / bins * period


def detect_beats(path, pcm=None):
    pcm = pcm if pcm is not None else decode_pcm(path)
    duration = len(pcm) / RATE
    flux = onset_envelope(pcm)
    n = len(flux)
    if n < FPS_ENV * 4 or max(flux) <= 0:
        raise RenderError("the song is too short or silent to find a beat")
    # 1. rough tempo: how well the hits line up with themselves one beat later
    best_lag, best_score = None, -1.0
    lo, hi = int(FPS_ENV * 60 / 200), int(FPS_ENV * 60 / 60)
    for lag in range(lo, min(hi, n // 3) + 1):
        s = sum(map(mul, flux[:n - lag], flux[lag:])) / (n - lag)
        if 2 * lag < n:
            s += 0.5 * sum(map(mul, flux[:n - 2 * lag], flux[2 * lag:])) / (n - 2 * lag)
        bpm = 60.0 * FPS_ENV / lag
        s *= math.exp(-0.5 * (math.log2(bpm / 115.0) / 0.75) ** 2)   # most music sits near here
        if s > best_score:
            best_lag, best_score = lag, s
    rough = 60.0 * FPS_ENV / best_lag
    # 2. exact tempo: the strongest hits, folded at many candidate tempos
    order = sorted(range(1, n - 1), key=flux.__getitem__, reverse=True)
    peaks = [(i / FPS_ENV, flux[i]) for i in order[:900] if flux[i] >= flux[i - 1] and flux[i] >= flux[i + 1] and flux[i] > 0]
    if len(peaks) < 8:
        raise RenderError("not enough clear hits in the song to find a beat")
    best = (0.0, rough, 0.0)
    steps = 400
    for k in range(-steps, steps + 1):
        bpm = rough * (1 + 0.06 * k / steps)
        score, phase = _fold_score(peaks, 60.0 / bpm)
        if score > best[0]:
            best = (score, bpm, phase)
    score, bpm, phase = best
    for step in (0.01, 0.002):                              # polish
        for k in range(-10, 11):
            cand = bpm + k * step
            s2, p2 = _fold_score(peaks, 60.0 / cand, bins=96)
            if s2 > score:
                score, bpm, phase = s2, cand, p2
    # 2b. triplet check. Dotted and triplet patterns (very common in trap hats and 808s) can
    # make a tempo 2/3, 3/4, 4/3 or 3/2 of the real one look good to step 1. At the real tempo
    # the hits pile up tighter on the beat, so compare those relatives directly and keep the best.
    def strength(centre):
        """Best fit near a tempo, plus how well its double-time fits too. A real beat
        divides cleanly in two; a tempo that is 2/3 or 3/4 of the real one does not."""
        cs, cb, cp = 0.0, centre, 0.0
        for k in range(-60, 61):
            cand = centre * (1 + 0.012 * k / 60)
            s2, p2 = _fold_score(peaks, 60.0 / cand, bins=96)
            if s2 > cs:
                cs, cb, cp = s2, cand, p2
        return cs + _fold_score(peaks, 30.0 / cb, bins=96)[0], cs, cb, cp

    current = strength(bpm)
    for _round in range(2):
        switched = False
        for ratio in (1.5, 2.0 / 3.0, 4.0 / 3.0, 0.75):
            centre = current[2] * ratio
            if not 62.0 <= centre <= 200.0:
                continue
            cand = strength(centre)
            if cand[0] > current[0] * 1.06:
                current, switched = cand, True
        if not switched:
            break
    _total, score, bpm, phase = current
    for step in (0.01, 0.002):
        for k in range(-10, 11):
            cand = bpm + k * step
            s2, p2 = _fold_score(peaks, 60.0 / cand, bins=96)
            if s2 > score:
                score, bpm, phase = s2, cand, p2
    period = 60.0 / bpm
    # 3. nudge the phase onto the hits themselves (weighted average of how far off they land)
    off = wsum = 0.0
    for t, w in peaks:
        d = ((t - phase + period / 2) % period) - period / 2
        if abs(d) < period * 0.12:
            off += d * w; wsum += w
    if wsum:
        phase = (phase + off / wsum) % period
    phase -= HOP / RATE / 2                                  # a slice is stamped at its start
    beats, t = [], phase % period
    while t < duration:
        beats.append(round(t, 4)); t += period
    bar, bar_conf = find_bar_start(path, beats, pcm) if path is not None else (0, 0.0)
    return {"bpm": round(bpm, 2), "beats": beats, "duration": round(duration, 3), "confidence": round(min(1.0, score * 3.0), 2),
            "bar_start": bar, "bar_confidence": bar_conf,
            "method": "detected from the audio (steady-tempo grid fitted to the drum hits)"}


def find_bar_start(path, beats, pcm):
    """Guess which beat is the "one". Two clues, both about how produced music is built:
    the kick/808 lands hardest on the one, and sections (drops, intros, switch-ups) change
    on bar lines. Returns (index 0-3 of the first bar start in beats, confidence 0-1).
    It is a guess: the page lets you shift it by a beat when it is wrong."""
    if len(beats) < 24:
        return 0, 0.0
    try:
        bass = onset_envelope(decode_pcm(path, bass_only=True))
    except RenderError:
        return 0, 0.0
    reach = max(1, int(0.045 * FPS_ENV))
    kick = [0.0] * 4
    count = [0] * 4
    for i, t in enumerate(beats):
        c = int(t * FPS_ENV)
        seg = bass[max(0, c - reach):c + reach + 1]
        if seg:
            kick[i % 4] += max(seg); count[i % 4] += 1
    kick = [k / max(1, n) for k, n in zip(kick, count)]
    # loudness of each beat, then how much the next 8 beats differ from the last 8
    level = []
    for i in range(len(beats) - 1):
        a, b = int(beats[i] * RATE), int(beats[i + 1] * RATE)
        seg = pcm[a:b:8]
        level.append(math.log1p(sum(map(mul, seg, seg)) / max(1, len(seg)) / 2000.0) if len(seg) else 0.0)
    change = [0.0] * 4
    for i in range(8, len(level) - 8):
        d = abs(sum(level[i:i + 8]) - sum(level[i - 8:i])) / 8.0
        nb = [abs(sum(level[j:j + 8]) - sum(level[j - 8:j])) / 8.0 for j in (i - 1, i + 1) if 8 <= j < len(level) - 8]
        if all(d >= x for x in nb):
            change[i % 4] += d
    def norm(v):
        hi = max(v) or 1.0
        return [x / hi for x in v]
    total = [a + b for a, b in zip(norm(kick), norm(change))]
    order = sorted(range(4), key=total.__getitem__, reverse=True)
    conf = (total[order[0]] - total[order[1]]) / (total[order[0]] or 1.0)
    return order[0], round(max(0.0, min(1.0, conf * 2.5)), 2)


try:                                    # optional: sharper clip picking (faces, focus)
    import cv2 as _cv2
    import numpy as _np
except Exception:                       # not installed, or a broken install: the plain scorer is used
    _cv2 = _np = None
_FACES = {}


def moment_signals():
    """What 'best moments' can look at on this machine."""
    return ["movement", "brightness", "sharpness", "faces"] if _cv2 is not None else ["movement", "brightness"]


def _face_finder():
    if "c" not in _FACES:
        c = None
        try:
            xml = os.path.join(_cv2.data.haarcascades, "haarcascade_frontalface_default.xml")
            c = _cv2.CascadeClassifier(xml) if os.path.isfile(xml) else None
            if c is not None and c.empty():
                c = None
        except Exception:
            c = None
        _FACES["c"] = c
    return _FACES["c"]


def _frames(path, duration, w, h, step, budget):
    cmd = [tool("ffmpeg"), "-nostdin", "-v", "error"]
    if duration > 90:
        cmd += ["-skip_frame", "nokey"]
    cmd += ["-i", str(path), "-an", "-vf", "fps=%g,scale=%d:%d,format=gray" % (1 / step, w, h), "-f", "rawvideo", "-"]
    # Read as it comes and stop at the time budget: a huge camera file is scored as far as it
    # got (and the rest is simply not used), instead of giving nothing at all.
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, **NOWINDOW)
    out, deadline, frame = bytearray(), time.time() + budget, w * h
    try:
        while time.time() < deadline:
            chunk = p.stdout.read(frame * 8)
            if not chunk:
                break
            out += chunk
    finally:
        if p.poll() is None:
            p.kill()
        p.wait()
    n = len(out) // frame
    if n < 3:
        return None
    return bytes(out[:n * frame]), n


def analyze_motion(path, duration, budget=40):
    """How good each half second of a clip is. Always: how much the picture moves, and not too
    dark. With OpenCV also: in focus, and a face in shot. Long files are read at their key
    frames only. Returns None if the file cannot be read."""
    if duration <= 0.6:
        return None
    step = 0.5
    if _cv2 is not None:
        try:
            return _analyze_cv(path, duration, step, budget)
        except Exception:
            pass                                    # fall back to the plain scorer
    w, h = 32, 18
    got = _frames(path, duration, w, h, step, budget)
    if not got:
        return None
    raw, n = got
    scores, prev = [], None
    for i in range(n):
        f = raw[i * w * h:(i + 1) * w * h]
        bright = sum(f) / (w * h)
        if prev is None:
            move = 0.0
        else:
            move = sum(abs(a - b) for a, b in zip(f, prev)) / (w * h)
        prev = f
        scores.append(min(move, 40.0) * (0.25 if bright < 18 else 1.0))   # near-black frames are not a moment
    if len(scores) > 1:
        scores[0] = scores[1]
    return {"step": step, "scores": [round(x, 2) for x in scores], "signals": ["movement", "brightness"], "faces": 0,
            "read_to": round(n * step, 1)}


def _analyze_cv(path, duration, step, budget):
    w, h = 320, 180
    got = _frames(path, duration, w, h, step, budget)
    if not got:
        return None
    raw, n = got
    frames = _np.frombuffer(raw, dtype=_np.uint8, count=n * w * h).reshape(n, h, w)
    small = frames[:, ::5, ::5].astype(_np.int16)                      # 64 x 36 for movement
    move = _np.zeros(n)
    move[1:] = _np.abs(small[1:] - small[:-1]).mean(axis=(1, 2))
    if n > 1:
        move[0] = move[1]
    move = _np.minimum(move, 40.0)
    bright = frames.reshape(n, -1).mean(axis=1)
    sharp = _np.array([_cv2.Laplacian(f, _cv2.CV_64F).var() for f in frames])
    ref = float(_np.percentile(sharp, 80)) or 1.0
    focus = _np.clip(sharp / ref, 0.0, 1.0)                              # 1 = as sharp as this clip gets
    face = _np.zeros(n)
    finder = _face_finder()
    if finder is not None:
        for i in range(n):
            found = finder.detectMultiScale(frames[i], scaleFactor=1.15, minNeighbors=6, minSize=(28, 28))
            if len(found):
                biggest = max(int(fw) * int(fh) for (_x, _y, fw, fh) in found)
                face[i] = min(1.0, biggest / (w * h * 0.06))               # a face filling 6% of the frame = full marks
    # a face only counts if it is there for two samples in a row (one-frame hits are usually false)
    steady = face.copy()
    for i in range(n):
        if face[i] and not ((i and face[i - 1]) or (i + 1 < n and face[i + 1])):
            steady[i] = 0.0
    score = (move + 1.0) * (0.55 + 0.45 * focus) * (1.0 + 0.8 * steady)
    score = _np.where(bright < 18, score * 0.25, score)
    return {"step": step, "scores": [round(float(x), 2) for x in score], "signals": moment_signals(),
            "faces": int((steady > 0).sum()), "read_to": round(n * step, 1)}


def best_window(motion, length, duration, taken):
    """Start time of the liveliest stretch of this length that has not been used yet."""
    step, sc = motion["step"], motion["scores"]
    span = max(1, int(round(length / step)))
    last = min(len(sc) - span, int((duration - length - 0.05) / step))
    if last < 0:
        return None
    best, best_t = -1.0, None
    run = sum(sc[0:span])
    for i in range(0, last + 1):
        if i:
            run += sc[i + span - 1] - sc[i - 1]
        t = i * step
        if any(t < b and a < t + length for a, b in taken):
            continue
        if run > best:
            best, best_t = run, t
    return best_t


def thumbnail(path, at=None, width=320, style=None):
    """One JPEG frame of a video (bytes), a tenth of the way in unless told where."""
    info = probe(path)
    if not info["video"]:
        raise RenderError("that file has no picture")
    t = min(max(0.0, info["duration"] - 0.1), info["duration"] * 0.1 if at is None else max(0.0, float(at)))
    vf = "scale=%d:-2" % (int(width) // 2 * 2)
    if info.get("log"):
        vf += "," + LOG_TO_VIDEO
    look = grade_filter(style) if style in STYLES else ""
    if look:
        vf += "," + look
    r = subprocess.run([tool("ffmpeg"), "-nostdin", "-v", "error", "-ss", "%.3f" % t, "-i", str(path), "-frames:v", "1",
                        "-vf", vf, "-f", "image2pipe", "-c:v", "mjpeg", "-q:v", "5", "-"],
                       capture_output=True, timeout=30, **NOWINDOW)
    if r.returncode != 0 or len(r.stdout) < 200:
        raise RenderError("could not read a picture from %s" % Path(path).name)
    return r.stdout


EFFECTS = ("zoom", "shake", "flash", "glitch")


def style_effects(style):
    """The effects a look turns on by itself."""
    st = STYLES[style]
    return {"zoom": bool(st["every"]) and st["punch"] > 1.0, "shake": False, "flash": bool(st["flash"]), "glitch": False}


def hook_score(edit, beats=None, motions=None):
    """0-100 for how strong the first three seconds are, from things that can be measured:
    movement in the opening clips, how soon the first cut comes, how hard the song is hitting
    there, and whether it opens on a sure bar start. It is a guide, not a prediction of views."""
    clips = edit["clips"]
    if not clips:
        return {"score": 0, "parts": {}}
    window = min(3.0, edit["seconds"])
    # movement: the opening clips' source windows against the liveliest part of all the footage
    move, top = [], 0.0
    for m in (motions or {}).values():
        if m:
            top = max(top, max(m["scores"]))
    t = 0.0
    for c in clips:
        if t >= window:
            break
        m = (motions or {}).get(c["source"])
        if m:
            a = int(c["source_in"] / m["step"]); b = max(a + 1, int((c["source_in"] + c["seconds"]) / m["step"]))
            seg = m["scores"][a:b]
            if seg:
                move.append(sum(seg) / len(seg))
        t += c["seconds"]
    movement = min(1.0, (sum(move) / len(move)) / (top * 0.6)) if move and top > 0 else 0.5
    # pace: a first cut inside 1.5 s is full marks, none inside 3 s is zero
    first = clips[0]["seconds"]
    pace = max(0.0, min(1.0, (3.0 - first) / 1.5))
    # energy: the song under the opening against the song's loud parts
    energy = 0.5
    wf = (beats or {}).get("waveform")
    if wf and beats.get("duration"):
        a = int(edit["song_offset"] / beats["duration"] * len(wf)); b = max(a + 1, int((edit["song_offset"] + window) / beats["duration"] * len(wf)))
        seg = wf[a:b]
        loud = sorted(wf)[int(len(wf) * 0.9)] or 1.0
        if seg:
            energy = min(1.0, (sum(seg) / len(seg)) / loud)
    bar = min(1.0, 0.5 + (edit.get("bar") or {}).get("confidence", 0.0))
    fx = edit.get("effects") or {}
    hit = 1.0 if clips[0].get("punch") and any(fx.get(k) for k in EFFECTS) else 0.6
    score = 100 * (0.34 * movement + 0.24 * pace + 0.24 * energy + 0.10 * bar + 0.08 * hit)
    return {"score": int(round(max(0.0, min(100.0, score)))),
            "parts": {"movement": round(movement, 2), "pace": round(pace, 2), "song energy": round(energy, 2),
                      "bar start": round(bar, 2), "opening effect": round(hit, 2)}}


def list_media(folder):
    vids, auds = [], []
    for root, _dirs, files in os.walk(str(folder)):
        for name in sorted(files):
            ext = os.path.splitext(name)[1].lower()
            if name.startswith("."):
                continue
            if ext in VIDEO_EXT:
                vids.append(os.path.join(root, name))
            elif ext in AUDIO_EXT:
                auds.append(os.path.join(root, name))
        if len(vids) > 400:
            break
    return vids, auds


def build_edit(videos, beats, beats_per_clip=4, clip_count=None, max_seconds=None, fps=30, style="Social", start_beat=0,
               effects=None, strength=0.5, footage="auto"):
    """videos: probe() results that have picture. Returns clips whose cuts sit on beats."""
    videos = [v for v in videos if v.get("video") and v["duration"] > 0.2]
    if not videos:
        raise RenderError("no video files with a picture were found in that folder")
    if len(beats) < beats_per_clip + 1:
        raise RenderError("the song has too few beats for an edit")
    cuts = beats[max(0, int(start_beat)):][::beats_per_clip]
    if max_seconds:
        cuts = [c for c in cuts if c - cuts[0] <= max_seconds + 1e-6]
    if clip_count:
        cuts = cuts[:clip_count + 1]
    if len(cuts) < 2:
        raise RenderError("the edit would have no clips: use more beats or a longer song")
    if style not in STYLES:
        raise RenderError("unknown style")
    st = STYLES[style]
    fx = style_effects(style)
    if effects is not None:
        fx = {k: bool(effects.get(k)) for k in EFFECTS}
    strength = max(0.0, min(1.0, float(strength)))
    every = st["every"] or (2 if any(fx.values()) else 0)      # effects asked for on a look that has none: every 2nd clip
    if not any(fx.values()):
        every = 0
    clips, used, taken, frame0 = [], {}, {}, round(cuts[0] * fps)
    for i in range(len(cuts) - 1):
        f_in, f_out = round(cuts[i] * fps) - frame0, round(cuts[i + 1] * fps) - frame0
        frames = f_out - f_in
        if frames < 2:
            continue
        v = videos[i % len(videos)]
        k = used.get(v["path"], 0); used[v["path"]] = k + 1
        length = frames / fps
        room = max(0.0, v["duration"] - length - 0.1)
        src_in = round(min(room, 0.05 * v["duration"] + ((k * 0.381966) % 1.0) * room * 0.9), 3) if room > 0 else 0.0
        picked = False
        if v.get("motion") and room > 0:
            spans = taken.setdefault(v["path"], [])
            t = best_window(v["motion"], length, v["duration"], spans)
            if t is not None:
                src_in, picked = round(min(room, t), 3), True
                spans.append((src_in, src_in + length))
        clips.append({"index": len(clips) + 1, "source": v["path"], "source_name": os.path.basename(v["path"]),
                      "source_in": src_in, "frames": frames, "seconds": round(length, 3),
                      "start": round(f_in / fps, 3), "freeze_tail": v["duration"] < length, "best_moment": picked,
                      "log": (v.get("log") or "") if footage == "auto" else ("s-log3" if footage == "log" else ""),
                      "punch": bool(every) and (len(clips) % every == every - 1 or (len(clips) == 0 and effects is not None))})
    total = sum(c["frames"] for c in clips) / fps
    return {"fps": fps, "song_offset": round(cuts[0], 4), "seconds": round(total, 3), "clips": clips,
            "beats_per_clip": beats_per_clip, "style": style, "effects": fx, "strength": strength}


def ffmpeg_args(edit, song, out, size, quality="final", encoder="libx264"):
    w, h = size
    if quality == "preview":
        w, h = (w // 2) // 2 * 2, (h // 2) // 2 * 2
    elif quality == "4k":
        w, h = w * 2, h * 2                                   # 2160 on the short side (4K UHD for 16:9)
    fps = edit["fps"]
    st = STYLES[edit.get("style") or "Social"]
    fx = edit.get("effects") or style_effects(edit.get("style") or "Social")
    strength = float(edit.get("strength", 0.5))
    args = [tool("ffmpeg"), "-nostdin", "-y", "-v", "error", "-progress", "pipe:1", "-nostats"]
    parts, labels = [], []
    for i, c in enumerate(edit["clips"]):
        args += ["-ss", "%.3f" % c["source_in"], "-t", "%.3f" % (c["seconds"] + 1.0), "-i", c["source"]]
        hit = c["punch"]
        k = 2.0 * strength                                   # 0.5 on the knob = the look's own amount
        amount = 1.0 + (max(st["punch"], 1.08) - 1.0) * k
        zoom = ("scale=iw*%.3f:ih*%.3f," % (amount, amount)) if hit and fx["zoom"] and amount > 1.004 else ""
        grow, where = "", "crop=%d:%d" % (w, h)
        if hit and fx["shake"] and k > 0.02:
            px = max(2, int(round(min(w, h) * 0.022 * k)))     # how far it throws the frame, in pixels
            grow = "scale=iw+%d:ih+%d," % (px * 4, px * 4)
            where = ("crop=%d:%d:x='(iw-ow)/2+%d*sin(t*61)*max(0,1-t/0.35)':y='(ih-oh)/2+%d*cos(t*47)*max(0,1-t/0.35)'"
                     % (w, h, px, px))
        tail = ""
        if hit and fx["glitch"] and c["frames"] > 6 and k > 0.02:
            sh = max(2, int(round(w * 0.012 * k)))
            tail += ",rgbashift=rh=%d:bh=%d:gv=%d:enable='lt(t,0.2)',noise=alls=%d:allf=t:enable='lt(t,0.2)'" % (
                sh, -sh, max(1, sh // 3), int(10 + 30 * min(1.0, k)))
        if hit and fx["flash"] and c["frames"] > 6:
            tail += ",fade=t=in:st=0:d=%.3f:color=white" % (3.0 / fps)
        tolog = (LOG_TO_VIDEO + ",") if c.get("log") else ""
        parts.append("[%d:v:0]scale=%d:%d:force_original_aspect_ratio=increase,%s%s%s,%ssetsar=1,fps=%d,"
                     "tpad=stop_mode=clone:stop_duration=%.3f,trim=end_frame=%d,setpts=PTS-STARTPTS,format=yuv420p%s[v%d]"
                     % (i, w, h, zoom, grow, where, tolog, fps, c["seconds"] + 1.0, c["frames"], tail, i))
        labels.append("[v%d]" % i)
    look = grade_filter(edit.get("style") or "Social")
    parts.append("%sconcat=n=%d:v=1:a=0%s[vout]" % ("".join(labels), len(labels), ("," + look) if look else ""))
    n = len(edit["clips"])
    total = edit["seconds"]
    if song:
        args += ["-ss", "%.4f" % edit["song_offset"], "-t", "%.3f" % total, "-i", str(song)]
        parts.append("[%d:a:0]afade=t=in:d=0.02,afade=t=out:st=%.3f:d=0.4,aresample=48000[aout]" % (n, max(0.0, total - 0.4)))
    args += ["-filter_complex", ";".join(parts), "-map", "[vout]"]
    if song:
        args += ["-map", "[aout]", "-c:a", "aac", "-b:a", "192k"]
    if encoder == "h264_nvenc":
        args += ["-c:v", "h264_nvenc", "-preset", "p2" if quality == "preview" else "p5", "-rc", "vbr",
                 "-cq", "28" if quality == "preview" else "21", "-b:v", "0"]
    else:
        args += ["-c:v", "libx264", "-preset", "ultrafast" if quality == "preview" else "veryfast",
                 "-crf", "27" if quality == "preview" else "20"]
    args += ["-pix_fmt", "yuv420p", "-r", str(fps), "-t", "%.3f" % total, "-movflags", "+faststart", str(out)]
    return args


def render(edit, song, out, size, quality="final", on_progress=None, should_stop=None, encoder=None):
    """Returns (path, encoder used). Tries the graphics card first when it works; if that
    render fails for any reason it is done again on the CPU, so a busy GPU never loses the edit."""
    out = Path(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    tmp = out.with_name(out.stem + ".part" + out.suffix)
    first = encoder or pick_encoder()
    order = [first] + (["libx264"] if first != "libx264" else [])
    total_us = max(1.0, edit["seconds"] * 1e6)
    err = ""
    for enc in order:
        args = ffmpeg_args(edit, song, tmp, size, quality, enc)
        p = subprocess.Popen(args, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, **NOWINDOW)
        try:
            for line in p.stdout:
                if should_stop and should_stop():
                    p.kill()
                    raise RenderError("stopped")
                if line.startswith("out_time_us=") or line.startswith("out_time_ms="):
                    try:
                        done = float(line.split("=", 1)[1])
                    except ValueError:
                        continue
                    if on_progress:
                        on_progress(max(0.0, min(0.99, done / total_us)))
            err = p.stderr.read()
            code = p.wait(30)
        finally:
            if p.poll() is None:
                p.kill()
            if should_stop and should_stop():
                try:
                    tmp.unlink()
                except OSError:
                    pass
        if code == 0 and tmp.is_file() and tmp.stat().st_size >= 1000:
            os.replace(tmp, out)
            if on_progress:
                on_progress(1.0)
            return out, enc
        try:
            tmp.unlink()
        except OSError:
            pass
        if enc == "h264_nvenc":
            _ENCODER["v"] = "libx264"      # do not keep trying a GPU encoder that just failed
    last = [l for l in (err or "").strip().splitlines() if l.strip()]
    raise RenderError("FFmpeg could not make the video: " + (last[-1][:300] if last else "no reason given"))


def write_edl(edit, path, title="Billet Edit"):
    """A CMX3600 cut list, so the same edit can be rebuilt in Studio."""
    fps = edit["fps"]

    def tc(frames):
        f = int(round(frames))
        return "%02d:%02d:%02d:%02d" % (f // (fps * 3600), f // (fps * 60) % 60, f // fps % 60, f % fps)
    lines = ["TITLE: " + title, "FCM: NON-DROP FRAME", ""]
    pos = 0
    for c in edit["clips"]:
        s_in = c["source_in"] * fps
        lines.append("%03d  AX       V     C        %s %s %s %s" % (c["index"], tc(s_in), tc(s_in + c["frames"]), tc(pos), tc(pos + c["frames"])))
        lines.append("* FROM CLIP NAME: " + c["source_name"])
        pos += c["frames"]
    Path(path).write_text("\n".join(lines) + "\n", encoding="utf-8")
