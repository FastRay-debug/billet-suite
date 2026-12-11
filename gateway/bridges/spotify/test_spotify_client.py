# Billet MCP Gateway — Spotify client test with a MOCK Spotify API.
#
# Runs on Linux (no Spotify account, no network needed). The mock
# answers as api.spotify.com (under /v1) and accounts.spotify.com
# (under /api/token), so it proves the client does the token-file
# load, the refresh flow, the error mapping (Premium / no device /
# not authorised / rate limit), and that no token VALUE ever comes
# back out. It does NOT prove a real Spotify account works on Windows.
#
#   python3 test_spotify_client.py
# Exit 0 = all checks passed.

from __future__ import annotations

import json
import os
import sys
import tempfile
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spotify_client  # noqa: E402

# Scenario switches the test flips between cases.
SCENARIO = {
    "premium": True,
    "playback_403": False,   # Free account: player endpoints refuse
    "player_404": False,     # no active device
    "refresh_ok": True,      # refresh-token exchange works
    "rate_limited": False,
}
SEEN = []  # (method, path) the mock saw, in order


class MockSpotifyHandler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def _json(self, status, obj):
        body = json.dumps(obj).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _auth_ok(self):
        auth = self.headers.get("Authorization", "")
        return auth in ("Bearer good-access-token",
                        "Bearer refreshed-access-token")

    def _handle(self, method):
        parsed = urlparse(self.path)
        path, query = parsed.path, parse_qs(parsed.query)
        length = int(self.headers.get("Content-Length") or 0)
        raw = self.rfile.read(length) if length else b""
        SEEN.append((method, path))
        if path == "/api/token":
            # accounts.spotify.com — refresh flow
            form = parse_qs(raw.decode())
            if not SCENARIO["refresh_ok"]:
                self._json(400, {"error": "invalid_grant",
                                 "error_description": "refresh token revoked"})
                return
            if form.get("grant_type") == ["refresh_token"] and \
                    form.get("refresh_token") == ["good-refresh-token"]:
                self._json(200, {"access_token": "refreshed-access-token",
                                 "token_type": "Bearer", "expires_in": 3600,
                                 "refresh_token": "good-refresh-token"})
                return
            self._json(400, {"error": "invalid_grant"})
            return
        if not self._auth_ok():
            self._json(401, {"error": {"status": 401,
                                       "message": "Invalid access token"}})
            return
        if SCENARIO["rate_limited"]:
            self.send_response(429)
            self.send_header("Retry-After", "7")
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        if path == "/v1/me":
            self._json(200, {"id": "fast-user", "display_name": "Fast",
                             "product": "premium" if SCENARIO["premium"]
                             else "free"})
            return
        if path == "/v1/search":
            self._json(200, {"tracks": {"items": [
                {"name": "Three Step",
                 "artists": [{"name": "Fast Ray"}]}]}})
            return
        if path == "/v1/me/player/devices":
            self._json(200, {"devices": [
                {"id": "tower", "name": "Ryzen9Tower", "is_active": True,
                 "type": "Computer"},
                {"id": "phone", "name": "Fasts S24 Ultra", "is_active": False,
                 "type": "Smartphone"}]})
            return
        if path == "/v1/me/player/currently-playing":
            self._json(200, {"is_playing": True, "progress_ms": 42000,
                             "item": {"name": "Three Step",
                                      "artists": [{"name": "Fast Ray"}]},
                             "device": {"name": "Ryzen9Tower"}})
            return
        if path.startswith("/v1/me/player/"):
            if SCENARIO["playback_403"]:
                self._json(403, {"error": {"status": 403,
                                           "message": "Player command failed: "
                                                      "Premium required"}})
                return
            if SCENARIO["player_404"]:
                self._json(404, {"error": {"status": 404,
                                           "message": "Player command failed: "
                                                      "No active device"}})
                return
            if path == "/v1/me/player/queue" and method == "GET":
                self._json(200, {"queue": []})
                return
            self._json(200, {})
            return
        if path == "/v1/me/tracks" and method == "PUT":
            self._json(200, {})
            return
        if path == "/v1/me/tracks" and method == "GET":
            self._json(200, {"items": [{"track": {"name": "Three Step"}}]})
            return
        if path == "/v1/me/albums" and method == "GET":
            self._json(200, {"items": []})
            return
        if path == "/v1/users/fast-user/playlists" and method == "POST":
            self._json(201, {"id": "pl-123", "name": "Billet Test"})
            return
        if path == "/v1/playlists/pl-123/tracks" and method == "POST":
            self._json(201, {"snapshot_id": "snap-1"})
            return
        self._json(404, {"error": {"status": 404, "message": "not mocked"}})

    def do_GET(self):
        self._handle("GET")

    def do_POST(self):
        self._handle("POST")

    def do_PUT(self):
        self._handle("PUT")

    def do_DELETE(self):
        self._handle("DELETE")


