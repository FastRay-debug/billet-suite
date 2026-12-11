# Billet MCP Gateway — OBS client test with a MOCK obs-websocket v5 server.
#
# Runs on Linux (no OBS, no Windows needed). The mock speaks the real
# obs-websocket v5 protocol: HTTP Upgrade handshake, WS framing, Hello
# (op 0, with an auth challenge), Identify (op 1), Identified (op 2),
# Request (op 6) / RequestResponse (op 7). It proves the client does
# the handshake, the SHA-256 challenge auth, request/response matching,
# and honest errors — it does NOT prove OBS itself works on Windows.
#
#   python3 test_obs_client.py
# Exit 0 = all checks passed.

from __future__ import annotations

import base64
import hashlib
import json
import os
import socket
import struct
import sys
import threading

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import obs_client  # noqa: E402

PASSWORD = "billet-test-password"
SALT = "testsalt1234"
CHALLENGE = "testchallenge5678"
WS_MAGIC = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"


def _expected_auth(password, salt, challenge):
    secret = base64.b64encode(
        hashlib.sha256((password + salt).encode()).digest()).decode()
    return base64.b64encode(
        hashlib.sha256((secret + challenge).encode()).digest()).decode()


# --- minimal WS framing (server side: unmasked frames) ----------------------

def _recv_exact(conn, n):
    data = b""
    while len(data) < n:
        chunk = conn.recv(n - len(data))
        if not chunk:
            raise ConnectionError("client closed the connection")
        data += chunk
    return data


def _send_frame(conn, payload: bytes):
    header = bytearray([0x81])
    length = len(payload)
    if length < 126:
        header.append(length)
    elif length < 65536:
        header.append(126)
        header += struct.pack(">H", length)
    else:
        header.append(127)
        header += struct.pack(">Q", length)
    conn.sendall(bytes(header) + payload)


def _recv_frame(conn):
    b1, b2 = _recv_exact(conn, 2)
    opcode = b1 & 0x0F
    length = b2 & 0x7F
    if length == 126:
        length = struct.unpack(">H", _recv_exact(conn, 2))[0]
    elif length == 127:
        length = struct.unpack(">Q", _recv_exact(conn, 8))[0]
    mask = _recv_exact(conn, 4) if (b2 & 0x80) else None
    payload = _recv_exact(conn, length)
    if mask:
        payload = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
    if opcode == 0x8:
        raise ConnectionError("client sent close")
    return payload.decode("utf-8")


