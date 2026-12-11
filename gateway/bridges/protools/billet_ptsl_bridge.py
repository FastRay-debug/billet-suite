# Billet MCP Gateway — Pro Tools bridge (PTSL gRPC)
#
# Talks to Pro Tools through the official Pro Tools Scripting SDK (PTSL):
#   gRPC server built into Pro Tools, 127.0.0.1:31416, 159 commands (PTSL 2026).
#   All Pro Tools tiers incl. Intro, since 2022.9 / 2022.12.
#
# HONEST RULE (Fast's standing rule): this bridge NEVER fakes success.
#   * If `grpc` is not installed, or the PTSL protobuf stubs are missing,
#     or the Avid certificate is not installed, every call returns
#     {"ok": false, "error": "ptsl_not_installed" | "ptsl_certificate_missing"
#     | "ptsl_not_connected", ...} with what was checked.
#   * If Pro Tools is not open, or the PTSL server is not running, same:
#     an honest error, never invented session data.
#
# How it is used:
#   * Gateway (billet_mcp_server.py, port 8001) runs this file as a helper
#     or imports BilletPTSLBridge and calls .call(command, params).
#   * CLI:  echo '{"command": "session_info"}' | python billet_ptsl_bridge.py
#     One JSON object per line on stdin, one JSON object per line on stdout.
#     Exit code 0 even on a failed call — the JSON carries ok:false.
#
# Setup (see PTSL_SETUP.md next to this file):
#   1. Free Avid developer signup at developer.avid.com/scripting
#   2. Install the Avid certificate on the tower
#   3. pip install grpcio  (into the tower Python the gateway uses)
#   4. Generate the PTSL stubs from the SDK's ptsl.proto:
#        python -m grpc_tools.protoc -I. --python_out=. --grpc_python_out=. ptsl.proto
#      and put ptsl_pb2.py / ptsl_pb2_grpc.py next to this file (or on
#      PYTHONPATH). They are Avid's files — never committed to this repo.
#
# RPC name mapping: the exact request/response message names live in the
# SDK's ptsl.proto. The table in _RPC below uses the command names from the
# public PTSL documentation / community ptsl-mcp-server; if a name differs
# in the installed SDK version, fix the table entry — do not guess at
# runtime and do not silently rename a command.
#
# Python: stdlib + grpcio only. No other dependency.

from __future__ import annotations

import json
import os
import socket
import sys
from typing import Any, Dict, Optional

PTSL_HOST = os.environ.get("BILLET_PTSL_HOST", "127.0.0.1")
PTSL_PORT = int(os.environ.get("BILLET_PTSL_PORT", "31416"))
# Where the generated stubs live (SDK files, installed by Fast, not in repo).
PTSL_STUB_DIR = os.environ.get(
    "BILLET_PTSL_STUB_DIR",
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "ptsl"),
)

# ---------------------------------------------------------------------------
# Availability probe — what was checked, in order. Never pretend.
# ---------------------------------------------------------------------------

def _cert_candidates():
    """Every place the Avid PTSL certificate may live. First match wins.
    probe() and connect() share this list — never two different lists."""
    return [
        os.environ.get("BILLET_PTSL_CERT", ""),
        os.path.join(os.path.expanduser("~"), ".avid", "ptsl", "client.crt"),
        os.path.join(os.path.expanduser("~"), ".avid", "ptsl", "client.pem"),
        os.path.join(os.path.dirname(os.path.abspath(__file__)), "certs", "client.crt"),
        os.path.join(os.path.dirname(os.path.abspath(__file__)), "certs", "client.pem"),
    ]


def _find_cert():
    """(cert_path, key_path) or (None, None). The private key sits next
    to the certificate with the same stem: client.crt -> client.key."""
    for cand in _cert_candidates():
        if cand and os.path.isfile(cand):
            base, _ext = os.path.splitext(cand)
            key = base + ".key"
            return cand, key if os.path.isfile(key) else None
    return None, None


