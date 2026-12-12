#!/usr/bin/env python3
"""Tests for beat detection and rendering. Needs ffmpeg. Run: python3 test_render.py
Makes its own test songs (drum hits at a known tempo) and test videos in a
temp folder, so the right answer is known exactly."""
import json
import math
import shutil
import struct
import subprocess
import sys
import tempfile
import traceback
import wave
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import billet_render as R  # noqa: E402


def make_song(path, bpm, seconds=40, offset=0.31, swing_hats=True, rate=22050, seed=5, bar_from=None):
    """Kick on every beat, snare-ish noise on 2 and 4, quiet hats between, a bass note under it."""
    n = int(seconds * rate)
    buf = [0.0] * n
    period = 60.0 / bpm
    rnd = seed

    def noise():
        nonlocal rnd
        rnd = (rnd * 1103515245 + 12345) & 0x7FFFFFFF
        return rnd / 0x3FFFFFFF - 1.0
    for i in range(n):                                      # steady bass so it is not silence between hits
        buf[i] += 0.08 * math.sin(2 * math.pi * 55 * i / rate)
    k, t = 0, offset
    while t < seconds - 0.2:
        s = int(t * rate)
        one = bar_from is not None and (k - bar_from) % 4 == 0
        loud = 1.0 if bar_from is None else (1.0 if one else 0.35)   # with bars: the "one" hits hardest
        if bar_from is not None and ((k - bar_from) // 32) % 2 == 1:
            loud *= 0.5                                              # and a quieter section every 8 bars
        for j in range(int(0.09 * rate)):                   # kick
            if s + j < n:
                buf[s + j] += 0.75 * loud * math.sin(2 * math.pi * (110 - 600 * j / rate) * j / rate) * math.exp(-j / (0.03 * rate))
        if k % 2 == 1:                                      # snare
            for j in range(int(0.07 * rate)):
                if s + j < n:
                    buf[s + j] += 0.35 * noise() * math.exp(-j / (0.02 * rate))
        if swing_hats:
            h = int((t + period / 2) * rate)                # off-beat hat, much quieter
            for j in range(int(0.02 * rate)):
                if h + j < n:
                    buf[h + j] += 0.10 * noise() * math.exp(-j / (0.005 * rate))
        k += 1; t = offset + k * period
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x)) * 30000)) for x in buf))


def make_video(path, seconds, color, size="640x360"):
    subprocess.run(["ffmpeg", "-nostdin", "-y", "-v", "error", "-f", "lavfi", "-i",
                    "color=c=%s:s=%s:r=30:d=%s" % (color, size, seconds), "-c:v", "libx264", "-preset", "ultrafast",
                    "-pix_fmt", "yuv420p", str(path)], check=True)


def beat_error(found, bpm, offset):
    """Worst distance (seconds) of a found beat from the true grid."""
    period = 60.0 / bpm
    return max(abs(((b - offset + period / 2) % period) - period / 2) for b in found)


def test_finds_tempo_and_beats(tmp):
    for bpm, offset in ((120.0, 0.31), (87.5, 0.12), (140.0, 0.40), (99.3, 0.05), (160.0, 0.22)):
        song = tmp / ("song-%s.wav" % bpm)
        make_song(song, bpm, offset=offset)
        r = R.detect_beats(song)
        assert abs(r["bpm"] - bpm) < 0.12, "tempo %s found as %s" % (bpm, r["bpm"])
        err = beat_error(r["beats"], bpm, offset)
        assert err < 0.030, "tempo %s: beats are %.0f ms off" % (bpm, err * 1000)
        assert r["confidence"] > 0.5 and abs(r["duration"] - 40) < 0.5
        assert len(r["beats"]) in range(int(40 * bpm / 60) - 2, int(40 * bpm / 60) + 2)


def test_song_without_hats_and_long_song_does_not_drift(tmp):
    song = tmp / "long.wav"
    make_song(song, 93.0, seconds=150, offset=0.2, swing_hats=False)
    r = R.detect_beats(song)
    assert abs(r["bpm"] - 93.0) < 0.05, r["bpm"]
    assert beat_error(r["beats"][-20:], 93.0, 0.2) < 0.035, "the last beats of a long song drifted"


