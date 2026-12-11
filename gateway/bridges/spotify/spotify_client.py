# Billet MCP Gateway — Spotify Web API client
#
# Talks to the OFFICIAL Spotify Web API (https://api.spotify.com/v1)
# over HTTPS with OAuth. Spotify is a CLOUD API, not a tower app:
# the gateway controls a Spotify *device* (tower app, phone, speaker)
# — it does not play audio itself.
#
# STDLIB ONLY — urllib, no pip install.
#
# Token storage (tower only, never in this repo, never in chat):
#   %LOCALAPPDATA%\Billet Audio Works\MCP\spotify-credentials.json
#       {"client_id": "...", "client_secret": "..."}   (from the
#       developer app — see spotify_oauth_setup.md)
#   %LOCALAPPDATA%\Billet Audio Works\MCP\.spotify-tokens.json
#       {"access_token": "...", "refresh_token": "...",
#        "expires_at": <unix seconds>}                 (written by
#       spotify_auth.py, refreshed automatically here)
# A SPOTIFY_ACCESS_TOKEN env var is honoured as a fallback (the old
# gateway behaviour), but it cannot be refreshed — the token file is
# the real path.
#
# Test overrides (used by test_spotify_client.py, never on the tower):
#   BILLET_SPOTIFY_API_BASE, BILLET_SPOTIFY_ACCOUNTS_BASE,
#   BILLET_SPOTIFY_CREDS_FILE, BILLET_SPOTIFY_TOKENS_FILE.
#
# Every call returns {"ok": true, ...} or {"ok": false, "error": ...,
# "message": ..., "setup_step": ...} — never fake success, and a token
# VALUE is never returned: status reports only a fingerprint.
#
# Honest errors:
#   spotify_not_authorised   — no OAuth done yet (run spotify_auth.py)
#   spotify_token_refresh_failed — refresh token dead (re-run auth)
#   spotify_premium_required — 403 on a player endpoint (Free account)
#   spotify_no_active_device — 404 on a player endpoint (open Spotify
#                              on some device and press play once)
#   spotify_rate_limited     — 429 from Spotify
#
# CLI: one JSON object per line on stdin, one per line on stdout.
#   echo '{"command": "status"}' | python spotify_client.py

from __future__ import annotations

import base64
import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any, Dict, Optional

API_BASE = os.environ.get("BILLET_SPOTIFY_API_BASE",
                          "https://api.spotify.com/v1")
ACCOUNTS_BASE = os.environ.get("BILLET_SPOTIFY_ACCOUNTS_BASE",
                               "https://accounts.spotify.com")

_MCP_DIR = Path(os.environ.get(
    "BILLET_SPOTIFY_MCP_DIR",
    os.path.join(os.environ.get("LOCALAPPDATA", ""),
                 "Billet Audio Works", "MCP")))
CREDS_FILE = Path(os.environ.get(
    "BILLET_SPOTIFY_CREDS_FILE", _MCP_DIR / "spotify-credentials.json"))
TOKENS_FILE = Path(os.environ.get(
    "BILLET_SPOTIFY_TOKENS_FILE", _MCP_DIR / ".spotify-tokens.json"))

SETUP_STEP = ("Do the one-time OAuth on the tower: create a Spotify "
              "developer app, then run bridges/spotify/spotify_auth.py "
              "and log in once. See bridges/spotify/spotify_oauth_setup.md.")

SCOPES = ("user-read-playback-state user-modify-playback-state "
          "user-read-currently-playing playlist-read-private "
          "playlist-modify-public playlist-modify-private "
          "user-library-read user-library-modify")


