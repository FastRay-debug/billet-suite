#!/usr/bin/env python3
"""Tests for the Billet MCP Gateway — no Blender, ComfyUI, or Studio needed.

Run: python3 test_billet_mcp.py
Checks: config parses, tools parse, server imports, auth rejects without a
token, detection reports what it checked (not a silent empty result),
allowlist refuses an arbitrary script path, code exec is off by default,
gateway serves tools/list locally with a token.
"""
import json
import os
import sys
import threading
import urllib.error
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
os.environ["BILLET_MCP_TOKEN"] = "test-token-do-not-use"

import billet_mcp_server as srv  # noqa: E402

passed = failed = 0


def check(name, ok, detail=""):
    global passed, failed
    if ok:
        passed += 1
        print(f"  PASS {name}")
    else:
        failed += 1
        print(f"  FAIL {name} {detail}")


cfg = json.loads((HERE / "billet_mcp_config.json").read_text())
check("config parses", isinstance(cfg, dict))
check("config has blender/comfyui/studio/gateway",
      all(k in cfg for k in ("blender", "comfyui", "studio", "gateway")))
check("model slots are CONFIRMED names from Fast's 2026-12-09 screenshots, not guessed",
      cfg["comfyui"]["models"]["zimage_turbo"] == "z_image_turbo_int8_convrot.safetensors"
      and cfg["comfyui"]["models"]["qwen_image_to_3d"] == "qwen_image_2512_fp8_e4m3fn.safetensors"
      and cfg["comfyui"]["models"]["hunyuan_3d_v2_1"] == "hunyuan_3d_v2.1.safetensors"
      and "flux-2-klein-4b.safetensors.part" in cfg["comfyui"]["models"]["do_not_use"][0])
check("code exec off by default",
      cfg["gateway"]["allow_code_exec"] is False)

tools = srv.load_tools()
# >= 187, not == 187: parallel builds add tools (e.g. ableton_ping landed
# during the AE/Photoshop build) — the suite must not fail on that.
check("tools.json parses, at least 187 tools", len(tools) >= 187, f"got {len(tools)}")
names = {t["name"] for t in tools}
for want in ("billet_status", "blender_run_script", "blender_exec_code",
             "comfyui_queue_prompt", "comfyui_list_models", "comfyui_launch",
             "blender_launch", "luna_launch", "app_launch", "app_open",
             "resolve_passthrough"):
    check(f"tool present: {want}", want in names)

# v0.6.3 PASSWORDS / CONNECTIONS: statuses only, never a secret value.
check("tool present: passwords_status", "passwords_status" in names)
check("tool present: passwords_set_obs", "passwords_set_obs" in names)
res = srv.call_tool(cfg, "passwords_status", {})
_entries = res.get("entries", [])
check("passwords_status returns one entry per connection (8)",
      res.get("ok") is True and len(_entries) == 8, str(res)[:300])
check("passwords_status covers obs/spotify/protools/luna/blender/comfyui/studio/gateway",
      {e.get("connection") for e in _entries}
      == {"obs", "spotify", "protools", "luna", "blender", "comfyui",
          "studio", "gateway"})
import tempfile
_tmp = tempfile.mkdtemp(prefix="billet-pw-test-")
os.environ["BILLET_OBS_CREDENTIALS_FILE"] = os.path.join(
    _tmp, "obs-ws-password.txt")
os.environ.pop("BILLET_OBS_CONFIG_FILE", None)
os.environ.pop("OBS_WS_PASSWORD", None)
res = srv.call_tool(cfg, "passwords_set_obs",
                    {"password": "SENTINEL-SECRET-123"})
check("passwords_set_obs writes the tower credentials file",
      res.get("ok") is True
      and os.path.isfile(os.environ["BILLET_OBS_CREDENTIALS_FILE"]), str(res))
