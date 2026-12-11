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
  * It finds beats, not bar starts: the first cut is on a beat, which may
    not be the "one".
  * Clips are picked in order from each file, not by how good the moment is.
"""
import json
import math
import os
import shutil
import subprocess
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
            "width": int(v.get("width") or 0) if v else 0, "height": int(v.get("height") or 0) if v else 0}


def decode_pcm(path, max_seconds=900):
    """The song as mono 16-bit samples at 11025 Hz."""
    r = subprocess.run([tool("ffmpeg"), "-nostdin", "-v", "error", "-t", str(max_seconds), "-i", str(path), "-vn",
                        "-ac", "1", "-ar", str(RATE), "-af", "highpass=f=40", "-f", "s16le", "-"],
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
    return {"bpm": round(bpm, 2), "beats": beats, "duration": round(duration, 3), "confidence": round(min(1.0, score * 2.2), 2),
            "method": "detected from the audio (steady-tempo grid fitted to the drum hits)"}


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


def build_edit(videos, beats, beats_per_clip=4, clip_count=None, max_seconds=None, fps=30):
    """videos: probe() results that have picture. Returns clips whose cuts sit on beats."""
    videos = [v for v in videos if v.get("video") and v["duration"] > 0.2]
    if not videos:
        raise RenderError("no video files with a picture were found in that folder")
    if len(beats) < beats_per_clip + 1:
        raise RenderError("the song has too few beats for an edit")
    cuts = beats[::beats_per_clip]
    if max_seconds:
        cuts = [c for c in cuts if c - cuts[0] <= max_seconds + 1e-6]
    if clip_count:
        cuts = cuts[:clip_count + 1]
    if len(cuts) < 2:
        raise RenderError("the edit would have no clips: use more beats or a longer song")
    clips, used, frame0 = [], {}, round(cuts[0] * fps)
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
        clips.append({"index": len(clips) + 1, "source": v["path"], "source_name": os.path.basename(v["path"]),
                      "source_in": src_in, "frames": frames, "seconds": round(length, 3),
                      "start": round(f_in / fps, 3), "freeze_tail": v["duration"] < length,
                      "punch": len(clips) % 4 == 3})
    total = sum(c["frames"] for c in clips) / fps
    return {"fps": fps, "song_offset": round(cuts[0], 4), "seconds": round(total, 3), "clips": clips,
            "beats_per_clip": beats_per_clip}


def ffmpeg_args(edit, song, out, size, quality="final"):
    w, h = size
    if quality == "preview":
        w, h = (w // 2) // 2 * 2, (h // 2) // 2 * 2
    fps = edit["fps"]
    args = [tool("ffmpeg"), "-nostdin", "-y", "-v", "error", "-progress", "pipe:1", "-nostats"]
    parts, labels = [], []
    for i, c in enumerate(edit["clips"]):
        args += ["-ss", "%.3f" % c["source_in"], "-t", "%.3f" % (c["seconds"] + 1.0), "-i", c["source"]]
        zoom = "scale=iw*1.08:ih*1.08," if c["punch"] else ""
        parts.append("[%d:v:0]scale=%d:%d:force_original_aspect_ratio=increase,%scrop=%d:%d,setsar=1,fps=%d,"
                     "tpad=stop_mode=clone:stop_duration=%.3f,trim=end_frame=%d,setpts=PTS-STARTPTS,format=yuv420p[v%d]"
                     % (i, w, h, zoom, w, h, fps, c["seconds"] + 1.0, c["frames"], i))
        labels.append("[v%d]" % i)
    parts.append("%sconcat=n=%d:v=1:a=0[vout]" % ("".join(labels), len(labels)))
    n = len(edit["clips"])
    total = edit["seconds"]
    if song:
        args += ["-ss", "%.4f" % edit["song_offset"], "-t", "%.3f" % total, "-i", str(song)]
        parts.append("[%d:a:0]afade=t=in:d=0.02,afade=t=out:st=%.3f:d=0.4,aresample=48000[aout]" % (n, max(0.0, total - 0.4)))
    args += ["-filter_complex", ";".join(parts), "-map", "[vout]"]
    if song:
        args += ["-map", "[aout]", "-c:a", "aac", "-b:a", "192k"]
    args += ["-c:v", "libx264", "-preset", "veryfast" if quality == "final" else "ultrafast",
             "-crf", "20" if quality == "final" else "27", "-pix_fmt", "yuv420p", "-r", str(fps),
             "-t", "%.3f" % total, "-movflags", "+faststart", str(out)]
    return args


def render(edit, song, out, size, quality="final", on_progress=None, should_stop=None):
    out = Path(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    tmp = out.with_name(out.stem + ".part" + out.suffix)
    args = ffmpeg_args(edit, song, tmp, size, quality)
    p = subprocess.Popen(args, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, **NOWINDOW)
    total_us = max(1.0, edit["seconds"] * 1e6)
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
    if code != 0 or not tmp.is_file() or tmp.stat().st_size < 1000:
        try:
            tmp.unlink()
        except OSError:
            pass
        last = [l for l in (err or "").strip().splitlines() if l.strip()]
        raise RenderError("FFmpeg could not make the video: " + (last[-1][:300] if last else "no reason given"))
    os.replace(tmp, out)
    if on_progress:
        on_progress(1.0)
    return out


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
