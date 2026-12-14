#name=BilletMCPGateway
# Billet MCP Gateway — FL Studio device script (device_BilletMCPGateway.py)
#
# FL Studio MIDI Controller Scripting API — Python that runs INSIDE FL
# Studio only. FL has no external API, so this is the only way in.
#
# The first line above (#name=BilletMCPGateway) is REQUIRED — without it FL
# Studio does not recognise the script at all and it never appears in
# MIDI Settings > Controller type.
#
# How it works (the fl-studio-mcp pattern):
#   * The gateway (port 8001) writes one JSON command at a time to a
#     mailbox file:  %USERPROFILE%\.fl-studio-mcp\mailbox_in.json
#   * This script polls that file in OnIdle(), runs the command with the
#     FL Studio Python API (transport / mixer / channels / patterns /
#     playlist / tempo), and writes the result to
#     %USERPROFILE%\.fl-studio-mcp\mailbox_out.json
#   * The gateway reads the reply and matches it by request id. Every
#     reply is {"ok": true, ...} or
#     {"ok": false, "error": "...", "message": "..."}.
#
# Commands:
#   project_info     channels, patterns, playlist, mixer, tempo
#   transport        play / stop / record
#   set_tempo        set tempo (BPM)
#   mixer_set        mixer track volume / pan / mute / solo
#   create_pattern   jump to the next empty pattern, name it, set length
#                    (length needs FL with API v39+; older FL leaves the
#                    length alone and says so — the pattern is still made)
#   add_channel      ONLY if this FL build exposes
#                    channels.addOneChannel() (not in the public API as
#                    of FL 2026 — the script checks and says so honestly
#                    instead of crashing). If it is missing, add the
#                    channel by hand in FL (Channel Rack "+" button) and
#                    use the other tools to name/route it.
#   program_pattern  NOT handled here any more: the gateway stages notes
#                    straight into Billet_PianoRoll.pyscript (the piano
#                    roll interpreter has no file I/O, so a queue file
#                    cannot work). This command answers with that redirect.
#   export           NOT possible from a device script (the API has no
#                    render call) — returns an honest error telling the
#                    gateway to use FL's command-line render instead:
#                    FL64.exe /R<output.wav> /Ewav "<project.flp>"
#                    (FL must be CLOSED for the render — an open FL
#                    swallows the command and writes nothing).
#
# INSTALL (tower, once — the Billet MCP Suite installer does steps 1 and 4):
#   1. Copy this file to FL Studio's MIDI device scripts folder:
#        %USERPROFILE%\Documents\Image-Line\FL Studio\Settings\Hardware\BilletMCPGateway\
#      (folder name BilletMCPGateway, file device_BilletMCPGateway.py inside it).
#      If FL Studio's user data folder is elsewhere, use that path —
#      FL Studio > Options > File settings shows the user data folder.
#   2. Install loopMIDI (free, tobias-erichsen.de) and create a virtual
#      port named "FL MCP" (see bridges/flstudio/LOOPMIDI_SETUP.md).
#      Keep loopMIDI running — its ports only exist while it runs.
#   3. FL Studio > Options > MIDI settings: enable the "FL MCP" port,
#      set its Controller type to "BilletMCPGateway".
#   4. Restart FL Studio. The script creates the mailbox folder on load.
#
# API notes (verified 2026-12-09 against the Image-Line manual and the
# IL-Group API stubs — function names follow the FL Studio MIDI
# Controller Scripting API; a call missing on the installed FL version
# returns an honest error naming the function, never a fake success):
#   * patterns.findFirstNextEmptyPat takes FFNEP flags
#     (midi.FFNEP_FindFirst | midi.FFNEP_DontPromptName), NOT a pattern
#     number — and it SELECTS the pattern itself (returns None).
#   * mixer mute/solo are mixer.muteTrack(i, 1|0) /
#     mixer.soloTrack(i, 1|0). There is no unmuteTrack/unsoloTrack.
#   * patterns.setPatternLength exists only on very new FL (API v39) —
#     guarded with hasattr().
#
# Python: FL Studio's embedded Python 3. Stdlib only.

import json
import os

# FL Studio API modules — only available inside FL. Guarded so the file
# still compiles (py_compile) on a machine without FL.
try:
    import transport
    import mixer
    import channels
    import patterns
    import playlist
    import general
    import ui
    import device
    import midi
    _IN_FL = True
except ImportError:
    _IN_FL = False

