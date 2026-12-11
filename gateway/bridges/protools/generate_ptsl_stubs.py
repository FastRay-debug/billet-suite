# Billet MCP Gateway — generate the PTSL gRPC stubs from Avid's SDK
#
# The PTSL protobuf stubs (ptsl_pb2.py / ptsl_pb2_grpc.py) are Avid's
# files: they are generated from the SDK's ptsl.proto and live on the
# tower only — never in this repo, never in chat, never in a log.
#
# Run this ONCE on the tower, after the free Avid developer signup
# (developer.avid.com/scripting) and after downloading the Pro Tools
# Scripting SDK:
#
#   python bridges\protools\generate_ptsl_stubs.py --sdk-dir C:\path\to\ptsl-sdk
#
# What it does, in order — and it stops with a clear error at the first
# step that fails, instead of pretending the stubs exist:
#   1. Checks python -m grpc_tools.protoc works (pip install grpcio-tools
#      if it does not — the script offers the exact command, it does not
#      install anything by itself).
#   2. Checks ptsl.proto exists in --sdk-dir (or --proto).
#   3. Runs protoc and writes ptsl_pb2.py / ptsl_pb2_grpc.py into
#      bridges/protools/ptsl/ (this folder, next to billet_ptsl_bridge.py).
#   4. Verifies the generated files import and that every RPC name the
#      bridge uses (see _RPC in billet_ptsl_bridge.py) exists on the
#      generated PTSLStub. If an RPC was renamed in the installed SDK
#      version, it lists the missing names and tells you to fix the
#      _RPC table — it does not guess.
#
# Honest limits: this script cannot download the SDK (Avid account
# required) and cannot verify the stubs against a real Pro Tools — that
# needs Pro Tools open on the tower (see PTSL_SETUP.md step 5).
#
# Python: stdlib only, plus grpcio-tools for the protoc step.

from __future__ import annotations

import argparse
import importlib.util
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(HERE, "ptsl")

# RPC names the bridge calls. Must match the generated PTSLStub.
# Keep in sync with _RPC in billet_ptsl_bridge.py.
EXPECTED_RPCS = [
    "GetSessionInfo", "OpenSession", "CloseSession", "SaveSession",
    "CreateTrack", "DeleteTracks", "SetTrackProperties", "ImportAudio",
    "SetPlaybackState", "GetPlaybackState", "CreateMemoryLocation",
    "EditTimeline", "ExportStems", "BounceMix",
]


def fail(message: str) -> int:
    print("FAILED: " + message)
    return 1


def main() -> int:
    ap = argparse.ArgumentParser(
        description="Generate PTSL gRPC stubs from the Avid SDK's ptsl.proto")
    ap.add_argument("--sdk-dir", default="",
                    help="Folder containing ptsl.proto (the downloaded SDK)")
    ap.add_argument("--proto", default="",
                    help="Full path to ptsl.proto (overrides --sdk-dir)")
    ap.add_argument("--out-dir", default=OUT_DIR,
                    help="Where to write ptsl_pb2.py / ptsl_pb2_grpc.py")
    args = ap.parse_args()

    proto = args.proto
    if not proto and args.sdk_dir:
        proto = os.path.join(args.sdk_dir, "ptsl.proto")
    if not proto:
        return fail(
            "no SDK given. Pass --sdk-dir <folder with ptsl.proto> "
            "(download the free SDK at developer.avid.com/scripting).")
    if not os.path.isfile(proto):
        return fail("ptsl.proto not found at %s — check --sdk-dir." % proto)
    print("proto: %s" % proto)

    # 1. grpc_tools.protoc available?
    check = subprocess.run(
        [sys.executable, "-m", "grpc_tools.protoc", "--help"],
        capture_output=True, text=True)
    if check.returncode != 0:
        return fail(
            "grpcio-tools is not installed in this Python (%s).\n"
            "Install it first:  pip install grpcio grpcio-tools\n"
            "then run this script again." % sys.executable)

    # 2-3. Generate.
    os.makedirs(args.out_dir, exist_ok=True)
    proto_dir = os.path.dirname(os.path.abspath(proto))
    cmd = [sys.executable, "-m", "grpc_tools.protoc",
           "-I" + proto_dir,
           "--python_out=" + args.out_dir,
           "--grpc_python_out=" + args.out_dir,
           os.path.basename(proto)]
    print("running: " + " ".join(cmd))
    gen = subprocess.run(cmd, capture_output=True, text=True)
    if gen.returncode != 0:
        return fail("protoc failed:\n%s%s" % (gen.stdout, gen.stderr))

    pb2 = os.path.join(args.out_dir, "ptsl_pb2.py")
    pb2_grpc = os.path.join(args.out_dir, "ptsl_pb2_grpc.py")
    for f in (pb2, pb2_grpc):
        if not os.path.isfile(f):
            return fail("protoc finished but %s is missing." % f)
    print("generated:\n  %s\n  %s" % (pb2, pb2_grpc))

    # 4. Verify: imports + every RPC the bridge needs exists.
    if args.out_dir not in sys.path:
        sys.path.insert(0, args.out_dir)
    try:
        spec = importlib.util.spec_from_file_location("ptsl_pb2", pb2)
        pb2_mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(pb2_mod)
        spec2 = importlib.util.spec_from_file_location(
            "ptsl_pb2_grpc", pb2_grpc)
        grpc_mod = importlib.util.module_from_spec(spec2)
        spec2.loader.exec_module(grpc_mod)
    except Exception as exc:
        return fail("generated stubs do not import: %s" % exc)
    stub = getattr(grpc_mod, "PTSLStub", None)
    if stub is None:
        return fail("generated ptsl_pb2_grpc has no PTSLStub class — "
                    "wrong proto? Expected the Avid PTSL service.")
    missing = [name for name in EXPECTED_RPCS
               if not callable(getattr(stub, name, None))]
    if missing:
        return fail(
            "stubs generated, but these RPCs the bridge uses are NOT in "
            "the installed SDK version: %s\n"
            "Fix the _RPC table in billet_ptsl_bridge.py against the "
            "SDK's ptsl.proto — do not guess at runtime."
            % ", ".join(missing))

    print("OK: stubs import and all %d RPCs the bridge uses are present."
          % len(EXPECTED_RPCS))
    print("Next: open Pro Tools, then run:")
    print('  echo {"command": "probe"} | python billet_ptsl_bridge.py')
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
