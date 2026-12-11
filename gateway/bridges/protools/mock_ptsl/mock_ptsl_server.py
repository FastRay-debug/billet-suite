# MOCK PTSL server — test harness only, never the real Pro Tools.
#
# Implements the mock_ptsl.proto service with canned replies and serves
# it over TLS on 127.0.0.1:31416, the way the real PTSL server does.
# The Billet bridge connects to it with the same code path it uses
# against real Pro Tools (secure channel + Avid-style cert files), so
# this tests the bridge end to end — except the Pro Tools side itself.
#
# Usage (from bridges/protools/):
#   python mock_ptsl/run_mock_ptsl_test.py
# That script generates the stubs, the self-signed cert, starts this
# server, runs the bridge CLI against it, and stops the server.
#
# Run directly:
#   python mock_ptsl/mock_ptsl_server.py --cert cert.pem --key key.pem [--port 31416]
# Stop with Ctrl+C.

from __future__ import annotations

import argparse
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import grpc
from concurrent import futures

import mock_ptsl_pb2
import mock_ptsl_pb2_grpc


class MockPTSL(mock_ptsl_pb2_grpc.PTSLServicer):
    """Canned replies. Every reply echoes what it was given, so the
    test can check the bridge sent the right request."""

    def GetSessionInfo(self, request, context):
        return mock_ptsl_pb2.GetSessionInfoResponse(
            session_name="Mock Session", session_path="C:\\Mock\\Mock.ptx",
            sample_rate=48000.0, bit_depth=24, tempo=120.0,
            timecode_rate="24", length=180.0)

    def OpenSession(self, request, context):
        return mock_ptsl_pb2.OpenSessionResponse(opened=True)

    def CloseSession(self, request, context):
        return mock_ptsl_pb2.CloseSessionResponse(closed=True)

    def SaveSession(self, request, context):
        return mock_ptsl_pb2.SaveSessionResponse(saved=True)

    def CreateTrack(self, request, context):
        names = [request.name or "Audio 1"] * max(1, request.count)
        return mock_ptsl_pb2.CreateTrackResponse(created=names)

    def DeleteTracks(self, request, context):
        return mock_ptsl_pb2.DeleteTracksResponse(deleted=list(request.track_names))

    def SetTrackProperties(self, request, context):
        return mock_ptsl_pb2.SetTrackPropertiesResponse(track=request.track)

    def ImportAudio(self, request, context):
        return mock_ptsl_pb2.ImportAudioResponse(imported=list(request.files))

    def SetPlaybackState(self, request, context):
        return mock_ptsl_pb2.SetPlaybackStateResponse(state=request.state)

    def GetPlaybackState(self, request, context):
        return mock_ptsl_pb2.GetPlaybackStateResponse(
            state="playing", is_playing=True, is_recording=False,
            playhead_seconds=12.5)

    def CreateMemoryLocation(self, request, context):
        return mock_ptsl_pb2.CreateMemoryLocationResponse(name=request.name)

    def EditTimeline(self, request, context):
        return mock_ptsl_pb2.EditTimelineResponse(action=request.action)

    def ExportStems(self, request, context):
        return mock_ptsl_pb2.ExportStemsResponse(
            files=[request.output_dir + "\\Mock_Mix.wav"])

    def BounceMix(self, request, context):
        return mock_ptsl_pb2.BounceMixResponse(output_path=request.output_path)


def serve(port, cert_file, key_file):
    with open(cert_file, "rb") as fh:
        cert = fh.read()
    with open(key_file, "rb") as fh:
        key = fh.read()
    # Self-signed test cert: the server trusts it as its own root, and
    # the bridge (client) is given the same cert as its root — so the
    # TLS handshake works with the same code path as real mutual TLS.
    server_creds = grpc.ssl_server_credentials(
        [(key, cert)], root_certificates=cert, require_client_auth=True)
    server = grpc.server(futures.ThreadPoolExecutor(max_workers=4))
    mock_ptsl_pb2_grpc.add_PTSLServicer_to_server(MockPTSL(), server)
    # [::] = dual-stack: reachable as 127.0.0.1 AND localhost (::1).
    # (In the Linux test sandbox, gRPC to the literal 127.0.0.1 is
    # intercepted; localhost/::1 works. Real PTSL on Windows is
    # 127.0.0.1 — the bridge default stays 127.0.0.1.)
    server.add_secure_port("[::]:%d" % port, server_creds)
    server.start()
    print("mock PTSL listening on 127.0.0.1:%d" % port, flush=True)
    try:
        while True:
            time.sleep(3600)
    except KeyboardInterrupt:
        server.stop(0)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=31416)
    ap.add_argument("--cert", required=True)
    ap.add_argument("--key", required=True)
    a = ap.parse_args()
    serve(a.port, a.cert, a.key)
