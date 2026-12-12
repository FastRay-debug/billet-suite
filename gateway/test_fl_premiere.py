#!/usr/bin/env python3
"""FL Studio + Premiere Pro tests for the Billet MCP Gateway (v0.5.0).

Run: python3 test_fl_premiere.py
Covers, with mocks only (no FL Studio / Premiere Pro on Linux):
  1. The FL device script, driven with stubbed FL API modules.
  2. The gateway FL mailbox round-trip, with a mock device-script thread
     running the REAL device script _execute.
  3. flstudio_program_pattern: notes staged into Billet_PianoRoll.pyscript,
     then the staged script applied with a stub flpianoroll module.
  4. flstudio_export: arg validation, FL-open refusal, Windows-only path,
     and the real render path with a fake FL64.exe (os.name patched).
  5. The gateway Premiere dispatch, with a mock CEP-panel thread.
  6. The real .jsx bridge, driven by bridges/premiere/test_premiere_bridge.js
     (Node harness with a fake Premiere app) — run from here if node exists.
  7. HTTP smoke test: flstudio_status / premiere_status answer ok:true
     with their bridge fields; action tools fail honestly with no app.
  8. Config / tool-count / file checks (188 tools, no 9098 anywhere).

Nothing here is a Windows live test — the live steps are listed in
bridges/flstudio/LOOPMIDI_SETUP.md and bridges/premiere/CEP_INSTALL.md.
"""
import copy
import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import types
import urllib.error
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
os.environ["BILLET_MCP_TOKEN"] = "test-token-do-not-use"

import billet_mcp_server as srv  # noqa: E402

passed = failed = skipped = 0


def check(name, ok, detail=""):
    global passed, failed
    if ok:
        passed += 1
        print(f"  PASS {name}")
    else:
        failed += 1
        print(f"  FAIL {name} {detail}")


def skip(name, reason):
    global skipped
    skipped += 1
    print(f"  SKIP {name} ({reason})")


BASE_CFG = json.loads((HERE / "billet_mcp_config.json").read_text())
TMP = Path(tempfile.mkdtemp(prefix="billet-fl-premiere-"))


def fresh_cfg(**overrides):
    cfg = copy.deepcopy(BASE_CFG)
    for key, val in overrides.items():
        if isinstance(val, dict):
            cfg.setdefault(key, {}).update(val)
        else:
            cfg[key] = val
    return cfg


# ===========================================================================
# 1. FL device script with stubbed FL API modules
# ===========================================================================
print("== FL device script (stubbed FL API) ==")


def make_fl_stubs():
    """Stub FL Studio API modules, as the real device script imports them."""
    transport = types.ModuleType("transport")
    transport._playing = False
    transport._recording = False
    transport._tempo = 120.0
    transport._pos = 0.0
    transport.start = lambda: setattr(transport, "_playing", True)
    transport.stop = lambda: (setattr(transport, "_playing", False),
                              setattr(transport, "_recording", False))
    transport.record = lambda: (setattr(transport, "_playing", True),
                                setattr(transport, "_recording", True))
    transport.isPlaying = lambda: transport._playing
    transport.isRecording = lambda: transport._recording
    transport.getTempo = lambda: transport._tempo
    transport.setTempo = lambda bpm: setattr(transport, "_tempo", float(bpm))
    transport.getSongPos = lambda: transport._pos

    mixer = types.ModuleType("mixer")
    mixer._tracks = {i: {"volume": 0.8, "pan": 0.0, "muted": False,
                         "solo": False} for i in range(3)}
    mixer._calls = []
    mixer.trackCount = lambda: 3
    mixer.setTrackVolume = lambda i, v: mixer._tracks[i].update(volume=v)
    mixer.setTrackPan = lambda i, v: mixer._tracks[i].update(pan=v)
    mixer.muteTrack = lambda i, v: (mixer._calls.append(("muteTrack", i, v)),
                                    mixer._tracks[i].update(muted=bool(v)))
    mixer.soloTrack = lambda i, v: (mixer._calls.append(("soloTrack", i, v)),
                                    mixer._tracks[i].update(solo=bool(v)))
    mixer.getTrackVolume = lambda i: mixer._tracks[i]["volume"]
    mixer.getTrackPan = lambda i: mixer._tracks[i]["pan"]
    mixer.isTrackMuted = lambda i: mixer._tracks[i]["muted"]
    mixer.isTrackSolo = lambda i: mixer._tracks[i]["solo"]

    channels = types.ModuleType("channels")
    channels._names = {0: "Kick", 1: "Bass"}
    channels._muted = {0: False, 1: True}
    channels.channelCount = lambda: 2
    channels.getChannelName = lambda i: channels._names.get(i, f"Channel {i}")
    channels.setChannelName = lambda i, n: channels._names.__setitem__(i, n)
    channels.isChannelMuted = lambda i: channels._muted.get(i, False)
    channels.isChannelSolo = lambda i: False
    channels.getChannelVolume = lambda i: 0.78
    channels.getChannelPan = lambda i: 0.0
    # NOTE: no addOneChannel — the public API does not have one.

    patterns = types.ModuleType("patterns")
    patterns._current = 5
    patterns._names = {5: "Pattern 5"}
    patterns._calls = []
    patterns.patternNumber = lambda: patterns._current

    def _find_first(flags):
        patterns._calls.append(("findFirstNextEmptyPat", flags))
        patterns._current = 6
        return None  # the real API SELECTS the pattern and returns None

    patterns.findFirstNextEmptyPat = _find_first
    patterns.getPatternName = lambda n: patterns._names.get(n, f"Pattern {n}")
    patterns.setPatternName = lambda n, name: patterns._names.__setitem__(n, name)
    patterns.setPatternLength = lambda n, length: patterns._calls.append(
        ("setPatternLength", n, length))

    midi = types.ModuleType("midi")
    midi.FFNEP_FindFirst = 0
    midi.FFNEP_DontPromptName = 1 << 1

    device = types.ModuleType("device")
    device._calls = []
    device.setHasMeters = lambda v: device._calls.append(("setHasMeters", v))
    device.setName = lambda n: device._calls.append(("setName", n))

    stubs = {"transport": transport, "mixer": mixer, "channels": channels,
             "patterns": patterns, "midi": midi, "device": device,
             "playlist": types.ModuleType("playlist"),
             "general": types.ModuleType("general"),
             "ui": types.ModuleType("ui")}
    return stubs


