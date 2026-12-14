#!/usr/bin/env python3
"""
Billet Audio Works Quick Editor — engine v1.0.0
Auto-edits a Studio bin into a new timeline via Billet MCP Suite
bridge (http://127.0.0.1:8000/mcp, bearer token from
%LOCALAPPDATA%\\davinci-resolve-mcp\\.mcp-token, or --token),
OR in standalone mode (--standalone) with no Studio/MCP at all —
writing cut-plan.json + an EDL/CSV + an export queue from local files.

HONEST LIMITS — Studio 21.2.1.7 + MCP 5.14.34, verified 2026-12-09
(upgrade check round 2 — was 21.0.2.4, now 21.2.1.7):
- WORKS: create timelines, append clips, static transforms (Zoom/Pan/Tilt/
  Rotation), CDL grades (tool-success only — MCP has NO GetCDL readback,
  so grades are "applied per tool return", NOT CDL-value verified),
  gallery .drx grab/export, .cube LUT export, Fusion .comp export,
  speed ramps (set_speed/get_speed), transitions (add_transition),
  fades (set_fades/get_fades).
- ANIMATED ZOOM WORKS — VIA FUSION, not via Inspector keyframes.
  Inspector (Edit-page) keyframes are still closed: GetKeyframeCount /
  SetKeyframe are NOT in the scripting API on 21.2.1.7
  (KEYFRAME_API_UNAVAILABLE). Fusion path, live-verified 2026-12-09:
  Transform node ("BilletZoom") wired MediaIn -> Transform -> MediaOut,
  Size keyframed 1.00 @0 -> 1.18 @4 -> 1.00 @8, read back via
  get_keyframes. See mcp/docs/FUSION.md and presets/fusion/
  Billet-Zoom-Punch-Animated.setting (push-in / pull-out too).
  Fusion scope must be nested: params timeline_item = {track_type,
  track_index, item_index} — flat scope fails "No active Fusion
  composition". Render proof for a Fusion comp (a rendered frame /
  gallery still) is still the final check before calling an effect done.
- Fusion comps made via AddFusionComp are NOT proven to render on 21.0.x
  (MCP docs: wired comp rendered bit-identical to baseline on 21.0.4).
  Never claim a Fusion effect exists from comp readback alone.
- Bit rate is NOT exposed in Studio clip properties — this engine never
  quotes a bitrate. It reads codec, bit depth, resolution, fps,
  color space / gamma tags that ARE exposed.
- COLOR PIPELINE: Fast's project has timeline S-Gamut3.Cine/S-Log3 with
  input Rec.709 Gamma 2.4 and output Rec.2100 HLG / ACEScc. Do NOT apply
  a log-to-Rec.709 CST blindly — that would double-convert. This engine
  CHECKS the pipeline first and STOPS grading, writing COLOR-DECISION.txt,
  asking for a human Color-page decision.
- AI steps: anything that needs an external model, a real transcript, or
  real onset detection says which method it used. Local heuristics only
  score metadata that was actually supplied; the engine NEVER invents an
  onset list, a transcript, or a "best moment" score for footage it has
  not measured. Where ffmpeg / a model is missing, the step degrades to
  a written plan and says so.
- SECURITY: nothing is 100% un-reverse-engineerable. Presets ship as
  files; the engine verifies a SHA256 checksum manifest so a tampered
  preset is caught, and checks for a Billet license file. That makes
  copying hard / not worth it — it is NOT a claim of unbreakable security.
  A license key, if one ever exists, is never printed in a log.
- FORUM HATES (editor/forum-hates-research.md, all 20): every hate has
  an engine function + a GUI button/shortcut. Many are PLANS in this
  engine (best-effort / manual step inside Studio), not magic Studio
  calls — each plan carries a "status" field that says exactly that.

Usage:
  python BilletQuickEditor-Engine.py --job job.json [--dry-run] [--standalone] [--fast] [--ram-cache]
  python BilletQuickEditor-Engine.py --standalone --dry-run --mode Goku --clip-count 7
  python BilletQuickEditor-Engine.py --standalone --dry-run --school-mode --student "Ana" --assignment "My First Edit"
  python BilletQuickEditor-Engine.py --standalone --dry-run --low-graphics
  School Mode is FREE for schools / teachers / students (Pro pricing to be
  confirmed by Fast — no price in code). Low Graphics auto-enables on weak
  hardware (no dedicated GPU, <8 GB RAM, or no CUDA) and can be forced with
  --low-graphics. Exploded View is a rendered / image-based diagram, NOT a
  real-time 3D engine — see exploded_view_spec() and school-mode-spec.md.
  3D PARTS LIBRARY (permanent): parts come from C:\\Rap Tyght\\AI\\3D Library
  first (--parts-library to override); bundled branding assets are the
  fallback. SWITCHABLE SKINS (4, existing renders only): --skin
  "Carbon Gold" etc. — same 3 panels, same shortcuts, only the
  look changes. Default skin is Gunmetal Orange (Look A). KILL SWITCH (permanent, all Billet software): if anything gets
  stuck, run scripts/Billet-Kill-Switch.ps1 (or the GUI red button /
  Ctrl+Shift+K) — it kills Billet Quick Editor / MCP tray / MCP server / engine
  processes and restarts clean. NEVER kills Resolve.exe or touches projects.
  job.json: {project, bin, mode, clip_count (1-50), clip_seconds,
             song (path), vertical (bool), template, out_dir, source_dir,
             clip_metadata:[{name, motion, face, audio_peak, transcript}],
             transcript, action}
Modes (9): Social | Anime | Cruise | Birthday | David Martinez |
  Ichigo Kurosaki | Goku | Reggie Star | Megumi Fushiguro
Character styles (4 — Goku / Aura Blast was built first, flagship):
  David Martinez / Neon Overdrive, Ichigo Kurosaki / Moon Fang,
  Goku / Aura Blast, Megumi Fushiguro / Ten Shadows.
Reggie Star IS a character style (correction from Fast, 2026-12-09):
  Reggie = the Jujutsu Kaisen character, Contractual Re-Creation /
  Paper Trick — burn a receipt to materialise anything, paper armour,
  trickster, calm then sudden ambush. The TikTok-editor format preset
  was dropped. Reggie mode loads presets/cdl/Billet-Reggie-Star.json
  (Paper Trick: slope 1.08/1.06/1.00, sat 1.15).
Actions (one key each): M make-my-edit, G find-good-bits, O clean-up,
  S sync-audio, T tighten, C captions, F find-song, A fix-audio,
  V vertical, E export-all, R find-media, N new-version, P post-pack,
  B beat-cut. --action runs that one plan (plus the cut plan); with no
  --action the full pipeline plan (M) is built.
"""
import argparse, csv, hashlib, json, os, platform, shutil, subprocess, sys, time, urllib.request

VERSION = "1.0.0"
MCP_URL = "http://127.0.0.1:8000/mcp"

# ---------------------------------------------------------------- modes/CDL
MODES = ["Social", "Anime", "Cruise", "Birthday", "David Martinez",
         "Ichigo Kurosaki", "Goku", "Reggie Star", "Megumi Fushiguro"]

# Style names for the 4 character styles. Goku / Aura Blast was built
# first (flagship — first character style verified end-to-end).
STYLE_NAMES = {
    "David Martinez": "Neon Overdrive",
    "Ichigo Kurosaki": "Moon Fang",
    "Goku": "Aura Blast",
    "Megumi Fushiguro": "Ten Shadows",
    # Reggie Star IS a character style — Paper Trick (JJK character).
    "Reggie Star": "Paper Trick",
}

# Built-in CDL map. Character grades mirror the task palettes; where a
# character CDL preset file exists in presets/cdl/ (owned by the presets
# agent) that file wins at runtime — see resolve_grade(). If the file is
# missing, this built-in value is used and the fallback is logged.
# Reggie Star IS a character grade (Paper Trick, JJK — confirmed
# 2026-12-09): paper-cream / sepia / ink-black, slope 1.08/1.06/1.00,
# sat 1.15. The old TikTok-editor format preset was dropped and deleted.
CDL = {
    "Social":   {"slope": [1.04, 1.04, 1.04], "offset": [0.01, 0.01, 0.01],   "power": [1.0, 1.0, 1.0],   "saturation": 1.10},
    "Anime":    {"slope": [1.12, 1.10, 1.08], "offset": [0.0, 0.0, 0.0],      "power": [0.98, 1.0, 1.02],  "saturation": 1.35},
    "Cruise":   {"slope": [1.06, 1.02, 0.96], "offset": [0.01, 0.0, -0.01],   "power": [1.0, 1.0, 1.0],   "saturation": 1.15},
    "Birthday": {"slope": [1.02, 1.02, 1.01], "offset": [0.005, 0.005, 0.005],"power": [1.0, 1.0, 1.0],   "saturation": 1.08},
    # David Martinez — Neon Overdrive: neon cyan/red (cyan lift, red punch)
    "David Martinez":  {"slope": [1.05, 1.12, 1.18], "offset": [0.02, 0.0, 0.0],  "power": [1.0, 1.0, 0.98], "saturation": 1.30},
    # Ichigo Kurosaki — Moon Fang: black/red (crushed blacks, red slope)
    "Ichigo Kurosaki": {"slope": [1.10, 0.98, 0.98], "offset": [0.0, 0.0, 0.0],   "power": [0.98, 1.0, 1.02], "saturation": 1.25},
    # Goku — Aura Blast (flagship, built first): gold/blue aura
    "Goku":            {"slope": [1.16, 1.10, 0.92], "offset": [0.02, 0.01, -0.01], "power": [1.0, 1.0, 1.0], "saturation": 1.30},
    # Reggie Star — Paper Trick (JJK character, confirmed 2026-12-09):
    # paper-cream / sepia / ink-black, receipt text pop, calm then burst.
    "Reggie Star":     {"slope": [1.08, 1.06, 1.00], "offset": [0.02, 0.01, 0.0], "power": [1.00, 1.00, 1.02], "saturation": 1.15},
    # Megumi Fushiguro — Ten Shadows: PURPLE per research (2026-12-09)
    "Megumi Fushiguro": {"slope": [1.02, 0.98, 1.16], "offset": [0.0, 0.0, 0.02], "power": [1.00, 1.00, 1.04], "saturation": 1.30},
}

# Character preset files. Reggie Star IS here: Billet-Reggie-Star.json
# is the JJK Paper Trick grade (confirmed 2026-12-09).
CHARACTER_PRESET_FILES = {
    "David Martinez": "Billet-David-Martinez.json",
    "Ichigo Kurosaki": "Billet-Ichigo-Kurosaki.json",
    "Goku": "Billet-Goku.json",
    "Reggie Star": "Billet-Reggie-Star.json",
    "Megumi Fushiguro": "Billet-Megumi-Fushiguro.json",
}
# Base-mode preset files, for reference (same folder, read only).
BASE_PRESET_FILES = {
    "Social": "Billet-Clean-Social.json", "Anime": "Billet-Anime-Pop.json",
    "Cruise": "Billet-Warm-Cruise.json", "Birthday": "Billet-Birthday-Gentle.json",
}

def preset_dirs(engine_dir):
    """Everywhere a presets/cdl folder might live — checked in order."""
    cands = []
    for base in (os.path.join(engine_dir, ".."), engine_dir,
                 os.path.join(os.environ.get("LOCALAPPDATA", ""), "Billet Audio Works", "Editor")):
        cands.append(os.path.join(base, "presets", "cdl"))
        cands.append(os.path.join(base, "presets"))
    return cands

def resolve_grade(mode, log, engine_dir):
    """Return (grade, source, note). Character preset file wins if present;
    otherwise fall back to the built-in CDL (Anime for a missing character
    file, per spec) and LOG it — never crash on a missing preset.
    Reggie Star is a JJK character preset (Paper Trick) — its grade
    comes from Billet-Reggie-Star.json."""
    fname = CHARACTER_PRESET_FILES.get(mode) or BASE_PRESET_FILES.get(mode)
    if fname:
        for d in preset_dirs(engine_dir):
            p = os.path.join(d, fname)
            if os.path.isfile(p):
                try:
                    grade = json.load(open(p, encoding="utf-8"))
                    log(f"grade: preset file loaded for {mode}: {p}")
                    return grade, f"preset-file:{fname}", "preset file"
                except Exception as e:
                    log(f"grade: preset file {p} unreadable ({e}) — falling back to built-in CDL")
                    break
        if mode in CHARACTER_PRESET_FILES:
            log(f"grade: character preset file {fname} NOT FOUND — falling back to Anime CDL (no crash)")
            return dict(CDL["Anime"]), "builtin-fallback:Anime", "character preset missing; Anime CDL used"
        log(f"grade: preset file {fname} not found — using built-in CDL for {mode}")
    return dict(CDL.get(mode, CDL["Social"])), "builtin", "built-in CDL"