res = srv.call_tool(cfg, "passwords_status", {})
check("passwords_status reports OBS set via credentials_file after set",
      any(e.get("connection") == "obs" and e.get("status") == "set"
          and e.get("source") == "credentials_file"
          for e in res.get("entries", [])), str(res)[:300])
check("passwords_status never leaks the set password value",
      "SENTINEL-SECRET-123" not in json.dumps(res), "")
res = srv.call_tool(cfg, "passwords_set_obs", {"password": ""})
check("passwords_set_obs empty password removes the file",
      res.get("ok") is True
      and not os.path.exists(os.environ["BILLET_OBS_CREDENTIALS_FILE"]),
      str(res))
os.environ.pop("BILLET_OBS_CREDENTIALS_FILE", None)

det = srv.detect_blender(cfg)
check("blender detection reports checked paths",
      len(det["checked"]) > 0 and det["found"] is None)
check("blender detection reports live addon False on Linux",
      det["live_addon"] is False)
# v0.6.1 FUTURE-PROOF BLENDER: status must say whether the add-on is
# installed, and there must be a one-click fix tool.
check("blender detection reports addon install state",
      "addon_installed" in det and "addon_files_checked" in det
      and det["addon_installed"] is False and det["fix"] != "")
check("tool present: blender_fix_addon", "blender_fix_addon" in names)
res = srv.call_tool(cfg, "blender_fix_addon", {})
check("blender_fix_addon fails honestly with no Windows tower / no Blender",
      res.get("ok") is False and "not found" in res.get("error", "")
      or res.get("ok") is False and "only runs on" in res.get("error", "")
      or res.get("ok") is False and "not installed on this Mac" in res.get("error", ""))

# v0.6.4 VIRTUAL DISPLAY: status must say whether a virtual display
# driver is present, and there must be a one-click fix tool. On Linux
# both fail honestly - detection only runs on the Windows tower.
check("tool present: virtual_display_status", "virtual_display_status" in names)
check("tool present: virtual_display_fix", "virtual_display_fix" in names)
res = srv.call_tool(cfg, "virtual_display_status", {})
check("virtual_display_status fails honestly on Linux (no Windows tower)",
      res.get("ok") is False and "Windows tower" in res.get("error", ""),
      str(res)[:300])
check("virtual_display_status carries the official download link",
      res.get("download_url", "") == "https://github.com/VirtualDrivers/Virtual-Display-Driver/releases",
      str(res)[:300])
res = srv.call_tool(cfg, "virtual_display_fix", {})
check("virtual_display_fix fails honestly on Linux (no Windows tower)",
      res.get("ok") is False
      and ("not found" in res.get("error", "") or "only runs on" in res.get("error", "")),
      str(res)[:300])
res = srv.call_tool(cfg, "billet_status", {})
check("billet_status includes virtual_display",
      "virtual_display" in res, str(res)[:300])

res = srv.call_tool(cfg, "blender_exec_code", {"code": "print(1)"})
check("code exec refused by default", res.get("ok") is False)

res = srv.call_tool(cfg, "blender_run_script",
                    {"script": r"C:\Windows\System32\evil.py"})
check("allowlist refuses arbitrary script path", res.get("ok") is False)

res = srv.call_tool(cfg, "comfyui_list_models", {})
check("list_models returns checked list", "checked" in res)

# Live gateway smoke test on a local port.
from http.server import ThreadingHTTPServer
srv.Handler.cfg, srv.Handler.token = cfg, "test-token-do-not-use"
httpd = ThreadingHTTPServer(("127.0.0.1", 18001), srv.Handler)
threading.Thread(target=httpd.serve_forever, daemon=True).start()


def post(body, token=None):
    req = urllib.request.Request(
        "http://127.0.0.1:18001/mcp", data=json.dumps(body).encode(),
        method="POST", headers={"Content-Type": "application/json",
                                **({"Authorization": f"Bearer {token}"}
                                   if token else {})})
    try:
        with urllib.request.urlopen(req, timeout=5) as r:
            return r.status, json.loads(r.read().decode()), r.headers
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read().decode()), e.headers