PASSED = []
FAILED = []


def check(name, cond, detail=""):
    if cond:
        PASSED.append(name)
        print("  [OK] %s" % name)
    else:
        FAILED.append(name)
        print("  [FAIL] %s %s" % (name, detail))


def make_client(tmpdir, tokens=None, creds=None):
    creds_file = Path(tmpdir) / "spotify-credentials.json"
    tokens_file = Path(tmpdir) / ".spotify-tokens.json"
    if creds is not None:
        creds_file.write_text(json.dumps(creds))
    if tokens is not None:
        tokens_file.write_text(json.dumps(tokens))
    return spotify_client.BilletSpotifyClient(
        api_base=BASE + "/v1", accounts_base=BASE,
        creds_file=creds_file, tokens_file=tokens_file)


def main():
    global BASE
    server = ThreadingHTTPServer(("127.0.0.1", 0), MockSpotifyHandler)
    BASE = "http://127.0.0.1:%d" % server.server_address[1]
    threading.Thread(target=server.serve_forever, daemon=True).start()
    print("Spotify client mock-API tests (no Spotify account needed)")

    good_creds = {"client_id": "test-client-id",
                  "client_secret": "test-client-secret"}
    good_tokens = {"access_token": "good-access-token",
                   "refresh_token": "good-refresh-token",
                   "expires_at": int(time.time()) + 3600}
    expired_tokens = {"access_token": "stale-access-token",
                      "refresh_token": "good-refresh-token",
                      "expires_at": int(time.time()) - 10}

    with tempfile.TemporaryDirectory() as tmpdir:
        # 1. Nothing authorised at all.
        c = make_client(tmpdir)
        r = c.command("status")
        check("no token -> ok:false spotify_not_authorised",
              not r.get("ok") and r.get("error") == "spotify_not_authorised",
              str(r))
        check("not-authorised -> setup step names spotify_auth.py",
              "spotify_auth.py" in r.get("setup_step", ""), str(r))
        r = c.command("search", {"query": "Three Step"})
        check("search without auth -> ok:false",
              not r.get("ok"), str(r))

        # 2. Happy path: valid token, Premium, active device.
        c = make_client(tmpdir, tokens=good_tokens, creds=good_creds)
        r = c.command("status")
        check("status -> ok:true + premium",
              r.get("ok") is True and r.get("premium") is True, str(r))
        check("status -> active device named",
              r.get("active_device") == "Ryzen9Tower", str(r))
        check("status -> fingerprint only, no token value",
              "token_fingerprint" in r and
              "good-access-token" not in json.dumps(r), str(r))
        r = c.command("search", {"query": "Three Step"})
        check("search -> finds Three Step",
              r.get("ok") and r["data"]["tracks"]["items"][0]["name"]
              == "Three Step", str(r))
        r = c.command("devices")
        check("devices -> 2 devices",
              r.get("ok") and len(r["data"]["devices"]) == 2, str(r))
        r = c.command("currently_playing")
        check("currently_playing -> Three Step, playing",
              r.get("ok") and r["data"].get("is_playing") is True, str(r))
        r = c.command("playback", {"action": "play",
                                   "uri": "spotify:track:abc123"})
        check("playback play track -> ok", r.get("ok") is True, str(r))
        r = c.command("playback", {"action": "pause"})
        check("playback pause -> ok", r.get("ok") is True, str(r))
        r = c.command("set_volume", {"volume": 42})
        check("set_volume 42 -> ok", r.get("ok") is True, str(r))
        r = c.command("set_volume", {"volume": 150})
        check("set_volume 150 -> ok:false bad_volume",
              not r.get("ok") and r.get("error") == "bad_volume", str(r))
        r = c.command("seek", {"position_ms": 30000})
        check("seek -> ok", r.get("ok") is True, str(r))
        r = c.command("queue", {"uri": "spotify:track:abc123"})
        check("queue add -> ok", r.get("ok") is True, str(r))
        r = c.command("queue")
        check("queue get -> ok", r.get("ok") is True, str(r))
        r = c.command("playlist_create", {"name": "Billet Test",
                                          "uris": ["spotify:track:abc123"]})
        check("playlist_create + add tracks -> ok",
              r.get("ok") is True and r["data"].get("id") == "pl-123",
              str(r))
        r = c.command("playlist_add", {"playlist_id": "pl-123",
                                       "uris": ["spotify:track:xyz"]})
        check("playlist_add -> ok", r.get("ok") is True, str(r))
        r = c.command("library", {"action": "list", "type": "tracks"})
        check("library list -> ok", r.get("ok") is True, str(r))
        r = c.command("library", {"action": "save",
                                  "uri": "spotify:track:abc123"})
        check("library save -> ok (PUT /me/tracks)",
              r.get("ok") is True and ("PUT", "/v1/me/tracks") in SEEN,
              str(r))
        r = c.command("no_such_command")
        check("unknown command -> ok:false",
              not r.get("ok") and r.get("error") == "unknown_command",
              str(r))

        # 3. Expired token -> automatic refresh, then the call works.
        c2 = make_client(tmpdir, tokens=expired_tokens, creds=good_creds)
        SEEN.clear()
        r = c2.command("search", {"query": "Three Step"})
        check("expired token -> refreshed + search ok",
              r.get("ok") is True and ("POST", "/api/token") in SEEN,
              str(r))
        saved = json.loads((Path(tmpdir) / ".spotify-tokens.json")
                           .read_text())
        check("refresh saved the new token to the file",
              saved.get("access_token") == "refreshed-access-token",
              str(saved))

        # 4. Free account: playback refused honestly.
        SCENARIO["playback_403"] = True
        SCENARIO["premium"] = False
        c3 = make_client(tmpdir, tokens=good_tokens, creds=good_creds)
        r = c3.command("status")
        check("free account -> status premium false",
              r.get("ok") and r.get("premium") is False, str(r))
        r = c3.command("playback", {"action": "play"})
        check("free account playback -> spotify_premium_required",
              not r.get("ok") and
              r.get("error") == "spotify_premium_required", str(r))
        r = c3.command("search", {"query": "Three Step"})
        check("free account search still works",
              r.get("ok") is True, str(r))
        SCENARIO["playback_403"] = False
        SCENARIO["premium"] = True

        # 5. No active device.
        SCENARIO["player_404"] = True
        r = c3.command("playback", {"action": "pause"})
        check("no active device -> spotify_no_active_device",
              not r.get("ok") and
              r.get("error") == "spotify_no_active_device", str(r))
        SCENARIO["player_404"] = False

        # 6. Dead refresh token -> honest re-auth error.
        SCENARIO["refresh_ok"] = False
        c4 = make_client(tmpdir, tokens=expired_tokens, creds=good_creds)
        r = c4.command("search", {"query": "Three Step"})
        check("dead refresh token -> spotify_token_refresh_failed",
              not r.get("ok") and
              r.get("error") == "spotify_token_refresh_failed", str(r))
        SCENARIO["refresh_ok"] = True

        # 7. Rate limit.
        SCENARIO["rate_limited"] = True
        r = c3.command("search", {"query": "Three Step"})
        check("429 -> spotify_rate_limited",
              not r.get("ok") and r.get("error") == "spotify_rate_limited",
              str(r))
        SCENARIO["rate_limited"] = False

    server.shutdown()
    print("\n%d passed, %d failed" % (len(PASSED), len(FAILED)))
    return 1 if FAILED else 0


if __name__ == "__main__":
    raise SystemExit(main())