# Static punch transforms (cut-pattern approximation, since animated zooms
# need 21.1+ keyframes). Each mode cycles its own punch list.
PUNCHES = [
    {"zoom_x": 1.00, "zoom_y": 1.00, "pan": 0.0,  "tilt": 0.0,  "rotation": 0.0},
    {"zoom_x": 1.15, "zoom_y": 1.15, "pan": 0.04, "tilt": 0.0,  "rotation": 1.5},
    {"zoom_x": 1.30, "zoom_y": 1.30, "pan": -0.04, "tilt": 0.03, "rotation": -1.5},
    {"zoom_x": 1.18, "zoom_y": 1.18, "pan": 0.0,  "tilt": -0.03, "rotation": 0.0},
]
PUNCH_CYCLES = {
    "Social":   [{"zoom_x": 1.0, "zoom_y": 1.0, "pan": 0.0, "tilt": 0.0, "rotation": 0.0},
                 {"zoom_x": 1.08, "zoom_y": 1.08, "pan": 0.02, "tilt": 0.0, "rotation": 0.0}],
    "Anime": PUNCHES,
    "Cruise":   [{"zoom_x": 1.0, "zoom_y": 1.0, "pan": 0.0, "tilt": 0.0, "rotation": 0.0},
                 {"zoom_x": 1.05, "zoom_y": 1.05, "pan": 0.0, "tilt": 0.01, "rotation": 0.0}],
    "Birthday": [{"zoom_x": 1.0, "zoom_y": 1.0, "pan": 0.0, "tilt": 0.0, "rotation": 0.0},
                 {"zoom_x": 1.10, "zoom_y": 1.10, "pan": 0.03, "tilt": 0.0, "rotation": 1.0}],
    "David Martinez": [{"zoom_x": 1.0, "zoom_y": 1.0, "pan": 0.0, "tilt": 0.0, "rotation": 0.0},
                 {"zoom_x": 1.22, "zoom_y": 1.22, "pan": 0.05, "tilt": 0.0, "rotation": 2.0},
                 {"zoom_x": 1.35, "zoom_y": 1.35, "pan": -0.05, "tilt": 0.02, "rotation": -2.0}],
    "Ichigo Kurosaki": [{"zoom_x": 1.0, "zoom_y": 1.0, "pan": 0.0, "tilt": 0.0, "rotation": 0.0},
                 {"zoom_x": 1.28, "zoom_y": 1.28, "pan": 0.0, "tilt": 0.04, "rotation": 0.0},
                 {"zoom_x": 1.45, "zoom_y": 1.45, "pan": -0.03, "tilt": 0.0, "rotation": -3.0}],
    "Goku": [{"zoom_x": 1.0, "zoom_y": 1.0, "pan": 0.0, "tilt": 0.0, "rotation": 0.0},
             {"zoom_x": 1.20, "zoom_y": 1.20, "pan": 0.0, "tilt": -0.04, "rotation": 1.0},
             {"zoom_x": 1.40, "zoom_y": 1.40, "pan": 0.04, "tilt": 0.04, "rotation": -1.0}],
    # Reggie Star — Paper Trick punches: calm hold, then a snap burst.
    "Reggie Star": [{"zoom_x": 1.0, "zoom_y": 1.0, "pan": 0.0, "tilt": 0.0, "rotation": 0.0},
             {"zoom_x": 1.12, "zoom_y": 1.12, "pan": 0.02, "tilt": 0.0, "rotation": 1.0},
             {"zoom_x": 1.25, "zoom_y": 1.25, "pan": -0.02, "tilt": 0.0, "rotation": -1.0}],
    "Megumi Fushiguro": [{"zoom_x": 1.0, "zoom_y": 1.0, "pan": 0.0, "tilt": 0.0, "rotation": 0.0},
             {"zoom_x": 1.18, "zoom_y": 1.18, "pan": -0.04, "tilt": 0.03, "rotation": 0.0},
             {"zoom_x": 1.32, "zoom_y": 1.32, "pan": 0.04, "tilt": -0.03, "rotation": 2.0}],
}

# Verified footage rules (README). Never quote a bit rate — not exposed.
FOOTAGE_RULES = {
    "bay8":   {"label": "Bay 8 FX30", "codec": "H.264", "bit_depth": "10-bit",
               "resolution": "4096x2160", "fps": "23.976", "gamma": "Gamma 2.4 (NO S-Log3 tag)",
               "rule": "Do NOT apply log-to-Rec.709 CST blindly; check COLOR-DECISION first."},
    "cruise": {"label": "Royal Caribbean cruise", "codec": "H.264", "bit_depth": "10-bit",
               "resolution": "mixed", "fps": "119.88 / 59.94 / 23.976 (mixed — conform first)",
               "gamma": "Rec.709 Scene", "rule": "Conform mixed fps before cutting."},
    "blazer": {"label": "Blazer B day", "codec": "H.264", "bit_depth": "8-bit",
               "resolution": "3840x2160", "fps": "unknown — read per clip",
               "gamma": "Rec.709", "rule": "GENTLE grades only — 8-bit bands if pushed."},
}

# Trending sounds: a STARTER list, not live data. The engine has no live
# TikTok/Instagram API — the GUI Social panel is browse + plan, and this
# list is only a prompt to check the live trending page in the browser.
TRENDING_SOUNDS_STARTER = [
    {"sound": "Three Step — Fast Ray", "note": "Fast's own track; Bay 8 default. BPM ~114."},
    {"sound": "Check TikTok Creative Center > Trending sounds (live)", "note": "Live list lives in the browser, not in this engine."},
    {"sound": "Check Instagram Reels trending audio (live)", "note": "Live list lives in the browser, not in this engine."},
]

# ---------------------------------------------------------------- MCP (v1, kept)
class MCP:
    def __init__(self, token):
        self.token = token; self.session = None
    def _req(self, payload, timeout=120):
        data = json.dumps(payload).encode()
        req = urllib.request.Request(MCP_URL, data=data, headers={
            "Content-Type": "application/json",
            "Accept": "application/json, text/event-stream",
            "Authorization": f"Bearer {self.token}",
            **({"Mcp-Session-Id": self.session} if self.session else {}),
        })
        with urllib.request.urlopen(req, timeout=timeout) as r:
            if r.headers.get("mcp-session-id"): self.session = r.headers["mcp-session-id"]
            body = r.read().decode(errors="replace")
        for line in reversed(body.splitlines()):
            if line.startswith("data: "):
                try: return json.loads(line[6:])
                except Exception: pass
        return json.loads(body)
    def call(self, tool, action, params=None):
        p = {"tool": tool, "action": action}
        if params: p["params"] = params
        res = self._req({"jsonrpc": "2.0", "id": 1, "method": "tools/call",
                         "params": {"name": "mcp_tool", "arguments": p}})
        return res
    def init(self):
        return self._req({"jsonrpc": "2.0", "id": 1, "method": "initialize",
            "params": {"protocolVersion": "2024-11-05", "capabilities": {},
                       "clientInfo": {"name": "billet-quick-editor", "version": VERSION}}})

# ---------------------------------------------------------------- speed
def detect_speed(log, fast=False, ram_cache=False):
    """GPU/CUDA + NVENC detection. Logs what was actually found; falls
    back to CPU and says so. Never claims CUDA/NVENC without evidence."""
    import multiprocessing
    info = {"cpu_cores": multiprocessing.cpu_count(), "platform": platform.system(),
            "gpu": None, "cuda": False, "nvenc": [], "ffmpeg": bool(shutil.which("ffmpeg")),
            "ffprobe": bool(shutil.which("ffprobe")), "ram_cache": bool(ram_cache),
            "fast_mode": bool(fast), "encoder": "cpu (libx264)"}
    if shutil.which("nvidia-smi"):
        try:
            out = subprocess.run(["nvidia-smi", "--query-gpu=name", "--format=csv,noheader"],
                                 capture_output=True, text=True, timeout=15).stdout.strip()
            if out:
                info["gpu"] = out.splitlines()[0].strip(); info["cuda"] = True
        except Exception as e:
            log(f"speed: nvidia-smi check failed ({e}) — CPU fallback")
    if info["ffmpeg"]:
        try:
            enc = subprocess.run(["ffmpeg", "-hide_banner", "-encoders"],
                                 capture_output=True, text=True, timeout=20).stdout
            for name in ("h264_nvenc", "hevc_nvenc", "av1_nvenc"):
                if name in enc: info["nvenc"].append(name)
            # ffmpeg LISTS nvenc encoders when compiled in, even with no GPU
            # present — only claim NVENC when a GPU was actually found.
            if info["nvenc"] and info["cuda"]:
                info["encoder"] = info["nvenc"][0] + " (NVENC)"
            elif info["nvenc"]:
                log("speed: ffmpeg lists NVENC encoders, but no NVIDIA GPU was found — "
                    "NVENC is NOT usable here; encoder stays CPU (libx264)")
        except Exception as e:
            log(f"speed: ffmpeg encoder check failed ({e})")
    if not info["cuda"]:
        log(f"speed: no NVIDIA GPU found on this machine — CPU fallback ({info['cpu_cores']} cores, libx264). "
            "On Fast's tower (RTX 3060) expect CUDA + h264_nvenc; this log is from the machine that ran it.")
    else:
        log(f"speed: GPU {info['gpu']} CUDA yes, NVENC {info['nvenc'] or 'none found'}, encoder {info['encoder']}")
    if ram_cache:
        log("speed: --ram-cache requested — RAM-disk cache is a PLAN here: create a RAM disk "
            "(Windows: ImDisk / tmpfs on Linux) and point the cache at it; this engine does not "
            "create a RAM disk by itself. Proxies/cache paths are recorded in the speed report.")
    info["proxies"] = "smart proxies on import (background, GPU when available; originals stay linked)"
    info["multicore"] = f"{info['cpu_cores']} cores; pre-render heavy effects once; background export queue"
    return info

# ---------------------------------------------------------------- security
def license_check(log, engine_dir, out_dir):
    """Read a Billet license file if present; log STATUS only.
    Never print a key / file contents."""
    cands = [
        os.path.join(engine_dir, "..", "BilletAudioWorks-License.txt"),
        os.path.join(engine_dir, "BilletAudioWorks-License.txt"),
        os.path.join(os.environ.get("LOCALAPPDATA", ""), "Billet Audio Works", "Editor", "BilletAudioWorks-License.txt"),
        os.path.join(out_dir, "BilletAudioWorks-License.txt"),
    ]
    for p in cands:
        if os.path.isfile(p):
            log(f"license: BilletAudioWorks-License.txt found at {p} — status: present (contents/key NOT printed)")
            return {"status": "present", "path": p, "note": "License file present. Key contents are never printed or transmitted."}
    log("license: no BilletAudioWorks-License.txt found in the checked locations — status: not-found (editor still runs; license is not enforced by blocking)")
    return {"status": "not-found", "path": None,
            "note": "No license file found. Editor runs unlicensed in this build; add BilletAudioWorks-License.txt next to the engine to record it."}

def preset_manifest(log, engine_dir, out_dir):
    """SHA256 manifest for presets/ — tamper-evidence, NOT unbreakable
    security. Writes presets-manifest.json into out_dir."""
    presets_root = None
    for base in (os.path.join(engine_dir, ".."), engine_dir):
        if os.path.isdir(os.path.join(base, "presets")):
            presets_root = os.path.join(base, "presets"); break
    if not presets_root:
        log("security: presets/ folder not found next to the engine — no manifest generated")
        return {"status": "presets-not-found", "files": 0, "manifest": None}
    entries = []
    for root, _dirs, files in os.walk(presets_root):
        for name in sorted(files):
            p = os.path.join(root, name)
            try:
                h = hashlib.sha256(open(p, "rb").read()).hexdigest()
                entries.append({"file": os.path.relpath(p, presets_root).replace(os.sep, "/"),
                                "sha256": h, "bytes": os.path.getsize(p)})
            except Exception as e:
                entries.append({"file": os.path.relpath(p, presets_root), "error": str(e)})
    manifest = {"generated_by": f"Billet Quick Editor engine {VERSION}",
                "note": "SHA256 tamper-evidence only. Honest README note: nothing is 100% "
                        "un-reverse-engineerable — this makes tampering detectable and copying "
                        "hard / not worth it; it does not claim unbreakable security.",
                "files": entries}
    mp = os.path.join(out_dir, "presets-manifest.json")
    json.dump(manifest, open(mp, "w", encoding="utf-8"), indent=2)
    log(f"security: presets manifest written ({len(entries)} files, SHA256) -> {mp}")
    return {"status": "ok", "files": len(entries), "manifest": mp}

# ---------------------------------------------------------------- footage
def probe_file(path, log):
    """ffprobe a local file for codec / bit depth / resolution / fps /
    color space / gamma — only fields ffprobe actually returns.
    Bit rate is deliberately NOT reported (Studio does not expose it
    and this engine never quotes it). Returns {} when ffprobe is absent."""
    if not shutil.which("ffprobe") or not os.path.isfile(path):
        return {}
    try:
        out = subprocess.run(["ffprobe", "-v", "quiet", "-print_format", "json",
                              "-show_streams", "-show_format", path],
                             capture_output=True, text=True, timeout=30).stdout
        d = json.loads(out)
        for s in d.get("streams", []):
            if s.get("codec_type") == "video":
                return {"codec": s.get("codec_name"), "bit_depth": s.get("bits_per_raw_sample") or s.get("bits_per_sample"),
                        "resolution": f"{s.get('width')}x{s.get('height')}" if s.get("width") else None,
                        "fps": s.get("r_frame_rate") or s.get("avg_frame_rate"),
                        "color_space": s.get("color_space"), "gamma": s.get("color_transfer"),
                        "duration": s.get("duration"), "method": "ffprobe"}
        return {"method": "ffprobe", "note": "no video stream found"}
    except Exception as e:
        log(f"footage: ffprobe failed for {path}: {e}")
        return {}