code, body, _ = post({"jsonrpc": "2.0", "id": 1, "method": "tools/list"})
check("no token -> 401", code == 401, f"got {code}")

code, body, hdr = post({"jsonrpc": "2.0", "id": 1, "method": "initialize",
                        "params": {}}, token="test-token-do-not-use")
check("initialize 200 with session id",
      code == 200 and hdr.get("Mcp-Session-Id"), f"got {code}")

code, body, _ = post({"jsonrpc": "2.0", "id": 2, "method": "tools/list"},
                    token="test-token-do-not-use")
check("tools/list returns at least 187 tools",
      code == 200 and len(body["result"]["tools"]) >= 187, f"got {code}")

code, body, _ = post({"jsonrpc": "2.0", "id": 3, "method": "tools/call",
                      "params": {"name": "billet_status", "arguments": {}}},
                    token="test-token-do-not-use")
check("billet_status via gateway",
      code == 200 and "blender" in body["result"]["content"][0]["text"],
      f"got {code}")

# Full-control smoke tests (v0.4.0): every new tool must answer honestly on
# Linux — an ok:false "bridge not running / not configured" is a PASS;
# a fake ok:true with no backend would be a FAIL.
res = srv.call_tool(cfg, "studio_keyframe_check", {"item_index": 0})
check("studio_keyframe_check answers (honest, no fake keyframes)",
      isinstance(res, dict) and "inspector_keyframes" in res)
res = srv.call_tool(cfg, "blender_create_object", {"object_type": "CUBE", "name": "TestCube"})
check("blender_create_object fails honestly with no live Blender",
      res.get("ok") is False)
res = srv.call_tool(cfg, "obs_scene_list", {})
check("obs_scene_list fails honestly with no OBS",
      res.get("ok") is False)
res = srv.call_tool(cfg, "spotify_search", {"q": "test"})
check("spotify_search fails honestly with no OAuth token",
      res.get("ok") is False and "spotify_not_authorised" in str(res))
res = srv.call_tool(cfg, "comfyui_list_queue", {})
check("comfyui_list_queue fails honestly with no ComfyUI",
      res.get("ok") is False)
res = srv.call_tool(cfg, "aftereffects_add_text_layer", {"comp": "Comp 1", "text": "Hi"})
check("aftereffects job is queued honestly, not faked",
      res.get("ok") is False and "job_file" in res)
# The job file the dispatch wrote must carry the BRIDGE action name
# (add_text_layer), not the gateway tool name — the .jsx switches on it.
_job = json.loads((Path(srv._adobe_jobs_dir(cfg)) / "ae_job.json").read_text())
check("aftereffects job file carries the bridge action + params",
      _job.get("action") == "add_text_layer"
      and _job.get("params", {}).get("text") == "Hi", str(_job)[:200])
# Tools that used to fall through to a generic "not installed" error now
# go through the real Adobe dispatch (honest ok:false + install step here).
for _name, _args in (
        ("aftereffects_project_info", {}),
        ("aftereffects_create_comp", {"name": "Test", "width": 1920, "height": 1080, "duration": 5}),
        ("aftereffects_render", {"comp": "Test"}),
        ("aftereffects_preview_frame", {"comp": "Test"}),
        ("aftereffects_add_to_render_queue", {"comp": "Test"}),
        ("aftereffects_render_queue_start", {})):
    _r = srv.call_tool(cfg, _name, _args)
    check(f"{_name} goes through real Adobe dispatch, not the generic error",
          _r.get("ok") is False and "install_step" in _r, str(_r)[:200])
_r = srv.call_tool(cfg, "aftereffects_render",
                  {"project": r"C:\Rap Tyght\test.aep", "comp": "Test",
                   "output": r"C:\Rap Tyght\out.mov"})
check("aftereffects_render with a project takes the aerender path honestly",
      _r.get("ok") is False and "install_step" in _r, str(_r)[:200])
