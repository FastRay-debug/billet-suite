# Ableton Live — Billet Remote Script setup

**One-time setup on the tower. The installer already copied the script
into Live's Remote Scripts folder — one setting left inside Live.**

The Billet Remote Script is a real Ableton MIDI Remote Script
(`device_BilletMCPGateway.py`). It opens a localhost socket on
`127.0.0.1:9878` and speaks newline-delimited JSON to the Billet MCP
Pro gateway (port 8001). No Max for Live needed — any edition of Live
11 / 12 (Standard or Suite) loads Remote Scripts.

## What Fast needs to do (about 2 minutes, once)

### 1. Pick the control surface in Live

1. Open Ableton Live.
2. **Preferences > Link, Tempo & MIDI** (Live 11: Preferences >
   Link/MIDI).
3. Under **Control Surface**, pick **BilletMCPGateway**.
4. **Input / Output: None** (it is a socket, not MIDI).
5. Close Preferences and **restart Live**.

The script starts its socket when Live loads it. Nothing else to
enable — no port to open, no account, no download.

> If `BilletMCPGateway` is not in the Control Surface list, the script
> is not in the right folder. It must be at:
> `%USERPROFILE%\Documents\Ableton\User Library\Remote Scripts\BilletMCPGateway\device_BilletMCPGateway.py`
> (folder named `BilletMCPGateway`, file named `device_BilletMCPGateway.py`).
> If your User Library lives elsewhere, Live > Preferences > Library
> shows where — copy the `BilletMCPGateway` folder there instead. Or
> re-run the installer with Ableton Live ticked.

### 2. Test it

From the gateway, run `ableton_ping` — expect `{"ok": true,
"alive": true}`. Then `ableton_get_session_info` with a Live Set open.

## What the gateway can do (once set up)

| Tool | What it does |
|---|---|
| `ableton_ping` | Is the script loaded? (No Live Set needed.) |
| `ableton_get_session_info` / `ableton_set_info` | Open Set: tracks, clips, tempo, devices, scenes |
| `ableton_transport` | Play / stop / record |
| `ableton_fire_clip` | Fire a Session View clip (track, clip) |
| `ableton_set_tempo` | Set tempo in BPM (20–999) |
| `ableton_create_midi_clip` | Create a MIDI clip with notes |
| `ableton_set_device_param` | Set a device parameter by name or index |
| `ableton_set_track_volume_pan` | Volume (0–1), pan (−1..1), mute, solo |
| `ableton_add_track` | Add an audio or MIDI track |

## Honest limits

- **Nothing without Live open and the script picked.** Close Live
  and the gateway reports `ableton_bridge_not_running` — it never
  invents set data.
- **No audio streaming to Muse.** The script is control + set data,
  not an audio pipe.
- **Localhost only.** The socket binds `127.0.0.1:9878` — the gateway
  on the same tower. Nothing on the network can reach it.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `ableton_bridge_not_running` | Live is not open, or BilletMCPGateway is not picked as a control surface — redo step 1 |
| `BilletMCPGateway` missing from the list | Script folder wrong — check the path in step 1 |
| `unknown_command` | Gateway tool newer than the installed script — re-run the installer with Ableton Live ticked |
| A tool returns `ok: false` with a named error | That is the script telling the truth (no clip in the slot, tempo out of range, device not found) — read the `error` + `message` fields |