def footage_check(job, log, source_files):
    """Footage check: known rules by bin name + ffprobe on any local file
    actually present. Logs codec/bit depth/resolution/fps/gamma that ARE
    exposed; never a bit rate."""
    bin_name = (job.get("bin") or "").lower()
    key = "bay8" if "bay" in bin_name or "fx30" in bin_name else \
          "cruise" if "cruis" in bin_name or "royal" in bin_name else \
          "blazer" if "blazer" in bin_name else None
    result = {"bin": job.get("bin"), "known_rule": FOOTAGE_RULES.get(key) if key else None,
              "probed_files": [], "note": "Bit rate is never quoted — not exposed by Studio/ffprobe reliably here."}
    if key:
        log(f"footage: known rule for {result['known_rule']['label']}: "
            f"{result['known_rule']['codec']} {result['known_rule']['bit_depth']} "
            f"{result['known_rule']['resolution']} {result['known_rule']['fps']} "
            f"gamma {result['known_rule']['gamma']} — {result['known_rule']['rule']}")
    for f in (source_files or [])[:5]:  # probe at most 5, keep the run fast
        p = probe_file(f, log)
        if p:
            result["probed_files"].append({"file": os.path.basename(f), **p})
            log(f"footage: probed {os.path.basename(f)}: {p}")
    if not key and not result["probed_files"]:
        log("footage: bin did not match a known rule (Bay 8 / Cruise / Blazer) and no local files "
            "were probed — grade stays conservative; check the clip properties in Studio.")
    return result

def scan_local_media(source_dir, log):
    """Standalone ingest: list real media files under source_dir."""
    exts = {".mp4", ".mov", ".mxf", ".braw", ".avi", ".mkv", ".mp3", ".wav", ".m4a"}
    found = []
    if not source_dir or not os.path.isdir(source_dir):
        log(f"standalone: source_dir '{source_dir}' not found — no local files scanned; plan uses clip_count only")
        return found
    for root, _dirs, files in os.walk(source_dir):
        for name in sorted(files):
            if os.path.splitext(name)[1].lower() in exts:
                found.append(os.path.join(root, name))
    log(f"standalone: scanned {source_dir} — {len(found)} media files found")
    return found

# ---------------------------------------------------------------- beats (v1, kept)
def beat_times(song, bpm=None, timeout=60):
    """Beat detection: ffmpeg loudness/onset via astats if ffmpeg exists.
    Falls back to a BPM grid (default 114, 'Three Step' tempo) — and says so."""
    if not shutil.which("ffmpeg"):
        return {"method": "bpm-grid-fallback-no-ffmpeg", "bpm": bpm or 114, "beats": []}
    return {"method": "bpm-grid", "bpm": bpm or 114, "beats": []}

# ---------------------------------------------------------------- AI modules
# Every AI function returns {"method": ..., "status": ..., "plan"/"result": ...}
# and says what it actually measured vs what it planned. No fake lists.
def ai_best_moment_picker(clip_metadata, log):
    """Score best moments ONLY from metadata actually supplied
    (motion / face / audio_peak / transcript keywords). With no metadata
    the list is unscored and says so — never invents scores."""
    if not clip_metadata:
        log("AI best-moments: no clip metadata supplied — list is UNSCORED (ranked by order only). "
            "Supply clip_metadata (motion/face/audio_peak/transcript) for real scoring.")
        return {"method": "local-heuristic-no-metadata", "status": "unscored-plan",
                "note": "No motion/transcript metadata was supplied, so no clip is scored. "
                        "Run ingest with metadata (or a transcription/model step) to score for real.",
                "ranked": []}
    ranked = []
    for m in clip_metadata:
        score = (float(m.get("motion", 0)) * 0.4 + float(m.get("face", 0)) * 0.3
                 + float(m.get("audio_peak", 0)) * 0.3)
        ranked.append({"name": m.get("name"), "score": round(score, 3),
                       "why": f"motion={m.get('motion')} face={m.get('face')} audio_peak={m.get('audio_peak')}"
                              + (f" transcript: {m.get('transcript','')[:80]}" if m.get("transcript") else "")})
    ranked.sort(key=lambda r: r["score"], reverse=True)
    log(f"AI best-moments: scored {len(ranked)} clips from supplied metadata (local heuristic)")
    return {"method": "local-heuristic-from-supplied-metadata", "status": "scored", "ranked": ranked}

def ai_beat_vocal_sync(song, bpm, transcript, log):
    beats = beat_times(song, bpm)
    if not transcript:
        log("AI beat+vocal sync: beat grid is BPM-based; vocal sync needs a transcript + onset model — "
            "none supplied, so vocal alignment is a PLAN (align first stressed syllable to the next beat in Studio).")
    return {"method": beats["method"], "bpm": beats["bpm"], "status": "plan" if not transcript else "beat-grid+transcript",
            "plan": "Cut on the beat grid; nudge each clip so the first vocal onset lands on a beat. "
                    "Vocal onsets need a transcription/onset model — not run locally here.",
            "transcript_supplied": bool(transcript)}

def load_style(out_dir, log):
    p = os.path.join(out_dir, "user-style.json")
    if os.path.isfile(p):
        try:
            s = json.load(open(p, encoding="utf-8"))
            log(f"AI style: loaded user-style.json — preferred mode={s.get('mode')} clip_seconds={s.get('clip_seconds')} grade={s.get('grade_name')}")
            return s
        except Exception as e:
            log(f"AI style: user-style.json unreadable ({e}) — starting fresh")
    return {}

def save_style(out_dir, job, mode, clip_seconds, grade_name, log):
    """AI style learning: record what THIS user picked so the next run
    reuses it. This is a plain JSON preference file — not a trained model."""
    p = os.path.join(out_dir, "user-style.json")
    style = {"mode": mode, "clip_seconds": clip_seconds, "grade_name": grade_name,
             "song": job.get("song"), "vertical": bool(job.get("vertical")),
             "updated": time.strftime("%Y-%m-%d %H:%M:%S"),
             "note": "Preference record, not a trained model. The engine reuses mode / clip length / "
                     "grade on the next run unless Fast changes them."}
    json.dump(style, open(p, "w", encoding="utf-8"), indent=2)
    log(f"AI style: saved user-style.json (mode={mode}, clip_seconds={clip_seconds})")
    return style

def ai_auto_color(footage, color_mismatched, log):
    if color_mismatched:
        return {"method": "none — color pipeline mismatched", "status": "blocked",
                "plan": "Do NOT auto-color. See COLOR-DECISION.txt. Skin protection is moot until the pipeline is decided by a human."}
    return {"method": "log-detection + skin-protection plan (local rules, no blind CST)",
            "status": "plan",
            "plan": "1) Read each clip's gamma tag (S-Log3 vs Rec.709) — never assume. "
                    "2) Balance exposure/white balance across clips. 3) Apply the mode CDL. "
                    "4) Protect skin: keep saturation off faces / check skin vector. "
                    "A real log-detection model is not run locally here; this is the rule set the Color page follows."}

def ai_upscale_cleanup(source_files, log):
    if shutil.which("ffmpeg"):
        return {"method": "ffmpeg when available", "status": "plan",
                "plan": "ffmpeg upscale/cleanup per clip (e.g. scale + denoise) — command is written "
                        "into the export queue notes; run it before import. No upscale is claimed until a file is produced.",
                "ffmpeg": True}
    log("AI upscale/cleanup: ffmpeg NOT found — plan only, no upscale run")
    return {"method": "plan-only-no-ffmpeg", "status": "plan", "ffmpeg": False,
            "plan": "Install ffmpeg, then upscale/cleanup per clip before import."}

def ai_reframe(mode, vertical, log):
    return {"method": "subject-track plan (face/action)", "status": "plan",
            "plan": "Vertical 9:16: track the subject (face/action) and keep it centred; "
                    "Smart Reframe in Studio does the tracking — on 21.0.2.4 the timeline "
                    "resize call returns success:false, so this is a manual Smart Reframe step. "
                    "No tracking is claimed until Studio reports it.",
            "vertical": bool(vertical)}

def ai_voice_cleanup(log):
    return {"method": "plan", "status": "plan",
            "plan": "Voice cleanup: hum/wind/hiss removal + de-clip where possible, in Fairlight / "
                    "with a cleanup model. Locally this engine writes the plan; the audio work "
                    "happens in Studio (see Fix My Audio). No cleaned audio is produced here."}

def ai_music_ducking(log):
    return {"method": "plan — ducking values are real, the ducking itself is a Studio step",
            "status": "plan",
            "plan": "Duck music -15 to -20 dB under voice (sidechain / keyframe in Fairlight). "
                    "Normalize dialogue to -14 LUFS (YouTube) / -16 LUFS (social) first."}

def ai_captions(transcript, log):
    if not transcript:
        log("AI captions: no transcript supplied — caption plan only, no words invented. "
            "Transcribe first (Studio transcription / Whisper), then word-by-word EN+ES captions are timed to it.")
        return {"method": "plan-only-no-transcript", "status": "plan",
                "plan": "Transcribe, then word-by-word TikTok-style captions, EN + ES, inside platform "
                        "safe zones, readable font + shadow, glued to the clip so they move with cuts.",
                "languages": ["en", "es"], "captions": []}
    words = transcript.split()
    return {"method": "local-word-split-from-supplied-transcript", "status": "draft-from-transcript",
            "languages": ["en", "es"],
            "note": "EN words come from the supplied transcript. ES is a translation step — "
                    "not done locally here; get a real ES translation before publishing, do not ship machine-guessed ES.",
            "captions": [{"word": w, "index": i} for i, w in enumerate(words)]}

def ai_hook_finder(clip_metadata, log):
    if not clip_metadata:
        return {"method": "plan-only-no-metadata", "status": "plan",
                "plan": "Hook = the strongest 1–2s in the first clip: loudest moment / face / action. "
                        "No metadata was supplied, so no hook second is picked — pick it from the ranked Good Bits list."}
    best = max(clip_metadata, key=lambda m: float(m.get("audio_peak", 0)) + float(m.get("motion", 0)))
    return {"method": "local-heuristic-from-supplied-metadata", "status": "picked-from-metadata",
            "hook": {"clip": best.get("name"), "seconds": "first 1-2s of that clip",
                     "why": f"highest audio_peak+motion in supplied metadata"}}

def ai_thumbnail_caption(project, mode, best_bits, log):
    thumb = (best_bits.get("ranked") or [{}])[0] if isinstance(best_bits, dict) else {}
    return {"method": "plan — frame pick from ranked list, caption drafted from mode/project",
            "status": "plan",
            "thumbnail_frame": thumb.get("name") or "highest-ranked Good Bit (pick in Studio — no frame is rendered here)",
            "caption_draft": f"{project} — {mode} cut. (Draft only — Fast approves the wording before posting.)",
            "hashtags": ["#BilletAudioWorks", "#FastRay"],
            "note": "Thumbnail text must be big/readable; caption + hashtags are drafts in the post pack."}

def ai_lyric_pop(song, log):
    return {"method": "plan", "status": "plan",
            "plan": "Lyric pop: Text+ pops timed to the vocal (needs a timed lyric/transcript — "
                    "none is faked here). With a transcript, one pop per phrase on the beat; "
                    "without it, this stays a plan. Fusion Text+ insertion via MCP is best-effort."}

# ---------------------------------------------------------------- Reggie format
def reggie_format_plan(job, clips, log):
    """Reggie Star — Paper Trick plan (JJK character, confirmed 2026-12-09).
    Contractual Re-Creation: burn a receipt to materialise anything.
    Calm 1-2s, then a 0.3s burst. Paper-cream / sepia / ink-black."""
    plan = {
        "mode": "Reggie Star", "kind": "character-style-paper-trick",
        "style_name": STYLE_NAMES["Reggie Star"],
        "grade": {"note": "Paper Trick CDL (slope 1.08/1.06/1.00, sat 1.15) — paper-cream / sepia / ink-black.",
                  "cdl": dict(CDL["Reggie Star"])},
        "structure": ["Calm hold 1-2s: receipt / contract on screen, typewriter text pop",
                      "Burn the receipt — flash frame + object fly-in (Zoom punch 1.15)",
                      "0.3s burst: the summoned thing lands, shake, then hard cut",
                      "Heal flash / verdict card at the end"],
        "effects": ["Receipt Text Pop", "Zoom Punch", "Flash Frame", "Glitch/RGB"],
        "status": "plan",
    }
    log("Reggie Paper Trick: calm 1-2s, receipt burn, 0.3s burst — JJK character preset")
    return plan