_r = srv.call_tool(cfg, "aftereffects_run_script",
                  {"script": r"C:\Windows\System32\evil.jsx"})
check("aftereffects_run_script allowlist refuses an arbitrary path",
      _r.get("ok") is False and "allowlist" in str(_r), str(_r)[:200])
for _name, _args in (
        ("photoshop_document_info", {}),
        ("photoshop_new_document", {"name": "Test", "width": 1920, "height": 1080}),
        ("photoshop_add_text_layer", {"text": "Hi"}),
        ("photoshop_export", {"format": "png", "output": r"C:\Rap Tyght\out.png"}),
        ("photoshop_batch_export", {"folder": r"C:\Rap Tyght\psds",
                                    "output_dir": r"C:\Rap Tyght\out"}),
        ("photoshop_generative_fill", {"prompt": "a sunset"})):
    _r = srv.call_tool(cfg, _name, _args)
    check(f"{_name} goes through real Adobe dispatch, not the generic error",
          _r.get("ok") is False and "install_step" in _r, str(_r)[:200])
_r = srv.call_tool(cfg, "photoshop_run_script", {"script": "something.psjs"})
check("photoshop_run_script refuses a .psjs through COM (UXP load needed)",
      _r.get("ok") is False and "UXP Developer Tool" in str(_r), str(_r)[:200])
_r = srv.call_tool(cfg, "photoshop_run_script",
                  {"script": r"C:\Windows\System32\evil.jsx"})
check("photoshop_run_script allowlist refuses an arbitrary path",
      _r.get("ok") is False and "allowlist" in str(_r), str(_r)[:200])
check("config detects the tower installs: AE CC 2019 + Photoshop 2023",
      any("CC 2019" in c for c in cfg["aftereffects"]["exe_candidates"])
      and any("2023" in c for c in cfg["photoshop"]["exe_candidates"]))
check("photoshop has a script allowlist like the other apps",
      len(cfg["photoshop"].get("script_allowlist_dirs", [])) > 0)
check("aftereffects_status says the bridge is BUILT (not 'not installed')",
      "BUILT" in srv.call_tool(cfg, "aftereffects_status", {}).get("note", ""))
check("photoshop_status says the bridge is BUILT (not 'not installed')",
      "BUILT" in srv.call_tool(cfg, "photoshop_status", {}).get("note", ""))
res = srv.call_tool(cfg, "app_launch", {"app": "aftereffects"})
check("app_launch aftereffects fails honestly and never offers a download",
      res.get("ok") is False and "NEVER auto-downloaded" in str(res.get("note", "")),
      str(res)[:200])
res = srv.call_tool(cfg, "ffmpeg_probe", {"input": "/etc/hostname"})
check("ffmpeg_probe refuses a path outside the allowlist",
      res.get("ok") is False)
res = srv.call_tool(cfg, "studio_render_job", {})
check("studio_render_job refuses unverified render action",
      res.get("ok") is False)
res = srv.call_tool(cfg, "protools_session_info", {})
check("protools action fails honestly with no PTSL bridge",
      res.get("ok") is False)

# Launch tests (v0.4.1): never fake a launch, never start a second copy.
res = srv.call_tool(cfg, "app_launch", {"app": "not_a_real_app"})
check("app_launch refuses an unknown app", res.get("ok") is False)
res = srv.call_tool(cfg, "blender_launch", {})
check("blender_launch fails honestly with no Blender on Linux",
      res.get("ok") is False and "checked" in res)
res = srv.call_tool(cfg, "comfyui_launch", {})
check("comfyui_launch fails honestly with no ComfyUI on Linux",
      res.get("ok") is False and "checked" in res)
res = srv.call_tool(cfg, "luna_launch", {})
check("luna_launch fails honestly with no LUNA on Linux",
      res.get("ok") is False and "checked" in res)
res = srv.call_tool(cfg, "app_open", {})
check("app_open refuses without app/path", res.get("ok") is False)