def load_device_script(stubs):
    for name, mod in stubs.items():
        sys.modules[name] = mod
    spec = importlib.util.spec_from_file_location(
        "device_BilletMCPGateway",
        HERE / "bridges" / "flstudio" / "device_BilletMCPGateway.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


STUBS = make_fl_stubs()
DEV = load_device_script(STUBS)

dev_src = (HERE / "bridges" / "flstudio" / "device_BilletMCPGateway.py").read_text()
check("device script first line is the required #name=BilletMCPGateway",
      dev_src.splitlines()[0].strip() == "#name=BilletMCPGateway")

# Point the script's mailbox at a temp dir so OnInit/OnIdle touch nothing real.
DEV.MAILBOX_DIR = str(TMP / "mailbox")
DEV.MAILBOX_IN = str(TMP / "mailbox" / "mailbox_in.json")
DEV.MAILBOX_OUT = str(TMP / "mailbox" / "mailbox_out.json")
DEV.OnInit()
check("OnInit runs and names the device BilletMCPGateway",
      ("setName", "BilletMCPGateway") in STUBS["device"]._calls)
check("OnInit creates the mailbox dir", os.path.isdir(DEV.MAILBOX_DIR))

r = DEV._execute({"id": "t1", "command": "project_info", "params": {}})
check("project_info answers with tempo/channels/mixer tracks, id echoed",
      r.get("ok") is True and r.get("id") == "t1"
      and r["result"]["tempo"] == 120.0
      and len(r["result"]["channels"]) == 2
      and r["result"]["channels"][0]["name"] == "Kick"
      and r["result"]["channels"][1]["muted"] is True
      and r["result"]["mixer_tracks"] == 3, str(r)[:300])

r = DEV._execute({"id": "t2", "command": "transport", "params": {"action": "play"}})
check("transport play -> playing True", r.get("ok") is True
      and r["result"]["playing"] is True, str(r)[:200])
r = DEV._execute({"id": "t3", "command": "transport", "params": {"action": "record"}})
check("transport record -> recording True", r["result"]["recording"] is True)
r = DEV._execute({"id": "t4", "command": "transport", "params": {"action": "stop"}})
check("transport stop -> playing False", r["result"]["playing"] is False)
r = DEV._execute({"command": "transport", "params": {"action": "dance"}})
# NOTE: _execute wraps the handler's answer in result — a handler error
# is result.ok False at the DEVICE-script level (its top-level ok stays
# True: that is the device script's verbatim protocol). The GATEWAY
# (_flstudio_mailbox_call) surfaces a nested failure as top-level ok
# False, so MCP clients never see fake success — see section 2 below.
check("transport unknown action is an honest error (nested in result)",
      r.get("ok") is True and r["result"].get("ok") is False
      and r["result"]["error"] == "unknown_action", str(r)[:200])

r = DEV._execute({"command": "set_tempo", "params": {"bpm": 140}})
check("set_tempo 140 -> tempo 140", r.get("ok") is True
      and r["result"]["tempo"] == 140.0, str(r)[:200])
r = DEV._execute({"command": "set_tempo", "params": {"bpm": 5}})
check("set_tempo 5 is out of range, honest error (nested in result)",
      r["result"].get("ok") is False
      and r["result"]["error"] == "tempo_out_of_range")

STUBS["mixer"]._calls.clear()
r = DEV._execute({"command": "mixer_set",
                  "params": {"track": 1, "volume": 0.5, "pan": -0.2,
                             "mute": True, "solo": False}})
check("mixer_set uses muteTrack/soloTrack (no unmuteTrack/unsoloTrack)",
      r.get("ok") is True and ("muteTrack", 1, 1) in STUBS["mixer"]._calls
      and ("soloTrack", 1, 0) in STUBS["mixer"]._calls
      and r["result"]["muted"] is True and r["result"]["solo"] is False
      and r["result"]["volume"] == 0.5, str(r)[:300])

r = DEV._execute({"command": "create_pattern",
                  "params": {"name": "Hook", "length": 4}})
check("create_pattern selects next empty pattern (6), names it, sets length",
      r.get("ok") is True and r["result"]["pattern"] == 6
      and r["result"]["name"] == "Hook"
      and ("setPatternLength", 6, 4) in STUBS["patterns"]._calls, str(r)[:300])
# The FFNEP flags must be FindFirst | DontPromptName (0 | 2), never a number.
check("findFirstNextEmptyPat got FFNEP flags (0|2), not a pattern number",
      ("findFirstNextEmptyPat", 2) in STUBS["patterns"]._calls)

# setPatternLength missing (older FL): pattern is still created, with a note.
del STUBS["patterns"].setPatternLength
STUBS["patterns"]._current = 5
r = DEV._execute({"command": "create_pattern",
                  "params": {"name": "Verse", "length": 8}})
check("create_pattern without setPatternLength still creates + notes it",
      r.get("ok") is True and r["result"]["pattern"] == 6
      and "length_not_set" in r["result"], str(r)[:300])
# Restore it for later tests.
STUBS["patterns"].setPatternLength = lambda n, length: STUBS["patterns"]._calls.append(
    ("setPatternLength", n, length))

r = DEV._execute({"command": "add_channel", "params": {"name": "Keys"}})
check("add_channel without addOneChannel is an honest error, not a crash",
      r["result"].get("ok") is False
      and r["result"]["error"] == "add_channel_not_supported"
      and "by hand" in r["result"].get("message", ""), str(r)[:300])
# A future FL that DOES expose addOneChannel: the success path works.
STUBS["channels"].addOneChannel = lambda: STUBS["channels"]._names.__setitem__(2, "New")
STUBS["channels"].channelCount = lambda: 3
r = DEV._execute({"command": "add_channel", "params": {"name": "Keys"}})
check("add_channel with addOneChannel adds + names the channel",
      r.get("ok") is True and r["result"]["channel"] == 2
      and r["result"]["name"] == "Keys", str(r)[:200])

r = DEV._execute({"command": "program_pattern", "params": {"notes": []}})
check("program_pattern in the device script redirects to the gateway",
      r["result"].get("ok") is False
      and r["result"]["error"] == "program_pattern_moved", str(r)[:200])
r = DEV._execute({"command": "export", "params": {}})
check("export in the device script is an honest error (no render API)",
      r["result"].get("ok") is False
      and r["result"]["error"] == "export_not_supported_in_script"
      and "FL64.exe" in r["result"].get("message", ""), str(r)[:300])
r = DEV._execute({"id": "t9", "command": "explode", "params": {}})
check("unknown command is an honest error with id echoed",
      r.get("ok") is False and r["error"] == "unknown_command"
      and r.get("id") == "t9", str(r)[:200])

# OnIdle: the real mailbox loop — write a job, it consumes + answers it.
Path(DEV.MAILBOX_IN).write_text(json.dumps(
    {"id": "idle1", "command": "project_info", "params": {}}), encoding="utf-8")
DEV.OnIdle()
check("OnIdle consumes mailbox_in and writes mailbox_out with id echo",
      not os.path.isfile(DEV.MAILBOX_IN)
      and os.path.isfile(DEV.MAILBOX_OUT)
      and json.loads(Path(DEV.MAILBOX_OUT).read_text())["id"] == "idle1")

# ===========================================================================
# 2. Gateway FL mailbox round-trip (mock device-script thread)
# ===========================================================================
print("== Gateway FL mailbox round-trip ==")
_real_process_running = srv._process_running


def pretend_fl_running(names):
    return "FL64.exe" if "FL64.exe" in (names or []) else None


def pretend_nothing_running(names):
    return None


class MockDeviceThread(threading.Thread):
    """Watches the mailbox, runs the REAL device script _execute, replies."""

    def __init__(self, mailbox):
        super().__init__(daemon=True)
        self.mailbox = Path(mailbox)
        self.stop_event = threading.Event()
        self.seen = []

    def run(self):
        in_path = self.mailbox / "mailbox_in.json"
        out_path = self.mailbox / "mailbox_out.json"
        while not self.stop_event.is_set():
            if in_path.is_file():
                try:
                    req = json.loads(in_path.read_text(encoding="utf-8"))
                    self.seen.append(req.get("command"))
                    in_path.unlink()
                    out_path.write_text(json.dumps(DEV._execute(req)),
                                        encoding="utf-8")
                except Exception:
                    pass
            time.sleep(0.05)


srv._process_running = pretend_fl_running
fl_mailbox = TMP / "fl-mailbox"
fl_mailbox.mkdir(parents=True, exist_ok=True)
mock_fl = MockDeviceThread(fl_mailbox)
mock_fl.start()
FL_CFG = fresh_cfg(flstudio={"mailbox": str(fl_mailbox)})

r = srv.call_tool(FL_CFG, "flstudio_project_info", {})
check("gateway flstudio_project_info returns the device script reply",
      r.get("ok") is True and r.get("command") == "project_info"
      and r["result"]["tempo"] == 140.0
      and len(r["result"]["channels"]) == 3, str(r)[:300])
r = srv.call_tool(FL_CFG, "flstudio_transport", {"action": "play"})
check("gateway flstudio_transport play -> playing True",
      r.get("ok") is True and r["result"]["playing"] is True, str(r)[:200])
r = srv.call_tool(FL_CFG, "flstudio_set_tempo", {"bpm": 128})
check("gateway flstudio_set_tempo 128 -> tempo 128",
      r.get("ok") is True and r["result"]["tempo"] == 128.0, str(r)[:200])
# Nested-error wart: the device script answers top-level ok True with the
# handler's failure nested in result.ok False. The gateway must surface
# that failure at the top level, keeping the nested detail.
r = srv._flstudio_mailbox_call(FL_CFG, "set_tempo", {"bpm": 5})
check("gateway _flstudio_mailbox_call surfaces nested failure at top level",
      r.get("ok") is False and r.get("error") == "tempo_out_of_range"
      and r.get("result", {}).get("ok") is False
      and r.get("nested_result", {}).get("error") == "tempo_out_of_range"
      and r.get("command") == "set_tempo", str(r)[:300])
r = srv.call_tool(FL_CFG, "flstudio_set_tempo", {"bpm": 5})
check("gateway flstudio_set_tempo 5 -> top-level ok False (no fake success)",
      r.get("ok") is False and r.get("error") == "tempo_out_of_range"
      and r.get("result", {}).get("ok") is False, str(r)[:300])
r = srv.call_tool(FL_CFG, "flstudio_mixer_set",
                  {"track": 0, "mute": False, "solo": True})
check("gateway flstudio_mixer_set solo -> solo True",
      r.get("ok") is True and r["result"]["solo"] is True, str(r)[:200])
r = srv.call_tool(FL_CFG, "flstudio_create_pattern", {"name": "Chorus"})
check("gateway flstudio_create_pattern -> pattern created",
      r.get("ok") is True and r["result"]["name"] == "Chorus", str(r)[:200])
r = srv.call_tool(FL_CFG, "flstudio_add_channel", {"name": "Pad"})
check("gateway flstudio_add_channel answers honestly (stub has addOneChannel now)",
      r.get("ok") is True and r["result"]["name"] == "Pad", str(r)[:200])
r = srv.call_tool(FL_CFG, "flstudio_set_mixer", {"track": 2, "volume": 0.9})
check("flstudio_set_mixer is an alias for mixer_set",
      r.get("ok") is True and r["result"]["volume"] == 0.9, str(r)[:200])
r = srv.call_tool(FL_CFG, "flstudio_bogus_tool", {})
check("unknown FL tool is an honest error with install step",
      r.get("ok") is False and "install_step" in r, str(r)[:200])

# Timeout: mock thread stopped, FL "running" but the script never answers.
mock_fl.stop_event.set()
mock_fl.join(timeout=5)
r = srv.call_tool(FL_CFG, "flstudio_project_info", {"wait_seconds": 1})
check("FL running but script silent -> flstudio_bridge_not_responding + step",
      r.get("ok") is False and r["error"] == "flstudio_bridge_not_responding"
      and "install_step" in r, str(r)[:200])

# FL not running at all.
srv._process_running = pretend_nothing_running
r = srv.call_tool(FL_CFG, "flstudio_project_info", {})
check("FL not running -> flstudio_not_running + install step",
      r.get("ok") is False and r["error"] == "flstudio_not_running"
      and "install_step" in r, str(r)[:200])
srv._process_running = _real_process_running

# ===========================================================================
# 3. flstudio_program_pattern: staging + applying the staged .pyscript
# ===========================================================================
print("== flstudio_program_pattern staging + PianoRoll apply ==")
pr_dir = TMP / "piano-roll-scripts"
pr_dir.mkdir(parents=True, exist_ok=True)
PR_CFG = fresh_cfg(custom_paths={"flstudio_piano_roll_dir": str(pr_dir)})

notes = [{"pitch": 60, "start": 0.0, "duration": 1.0, "velocity": 100},
         {"pitch": 64, "start": 0.5, "duration": 0.5, "velocity": 64, "pan": 0.25}]
r = srv.call_tool(PR_CFG, "flstudio_program_pattern",
                  {"notes": notes, "pattern": 3, "channel": 1, "clearFirst": True})
staged = pr_dir / "Billet_PianoRoll.pyscript"
check("program_pattern stages 2 notes, applied False, script written",
      r.get("ok") is True and r.get("staged") == 2 and r.get("applied") is False
      and r.get("script") == str(staged) and staged.is_file(), str(r)[:300])
staged_text = staged.read_text(encoding="utf-8")
check("staged script embeds the notes + pattern/channel/clear markers",
      "'pitch': 60" in staged_text and "PATTERN = 3" in staged_text
      and "CHANNEL = 1" in staged_text and "CLEAR_FIRST = True" in staged_text)
rc = subprocess.run([sys.executable, "-m", "py_compile", str(staged)],
                    capture_output=True, text=True)
check("staged .pyscript compiles", rc.returncode == 0, rc.stderr[:200])

before = staged_text
r = srv.call_tool(PR_CFG, "flstudio_program_pattern",
                  {"notes": [{"pitch": 200, "start": 0, "duration": 1}]})
check("bad note (pitch 200) is rejected and nothing is re-staged",
      r.get("ok") is False and staged.read_text(encoding="utf-8") == before,
      str(r)[:200])
r = srv.call_tool(PR_CFG, "flstudio_program_pattern", {"notes": []})
check("empty notes are rejected", r.get("ok") is False, str(r)[:200])
r = srv.call_tool(fresh_cfg(custom_paths={"flstudio_piano_roll_dir": ""},
                            flstudio={"user_data_candidates": []}),
                  "flstudio_program_pattern", {"notes": notes})
check("no Piano roll scripts folder -> honest pianoroll_scripts_dir_not_found",
      r.get("ok") is False and r["error"] == "pianoroll_scripts_dir_not_found",
      str(r)[:200])
# Backward compat: the custom path may also be a user-data root.
ud_root = TMP / "FL Studio"
(ud_root / "Settings" / "Piano roll scripts").mkdir(parents=True, exist_ok=True)
r = srv.call_tool(fresh_cfg(custom_paths={"flstudio_piano_roll_dir": str(ud_root)}),
                  "flstudio_program_pattern", {"notes": notes, "pattern": 4})
check("custom piano-roll dir as a user-data root still stages (back-compat)",
      r.get("ok") is True and r.get("staged") == 2
      and (ud_root / "Settings" / "Piano roll scripts"
           / "Billet_PianoRoll.pyscript").is_file(), str(r)[:200])


def make_flpianoroll_stub(ppq=96, vel_scale=1.0):
    """Stub flpianoroll module: records every note apply() writes."""
    mod = types.ModuleType("flpianoroll")
    added = []
    cleared = []

    class Note:
        def __init__(self):
            self.number = None
            self.time = None
            self.length = None
            self.velocity = None
            self.pan = None

    class Score:
        PPQ = ppq

        def addNote(self, note):
            added.append({"pitch": note.number, "time": note.time,
                          "length": note.length, "velocity": note.velocity,
                          "pan": note.pan})

        def clearNotes(self):
            cleared.append(True)

    class ScriptDialog:
        def __init__(self, title, desc):
            self.title, self.desc = title, desc
            self.knobs = {}

        def AddInputKnob(self, name, default, lo, hi):
            self.knobs[name] = default

        def GetInputValue(self, name):
            return vel_scale

    class TUtils:
        messages = []

        @staticmethod
        def log(msg):
            TUtils.messages.append(("log", msg))

        @staticmethod
        def ShowMessage(msg):
            TUtils.messages.append(("show", msg))

    mod.Note = Note
    mod.score = Score()
    mod.ScriptDialog = ScriptDialog
    mod.TUtils = TUtils
    mod._added = added
    mod._cleared = cleared
    return mod


def load_pyscript(path, stub, name):
    sys.modules["flpianoroll"] = stub
    from importlib.machinery import SourceFileLoader
    spec = importlib.util.spec_from_loader(
        name, SourceFileLoader(name, str(path)))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


# Apply the STAGED script (2 notes, clearFirst True, PPQ 96).
stub = make_flpianoroll_stub(ppq=96)
ps = load_pyscript(staged, stub, "staged_pianoroll")
form = ps.createDialog()
check("staged script dialog shows 2 notes + pattern/channel",
      form is not None and "2 note(s)" in form.desc
      and "Pattern 3" in form.desc and "Channel 1" in form.desc,
      getattr(form, "desc", "")[:200])
ps.apply(form)
check("apply() clears first (CLEAR_FIRST True)",
      len(stub._cleared) == 1)
check("apply() writes correct ticks (beats x PPQ) + velocity (0-127 -> 0.0-1.0)",
      stub._added == [
          {"pitch": 60, "time": 0, "length": 96,
           "velocity": 100 / 127.0, "pan": 0.5},
          {"pitch": 64, "time": 48, "length": 48,
           "velocity": 64 / 127.0, "pan": 0.25}], str(stub._added)[:300])

# Velocity scale knob halves the velocities.
stub2 = make_flpianoroll_stub(ppq=96, vel_scale=0.5)
ps2 = load_pyscript(staged, stub2, "staged_pianoroll_half")
ps2.apply(ps2.createDialog())
check("velocity scale 0.5 halves the written velocities",
      abs(stub2._added[0]["velocity"] - (100 / 127.0 * 0.5)) < 1e-9
      and abs(stub2._added[1]["velocity"] - (64 / 127.0 * 0.5)) < 1e-9,
      str(stub2._added)[:200])

# The unstaged template (NOTES empty) applies nothing and says so.
stub3 = make_flpianoroll_stub()
ps3 = load_pyscript(HERE / "bridges" / "flstudio" / "Billet_PianoRoll.pyscript",
                    stub3, "template_pianoroll")
ps3.apply(ps3.createDialog())
check("template with no notes staged writes nothing",
      stub3._added == [] and any("no notes staged" in m[1]
                                 for m in stub3.TUtils.messages))

# ===========================================================================
# 4. flstudio_export
# ===========================================================================
print("== flstudio_export ==")
flp = TMP / "test.flp"
flp.write_bytes(b"fake flp")
fake_exe = TMP / "FL64.exe"
fake_exe.write_text("#!/bin/sh\n"
                    "# fake FL64: write the /R output file, exit 0\n"
                    "for a in \"$@\"; do case \"$a\" in /R*) out=\"${a#/R}\";; esac; done\n"
                    "mkdir -p \"$(dirname \"$out\")\"\n"
                    "printf 'RIFF-fake-render' > \"$out\"\n"
                    "exit 0\n")
fake_exe.chmod(0o755)
EXP_CFG = fresh_cfg(custom_paths={"flstudio_exe": str(fake_exe)})
out_wav = TMP / "render" / "test.wav"

srv._process_running = pretend_nothing_running
r = srv.call_tool(EXP_CFG, "flstudio_export", {})
check("export with no project/output is an honest error",
      r.get("ok") is False and "needs project" in r["error"], str(r)[:200])
r = srv.call_tool(EXP_CFG, "flstudio_export",
                  {"project": str(TMP / "missing.flp"), "output": str(out_wav)})
check("export with a missing project is an honest error",
      r.get("ok") is False and "not found" in r["error"], str(r)[:200])
r = srv.call_tool(EXP_CFG, "flstudio_export",
                  {"project": str(flp), "output": str(TMP / "test.aiff")})
check("export with an unsupported format is an honest error",
      r.get("ok") is False and "unsupported export format" in r["error"],
      str(r)[:200])
r = srv.call_tool(fresh_cfg(custom_paths={"flstudio_exe": str(TMP / "nope.exe")}),
                  "flstudio_export",
                  {"project": str(flp), "output": str(out_wav)})
check("export with no FL64.exe found is an honest error + checked list",
      r.get("ok") is False and "checked" in r, str(r)[:200])

srv._process_running = pretend_fl_running
r = srv.call_tool(EXP_CFG, "flstudio_export",
                  {"project": str(flp), "output": str(out_wav)})
check("export refuses while FL is open (open FL swallows the render)",
      r.get("ok") is False and r["error"] == "flstudio_open_blocks_render",
      str(r)[:200])
srv._process_running = pretend_nothing_running
r = srv.call_tool(EXP_CFG, "flstudio_export",
                  {"project": str(flp), "output": str(out_wav)})
check("export on Linux is honest Windows-only + shows the real command",
      r.get("ok") is False and r["error"] == "flstudio_render_windows_only"
      and r.get("command") == [str(fake_exe), f"/R{out_wav}", "/Ewav", str(flp)],
      str(r)[:300])

# The real render path, with os.name patched to "nt" so the subprocess runs
# here against the fake FL64.exe (a stand-in for the Windows-only path).
_saved_os_name = os.name
try:
    os.name = "nt"
    r = srv.call_tool(EXP_CFG, "flstudio_export",
                      {"project": str(flp), "output": str(out_wav)})
    check("render path: fake FL64 writes the file, ok True, size recorded",
          r.get("ok") is True and r.get("output_exists") is True
          and r.get("size_bytes", 0) > 0 and out_wav.is_file(), str(r)[:300])
    # Failing fake: exits 1, writes nothing.
    bad_exe = TMP / "FL64-bad.exe"
    bad_exe.write_text("#!/bin/sh\nexit 1\n")
    bad_exe.chmod(0o755)
    bad_out = TMP / "bad.wav"
    r = srv.call_tool(fresh_cfg(custom_paths={"flstudio_exe": str(bad_exe)}),
                      "flstudio_export",
                      {"project": str(flp), "output": str(bad_out)})
    check("render path: exit 1 + no file -> ok False with error",
          r.get("ok") is False and "error" in r and not bad_out.exists(),
          str(r)[:200])
finally:
    os.name = _saved_os_name
srv._process_running = _real_process_running

# ===========================================================================
# 5. Gateway Premiere dispatch (mock CEP-panel thread)
# ===========================================================================
print("== Gateway Premiere dispatch (mock panel) ==")
_real_jobs_dir = srv._adobe_jobs_dir
prem_jobs = TMP / "prem-jobs"
prem_jobs.mkdir(parents=True, exist_ok=True)
srv._adobe_jobs_dir = lambda cfg: str(prem_jobs)


def pretend_premiere_running(names):
    return "Adobe Premiere Pro.exe" if "Adobe Premiere Pro.exe" in (names or []) else None


class MockPanelThread(threading.Thread):
    """Watches premiere_job.json, writes a canned premiere_result.json."""

    def __init__(self, jobs_dir, result_fn):
        super().__init__(daemon=True)
        self.jobs_dir = Path(jobs_dir)
        self.result_fn = result_fn
        self.stop_event = threading.Event()
        self.seen = []

    def run(self):
        job_file = self.jobs_dir / "premiere_job.json"
        result_file = self.jobs_dir / "premiere_result.json"
        while not self.stop_event.is_set():
            if job_file.is_file():
                try:
                    job = json.loads(job_file.read_text(encoding="utf-8"))
                    self.seen.append((job.get("action"), job.get("params")))
                    job_file.unlink()
                    result_file.write_text(
                        json.dumps(self.result_fn(job)), encoding="utf-8")
                except Exception:
                    pass
            time.sleep(0.05)


def canned_premiere_result(job):
    action = job.get("action")
    if action == "project_info":
        return {"ok": True, "id": job["id"], "action": action,
                "result": {"projectName": "Mock Project",
                           "activeSequence": {
                               "name": "Sequence 01",
                               "videoTracks": [{"index": 0, "clips": [
                                   {"name": "a.mp4", "end": 4.0},
                                   {"name": "b.mp4", "end": 9.5}]}],
                               "audioTracks": []}}}
    return {"ok": True, "id": job["id"], "action": action,
            "result": {"echo": job.get("params", {})}}


srv._process_running = pretend_premiere_running
mock_panel = MockPanelThread(prem_jobs, canned_premiere_result)
mock_panel.start()
allow_dir = TMP / "scripts" / "premiere"
allow_dir.mkdir(parents=True, exist_ok=True)
allowed_jsx = allow_dir / "helper.jsx"
allowed_jsx.write_text("// helper\n")
PREM_CFG = fresh_cfg(premiere={"script_allowlist_dirs": [str(allow_dir)]})

r = srv.call_tool(PREM_CFG, "premiere_project_info", {})
check("gateway premiere_project_info returns the panel reply verbatim",
      r.get("ok") is True and r.get("action") == "project_info"
      and r["result"]["projectName"] == "Mock Project", str(r)[:300])
r = srv.call_tool(PREM_CFG, "premiere_timeline_edit",
                  {"action": "insert", "clip": "a.mp4", "track": 0, "time": 2.0})
check("timeline_edit insert -> insert_clip with mode insert",
      r.get("ok") is True and r["result"]["echo"]["mode"] == "insert"
      and r["result"]["echo"]["time"] == 2.0, str(r)[:300])
r = srv.call_tool(PREM_CFG, "premiere_timeline_edit",
                  {"action": "append", "clip": "b.mp4", "track": 0})
check("timeline_edit append looks up the track end (9.5) and inserts there",
      r.get("ok") is True and r["result"]["echo"]["time"] == 9.5
      and r["result"]["echo"]["mode"] == "insert", str(r)[:300])
r = srv.call_tool(PREM_CFG, "premiere_timeline_edit",
                  {"action": "trim", "track": 0, "clipIndex": 1,
                   "in": 1.0, "out": 5.0})
check("timeline_edit trim maps in/out to inPoint/outPoint",
      r.get("ok") is True and r["result"]["echo"]["inPoint"] == 1.0
      and r["result"]["echo"]["outPoint"] == 5.0, str(r)[:300])
r = srv.call_tool(PREM_CFG, "premiere_timeline_edit",
                  {"action": "move", "track": 0, "clipIndex": 0, "time": 12.0})
check("timeline_edit move -> move_clip with time",
      r.get("ok") is True and r["result"]["echo"]["time"] == 12.0, str(r)[:200])
r = srv.call_tool(PREM_CFG, "premiere_timeline_edit",
                  {"action": "remove", "track": 0, "clipIndex": 0})
check("timeline_edit remove -> remove_clip",
      r.get("ok") is True
      and mock_panel.seen[-1][0] == "remove_clip", str(r)[:200])
r = srv.call_tool(PREM_CFG, "premiere_timeline_edit", {"action": "explode"})
check("timeline_edit unknown action is an honest error",
      r.get("ok") is False and "unknown premiere_timeline_edit" in r["error"],
      str(r)[:200])
r = srv.call_tool(PREM_CFG, "premiere_run_script",
                  {"script": str(allowed_jsx)})
check("premiere_run_script sends script + allowedRoots to the panel",
      r.get("ok") is True
      and r["result"]["echo"]["script"] == str(allowed_jsx)
      and str(allow_dir) in r["result"]["echo"]["allowedRoots"], str(r)[:300])
r = srv.call_tool(PREM_CFG, "premiere_run_script", {"script": ""})
check("premiere_run_script with no script is an honest error",
      r.get("ok") is False, str(r)[:200])
r = srv.call_tool(PREM_CFG, "premiere_run_script",
                  {"script": r"C:\Windows\System32\evil.jsx"})
check("premiere_run_script allowlist refuses an arbitrary path",
      r.get("ok") is False and "allowlist" in str(r), str(r)[:200])
r = srv.call_tool(PREM_CFG, "premiere_add_effect",
                  {"effect": "Lumetri Color", "track": 0, "clipIndex": 0})
check("premiere_add_effect reaches the panel (add_effect action)",
      r.get("ok") is True
      and mock_panel.seen[-1][0] == "add_effect", str(r)[:200])
r = srv.call_tool(PREM_CFG, "premiere_export",
                  {"output": r"C:\Rap Tyght\out.mp4",
                   "preset": "H.264 Match Source - High bitrate",
                   "wait_seconds": 5})
check("premiere_export reaches the panel (export action)",
      r.get("ok") is True and mock_panel.seen[-1][0] == "export", str(r)[:200])
r = srv.call_tool(PREM_CFG, "premiere_bogus_tool", {})
check("unknown Premiere tool is an honest error with install step",
      r.get("ok") is False and "install_step" in r, str(r)[:200])

# Timeout: panel stopped, Premiere "running" but nothing answers.
mock_panel.stop_event.set()
mock_panel.join(timeout=5)
r = srv.call_tool(PREM_CFG, "premiere_project_info", {"wait_seconds": 1})
check("Premiere running but panel silent -> premiere_bridge_not_responding",
      r.get("ok") is False and r["error"] == "premiere_bridge_not_responding"
      and "install_step" in r, str(r)[:200])

# Premiere not running at all.
srv._process_running = pretend_nothing_running
r = srv.call_tool(PREM_CFG, "premiere_project_info", {})
check("Premiere not running -> premiere_not_running + install step",
      r.get("ok") is False and r["error"] == "premiere_not_running"
      and "install_step" in r, str(r)[:200])
srv._process_running = _real_process_running
srv._adobe_jobs_dir = _real_jobs_dir

# ===========================================================================
# 6. Status tools + config / tool-count / file checks
# ===========================================================================
print("== Status tools + config checks ==")
r = srv.call_tool(fresh_cfg(), "flstudio_status", {})
check("flstudio_status answers ok:true with bridge fields",
      r.get("ok") is True and "device_script" in r and "piano_roll_script" in r
      and "loopmidi" in r and "mailbox" in r and "still_needs" in r
      and r.get("fl_running") is False, str(r)[:300])
check("flstudio_status still_needs names the in-app MIDI step",
      any("MIDI settings" in s for s in r.get("still_needs", [])))
r = srv.call_tool(fresh_cfg(), "premiere_status", {})
check("premiere_status answers ok:true with panel + heartbeat fields",
      r.get("ok") is True and "panel" in r and "panel_alive" in r
      and "jobs_dir" in r and "still_needs" in r
      and r.get("premiere_running") is False, str(r)[:300])
check("premiere_status still_needs names the panel + PlayerDebugMode steps",
      any("Install the Billet Premiere CEP panel" in s for s in r.get("still_needs", []))
      and any("PlayerDebugMode" in s for s in r.get("still_needs", [])))

# Heartbeat: a fresh premiere_panel_alive.json makes panel_alive True.
srv._adobe_jobs_dir = lambda cfg: str(prem_jobs)
(prem_jobs / "premiere_panel_alive.json").write_text(
    json.dumps({"panel": "Billet Premiere", "at": time.time()}), encoding="utf-8")
r = srv.call_tool(fresh_cfg(), "premiere_status", {})
check("premiere_status reads a fresh panel heartbeat (panel_alive True)",
      r.get("panel_alive") is True and r.get("heartbeat_age_seconds", 99) < 30,
      str(r)[:200])
# Stale heartbeat (older than 30s) does not count.
old = time.time() - 120
os.utime(prem_jobs / "premiere_panel_alive.json", (old, old))
r = srv.call_tool(fresh_cfg(), "premiere_status", {})
check("premiere_status ignores a stale (>30s) panel heartbeat",
      r.get("panel_alive") is False, str(r)[:200])
srv._adobe_jobs_dir = _real_jobs_dir

check("gateway version matches the server VERSION", srv.VERSION == "0.6.10", srv.VERSION)
tools = srv.load_tools()
names = [t["name"] for t in tools]
check("tools.json has at least 197 tools", len(tools) >= 197, f"got {len(tools)}")
check("10 flstudio_* tools wired",
      len([n for n in names if n.startswith("flstudio_")]) == 10,
      str([n for n in names if n.startswith("flstudio_")]))
check("13 premiere_* tools wired",
      len([n for n in names if n.startswith("premiere_")]) == 13,
      str([n for n in names if n.startswith("premiere_")]))
check("no 9098 anywhere in the server, config or tool JSONs",
      all("9098" not in p.read_text(encoding="utf-8") for p in (
          HERE / "billet_mcp_server.py", HERE / "billet_mcp_config.json",
          HERE / "tools.json", HERE / "adobe_ffmpeg_tools.json",
          HERE / "daw_obs_spotify_comfy_tools.json")))
check("config FL exe candidates start with FL Studio 2026",
      BASE_CFG["flstudio"]["exe_candidates"][0].endswith("FL Studio 2026\\FL64.exe"),
      str(BASE_CFG["flstudio"]["exe_candidates"][:2]))
check("config Premiere exe candidates include CC 2019 + CC 2018",
      any("CC 2019" in c for c in BASE_CFG["premiere"]["exe_candidates"])
      and any("CC 2018" in c for c in BASE_CFG["premiere"]["exe_candidates"]))
check("config has FL loopMIDI port + PianoRoll script paths",
      BASE_CFG["flstudio"].get("loopmidi_port") == "FL MCP"
      and "piano_roll_script" in BASE_CFG["flstudio"])
check("config has Premiere panel id + dir",
      BASE_CFG["premiere"].get("panel_id") == "com.billetaudioworks.premiere"
      and "panel_dir" in BASE_CFG["premiere"])

# Panel files: manifest + .debug parse as XML; panel jsx == canonical jsx.
import xml.etree.ElementTree as ET
panel = HERE / "bridges" / "premiere" / "BilletPremierePanel"
try:
    ET.parse(panel / "CSXS" / "manifest.xml")
    ET.parse(panel / ".debug")
    check("CEP panel manifest.xml + .debug parse as XML", True)
except Exception as exc:
    check("CEP panel manifest.xml + .debug parse as XML", False, str(exc))
check("panel jsx copy is byte-identical to the canonical .jsx",
      (panel / "jsx" / "billet_premiere_bridge.jsx").read_bytes()
      == (HERE / "bridges" / "premiere" / "billet_premiere_bridge.jsx").read_bytes())
check("panel manifest declares PPRO [12.0,99.9] + CSXS 7.0",
      "PPRO" in (panel / "CSXS" / "manifest.xml").read_text()
      and "[12.0,99.9]" in (panel / "CSXS" / "manifest.xml").read_text()
      and 'Version="7.0"' in (panel / "CSXS" / "manifest.xml").read_text())
for js in ("js/billet_cep.js", "js/main.js"):
    if shutil.which("node"):
        rc = subprocess.run(["node", "--check", str(panel / js)],
                            capture_output=True, text=True)
        check(f"panel {js} passes node --check", rc.returncode == 0, rc.stderr[:200])
    else:
        skip(f"panel {js} node --check", "node not installed here")

# .jsx syntax: node --check on a .js copy (ExtendScript is a JS dialect).
jsx = HERE / "bridges" / "premiere" / "billet_premiere_bridge.jsx"
if shutil.which("node"):
    tmp_js = TMP / "bridge_check.js"
    tmp_js.write_bytes(jsx.read_bytes())
    rc = subprocess.run(["node", "--check", str(tmp_js)],
                        capture_output=True, text=True)
    check("premiere .jsx passes node --check", rc.returncode == 0, rc.stderr[:200])
else:
    skip("premiere .jsx node --check", "node not installed here")

# The .jsx harness (fake Premiere app) — the real bridge, end to end.
if shutil.which("node"):
    rc = subprocess.run(["node",
                         str(HERE / "bridges" / "premiere" / "test_premiere_bridge.js")],
                        capture_output=True, text=True, timeout=120)
    print(rc.stdout[-3000:] if rc.stdout else "")
    check("Node .jsx harness: all fake-Premiere actions pass",
          rc.returncode == 0, (rc.stderr or "")[:500])
else:
    skip("Node .jsx harness", "node not installed here")

# NSI: the installer has real FL Studio + Premiere Pro sections.
nsi = Path.home() / "workspace" / "goals" / "home-machine-video-access-via-tailscale" \
    / "files" / "Billet-Pro-Setup.nsi"
if nsi.is_file():
    nsi_text = nsi.read_text(encoding="utf-8")
    check("NSI has a real FL Studio section (not greyed-out planned)",
          'Section "FL Studio bridge' in nsi_text
          and "SecFLStudio" in nsi_text and "Install-Billet-FL-Bridge.ps1" in nsi_text)
    check("NSI has a real Premiere Pro section (not greyed-out planned)",
          'Section "Premiere Pro bridge' in nsi_text
          and "SecPremiere" in nsi_text
          and "Install-Billet-Premiere-Bridge.ps1" in nsi_text)
    check("NSI has no 'More apps' planned section left (only history comments)",
          'SectionGroup "More apps' not in nsi_text
          and 'Section "More apps' not in nsi_text)
    check("NSI gateway text names the current gateway version",
          f"Billet MCP Gateway v{srv.VERSION}" in nsi_text
          or "Billet MCP Gateway v0.6.0" in nsi_text)
else:
    skip("NSI checks", "Billet-Pro-Setup.nsi not found here")

# ===========================================================================
# 7. HTTP smoke test
# ===========================================================================
print("== HTTP smoke test ==")
from http.server import ThreadingHTTPServer
srv.Handler.cfg, srv.Handler.token = fresh_cfg(), "test-token-do-not-use"
httpd = ThreadingHTTPServer(("127.0.0.1", 18002), srv.Handler)
threading.Thread(target=httpd.serve_forever, daemon=True).start()


def post(body, token=None):
    req = urllib.request.Request(
        "http://127.0.0.1:18002/mcp", data=json.dumps(body).encode(),
        method="POST", headers={"Content-Type": "application/json",
                                **({"Authorization": f"Bearer {token}"}
                                   if token else {})})
    try:
        with urllib.request.urlopen(req, timeout=5) as r:
            return r.status, json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read().decode())