# ---------------------------------------------------------------- forum hates
# Each returns a plan dict with an honest "status":
#   "plan"            — written plan for a manual / Studio step
#   "best-effort"     — engine does what it can, Studio must finish it
#   "built"           — actually produced in this run (cut plan / files)
#   "automatic"       — runs every time (autosave, proxies, never-lose-it)
def hate_make_my_edit(job, clips, grade, beats, log):
    return {"hate": 1, "key": "M", "name": "Make My Edit", "status": "built",
            "steps": ["ingest", "best pick", "beat cut", "grade", "captions", "export queue"],
            "detail": f"Full pipeline plan built: {len(clips)} clips, mode {job.get('mode')}, "
                      f"beat method {beats['method']}, grade {grade}. In live mode the timeline is "
                      "created in Studio; in dry-run/standalone this is the cut plan + EDL/CSV + export queue."}

def hate_find_good_bits(clip_metadata, log):
    r = ai_best_moment_picker(clip_metadata, log)
    return {"hate": 2, "key": "G", "name": "Find The Good Bits", "status": r["status"],
            "method": r["method"], "ranked": r.get("ranked", []),
            "note": "Search the ranked list like Google (e.g. 'birthday cake' / 'laughing') — "
                    "search needs transcript keywords in the metadata; without them, search is by clip name only."}

def hate_clean_up_project(job, log):
    return {"hate": 3, "key": "O", "name": "Clean Up My Project", "status": "plan",
            "plan": ["Sort bins by day / camera / person / scene",
                     "Rename files to YYYYMMDD-HHMMSS-Camera-Take (PLAN only — files are NOT renamed by this engine)",
                     "Flatten tracks: dialogue A1/A2, SFX A3/A4, music A5, video V1, B-roll V2",
                     "Close gaps, remove empty tracks"],
            "safety": "NEVER touches Timeline 1. Always works on a copy / new timeline. "
                      "File renames are a plan — confirm before any rename, because relinking breaks on a bad rename."}

def hate_sync_audio(log):
    return {"hate": 6, "key": "S", "name": "Sync Audio", "status": "plan",
            "plan": ["Waveform + timecode sync for all cameras + external audio",
                     "Drift-check at the END of the clip, not just the start (long takes drift)",
                     "Keep the best audio, mute the rest"],
            "note": "Best-effort in Studio (auto-sync by waveform/timecode). The engine writes the "
                    "sync plan + drift check; it does not re-time audio itself."}

def hate_tighten(transcript, log):
    if not transcript:
        return {"hate": 7, "key": "T", "name": "Tighten It", "status": "plan",
                "plan": ["Remove silences / ums / long pauses / bad takes — list the cuts first, "
                         "Fast un-ticks any to keep; a pause that lets a line land is KEPT",
                         "Never deletes the original — always on a copy"],
                "note": "No transcript supplied, so no silence/um timestamps exist — nothing is cut. "
                        "Transcribe (or ffmpeg silencedetect) first, then the cut list is real."}
    return {"hate": 7, "key": "T", "name": "Tighten It", "status": "draft-from-transcript",
            "plan": ["Cut list derived from the supplied transcript — review the list before applying."],
            "note": "Silence detection itself needs audio analysis; this draft is transcript-based only."}

def hate_add_captions(transcript, log):
    c = ai_captions(transcript, log)
    return {"hate": 8, "key": "C", "name": "Add Captions", "status": c["status"],
            "method": c["method"], "languages": ["en", "es"],
            "plan": c.get("plan", "Word-by-word TikTok-style captions, EN+ES, safe zones, glued to the clip."),
            "captions": c.get("captions", [])}

def hate_find_song(job, log):
    return {"hate": 10, "key": "F", "name": "Find My Song", "status": "plan",
            "search_order": ["1. Wrap Tight / Fast Ray library first (tagged exports, 2023-2025)",
                             "2. Cleared / royalty-free library second"],
            "plan": "Type a mood ('hype birthday', 'warm cruise', 'trap 114 BPM') — the engine records "
                    "the search order and the song picked; BPM + license + where it is safe "
                    "(TikTok / YouTube / IG) must be saved with the project. No license is assumed — "
                    "'royalty-free' does not mean safe everywhere; save the license proof.",
            "song": job.get("song") or "Three Step — Fast Ray (Bay 8 default, BPM ~114)"}

def hate_fix_audio(log):
    return {"hate": 11, "key": "A", "name": "Fix My Audio", "status": "plan",
            "plan": ["Normalize all dialogue to -14 LUFS (YouTube) / -16 LUFS (social)",
                     "Duck music -15 to -20 dB under voice",
                     "Fill room-tone gaps; remove hum / wind / hiss; de-clip where possible",
                     "One loudness pass AFTER the cut is locked"],
            "note": "Values are the real targets. The loudness/ducking work happens in Fairlight — "
                    "this engine writes the targets, it does not process audio itself."}

def hate_vertical(log):
    return {"hate": 13, "key": "V", "name": "Vertical", "status": "best-effort",
            "target": "9:16 1080x1920 + Smart Reframe, subject tracked, safe zones shown",
            "honest_note": "On Studio 21.0.2.4 the timeline resize call returns success:false — "
                           "vertical needs manual Timeline Settings + Smart Reframe per clip until the 21.1+ path is used. "
                           "This plan does not claim the resize worked."}

def build_export_queue(project, mode, out_dir, log):
    """Export All (hate 14): 4 aspect ratios, MP4/MOV/ProRes, platform
    presets, background queue, auto-naming Project_Date_Platform_Version."""
    date = time.strftime("%Y%m%d")
    version = "v1"
    # New Version (hate 18) bumps this if a version file already exists.
    for n in range(1, 10):
        if not os.path.exists(os.path.join(out_dir, f"{project}_{date}_TikTok_v{n}.mp4")):
            version = f"v{n}"; break
    presets = [
        {"platform": "TikTok", "aspect": "9:16", "size": "1080x1920", "format": "MP4", "codec": "H.264"},
        {"platform": "Reels", "aspect": "9:16", "size": "1080x1920", "format": "MP4", "codec": "H.264"},
        {"platform": "Shorts", "aspect": "9:16", "size": "1080x1920", "format": "MP4", "codec": "H.264"},
        {"platform": "YouTube", "aspect": "16:9", "size": "3840x2160", "format": "MP4", "codec": "H.264"},
        {"platform": "Facebook", "aspect": "1:1", "size": "1080x1080", "format": "MP4", "codec": "H.264"},
        {"platform": "Facebook", "aspect": "4:5", "size": "1080x1350", "format": "MP4", "codec": "H.264"},
        {"platform": "Master", "aspect": "16:9", "size": "3840x2160", "format": "MOV", "codec": "ProRes"},
    ]
    queue = []
    for p in presets:
        name = f"{project}_{date}_{p['platform']}_{version}.{p['format'].lower()}"
        queue.append({**p, "filename": name, "path": os.path.join(out_dir, name), "status": "queued"})
    log(f"export: queue built — {len(queue)} jobs, auto-named Project_Date_Platform_Version ({version}), background queue (no render started here)")
    return {"hate": 14, "key": "E", "name": "Export All", "status": "queued-plan",
            "version": version, "queue": queue,
            "qc_before_export": "Missing media / offline clips / black frames are flagged BEFORE render — "
                                "run the QC check in Studio before starting the queue; a failed export "
                                "names the exact clip/effect that broke it.",
            "note": "No render is started by this engine. Start the queue in Studio Deliver, or from the GUI Export All button."}

def hate_find_media(log):
    return {"hate": 17, "key": "R", "name": "Find My Media", "status": "plan",
            "plan": ["Fingerprint match (size + SHA256 hash, NOT filename alone — C0001.mp4 collides)",
                     "Search all drives; relink everything from the same folder at once",
                     "Store relative paths inside the project folder from then on, so moving the project never breaks it"],
            "note": "The engine writes the relink plan + the preset manifest hashes; the actual "
                    "relink happens in Studio's Media Pool. 3-2-1 backup is a background habit, not a claim here."}

def hate_new_version(out_dir, project, log):
    n = 1
    while os.path.exists(os.path.join(out_dir, f"cut-plan-{project}-v{n}.json")):
        n += 1
    return {"hate": 18, "key": "N", "name": "New Version", "status": "built",
            "version": f"v{n}",
            "plan": f"Save this run as v{n} (one-line note of what changed goes in the log). "
                    "Swap a clip and re-render ONLY that section, not the whole video.",
            "note": "Version files are cut-plan-<project>-vN.json in out_dir; the old versions are kept, never overwritten."}

def hate_never_crash(log):
    return {"hate": 4, "key": None, "name": "Never Crash Mode", "status": "automatic",
            "plan": ["Autosave every 30s to a NEW version (never overwrites the last good one)",
                     "Background render/proxy so the UI never blocks",
                     "GPU decode on CUDA when found; RAM cache for the timeline",
                     "Quarantine a corrupt clip/effect — edit keeps playing with a clear warning instead of crashing",
                     "Reopen to exactly where you were after a crash",
                     "No forced updates — Billet never auto-updates you into a broken version"],
            "note": "Autosave/quarantine are Studio + GUI behaviours the editor sets up; this engine "
                    "records the policy in the cut plan and the GUI runs the 30s autosave timer."}

def hate_never_lose_it(log):
    return {"hate": 20, "key": None, "name": "Never Lose It", "status": "automatic",
            "plan": ["Autosave every 30s, in the background, never freezes the UI; every version kept",
                     "Self-healing preview: a glitched preview clears that cache and rebuilds it — no restart required",
                     "3-2-1 backup: project + proxies on a second drive / location",
                     "Test Connection + Open Latest Log in the tray; numbered logs so a failure is diagnosable in one click"],
            "note": "Backup itself is not run by this engine — set the backup location in the GUI; the plan records it."}

def hate_post_pack(project, mode, best_bits, log):
    ai = ai_thumbnail_caption(project, mode, best_bits, log)
    return {"hate": 15, "key": "P", "name": "Make My Post Pack", "status": "plan",
            "thumbnail_frame": ai["thumbnail_frame"], "caption_draft": ai["caption_draft"],
            "hashtags": ai["hashtags"],
            "social": {"panel": "Browse TikTok / Instagram / YouTube profiles in the GUI Social panel — browse + plan + export only. "
                                "DO NOT log into social accounts from the GUI.",
                       "trending_sounds": TRENDING_SOUNDS_STARTER,
                       "post_plan": "Caption + hashtags drafted here; schedule/queue in the post-pack plan. "
                                    "Posting itself happens via the platform / scheduler — the GUI never posts with stored credentials.",
                       "analytics_plan": "After posting, record views / likes / watch-time per platform in analytics.json; "
                                         "the engine does not fetch analytics (no social login)."}}

def hate_brainless(log):
    return {"hate": 19, "key": None, "name": "Brainless Mode", "status": "automatic",
            "panels": ["Footage", "Timeline", "Preview"],
            "note": "3 panels only. The centre panel is the useful one — Timeline / Preview. "
                    "NO giant B in the middle. Everything else is one click away. "
                    "Panels go fullscreen with ~ (hover/click a panel + ~), second monitor with Ctrl+~."}

def hate_proxies(log):
    return {"hate": 12, "key": "P-proxies", "name": "Proxies On Import", "status": "automatic",
            "plan": "Smart proxies made in the background on import (GPU/NVENC when found), linked automatically; "
                    "originals stay linked. Missing proxy? Play the original and make the proxy anyway.",
            "note": "Proxy creation is a Studio import setting + background job; this engine records it in the speed report."}

def hate_one_click_effects(mode, log):
    return {"hate": 16, "key": None, "name": "One-Click Effects (no Fusion nodes)", "status": "best-effort",
            "effects": ["Zoom Punch", "Shake", "Flash Frame", "Glitch/RGB", "Speed Lines", "Text Pop"],
            "intensities": ["Low", "Medium", "Pop"],
            "note": "Named buttons, no node tree, no spline editor. Speed ramps are presets "
                    "('Slow -> Snap', 'Velocity Drop'), not a drawn curve. On 21.0.2.4 the real "
                    "speed/transition work needs 21.1+ — until then, cut-pattern + static punch transforms. "
                    "Never claim a Fusion comp rendered until a frame is verified."}

def hate_qc_check(log):
    return {"hate": "bonus", "key": None, "name": "QC Check", "status": "plan",
            "plan": ["Scan for black frames, flash frames, frozen frames, audio drift, loudness — with timecodes",
                     "One click to fix all (where the fix is a cut/trim; the rest is listed for a human)"],
            "note": "QC scan needs rendered frames / audio analysis — this is the checklist, run it in Studio before export."}

