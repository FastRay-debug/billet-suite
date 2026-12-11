# Test the Ableton Remote Script WITHOUT Ableton Live.
#
#   python3 bridges/ableton/test_ableton_script.py
#
# Loads device_BilletMCPGateway.py with stubbed `Live` / `_Framework`
# modules (a fake Live Set in memory), drives it over its real socket
# (127.0.0.1:9878) exactly like the gateway does, and checks every
# command — including the error paths.
#
# Also drives the gateway's own _ableton_dispatch (from
# billet_mcp_server.py) against the script, with a large set_info
# reply, to prove the gateway reads past one recv() buffer.
#
# A PASS here proves the SCRIPT + GATEWAY DISPATCH code works. It does
# NOT prove Ableton Live works — that needs Live open on Windows with
# the script installed as a control surface (see INSTALL below, and
# bridges/README_DAW_OBS_SPOTIFY.md). Say so when reporting this test.

from __future__ import annotations

import json
import os
import socket
import sys
import threading
import time
import types

HERE = os.path.dirname(os.path.abspath(__file__))
MCP_DIR = os.path.dirname(os.path.dirname(HERE))

RESULTS = []


def check(name, ok, detail=""):
    RESULTS.append((name, ok, detail))
    print("%s %s %s" % ("PASS" if ok else "FAIL", name, str(detail)[:200]))


# ---------------------------------------------------------------- fake Live
class FakeParam:
    def __init__(self, name, value, lo=0.0, hi=1.0):
        self.name, self.value, self.min, self.max = name, value, lo, hi


class FakeDevice:
    def __init__(self, name, n_params=3):
        self.name = name
        self.class_name = "FakeDevice"
        self.parameters = [FakeParam("Param %d" % i, 0.5) for i in range(n_params)]


class FakeClip:
    def __init__(self, name="Clip", length=4.0):
        self.name, self.length = name, length
        self.is_playing = False
        self.is_recording = False
        self.notes = []

    def add_new_notes(self, notes):
        self.notes.extend(notes)


class FakeClipSlot:
    def __init__(self, clip=None):
        self.clip = clip

    @property
    def has_clip(self):
        return self.clip is not None

    def fire(self):
        if self.clip is not None:
            self.clip.is_playing = True

    def create_clip(self, length):
        self.clip = FakeClip(length=length)

    def delete_clip(self):
        self.clip = None


class FakeMixer:
    def __init__(self):
        self.volume = FakeParam("Volume", 0.8)
        self.panning = FakeParam("Pan", 0.0)


class FakeTrack:
    def __init__(self, name, n_slots=2, with_clip=True, n_devices=1):
        self.name = name
        self.has_midi_input = True
        self.has_audio_input = False
        self.mixer_device = FakeMixer()
        self.mute = False
        self.solo = False
        self.arm = False
        self.clip_slots = [FakeClipSlot(FakeClip("Clip %d" % i) if (with_clip and i == 0) else None)
                           for i in range(n_slots)]
        self.devices = [FakeDevice("Device %d" % i) for i in range(n_devices)]


class FakeScene:
    def __init__(self, name):
        self.name = name


class FakeSong:
    def __init__(self, n_tracks=2):
        self.name = "Fake Set"
        self.tempo = 120.0
        self.signature_numerator = 4
        self.signature_denominator = 4
        self.is_playing = False
        self.record_mode = False
        self.tracks = [FakeTrack("Track %d" % i) for i in range(n_tracks)]
        self.return_tracks = [FakeTrack("Return A", n_slots=0, with_clip=False, n_devices=0)]
        self.master_track = FakeTrack("Master", n_slots=0, with_clip=False, n_devices=0)
        self.scenes = [FakeScene("Scene 1")]

    def start_playing(self):
        self.is_playing = True

    def stop_playing(self):
        self.is_playing = False

    def create_midi_track(self, index):
        self.tracks.insert(index, FakeTrack("MIDI %d" % index))

    def create_audio_track(self, index):
        self.tracks.insert(index, FakeTrack("Audio %d" % index))


