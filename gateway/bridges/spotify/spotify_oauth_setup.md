# Spotify — OAuth setup (developer app + one-time login on the tower)

**Spotify is a cloud API, not a tower app.** The gateway calls
`https://api.spotify.com/v1` over the internet with an OAuth token.
The token lives **only on the tower** — never in this repo, never in
chat, never in a log.

## Honest limits (read first)

- **Playback control requires Spotify Premium + an active device.**
  Free accounts can search, read the library and manage playlists —
  they cannot start playback through the API. If Fast is on Free,
  `spotify_playback`, `spotify_seek`, `spotify_set_volume` and
  `spotify_queue` will fail with an honest "Premium required" error.
- **The gateway cannot play audio itself.** It tells Spotify *which
  device* to play on (the tower's Spotify app, Fast's phone, a speaker).
  If no device is active, playback fails until Fast opens Spotify on
  some device and presses play once.
- **No offline use.** No internet, no Spotify tools.
- **Tokens expire.** The access token lasts 1 hour; the gateway refreshes
  it automatically from the refresh token stored on the tower.

## What Fast needs to do (about 10 minutes, once)

### 1. Create a Spotify developer app

1. Go to **https://developer.spotify.com/dashboard** and log in with
   Fast's Spotify account (his own login — Muse never asks for it).
2. **Create app** — name it e.g. `Billet MCP Gateway`, description
   "Billet Audio Works — tower gateway".
3. In the app settings, add this **Redirect URI** (exactly):
   ```
   http://127.0.0.1:8888/callback
   ```
   (A localhost loopback — the OAuth login happens in a browser on the
   tower, and Spotify redirects back to the tower. Nothing leaves the
   tower except the login itself.)
4. Copy the **Client ID** and **Client Secret** from the app page.
   Store them on the tower only, e.g. in
   `%LOCALAPPDATA%\Billet Audio Works\MCP\spotify-credentials.json`
   (user-only ACL). **Never paste them into chat or this repo.**

### 2. One-time OAuth login on the tower

Run the gateway's Spotify auth helper on the tower (it is part of the
gateway install; it opens a browser, Fast logs in to Spotify once,
approves the scopes, and the helper saves the tokens):

```powershell
python spotify_auth.py
```

Scopes requested (least needed for the tools):

| Scope | Why |
|---|---|
| `user-read-playback-state` | what's playing, which device |
| `user-modify-playback-state` | play / pause / skip / seek / volume / queue |
| `user-read-currently-playing` | currently-playing track |
| `playlist-read-private` | read Fast's playlists |
| `playlist-modify-public` / `playlist-modify-private` | create playlists, add tracks |
| `user-library-read` / `user-library-modify` | saved tracks / albums |

After the login, the helper writes (tower only):

```
%LOCALAPPDATA%\Billet Audio Works\MCP\.spotify-tokens.json
    { "access_token": "...", "refresh_token": "...", "expires_at": ... }
```

The gateway reads that file, refreshes the access token when it
expires, and **never returns a token value** — `spotify_status`
reports only "authorised: yes/no", "Premium: yes/no", "active device:
<name>", and the token fingerprint.

### 3. Check Premium + an active device

- Premium? Spotify app → account page, or `spotify_status` will say.
  Free = search/library/playlists only, no playback control.
- Active device: open Spotify on the tower (or Fast's phone) and play
  anything once. After that the device stays available to the API for
  a while; if it goes quiet, open Spotify and press play once again.

## What the gateway can do (once set up)

| Tool | What it does |
|---|---|
| `spotify_status` | Authorised? Premium? Active device? What was checked — no token value ever |
| `spotify_search` | Search tracks / artists / albums / playlists |
| `spotify_playback` | Play / pause / skip / previous / seek / volume (Premium + active device) |
| `spotify_queue` | Add a track to the queue / get the queue |
| `spotify_playlist_create` | Create a playlist and add tracks |
| `spotify_playlist_add` | Add tracks to an existing playlist |
| `spotify_devices` | List available playback devices |
| `spotify_currently_playing` | What's playing now, progress, device |
| `spotify_set_volume` | Set volume (0-100) on the active device |
| `spotify_seek` | Seek to a position (ms) in the current track |
| `spotify_library` | Saved tracks / albums (list, and save a track) |

## What Spotify CANNOT do — honest limits

- Play audio through the gateway / tower speakers by itself — it
  controls a Spotify *device*, it is not a player.
- Playback on a Free account (API restriction, not a Billet limit).
- Work offline, or without an active device.
- Upload music, or control local files — the Web API is the streaming
  catalogue only.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `spotify_not_authorised` | OAuth never completed — run `spotify_auth.py` on the tower (step 2) |
| `redirect_uri_mismatch` | The Redirect URI in the developer app is not exactly `http://127.0.0.1:8888/callback` — fix it in the dashboard |
| `invalid_client` | Client ID / Secret wrong in the tower credentials file — re-copy from the dashboard |
| `Premium required` / 403 on playback | Free account, or the account on the tower is not the Premium one — check `spotify_status` |
| `No active device` | Open Spotify on the tower or phone and press play once |
| Token refresh fails | Refresh token revoked (password change / app removed) — re-run `spotify_auth.py` |

## Sources

- Spotify Web API: https://developer.spotify.com/documentation/web-api
- Authorization (OAuth 2.0 + PKCE / Authorization Code flow):
  https://developer.spotify.com/documentation/web-api/concepts/authorization
- Player API (Premium + active device required for playback control)