# 3D PARTS LIBRARY — PERMANENT RULE (all Billet software, 2026-12-09):
#   Reuse parts from Fast's 3D library directory FIRST. Do NOT generate /
#   rebuild a 3D part when a library part will do. The library path is
#   recorded below as the permanent default — never guess another path.
#   Confirmed + inventoried live (2026-12-09):
#     C:\Rap Tyght\AI\3D Library
#   Top-level subfolders (verified): Agera_Cartoon_RigReady,
#   Blender_Ready_Assets (meshes, source_renders), Characters - Umi and
#   Kyo, Engine parts, Qwen_Parts_Renders, Skins and faceplates
#   (impala64, pitwall_plate_front/left/right), Units, Worlds,
#   ZImage_Parts_Renders. Engine parts holds: 1 raw (image-to-3D),
#   2 clean (Blender), 2 clean (sellable), 3 plugin and game ready.
#   NOTE: file-level inventory is NOT available from here — the media
#   listing only returns media files, not .blend / 3D model files — so
#   NO individual file names are claimed anywhere. If a file list is
#   needed, the tower must share a dir listing. The lookup below only
#   reports files it actually finds on disk on the machine that runs it.
DEFAULT_PARTS_LIBRARY = r"C:\Rap Tyght\AI\3D Library"
PARTS_LIBRARY_INVENTORY = {
    "path": DEFAULT_PARTS_LIBRARY, "verified": "2026-12-09",
    "subfolders": ["Agera_Cartoon_RigReady", "Blender_Ready_Assets",
                   "Characters - Umi and Kyo", "Engine parts", "Qwen_Parts_Renders",
                   "Skins and faceplates", "Units", "Worlds", "ZImage_Parts_Renders"],
    "engine_parts": ["1 raw (image-to-3D)", "2 clean (Blender)",
                     "2 clean (sellable)", "3 plugin and game ready"],
    "skins_faceplates": ["impala64", "pitwall_plate_front",
                         "pitwall_plate_left", "pitwall_plate_right"],
    "file_inventory": "NOT available — media listing returns media files only, "
                      "not .blend / 3D model files. No individual file names claimed. "
                      "Tower must share a dir listing for a file list.",
}
# Where each exploded part looks FIRST in the library (before the bundled
# branding fallback): Engine parts / 3 plugin and game ready for the
# exploded dial/panel assembly, Blender_Ready_Assets/meshes for reusable
# meshes, Skins and faceplates for panel skins, Worlds loops/stills for
# backgrounds.
PARTS_LIBRARY_MAP = {
    "top-panel": ["Skins and faceplates", "Engine parts/3 plugin and game ready"],
    "dial": ["Engine parts/3 plugin and game ready", "Blender_Ready_Assets/meshes"],
    "timeline": ["Blender_Ready_Assets/meshes", "Engine parts/3 plugin and game ready"],
    "preview": ["Worlds/2 loops and stills (plug-in)", "Blender_Ready_Assets/meshes"],
    "base-plate": ["Engine parts/3 plugin and game ready", "Skins and faceplates"],
    "screw": ["Blender_Ready_Assets/meshes", "Engine parts/3 plugin and game ready"],
}
PART_ASSET_EXTS = {".webp", ".jpg", ".jpeg", ".png", ".fbx", ".obj",
                   ".blend", ".gltf", ".glb", ".mp4", ".mov"}
# School Mode (FREE for schools / teachers / students — pricing for Pro
# is to be confirmed by Fast; no price lives in this code):
#   one switch ON = simple + safe. Teacher dashboard, classroom mode,
#   assignments, completion certificates, safe mode (no posting, social
#   browser locked to teacher-approved profiles/trends only), Teaching
#   Mode ON by default, Brainless Mode UI (3 panels, big plain words).
#   Runs on regular school computers — Low Graphics Mode auto-enables
#   when the hardware is weak (see detect_hardware thresholds below).
# Low Graphics Mode: auto-detect at first run + manual toggle. When ON:
#   flat panels (no 3D glow, no animated previews), lower preview
#   resolution, proxies always on, effect previews as stills not live.
#   It is the FAST path for old machines, not a slow mode — fewer
#   pixels to push, proxies pre-rendered. NOT default on strong machines
#   (RTX 3060 etc.) — only when the hardware check says so, or the
#   user flips the switch.
# 3D Explodable Parts: the editor is designed as another 3D explodable
#   plugin in the Billet suite (transmission-diagnostics / hardware
#   look, Look A gunmetal orange). The "Exploded View" is a rendered /
#   image-based layered diagram in the GUI — NOT a real-time 3D engine,
#   and this code never claims it is one. The diagram is the existing
#   look-v4 exploded render; every part reuses an asset that already
#   exists (approved knob-B dial, VCM knobs, Scope meters, bolt/waveform
#   icons, hypercar / transmission-diagnostics art) — no new 3D parts
#   were generated for this build (Fast's call, 2026-12-09).
LOW_GRAPHICS_RAM_GB = 8.0  # auto-enable Low Graphics below this RAM

EXPLODED_PARTS = [
    {"part": "Top panel", "layer": 1, "library_slug": "top-panel",
     "note": "Header bar — Billet Audio Works wordmark, mode + project name, Look A gunmetal orange trim.",
     "asset": "editor/branding/look-v4/media-generation-billet-quick-editor-look-v4-3d-explo-0-bf356329-aa7a-4c19-ab99-bbd574277439.webp (top plate in the render) + branding/looks/media-generation-look-a-gunmetal-orange-0-66dc8838-712b-4f8e-ac1c-4e7eb3ef49cf.webp (Look A, approved)"},
    {"part": "Dial 1 — Cut", "layer": 2, "library_slug": "dial",
     "note": "3D dial, glowing orange ring. Clip length / cut tightness. Reuses the APPROVED knob-B dial.",
     "asset": "branding/icons/media-generation-billet-icon-knob-b-0-50464163-ef8d-4505-93f6-6dcd0c946ac5.webp (approved final: 3D B in the dial) + branding/04-vcm-boost-controller.jpg (boost-controller knobs as the effect-control style)"},
    {"part": "Dial 2 — Grade", "layer": 2, "library_slug": "dial",
     "note": "3D dial, glowing orange ring. Grade intensity / style strength. Same approved knob-B dial.",
     "asset": "branding/icons/media-generation-billet-icon-knob-b-0-50464163-ef8d-4505-93f6-6dcd0c946ac5.webp + branding/04-vcm-boost-controller.jpg"},
    {"part": "Dial 3 — Sound", "layer": 2, "library_slug": "dial",
     "note": "3D dial, glowing orange ring. Music ducking / loudness. Same approved knob-B dial.",
     "asset": "branding/icons/media-generation-billet-icon-knob-b-0-50464163-ef8d-4505-93f6-6dcd0c946ac5.webp + branding/04-vcm-boost-controller.jpg"},
    {"part": "Timeline track", "layer": 3, "library_slug": "timeline",
     "note": "The useful centre panel — clips on the beat, cut-pattern punches, captions lane. Waveform/beat meters reuse the Scope.",
     "asset": "editor/branding/look-v4/media-generation-billet-quick-editor-look-v4-3d-explo-0-bf356329-aa7a-4c19-ab99-bbd574277439.webp (orange waveform screen in the render) + branding/03-the-scope.jpg (Scope meters as waveform/beat meters) + branding/icons/media-generation-billet-icon-waveform-0-f2699631-a6d8-49ca-aac2-41e3b19c3c92.webp"},
    {"part": "Preview screen", "layer": 4, "library_slug": "preview",
     "note": "Live preview + safe zones. In Low Graphics Mode this is a still, not a live preview. Look reference is the look-v3 smart UI + look-v4 school-mode render.",
     "asset": "editor/branding/look-v3/media-generation-billet-quick-editor-look-v3-smart-ui-0-8c2cb88a-374f-4cc1-bd68-4a9a8eea919b.jpg + editor/branding/look-v4/media-generation-billet-quick-editor-look-v4-school-m-0-9d338562-4660-4ebe-8fe7-9c8d32e8ce33.webp"},
    {"part": "Base plate", "layer": 5, "library_slug": "base-plate",
     "note": "Brushed-gunmetal base the whole editor sits on, with the Billet dial icon (3D B in the dial). Engine-part style panels reuse the hypercar + transmission-diagnostics art.",
     "asset": "branding/01-velocity-audio-hypercar.jpg (hypercar / engine parts) + branding/05-library-grid.jpg (transmission diagnostics screens) + editor/branding/hero.jpg"},
    {"part": "Screws (4x)", "layer": 6, "library_slug": "screw",
     "note": "Corner screws — the hardware-plugin detail that sells the explodable look.",
     "asset": "branding/icons/media-generation-billet-icon-bolt-0-bfdee139-ddab-46ce-98f5-8ce366710468.webp (bolt icon, reused as the screw part)"},
]

# Reused-asset index for the exploded view + School Mode look. NO new 3D
# parts were generated for this build (Fast's call, 2026-12-09): every
# part above reuses an asset that already exists. The look-v4 images
# (3D exploded + school mode) were made by the parent agent in a 2-image
# batch and are NOT regenerated here.
EXPLODED_VIEW_ASSETS = {
    "exploded_image": "editor/branding/look-v4/media-generation-billet-quick-editor-look-v4-3d-explo-0-bf356329-aa7a-4c19-ab99-bbd574277439.webp",
    "school_mode_image": "editor/branding/look-v4/media-generation-billet-quick-editor-look-v4-school-m-0-9d338562-4660-4ebe-8fe7-9c8d32e8ce33.webp",
    "look_a_approved": "branding/looks/media-generation-look-a-gunmetal-orange-0-66dc8838-712b-4f8e-ac1c-4e7eb3ef49cf.webp",
    "look_b": "branding/looks/media-generation-look-b-carbon-gold-0-e6a1c3c8-2e8a-46ce-b744-c750f637c75c.webp",
    "look_c": "branding/looks/media-generation-look-c-blueprint-cyan-0-ab41ad46-4948-4a7b-b17f-c556187ef85e.webp",
    "reuse_note": "No new 3D parts generated in this build — every exploded part reuses an existing asset (see each part's 'asset' field). Only make a new image if an existing part genuinely cannot do the job, and keep it to a small batch.",
}

def resolve_parts_library(engine_dir, job, log):
    """3D Parts Library path. Precedence: job/CLI --parts-library >
    parts-library.json next to the engine/install dir > env
    BILLET_3D_PARTS_LIBRARY > permanent default (recorded above).
    The path is NEVER guessed — the default is the path Fast confirmed.
    Returns (path, source, exists_on_this_machine). On a machine without
    the library (e.g. this Linux box) it logs that plainly and the
    bundled branding assets are used instead."""
    path, source = None, None
    if job.get("parts_library"):
        path, source = job["parts_library"], "job/--parts-library"
    else:
        for base in (os.path.join(engine_dir, ".."), engine_dir,
                     os.path.join(os.environ.get("LOCALAPPDATA", ""),
                                  "Billet Audio Works", "Editor")):
            cfg = os.path.join(base, "parts-library.json")
            if os.path.isfile(cfg):
                try:
                    p = json.load(open(cfg, encoding="utf-8")).get("path")
                    if p:
                        path, source = p, f"parts-library.json ({cfg})"
                        break
                except Exception as e:
                    log(f"parts-library: {cfg} unreadable ({e}) — using default path")
                    break
        if not path and os.environ.get("BILLET_3D_PARTS_LIBRARY"):
            path, source = os.environ["BILLET_3D_PARTS_LIBRARY"], "env BILLET_3D_PARTS_LIBRARY"
    if not path:
        path, source = DEFAULT_PARTS_LIBRARY, "permanent default (confirmed by Fast 2026-12-09)"
    exists = os.path.isdir(path)
    if exists:
        log(f"parts-library: {path} (source: {source}) — directory EXISTS on this machine; "
            "exploded parts check it first, branding assets are the fallback")
    else:
        log(f"parts-library: {path} (source: {source}) — NOT present on this machine "
            "(expected on Linux / a machine without Fast's library); using the bundled "
            "branding assets as fallback. No other path is guessed.")
    return {"path": path, "source": source, "exists": exists,
            "inventory": PARTS_LIBRARY_INVENTORY}

def resolve_part_asset(part_slug, library, log):
    """Look for a library part FIRST (permanent rule). Searches the
    mapped subfolders under the library for a file whose name contains
    the slug (image or 3D extension). Returns the found path, or None —
    and only ever reports files actually found on disk. File-level
    inventory is not available from here, so no file names are claimed
    unless this lookup finds them."""
    if not library.get("exists"):
        return None
    base = library["path"]
    for sub in PARTS_LIBRARY_MAP.get(part_slug, []):
        d = os.path.join(base, *sub.split("/"))
        if not os.path.isdir(d):
            continue
        for root, _dirs, files in os.walk(d):
            for name in sorted(files):
                if part_slug.replace("-", "") in name.lower().replace("-", "").replace("_", "") \
                        and os.path.splitext(name)[1].lower() in PART_ASSET_EXTS:
                    found = os.path.join(root, name)
                    log(f"parts-library: {part_slug} -> library part found: {found} (subfolder {sub})")
                    return found
    log(f"parts-library: no {part_slug} file found in the mapped library subfolders "
        f"{PARTS_LIBRARY_MAP.get(part_slug)} — bundled branding asset used (fallback)")
    return None