# Already-running check: fake ComfyUI answering /system_stats on 8188.
import http.server as _hs
class _FakeComfy(_hs.BaseHTTPRequestHandler):
    def do_GET(self):
        body = b'{"system": {"os": "fake"}}'
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)
    def log_message(self, *a):
        pass
_fake = _hs.ThreadingHTTPServer(("127.0.0.1", 8188), _FakeComfy)
import threading as _th
_th.Thread(target=_fake.serve_forever, daemon=True).start()
res = srv.call_tool(cfg, "comfyui_launch", {})
check("comfyui_launch refuses a second copy when 8188 answers",
      res.get("ok") is True and res.get("already_running") is True, str(res)[:200])
_fake.shutdown()
httpd.shutdown()


# v1.3.5 ISSUES 1-5 (2026-12-10, live tower findings): general detection,
# one-time steps, elevation, slow starts, not-installed warnings.
for _app in ("blender", "comfyui", "studio", "luna", "protools", "ableton",
             "flstudio", "premiere", "aftereffects", "photoshop", "obs", "spotify"):
    _sec = cfg.get(_app, {})
    check(f"{_app}: config has download_url + setup_step",
          bool(_sec.get("download_url", "").startswith("https://"))
          and bool(_sec.get("setup_step")), str(_sec.get("download_url")))
for _app in ("protools", "ableton", "flstudio", "premiere", "aftereffects",
             "photoshop", "obs", "spotify", "luna", "blender"):
    _st = srv.call_tool(cfg, f"{_app}_status", {})
    check(f"{_app}_status names its setup step + download link",
          bool(_st.get("setup_step")) and bool(_st.get("download_url")),
          str(_st)[:200])
    check(f"{_app}_status reports what was checked (general detection)",
          len(_st.get("checked", [])) > 0, str(_st.get("checked"))[:100])
    if not _st.get("found"):
        check(f"{_app}_status not-installed is a warning, not a claim",
              bool(_st.get("install_warning") or _st.get("fix"))
              and "warning" in str(_st.get("install_warning") or _st.get("fix", "")).lower(),
              str(_st)[:200])
_st = srv.call_tool(cfg, "protools_status", {})
check("protools_status checks the PTSL certificate plainly",
      "ptsl_certificate" in _st and "developer.avid.com" in str(_st["ptsl_certificate"]))
_st = srv.call_tool(cfg, "billet_status", {})
check("billet_status lists all 13 apps (12 + ollama v0.6.5) + not_installed",
      isinstance(_st.get("apps"), dict) and len(_st["apps"]) == 13
      and "ollama" in _st["apps"]
      and isinstance(_st.get("not_installed"), list), str(_st.get("apps", {}).keys()))
import inspect as _insp
check("launch_app default wait is 120s (slow starts are not failures)",
      _insp.signature(srv.launch_app).parameters["wait_seconds"].default == 120)
check("launch_app accepts as_admin (elevation retry path)",
      "as_admin" in _insp.signature(srv.launch_app).parameters)
res = srv.call_tool(cfg, "app_launch", {"app": "ableton"})
check("app_launch ableton not-found is a warning + download link, not a claim",
      res.get("ok") is False and "download_url" in res
      and "warning" in str(res.get("install_warning", "")).lower(), str(res)[:300])
res = srv.call_tool(cfg, "app_launch_admin", {"app": "not_a_real_app"})
check("app_launch_admin refuses an unknown app", res.get("ok") is False)
check("tool present: app_launch_admin", "app_launch_admin" in names)
# A fake exe on PATH must be found by general detection (PATH leg).
import tempfile as _tf
_tmpdir = _tf.mkdtemp()
_fake_exe = os.path.join(_tmpdir, "Ableton Live 11 Suite.exe")
Path(_fake_exe).write_text("fake")
os.chmod(_fake_exe, 0o755)  # shutil.which only finds executable files
os.environ["PATH"] = _tmpdir + os.pathsep + os.environ.get("PATH", "")
_found, _checked, _extra = srv._general_find(cfg, "ableton")
check("general detection finds an exe on PATH",
      _found is not None and "Ableton Live 11 Suite.exe" in str(_found), str(_found))
