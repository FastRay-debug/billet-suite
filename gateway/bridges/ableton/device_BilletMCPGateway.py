# Billet MCP Gateway — Ableton Live Remote Script (BilletMCPGateway)
#
# A real MIDI Remote Script for Ableton Live (Live 11 / 12, any edition —
# Standard and Suite both load Remote Scripts; Max for Live is NOT needed).
#
# What it does:
#   Opens a localhost TCP socket on 127.0.0.1:9878 and speaks newline-
#   delimited JSON. The Billet MCP Gateway (port 8001) is the only
#   caller. One JSON object per line in, one JSON object per line out.
#
#   {"command": "transport", "params": {"action": "play"}}
#   -> {"ok": true, "command": "transport", "result": {"playing": true}}
#
#   Any failure returns {"ok": false, "error": "...", "message": "..."} —
#   never fake success, never invented set data.
#
# Commands (Live API: song, tracks, clips, devices):
#   ping              liveness check — no Live Set needed
#   set_info            open Live Set: tracks, clips, tempo, devices
#   get_session_info    same data as set_info (alias — the gateway tool
#                       ableton_get_session_info calls this)
#   transport           play / stop / record
#   fire_clip           fire a Session View clip (track, clip indexes)
#   set_tempo           set tempo in BPM
#   create_midi_clip    create a MIDI clip with notes on a track/slot
#   set_device_param    set a device parameter by name or index
#   set_track_volume_pan  set a track's volume (0-1) and/or pan (-1..1)
#   add_track           add an audio or MIDI track
#
# INSTALL (tower, once):
#   1. Copy this file AND the folder that contains it into:
#        %USERPROFILE%\Documents\Ableton\User Library\Remote Scripts\BilletMCPGateway\
#      The folder must be named BilletMCPGateway and must contain this file
#      named device_BilletMCPGateway.py (Live loads Remote Scripts by folder).
#      (If the User Library lives elsewhere, use that path — Live >
#      Preferences > Library shows the User Library location.)
#   2. Live > Preferences > Link, Tempo & MIDI > Control Surface:
#      pick "BilletMCPGateway". Input/Output: None (it is a socket, not MIDI).
#   3. Restart Live. The script starts its socket when Live loads it.
#      It listens on 127.0.0.1:9878 ONLY — never the network.
#      (9877 is Blender's socket — Billet assigns Ableton 9878.)
#
# THREADING — important: the Live API may only be touched from Live's
# main thread. The socket runs on its own thread and only queues
# commands; a scheduled callback (ControlSurface.schedule_message)
# drains the queue on the main thread and writes the replies.
#
# Python: Live's bundled Python 3 (Live 11/12). Stdlib only.

from __future__ import absolute_import, print_function, unicode_literals

import json
import socket
import threading

try:
    import Live
    from _Framework.ControlSurface import ControlSurface
except ImportError:  # loaded outside Live (syntax check on Linux) — stub only
    Live = None
    ControlSurface = object

BILLET_HOST = "127.0.0.1"
BILLET_PORT = 9878


def _err(code, message):
    return {"ok": False, "error": code, "message": message}


def _clip_info(clip_slot):
    if clip_slot is None or not clip_slot.has_clip:
        return None
    clip = clip_slot.clip
    return {
        "name": clip.name,
        "length": clip.length,
        "is_playing": clip.is_playing,
        "is_recording": clip.is_recording,
    }


def _device_info(device):
    params = []
    for p in device.parameters:
        try:
            params.append({"name": p.name, "value": p.value,
                           "min": p.min, "max": p.max})
        except Exception:
            pass
    return {"name": device.name, "class_name": device.class_name,
            "parameters": params}


def _track_info(track):
    return {
        "name": track.name,
        "is_midi": track.has_midi_input,
        "is_audio": track.has_audio_input,
        "volume": track.mixer_device.volume.value,
        "pan": track.mixer_device.panning.value,
        "mute": track.mute,
        "solo": track.solo,
        "arm": track.arm,
        "clip_slots": [_clip_info(s) for s in track.clip_slots],
        "devices": [_device_info(d) for d in track.devices],
    }