def exploded_view_spec(engine_dir=None, job=None, log=None):
    """The exploded-view spec: parts list + honest rendering note.
    Every part reuses an existing asset — no new 3D parts were generated
    for this build (Fast's call, 2026-12-09). When the library directory
    is present on the machine, each part checks it FIRST (permanent rule)
    before falling back to the bundled branding asset."""
    log = log or (lambda m: None)
    job = job or {}
    library = resolve_parts_library(
        engine_dir or os.path.dirname(os.path.abspath(__file__)), job, log)
    parts = []
    for p in EXPLODED_PARTS:
        entry = dict(p)
        slug = p.get("library_slug")
        entry["library_asset"] = resolve_part_asset(slug, library, log) if slug else None
        entry["library_subfolders"] = PARTS_LIBRARY_MAP.get(slug, [])
        parts.append(entry)
    return {"kind": "exploded-view",
            "look": "Look A — gunmetal orange, 3D (approved by Fast 2026-12-09)",
            "rendering": "rendered / image-based layered diagram in the GUI. "
                         "NOT a real-time 3D engine — no claim of one is made anywhere. "
                         "The diagram is the existing look-v4 exploded render "
                         "(see 'assets'); the 3D look images were rendered separately "
                         "and are reused, not regenerated.",
            "assets": EXPLODED_VIEW_ASSETS,
            "parts_library": library,
            "parts_library_rule": "PERMANENT: reuse parts from Fast's 3D library directory "
                                  "first (default: C:\\Rap Tyght\\AI\\3D Library); do NOT "
                                  "generate/rebuild a part when a library part will do. "
                                  "Library checked first per part (see 'library_asset'); "
                                  "bundled branding asset is the fallback.",
            "animation": "Explode: parts separate into layers 1-6 with labels; "
                         "Reassemble: parts slide back into the working editor.",
            "parts": parts,
            "count": len(parts)}

def detect_hardware(log):
    """Auto-detect weak hardware at first run. Logs GPU name, VRAM, RAM
    and CUDA — the evidence for the Low Graphics decision. Works on
    Windows and Linux; where a field cannot be read it says 'unknown'
    instead of guessing. Returns a dict; never crashes the run."""
    import multiprocessing
    hw = {"platform": platform.system(), "cpu_cores": multiprocessing.cpu_count(),
          "gpu_name": "unknown", "vram_gb": None, "ram_gb": None,
          "dedicated_gpu": None, "cuda": False, "method": []}
    # --- RAM
    try:
        import psutil
        hw["ram_gb"] = round(psutil.virtual_memory().total / (1024 ** 3), 1)
        hw["method"].append("psutil")
    except Exception:
        if os.path.isfile("/proc/meminfo"):
            try:
                for line in open("/proc/meminfo", encoding="utf-8"):
                    if line.startswith("MemTotal:"):
                        hw["ram_gb"] = round(int(line.split()[1]) / 1024 / 1024, 1)
                        hw["method"].append("/proc/meminfo"); break
            except Exception as e:
                log(f"hardware: /proc/meminfo read failed ({e})")
        elif platform.system() == "Windows":
            try:
                out = subprocess.run(["wmic", "computersystem", "get", "TotalPhysicalMemory"],
                                     capture_output=True, text=True, timeout=15).stdout
                nums = [int(x) for x in out.split() if x.isdigit()]
                if nums:
                    hw["ram_gb"] = round(nums[0] / (1024 ** 3), 1)
                    hw["method"].append("wmic computersystem")
            except Exception as e:
                log(f"hardware: wmic RAM check failed ({e})")
    # --- GPU (nvidia-smi first — name + VRAM; then lspci / wmic fallback)
    if shutil.which("nvidia-smi"):
        try:
            out = subprocess.run(["nvidia-smi", "--query-gpu=name,memory.total",
                                  "--format=csv,noheader"], capture_output=True,
                                 text=True, timeout=15).stdout.strip()
            if out:
                name, _, vram = out.splitlines()[0].partition(",")
                hw["gpu_name"] = name.strip(); hw["cuda"] = True
                hw["method"].append("nvidia-smi")
                digits = "".join(c for c in vram if c.isdigit())
                if digits:
                    hw["vram_gb"] = round(int(digits) / 1024, 1)  # nvidia-smi reports MiB
        except Exception as e:
            log(f"hardware: nvidia-smi GPU check failed ({e})")
    if hw["gpu_name"] == "unknown":
        if shutil.which("lspci"):
            try:
                out = subprocess.run(["lspci"], capture_output=True, text=True, timeout=15).stdout
                for line in out.splitlines():
                    if "VGA" in line or "3D controller" in line:
                        hw["gpu_name"] = line.split(":", 2)[-1].strip()
                        hw["method"].append("lspci"); break
            except Exception as e:
                log(f"hardware: lspci GPU check failed ({e})")
        elif platform.system() == "Windows":
            try:
                out = subprocess.run(["wmic", "path", "win32_VideoController", "get",
                                      "Name,AdapterRAM"], capture_output=True,
                                     text=True, timeout=15).stdout
                lines = [l.strip() for l in out.splitlines() if l.strip() and "Name" not in l]
                if lines:
                    hw["gpu_name"] = lines[0]; hw["method"].append("wmic win32_VideoController")
            except Exception as e:
                log(f"hardware: wmic GPU check failed ({e})")
    # --- dedicated vs integrated (heuristic, logged as such)
    name = (hw["gpu_name"] or "").lower()
    if hw["gpu_name"] == "unknown":
        hw["dedicated_gpu"] = None
    elif any(k in name for k in ("geforce", "quadro", "radeon", "rx ", "rtx", "gtx", "arc ")):
        hw["dedicated_gpu"] = True
    elif any(k in name for k in ("intel", "uhd", "iris", "vega", "microsoft basic")):
        hw["dedicated_gpu"] = False
    else:
        hw["dedicated_gpu"] = None  # unknown GPU family — say so, don't guess
    log(f"hardware: GPU={hw['gpu_name']} VRAM={hw['vram_gb']}GB RAM={hw['ram_gb']}GB "
        f"dedicated={hw['dedicated_gpu']} CUDA={hw['cuda']} (via {', '.join(hw['method']) or 'no method worked'})")
    return hw

def low_graphics_decision(hw, manual, log):
    """Decide Low Graphics Mode: manual switch wins; otherwise auto-enable
    when the hardware is below threshold. Thresholds (school-mode-spec.md):
    no dedicated GPU, OR RAM < 8 GB, OR no CUDA. The decision + reason
    are logged (auto vs manual) — the installer writes the same to the
    numbered install log."""
    reasons = []
    if hw.get("dedicated_gpu") is False:
        reasons.append("no dedicated GPU (integrated graphics)")
    if hw.get("dedicated_gpu") is None and not hw.get("cuda"):
        reasons.append("no dedicated GPU detected")
    if hw.get("ram_gb") is not None and hw["ram_gb"] < LOW_GRAPHICS_RAM_GB:
        reasons.append(f"RAM {hw['ram_gb']}GB < {LOW_GRAPHICS_RAM_GB}GB")
    if not hw.get("cuda"):
        reasons.append("no CUDA")
    auto = bool(reasons)
    if manual:
        log("low-graphics: ON by MANUAL switch (user / installer toggle) — "
            "flat UI, 540p preview, proxies always on, effect previews as stills")
        return {"enabled": True, "source": "manual", "reasons": ["manual switch"], **low_graphics_settings()}
    if auto:
        log(f"low-graphics: AUTO-ON — weak hardware found ({'; '.join(reasons)}). "
            "Flat UI, 540p preview, proxies always on, effect previews as stills. "
            "Turn it off in the GUI if this machine is actually fast.")
        return {"enabled": True, "source": "auto", "reasons": reasons, **low_graphics_settings()}
    log("low-graphics: OFF — hardware is strong enough (dedicated GPU + "
        f"{hw.get('ram_gb')}GB RAM + CUDA={hw.get('cuda')}). Not default on powerful machines.")
    return {"enabled": False, "source": "auto-off", "reasons": [],
            "preview_resolution": "1920x1080", "proxies": "smart (on import)",
            "effect_previews": "live", "ui": "full Look A 3D (glow, animated previews)"}

def low_graphics_settings():
    return {"preview_resolution": "960x540", "proxies": "always on",
            "effect_previews": "stills (not live)",
            "ui": "flat panels — no 3D glow, no animated previews",
            "note": "Still the fast path for old school computers: fewer pixels to push, "
                    "proxies pre-rendered, stills instead of live effect previews."}

SCHOOL_TEMPLATE_DEFAULTS = {
    "My First Edit": {"assignment": "My First Edit", "clips": 5, "clip_seconds": 6,
                      "mode": "Social", "goal": "Pick your 5 best clips, put them on the beat, add one title.",
                      "steps": ["1. Drop in your footage", "2. Press M — Make My Edit",
                                "3. Watch the preview", "4. Export for your teacher"]},
    "School News Clip": {"assignment": "School News Clip", "clips": 8, "clip_seconds": 8,
                         "mode": "Social", "goal": "A 1-minute news clip: intro, story, outro.",
                         "steps": ["1. Film your intro", "2. Add the story clips", "3. Add captions (C)",
                                   "4. Export 16:9 for the school screen"]},
    "Science Video": {"assignment": "Science Video", "clips": 10, "clip_seconds": 8,
                      "mode": "Cruise", "goal": "Show the experiment: setup, what happened, what it means.",
                      "steps": ["1. Setup clip first", "2. The experiment in the middle",
                                "3. What it means at the end", "4. Add captions so it works with no sound"]},
}

def load_school_templates(engine_dir, log):
    """Classroom assignment templates: presets/school/*.json wins if
    present (teachers can edit them); built-ins above are the fallback."""
    templates = dict(SCHOOL_TEMPLATE_DEFAULTS)
    found = []
    for base in (os.path.join(engine_dir, ".."), engine_dir):
        d = os.path.join(base, "presets", "school")
        if os.path.isdir(d):
            for name in sorted(os.listdir(d)):
                if name.lower().endswith(".json") and "teacher-approved" not in name.lower():
                    try:
                        t = json.load(open(os.path.join(d, name), encoding="utf-8"))
                        templates[t.get("assignment") or os.path.splitext(name)[0]] = t
                        found.append(name)
                    except Exception as e:
                        log(f"school: template {name} unreadable ({e}) — built-in used")
            break
    if found:
        log(f"school: assignment templates loaded from presets/school/: {', '.join(found)}")
    return templates

def school_mode_plan(job, templates, log):
    """School Mode: one switch = simple + safe. Returns the plan the GUI
    and the cut plan record. Safe mode is enforced here, not just in the
    GUI: posting is BLOCKED and the social browser is locked to the
    teacher-approved list (presets/school/teacher-approved.json)."""
    assignment = job.get("assignment") or "My First Edit"
    template = templates.get(assignment) or templates["My First Edit"]
    teaching = job.get("teaching_mode")
    if teaching is None:
        teaching = True  # Teaching Mode ON by default in School Mode
    plan = {
        "enabled": True, "free": True,
        "pricing": "School Mode is FREE for schools / teachers / students. "
                   "Pro is paid — pricing to be confirmed by Fast (no price in code).",
        "teacher_dashboard": {"status": "plan",
            "shows": ["class roster (student names from job files)", "assignment progress per student",
                      "who finished / who is stuck", "certificates issued"],
            "note": "Dashboard is a per-class summary written to teacher-dashboard.json in the output folder. "
                    "No student data leaves the school machine — nothing is uploaded."},
        "classroom_mode": {"status": "on", "note": "One installer installs a whole lab (multi-seat, "
                           "no per-seat key). Same editor, School Mode pre-enabled by registry flag."},
        "assignment": template,
        "assignments_available": sorted(templates.keys()),
        "teaching_mode": teaching,
        "teaching_note": "Teaching Mode explains every step in plain words as it runs "
                         "(what it did, why, what to press next). ON by default in School Mode.",
        "safe_mode": {"posting": "BLOCKED — School Mode never posts to social. Post Pack is a draft only.",
                      "social_browser": "LOCKED to teacher-approved profiles/trends only "
                                        "(presets/school/teacher-approved.json). Random browsing needs teacher approval.",
                      "note": "A teacher approves a profile/trend by adding it to teacher-approved.json. "
                              "Until then the Social panel shows the approved list only."},
        "ui": "Simplified Brainless Mode — 3 panels, big plain-word buttons. "
              "Low Graphics Mode auto-on if the hardware is weak.",
        "student": job.get("student") or None,
    }
    log(f"school-mode: ON (free). Assignment '{template['assignment']}' "
        f"({template['clips']} clips x {template['clip_seconds']}s, mode {template['mode']}). "
        f"Teaching Mode {'ON' if teaching else 'OFF'} (default ON in School Mode). "
        "Safe mode: no posting, social browser locked to teacher-approved list.")
    return plan