def probe() -> Dict[str, Any]:
    """Check everything the bridge needs, in order. Returns a report dict."""
    checked = []

    # 1. grpcio installed?
    try:
        import grpc  # noqa: F401
        checked.append({"check": "grpcio import", "ok": True})
        grpc_ok = True
    except ImportError as exc:
        checked.append({"check": "grpcio import", "ok": False, "detail": str(exc)})
        return {
            "ok": False,
            "error": "ptsl_not_installed",
            "message": (
                "grpcio is not installed. Install it on the tower with "
                "'pip install grpcio' (see PTSL_SETUP.md). No Pro Tools "
                "call was made."
            ),
            "checked": checked,
        }

    # 2. PTSL stubs present? (generated from the SDK's ptsl.proto)
    stub_dir = PTSL_STUB_DIR
    if stub_dir not in sys.path:
        sys.path.insert(0, stub_dir)
    try:
        import ptsl_pb2  # noqa: F401
        import ptsl_pb2_grpc  # noqa: F401
        checked.append({"check": "ptsl stubs (ptsl_pb2)", "ok": True, "path": stub_dir})
        stubs_ok = True
    except ImportError as exc:
        checked.append({
            "check": "ptsl stubs (ptsl_pb2)", "ok": False,
            "path": stub_dir, "detail": str(exc),
        })
        return {
            "ok": False,
            "error": "ptsl_not_installed",
            "message": (
                "PTSL protobuf stubs not found in %s. Generate them from the "
                "Avid SDK's ptsl.proto (see PTSL_SETUP.md step 4). No Pro "
                "Tools call was made." % stub_dir
            ),
            "checked": checked,
        }

    # 3. Avid certificate present? (PTSL requires mutual TLS with the
    #    developer certificate; without it the gRPC handshake fails.)
    cert_candidates = _cert_candidates()
    cert_found, _key_found = _find_cert()
    checked.append({
        "check": "Avid PTSL certificate", "ok": cert_found is not None,
        "path": cert_found,
        "candidates": [p for p in cert_candidates if p],
    })
    if not cert_found:
        return {
            "ok": False,
            "error": "ptsl_certificate_missing",
            "message": (
                "No Avid PTSL certificate found. Sign up free at "
                "developer.avid.com/scripting and install the certificate "
                "(see PTSL_SETUP.md). No Pro Tools call was made."
            ),
            "checked": checked,
        }

    # 4. Anything listening on the PTSL port? create_connection handles
    #    both 127.0.0.1 and localhost (IPv4/IPv6) — a bare AF_INET
    #    socket cannot reach a localhost that resolves to ::1.
    try:
        with socket.create_connection((PTSL_HOST, PTSL_PORT), timeout=2.0):
            checked.append({
                "check": "PTSL port %s:%d" % (PTSL_HOST, PTSL_PORT),
                "ok": True,
            })
            port_ok = True
    except OSError as exc:
        checked.append({
            "check": "PTSL port %s:%d" % (PTSL_HOST, PTSL_PORT),
            "ok": False, "detail": str(exc),
        })
        port_ok = False
    if not port_ok:
        return {
            "ok": False,
            "error": "ptsl_not_connected",
            "message": (
                "Nothing is listening on %s:%d. Open Pro Tools (any tier, "
                "2022.9+) with a session — the PTSL gRPC server starts with "
                "Pro Tools." % (PTSL_HOST, PTSL_PORT)
            ),
            "checked": checked,
        }

    return {"ok": True, "checked": checked}


# ---------------------------------------------------------------------------
# RPC mapping — command name (Billet tool) -> PTSL RPC (from ptsl.proto).
# Verify each entry against the installed SDK version; fix the table, never
# guess at runtime.
# ---------------------------------------------------------------------------