# Start Menu .lnk leg: a shortcut pointing at a fake exe is followed.
_sm_root = Path(_tmpdir) / "Start Menu" / "Programs"
_sm_root.mkdir(parents=True)
_lnk = _sm_root / "FL Studio.lnk"
_lnk.write_bytes(b"\x00" * 64 + b"C:\\Fake\\FL64.exe\x00")
os.environ["APPDATA"] = _tmpdir
os.environ["PROGRAMDATA"] = _tmpdir
_found2, _checked2, _extra2 = srv._general_find(cfg, "flstudio")
check("general detection checks Start Menu shortcuts (no crash on a fake .lnk)",
      any("start_menu" in str(c.get("checked", "")) for c in _checked2))

# v1.3.5 BRIDGE PORT: get_bridge_port reads bridge-port.txt, falls back
# to studio.port in the config, and refuses reserved / out-of-range
# values instead of dialling them.
import tempfile
_tmp = tempfile.mkdtemp()
os.environ["LOCALAPPDATA"] = _tmp
_port_dir = Path(_tmp) / "Billet Audio Works" / "Billet Pro"
_port_dir.mkdir(parents=True)
_cfg2 = {"studio": {"port": 8000}}
check("bridge port: default 8000 with no bridge-port.txt",
      srv.get_bridge_port(_cfg2) == 8000)
(_port_dir / "bridge-port.txt").write_text("8123\n")
check("bridge port: 8123 read from bridge-port.txt",
      srv.get_bridge_port(_cfg2) == 8123)
(_port_dir / "bridge-port.txt").write_text("8001\n")
check("bridge port: reserved 8001 (gateway) falls back to config 8000",
      srv.get_bridge_port(_cfg2) == 8000)
(_port_dir / "bridge-port.txt").write_text("99\n")
check("bridge port: out-of-range 99 falls back to config 8000",
      srv.get_bridge_port(_cfg2) == 8000)
(_port_dir / "bridge-port.txt").write_text("not-a-port\n")
check("bridge port: garbage in bridge-port.txt falls back to config 8000",
      srv.get_bridge_port(_cfg2) == 8000)

# v0.6.5 OLLAMA BRIDGE: local LLM, silent API — no cloud, no key.
# Tools present, and the full path works against a mock Ollama server
# (real Ollama is localhost-only on the tower, so the VM suite uses a
# fake one on a random port; the live tower test is a separate step).
for _want in ("ollama_status", "ollama_list_models", "ollama_chat",
              "ollama_generate", "ollama_review_code"):
    check(f"tool present: {_want}", _want in names)
check("config has ollama section, default qwen3-coder:30b",
      cfg.get("ollama", {}).get("default_model") == "qwen3-coder:30b"
      and cfg["ollama"].get("port") == 11434
      and "qwen2.5-coder:14b" in cfg["ollama"].get("fallback_model", ""))

from http.server import BaseHTTPRequestHandler, HTTPServer


class _MockOllama(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def do_GET(self):
        if self.path == "/":
            body = b"Ollama is running"
        elif self.path == "/api/tags":
            body = json.dumps({"models": [
                {"name": "qwen3-coder:30b"},
                {"name": "qwen2.5-coder:14b"}]}).encode()
        elif self.path == "/api/ps":
            body = json.dumps({"models": [
                {"name": "qwen3-coder:30b"}]}).encode()
        else:
            self.send_response(404)
            self.end_headers()
            return
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self):
        length = int(self.headers.get("Content-Length") or 0)
        payload = json.loads(self.rfile.read(length).decode() or "{}")
        if self.path == "/api/chat":
            body = json.dumps({
                "model": payload.get("model", ""),
                "message": {"role": "assistant",
                            "content": "MOCK REVIEW: no bugs found in this snippet."},
                "done": True, "done_reason": "stop",
                "eval_count": 5, "eval_duration": 500000000,
                "total_duration": 1000000000}).encode()
        elif self.path == "/api/generate":
            body = json.dumps({
                "model": payload.get("model", ""),
                "response": "MOCK GENERATION.",
                "done": True, "done_reason": "stop",
                "eval_count": 3,
                "total_duration": 500000000}).encode()
        else:
            self.send_response(404)
            self.end_headers()
            return
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


