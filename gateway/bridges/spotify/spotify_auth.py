# Billet MCP Gateway — Spotify one-time OAuth login (run ONCE, on the tower)
#
#   python spotify_auth.py
#
# What it does:
#   1. Reads the client_id / client_secret from
#      %LOCALAPPDATA%\Billet Audio Works\MCP\spotify-credentials.json
#      (created when Fast makes the Spotify developer app — see
#      spotify_oauth_setup.md).
#   2. Opens Fast's browser at Spotify's login page. Fast logs in to
#      Spotify ONCE and approves the scopes.
#   3. Spotify redirects back to http://127.0.0.1:8888/callback on the
#      tower. This script exchanges the code for tokens and writes
#        %LOCALAPPDATA%\Billet Audio Works\MCP\.spotify-tokens.json
#      (access + refresh token). The gateway refreshes the access token
#      from then on — Fast never logs in again unless the refresh token
#      is revoked.
#
# The client secret and tokens NEVER leave the tower, are never printed
# (only a fingerprint), and are never pasted into chat or this repo.
#
# STDLIB ONLY. Run it on the tower (Windows) — it needs a browser.

from __future__ import annotations

import base64
import json
import os
import sys
import time
import urllib.parse
import urllib.request
import webbrowser
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from typing import Optional

_MCP_DIR = Path(os.environ.get(
    "BILLET_SPOTIFY_MCP_DIR",
    os.path.join(os.environ.get("LOCALAPPDATA", ""),
                 "Billet Audio Works", "MCP")))
CREDS_FILE = Path(os.environ.get(
    "BILLET_SPOTIFY_CREDS_FILE", _MCP_DIR / "spotify-credentials.json"))
TOKENS_FILE = Path(os.environ.get(
    "BILLET_SPOTIFY_TOKENS_FILE", _MCP_DIR / ".spotify-tokens.json"))
REDIRECT_URI = "http://127.0.0.1:8888/callback"

SCOPES = ("user-read-playback-state user-modify-playback-state "
          "user-read-currently-playing playlist-read-private "
          "playlist-modify-public playlist-modify-private "
          "user-library-read user-library-modify")


def _creds_path() -> Path:
    return CREDS_FILE


def load_creds() -> Optional[dict]:
    try:
        data = json.loads(CREDS_FILE.read_text())
    except Exception:
        return None
    if isinstance(data, dict) and data.get("client_id") \
            and data.get("client_secret"):
        return data
    return None


def save_tokens(tokens: dict) -> None:
    TOKENS_FILE.parent.mkdir(parents=True, exist_ok=True)
    TOKENS_FILE.write_text(json.dumps(tokens, indent=2))
    try:
        os.chmod(TOKENS_FILE, 0o600)
    except OSError:
        pass  # Windows: no POSIX perms; file lives in the user's profile


class _CallbackHandler(BaseHTTPRequestHandler):
    code: Optional[str] = None
    error: Optional[str] = None

    def do_GET(self):  # noqa: N802 - http.server naming
        parsed = urllib.parse.urlparse(self.path)
        query = urllib.parse.parse_qs(parsed.query)
        if parsed.path != "/callback":
            self._reply(404, "Not this page — go back to Spotify and log in.")
            return
        if "error" in query:
            _CallbackHandler.error = query["error"][0]
            self._reply(400, "Spotify login failed: %s. Close this tab and "
                             "run spotify_auth.py again."
                        % _CallbackHandler.error)
            return
        _CallbackHandler.code = (query.get("code") or [None])[0]
        self._reply(200, "Billet MCP Gateway is now connected to Spotify. "
                         "You can close this tab.")

    def _reply(self, status: int, text: str) -> None:
        body = ("<html><body style='font-family:sans-serif'>"
                "<h2>Billet Audio Works</h2><p>%s</p></body></html>"
                % text).encode()
        self.send_response(status)
        self.send_header("Content-Type", "text/html")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):  # keep the console clean
        pass


def exchange_code(creds: dict, code: str,
                  accounts_base: str = "https://accounts.spotify.com") -> dict:
    body = urllib.parse.urlencode({
        "grant_type": "authorization_code",
        "code": code,
        "redirect_uri": REDIRECT_URI,
    }).encode()
    basic = base64.b64encode(
        ("%s:%s" % (creds["client_id"],
                    creds["client_secret"])).encode()).decode()
    req = urllib.request.Request(
        accounts_base + "/api/token", data=body, method="POST",
        headers={"Authorization": "Basic " + basic,
                 "Content-Type": "application/x-www-form-urlencoded"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        data = json.loads(resp.read().decode())
    return {
        "access_token": data["access_token"],
        "refresh_token": data["refresh_token"],
        "expires_at": int(time.time()) + int(data.get("expires_in", 3600)),
    }


def main() -> int:
    print("Billet MCP Gateway — Spotify one-time login")
    print("---------------------------------------")
    creds = load_creds()
    if not creds:
        print("No Spotify developer-app credentials found.")
        print("Expected file (tower only): %s" % _creds_path())
        print('It must contain: {"client_id": "...", "client_secret": "..."}')
        print("Create the app first — see spotify_oauth_setup.md step 1,")
        print("add redirect URI %s exactly, then run this again." % REDIRECT_URI)
        return 1
    print("Client ID found (ending ...%s). Starting the local callback "
          "server on 127.0.0.1:8888 — nothing leaves the tower except "
          "your Spotify login." % creds["client_id"][-4:])
    server = HTTPServer(("127.0.0.1", 8888), _CallbackHandler)
    auth_url = ("https://accounts.spotify.com/authorize?" +
                urllib.parse.urlencode({
                    "client_id": creds["client_id"],
                    "response_type": "code",
                    "redirect_uri": REDIRECT_URI,
                    "scope": SCOPES,
                }))
    print("Opening your browser at Spotify — log in and approve.")
    print("If the browser does not open, paste this URL yourself:")
    print(auth_url)
    webbrowser.open(auth_url)
    print("Waiting for the Spotify login (up to 5 minutes)...")
    server.timeout = 300
    server.handle_request()  # one callback, then stop
    server.server_close()
    if _CallbackHandler.error:
        print("Spotify login failed: %s" % _CallbackHandler.error)
        return 1
    if not _CallbackHandler.code:
        print("Timed out waiting for the Spotify login. Run it again.")
        return 1
    print("Login approved — exchanging the code for tokens...")
    try:
        tokens = exchange_code(creds, _CallbackHandler.code)
    except Exception as exc:
        print("Token exchange failed: %s" % exc)
        print("Most common cause: the Redirect URI in the Spotify "
              "developer app is not exactly %s." % REDIRECT_URI)
        return 1
    save_tokens(tokens)
    print("Saved tokens to %s" % TOKENS_FILE)
    print("Done. The gateway will refresh the access token by itself.")
    print("Test it with: python spotify_client.py  (then {\"command\": "
          "\"status\"}) — or ask Muse: spotify_status.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