def test_refuses_silence_and_junk(tmp):
    with wave.open(str(tmp / "silence.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(22050); w.writeframes(b"\0\0" * 22050 * 8)
    for bad in (tmp / "silence.wav",):
        try:
            R.detect_beats(bad)
        except R.RenderError:
            continue
        raise AssertionError("silence should be refused")
    (tmp / "junk.mp4").write_bytes(b"not a video at all")
    for fn in (lambda: R.probe(tmp / "junk.mp4"), lambda: R.decode_pcm(tmp / "junk.mp4")):
        try:
            fn()
        except R.RenderError:
            continue
        raise AssertionError("junk should be refused")


def test_cuts_land_on_beats_and_render_matches(tmp):
    song = tmp / "song.wav"
    make_song(song, 120.0, seconds=30, offset=0.31)
    vids = []
    for name, secs, color in (("red.mp4", 6, "red"), ("green.mp4", 9, "green"), ("blue.mp4", 0.8, "blue")):
        make_video(tmp / name, secs, color); vids.append(R.probe(tmp / name))
    assert vids[0]["video"] and abs(vids[0]["duration"] - 6) < 0.1 and vids[0]["width"] == 640
    beats = R.detect_beats(song)
    edit = R.build_edit(vids, beats["beats"], beats_per_clip=4, clip_count=6)
    assert len(edit["clips"]) == 6 and [c["source_name"] for c in edit["clips"][:3]] == ["red.mp4", "green.mp4", "blue.mp4"]
    # every cut is on a beat (to the frame), and the clip lengths add up exactly
    assert all(abs(c["seconds"] - 2.0) < 1 / 30 + 1e-6 for c in edit["clips"]), [c["seconds"] for c in edit["clips"]]
    assert abs(edit["seconds"] - 12.0) < 0.05 and abs(sum(c["frames"] for c in edit["clips"]) - edit["seconds"] * 30) < 0.01
    assert abs(edit["song_offset"] - 0.31) < 0.03
    assert all(c["source_in"] + c["seconds"] <= v["duration"] + 0.01 for c in edit["clips"] for v in vids
               if v["path"] == c["source"] and not c["freeze_tail"])
    assert [c["freeze_tail"] for c in edit["clips"][:3]] == [False, False, True]   # the 0.8 s clip is held on its last frame
    seen = []
    out, enc = R.render(edit, song, tmp / "out" / "edit.mp4", R.SIZES["9:16"], quality="preview", on_progress=seen.append)
    assert enc in ("libx264", "h264_nvenc")
    info = R.probe(out)
    assert info["video"] and info["audio"] and (info["width"], info["height"]) == (540, 960), info
    assert abs(info["duration"] - edit["seconds"]) < 0.12, info["duration"]
    assert seen and seen[-1] == 1.0 and seen == sorted(seen)
    assert not list((tmp / "out").glob("*.part*"))
    # the picture really changes at the cuts: sample a frame in the middle of clips 1, 2 and 3
    def colour_at(t):
        r = subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-ss", str(t), "-i", str(out), "-frames:v", "1",
                            "-vf", "scale=1:1", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True)
        return tuple(r.stdout[:3])
    r1, g1, b1 = colour_at(1.0), colour_at(3.0), colour_at(5.0)
    assert edit["style"] == "Social" and r1[0] > 150 and r1[1] < 90, r1
    assert g1[1] > 90 and g1[0] < 90, g1
    assert b1[2] > 150 and b1[0] < 90, b1
    R.write_edl(edit, tmp / "out" / "edit.edl")
    edl = (tmp / "out" / "edit.edl").read_text()
    assert edl.count("FROM CLIP NAME") == 6 and "00:00:00:00 00:00:02:00" in edl


def test_render_failure_is_plain_and_leaves_no_file(tmp):
    make_video(tmp / "a.mp4", 2, "red")
    edit = {"fps": 30, "song_offset": 0.0, "seconds": 1.0, "beats_per_clip": 4, "clips": [
        {"index": 1, "source": str(tmp / "missing.mp4"), "source_name": "missing.mp4", "source_in": 0.0, "frames": 30,
         "seconds": 1.0, "start": 0.0, "freeze_tail": False, "punch": False}]}
    try:
        R.render(edit, None, tmp / "o" / "x.mp4", (640, 360), quality="preview")
    except R.RenderError as e:
        assert "FFmpeg could not make the video" in str(e)
    else:
        raise AssertionError("expected a failure")
    assert not list((tmp / "o").glob("*"))
    for bad in (lambda: R.build_edit([], [0, 1, 2, 3, 4, 5]), lambda: R.build_edit([R.probe(tmp / "a.mp4")], [0.0, 0.5])):
        try:
            bad()
        except R.RenderError:
            continue
        raise AssertionError("expected a refusal")


def test_styles_change_the_picture_and_gpu_failure_falls_back(tmp):
    make_song(tmp / "s.wav", 120.0, seconds=12, offset=0.2)
    subprocess.run(["ffmpeg", "-nostdin", "-y", "-v", "error", "-f", "lavfi", "-i", "color=c=0x808080:s=320x240:r=30:d=6",
                    "-c:v", "libx264", "-preset", "ultrafast", "-pix_fmt", "yuv420p", str(tmp / "grey.mp4")], check=True)
    vids, beats = [R.probe(tmp / "grey.mp4")], R.detect_beats(tmp / "s.wav")

    def grey_after(style):
        edit = R.build_edit(vids, beats["beats"], 2, 4, style=style)
        out, _ = R.render(edit, tmp / "s.wav", tmp / "o" / (style.replace(" ", "") + ".mp4"), (320, 240), quality="preview", encoder="libx264")
        r = subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-ss", "0.5", "-i", str(out), "-frames:v", "1", "-vf", "scale=1:1",
                            "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True)
        return tuple(r.stdout[:3]), edit
    clean, e0 = grey_after("Clean")
    goku, e1 = grey_after("Goku")
    megumi, _ = grey_after("Megumi Fushiguro")
    assert max(clean) - min(clean) <= 6, clean                       # Clean leaves grey as grey
    assert goku[0] > goku[2] + 25 and goku[0] > clean[0] + 10, goku   # Goku: gold, red lifted, blue pulled
    assert megumi[2] > megumi[1] + 20, megumi                         # Megumi: purple, blue lifted
    assert [c["punch"] for c in e1["clips"]] == [False, True, False, True]      # Goku hits every 2nd clip
    assert [c["punch"] for c in e0["clips"]] == [False, False, False, True]     # Clean every 4th
    assert not any(c["punch"] for c in R.build_edit(vids, beats["beats"], 2, 4, style="Cruise")["clips"])
    assert set(R.STYLES) >= {"Social", "Anime", "Cruise", "Birthday", "David Martinez", "Ichigo Kurosaki", "Goku", "Reggie Star", "Megumi Fushiguro"}
    try:
        R.build_edit(vids, beats["beats"], 2, 4, style="Nope")
    except R.RenderError:
        pass
    else:
        raise AssertionError("unknown style should be refused")
    # a GPU encoder that is not there (this test machine has none) must fall back to the CPU and still finish
    R._ENCODER.clear()
    out, enc = R.render(e0, tmp / "s.wav", tmp / "o" / "fallback.mp4", (320, 240), quality="preview", encoder="h264_nvenc")
    if enc == "libx264":
        assert R._ENCODER.get("v") == "libx264" and R.probe(out)["video"]
    R._ENCODER.clear()


def test_finds_the_one(tmp):
    for bar_from in (0, 1, 2, 3):
        song = tmp / ("bars%d.wav" % bar_from)
        make_song(song, 100.0, seconds=90, offset=0.2, bar_from=bar_from)
        r = R.detect_beats(song)
        assert abs(r["bpm"] - 100.0) < 0.1
        first = round((r["beats"][0] - 0.2) / 0.6)          # which true beat the grid starts on
        want = (bar_from - first) % 4
        assert r["bar_start"] == want, "bar starts on beat %d, found %d (confidence %s)" % (want, r["bar_start"], r["bar_confidence"])
        assert r["bar_confidence"] > 0.3
    make_song(tmp / "flat.wav", 100.0, seconds=40)          # no accents at all: a guess, and it says so
    assert R.detect_beats(tmp / "flat.wav")["bar_confidence"] < 0.3
    beats = [i * 0.5 for i in range(40)]
    make_video(tmp / "v.mp4", 6, "red")
    e = R.build_edit([R.probe(tmp / "v.mp4")], beats, 4, 3, start_beat=2)
    assert abs(e["song_offset"] - 1.0) < 1e-6 and len(e["clips"]) == 3


def test_picks_the_lively_part(tmp):
    # 5 seconds of a still grey card, then 5 seconds of moving test pattern, in one file
    subprocess.run(["ffmpeg", "-nostdin", "-y", "-v", "error", "-f", "lavfi", "-i", "color=c=gray:s=320x180:r=30:d=5",
                    "-f", "lavfi", "-i", "testsrc2=s=320x180:r=30:d=5", "-filter_complex", "[0:v][1:v]concat=n=2:v=1[v]",
                    "-map", "[v]", "-c:v", "libx264", "-preset", "ultrafast", "-pix_fmt", "yuv420p", str(tmp / "half.mp4")], check=True)
    v = R.probe(tmp / "half.mp4")
    v["motion"] = R.analyze_motion(v["path"], v["duration"])
    assert v["motion"] and len(v["motion"]["scores"]) >= 18
    still, moving = sum(v["motion"]["scores"][2:9]), sum(v["motion"]["scores"][11:19])
    assert moving > still * 5 + 1, (still, moving)
    beats = [i * 0.5 for i in range(40)]
    e = R.build_edit([v], beats, 4, 2)
    assert all(c["best_moment"] and c["source_in"] >= 4.5 for c in e["clips"]), [(c["source_in"], c["best_moment"]) for c in e["clips"]]
    a, b = e["clips"][0], e["clips"][1]
    assert abs(a["source_in"] - b["source_in"]) >= a["seconds"] - 0.01, "the two clips overlap"
    plain = R.build_edit([R.probe(tmp / "half.mp4")], beats, 4, 2)
    assert not any(c["best_moment"] for c in plain["clips"])           # no analysis: old in-order behaviour
    assert R.analyze_motion(tmp / "nope.mp4", 10) is None and R.analyze_motion(v["path"], 0.2) is None


def test_waveform_and_media_listing(tmp):
    make_song(tmp / "s.wav", 100.0, seconds=10)
    wf = R.waveform(R.decode_pcm(tmp / "s.wav"), buckets=300)
    assert 280 <= len(wf) <= 300 and 0.5 < max(wf) <= 1.0 and min(wf) >= 0
    make_video(tmp / "v.mp4", 1, "red"); (tmp / "notes.txt").write_text("x"); (tmp / ".hidden.mp4").write_text("x")
    v, a = R.list_media(tmp)
    assert [Path(x).name for x in v] == ["v.mp4"] and [Path(x).name for x in a] == ["s.wav"]


def _frame(path, t, size=(64, 36)):
    r = subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-ss", "%.3f" % t, "-i", str(path), "-frames:v", "1",
                        "-vf", "scale=%d:%d,format=rgb24" % size, "-f", "rawvideo", "-"], capture_output=True)
    return r.stdout


