# Billet MCP Gateway — OBS Studio client (obs-websocket v5)
#
# Talks to OBS Studio through the OFFICIAL obs-websocket v5 protocol,
# bundled in OBS 28+. No plugin, no panel needed in OBS.
#
#   ws://127.0.0.1:4455  (localhost only, gateway only)
#   Password auth: SHA-256 challenge (see _authenticate).
#
# Password (v0.6.3): the client finds it by itself, in this order —
#   1. an explicit password passed to BilletOBSClient (or OBS_WS_PASSWORD
#      in the environment, which the module default uses),
#   2. OBS's own config file (the password OBS itself stores):
#      %APPDATA%\obs-studio\plugin_config\obs-websocket\config.json
#      (also the %APPDATA%\obs-studio\config\obs-studio\... variant,
#      and ~/.config/obs-studio/... on Linux) — read, never written,
#   3. the tower-only credentials file the tray writes when Fast sets
#      a password in Passwords / Connections:
#      %LOCALAPPDATA%\Billet Audio Works\MCP\credentials\obs-ws-password.txt
#   If OBS asks for a password and none of those has one, the error says
#   exactly which sources were checked. The password VALUE is never in
#   a log, a result, or chat — only the source name (env / obs_config /
#   credentials_file) is ever reported. Turning auth on or off is an
#   OBS setting (Tools > WebSocket Server Settings) — the gateway never
#   turns auth off by itself, and never silently disables it.
#
# STDLIB ONLY — no `websockets` library, no pip install. The WebSocket
# handshake and framing are implemented by hand here (RFC 6455):
#   * HTTP Upgrade with Sec-WebSocket-Key
#   * client frames are masked, server frames are not
#   * handles fragmented messages, ping/pong, and close frames
#
# This is the one bridge the gateway can call directly: it is a plain
# Python module with a small class, BilletOBSClient, and a CLI:
#   echo '{"command": "scene_list"}' | python obs_client.py
#   OBS_WS_PASSWORD='<password>' python obs_client.py   (env, never a file)
#
# Every call returns {"ok": true, ...} or {"ok": false, "error": ...,
# "message": ...} — never fake success. If OBS is not open, or the
# WebSocket server is off, or the password is wrong, the error says so.
#
# OBS setup (tower, once): OBS > Tools > WebSocket Server Settings >
#   Enable WebSocket server ON, port 4455, set a password. The gateway
#   reads that password straight out of OBS's own config file, so there
#   is nothing else to set — unless the config cannot be read, in which
#   case set OBS_WS_PASSWORD on the tower, or set the password in the
#   tray (Passwords / Connections). Never put it in this repo.
#
# Requests implemented (obs-websocket v5):
#   GetVersion, GetSceneList, SetCurrentProgramScene,
#   StartRecord / StopRecord, StartStream / StopStream,
#   GetStats, GetSceneItemList (sources), SetSourceFilterEnabled,
#   SetCurrentSceneTransition, StartReplayBuffer / StopReplayBuffer /
#   SaveReplayBuffer, GetRecordStatus, GetStreamStatus.

from __future__ import annotations

import base64
import hashlib
import json
import os
import secrets
import socket
import struct
import sys
from typing import Any, Dict, Optional

OBS_HOST = os.environ.get("BILLET_OBS_HOST", "127.0.0.1")
OBS_PORT = int(os.environ.get("BILLET_OBS_PORT", "4455"))
OBS_PASSWORD = os.environ.get("OBS_WS_PASSWORD", "")


# ---------------------------------------------------------------------------
# Password sources (v0.6.3) — values NEVER leave this module except inside
# the SHA-256 challenge reply. Everything reported outward is a source
# NAME plus present/missing, never the password itself.
# ---------------------------------------------------------------------------