# FFNEP flags for patterns.findFirstNextEmptyPat (midi module). Fallbacks
# are the documented values (FindFirst = 0, DontPromptName = 1 << 1).
try:
    _FFNEP_FLAGS = midi.FFNEP_FindFirst | midi.FFNEP_DontPromptName
except Exception:
    _FFNEP_FLAGS = 0 | (1 << 1)

MAILBOX_DIR = os.path.join(os.path.expanduser("~"), ".fl-studio-mcp")
MAILBOX_IN = os.path.join(MAILBOX_DIR, "mailbox_in.json")
MAILBOX_OUT = os.path.join(MAILBOX_DIR, "mailbox_out.json")

# ---------------------------------------------------------------------------
# FL Studio device-script entry points (required names)
# ---------------------------------------------------------------------------

def OnInit():
    if _IN_FL:
        try:
            os.makedirs(MAILBOX_DIR, exist_ok=True)
        except OSError:
            pass
        device.setHasMeters(False)
        device.setName("BilletMCPGateway")

def OnDeinit():
    pass

def OnMidiMsg(event):
    # No MIDI input handling needed — commands arrive via the mailbox.
    # (The virtual MIDI port exists so FL loads this script at all.)
    event.handled = False

def OnIdle():
    if not _IN_FL:
        return
    if not os.path.isfile(MAILBOX_IN):
        return
    try:
        with open(MAILBOX_IN, "r", encoding="utf-8") as fh:
            request = json.load(fh)
    except (OSError, ValueError):
        return
    # Consume the request first so a crash cannot re-run it.
    try:
        os.remove(MAILBOX_IN)
    except OSError:
        pass
    result = _execute(request)
    try:
        with open(MAILBOX_OUT, "w", encoding="utf-8") as fh:
            json.dump(result, fh)
    except OSError:
        pass

# ---------------------------------------------------------------------------
# Commands
# ---------------------------------------------------------------------------

def _err(code, message):
    return {"ok": False, "error": code, "message": message}

def _safe(fn, default=None):
    """One info field that must never kill a whole report."""
    try:
        return fn()
    except Exception:
        return default

def _execute(request):
    command = request.get("command", "")
    params = request.get("params") or {}
    req_id = request.get("id")
    handler = _COMMANDS.get(command)
    if handler is None:
        out = _err("unknown_command", "Unknown FL Studio command: %r" % command)
    else:
        try:
            out = {"ok": True, "command": command, "result": handler(params)}
        except AttributeError as exc:
            # A missing API function on this FL version — honest, named error.
            out = _err("api_missing",
                       "FL Studio API function missing on this version (%s). "
                       "Command %r was NOT run." % (exc, command))
        except Exception as exc:
            out = _err("command_failed",
                       "FL Studio command %r failed: %s" % (command, exc))
    if req_id is not None:
        out["id"] = req_id
    return out

def _project_info(params):
    chs = []
    for i in range(_safe(channels.channelCount, 0) or 0):
        chs.append({
            "index": i,
            "name": _safe(lambda i=i: channels.getChannelName(i)),
            "muted": _safe(lambda i=i: channels.isChannelMuted(i)),
            "solo": _safe(lambda i=i: channels.isChannelSolo(i)),
            "volume": _safe(lambda i=i: channels.getChannelVolume(i)),
            "pan": _safe(lambda i=i: channels.getChannelPan(i)),
        })
    return {
        "tempo": _safe(transport.getTempo),
        "playing": _safe(transport.isPlaying),
        "recording": _safe(transport.isRecording),
        "pattern": _safe(patterns.patternNumber),
        "pattern_name": _safe(
            lambda: patterns.getPatternName(patterns.patternNumber())),
        "song_position": _safe(transport.getSongPos),
        "channels": chs,
        "mixer_tracks": _safe(mixer.trackCount),
    }

def _transport(params):
    action = params.get("action", "")
    if action == "play":
        transport.start()
    elif action == "stop":
        transport.stop()
    elif action == "record":
        transport.record()
    else:
        return _err("unknown_action",
                    "transport action must be play | stop | record, got %r" % action)
    return {"playing": transport.isPlaying(),
            "recording": transport.isRecording()}

def _set_tempo(params):
    bpm = float(params["bpm"])
    if not 20.0 <= bpm <= 999.0:
        return _err("tempo_out_of_range", "BPM must be 20-999, got %s" % bpm)
    transport.setTempo(bpm)
    return {"tempo": transport.getTempo()}

