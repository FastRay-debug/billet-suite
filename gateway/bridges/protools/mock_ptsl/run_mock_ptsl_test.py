# Mock PTSL end-to-end test for the Billet Pro Tools bridge.
#
# Tests billet_ptsl_bridge.py against mock_ptsl_server.py (a fake
# Pro Tools on 127.0.0.1:31416) with a self-signed test certificate.
# No Pro Tools, no Avid SDK, no real certificate needed.
#
#   /tmp/billet-test-venv/bin/python mock_ptsl/run_mock_ptsl_test.py
#   (any Python with grpcio + grpcio-tools works)
#
# What it checks, in order:
#   1. probe with no stubs          -> ptsl_not_installed (honest)
#   2. probe with stubs, no cert    -> ptsl_certificate_missing
#   3. probe with stubs + cert,
#      server down                  -> ptsl_not_connected
#   4. probe with server up         -> ok:true, 4 checks
#   5. session_info / transport / get_playback_state / create_track /
#      set_track (mute only — the None-filtering fix) / export_stems /
#      bounce_mix                   -> ok:true with the mock's replies
#   6. transport with a bad action, open_session with no path,
#      unknown command              -> ok:false, honest error, no call
#
# A PASS here proves the BRIDGE CODE works. It does NOT prove Pro Tools
# works — that needs the real SDK stubs and Pro Tools open on Windows
# (see PTSL_SETUP.md step 5). Say so when reporting this test.
#
# Linux-sandbox note: in this VM, gRPC to the literal 127.0.0.1 is
# intercepted (handshake fails) while gRPC to localhost (::1) works.
# So the server-up tests use BILLET_PTSL_HOST=localhost. The bridge
# default stays 127.0.0.1 — that is the real PTSL address on Windows.

from __future__ import annotations

import json
import os
import shutil
import socket
import subprocess
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
BRIDGE_DIR = os.path.dirname(HERE)
BRIDGE = os.path.join(BRIDGE_DIR, "billet_ptsl_bridge.py")
SERVER = os.path.join(HERE, "mock_ptsl_server.py")
PROTO = os.path.join(HERE, "mock_ptsl.proto")

RESULTS = []


def check(name, ok, detail=""):
    RESULTS.append((name, ok, detail))
    print("%s %s %s" % ("PASS" if ok else "FAIL", name, detail))


def run_bridge(lines, env_extra):
    env = dict(os.environ)
    env.update(env_extra)
    env["PYTHONPATH"] = env.get("PYTHONPATH", "")
    p = subprocess.run(
        [sys.executable, BRIDGE], input="\n".join(lines) + "\n",
        capture_output=True, text=True, timeout=60, env=env)
    out = []
    for line in (p.stdout or "").splitlines():
        try:
            out.append(json.loads(line))
        except ValueError:
            out.append({"_raw": line})
    return out, p.stderr


def wait_port(port, timeout=15):
    end = time.time() + timeout
    while time.time() < end:
        try:
            with socket.create_connection(("127.0.0.1", port), timeout=1):
                return True
        except OSError:
            time.sleep(0.3)
    return False


