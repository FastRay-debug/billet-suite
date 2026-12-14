# OBS Studio — setup (WebSocket server, once, on the tower)

**OBS is a tower app.** The gateway talks to it over the official
obs-websocket v5 protocol, built into OBS 28+. No plug-in, no panel,
no add-on needed in OBS.

## Honest limits (read first)

- **Nothing works without OBS open** and the WebSocket server enabled.
  Every gateway OBS tool returns `ok:false` with the setup step until
  then — never a fake success.
- **OBS records and streams; it does not edit video.** No cutting,
  no timeline, no colour grade — that is Studio's job.
- **No control of OBS plug-in dialogs** from the gateway.
- The WebSocket server listens on **127.0.0.1 only** (localhost).
  The gateway is the only thing that connects to it. Do not bind it
  to 0.0.0.0 or expose port 4455 to the network.

## What Fast needs to do (about 5 minutes, once)

### 1. Install OBS Studio (if it is not on the tower yet)

Tick **OBS Studio** in the Billet MCP Suite installer — it downloads OBS
from the official source (winget `OBSProject.OBSStudio`,
https://obsproject.com/download) only if OBS is missing, and skips
it if OBS is already there. No internet? Download it yourself from
https://obsproject.com/download and install it, then continue below.

### 2. Enable the WebSocket server in OBS

1. Open **OBS Studio**.
2. Menu: **Tools > WebSocket Server Settings**.
3. Tick **Enable WebSocket server**.
4. **Server Port: 4455** (the default).
5. Tick **Enable Authentication** and set a **password**.
   Pick a strong one — this password lets anything on the tower
   control OBS (start/stop recording and streaming, switch scenes).
6. Click **Apply**, then **OK**.
7. If OBS asks, restart OBS so the server picks up the change.

### 3. Give the password to the gateway — nothing to do (v0.6.3)

The gateway reads the password straight out of OBS's own config file
(`%APPDATA%\obs-studio\plugin_config\obs-websocket\config.json`) —
setting it in OBS in step 2 is enough. There is nothing else to set.

If OBS's config cannot be read, the gateway falls back to (in order):
`OBS_WS_PASSWORD` in the environment, then the tower-only credentials
file the tray writes (tray: right-click the tray icon > Passwords /
Connections > Set OBS password). Set the SAME password in OBS either
way. **Never paste the password into chat, and never put it in any
file in this repo.** Turning auth on or off is an OBS setting, not a
gateway call — the gateway never turns auth off by itself.

`obs_status` reports which source the password came from
(`password_source`: `obs_config` / `env:OBS_WS_PASSWORD` /
`credentials_file` / `none`) — the value itself is never shown.

### 4. Check it

From the gateway folder on the tower:

```powershell
python bridges\obs\obs_client.py
```

then type:

```json
{"command": "status"}
```

You should get `ok: true`, the OBS version, and your scene list.
Or ask Muse: `obs_status` — it reports what was checked.

## What the gateway can do (once set up)

| Tool | What it does |
|---|---|
| `obs_status` | OBS found? WebSocket up? Auth OK? Version? Scenes? |
| `obs_get_version` | OBS Studio + obs-websocket versions |
| `obs_scene_list` | Scenes + the current program scene |
| `obs_set_scene` | Switch the program scene (params: `scene`) |
| `obs_get_source_list` | Sources in a scene (params: `scene`, optional) |
| `obs_record` | Record: `start` / `stop` / `toggle` |
| `obs_stream` | Stream: `start` / `stop` / `toggle` |
| `obs_stats` | Bitrate, FPS, dropped frames, record/stream state |
| `obs_set_source_filter_enabled` | Enable/disable a filter on a source |
| `obs_set_current_transition` | Set the current scene transition |
| `obs_replay_buffer` | Replay buffer: `start` / `stop` / `save` |

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `obs_not_connected` | OBS is not open, or the WebSocket server is off — open OBS, check Tools > WebSocket Server Settings |
| `obs_password_missing` | OBS wants a password but none was found — checked OBS_WS_PASSWORD env, OBS's own config file, and the tower credentials file. Set the password in OBS (step 2) so the gateway can read it, or set it in the tray (Passwords / Connections) |
| `obs_auth_failed` | Wrong password — the password must match the one in OBS (Tools > WebSocket Server Settings); restart OBS after changing WebSocket settings. `obs_status` lists the sources tried (names only) |
| `obs_request_error` on `set_scene` / filters | Scene / source / filter name does not exist — check the exact name with `obs_scene_list` / `obs_get_source_list` |
| Stream start fails | No stream key / service set in OBS — set it in OBS > Settings > Stream first; the gateway cannot do that for you |
| Record start fails | No recording path set, or the drive is full — OBS > Settings > Output |

## Sources

- obs-websocket v5 protocol: https://github.com/obsproject/obs-websocket
- OBS downloads: https://obsproject.com/download