class BilletMCPGateway(ControlSurface):
    """Remote Script: socket server on 127.0.0.1:9878, JSON in/out."""

    def __init__(self, c_instance):
        super(BilletMCPGateway, self).__init__(c_instance)
        self._queue = []          # (request_dict, connection) — socket thread writes
        self._queue_lock = threading.Lock()
        self._running = True
        self._server = None
        self._thread = None
        self.log_message("BilletMCPGateway: starting socket on %s:%d"
                         % (BILLET_HOST, BILLET_PORT))
        self._start_server()
        # Drain the queue on Live's main thread, every 50 ms.
        self.schedule_message(1, self._drain_queue)

    # -- socket server (own thread — NEVER touches the Live API here) -----
    def _start_server(self):
        try:
            self._server = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            self._server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            self._server.bind((BILLET_HOST, BILLET_PORT))
            self._server.listen(4)
            self._server.settimeout(0.5)
        except OSError as exc:
            self.log_message("BilletMCPGateway: socket bind failed: %s" % exc)
            self._server = None
            return
        self._thread = threading.Thread(target=self._accept_loop, daemon=True)
        self._thread.start()

    def _accept_loop(self):
        while self._running and self._server is not None:
            try:
                conn, _addr = self._server.accept()
            except socket.timeout:
                continue
            except OSError:
                break
            threading.Thread(target=self._handle_conn, args=(conn,),
                             daemon=True).start()

    def _handle_conn(self, conn):
        buf = b""
        try:
            conn.settimeout(30)
            while self._running:
                chunk = conn.recv(4096)
                if not chunk:
                    break
                buf += chunk
                while b"\n" in buf:
                    line, buf = buf.split(b"\n", 1)
                    line = line.strip()
                    if not line:
                        continue
                    try:
                        request = json.loads(line.decode("utf-8"))
                    except (ValueError, UnicodeDecodeError) as exc:
                        self._reply(conn, _err("bad_json", str(exc)))
                        continue
                    with self._queue_lock:
                        self._queue.append((request, conn))
        except OSError:
            pass
        finally:
            try:
                conn.close()
            except OSError:
                pass

    @staticmethod
    def _reply(conn, payload):
        try:
            conn.sendall((json.dumps(payload) + "\n").encode("utf-8"))
        except OSError:
            pass

    # -- main-thread drain --------------------------------------------------
    def _drain_queue(self):
        if not self._running:
            return
        with self._queue_lock:
            pending, self._queue = self._queue, []
        for request, conn in pending:
            self._reply(conn, self._execute(request))
        self.schedule_message(1, self._drain_queue)

    # -- commands (main thread ONLY — safe to touch the Live API) ----------
    def _execute(self, request):
        command = request.get("command", "")
        params = request.get("params") or {}
        handler = getattr(self, "_cmd_" + command, None)
        if handler is None:
            return _err("unknown_command",
                        "Unknown Ableton command: %r" % command)
        try:
            result = handler(params)
        except Exception as exc:
            return _err("command_failed",
                        "Ableton command %r failed: %s" % (command, exc))
        # Handlers return _err(...) dicts for honest failures (no clip,
        # tempo out of range, device not found, ...). Pass those through
        # as ok:false — never wrap an error as a successful result.
        if isinstance(result, dict) and result.get("ok") is False:
            return result
        return {"ok": True, "command": command, "result": result}

    def _song(self):
        song = self.song()
        if song is None:
            raise RuntimeError("No Live Set is open")
        return song

    def _cmd_ping(self, params):
        return {"alive": True, "script": "BilletMCPGateway", "port": BILLET_PORT}

    def _cmd_set_info(self, params):
        return self._session_info()

    def _cmd_get_session_info(self, params):
        return self._session_info()

    def _session_info(self):
        song = self._song()
        return {
            "name": song.name,
            "tempo": song.tempo,
            "time_signature": [song.signature_numerator,
                               song.signature_denominator],
            "is_playing": song.is_playing,
            "is_recording": song.record_mode,
            "tracks": [_track_info(t) for t in song.tracks],
            "return_tracks": [t.name for t in song.return_tracks],
            "master_volume": song.master_track.mixer_device.volume.value,
            "scenes": [s.name for s in song.scenes],
        }

    def _cmd_transport(self, params):
        song = self._song()
        action = params.get("action", "")
        if action == "play":
            song.start_playing()
        elif action == "stop":
            song.stop_playing()
        elif action == "record":
            song.record_mode = True
            song.start_playing()
        else:
            return _err("unknown_action",
                        "transport action must be play | stop | record, got %r"
                        % action)
        return {"playing": song.is_playing, "recording": song.record_mode}

    def _cmd_fire_clip(self, params):
        song = self._song()
        track = song.tracks[int(params["track"])]
        slot = track.clip_slots[int(params["clip"])]
        if not slot.has_clip:
            return _err("no_clip", "No clip in track %s slot %s"
                        % (params["track"], params["clip"]))
        slot.fire()
        return {"track": int(params["track"]), "clip": int(params["clip"]),
                "fired": True}

    def _cmd_set_tempo(self, params):
        song = self._song()
        bpm = float(params["bpm"])
        if not 20.0 <= bpm <= 999.0:
            return _err("tempo_out_of_range", "BPM must be 20-999, got %s" % bpm)
        song.tempo = bpm
        return {"tempo": song.tempo}

    def _cmd_create_midi_clip(self, params):
        song = self._song()
        track = song.tracks[int(params["track"])]
        slot_index = int(params["clip"])
        slot = track.clip_slots[slot_index]
        if slot.has_clip:
            slot.delete_clip()
        length = float(params.get("length", 4.0))  # beats
        slot.create_clip(length)
        clip = slot.clip
        for note in params.get("notes", []):
            # note: {"pitch": 60, "start": 0.0, "duration": 1.0, "velocity": 100}
            clip.add_new_notes((
                (int(note["pitch"]), float(note["start"]),
                 float(note["duration"]), int(note.get("velocity", 100)), False),
            ))
        return {"track": int(params["track"]), "clip": slot_index,
                "length": length,
                "notes": len(params.get("notes", []))}

    def _cmd_set_device_param(self, params):
        song = self._song()
        track = song.tracks[int(params["track"])]
        device = None
        if "device" in params:
            device = track.devices[int(params["device"])]
        elif "device_name" in params:
            for d in track.devices:
                if d.name == params["device_name"]:
                    device = d
                    break
            if device is None:
                return _err("device_not_found",
                            "No device named %r on track %s"
                            % (params["device_name"], params["track"]))
        else:
            return _err("missing_param", "set_device_param needs device or device_name")
        param = None
        if "param" in params:
            param = device.parameters[int(params["param"])]
        elif "param_name" in params:
            for p in device.parameters:
                if p.name == params["param_name"]:
                    param = p
                    break
            if param is None:
                return _err("param_not_found",
                            "No parameter named %r on device %r"
                            % (params["param_name"], device.name))
        else:
            return _err("missing_param", "set_device_param needs param or param_name")
        value = float(params["value"])
        param.value = max(param.min, min(param.max, value))
        return {"device": device.name, "param": param.name,
                "value": param.value}

    def _cmd_set_track_volume_pan(self, params):
        song = self._song()
        track = song.tracks[int(params["track"])]
        mixer = track.mixer_device
        if "volume" in params:
            mixer.volume.value = max(0.0, min(1.0, float(params["volume"])))
        if "pan" in params:
            mixer.panning.value = max(-1.0, min(1.0, float(params["pan"])))
        if "mute" in params:
            track.mute = bool(params["mute"])
        if "solo" in params:
            track.solo = bool(params["solo"])
        return {"track": track.name, "volume": mixer.volume.value,
                "pan": mixer.panning.value, "mute": track.mute,
                "solo": track.solo}

    def _cmd_add_track(self, params):
        song = self._song()
        kind = params.get("type", "midi")  # midi | audio
        index = int(params.get("index", len(song.tracks)))
        if kind == "midi":
            song.create_midi_track(index)
        elif kind == "audio":
            song.create_audio_track(index)
        else:
            return _err("unknown_track_type",
                        "add_track type must be midi | audio, got %r" % kind)
        track = song.tracks[index]
        if params.get("name"):
            track.name = params["name"]
        return {"index": index, "name": track.name, "type": kind}

    def disconnect(self):
        self._running = False
        if self._server is not None:
            try:
                self._server.close()
            except OSError:
                pass
        super(BilletMCPGateway, self).disconnect()