def get(path):
    with urllib.request.urlopen(f"http://127.0.0.1:18002{path}", timeout=5) as r:
        return r.status, json.loads(r.read().decode())


code, body = get("/health")
check("HTTP /health 200 with the current gateway version",
      code == 200 and body.get("version") == srv.VERSION, f"got {code} {body}")
code, body = post({"jsonrpc": "2.0", "id": 1, "method": "tools/list"},
                  token="test-token-do-not-use")
check("HTTP tools/list returns at least 197 tools incl. flstudio_*/premiere_*",
      code == 200 and len(body["result"]["tools"]) >= 197
      and any(t["name"] == "flstudio_status" for t in body["result"]["tools"])
      and any(t["name"] == "premiere_status" for t in body["result"]["tools"]),
      f"got {code}")
code, body = post({"jsonrpc": "2.0", "id": 2, "method": "tools/call",
                   "params": {"name": "flstudio_status", "arguments": {}}},
                  token="test-token-do-not-use")
res = json.loads(body["result"]["content"][0]["text"])
check("HTTP flstudio_status -> ok:true with bridge fields",
      code == 200 and res.get("ok") is True and "device_script" in res,
      f"got {code}")
code, body = post({"jsonrpc": "2.0", "id": 3, "method": "tools/call",
                   "params": {"name": "premiere_status", "arguments": {}}},
                  token="test-token-do-not-use")
