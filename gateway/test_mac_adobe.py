"""Mac Adobe wiring: After Effects / Photoshop through AppleScript, Premiere running check,
aerender next to the app, and the bridges' Mac job folder. Runs anywhere (BILLET_FORCE_MAC)."""
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
os.environ["BILLET_FORCE_MAC"] = "1"
TMP = tempfile.mkdtemp(prefix="billet-macadobe-")
os.environ["BILLET_SUPPORT_ROOT"] = TMP
sys.path.insert(0, str(HERE))
import billet_platform as BP  # noqa: E402
import billet_mcp_server as srv  # noqa: E402

passed = failed = 0


def check(name, cond, info=""):
    global passed, failed
    if cond:
        passed += 1
        print("  PASS", name)
    else:
        failed += 1
        print("  FAIL", name, info)


cfg = srv.load_config() if hasattr(srv, "load_config") else {}
jobs = srv._adobe_jobs_dir(cfg)
check("jobs folder is in the Billet support folder on a Mac",
      jobs.startswith(TMP) and jobs.endswith(os.path.join("MCP", "jobs")), jobs)

# --- app not open -> honest answer, nothing run
calls = []
real_run = subprocess.run
BP.running_mac_app = lambda key: None
BP.find_mac_apps = lambda key: []
res = srv._adobe_dispatch(cfg, "aftereffects_project_info", {})
check("AE closed/not installed -> ok:false, says not installed", res.get("ok") is False and "not installed" in res.get("message", ""), res)
res = srv._adobe_dispatch(cfg, "photoshop_document_info", {})
check("Photoshop closed -> ok:false", res.get("ok") is False and res.get("error") == "photoshop_not_running", res)
res = srv._premiere_job(cfg, "project_info", {})
check("Premiere closed -> ok:false with Mac set-up step", res.get("ok") is False and "Set Up Adobe Bridges" in res.get("message", ""), res)

# --- app open: AppleScript runs the bridge, the result file comes back
FAKE_AE = "/Applications/Adobe After Effects 2026/Adobe After Effects 2026.app"
FAKE_PS = "/Applications/Adobe Photoshop 2026/Adobe Photoshop 2026.app"
BP.running_mac_app = lambda key: {"aftereffects": FAKE_AE, "photoshop": FAKE_PS}.get(key)


def fake_run(argv, **kw):
    if argv and argv[0] == "/usr/bin/osascript":
        calls.append(argv)
        src = argv[2]
        name = "ae_result.json" if "DoScript" in src else "photoshop_result.json"
        job = json.loads(Path(jobs, name.replace("result", "job")).read_text())
        Path(jobs, name).write_text(json.dumps({"ok": True, "action": job["action"], "result": {"echo": job["params"]}}))
        return subprocess.CompletedProcess(argv, 0, "", "")
    return real_run(argv, **kw)


srv.subprocess.run = fake_run
res = srv._adobe_dispatch(cfg, "aftereffects_create_comp", {"name": "Hook"})
src = calls[-1][2] if calls else ""
check("AE: the bridge result comes back through AppleScript",
      res.get("ok") is True and res.get("action") == "create_comp" and res.get("via") == "applescript", res)
check("AE: tells the open After Effects copy to DoScript the bridge file",
      'tell application "Adobe After Effects 2026"' in src and "DoScript" in src and "billet_ae_bridge.jsx" in src and "$.evalFile" in src, src)
res = srv._adobe_dispatch(cfg, "photoshop_new_document", {"width": 100})
src = calls[-1][2]
check("PS: 'do javascript' with the Photoshop bridge", res.get("ok") is True and "do javascript" in src
      and "Adobe Photoshop 2026" in src and "billet_photoshop_bridge.jsx" in src, src)
seen = []
srv.subprocess.run = lambda argv, **kw: (seen.append(argv), subprocess.CompletedProcess(argv, 0, "", ""))[1]
srv._adobe_mac_eval("photoshop", FAKE_PS, "/Applications/Billet MCP Gateway.app/Contents/x's \"b\".jsx", 30)
src = seen[-1][2]
check("paths with spaces and quotes are URL-encoded inside the JavaScript",
      "Billet%20MCP%20Gateway.app" in src and "x%27s%20%22b%22.jsx" in src, src)