def _obs_config_candidates():
    """Everywhere OBS's own obs-websocket config may live. The task's
    path first (%APPDATA%\\obs-studio\\config\\obs-studio\\...), then
    the standard Windows path, then Linux. BILLET_OBS_CONFIG_FILE
    overrides all of them (tests / a custom OBS install)."""
    override = os.environ.get("BILLET_OBS_CONFIG_FILE", "")
    if override:
        return [override]
    appdata = os.environ.get("APPDATA", "")
    home = os.path.expanduser("~")
    cands = []
    if appdata:
        cands.append(os.path.join(
            appdata, "obs-studio", "config", "obs-studio", "plugin_config",
            "obs-websocket", "config.json"))
        cands.append(os.path.join(
            appdata, "obs-studio", "plugin_config", "obs-websocket",
            "config.json"))
    cands.append(os.path.join(
        home, ".config", "obs-studio", "plugin_config", "obs-websocket",
        "config.json"))
    return cands


def _credentials_file():
    """Tower-only file the tray writes when Fast sets the OBS password
    in Passwords / Connections. %LOCALAPPDATA% is user-private on
    Windows; mode 0600 on POSIX. BILLET_OBS_CREDENTIALS_FILE overrides
    (tests). Never in the repo, never in a log."""
    override = os.environ.get("BILLET_OBS_CREDENTIALS_FILE", "")
    if override:
        return override
    local = os.environ.get("LOCALAPPDATA", "")
    if local:
        return os.path.join(local, "Billet Audio Works", "MCP",
                            "credentials", "obs-ws-password.txt")
    return os.path.join(os.path.expanduser("~"), ".config", "billet-mcp",
                        "credentials", "obs-ws-password.txt")


def read_obs_config_status():
    """What OBS's own config says — booleans and paths only, never the
    password value. server_enabled comes from the file when it parses;
    None means the file was not found or did not parse."""
    checked = _obs_config_candidates()
    for path in checked:
        try:
            with open(path, "r", encoding="utf-8") as fh:
                data = json.load(fh)
        except (OSError, ValueError):
            continue
        if not isinstance(data, dict):
            continue
        return {"config_found": True, "config_path": path,
                "server_enabled": data.get("server_enabled"),
                "server_port": data.get("server_port"),
                "has_password": bool(data.get("server_password")),
                "checked": checked}
    return {"config_found": False, "config_path": None,
            "server_enabled": None, "server_port": None,
            "has_password": False, "checked": checked}


def _read_obs_config_password():
    """(source, password) from OBS's own config, or (None, None)."""
    status = read_obs_config_status()
    if not status["config_found"]:
        return None, None
    try:
        with open(status["config_path"], "r", encoding="utf-8") as fh:
            data = json.load(fh)
    except (OSError, ValueError):
        return None, None
    pw = data.get("server_password") if isinstance(data, dict) else None
    if pw:
        return "obs_config", pw
    return None, None


def write_obs_credentials_password(password):
    """Store the OBS WebSocket password in the tower-only credentials
    file (tray: Passwords / Connections). Returns ok + path, never the
    value. An empty password removes the file."""
    path = _credentials_file()
    try:
        if not password:
            try:
                os.remove(path)
            except OSError:
                pass
            return {"ok": True, "removed": True, "path": path}
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as fh:
            fh.write(password)
        try:
            os.chmod(path, 0o600)
        except OSError:
            pass  # Windows: %LOCALAPPDATA% is user-private already.
        return {"ok": True, "removed": False, "path": path}
    except OSError as exc:
        return {"ok": False, "error": "credentials_write_failed",
                "message": "Could not write the OBS password file %s: %s"
                           % (path, exc)}


def _password_candidates(explicit):
    """Ordered (source, password) pairs to try, first match wins, same
    value tried once. explicit=None means auto: env, then OBS config,
    then the credentials file. explicit='' means 'no password, do not
    auto-read' (the no-auth case, and what the tests pass)."""
    out, seen = [], set()

    def _add(source, value):
        if value and value not in seen:
            seen.add(value)
            out.append((source, value))

    if explicit is not None:
        _add("argument", explicit)
        return out
    _add("env:OBS_WS_PASSWORD", OBS_PASSWORD)
    _src, _pw = _read_obs_config_password()
    if _src:
        _add(_src, _pw)
    try:
        with open(_credentials_file(), "r", encoding="utf-8") as fh:
            _add("credentials_file", fh.read().strip())
    except OSError:
        pass
    return out