def _fingerprint(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()[:12]


def _read_json_file(path: Path) -> Optional[Dict[str, Any]]:
    try:
        return json.loads(Path(path).read_text())
    except Exception:
        return None


class SpotifyAuthError(Exception):
    def __init__(self, error: str, message: str, setup_step: str = SETUP_STEP):
        super().__init__(message)
        self.error = error
        self.message = message
        self.setup_step = setup_step


class BilletSpotifyClient:
    """Spotify Web API client with automatic token refresh."""

    def __init__(self, api_base: str = API_BASE,
                 accounts_base: str = ACCOUNTS_BASE,
                 creds_file: Path = CREDS_FILE,
                 tokens_file: Path = TOKENS_FILE):
        self.api_base = api_base.rstrip("/")
        self.accounts_base = accounts_base.rstrip("/")
        self.creds_file = Path(creds_file)
        self.tokens_file = Path(tokens_file)

    # -- tokens ---------------------------------------------------------------
    def _load_tokens(self) -> Optional[Dict[str, Any]]:
        data = _read_json_file(self.tokens_file)
        if isinstance(data, dict) and data.get("access_token"):
            return data
        return None

    def _load_creds(self) -> Optional[Dict[str, Any]]:
        data = _read_json_file(self.creds_file)
        if isinstance(data, dict) and data.get("client_id") \
                and data.get("client_secret"):
            return data
        return None

    def _save_tokens(self, data: Dict[str, Any]) -> None:
        try:
            self.tokens_file.parent.mkdir(parents=True, exist_ok=True)
            self.tokens_file.write_text(json.dumps(data, indent=2))
            try:
                os.chmod(self.tokens_file, 0o600)
            except OSError:
                pass  # Windows: no POSIX perms; file lives in the user's profile
        except OSError:
            pass  # refresh still works in-memory for this run

    def _refresh(self, tokens: Dict[str, Any]) -> Dict[str, Any]:
        creds = self._load_creds()
        if not creds or not tokens.get("refresh_token"):
            raise SpotifyAuthError(
                "spotify_token_refresh_failed",
                "The access token expired and there is no usable refresh "
                "token or no client credentials on the tower.")
        body = urllib.parse.urlencode({
            "grant_type": "refresh_token",
            "refresh_token": tokens["refresh_token"],
        }).encode()
        basic = base64.b64encode(
            ("%s:%s" % (creds["client_id"],
                        creds["client_secret"])).encode()).decode()
        req = urllib.request.Request(
            self.accounts_base + "/api/token", data=body, method="POST",
            headers={"Authorization": "Basic " + basic,
                     "Content-Type": "application/x-www-form-urlencoded"})
        try:
            with urllib.request.urlopen(req, timeout=15) as resp:
                fresh = json.loads(resp.read().decode())
        except urllib.error.HTTPError as exc:
            raise SpotifyAuthError(
                "spotify_token_refresh_failed",
                "Spotify refused the token refresh (HTTP %d). The refresh "
                "token was probably revoked — re-run spotify_auth.py."
                % exc.code)
        except Exception as exc:
            raise SpotifyAuthError(
                "spotify_token_refresh_failed",
                "Token refresh failed: %s" % exc)
        tokens = dict(tokens)
        tokens["access_token"] = fresh["access_token"]
        if fresh.get("refresh_token"):
            tokens["refresh_token"] = fresh["refresh_token"]
        tokens["expires_at"] = int(time.time()) + int(
            fresh.get("expires_in", 3600))
        self._save_tokens(tokens)
        return tokens

    def _access_token(self) -> str:
        """Valid access token, refreshing first when needed."""
        tokens = self._load_tokens()
        if tokens:
            if int(tokens.get("expires_at", 0)) > int(time.time()) + 60:
                return tokens["access_token"]
            return self._refresh(tokens)["access_token"]
        env_token = os.environ.get("SPOTIFY_ACCESS_TOKEN", "")
        if env_token:
            # Fallback only: cannot be refreshed, but the old gateway
            # behaviour used exactly this. Prefer the token file.
            return env_token
        raise SpotifyAuthError(
            "spotify_not_authorised",
            "No Spotify OAuth token on this machine.")

    # -- HTTP ------------------------------------------------------------------
    def call(self, method: str, path: str, body: Any = None,
             params: Optional[Dict[str, Any]] = None) -> Dict[str, Any]:
        try:
            token = self._access_token()
        except SpotifyAuthError as exc:
            return {"ok": False, "error": exc.error,
                    "message": exc.message, "setup_step": exc.setup_step}
        url = self.api_base + path
        if params:
            url += "?" + urllib.parse.urlencode(
                {k: v for k, v in params.items() if v is not None})
        data = json.dumps(body).encode() if body is not None else None
        req = urllib.request.Request(
            url, method=method, data=data,
            headers={"Authorization": "Bearer " + token,
                     "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=15) as resp:
                raw = resp.read().decode()
                return {"ok": True, "data": json.loads(raw) if raw else {}}
        except urllib.error.HTTPError as exc:
            detail = exc.read().decode(errors="replace")[:300]
            if exc.code == 401:
                # Token rejected (revoked / wrong account): one refresh
                # retry, then an honest not-authorised.
                tokens = self._load_tokens()
                if tokens and tokens.get("refresh_token"):
                    try:
                        fresh = self._refresh(tokens)
                        req2 = urllib.request.Request(
                            url, method=method, data=data,
                            headers={"Authorization":
                                     "Bearer " + fresh["access_token"],
                                     "Content-Type": "application/json"})
                        with urllib.request.urlopen(req2, timeout=15) as resp:
                            raw = resp.read().decode()
                            return {"ok": True,
                                    "data": json.loads(raw) if raw else {}}
                    except SpotifyAuthError:
                        pass
                    except urllib.error.HTTPError:
                        pass
                    except Exception:
                        pass
                return {"ok": False, "error": "spotify_not_authorised",
                        "message": "Spotify rejected the token (HTTP 401). "
                                   "Re-run spotify_auth.py on the tower.",
                        "setup_step": SETUP_STEP}
            if exc.code == 403:
                return {"ok": False, "error": "spotify_premium_required",
                        "message": "Spotify refused this (HTTP 403): %s. "
                                   "Playback control needs Spotify Premium."
                        % detail,
                        "setup_step": "Check the account is Premium "
                                      "(spotify_status reports it)."}
            if exc.code == 404 and "/player/" in path:
                return {"ok": False, "error": "spotify_no_active_device",
                        "message": "No active Spotify device (HTTP 404). "
                                   "Open Spotify on the tower or phone and "
                                   "press play once, then try again.",
                        "setup_step": "Open Spotify on a device and press "
                                      "play once."}
            if exc.code == 429:
                retry = exc.headers.get("Retry-After", "?")
                return {"ok": False, "error": "spotify_rate_limited",
                        "message": "Spotify rate limit (HTTP 429) — retry "
                                   "after %s seconds." % retry}
            return {"ok": False, "error": "spotify_http_%d" % exc.code,
                    "message": "Spotify HTTP %d: %s" % (exc.code, detail)}
        except Exception as exc:
            return {"ok": False, "error": "spotify_request_failed",
                    "message": "Could not reach Spotify: %s" % exc}

    # -- commands (one per gateway tool) ---------------------------------------
    def command(self, name: str, args: Optional[Dict[str, Any]] = None) -> Dict[str, Any]:
        args = args or {}
        handler = getattr(self, "_cmd_" + name, None)
        if handler is None:
            return {"ok": False, "error": "unknown_command",
                    "message": "Unknown Spotify command: %r" % name}
        try:
            return handler(args)
        except SpotifyAuthError as exc:
            return {"ok": False, "error": exc.error,
                    "message": exc.message, "setup_step": exc.setup_step}

    def _cmd_status(self, args):
        tokens = self._load_tokens()
        env_token = os.environ.get("SPOTIFY_ACCESS_TOKEN", "")
        checked = [
            {"check": "credentials file (client_id/secret)",
             "ok": bool(self._load_creds()),
             "path": str(self.creds_file)},
            {"check": "OAuth token file (refresh token)",
             "ok": bool(tokens and tokens.get("refresh_token")),
             "path": str(self.tokens_file)},
            {"check": "SPOTIFY_ACCESS_TOKEN env fallback",
             "ok": bool(env_token)},
        ]
        if not tokens and not env_token:
            return {"ok": False, "error": "spotify_not_authorised",
                    "message": "Spotify is not authorised on this machine.",
                    "checked": checked, "setup_step": SETUP_STEP}
        me = self.call("GET", "/me")
        if not me.get("ok"):
            me["checked"] = checked
            return me
        data = me["data"]
        devices = self.call("GET", "/me/player/devices")
        active = None
        if devices.get("ok"):
            for dev in devices["data"].get("devices", []):
                if dev.get("is_active"):
                    active = dev.get("name")
        out = {"ok": True, "authorised": True,
               "account": data.get("display_name") or data.get("id"),
               "product": data.get("product"),
               "premium": data.get("product") == "premium",
               "active_device": active,
               "checked": checked}
        token = (tokens or {}).get("access_token") or env_token
        if token:
            out["token_fingerprint"] = _fingerprint(token)
        return out

    def _cmd_search(self, args):
        query = (args.get("query") or args.get("q") or "").strip()
        if not query:
            return {"ok": False, "error": "missing_query",
                    "message": "spotify_search needs args.query."}
        return self.call("GET", "/search", params={
            "q": query, "type": args.get("type", "track"), "limit": 10})

    def _cmd_playback(self, args):
        action = (args.get("action") or "play").lower()
        uri = args.get("uri")
        device = args.get("device_id")
        params = {"device_id": device} if device else None
        if action == "play":
            body = None
            if uri:
                if uri.startswith("spotify:track:"):
                    body = {"uris": [uri]}
                else:
                    body = {"context_uri": uri}
            elif args.get("uris"):
                body = {"uris": list(args["uris"])}
            elif args.get("context_uri"):
                body = {"context_uri": args["context_uri"]}
            return self.call("PUT", "/me/player/play", body=body,
                             params=params)
        if action == "pause":
            return self.call("PUT", "/me/player/pause", params=params)
        if action == "next":
            return self.call("POST", "/me/player/next", params=params)
        if action == "previous":
            return self.call("POST", "/me/player/previous", params=params)
        if action == "seek":
            return self.call("PUT", "/me/player/seek", params={
                "position_ms": args.get("position_ms", 0),
                "device_id": device})
        if action == "volume":
            return self.call("PUT", "/me/player/volume", params={
                "volume_percent": args.get("volume", 50),
                "device_id": device})
        return {"ok": False, "error": "unknown_action",
                "message": "playback action must be play | pause | next | "
                           "previous | seek | volume, got %r" % action}

    def _cmd_queue(self, args):
        uri = args.get("uri", "")
        if uri:
            return self.call("POST", "/me/player/queue",
                             params={"uri": uri,
                                     "device_id": args.get("device_id")})
        return self.call("GET", "/me/player/queue")

    def _cmd_playlist_create(self, args):
        name = (args.get("name") or "").strip()
        if not name:
            return {"ok": False, "error": "missing_name",
                    "message": "spotify_playlist_create needs args.name."}
        me = self.call("GET", "/me")
        if not me.get("ok"):
            return me
        created = self.call(
            "POST", "/users/%s/playlists" % me["data"].get("id"),
            body={"name": name, "public": False,
                  "description": "Created by Billet MCP Gateway"})
        if not created.get("ok"):
            return created
        uris = args.get("uris") or []
        if uris:
            added = self.call(
                "POST", "/playlists/%s/tracks" % created["data"].get("id"),
                body={"uris": list(uris)})
            created["tracks_added"] = added
        return created

    def _cmd_playlist_add(self, args):
        if not args.get("playlist_id") or not args.get("uris"):
            return {"ok": False, "error": "missing_args",
                    "message": "spotify_playlist_add needs playlist_id and "
                               "uris (array of spotify:track:...)."}
        return self.call("POST", "/playlists/%s/tracks" % args["playlist_id"],
                         body={"uris": list(args["uris"])})

    def _cmd_devices(self, args):
        return self.call("GET", "/me/player/devices")

    def _cmd_currently_playing(self, args):
        return self.call("GET", "/me/player/currently-playing")

    def _cmd_set_volume(self, args):
        volume = args.get("volume")
        if volume is None:
            return {"ok": False, "error": "missing_volume",
                    "message": "spotify_set_volume needs args.volume (0-100)."}
        try:
            volume = int(volume)
        except (TypeError, ValueError):
            return {"ok": False, "error": "bad_volume",
                    "message": "volume must be a number 0-100."}
        if not 0 <= volume <= 100:
            return {"ok": False, "error": "bad_volume",
                    "message": "volume must be 0-100, got %d." % volume}
        return self.call("PUT", "/me/player/volume", params={
            "volume_percent": volume,
            "device_id": args.get("device_id")})

    def _cmd_seek(self, args):
        if args.get("position_ms") is None:
            return {"ok": False, "error": "missing_position",
                    "message": "spotify_seek needs args.position_ms."}
        return self.call("PUT", "/me/player/seek", params={
            "position_ms": args["position_ms"],
            "device_id": args.get("device_id")})

    def _cmd_library(self, args):
        action = (args.get("action") or "list").lower()
        kind = (args.get("type") or "tracks").lower()
        if action == "save":
            uri = args.get("uri") or ""
            track_id = uri.split(":")[-1] if uri else ""
            if not track_id:
                return {"ok": False, "error": "missing_uri",
                        "message": "spotify_library save needs args.uri "
                                   "(spotify:track:...)."}
            if kind == "albums":
                return self.call("PUT", "/me/albums",
                                 params={"ids": track_id})
            return self.call("PUT", "/me/tracks",
                             params={"ids": track_id})
        if kind == "albums":
            return self.call("GET", "/me/albums", params={"limit": 20})
        if kind == "playlists":
            return self.call("GET", "/me/playlists", params={"limit": 20})
        return self.call("GET", "/me/tracks", params={"limit": 20})


# ---------------------------------------------------------------------------
# CLI: one JSON object per line on stdin, one per line on stdout.
# ---------------------------------------------------------------------------

def main() -> int:
    client = BilletSpotifyClient()
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            req = json.loads(line)
        except json.JSONDecodeError as exc:
            print(json.dumps({"ok": False, "error": "bad_json",
                              "message": str(exc)}))
            continue
        print(json.dumps(client.command(req.get("command", ""),
                                        req.get("params") or {})))
        sys.stdout.flush()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
