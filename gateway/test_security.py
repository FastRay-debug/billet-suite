#!/usr/bin/env python3
"""Security tests for the Billet MCP Gateway (v0.6.8).

Each test is a hole that was open in v0.6.7. Run: python3 test_security.py
Everything runs in temp folders; nothing on the machine is touched.
"""
import copy
import http.client
import json
import os
import shutil
import sys
import tempfile
import threading
import traceback
from http.server import ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import billet_mcp_server as srv  # noqa: E402

BASE_CFG = json.loads((HERE / "billet_mcp_config.json").read_text(encoding="utf-8"))
SWITCHES = ("BILLET_MCP_ALLOW_CODE_WRITE", "BILLET_MCP_ALLOW_LAUNCH_SWITCHES",
            "BILLET_MCP_ALLOW_CODE_EXEC")


def make_cfg(tmp):
    cfg = copy.deepcopy(BASE_CFG)
    cfg["blender"]["script_allowlist_dirs"] = [str(tmp / "scripts")]
    cfg["library"] = dict(cfg.get("library", {}), root=str(tmp / "lib"), alt_root="")
    cfg["gateway"]["log_dir"] = str(tmp / "logs")
    (tmp / "scripts").mkdir()
    (tmp / "lib").mkdir()
    return cfg


def test_network_filter(tmp, cfg):
    ok = srv.client_allowed
    for ip in ("127.0.0.1", "::1", "100.64.0.1", "100.101.102.103", "100.127.255.254",
               "fd7a:115c:a1e0::1", "::ffff:127.0.0.1", "::ffff:100.100.1.1"):
        assert ok(ip, cfg), ip
    for ip in ("192.168.1.50", "10.0.0.5", "172.16.4.4", "8.8.8.8", "100.63.255.255",
               "100.128.0.1", "169.254.1.1", "fe80::1", "2001:db8::1", "", "not-an-ip",
               "::ffff:192.168.1.50"):
        assert not ok(ip, cfg), ip
    cfg["gateway"]["allowed_networks"] = ["192.168.1.0/24"]
    assert ok("192.168.1.50", cfg) and not ok("127.0.0.1", cfg)
    cfg["gateway"]["allowed_networks"] = ["garbage"]
    assert not ok("127.0.0.1", cfg)  # a broken list fails closed


def test_http_refuses_outsiders_and_bad_tokens(tmp, cfg):
    class H(srv.Handler):
        def log_message(self, *a):
            pass
    H.cfg, H.token = cfg, "t" * 43
    httpd = ThreadingHTTPServer(("127.0.0.1", 0), H)
    port = httpd.server_address[1]
    threading.Thread(target=httpd.serve_forever, daemon=True).start()

    def call(method, path, token=None, body=None):
        c = http.client.HTTPConnection("127.0.0.1", port, timeout=10)
        headers = {"Content-Type": "application/json"}
        if token is not None:
            headers["Authorization"] = token
        c.request(method, path, body=json.dumps(body) if body is not None else None, headers=headers)
        r = c.getresponse()
        data = r.read()
        c.close()
        return r.status, data

    listing = {"jsonrpc": "2.0", "id": 1, "method": "tools/list"}
    old_stderr = sys.stderr
    sys.stderr = open(os.devnull, "w")
    try:
        assert call("GET", "/health")[0] == 200
        assert call("POST", "/mcp", "Bearer " + "t" * 43, listing)[0] == 200
        for bad in (None, "", "Bearer", "Bearer wrong", "bearer " + "t" * 43, "Basic " + "t" * 43,
                    "Bearer " + "t" * 42, "Bearer " + "t" * 44):
            assert call("POST", "/mcp", bad, listing)[0] == 401, bad
        assert call("POST", "/mcp", "Bearer " + "t" * 43, [1, 2])[0] == 400
        # Same server, caller no longer on an allowed network: refused before the token is even looked at.
        cfg["gateway"]["allowed_networks"] = ["100.64.0.0/10"]
        assert call("GET", "/health")[0] == 403
        assert call("POST", "/mcp", "Bearer " + "t" * 43, listing)[0] == 403
    finally:
        sys.stderr.close()
        sys.stderr = old_stderr
        httpd.shutdown()
        httpd.server_close()