def test_effects_render_and_change_the_picture(tmp):
    """Every effect switch renders, and each one really changes the first frames of a hit clip."""
    make_song(tmp / "s.wav", 120.0, seconds=8)
    subprocess.run(["ffmpeg", "-nostdin", "-y", "-v", "error", "-f", "lavfi", "-i", "testsrc2=s=640x360:r=30:d=6",
                    "-pix_fmt", "yuv420p", str(tmp / "v.mp4")], check=True)
    beats = R.detect_beats(tmp / "s.wav")
    vids = [R.probe(tmp / "v.mp4")]
    base = None
    outs = {}
    for name in ("none",) + R.EFFECTS:
        fx = {k: (k == name) for k in R.EFFECTS}
        edit = R.build_edit(vids, beats["beats"], 4, 2, style="Clean", effects=fx, strength=0.8)
        assert edit["clips"][0]["punch"] == (name != "none"), name       # effects asked for: the opening clip hits
        out, _enc = R.render(edit, tmp / "s.wav", tmp / (name + ".mp4"), (320, 180), "final", encoder="libx264")
        info = R.probe(out)
        assert abs(info["duration"] - edit["seconds"]) < 0.12, (name, info["duration"], edit["seconds"])
        outs[name] = _frame(out, 0.04)
    for name in R.EFFECTS:
        diff = sum(abs(a - b) for a, b in zip(outs[name], outs["none"])) / len(outs["none"])
        assert diff > 2.0, (name, diff)