class MockOBSServer(threading.Thread):
    """One-connection mock OBS. Set require_auth False for a no-password OBS."""

    def __init__(self, require_auth=True):
        super().__init__(daemon=True)
        self.require_auth = require_auth
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        self.sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.sock.bind(("127.0.0.1", 0))
        self.port = self.sock.getsockname()[1]
        self.sock.listen(1)
        self.recording = False
        self.current_scene = "Scene 1"
        self.seen_requests = []
        self._stop = False

    def run(self):
        # Accept connections in sequence: the client reconnects after
        # status/probe (those close the socket), and each test case
        # opens its own connection. Real OBS accepts many connections
        # too; a one-shot mock would hide reconnect bugs.
        self.sock.settimeout(0.5)
        while not self._stop:
            try:
                conn, _ = self.sock.accept()
            except socket.timeout:
                continue
            except OSError:
                return
            try:
                self._handle(conn)
            except (ConnectionError, OSError, ValueError):
                pass
            finally:
                try:
                    conn.close()
                except OSError:
                    pass
        self.sock.close()

    def stop(self):
        self._stop = True

    def _handle(self, conn):
        request = b""
        while b"\r\n\r\n" not in request:
            chunk = conn.recv(4096)
            if not chunk:
                return
            request += chunk
        key = None
        for line in request.decode("latin-1").split("\r\n"):
            if line.lower().startswith("sec-websocket-key:"):
                key = line.split(":", 1)[1].strip()
        accept = base64.b64encode(
            hashlib.sha1((key + WS_MAGIC).encode()).digest()).decode()
        conn.sendall(("HTTP/1.1 101 Switching Protocols\r\n"
                      "Upgrade: websocket\r\n"
                      "Connection: Upgrade\r\n"
                      "Sec-WebSocket-Accept: %s\r\n\r\n" % accept).encode())
        hello = {"op": 0, "d": {"obsWebSocketVersion": "5.5.0",
                                "rpcVersion": 1}}
        if self.require_auth:
            hello["d"]["authentication"] = {"salt": SALT,
                                            "challenge": CHALLENGE}
        _send_frame(conn, json.dumps(hello).encode())
        identify = json.loads(_recv_frame(conn))
        assert identify.get("op") == 1, "expected Identify (op 1)"
        if self.require_auth:
            want = _expected_auth(PASSWORD, SALT, CHALLENGE)
            got = identify.get("d", {}).get("authentication")
            if got != want:
                return  # wrong password: close without Identified
        _send_frame(conn, json.dumps({"op": 2, "d": {}}).encode())
        while True:
            msg = json.loads(_recv_frame(conn))
            if msg.get("op") != 6:
                continue
            d = msg.get("d", {})
            rtype, rid = d.get("requestType"), d.get("requestId")
            self.seen_requests.append(rtype)
            resp = self._answer(rtype, d.get("requestData") or {})
            _send_frame(conn, json.dumps({
                "op": 7, "d": {"requestType": rtype, "requestId": rid,
                               "requestStatus": resp[0],
                               "responseData": resp[1]}}).encode())

    def _answer(self, rtype, data):
        ok = {"result": True, "code": 0}
        if rtype == "GetVersion":
            return ok, {"obsVersion": "31.0.1", "obsWebSocketVersion": "5.5.0",
                        "rpcVersion": 1, "availableRequests": ["GetVersion"],
                        "supportedImageFormats": ["png"]}
        if rtype == "GetSceneList":
            return ok, {"currentProgramSceneName": self.current_scene,
                        "scenes": [{"sceneName": "Scene 1", "sceneIndex": 0},
                                   {"sceneName": "Scene 2", "sceneIndex": 1}]}
        if rtype == "SetCurrentProgramScene":
            self.current_scene = data.get("sceneName", self.current_scene)
            return ok, {}
        if rtype == "GetSceneItemList":
            return ok, {"sceneItems": [
                {"sourceName": "Camera", "sceneItemId": 1},
                {"sourceName": "Mic", "sceneItemId": 2}]}
        if rtype == "GetRecordStatus":
            return ok, {"outputActive": self.recording,
                        "outputPaused": False, "outputTimecode": "00:00:00.00"}
        if rtype == "StartRecord":
            self.recording = True
            return ok, {}
        if rtype == "StopRecord":
            self.recording = False
            return ok, {"outputPath": "C:/Videos/test.mkv"}
        if rtype == "GetStreamStatus":
            return ok, {"outputActive": False}
        if rtype == "GetStats":
            return ok, {"cpuUsage": 1.5, "memoryUsage": 512.0,
                        "activeFps": 60.0, "averageFrameRenderTime": 1.0,
                        "renderSkippedFrames": 0, "outputSkippedFrames": 0,
                        "webSocketSessionIncomingMessages": 10,
                        "webSocketSessionOutgoingMessages": 10}
        if rtype in ("SetSourceFilterEnabled", "SetCurrentSceneTransition",
                     "StartReplayBuffer", "StopReplayBuffer",
                     "SaveReplayBuffer", "StartStream", "StopStream"):
            return ok, {}
        return {"result": False, "code": 400,
                "comment": "Unknown request %s" % rtype}, {}


# --- checks -----------------------------------------------------------------

PASSED = []
FAILED = []


def check(name, cond, detail=""):
    if cond:
        PASSED.append(name)
        print("  [OK] %s" % name)
    else:
        FAILED.append(name)
        print("  [FAIL] %s %s" % (name, detail))