_mock = HTTPServer(("127.0.0.1", 0), _MockOllama)
_mock_port = _mock.server_address[1]
threading.Thread(target=_mock.serve_forever, daemon=True).start()
_ocfg = json.loads(json.dumps(cfg))
_ocfg["ollama"] = dict(_ocfg.get("ollama", {}))
_ocfg["ollama"]["host"] = "127.0.0.1"
_ocfg["ollama"]["port"] = _mock_port
_res = srv.call_tool(_ocfg, "ollama_status", {})
check("ollama_status against mock Ollama: up, models listed, 30b loaded",
      _res.get("ok") is True
      and "qwen3-coder:30b" in _res.get("models", [])
      and "qwen3-coder:30b" in _res.get("loaded", []), str(_res)[:300])
_res = srv.call_tool(_ocfg, "ollama_list_models", {})
check("ollama_list_models returns the mock models",
      _res.get("ok") is True and _res.get("models") == [
          "qwen3-coder:30b", "qwen2.5-coder:14b"], str(_res)[:200])
_res = srv.call_tool(_ocfg, "ollama_chat",
                     {"prompt": "Say hello.", "model": "qwen3-coder:30b"})
check("ollama_chat returns the mock reply + timing",
      _res.get("ok") is True and "MOCK REVIEW" in _res.get("reply", "")
      and _res.get("model") == "qwen3-coder:30b", str(_res)[:300])
_res = srv.call_tool(_ocfg, "ollama_generate", {"prompt": "Hello."})
check("ollama_generate returns the mock completion",
      _res.get("ok") is True and _res.get("reply") == "MOCK GENERATION.",
      str(_res)[:200])
_res = srv.call_tool(_ocfg, "ollama_review_code",
                     {"code": "print('hi')\n", "file": "test-snippet.py"})
check("ollama_review_code (inline code) returns findings",
      _res.get("ok") is True and "MOCK REVIEW" in _res.get("reply", "")
      and _res.get("file") == "test-snippet.py", str(_res)[:300])
_res = srv.call_tool(_ocfg, "ollama_review_code",
                     {"file": "/etc/passwd"})
check("ollama_review_code refuses a file outside the allowlist",
      _res.get("ok") is False and "allowlist" in _res.get("error", ""),
      str(_res)[:200])
_down_cfg = json.loads(json.dumps(cfg))
_down_cfg["ollama"] = dict(_down_cfg.get("ollama", {}))
_down_cfg["ollama"]["host"] = "127.0.0.1"
_down_cfg["ollama"]["port"] = 1  # nothing listens here
_res = srv.call_tool(_down_cfg, "ollama_chat", {"prompt": "Hello."})
check("ollama_chat with Ollama down is honest ok:false, never fake",
      _res.get("ok") is False and "not reachable" in _res.get("error", ""),
      str(_res)[:200])
_mock.shutdown()