def test_hook_score_and_thumbnail_and_4k(tmp):
    make_song(tmp / "s.wav", 100.0, seconds=12)
    make_video(tmp / "v.mp4", 6, "blue")
    beats = dict(R.detect_beats(tmp / "s.wav"))
    beats["waveform"] = R.waveform(R.decode_pcm(tmp / "s.wav"))
    v = R.probe(tmp / "v.mp4")
    fast = R.build_edit([v], beats["beats"], 2, 4, style="Goku")
    slow = R.build_edit([v], beats["beats"], 16, 1, style="Clean", effects={})
    hf, hs = R.hook_score(fast, beats, {}), R.hook_score(slow, beats, {})
    assert 0 <= hs["score"] < hf["score"] <= 100, (hf, hs)                # quick cuts + a hit beat one long take
    jpg = R.thumbnail(tmp / "v.mp4", width=200)
    assert jpg[:2] == b"\xff\xd8" and len(jpg) > 300
    graded = R.thumbnail(tmp / "v.mp4", width=200, style="Goku")
    assert graded != jpg
    args = R.ffmpeg_args(fast, None, tmp / "o.mp4", R.SIZES["16:9"], "4k")
    assert any("scale=3840:2160" in a for a in args)


def test_camera_log_found_and_converted(tmp):
    """S-Log3 is read from the camera's XML (next to the file, or next to the camera file a clip was cut
    from) and converted: the same frame comes out with real blacks and more contrast."""
    xml = '<NonRealTimeMeta><AcquisitionRecord><Group name="CameraUnitMetadataSet">' \
          '<Item name="CaptureGammaEquation" value="s-log3-cine"/></Group></AcquisitionRecord></NonRealTimeMeta>'
    (tmp / "C0001M01.XML").write_text(xml)
    # a flat, grey "log" picture: a ramp squeezed into code values 95..600 of 1023
    subprocess.run(["ffmpeg", "-nostdin", "-y", "-v", "error", "-f", "lavfi", "-i", "gradients=s=320x180:c0=0x2a2a2a:c1=0xa0a0a0:x0=0:y0=0:x1=320:y1=0:d=3:r=30",
                    "-pix_fmt", "yuv420p", str(tmp / "C0001.MP4")], check=True)
    (tmp / "C0001_clips").mkdir()
    shutil.copy(tmp / "C0001.MP4", tmp / "C0001_clips" / "clip_01.mp4")
    shutil.copy(tmp / "C0001.MP4", tmp / "other.mp4")
    assert R.camera_log(tmp / "C0001.MP4") == "s-log3"
    assert R.camera_log(tmp / "C0001_clips" / "clip_01.mp4") == "s-log3"
    assert R.camera_log(tmp / "other.mp4") == ""
    assert R.probe(tmp / "C0001.MP4")["log"] == "s-log3"
    make_song(tmp / "s.wav", 120.0, seconds=6)
    beats = R.detect_beats(tmp / "s.wav")
    v = R.probe(tmp / "C0001.MP4")
    spread = {}
    for mode in ("auto", "normal"):
        edit = R.build_edit([v], beats["beats"], 4, 1, style="Clean", effects={}, footage=mode)
        assert edit["clips"][0]["log"] == ("s-log3" if mode == "auto" else "")
        out, _e = R.render(edit, None, tmp / (mode + ".mp4"), (320, 180), "final", encoder="libx264")
        px = _frame(out, 0.5, (64, 1))
        lum = [px[i] for i in range(0, len(px), 3)]
        spread[mode] = (min(lum), max(lum))
    assert spread["auto"][0] <= spread["normal"][0], spread                   # blacks no higher
    assert spread["auto"][1] - spread["auto"][0] > spread["normal"][1] - spread["normal"][0] + 40, spread   # far more contrast
    jpg_log = R.thumbnail(tmp / "C0001.MP4", width=160)
    jpg_plain = R.thumbnail(tmp / "other.mp4", width=160)
    assert jpg_log != jpg_plain                                              # the bins show it converted too