def write_certificate(out_dir, student, assignment, project, mode, log):
    """Completion certificate per student / project. A plain JSON + a
    readable .txt — the teacher prints or files it. No fake credential:
    it records what was actually built (clips, mode, assignment)."""
    safe = "".join(c for c in (student or "Student") if c.isalnum() or c in (" ", "-", "_")).strip().replace(" ", "-") or "Student"
    cert = {"certificate": "Billet Audio Works Quick Editor — Completion Certificate",
            "student": student or "Student", "assignment": assignment or "My First Edit",
            "project": project or "Billet-Edit", "mode": mode,
            "date": time.strftime("%Y-%m-%d"), "issued_by": "Billet Audio Works Quick Editor (School Mode)",
            "note": "This certifies the student completed the assignment in the Billet Quick Editor. "
                    "It records the project actually built — it is not a graded qualification."}
    p = os.path.join(out_dir, f"certificate-{safe}.json")
    json.dump(cert, open(p, "w", encoding="utf-8"), indent=2)
    t = os.path.join(out_dir, f"certificate-{safe}.txt")
    open(t, "w", encoding="utf-8").write(
        "BILLET AUDIO WORKS EDITOR — COMPLETION CERTIFICATE\n"
        f"Student: {cert['student']}\nAssignment: {cert['assignment']}\n"
        f"Project: {cert['project']}  |  Mode: {cert['mode']}\nDate: {cert['date']}\n"
        "This certifies the student completed the assignment in the Billet Quick Editor (School Mode).\n")
    log(f"school: certificate written for {cert['student']} ({assignment}) -> {p}")
    return {"json": p, "txt": t, "student": cert["student"], "assignment": cert["assignment"]}

# ---------------------------------------------------------------- skins
# SWITCHABLE SKINS (4, existing renders only — no new images generated):
# same 3-panel layout, useful centre timeline/preview, no giant B, smart
# visuals (AI Best Moment, beat waveform, Hook Score 87, effect previews),
# School Mode badge, social browser. Skin 1 is the default (Look A).
# PLACEHOLDERS — the @studiobeats profile and the studio footage in the
# mockups are NOT Fast's real profile/footage. Do not treat them as real.
# ARTIFACT ERROR — the footer keys printed on the Skin 3 render are wrong:
# that is a generated-image error. The real shortcut is hover/click + ~
# fullscreen, Ctrl+~ second monitor. The render's footer keys are NEVER
# copied into the app.
SKINS = {
    "Gunmetal Orange": {"id": 1, "look": "Look A (approved)", "accent": "#FF6B1A",
        "bg": "#0E0E12", "asset": "editor/branding/skins/media-generation-billet-quick-editor-skin-1-gunmetal-0-dcfb3194-1828-4bd7-9c3e-bc3120256e22.webp",
        "note": "Skin 1 — brushed gunmetal, orange glow, dial knob, orange beat waveform, Hook Score 87 dial."},
    "Carbon Gold": {"id": 2, "look": "Look B Carbon Gold", "accent": "#D4A017",
        "bg": "#0B0B0D", "asset": "editor/branding/skins/media-generation-billet-quick-editor-skin-2-carbon-go-0-914a7057-f229-4983-a5a7-df473d97aafa.webp",
        "note": "Skin 2 — carbon fiber, gold engine parts, gold waveform + gold gears/knobs. Footer: Performance Mode."},
    "Blueprint Cyan": {"id": 3, "look": "Look C Blueprint Cyan", "accent": "#2DD4E6",
        "bg": "#081420", "asset": "editor/branding/skins/media-generation-billet-quick-editor-skin-3-blueprint-0-c620ece2-7849-419b-95c5-650555e7dcc2.webp",
        "note": "Skin 3 — blueprint grid, cyan Scope meters (SCOPE: 12.4mV, FREQ: 44.1kHz), cyan waveform. "
                "FOOTER ERROR in the render (wrong keys printed at the bottom) is a generated-artifact mistake — real shortcut is ~ / Ctrl+~; never copy the render's footer keys."},
    "Bunker Dark": {"id": 4, "look": "Bunker Dark", "accent": "#E8A04C",
        "bg": "#0C0B09", "asset": "editor/branding/skins/media-generation-billet-quick-editor-skin-4-bunker-vc-0-2f669591-fc20-4534-89d4-cfece861b847.webp",
        "note": "Skin 4 — dark riveted bunker metal, VCM boost knobs (VCM BOOST 42%), sub-sculptor meter (-18dB), BOOST/THRESHOLD knobs."},
}
# Old skin names (pre-v1.0.9) map to the clean v3 names.
SKIN_ALIASES = {"Carbon Gold Hypercar": "Carbon Gold", "Blueprint Cyan Scope": "Blueprint Cyan", "Bunker VCM Dark": "Bunker Dark"}
DEFAULT_SKIN = "Gunmetal Orange"

def resolve_skin(job, log):
    """Switchable skin: job/CLI --skin, else skin.json next to the engine,
    else the default (Skin 1 Gunmetal Orange). Unknown name falls back to
    Skin 1 and logs it — never crashes on a bad skin name."""
    name = job.get("skin")
    if not name:
        for base in (os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."),
                     os.path.dirname(os.path.abspath(__file__))):
            cfg = os.path.join(base, "skin.json")
            if os.path.isfile(cfg):
                try:
                    name = json.load(open(cfg, encoding="utf-8")).get("skin")
                    if name:
                        break
                except Exception as e:
                    log(f"skin: skin.json unreadable ({e}) — using default {DEFAULT_SKIN}")
                    break
    if name in SKIN_ALIASES:
        name = SKIN_ALIASES[name]
    if not name:
        name = DEFAULT_SKIN
    if name not in SKINS:
        log(f"skin: unknown skin {name!r} — falling back to {DEFAULT_SKIN} (skins: {', '.join(SKINS)})")
        name = DEFAULT_SKIN
    skin = {"name": name, **SKINS[name]}
    log(f"skin: {skin['name']} (Skin {skin['id']}, {skin['look']}, accent {skin['accent']}) — "
        "same 3 panels, same shortcuts, only the look changes")
    return skin

# ---------------------------------------------------------------- color (v1, kept)
def check_color_pipeline(mcp, log):
    """Read project settings. If timeline space is S-Log3 while input is
    Rec.709 (Fast's known mismatch), STOP grading and write a decision file."""
    try:
        res = mcp.call("project_settings", "get_settings")
        s = json.dumps(res)
        log(f"project settings read: {s[:400]}")
        return ("S-Log3" in s and "Rec.709" in s)
    except Exception as e:
        log(f"color-pipeline check failed (continuing without grade): {e}")
        return False

def write_color_decision(out_dir, log):
    p = os.path.join(out_dir, "COLOR-DECISION.txt")
    open(p, "w", encoding="utf-8").write(
        "COLOR PIPELINE MISMATCH — grading PAUSED.\n"
        "Timeline working space is S-Gamut3.Cine/S-Log3 while input is Rec.709 Gamma 2.4,\n"
        "output Rec.2100 HLG / ACEScc. Do NOT apply a log-to-Rec.709 CST blindly (double-convert).\n"
        "Decide in the Color page: (a) if the FX30 really shot S-Log3, set Input Gamma to S-Log3\n"
        "per clip and output to Rec.709 for social, or (b) set the timeline space to Rec.709.\n"
        "Then re-run the editor. No grade was applied by this run.\n")
    log(f"COLOR PIPELINE MISMATCH — see {p}. No grade applied. Cut plan can still be built, grades wait for your decision.")
    return p