def test_launch_switches_refused(tmp, cfg):
    for args in (["--python-expr", "import os"], ["-P", "x.py"], ["--python", "x.py"], ["-b"],
                 "--python-expr x", [5], [""], ['a"b'], ["a`b"], ["a\nb"], ["x" * 2000], {"a": 1}):
        out, err = srv.check_launch_args(cfg, args)
        assert out is None and err, args
    assert srv.check_launch_args(cfg, None) == ([], None)
    assert srv.check_launch_args(cfg, ["C:\\Rap Tyght\\AI\\3D Library\\part one.blend"])[1] is None
    for tool, payload in (("app_launch", {"app": "blender", "args": ["--python-expr", "print(1)"]}),
                          ("blender_launch", {"args": ["-P", "evil.py"]}),
                          ("app_launch_admin", {"app": "blender", "args": ["--python", "evil.py"]}),
                          ("app_open", {"app": "blender", "path": "--python-expr"})):
        res = srv.call_tool(cfg, tool, payload)
        assert res.get("ok") is False and res.get("error") == "launch_args_refused", (tool, res)
    os.environ["BILLET_MCP_ALLOW_LAUNCH_SWITCHES"] = "1"
    assert srv.check_launch_args(cfg, ["--port", "8188"]) == (["--port", "8188"], None)


def test_admin_launch_cannot_be_injected(tmp, cfg):
    captured = {}

    class FakeProc:
        returncode, stdout, stderr = 0, "", ""

    def fake_run(argv, **kw):
        captured["argv"] = argv
        return FakeProc()

    real_run, real_name = srv.subprocess.run, srv.os.name
    srv.subprocess.run, srv.os.name = fake_run, "nt"
    # With os.name faked to "nt", pathlib makes Windows paths, so the log lands in the
    # current folder under a backslashed name: keep that inside the test's temp folder.
    here = os.getcwd()
    os.chdir(tmp)
    try:
        srv._launch_admin(["C:\\Apps\\It's Blender\\blender.exe", "x'; Start-Process calc; '", "$(calc)", "a b"],
                          str(tmp / "l.log"))
    finally:
        srv.subprocess.run, srv.os.name = real_run, real_name
        os.chdir(here)
    ps = captured["argv"][-1]
    assert captured["argv"][:3] == ["powershell.exe", "-NoProfile", "-Command"]
    assert ps == ("Start-Process -FilePath 'C:\\Apps\\It''s Blender\\blender.exe' -ArgumentList "
                  "@('\"x''; Start-Process calc; ''\"','\"$(calc)\"','\"a b\"') -Verb RunAs -PassThru"), ps
    # Walk the string the way PowerShell does: outside single quotes there must be no ';', '$', '|', '&' or newline.
    outside, i, inq = "", 0, False
    while i < len(ps):
        ch = ps[i]
        if ch == "'":
            if inq and ps[i + 1:i + 2] == "'":
                i += 2
                continue
            inq = not inq
        elif not inq:
            outside += ch
        i += 1
    assert not inq and not any(c in outside for c in ";$|&\n`"), outside


def test_allowlist_is_not_a_prefix_match(tmp, cfg):
    assert srv.path_under(tmp / "lib" / "a" / "b.png", tmp / "lib")
    assert srv.path_under(tmp / "lib", tmp / "lib")
    assert not srv.path_under(str(tmp / "lib") + "-evil" + os.sep + "x.png", tmp / "lib")
    assert not srv.path_under(tmp / "lib" / ".." / "x.png", tmp / "lib")
    assert not srv.path_under(tmp, tmp / "lib")
    assert not srv.path_under("", tmp / "lib")
    evil = Path(str(tmp / "scripts") + "-evil")
    evil.mkdir()
    (evil / "run.py").write_text("print('x')")
    res = srv.call_tool(cfg, "blender_run_script", {"script": str(evil / "run.py")})
    assert res.get("ok") is False and "allowlist" in res.get("error", ""), res
    res = srv.call_tool(cfg, "billet_write_file", {"path": str(Path(str(tmp / "lib") + "-evil") / "a.txt"),
                                                    "content": "x"})
    assert res.get("ok") is False and not Path(str(tmp / "lib") + "-evil").exists(), res
    assert srv._ffmpeg_check(cfg, str(tmp / "lib") + "-evil" + os.sep + "a.mp4") is not None
    assert srv._ffmpeg_check(cfg, str(tmp / "lib" / "a.mp4")) is None
    outside = tmp / "outside"
    outside.mkdir()
    try:
        os.symlink(outside, tmp / "lib" / "link")
    except (OSError, NotImplementedError):
        return
    res = srv.call_tool(cfg, "billet_write_file", {"path": str(tmp / "lib" / "link" / "a.txt"), "content": "x"})
    assert res.get("ok") is False and not (outside / "a.txt").exists(), res


def test_code_write_is_off_by_default(tmp, cfg):
    w = lambda p, **k: srv.call_tool(cfg, "billet_write_file", dict({"path": str(p), "content": "x"}, **k))
    for name in ("run.py", "RUN.PY", "a.ps1", "a.bat", "a.cmd", "a.exe", "a.dll", "a.vbs", "a.jsx",
                 "a.js", "a.lnk", "a.msi", "a.pyscript", "a.setting", "a.sh", "note.txt.py"):
        res = w(tmp / "scripts" / name)
        assert res.get("error") == "code_write_off", (name, res)
    assert list((tmp / "scripts").iterdir()) == []
    for name in ("part.png", "model.glb", "notes.txt", "data.json", "look.cube", "clip.mp4"):
        assert w(tmp / "lib" / name).get("ok") is True, name
    # write-then-run is the bypass this closes: no script written, nothing to run
    res = srv.call_tool(cfg, "blender_run_script", {"script": "run.py"})
    assert res.get("ok") is False
    os.environ["BILLET_MCP_ALLOW_CODE_WRITE"] = "1"
    assert w(tmp / "scripts" / "approved.py").get("ok") is True