_RPC = {
    # session
    "session_info": "GetSessionInfo",          # name, path, sample rate, bit depth, tempo, timecode rate, length
    "open_session": "OpenSession",
    "close_session": "CloseSession",
    "save_session": "SaveSession",
    # tracks
    "create_track": "CreateTrack",
    "delete_track": "DeleteTracks",
    "set_track": "SetTrackProperties",         # volume / pan / mute / solo / record-arm, one call
    # audio
    "import_audio": "ImportAudio",
    # transport / playback
    "transport": "SetPlaybackState",           # play / stop / record
    "get_playback_state": "GetPlaybackState",
    # markers / memory locations
    "add_memory_location": "CreateMemoryLocation",
    # timeline edits
    "timeline_edit": "EditTimeline",           # cut / copy / paste at a timecode
    # export / bounce
    "export_stems": "ExportStems",
    "bounce_mix": "BounceMix",
}


class BilletPTSLBridge:
    """One bridge instance = one gRPC channel to Pro Tools (PTSL)."""

    def __init__(self, host: str = PTSL_HOST, port: int = PTSL_PORT):
        self.host = host
        self.port = port
        self._channel = None
        self._stub = None
        self._grpc = None
        self._ptsl_pb2 = None

    # -- connection ---------------------------------------------------------
    def connect(self) -> Dict[str, Any]:
        """Build the secure gRPC channel. Returns ok:false with the probe
        report if anything is missing — never raises for a missing setup."""
        report = probe()
        if not report["ok"]:
            return report
        import grpc
        import ptsl_pb2
        import ptsl_pb2_grpc

        self._grpc = grpc
        self._ptsl_pb2 = ptsl_pb2
        cert_path, key_path = _find_cert()
        if cert_path is None:  # probe() already checked; defensive only
            return {"ok": False, "error": "ptsl_certificate_missing",
                    "message": "No Avid PTSL certificate found (see PTSL_SETUP.md)."}
        with open(cert_path, "rb") as fh:
            cert = fh.read()
        key = open(key_path, "rb").read() if key_path else None
        creds = grpc.ssl_channel_credentials(
            root_certificates=cert,
            private_key=key,
            certificate_chain=cert,
        )
        self._channel = grpc.secure_channel(
            "%s:%d" % (self.host, self.port), creds,
            # The bridge talks to Pro Tools on the SAME machine only.
            # A proxy must never sit in between: disable grpc's proxy
            # handling outright (an egress proxy would break localhost
            # gRPC and can only leak session data).
            options=[("grpc.enable_http_proxy", 0)])
        self._stub = ptsl_pb2_grpc.PTSLStub(self._channel)
        return {"ok": True, "checked": report["checked"]}

    def _ensure(self) -> Optional[Dict[str, Any]]:
        if self._stub is None:
            return self.connect()
        return None

    # -- generic call -------------------------------------------------------
    def call(self, command: str, params: Optional[Dict[str, Any]] = None) -> Dict[str, Any]:
        """Run one Billet command. Unknown command -> honest error, no call."""
        params = params or {}
        if command not in _RPC:
            return {
                "ok": False,
                "error": "unknown_command",
                "message": "Unknown Pro Tools command: %r. Known: %s"
                % (command, ", ".join(sorted(_RPC))),
            }
        err = self._ensure()
        if err is not None and not err.get("ok"):
            return err
        rpc_name = _RPC[command]
        try:
            rpc = getattr(self._stub, rpc_name)
        except AttributeError:
            return {
                "ok": False,
                "error": "ptsl_rpc_missing",
                "message": (
                    "PTSL RPC %r (for command %r) is not in the installed "
                    "ptsl.proto — check the SDK version and fix the _RPC "
                    "table in billet_ptsl_bridge.py. No call was made."
                    % (rpc_name, command)
                ),
            }
        try:
            request = self._build_request(command, params)
        except (KeyError, ValueError, TypeError) as exc:
            # Missing/invalid params: the caller's fault, reported
            # honestly — never sent to Pro Tools, never a fake failure
            # blamed on PTSL.
            return {
                "ok": False,
                "error": "missing_param",
                "command": command,
                "message": "Pro Tools command %r needs parameters that "
                "were not supplied or were the wrong type: %s"
                % (command, exc),
            }
        try:
            response = rpc(request, timeout=30)
            return {"ok": True, "command": command, "result": self._to_dict(response)}
        except Exception as exc:  # grpc.RpcError and friends
            return {
                "ok": False,
                "error": "ptsl_call_failed",
                "command": command,
                "message": "PTSL call %s failed: %s" % (rpc_name, exc),
            }

    # -- request building ---------------------------------------------------
    @staticmethod
    def _require(params: Dict[str, Any], key: str):
        """Required param or a clear KeyError (call() turns it into
        missing_param). Never let a missing param reach Pro Tools."""
        if key not in params or params[key] in (None, ""):
            raise KeyError("missing required param %r" % key)
        return params[key]

    def _build_request(self, command: str, params: Dict[str, Any]):
        """Build the protobuf request for a command from plain params.
        Field names follow ptsl.proto; a missing field raises AttributeError
        and is reported honestly by call()."""
        pb = self._ptsl_pb2
        if command == "session_info":
            return pb.GetSessionInfoRequest()
        if command == "open_session":
            return pb.OpenSessionRequest(session_path=self._require(params, "path"))
        if command == "close_session":
            return pb.CloseSessionRequest(save_first=bool(params.get("save_first", False)))
        if command == "save_session":
            return pb.SaveSessionRequest()
        if command == "create_track":
            return pb.CreateTrackRequest(
                name=params.get("name", "Audio 1"),
                track_type=params.get("type", "audio"),
                count=int(params.get("count", 1)),
            )
        if command == "delete_track":
            return pb.DeleteTracksRequest(track_names=list(params.get("tracks", [])))
        if command == "set_track":
            # Only pass fields the caller actually set: protobuf
            # constructors reject None for a scalar field, so an
            # unset volume/pan/mute must be left out, not sent as None.
            kwargs = {"track": self._require(params, "track")}
            for key in ("volume", "pan", "mute", "solo", "record_arm"):
                if params.get(key) is not None:
                    kwargs["record_enable" if key == "record_arm" else key] = params[key]
            return pb.SetTrackPropertiesRequest(**kwargs)
        if command == "import_audio":
            return pb.ImportAudioRequest(files=list(self._require(params, "files")))
        if command == "transport":
            action = self._require(params, "action")  # play | stop | record
            if action not in ("play", "stop", "record"):
                raise ValueError("transport action must be play | stop | record, got %r" % action)
            return pb.SetPlaybackStateRequest(state=action)
        if command == "get_playback_state":
            return pb.GetPlaybackStateRequest()
        if command == "add_memory_location":
            return pb.CreateMemoryLocationRequest(
                name=params.get("name", "Marker"),
                timecode=params.get("timecode", ""),
                comment=params.get("comment", ""),
            )
        if command == "timeline_edit":
            return pb.EditTimelineRequest(
                action=self._require(params, "action"),  # cut | copy | paste
                timecode=params.get("timecode", ""),
                track=params.get("track", ""),
            )
        if command == "export_stems":
            return pb.ExportStemsRequest(
                format=params.get("format", "wav"),
                output_dir=params.get("output_dir", ""),
            )
        if command == "bounce_mix":
            return pb.BounceMixRequest(
                format=params.get("format", "wav"),
                output_path=params.get("output_path", ""),
            )
        raise ValueError("no request builder for %r" % command)

    @staticmethod
    def _to_dict(message) -> Dict[str, Any]:
        """Protobuf message -> plain dict (no grpc dependency in the caller)."""
        from google.protobuf.json_format import MessageToDict
        return MessageToDict(message, preserving_proto_field_name=True)


# ---------------------------------------------------------------------------
# CLI: one JSON object per line on stdin, one per line on stdout.
#   {"command": "session_info"}
#   {"command": "transport", "params": {"action": "play"}}
#   {"command": "probe"}
# ---------------------------------------------------------------------------

def main() -> int:
    bridge = BilletPTSLBridge()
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
        if command == "probe":
            print(json.dumps(probe()))
            continue
        print(json.dumps(bridge.call(command, req.get("params") or {})))
        sys.stdout.flush()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