def test_long_file_is_scored_as_far_as_time_allows(tmp):
    subprocess.run(["ffmpeg", "-nostdin", "-y", "-v", "error", "-f", "lavfi", "-i", "testsrc2=s=1280x720:r=30:d=40",
                    "-pix_fmt", "yuv420p", "-preset", "ultrafast", str(tmp / "long.mp4")], check=True)
    m = R.analyze_motion(tmp / "long.mp4", 40.0, budget=0.6)
    assert m is not None and 1.5 <= len(m["scores"]) * m["step"] < 40, (m and len(m["scores"]))   # partial, not nothing
    assert R.best_window(m, 1.0, 40.0, []) is not None


def main():
    if not shutil.which("ffmpeg") or not shutil.which("ffprobe"):
        print("SKIPPED: ffmpeg/ffprobe not installed on this computer"); return 0
    tests = [(n, f) for n, f in sorted(globals().items()) if n.startswith("test_") and callable(f)]
    passed = failed = 0
    for name, fn in tests:
        tmp = Path(tempfile.mkdtemp(prefix="billet-render-"))
        try:
            fn(tmp); passed += 1
        except Exception:
            failed += 1; print("FAIL %s" % name); traceback.print_exc()
        finally:
            shutil.rmtree(tmp, ignore_errors=True)
    print("%d passed, %d failed" % (passed, failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