def main() -> int:
    tmp = tempfile.mkdtemp(prefix="billet-mock-ptsl-")
    print("work dir: %s" % tmp)
    # 1. Generate the MOCK stubs twice: once as mock_ptsl_pb2 (for the
    #    server) and once as ptsl_pb2 (what the bridge imports).
    mock_dir = os.path.join(tmp, "mock")
    stub_dir = os.path.join(tmp, "stubs")
    os.makedirs(mock_dir)
    os.makedirs(stub_dir)
    for src_name, dst_dir in (("mock_ptsl.proto", mock_dir), ("ptsl.proto", stub_dir)):
        shutil.copy(PROTO, os.path.join(dst_dir, src_name))
        proto_file = os.path.join(dst_dir, src_name)
        r = subprocess.run(
            [sys.executable, "-m", "grpc_tools.protoc",
             "-I" + dst_dir, "--python_out=" + dst_dir,
             "--grpc_python_out=" + dst_dir, proto_file],
            capture_output=True, text=True)
        if r.returncode != 0:
            print("protoc failed: %s%s" % (r.stdout, r.stderr))
            return 1
    # The server imports mock_ptsl_pb2 from its own folder; give it the
    # generated files there too (they are generated, not committed).
    for f in ("mock_ptsl_pb2.py", "mock_ptsl_pb2_grpc.py"):
        shutil.copy(os.path.join(mock_dir, f), os.path.join(HERE, f))
    print("stubs generated")

    # 2. Self-signed test cert (NOT an Avid cert — mock only).
    cert = os.path.join(tmp, "client.crt")
    key = os.path.join(tmp, "client.key")
    r = subprocess.run(
        ["openssl", "req", "-x509", "-newkey", "rsa:2048", "-keyout", key,
         "-out", cert, "-days", "2", "-nodes", "-subj", "/CN=localhost"],
        capture_output=True, text=True)
    if r.returncode != 0:
        print("openssl failed — is openssl installed?\n%s" % r.stderr)
        return 1
    print("test cert generated")

    base_env = {"BILLET_PTSL_STUB_DIR": stub_dir}

    # Failure paths (no server running yet).
    out, _ = run_bridge(['{"command": "probe"}'],
                        {**base_env, "BILLET_PTSL_STUB_DIR": os.path.join(tmp, "no-stubs")})
    check("probe, no stubs -> ptsl_not_installed",
          out and out[0].get("error") == "ptsl_not_installed", str(out[:1]))
    out, _ = run_bridge(['{"command": "probe"}'],
                        {**base_env, "BILLET_PTSL_CERT": os.path.join(tmp, "nope.crt")})
    check("probe, stubs, no cert -> ptsl_certificate_missing",
          out and out[0].get("error") == "ptsl_certificate_missing", str(out[:1]))
    out, _ = run_bridge(['{"command": "probe"}'],
                        {**base_env, "BILLET_PTSL_CERT": cert})
    check("probe, stubs + cert, server down -> ptsl_not_connected",
          out and out[0].get("error") == "ptsl_not_connected", str(out[:1]))

    # 3. Start the mock server.
    srv = subprocess.Popen(
        [sys.executable, SERVER, "--cert", cert, "--key", key],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    try:
        if not wait_port(31416):
            out = srv.stdout.read() if srv.stdout else ""
            print("mock server did not come up; server output:\n%s" % out)
            return 1
        # localhost (::1) here — see the sandbox note at the top.
        env = {**base_env, "BILLET_PTSL_CERT": cert,
               "BILLET_PTSL_HOST": "localhost"}
        out, err = run_bridge(['{"command": "probe"}'], env)
        check("probe, server up -> ok:true, 4 checks",
              out and out[0].get("ok") is True
              and len(out[0].get("checked", [])) == 4, str(out[:1]))

        cmds = [
            ('{"command": "session_info"}', "session_name", "Mock Session"),
            ('{"command": "transport", "params": {"action": "play"}}', "state", "play"),
            ('{"command": "get_playback_state"}', "is_playing", True),
            ('{"command": "create_track", "params": {"name": "Guitar", "count": 2}}', None, None),
            # mute-only set_track: exercises the None-filtering fix.
            ('{"command": "set_track", "params": {"track": "Guitar", "mute": true}}', "track", "Guitar"),
            ('{"command": "export_stems", "params": {"output_dir": "C:\\\\Mock\\\\Stems"}}', None, None),
            ('{"command": "bounce_mix", "params": {"output_path": "C:\\\\Mock\\\\Mix.wav"}}', "output_path", "C:\\Mock\\Mix.wav"),
        ]
        lines = [c[0] for c in cmds]
        out, err = run_bridge(lines, env)
        if err.strip():
            print("bridge stderr: %s" % err[-500:])
        for (cmd, field, want), reply in zip(cmds, out):
            name = json.loads(cmd)["command"]
            if field is None:
                check("call %s -> ok:true" % name, reply.get("ok") is True, str(reply)[:200])
            else:
                check("call %s -> %s=%r" % (name, field, want),
                      reply.get("ok") is True
                      and reply.get("result", {}).get(field) == want, str(reply)[:200])

        bad = [
            ('{"command": "transport", "params": {"action": "fastforward"}}', "missing_param"),
            ('{"command": "open_session", "params": {}}', "missing_param"),
            ('{"command": "set_track", "params": {"mute": true}}', "missing_param"),
            ('{"command": "nope_command"}', "unknown_command"),
        ]
        out, _ = run_bridge([c[0] for c in bad], env)
        for (cmd, want_err), reply in zip(bad, out):
            name = json.loads(cmd)["command"]
            check("bad call %s -> ok:false %s" % (name, want_err),
                  reply.get("ok") is False and reply.get("error") == want_err,
                  str(reply)[:200])
    finally:
        srv.terminate()
        try:
            srv.wait(timeout=5)
        except subprocess.TimeoutExpired:
            srv.kill()

    failed = [r for r in RESULTS if not r[1]]
    print("\n%d checks, %d passed, %d failed"
          % (len(RESULTS), len(RESULTS) - len(failed), len(failed)))
    if failed:
        print("FAILURES:")
        for name, _ok, detail in failed:
            print("  - %s %s" % (name, detail))
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