class FakeControlSurface:
    """Stand-in for _Framework.ControlSurface."""

    def __init__(self, c_instance):
        self._c_instance = c_instance
        # NOTE: named _fake_song, NOT _song — the script under test
        # defines its own _song() method; an attribute named _song
        # would shadow it.
        self._fake_song = FakeSong()

    def song(self):
        return self._fake_song

    def log_message(self, msg):
        pass

    def schedule_message(self, delay, callback):
        # Live calls this on its main thread; here a timer thread is
        # close enough — the script only queues work on it.
        t = threading.Timer(delay / 1000.0 if delay > 1 else 0.05, callback)
        t.daemon = True
        t.start()

    def disconnect(self):
        pass


def load_script():
    """Import device_BilletMCPGateway.py with Live stubbed out."""
    live_mod = types.ModuleType("Live")
    sys.modules["Live"] = live_mod
    fw = types.ModuleType("_Framework")
    cs_mod = types.ModuleType("_Framework.ControlSurface")
    cs_mod.ControlSurface = FakeControlSurface
    sys.modules["_Framework"] = fw
    sys.modules["_Framework.ControlSurface"] = cs_mod
    import importlib.util
    spec = importlib.util.spec_from_file_location(
        "device_BilletMCPGateway", os.path.join(HERE, "device_BilletMCPGateway.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def send_recv(command, params=None, timeout=10):
    """One JSON line to the script socket, one reply back."""
    with socket.create_connection(("127.0.0.1", 9878), timeout=5) as s:
        s.sendall((json.dumps({"command": command, "params": params or {}}) + "\n").encode())
        s.settimeout(timeout)
        buf = b""
        while b"\n" not in buf:
            chunk = s.recv(65536)
            if not chunk:
                break
            buf += chunk
        return json.loads(buf.decode().split("\n", 1)[0])


def main() -> int:
    mod = load_script()
    script = mod.BilletMCPGateway(object())
    time.sleep(0.5)  # let the socket bind + drain loop start

    # -- happy path ------------------------------------------------------
    r = send_recv("ping")
    check("ping -> ok:true alive:true", r.get("ok") is True and r.get("result", {}).get("alive") is True, r)
    r = send_recv("set_info")
    check("set_info -> ok:true, 2 tracks, tempo 120",
          r.get("ok") is True and len(r["result"]["tracks"]) == 2
          and r["result"]["tempo"] == 120.0, str(r)[:200])
    r = send_recv("get_session_info")
    check("get_session_info alias -> ok:true",
          r.get("ok") is True and r["result"]["name"] == "Fake Set", str(r)[:200])
    r = send_recv("transport", {"action": "play"})
    check("transport play -> ok:true playing:true",
          r.get("ok") is True and r["result"]["playing"] is True, r)
    r = send_recv("transport", {"action": "stop"})
    check("transport stop -> ok:true playing:false",
          r.get("ok") is True and r["result"]["playing"] is False, r)
    r = send_recv("set_tempo", {"bpm": 128})
    check("set_tempo 128 -> ok:true tempo 128",
          r.get("ok") is True and r["result"]["tempo"] == 128.0, r)
    r = send_recv("fire_clip", {"track": 0, "clip": 0})
    check("fire_clip 0/0 -> ok:true fired:true",
          r.get("ok") is True and r["result"]["fired"] is True, r)
    r = send_recv("create_midi_clip", {"track": 1, "clip": 1, "length": 4.0,
                                       "notes": [{"pitch": 60, "start": 0.0, "duration": 1.0, "velocity": 100}]})
    check("create_midi_clip -> ok:true 1 note",
          r.get("ok") is True and r["result"]["notes"] == 1, r)
    r = send_recv("set_device_param", {"track": 0, "device": 0, "param": 0, "value": 0.9})
    check("set_device_param by index -> ok:true value 0.9",
          r.get("ok") is True and r["result"]["value"] == 0.9, r)
    r = send_recv("set_device_param", {"track": 0, "device_name": "Device 0",
                                       "param_name": "Param 1", "value": 0.25})
    check("set_device_param by name -> ok:true value 0.25",
          r.get("ok") is True and r["result"]["value"] == 0.25, r)
    r = send_recv("set_track_volume_pan", {"track": 0, "volume": 0.5, "pan": -0.5, "mute": True})
    check("set_track_volume_pan -> ok:true volume 0.5 mute true",
          r.get("ok") is True and r["result"]["volume"] == 0.5
          and r["result"]["mute"] is True, r)
    r = send_recv("add_track", {"type": "midi", "name": "New MIDI"})
    check("add_track midi -> ok:true name New MIDI",
          r.get("ok") is True and r["result"]["name"] == "New MIDI", r)

    # -- error paths: must be ok:false, NOT wrapped as success --------
    # (regression test: handlers returning _err() used to be wrapped
    #  as {"ok": true, "result": {"ok": false, ...}}.)
    r = send_recv("set_tempo", {"bpm": 5})
    check("set_tempo 5 -> ok:false tempo_out_of_range",
          r.get("ok") is False and r.get("error") == "tempo_out_of_range", r)
    r = send_recv("fire_clip", {"track": 0, "clip": 1})
    check("fire_clip empty slot -> ok:false no_clip",
          r.get("ok") is False and r.get("error") == "no_clip", r)
    r = send_recv("transport", {"action": "fastforward"})
    check("transport bad action -> ok:false unknown_action",
          r.get("ok") is False and r.get("error") == "unknown_action", r)
    r = send_recv("set_device_param", {"track": 0, "device_name": "Nope", "param": 0, "value": 1})
    check("set_device_param unknown device -> ok:false device_not_found",
          r.get("ok") is False and r.get("error") == "device_not_found", r)
    r = send_recv("nope_command")
    check("unknown command -> ok:false unknown_command",
          r.get("ok") is False and r.get("error") == "unknown_command", r)
    r = send_recv("add_track", {"type": "drums"})
    check("add_track bad type -> ok:false unknown_track_type",
          r.get("ok") is False and r.get("error") == "unknown_track_type", r)

    # -- gateway dispatch, incl. a LARGE reply (>64 KB, many recv()s) --
    sys.path.insert(0, MCP_DIR)
    import importlib
    server = importlib.import_module("billet_mcp_server")
    r = server._ableton_dispatch({}, "ableton_ping", {})
    check("gateway ableton_ping -> ok:true alive:true",
          r.get("ok") is True and r.get("result", {}).get("alive") is True, r)
    r = server._ableton_dispatch({}, "ableton_set_tempo", {"bpm": 100})
    check("gateway ableton_set_tempo -> ok:true tempo 100",
          r.get("ok") is True and r["result"]["tempo"] == 100.0, r)
    r = server._ableton_dispatch({}, "ableton_nope", {})
    check("gateway unknown ableton cmd -> ok:false unknown_command",
          r.get("ok") is False and r.get("error") == "unknown_command", r)
    # Big set: 40 tracks x 5 devices x 40 params — reply is far over
    # one 64 KB recv(). A single-recv gateway would truncate the JSON.
    big = FakeSong(n_tracks=40)
    for t in big.tracks:
        t.devices = [FakeDevice("Dev %d" % i, n_params=40) for i in range(5)]
    script._fake_song = big
    r = server._ableton_dispatch({}, "ableton_set_info", {})
    check("gateway big set_info (40 tracks) -> ok:true, complete JSON",
          r.get("ok") is True and len(r["result"]["tracks"]) == 40, str(r)[:150])
    script.disconnect()

    failed = [x for x in RESULTS if not x[1]]
    print("\n%d checks, %d passed, %d failed"
          % (len(RESULTS), len(RESULTS) - len(failed), len(failed)))
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