# obs-websocket v5 opcodes
OP_HELLO = 0
OP_IDENTIFY = 1
OP_IDENTIFIED = 2
OP_REIDENTIFY = 3
OP_EVENT = 5
OP_REQUEST = 6
OP_REQUEST_RESPONSE = 7
OP_REQUEST_BATCH = 8
OP_REQUEST_BATCH_RESPONSE = 9

# ---------------------------------------------------------------------------
# Minimal WebSocket client (RFC 6455), stdlib only
# ---------------------------------------------------------------------------

class WebSocketError(Exception):
    pass


class _WebSocket:
    def __init__(self, host: str, port: int, timeout: float = 10.0):
        self.host = host
        self.port = port
        self.sock = socket.create_connection((host, port), timeout=timeout)
        self.sock.settimeout(timeout)
        self._buf = b""

    # -- handshake ----------------------------------------------------------
    def handshake(self, path: str = "/"):
        key = base64.b64encode(secrets.token_bytes(16)).decode("ascii")
        request = (
            "GET %s HTTP/1.1\r\n"
            "Host: %s:%d\r\n"
            "Upgrade: websocket\r\n"
            "Connection: Upgrade\r\n"
            "Sec-WebSocket-Key: %s\r\n"
            "Sec-WebSocket-Version: 13\r\n"
            "\r\n" % (path, self.host, self.port, key)
        )
        self.sock.sendall(request.encode("ascii"))
        response = self._read_http_headers()
        if b"101" not in response.split(b"\r\n", 1)[0]:
            raise WebSocketError(
                "WebSocket handshake failed — server did not return 101: %r"
                % response[:200])
        accept = hashlib.sha1(
            (key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode("ascii")
        ).digest()
        expected = base64.b64encode(accept).decode("ascii")
        if ("sec-websocket-accept: " + expected).lower() not in response.lower().decode("latin-1"):
            raise WebSocketError("WebSocket handshake failed — bad Sec-WebSocket-Accept")

    def _read_http_headers(self) -> bytes:
        data = b""
        while b"\r\n\r\n" not in data:
            chunk = self.sock.recv(4096)
            if not chunk:
                raise WebSocketError("Connection closed during handshake")
            data += chunk
        head, rest = data.split(b"\r\n\r\n", 1)
        # The server may send the Hello frame in the same TCP segment as
        # the 101 headers — keep those bytes, or recv_text() waits forever
        # for a Hello that was already read. (Found by the mock-server test.)
        self._buf = rest
        return head + b"\r\n\r\n"

    # -- framing ------------------------------------------------------------
    def _read_exact(self, n: int) -> bytes:
        while len(self._buf) < n:
            chunk = self.sock.recv(65536)
            if not chunk:
                raise WebSocketError("Connection closed by OBS")
            self._buf += chunk
        out, self._buf = self._buf[:n], self._buf[n:]
        return out

    def send_text(self, text: str) -> None:
        payload = text.encode("utf-8")
        header = bytearray([0x81])  # FIN + text opcode
        length = len(payload)
        if length < 126:
            header.append(0x80 | length)
        elif length < 65536:
            header.append(0x80 | 126)
            header += struct.pack(">H", length)
        else:
            header.append(0x80 | 127)
            header += struct.pack(">Q", length)
        mask = secrets.token_bytes(4)
        header += mask
        masked = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
        self.sock.sendall(bytes(header) + masked)

    def recv_text(self) -> str:
        # Returns one complete text message, answering pings on the way.
        fragments = []
        while True:
            b1, b2 = self._read_exact(2)
            fin = b1 & 0x80
            opcode = b1 & 0x0F
            masked = b2 & 0x80
            length = b2 & 0x7F
            if length == 126:
                length = struct.unpack(">H", self._read_exact(2))[0]
            elif length == 127:
                length = struct.unpack(">Q", self._read_exact(8))[0]
            mask = self._read_exact(4) if masked else None
            payload = self._read_exact(length)
            if mask:
                payload = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
            if opcode == 0x9:  # ping -> pong
                self._send_frame(0xA, payload)
                continue
            if opcode == 0x8:  # close
                raise WebSocketError("OBS closed the WebSocket connection")
            if opcode in (0x1, 0x0):  # text / continuation
                fragments.append(payload)
                if fin:
                    return b"".join(fragments).decode("utf-8")
            # binary / unknown opcodes are ignored

    def _send_frame(self, opcode: int, payload: bytes) -> None:
        header = bytearray([0x80 | opcode])
        length = len(payload)
        if length < 126:
            header.append(0x80 | length)
        elif length < 65536:
            header.append(0x80 | 126)
            header += struct.pack(">H", length)
        else:
            header.append(0x80 | 127)
            header += struct.pack(">Q", length)
        mask = secrets.token_bytes(4)
        header += mask
        masked = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
        self.sock.sendall(bytes(header) + masked)

    def close(self):
        try:
            self._send_frame(0x8, b"")
        except OSError:
            pass
        try:
            self.sock.close()
        except OSError:
            pass


# ---------------------------------------------------------------------------
# obs-websocket v5 client
# ---------------------------------------------------------------------------

def _obs_auth(password: str, salt: str, challenge: str) -> str:
    """obs-websocket v5 auth, exactly as the spec says:
    secret = base64(sha256(password + salt))
    auth   = base64(sha256(secret + challenge))"""
    secret = base64.b64encode(
        hashlib.sha256((password + salt).encode("utf-8")).digest()
    ).decode("ascii")
    return base64.b64encode(
        hashlib.sha256((secret + challenge).encode("utf-8")).digest()
    ).decode("ascii")


class BilletOBSClient:
    """One connection to OBS. Use as a context manager."""

    def __init__(self, host: str = OBS_HOST, port: int = OBS_PORT,
                 password: Optional[str] = None, timeout: float = 10.0):
        # password=None means auto: env, then OBS's own config file,
        # then the tower credentials file (see _password_candidates).
        # password='' means explicitly no password — do not auto-read.
        self.host = host
        self.port = port
        self._explicit_password = password
        self.password: Optional[str] = None
        self.password_source: Optional[str] = None
        self.password_sources_tried: list = []
        self.timeout = timeout
        self._ws: Optional[_WebSocket] = None
        self._request_id = 0
        self.obs_version = None
        self.obs_websocket_version = None

    def __enter__(self):
        self.connect()
        return self

    def __exit__(self, *exc):
        self.close()

    # -- connection + auth ---------------------------------------------------
    def _hello(self):
        """Fresh socket + handshake + Hello. Returns (hello, None) with
        self._ws open, or (None, error)."""
        try:
            self._ws = _WebSocket(self.host, self.port, timeout=self.timeout)
            self._ws.handshake("/")
        except (OSError, WebSocketError) as exc:
            self._ws = None
            return None, {
                "ok": False,
                "error": "obs_not_connected",
                "message": (
                    "Cannot reach OBS WebSocket on %s:%d — is OBS open, and "
                    "is Tools > WebSocket Server Settings enabled? (%s)"
                    % (self.host, self.port, exc)),
            }
        try:
            hello = json.loads(self._ws.recv_text())
        except (WebSocketError, ValueError) as exc:
            self._close_quiet()
            return None, {"ok": False, "error": "obs_hello_failed",
                          "message": "OBS did not send a Hello message: %s" % exc}
        if hello.get("op") != OP_HELLO:
            self._close_quiet()
            return None, {"ok": False, "error": "obs_hello_failed",
                          "message": "First message from OBS was not Hello (op 0)."}
        return hello, None

    def _identify(self, hello, password):
        """Identify on the open socket. Returns (True, None) or
        (False, error); the socket is closed on failure, because OBS
        closes it after a rejected Identify."""
        identify: Dict[str, Any] = {"rpcVersion": 1}
        auth = hello.get("d", {}).get("authentication")
        if auth:
            if not password:
                self._close_quiet()
                return False, {
                    "ok": False,
                    "error": "obs_password_missing",
                    "message": (
                        "OBS requires a WebSocket password (challenge "
                        "received) but none is set."),
                }
            identify["authentication"] = _obs_auth(
                password, auth["salt"], auth["challenge"])
        try:
            self._ws.send_text(json.dumps({"op": OP_IDENTIFY, "d": identify}))
            identified = json.loads(self._ws.recv_text())
        except (WebSocketError, ValueError) as exc:
            self._close_quiet()
            return False, {"ok": False, "error": "obs_auth_failed",
                           "message": "No Identified reply from OBS: %s" % exc}
        if identified.get("op") != OP_IDENTIFIED:
            self._close_quiet()
            return False, {
                "ok": False,
                "error": "obs_auth_failed",
                "message": (
                    "OBS rejected the connection — wrong WebSocket password, "
                    "or OBS needs a restart after changing WebSocket "
                    "settings."),
            }
        return True, None

    def _close_quiet(self):
        try:
            if self._ws is not None:
                self._ws.close()
        except OSError:
            pass
        self._ws = None

    def connect(self) -> Dict[str, Any]:
        # One Hello first: it tells us whether OBS wants auth at all.
        # No auth -> identify with no password. Auth -> walk the
        # password candidates in order (env, OBS config, credentials
        # file), a fresh connection per candidate, because OBS closes
        # the socket after a rejected Identify. A stale config after a
        # password change in OBS is the usual reason the first
        # candidate fails. Source NAMES only are ever recorded or
        # reported, never a password value.
        self.password_sources_tried = []
        hello, err = self._hello()
        if err:
            return err
        if not hello.get("d", {}).get("authentication"):
            ok, err = self._identify(hello, None)
            if ok:
                self.password = None
                self.password_source = "none"
                return {"ok": True}
            return err or {"ok": False, "error": "obs_connect_failed"}
        candidates = _password_candidates(self._explicit_password)
        if not candidates:
            self._close_quiet()
            cfg = read_obs_config_status()
            return {
                "ok": False,
                "error": "obs_password_missing",
                "message": (
                    "OBS requires a WebSocket password but none is set. "
                    "Checked: OBS_WS_PASSWORD env, OBS's own config file, "
                    "and the tower credentials file — none had a password. "
                    "Set the password in OBS (Tools > WebSocket Server "
                    "Settings) and the gateway reads it from OBS's "
                    "config; or set it in the tray under Passwords / "
                    "Connections."),
                "password_sources_checked": [
                    "env:OBS_WS_PASSWORD", "obs_config", "credentials_file"],
                "obs_config_found": cfg["config_found"],
                "obs_config_path": cfg["config_path"],
            }
        first = True
        for source, pw in candidates:
            if not first:
                hello, err = self._hello()
                if err:
                    return err
            first = False
            self.password_sources_tried.append(source)
            ok, err = self._identify(hello, pw)
            if ok:
                self.password = pw
                self.password_source = source
                return {"ok": True}
            if not err or err.get("error") != "obs_auth_failed":
                return err or {"ok": False, "error": "obs_connect_failed"}
        return {
            "ok": False,
            "error": "obs_auth_failed",
            "message": (
                "OBS rejected every password tried (%s). The password must "
                "match the one in OBS (Tools > WebSocket Server Settings) — "
                "set it there and the gateway reads it from OBS's config, "
                "or set the same password in the tray under Passwords / "
                "Connections. OBS may also need a restart after changing "
                "WebSocket settings."
                % ", ".join(self.password_sources_tried)),
            "password_sources_tried": list(self.password_sources_tried),
        }

    def close(self):
        if self._ws is not None:
            self._ws.close()
            self._ws = None

    # -- requests ------------------------------------------------------------
    def request(self, request_type: str,
                request_data: Optional[Dict[str, Any]] = None) -> Dict[str, Any]:
        if self._ws is None:
            err = self.connect()
            if not err.get("ok"):
                return err
        self._request_id += 1
        rid = str(self._request_id)
        self._ws.send_text(json.dumps({
            "op": OP_REQUEST,
            "d": {"requestType": request_type,
                  "requestId": rid,
                  "requestData": request_data or {}},
        }))
        while True:
            try:
                message = json.loads(self._ws.recv_text())
            except (WebSocketError, ValueError) as exc:
                return {"ok": False, "error": "obs_request_failed",
                        "message": "No reply from OBS for %s: %s"
                        % (request_type, exc)}
            if message.get("op") == OP_REQUEST_RESPONSE:
                data = message.get("d", {})
                if data.get("requestId") != rid:
                    continue
                status = data.get("requestStatus", {})
                if not status.get("result"):
                    return {
                        "ok": False,
                        "error": "obs_request_error",
                        "request": request_type,
                        "message": "OBS refused %s: %s (code %s)"
                        % (request_type, status.get("comment", "unknown"),
                           status.get("code")),
                    }
                return {"ok": True, "request": request_type,
                        "result": data.get("responseData", {})}
            # op 5 (Event) messages are ignored while waiting for a reply.

    # -- Billet commands (one per gateway tool) ------------------------------
    def call(self, command: str, params: Optional[Dict[str, Any]] = None) -> Dict[str, Any]:
        params = params or {}
        handler = getattr(self, "_cmd_" + command, None)
        if handler is None:
            return {"ok": False, "error": "unknown_command",
                    "message": "Unknown OBS command: %r" % command}
        return handler(params)

    def _cmd_probe(self, params):
        err = self.connect()
        if not err.get("ok"):
            return err
        version = self.request("GetVersion")
        self.close()
        if not version.get("ok"):
            return version
        return {"ok": True, "checked": [
            {"check": "OBS WebSocket %s:%d" % (self.host, self.port), "ok": True},
            {"check": "auth", "ok": True},
        ], "password_source": self.password_source,
            "result": version["result"]}

    def _cmd_status(self, params):
        """What obs_status reports: OBS found? WebSocket up? Auth OK?
        Version? Scenes? Never claims OBS is working when it is not."""
        err = self.connect()
        if not err.get("ok"):
            cfg = read_obs_config_status()
            return {"ok": False, **err,
                    "app": "obs",
                    "password_source": self.password_source,
                    "password_sources_tried": list(
                        self.password_sources_tried),
                    "obs_config_found": cfg["config_found"],
                    "obs_config_server_enabled": cfg["server_enabled"],
                    "obs_config_has_password": cfg["has_password"],
                    "checked": [
                        {"check": "OBS WebSocket %s:%d" % (self.host, self.port),
                         "ok": False}],
                    "setup_step": (
                        "Open OBS Studio, then Tools > WebSocket Server "
                        "Settings: enable the server, port 4455, set a "
                        "password. The gateway reads the password from "
                        "OBS's own config file — nothing else to set. "
                        "See bridges/obs/OBS_SETUP.md.")}
        version = self.request("GetVersion")
        scenes = self.request("GetSceneList")
        self.close()
        out = {"ok": True, "app": "obs",
               "password_source": self.password_source,
               "checked": [
                   {"check": "OBS WebSocket %s:%d" % (self.host, self.port),
                    "ok": True},
                   {"check": "auth", "ok": True},
               ]}
        if version.get("ok"):
            out["obs_version"] = version["result"].get("obsVersion")
            out["obs_websocket_version"] = version["result"].get(
                "obsWebSocketVersion")
            out["rpc_version"] = version["result"].get("rpcVersion")
        if scenes.get("ok"):
            result = scenes["result"]
            out["scenes"] = [s.get("sceneName") for s in
                             result.get("scenes", [])]
            out["current_program_scene"] = result.get(
                "currentProgramSceneName")
        return out

    def _cmd_get_version(self, params):
        return self.request("GetVersion")

    def _cmd_scene_list(self, params):
        scenes = self.request("GetSceneList")
        if not scenes.get("ok"):
            return scenes
        scenes["result"]["current_program_scene"] = scenes["result"].get(
            "currentProgramSceneName")
        return scenes

    def _cmd_get_source_list(self, params):
        # Sources = scene items of a scene (default: current program scene).
        scene = params.get("scene")
        if not scene:
            current = self.request("GetSceneList")
            if not current.get("ok"):
                return current
            scene = current["result"].get("currentProgramSceneName")
        return self.request("GetSceneItemList", {"sceneName": scene})

    def _cmd_set_scene(self, params):
        return self.request("SetCurrentProgramScene",
                            {"sceneName": params["scene"]})

    def _cmd_record(self, params):
        action = params.get("action", "")
        if action == "start":
            return self.request("StartRecord")
        if action == "stop":
            return self.request("StopRecord")
        if action == "toggle":
            status = self.request("GetRecordStatus")
            if not status.get("ok"):
                return status
            if status["result"].get("outputActive"):
                return self.request("StopRecord")
            return self.request("StartRecord")
        return {"ok": False, "error": "unknown_action",
                "message": "record action must be start | stop | toggle, got %r" % action}

    def _cmd_stream(self, params):
        action = params.get("action", "")
        if action == "start":
            return self.request("StartStream")
        if action == "stop":
            return self.request("StopStream")
        if action == "toggle":
            status = self.request("GetStreamStatus")
            if not status.get("ok"):
                return status
            if status["result"].get("outputActive"):
                return self.request("StopStream")
            return self.request("StartStream")
        return {"ok": False, "error": "unknown_action",
                "message": "stream action must be start | stop | toggle, got %r" % action}

    def _cmd_stats(self, params):
        stats = self.request("GetStats")
        if not stats.get("ok"):
            return stats
        record = self.request("GetRecordStatus")
        stream = self.request("GetStreamStatus")
        stats["result"]["record"] = record.get("result", {})
        stats["result"]["stream"] = stream.get("result", {})
        return stats

    def _cmd_set_source_filter_enabled(self, params):
        return self.request("SetSourceFilterEnabled", {
            "sourceName": params["source"],
            "filterName": params["filter"],
            "filterEnabled": bool(params["enabled"]),
        })

    def _cmd_set_current_transition(self, params):
        return self.request("SetCurrentSceneTransition",
                            {"transitionName": params["transition"]})

    def _cmd_replay_buffer(self, params):
        action = params.get("action", "")
        if action == "start":
            return self.request("StartReplayBuffer")
        if action == "stop":
            return self.request("StopReplayBuffer")
        if action == "save":
            return self.request("SaveReplayBuffer")
        return {"ok": False, "error": "unknown_action",
                "message": "replay_buffer action must be start | stop | save, got %r"
                % action}


# ---------------------------------------------------------------------------
# CLI: one JSON object per line on stdin, one per line on stdout.
# ---------------------------------------------------------------------------

def main() -> int:
    client = BilletOBSClient()
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            req = json.loads(line)
        except json.JSONDecodeError as exc:
            print(json.dumps({"ok": False, "error": "bad_json", "message": str(exc)}))
            continue
        command = req.get("command", "")
        print(json.dumps(client.call(command, req.get("params") or {})))
        sys.stdout.flush()
    client.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