def _mixer_set(params):
    track = int(params["track"])
    if "volume" in params:
        mixer.setTrackVolume(track, float(params["volume"]))
    if "pan" in params:
        mixer.setTrackPan(track, float(params["pan"]))
    if "mute" in params:
        # mixer.muteTrack(index, value): 1 = mute, 0 = unmute.
        # There is no mixer.unmuteTrack().
        mixer.muteTrack(track, 1 if bool(params["mute"]) else 0)
    if "solo" in params:
        # mixer.soloTrack(index, value): 1 = solo, 0 = unsolo.
        # There is no mixer.unsoloTrack().
        mixer.soloTrack(track, 1 if bool(params["solo"]) else 0)
    return {
        "track": track,
        "volume": _safe(lambda: mixer.getTrackVolume(track)),
        "pan": _safe(lambda: mixer.getTrackPan(track)),
        "muted": _safe(lambda: mixer.isTrackMuted(track)),
        "solo": _safe(lambda: mixer.isTrackSolo(track)),
    }

def _create_pattern(params):
    # findFirstNextEmptyPat SELECTS the first empty pattern (it returns
    # None). Flags: FindFirst | DontPromptName — never a pattern number.
    patterns.findFirstNextEmptyPat(_FFNEP_FLAGS)
    number = patterns.patternNumber()
    if params.get("name"):
        patterns.setPatternName(number, params["name"])
    length_note = None
    if params.get("length"):
        # patterns.setPatternLength exists only on very new FL (API v39).
        # Older FL: the pattern is still created and named; the length
        # stays default and Fast sets it in FL.
        set_len = getattr(patterns, "setPatternLength", None)
        if set_len is not None:
            set_len(number, int(params["length"]))
        else:
            length_note = ("Pattern length could not be set from a script "
                           "on this FL version (patterns.setPatternLength "
                           "is missing) — set it in FL. Pattern was still "
                           "created and named.")
    result = {"pattern": number,
              "name": patterns.getPatternName(number)}
    if length_note:
        result["length_not_set"] = length_note
    return result

def _add_channel(params):
    # HONEST LIMIT: the public MIDI Controller Scripting API has no call
    # to add a channel (no channels.addOneChannel in the Image-Line
    # manual or the API stubs). If a future FL adds one, use it;
    # otherwise say so and give the one manual step.
    add_one = getattr(channels, "addOneChannel", None)
    if add_one is None:
        return _err(
            "add_channel_not_supported",
            "FL Studio's scripting API cannot add a channel — there is no "
            "channels.addOneChannel() in the public API. Add it by hand in "
            "FL: Channel Rack '+' button (or right-click > Insert), pick "
            "the instrument, then Muse can rename it and set its mixer "
            "routing with the other tools. Nothing was added.")
    add_one()
    index = channels.channelCount() - 1
    if params.get("name"):
        channels.setChannelName(index, params["name"])
    result = {"channel": index,
              "name": channels.getChannelName(index)}
    if params.get("preset"):
        result["preset_not_loaded"] = (
            "A plugin preset path cannot be loaded from a device script — "
            "pick the instrument/preset in FL on channel %d." % index)
    return result

def _program_pattern(params):
    # Piano-roll notes are NOT handled by this device script any more.
    # The piano roll interpreter has no file I/O, so a queue file cannot
    # work — the gateway stages the notes straight into
    # Billet_PianoRoll.pyscript (embedded note data) and Fast applies
    # them with one click in FL (Tools > Scripts > Billet PianoRoll).
    return _err(
        "program_pattern_moved",
        "program_pattern is handled by the gateway now, not this script: "
        "the gateway writes the notes into Billet_PianoRoll.pyscript and "
        "Fast applies them with one click in FL (Tools > Scripts > "
        "Billet PianoRoll). This device script cannot write piano-roll "
        "notes and cannot read a queue file.")

def _export(params):
    # HONEST LIMIT: the MIDI Controller Scripting API has no render/export
    # call. Export is done by the gateway with FL Studio's command-line
    # render on the saved project — never by pretending this script
    # rendered anything. FL must be CLOSED for the render: an open FL
    # swallows the command (exit 0, no file written).
    return _err(
        "export_not_supported_in_script",
        "FL Studio device scripts cannot render audio — the scripting API "
        "has no export call. Save the project in FL, close FL, then the "
        "gateway renders it with: FL64.exe /R\"%s\" /Ewav "
        "\"<project.flp>\"" % params.get("output", "<output.wav>"))

_COMMANDS = {
    "project_info": _project_info,
    "transport": _transport,
    "set_tempo": _set_tempo,
    "mixer_set": _mixer_set,
    "create_pattern": _create_pattern,
    "add_channel": _add_channel,
    "program_pattern": _program_pattern,
    "export": _export,
}