# v0.6.6 FILE COPY + BACKGROUND ACTIVITY: silent tower writes, no
# PowerShell window. Writes only under the allowlist, refuses anything
# else, verifies SHA-256, backs up on overwrite, logs the copy.
import base64 as _b64
import hashlib as _hl
import tempfile as _tf
_tmp = _tf.mkdtemp(prefix="billet-write-test-")
_wcfg = json.loads(json.dumps(cfg))
_wcfg["blender"] = dict(_wcfg.get("blender", {}))
_wcfg["blender"]["script_allowlist_dirs"] = [_tmp]
_wcfg["library"] = dict(_wcfg.get("library", {}))
_wcfg["library"]["root"] = _tmp
_wcfg["library"]["alt_root"] = ""
_body = "print('hello from the file tool')\n"
_sha = _hl.sha256(_body.encode()).hexdigest()
_res = srv.call_tool(_wcfg, "billet_write_file",
                     {"path": os.path.join(_tmp, "sub", "hello.txt"),
                      "content": _body, "sha256": _sha})
check("billet_write_file writes text under the allowlist + SHA-256 ok",
      _res.get("ok") is True and _res.get("bytes") == len(_body)
      and Path(_res.get("path", "")).read_text() == _body, str(_res)[:200])
_res2 = srv.call_tool(_wcfg, "billet_write_file",
                      {"path": os.path.join(_tmp, "sub", "hello.txt"),
                       "content": "different\n"})
check("billet_write_file refuses to overwrite without overwrite=true",
      _res2.get("ok") is False and "already exists" in _res2.get("error", ""),
      str(_res2)[:200])
_res3 = srv.call_tool(_wcfg, "billet_write_file",
                      {"path": os.path.join(_tmp, "sub", "hello.txt"),
                       "content_b64": _b64.b64encode(b"v2\n").decode(),
                       "overwrite": True})
check("billet_write_file overwrites with overwrite=true + backs up",
      _res3.get("ok") is True and _res3.get("overwritten") is True
      and Path(_tmp, "sub", "hello.txt").read_text() == "v2\n"
      and Path(_tmp, "sub", "hello.txt.bak").read_text() == _body,
      str(_res3)[:200])
_res4 = srv.call_tool(_wcfg, "billet_write_file",
                      {"path": os.path.join(_tmp, "x.txt"),
                       "content": "x\n",
                       "sha256": "0" * 64})
check("billet_write_file refuses on SHA-256 mismatch",
      _res4.get("ok") is False and "mismatch" in _res4.get("error", ""),
      str(_res4)[:200])
_res5 = srv.call_tool(_wcfg, "billet_write_file",
                      {"path": "/etc/passwd", "content": "x\n"})
check("billet_write_file refuses a path outside the allowlist",
      _res5.get("ok") is False and "allowlist" in _res5.get("error", ""),
      str(_res5)[:200])
_res6 = srv.call_tool(_wcfg, "billet_write_file",
                      {"path": os.path.join(_tmp, "..", "escape.txt"),
                       "content": "x\n"})
check("billet_write_file refuses a .. traversal out of the allowlist",
      _res6.get("ok") is False and "allowlist" in _res6.get("error", ""),
      str(_res6)[:200])
_res7 = srv.call_tool(_wcfg, "billet_activity", {})
check("billet_activity returns busy/jobs/recent structure",
      _res7.get("ok") is True and "busy" in _res7 and "jobs" in _res7
      and "recent" in _res7 and _res7.get("version") == "0.8.0",
      str(_res7)[:200])
_jid = srv._activity_start("ollama_chat", "Asking local AI (test)")
_snap = srv._activity_snapshot()
check("activity registry shows a started job as busy",
      _snap.get("busy") is True
      and any(j.get("tool") == "ollama_chat" for j in _snap.get("jobs", [])),
      str(_snap)[:200])
srv._activity_finish(_jid, True)
_snap2 = srv._activity_snapshot()
check("activity registry clears a finished job + keeps it in recent",
      _snap2.get("busy") is False
      and any(r.get("tool") == "ollama_chat" for r in _snap2.get("recent", [])),
      str(_snap2)[:200])
check("tools.json now lists billet_write_file + billet_activity (209 tools)",
      "billet_write_file" in names and "billet_activity" in names
      and len(tools) == 209, f"got {len(tools)}")

print(f"\n{passed} passed, {failed} failed")
sys.exit(1 if failed else 0)