check("the open copy is named the way AppleScript knows it",
      'tell application "Adobe Photoshop 2026"' in src, src)
srv.subprocess.run = fake_run

# --- automation permission refused -> plain fix


def denied(argv, **kw):
    if argv and argv[0] == "/usr/bin/osascript":
        return subprocess.CompletedProcess(argv, 1, "", "execution error: Not authorized to send Apple events to Adobe Photoshop 2026. (-1743)")
    return real_run(argv, **kw)


srv.subprocess.run = denied
res = srv._adobe_dispatch(cfg, "photoshop_document_info", {})
check("Automation refused -> names the System Settings switch",
      res.get("error") == "automation_permission_needed" and "Automation" in res.get("message", ""), res)

# --- bridge ran but wrote nothing (AE file-write setting off)


def silent(argv, **kw):
    if argv and argv[0] == "/usr/bin/osascript":
        return subprocess.CompletedProcess(argv, 0, "", "")
    return real_run(argv, **kw)


srv.subprocess.run = silent
srv.time.sleep = lambda s: None
res = srv._adobe_dispatch(cfg, "aftereffects_project_info", {})
check("no result file -> ok:false naming the AE scripting setting",
      res.get("error") == "bridge_no_result" and "Allow Scripts to Write Files" in res.get("message", ""), res)
srv.subprocess.run = real_run

# --- aerender next to the app
BP.find_mac_apps = lambda key: []
res = srv._adobe_dispatch(cfg, "aftereffects_render", {"project": "/tmp/a.aep", "comp": "Main", "output": "/tmp/o.mov"})
check("aerender without After Effects -> honest", res.get("ok") is False and res.get("error") == "aerender_not_found", res)

# --- bridges: Mac job folder inside the .jsx (run the real function with a fake ExtendScript $)
for rel, jobname in (("aftereffects/billet_ae_bridge.jsx", "ae_job.json"),
                     ("photoshop/billet_photoshop_bridge.jsx", "photoshop_job.json"),
                     ("premiere/billet_premiere_bridge.jsx", "premiere_job.json")):
    text = (HERE / "bridges" / rel).read_text()
    start = text.index("function billet_isMac()")
    end = text.index("\n}\n", text.index("function billet_jobsDir()")) + 3
    js = ("var $ = {os: 'Macintosh OS 15.1', getenv: function(){return '';}};"
          "var Folder = {userData: {fsName: '/Users/lala/Library/Application Support'}};"
          + text[start:end] + "console.log(billet_jobsDir() + BILLET_SEP + '%s');" % jobname)
    out = real_run(["node", "-e", js], capture_output=True, text=True).stdout.strip()
    check("%s: Mac job file is %s" % (rel.split("/")[0], out),
          out == "/Users/lala/Library/Application Support/Billet Audio Works/MCP/jobs/" + jobname, out)
    js_win = js.replace("Macintosh OS 15.1", "Windows/64 10.0").replace("return '';", "return 'C:\\\\Users\\\\x\\\\AppData\\\\Local';")
    out = real_run(["node", "-e", js_win], capture_output=True, text=True).stdout.strip()
    check("%s: Windows path unchanged" % rel.split("/")[0],
          out == "C:\\Users\\x\\AppData\\Local\\Billet Audio Works\\MCP\\jobs\\" + jobname, out)

panel = (HERE / "bridges/premiere/BilletPremierePanel/jsx/billet_premiere_bridge.jsx").read_text()
check("Premiere panel carries the same (Mac-aware) bridge",
      panel == (HERE / "bridges/premiere/billet_premiere_bridge.jsx").read_text())
check("Photoshop UXP has no hard-coded Windows user",
      "C:/Users/Dell" not in (HERE / "bridges/photoshop/billet_photoshop_uxp.psjs").read_text())

print("\n%d passed, %d failed" % (passed, failed))
sys.exit(1 if failed else 0)