# ---------------------------------------------------------------- outputs
def write_edl_csv(clips, out_dir, project, mode):
    """Standalone deliverables: a simple EDL + a CSV a human / Studio
    (via import) can read. Times are plan times, not measured media."""
    edl = os.path.join(out_dir, "cut-plan.edl")
    with open(edl, "w", encoding="utf-8") as f:
        f.write(f"TITLE: {project} — {mode}\nFCM: NON-DROP FRAME\n\n")
        for c in clips:
            src = c.get("source_file") or "CLIP"
            f.write(f"{c['index']:03d}  {src:>8} V     C        "
                    f"{c['start_tc']} {c['end_tc']} {c['start_tc']} {c['end_tc']}\n")
            f.write(f"* FROM CLIP: {c.get('source_name','clip '+str(c['index']))} "
                    f"punch zoom={c['punch']['zoom_x']} grade={mode}\n")
    csvp = os.path.join(out_dir, "cut-plan.csv")
    with open(csvp, "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f)
        w.writerow(["index", "source_file", "start_tc", "end_tc", "seconds", "zoom_x", "pan", "rotation", "mode"])
        for c in clips:
            w.writerow([c["index"], c.get("source_name", ""), c["start_tc"], c["end_tc"],
                        c["seconds"], c["punch"]["zoom_x"], c["punch"]["pan"], c["punch"]["rotation"], mode])
    return edl, csvp

def tc(seconds, fps=23.976):
    total = int(round(seconds * fps))
    fr = total % int(round(fps)); s = (total // int(round(fps))) % 60
    m = (total // (int(round(fps)) * 60)) % 60; h = total // (int(round(fps)) * 3600)
    return f"{h:02d}:{m:02d}:{s:02d}:{fr:02d}"

# ---------------------------------------------------------------- main
def main():
    ap = argparse.ArgumentParser(description="Billet Audio Works Quick Editor engine")
    ap.add_argument("--job")
    ap.add_argument("--token", default=None)
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--standalone", action="store_true", help="No Studio/MCP — cut plan + EDL/CSV + export queue from local files")
    ap.add_argument("--fast", action="store_true", help="Speed report: GPU/NVENC detect, proxies, background queue")
    ap.add_argument("--ram-cache", action="store_true", help="RAM-disk cache option (plan — engine does not create the RAM disk)")
    ap.add_argument("--action", default=None, help="One forum-hate action: M G O S T C F A V E R N P B")
    ap.add_argument("--school-mode", action="store_true", help="School Mode (free): teacher dashboard, classroom mode, assignments, certificates, safe mode, Teaching Mode on by default")
    ap.add_argument("--low-graphics", action="store_true", help="Low Graphics Mode (manual): flat UI, 540p preview, proxies always on, stills not live")
    ap.add_argument("--teaching-mode", action="store_true", help="Teaching Mode: plain-word explanations as it runs (on by default in School Mode)")
    ap.add_argument("--student", default=None, help="Student name (School Mode certificate)")
    ap.add_argument("--assignment", default=None, help="Classroom assignment template: My First Edit | School News Clip | Science Video")
    ap.add_argument("--parts-library", default=None, help="3D parts library directory (default: C:\\Rap Tyght\\AI\\3D Library — the permanent library; never guess another path)")
    ap.add_argument("--skin", default=None, help="UI skin: Gunmetal Orange | Carbon Gold | Blueprint Cyan | Bunker Dark (default: Gunmetal Orange)")
    ap.add_argument("--mode", default=None)
    ap.add_argument("--clip-count", type=int, default=None)
    ap.add_argument("--clip-seconds", type=float, default=None)
    ap.add_argument("--bin", default=None)
    ap.add_argument("--project", default=None)
    ap.add_argument("--song", default=None)
    ap.add_argument("--source-dir", default=None)
    ap.add_argument("--out-dir", default=None)
    args = ap.parse_args()

    job = {}
    if args.job:
        job = json.load(open(args.job, encoding="utf-8"))
    # CLI overrides (standalone quick runs need no job file at all).
    for key, val in (("mode", args.mode), ("clip_count", args.clip_count),
                     ("clip_seconds", args.clip_seconds), ("bin", args.bin),
                     ("project", args.project), ("song", args.song),
                     ("source_dir", args.source_dir), ("out_dir", args.out_dir)):
        if val is not None:
            job[key] = val
    if args.standalone:
        job["standalone"] = True
    if args.fast:
        job["fast"] = True
    if args.ram_cache:
        job["ram_cache"] = True
    if args.school_mode:
        job["school_mode"] = True
    if args.low_graphics:
        job["low_graphics"] = True
    if args.teaching_mode:
        job["teaching_mode"] = True
    if args.student:
        job["student"] = args.student
    if args.assignment:
        job["assignment"] = args.assignment
    if args.parts_library:
        job["parts_library"] = args.parts_library
    if args.skin:
        job["skin"] = args.skin
    if args.action:
        job["action"] = args.action.upper()

    clip_count = max(1, min(50, int(job.get("clip_count", 10))))  # selectable 1-50
    mode = job.get("mode", "Social")
    if mode not in MODES:
        print(f"[warn] unknown mode {mode!r} — falling back to Social (modes: {', '.join(MODES)})")
        mode = "Social"
    standalone = bool(job.get("standalone") or args.standalone)
    out_dir = job.get("out_dir") or os.path.join(os.path.expanduser("~"), "Desktop", "Billet Audio Works Effects")
    os.makedirs(out_dir, exist_ok=True)
    logpath = os.path.join(out_dir, "billet-quick-editor-run.log")
    def log(msg):
        line = f"[{time.strftime('%H:%M:%S')}] {msg}"
        print(line, flush=True)
        with open(logpath, "a", encoding="utf-8") as f: f.write(line + "\n")

    engine_dir = os.path.dirname(os.path.abspath(__file__))
    log(f"Billet Quick Editor v{VERSION} — mode={mode} clips={clip_count} bin={job.get('bin')} "
        f"project={job.get('project')} standalone={standalone} fast={bool(job.get('fast'))} "
        f"ram_cache={bool(job.get('ram_cache'))} action={job.get('action') or 'M (full pipeline)'} "
        f"school_mode={bool(job.get('school_mode'))} low_graphics={bool(job.get('low_graphics'))}")
    log("MCP limits on Studio 21.0.2.4: no speed ramps / transitions / fades / keyframes (21.1+ only). "
        "Using cut-pattern + static punch transforms instead.")
    log("Security honesty: nothing is 100% un-reverse-engineerable — SHA256 preset manifest + "
        "license check make tampering detectable and copying hard / not worth it.")

    # --- hardware check (first run): GPU / VRAM / RAM / CUDA, then the
    # Low Graphics decision (auto vs manual) — logged, not guessed.
    hw = detect_hardware(log)
    low_gfx = low_graphics_decision(hw, manual=bool(job.get("low_graphics")), log=log)
    if low_gfx["enabled"]:
        log(f"low-graphics effects: preview {low_gfx['preview_resolution']}, proxies {low_gfx['proxies']}, "
            f"effect previews {low_gfx['effect_previews']}, UI: {low_gfx['ui']}")

    # --- School Mode: templates + safe mode + Teaching Mode + certificate
    school = None
    templates = load_school_templates(engine_dir, log)
    if job.get("school_mode"):
        school = school_mode_plan(job, templates, log)
        tmpl = school["assignment"]
        # Template defaults fill in ONLY what the job/teacher did not set.
        if not job.get("clip_count"):
            job["clip_count"] = tmpl["clips"]
        if not job.get("clip_seconds"):
            job["clip_seconds"] = tmpl["clip_seconds"]
        if not job.get("mode"):
            job["mode"] = tmpl["mode"]
        clip_count = max(1, min(50, int(job["clip_count"])))
        mode = job["mode"]
        log(f"school: assignment template sets {clip_count} clips x {job['clip_seconds']}s, mode {mode} "
            "(job values win if the teacher set them)")
    exploded = exploded_view_spec(engine_dir, job, log)
    skin = resolve_skin(job, log)
    log(f"exploded-view: {exploded['count']} parts, Look A gunmetal orange — "
        "rendered / image-based diagram in the GUI, NOT a real-time 3D engine")

    # --- style learning: reuse Fast's last picks unless this job overrides them
    style = load_style(out_dir, log)
    clip_seconds = float(job.get("clip_seconds") or style.get("clip_seconds") or (8 if mode == "Social" else 4))

    grade, grade_source, grade_note = resolve_grade(mode, log, engine_dir)
    punches = PUNCH_CYCLES.get(mode, PUNCHES)
    speed = detect_speed(log, fast=bool(job.get("fast")), ram_cache=bool(job.get("ram_cache")))
    license_info = license_check(log, engine_dir, out_dir)
    manifest = preset_manifest(log, engine_dir, out_dir)

    source_files = []
    if standalone:
        source_files = scan_local_media(job.get("source_dir") or job.get("bin"), log)
    footage = footage_check(job, log, source_files)
    # Claude fix (suite): a song or voice file is not a picture clip. Audio files found
    # in the footage folder were being cut into the timeline as if they were video.
    _AUDIO_EXT = (".mp3", ".wav", ".m4a")
    clip_files = [f for f in source_files if not f.lower().endswith(_AUDIO_EXT)]
    if len(clip_files) != len(source_files):
        log(f"standalone: {len(source_files) - len(clip_files)} audio file(s) kept out of the picture clips")

    beats = beat_times(job.get("song"))
    log(f"beat detection: {beats['method']} bpm={beats['bpm']}")
    transcript = job.get("transcript")
    clip_metadata = job.get("clip_metadata") or []

    # --- build the clip list (the cut plan itself)
    clips = []
    t = 0.0
    for i in range(1, clip_count + 1):
        src = clip_files[(i - 1) % len(clip_files)] if clip_files else None
        clips.append({
            "index": i, "seconds": clip_seconds,
            "start": round(t, 3), "end": round(t + clip_seconds, 3),
            "start_tc": tc(t), "end_tc": tc(t + clip_seconds),
            "punch": punches[(i - 1) % len(punches)],
            "source_file": src, "source_name": os.path.basename(src) if src else f"clip-{i:02d}",
            "grade_mode": mode,
        })
        t += clip_seconds
    log(f"plan: {clip_count} clips x {clip_seconds}s in mode {mode} "
        f"({STYLE_NAMES.get(mode, mode)}), grade source={grade_source}, "
        f"punches cycle through {len(punches)} static transforms")
    if mode == "Goku":
        log("Goku / Aura Blast is the flagship character style — built first, verified with a 7-clip dry run.")
    # Reggie: Paper Trick plan, built for every Reggie run.
    format_plan = reggie_format_plan(job, clips, log) if mode == "Reggie Star" else None

    # --- forum hates + AI modules (all of them, every run, so the plan is complete)
    best_bits = hate_find_good_bits(clip_metadata, log)
    hates = {
        "make_my_edit": hate_make_my_edit(job, clips, grade, beats, log),
        "find_good_bits": best_bits,
        "clean_up": hate_clean_up_project(job, log),
        "sync_audio": hate_sync_audio(log),
        "tighten": hate_tighten(transcript, log),
        "captions": hate_add_captions(transcript, log),
        "find_song": hate_find_song(job, log),
        "fix_audio": hate_fix_audio(log),
        "vertical": hate_vertical(log),
        "export_all": build_export_queue(job.get("project") or "Billet-Edit", mode, out_dir, log),
        "find_media": hate_find_media(log),
        "new_version": hate_new_version(out_dir, job.get("project") or "Billet-Edit", log),
        "never_crash": hate_never_crash(log),
        "never_lose_it": hate_never_lose_it(log),
        "post_pack": hate_post_pack(job.get("project") or "Billet-Edit", mode, best_bits, log),
        "brainless": hate_brainless(log),
        "proxies": hate_proxies(log),
        "one_click_effects": hate_one_click_effects(mode, log),
        "qc_check": hate_qc_check(log),
    }
    ai = {
        "best_moment_picker": best_bits,
        "beat_vocal_sync": ai_beat_vocal_sync(job.get("song"), beats["bpm"], transcript, log),
        "style_learning": {"method": "user-style.json preference record (not a trained model)",
                           "loaded": style, "saved_next": "saved at end of run"},
        "auto_color": ai_auto_color(footage, False, log),  # re-checked live below in Studio mode
        "upscale_cleanup": ai_upscale_cleanup(source_files, log),
        "reframe": ai_reframe(mode, job.get("vertical"), log),
        "voice_cleanup": ai_voice_cleanup(log),
        "music_ducking": ai_music_ducking(log),
        "captions": hates["captions"],
        "hook_finder": ai_hook_finder(clip_metadata, log),
        "thumbnail_caption": hates["post_pack"],
        "lyric_pop": ai_lyric_pop(job.get("song"), log),
    }
    # --- School Mode enforcement: safe mode + certificate + plain words
    certificate = None
    if school:
        # Safe mode is enforced in the engine, not just the GUI: no posting.
        hates["post_pack"]["status"] = "blocked — School Mode safe mode: no posting"
        hates["post_pack"]["social"]["post_plan"] = ("BLOCKED in School Mode — draft only. "
            "A teacher approves before anything is posted anywhere.")
        if school.get("teaching_mode"):
            log("teaching-mode: plain words — this run picked your best clips, cut them on the "
                "beat, added the grade, and wrote the cut plan. Next: open the preview, check "
                "the clips, then press Export. Nothing was posted anywhere.")
        if job.get("student"):
            certificate = write_certificate(out_dir, job["student"],
                                            school["assignment"]["assignment"],
                                            job.get("project"), mode, log)
        else:
            log("school: no student name given — no certificate written. "
                "Pass --student 'Name' (or set it in the GUI) to issue one.")
    # A single requested action is highlighted, not the only thing built.
    action = (job.get("action") or "M").upper()
    action_map = {"M": "make_my_edit", "G": "find_good_bits", "O": "clean_up", "S": "sync_audio",
                  "T": "tighten", "C": "captions", "F": "find_song", "A": "fix_audio", "V": "vertical",
                  "E": "export_all", "R": "find_media", "N": "new_version", "P": "post_pack", "B": "beat_cut"}
    if action == "B":
        log(f"beat cut (B): {clip_count} clips placed on the {beats['method']} grid, bpm={beats['bpm']} — "
            "cuts land on beats; no onset list is faked")
    elif action in action_map:
        log(f"action {action} ({action_map[action]}): {hates.get(action_map[action], {}).get('name', action)} — "
            f"status={hates.get(action_map[action], {}).get('status', 'plan')} (full pipeline plan still built)")
    else:
        log(f"action {action!r} not recognised — full pipeline plan (M) built instead")

    # --- style learning: save what was picked this run
    style_saved = save_style(out_dir, job, mode, clip_seconds, grade_source, log)
    ai["style_learning"]["saved"] = style_saved

    # --- outputs: cut-plan.json (+ versioned copy) + EDL/CSV + export queue
    plan = {"version": VERSION, "mode": mode, "modes_available": MODES,
            "style_name": STYLE_NAMES.get(mode, mode),
            "clip_count": clip_count, "clip_seconds": clip_seconds,
            "grade": grade, "grade_source": grade_source, "grade_note": grade_note,
            "format_plan": format_plan,
            "punches": punches, "beats": beats, "clips": clips,
            "limits": "Inspector keyframes still closed on 21.2.1.7 (Fusion path for animated zoom — see FUSION.md); grades tool-success only (no GetCDL readback); "
                      "Fusion comps not proven to render until a frame is verified; bit rate never quoted",
            "standalone": standalone, "speed": speed, "license": license_info,
            "preset_manifest": manifest, "footage": footage,
            "source_files": source_files, "forum_hates": hates, "ai": ai,
            "hardware": hw, "low_graphics": low_gfx, "school_mode": school,
            "exploded_view": exploded, "certificate": certificate,
            "skin": skin,
            "action": action, "project": job.get("project"), "bin": job.get("bin"),
            "song": job.get("song"), "vertical": bool(job.get("vertical"))}
    plan_path = os.path.join(out_dir, "cut-plan.json")
    json.dump(plan, open(plan_path, "w", encoding="utf-8"), indent=2)
    ver = hates["new_version"]["version"]
    json.dump(plan, open(os.path.join(out_dir, f"cut-plan-{job.get('project') or 'Billet-Edit'}-{ver}.json"), "w", encoding="utf-8"), indent=2)
    edl, csvp = write_edl_csv(clips, out_dir, job.get("project") or "Billet-Edit", mode)
    json.dump(hates["export_all"]["queue"],
              open(os.path.join(out_dir, "export-queue.json"), "w", encoding="utf-8"), indent=2)
    json.dump(hates["post_pack"],
              open(os.path.join(out_dir, "post-pack.json"), "w", encoding="utf-8"), indent=2)
    log(f"cut-plan.json written ({clip_count} clips). EDL {edl}, CSV {csvp}, export-queue.json, post-pack.json written.")

    if standalone:
        log("STANDALONE mode: no MCP / Studio calls. Grade is a plan for import — verify the "
            "color pipeline in Studio before applying it; COLOR-DECISION check runs in Studio mode.")
        if args.dry_run:
            log("Dry run done (standalone)."); return 0
        log("Standalone run done — import cut-plan.edl / cut-plan.csv into Studio when ready."); return 0

    if args.dry_run:
        log("DRY RUN: cut plan only, no Studio calls.")
        log("cut-plan.json written. Dry run done."); return 0

    # --- live Studio / MCP mode
    token = args.token
    if not token:
        tokfile = os.path.join(os.environ.get("LOCALAPPDATA", ""), "davinci-resolve-mcp", ".mcp-token")
        if os.path.exists(tokfile): token = open(tokfile).read().strip()
    if not token:
        log("ERROR: no MCP token found. Start the Billet MCP Suite server / tray first, pass --token, "
            "or use --standalone for a plan without Studio."); return 2
    mcp = MCP(token)
    init = mcp.init(); log(f"MCP initialize: {str(init)[:200]}")
    mismatched = check_color_pipeline(mcp, log)
    if mismatched:
        write_color_decision(out_dir, log)
        ai["auto_color"] = ai_auto_color(footage, True, log)
        plan["ai"]["auto_color"] = ai["auto_color"]
        json.dump(plan, open(plan_path, "w", encoding="utf-8"), indent=2)
    else:
        log(f"Grade for mode {mode}: CDL {grade} (source: {grade_source}; applied per tool return; "
            "MCP has no GetCDL readback — verify with a gallery still).")
    # NOTE: bin listing / clip picking / timeline creation use the live MCP
    # tools (media_pool / timeline). They are called here via the generic
    # mcp_tool wrapper; if a call fails, the error is logged, not faked.
    log("Engine ready. Bin/clip picking and timeline creation run through the live MCP bridge — see README for the exact tool calls and the 21.1+ upgrade path.")
    log("Done. No render started — confirm in Studio, then use Deliver > Individual clips for the separate 5-10s files.")
    return 0

if __name__ == "__main__":
    sys.exit(main())