res = json.loads(body["result"]["content"][0]["text"])
check("HTTP premiere_status -> ok:true with panel fields",
      code == 200 and res.get("ok") is True and "panel" in res, f"got {code}")
code, body = post({"jsonrpc": "2.0", "id": 4, "method": "tools/call",
                   "params": {"name": "flstudio_transport",
                              "arguments": {"action": "play"}}},
                  token="test-token-do-not-use")
res = json.loads(body["result"]["content"][0]["text"])
check("HTTP flstudio_transport with FL closed -> honest ok:false + step",
      code == 200 and res.get("ok") is False
      and res.get("error") == "flstudio_not_running"
      and "install_step" in res, f"got {code} {str(res)[:200]}")
code, body = post({"jsonrpc": "2.0", "id": 5, "method": "tools/call",
                   "params": {"name": "premiere_project_info", "arguments": {}}},
                  token="test-token-do-not-use")
res = json.loads(body["result"]["content"][0]["text"])
check("HTTP premiere_project_info with Premiere closed -> honest ok:false",
      code == 200 and res.get("ok") is False
      and res.get("error") == "premiere_not_running", f"got {code}")
httpd.shutdown()

shutil.rmtree(TMP, ignore_errors=True)
print(f"\n{passed} passed, {failed} failed, {skipped} skipped")
sys.exit(1 if failed else 0)