def main():
    print("OBS client mock-server tests (no OBS needed)")
    # 1. Connection refused: honest error, never a crash.
    c = obs_client.BilletOBSClient(port=1)
    r = c.call("status")
    check("connection refused -> ok:false obs_not_connected",
          not r.get("ok") and r.get("error") == "obs_not_connected", str(r))
    check("connection refused -> setup step included",
          "OBS_SETUP.md" in r.get("setup_step", ""), str(r))

    # 2. Auth flow, correct password.
    server = MockOBSServer(require_auth=True)
    server.start()
    c = obs_client.BilletOBSClient(port=server.port, password=PASSWORD)
    r = c.call("status")
    check("status with password -> ok:true", r.get("ok") is True, str(r))
    check("status reports OBS version", r.get("obs_version") == "31.0.1", str(r))
    check("status reports scenes",
          r.get("scenes") == ["Scene 1", "Scene 2"], str(r))
    check("status reports current scene",
          r.get("current_program_scene") == "Scene 1", str(r))
    r = c.call("get_version")
    check("get_version -> 31.0.1",
          r.get("ok") and r["result"].get("obsVersion") == "31.0.1", str(r))
    r = c.call("scene_list")
    check("scene_list -> 2 scenes",
          r.get("ok") and len(r["result"]["scenes"]) == 2, str(r))
    r = c.call("set_scene", {"scene": "Scene 2"})
    check("set_scene -> ok", r.get("ok") is True, str(r))
    r = c.call("scene_list")
    check("set_scene took effect (current = Scene 2)",
          r.get("result", {}).get("current_program_scene") == "Scene 2" or
          r.get("result", {}).get("currentProgramSceneName") == "Scene 2", str(r))
    r = c.call("get_source_list", {"scene": "Scene 1"})
    check("get_source_list -> Camera + Mic",
          r.get("ok") and len(r["result"]["sceneItems"]) == 2, str(r))
    r = c.call("record", {"action": "toggle"})
    check("record toggle (off->on) -> ok", r.get("ok") is True, str(r))
    r = c.call("stats")
    check("stats -> record active",
          r.get("ok") and r["result"].get("record", {}).get("outputActive") is True,
          str(r))
    r = c.call("record", {"action": "stop"})
    check("record stop -> ok + output path",
          r.get("ok") and "outputPath" in r.get("result", {}), str(r))
    r = c.call("set_source_filter_enabled",
               {"source": "Camera", "filter": "Blur", "enabled": True})
    check("set_source_filter_enabled -> ok", r.get("ok") is True, str(r))
    r = c.call("set_current_transition", {"transition": "Fade"})
    check("set_current_transition -> ok", r.get("ok") is True, str(r))
    r = c.call("replay_buffer", {"action": "save"})
    check("replay_buffer save -> ok", r.get("ok") is True, str(r))
    r = c.call("no_such_command")
    check("unknown command -> ok:false unknown_command",
          not r.get("ok") and r.get("error") == "unknown_command", str(r))
    c.close()

    # 3. Wrong password: honest auth failure.
    server2 = MockOBSServer(require_auth=True)
    server2.start()
    c2 = obs_client.BilletOBSClient(port=server2.port, password="wrong")
    r = c2.call("status")
    check("wrong password -> ok:false obs_auth_failed",
          not r.get("ok") and r.get("error") == "obs_auth_failed", str(r))
    c2.close()

    # 4. No password set on client, server requires one.
    server3 = MockOBSServer(require_auth=True)
    server3.start()
    c3 = obs_client.BilletOBSClient(port=server3.port, password="")
    r = c3.call("status")
    check("password required but none set -> obs_password_missing",
          not r.get("ok") and r.get("error") == "obs_password_missing", str(r))
    c3.close()

    # 5. No-auth OBS (auth disabled in OBS settings).
    server4 = MockOBSServer(require_auth=False)
    server4.start()
    c4 = obs_client.BilletOBSClient(port=server4.port, password="")
    r = c4.call("status")
    check("no-auth OBS -> ok:true", r.get("ok") is True, str(r))
    c4.close()

    # 6. v0.6.3: password auto-read from OBS's own config file.
    import tempfile
    os.environ.pop("OBS_WS_PASSWORD", None)
    obs_client.OBS_PASSWORD = ""
    cfgdir = tempfile.mkdtemp(prefix="billet-obs-config-")
    cfgpath = os.path.join(cfgdir, "config.json")
    with open(cfgpath, "w", encoding="utf-8") as fh:
        json.dump({"server_enabled": True, "server_port": 4455,
                   "server_password": PASSWORD}, fh)
    os.environ["BILLET_OBS_CONFIG_FILE"] = cfgpath
    os.environ.pop("BILLET_OBS_CREDENTIALS_FILE", None)
    server5 = MockOBSServer(require_auth=True)
    server5.start()
    c5 = obs_client.BilletOBSClient(port=server5.port)  # no password arg
    r = c5.call("status")
    check("auto-read OBS config password -> ok:true",
          r.get("ok") is True, str(r))
    check("auto-read reports password_source obs_config",
          r.get("password_source") == "obs_config", str(r))
    check("config status reports found + has_password, never the value",
          (lambda s: s.get("config_found") is True
           and s.get("has_password") is True
           and s.get("server_enabled") is True
           and PASSWORD not in json.dumps(s))(
              obs_client.read_obs_config_status()), "")
    c5.close()

    # 7. v0.6.3: stale/wrong OBS config falls back to credentials file.
    with open(cfgpath, "w", encoding="utf-8") as fh:
        json.dump({"server_enabled": True, "server_port": 4455,
                   "server_password": "stale-wrong-password"}, fh)
    creddir = tempfile.mkdtemp(prefix="billet-obs-creds-")
    credpath = os.path.join(creddir, "obs-ws-password.txt")
    os.environ["BILLET_OBS_CREDENTIALS_FILE"] = credpath
    w = obs_client.write_obs_credentials_password(PASSWORD)
    check("write credentials file -> ok", w.get("ok") is True, str(w))
    server6 = MockOBSServer(require_auth=True)
    server6.start()
    c6 = obs_client.BilletOBSClient(port=server6.port)
    r = c6.call("status")
    check("stale config + good credentials file -> ok:true",
          r.get("ok") is True, str(r))
    check("fallback reports password_source credentials_file",
          r.get("password_source") == "credentials_file", str(r))
    check("fallback tried both sources, names only, never the value",
          r.get("password_sources_tried") is None or
          PASSWORD not in json.dumps(r.get("password_sources_tried") or []),
          str(r))
    c6.close()
    w = obs_client.write_obs_credentials_password("")
    check("empty password removes the credentials file",
          w.get("ok") is True and w.get("removed") is True
          and not os.path.exists(credpath), str(w))

    # 8. v0.6.3: no password anywhere -> missing, with sources checked.
    with open(cfgpath, "w", encoding="utf-8") as fh:
        json.dump({"server_enabled": True, "server_port": 4455,
                   "server_password": ""}, fh)
    server7 = MockOBSServer(require_auth=True)
    server7.start()
    c7 = obs_client.BilletOBSClient(port=server7.port)
    r = c7.call("status")
    check("no password anywhere -> obs_password_missing",
          not r.get("ok") and r.get("error") == "obs_password_missing", str(r))
    check("missing error names the sources checked",
          "obs_config" in (r.get("password_sources_checked") or []), str(r))
    c7.close()
    os.environ.pop("BILLET_OBS_CONFIG_FILE", None)
    os.environ.pop("BILLET_OBS_CREDENTIALS_FILE", None)

    print("\n%d passed, %d failed" % (len(PASSED), len(FAILED)))
    return 1 if FAILED else 0


if __name__ == "__main__":
    raise SystemExit(main())