def test_gateway_files_and_tokens_are_never_writable(tmp, cfg):
    os.environ["BILLET_MCP_ALLOW_CODE_WRITE"] = "1"  # even with the switch on
    before = {p: p.stat().st_mtime_ns for p in HERE.glob("*") if p.is_file()}
    w = lambda p: srv.call_tool(cfg, "billet_write_file", {"path": str(p), "content": "x", "overwrite": True})
    for p in (HERE / "billet_mcp_server.py", HERE / "new_file.txt", HERE / "remote" / "billet_remote_click.ps1",
              HERE / "bridges" / "x.py", tmp / "lib" / ".billet-mcp-token", tmp / "lib" / ".mcp-token",
              tmp / "lib" / "billet_mcp_config.json", tmp / "lib" / "tools.json", tmp / "lib" / "my-token.txt",
              tmp / "lib" / "server.pem", tmp / "lib" / "id.key"):
        res = w(p)
        assert res.get("error") == "protected_file", (p, res)
        assert not p.exists() or p.parent != tmp / "lib", p
    assert {p: p.stat().st_mtime_ns for p in HERE.glob("*") if p.is_file()} == before
    assert str(HERE) not in srv._file_write_roots(cfg)


def test_owner_can_grant_full_control_per_machine(tmp, cfg):
    assert srv.control_summary(cfg).startswith("locked")
    local = tmp / "billet_mcp_local.json"
    assert srv.apply_local_overrides(cfg, str(local)) == []          # no file: defaults
    local.write_text("{broken")
    assert "IGNORED" in srv.apply_local_overrides(cfg, str(local))[0]  # bad file: defaults, said plainly
    assert srv.control_summary(cfg).startswith("locked")
    local.write_text(json.dumps({"allow_code_write": True, "allow_launch_switches": True,
                                 "allow_code_exec": "yes", "token_file": "C:/evil", "host": "1.2.3.4",
                                 "allowed_networks": ["100.64.0.0/10", "127.0.0.0/8", "nope"]}))
    notes = "\n".join(srv.apply_local_overrides(cfg, str(local)))
    assert "allow_code_write = ON" in notes and "IGNORED allow_code_exec" in notes and "IGNORED network" in notes
    g = cfg["gateway"]
    assert g["allow_code_write"] is True and g["allow_launch_switches"] is True and g["allow_code_exec"] is False
    assert g["allowed_networks"] == ["100.64.0.0/10", "127.0.0.0/8"]
    assert g["host"] != "1.2.3.4" and "evil" not in g["token_file"]   # only the listed keys are read
    assert srv.control_summary(cfg).startswith("FULL CONTROL")
    # With full control on: scripts can be written and run, switches pass...
    assert srv.call_tool(cfg, "billet_write_file", {"path": str(tmp / "scripts" / "build.py"),
                                                     "content": "print(1)"}).get("ok") is True
    assert srv.check_launch_args(cfg, ["--python", "build.py"])[1] is None
    # ...but the token, the gateway's own files and this settings file stay off limits.
    for p in (tmp / "lib" / ".billet-mcp-token", tmp / "lib" / "billet_mcp_local.json",
              HERE / "billet_mcp_server.py"):
        res = srv.call_tool(cfg, "billet_write_file", {"path": str(p), "content": "x", "overwrite": True})
        assert res.get("error") == "protected_file", p


def test_exec_code_still_off(tmp, cfg):
    res = srv.call_tool(cfg, "blender_exec_code", {"code": "print(1)"})
    assert res.get("ok") is False and "OFF" in res.get("error", "")


def main():
    tests = [(n, f) for n, f in sorted(globals().items()) if n.startswith("test_") and callable(f)]
    passed = failed = 0
    saved = {k: os.environ.get(k) for k in SWITCHES}
    for name, fn in tests:
        for k in SWITCHES:
            os.environ.pop(k, None)
        tmp = Path(tempfile.mkdtemp(prefix="billet-sec-"))
        try:
            fn(tmp, make_cfg(tmp))
            passed += 1
        except Exception:
            failed += 1
            print("FAIL %s" % name)
            traceback.print_exc()
        finally:
            shutil.rmtree(tmp, ignore_errors=True)
    for k, v in saved.items():
        os.environ.pop(k, None)
        if v is not None:
            os.environ[k] = v
    print("%d passed, %d failed" % (passed, failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
