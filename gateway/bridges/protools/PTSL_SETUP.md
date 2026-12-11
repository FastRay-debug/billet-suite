# Pro Tools — PTSL Setup (Avid signup + certificate)

**One-time setup on the tower. Free. No payment, no Avid account login
needed in Muse — Fast does the signup once, installs the certificate,
and the gateway talks to Pro Tools after that.**

Pro Tools has the only real official scripting SDK of any DAW here:
**PTSL (Pro Tools Scripting SDK)** — gRPC on `127.0.0.1:31416`,
159 commands (PTSL 2026), all Pro Tools tiers including Intro, since
Pro Tools 2022.9 / 2022.12.

## What Fast needs to do (about 15 minutes, once)

### 1. Check the Pro Tools version on the tower

Open Pro Tools → **Help > About Pro Tools**. PTSL needs **2022.9 or
later** (2022.12 for the full command set). Any tier works — Intro,
Artist, Studio, Ultimate.

> If Pro Tools is older than 2022.9, update it first (Avid Link) — PTSL
> does not exist on older versions.

### 2. Free Avid developer signup

1. Go to **https://developer.avid.com/scripting** in a browser.
2. Create a free Avid developer account (email + password — Fast's own,
   Muse never asks for it).
3. Accept the PTSL developer terms.
4. Download the **Pro Tools Scripting SDK** — it contains:
   - `ptsl.proto` — the gRPC service definition (159 commands)
   - the developer **certificate + private key** for the gRPC connection
   - documentation for every command

### 3. Install the certificate on the tower

PTSL uses mutual TLS: Pro Tools will only talk to a client that presents
the Avid developer certificate. Put the files where the bridge looks for
them (first match wins):

| File | Location |
|---|---|
| `client.crt` (certificate) | `%USERPROFILE%\.avid\ptsl\client.crt` |
| `client.key` (private key) | `%USERPROFILE%\.avid\ptsl\client.key` |

Or set the environment variable `BILLET_PTSL_CERT` to the certificate
path. **Never copy the certificate or key into this repo, into chat,
or into a log.** The bridge reports only whether a certificate file
exists — never its contents.

### 4. Install grpcio + generate the PTSL stubs

In the tower Python the gateway uses (the same Python that runs
`billet_mcp_server.py`):

```powershell
pip install grpcio grpcio-tools
```

Then generate the Python stubs from the SDK's `ptsl.proto`:

```powershell
cd C:\path\to\ptsl-sdk
python -m grpc_tools.protoc -I. --python_out=. --grpc_python_out=. ptsl.proto
```

Copy the generated files into the bridge folder so the bridge can find
them:

```
%LOCALAPPDATA%\Billet Audio Works\MCP\bridges\protools\ptsl\
    ptsl_pb2.py
    ptsl_pb2_grpc.py
```

(`ptsl.proto` / `ptsl_pb2*.py` are Avid's files — they live on the tower
only, never in this repo.)

### 5. Open Pro Tools and test

1. Open Pro Tools on the tower (any session, or none — PTSL answers
   session queries once a session is open).
2. The PTSL gRPC server starts with Pro Tools and listens on
   `127.0.0.1:31416`. No setting to enable — if Pro Tools is open,
   it is listening.
3. From the gateway folder, test the bridge:

```powershell
echo '{"command": "probe"}' | python bridges\protools\billet_ptsl_bridge.py
```

Expected: `"ok": true` with four checks (grpcio, stubs, certificate,
port 31416). Any `"ok": false` tells you exactly which step is missing.

Then:

```powershell
echo '{"command": "session_info"}' | python bridges\protools\billet_ptsl_bridge.py
```

## What the bridge can do (once set up)

| Command | What it does |
|---|---|
| `session_info` | Open session: name, path, sample rate, bit depth, tempo, timecode rate, length, tracks, clips |
| `open_session` | Open a `.ptx` session by path |
| `close_session` | Close the session (optional `save_first`) |
| `save_session` | Save the session |
| `create_track` | Create audio / MIDI / aux / master track(s) |
| `delete_track` | Delete track(s) by name |
| `import_audio` | Import audio files into the session |
| `set_track` | Volume / pan / mute / solo / record-arm on a track |
| `transport` | Play / stop / record |
| `get_playback_state` | Is it playing? Recording? Where is the playhead? |
| `add_memory_location` | Add a marker / memory location at a timecode |
| `timeline_edit` | Cut / copy / paste at a timecode |
| `export_stems` | Export stems (mix, instrumental, acapella, TV mix) |
| `bounce_mix` | Bounce the mix to a file |

Gateway tools for these: `protools_*` in `daw_obs_spotify_comfy_tools.json`
(plus the 7 already in `tools.json`).

## What Pro Tools / PTSL CANNOT do — honest limits

- **Deep parameter editing for every AAX plug-in.** PTSL covers
  session / timeline / transport / export — it does not expose every
  knob of every third-party AAX plug-in. Plug-in shootouts in Pro Tools
  are limited to what PTSL exposes; LUNA's `luna_plugin_shootout` is
  the richer plug-in comparison path.
- **Nothing without Pro Tools open.** The PTSL server runs inside Pro
  Tools. Close Pro Tools and the bridge reports `ptsl_not_connected`
  — it never invents session data.
- **No audio streaming to Muse.** PTSL is control + session data, not
  an audio pipe. Muse cannot hear the session through PTSL.
- **Certificate expiry.** Avid developer certificates can expire —
  if calls start failing with a TLS error, re-download the certificate
  from developer.avid.com and replace the two files in step 3.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `ptsl_not_installed` (grpcio) | `pip install grpcio` in the gateway's Python |
| `ptsl_not_installed` (stubs) | Generate `ptsl_pb2*.py` from the SDK (step 4) |
| `ptsl_certificate_missing` | Certificate not in `%USERPROFILE%\.avid\ptsl\` — redo step 3 |
| `ptsl_not_connected` | Pro Tools is not open, or is older than 2022.9 |
| `ptsl_rpc_missing` | Installed PTSL version renamed a command — fix the `_RPC` table in `billet_ptsl_bridge.py` against the SDK's `ptsl.proto`, do not guess |
| TLS / handshake error | Certificate expired or wrong key — re-download from Avid |

## Sources

- Avid developer portal: https://developer.avid.com/scripting
- PTSL: gRPC `127.0.0.1:31416`, 159 commands (PTSL 2026), all tiers
  incl. Intro, since 2022.9/2022.12
- Community reference: `ptsl-mcp-server` (same PTSL surface)
