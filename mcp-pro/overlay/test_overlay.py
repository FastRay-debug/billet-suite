#!/usr/bin/env python3
# -*- coding: ascii -*-
"""Tests for Billet Overlay -- no GPU, no window, no Tk needed for the
pure parts (needle math, face search, activity parsing). Run:
  python3 test_overlay.py
"""
import json
import os
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import billet_overlay as ov

passed = failed = 0


def check(name, ok, detail=""):
    global passed, failed
    if ok:
        passed += 1
        print(f"  PASS {name}")
    else:
        failed += 1
        print(f"  FAIL {name} {detail}")


check("needle_angle: 0% is -120, 50% is 0, 100% is +120",
      ov.needle_angle(0) == -120.0 and ov.needle_angle(50) == 0.0
      and ov.needle_angle(100) == 120.0)
check("needle_angle clamps outside 0-100",
      ov.needle_angle(-5) == -120.0 and ov.needle_angle(150) == 120.0)
x, y = ov.needle_xy(50)
check("needle_xy 50% points straight up",
      abs(x - ov.GAUGE_CX) < 0.01 and y < ov.GAUGE_CY, f"got {(x, y)}")
x0, y0 = ov.needle_xy(0)
x1, y1 = ov.needle_xy(100)
check("needle_xy 0% is left, 100% is right",
      x0 < ov.GAUGE_CX and x1 > ov.GAUGE_CX and y0 > y1 - 1)

path, kind = ov.find_gauge_face()
check("find_gauge_face finds the shipped knob fallback in this folder",
      path is not None and os.path.isfile(path) and kind == "knob-3d-part",
      f"got {(path, kind)}")
check("face search tries the Tachometer part first, Dial after it",
      ov.FACE_CANDIDATES[0][1] == "Billet-Tachometer-skin1.png"
      and any(c[-1] == "Billet-Dial-skin1.png"
              for c in ov.FACE_CANDIDATES),
      str([c[-1] for c in ov.FACE_CANDIDATES]))

# GPU memory line: real numbers, honest "(no GPU)" when there is none.
text, pct = ov.format_gpu_mem({"percent": 65.0, "mem_used_gb": 7.8,
                               "mem_total_gb": 12.0})
check("format_gpu_mem shows VRAM used/total + percent",
      text == "GPU MEM 7.8/12.0 GB  65%" and pct == 65.0, text)
text, pct = ov.format_gpu_mem({"percent": 17.0, "mem_used_gb": 8.2,
                               "mem_total_gb": 12.0})
check("format_gpu_mem works for Fast's tower numbers (8.2/12.0 GB)",
      text.startswith("GPU MEM 8.2/12.0 GB") and 68 <= pct <= 69, text)
text, pct = ov.format_gpu_mem(None)
check("format_gpu_mem says (no GPU) instead of fake zeros",
      text == "GPU MEM -- (no GPU)" and pct == 0.0, text)
text, pct = ov.format_gpu_mem({"percent": 0.0})
check("format_gpu_mem says (no GPU) when nvidia-smi gave no memory",
      "(no GPU)" in text and pct == 0.0, text)

# Activity parsing: busy file -> summary; idle file -> idle; missing -> idle.
_act = HERE / "activity.json"
_act.write_text(json.dumps({"ok": True, "busy": True, "jobs": [
    {"tool": "blender_render", "summary": "Blender render",
     "started": 0}], "recent": []}))
os.environ["LOCALAPPDATA"] = str(HERE)
got = ov.read_activity()
check("read_activity reports a busy job's summary",
      got.get("busy") is True and got.get("summary") == "Blender render",
      str(got))
_act.write_text(json.dumps({"ok": True, "busy": False, "jobs": [],
                            "recent": []}))
got = ov.read_activity()
check("read_activity reports idle when nothing runs",
      got.get("busy") is False and got.get("summary") == "idle", str(got))
_act.unlink()
got = ov.read_activity()
check("read_activity reports idle when there is no activity file",
      got.get("busy") is False, str(got))

# Mock stats: fixed demo numbers, no hardware needed.
st = ov.mock_stats()
check("mock_stats gives GPU/CPU/RAM/activity demo numbers",
      st["gpu"]["percent"] == 65.0 and st["cpu"] == 42.0
      and st["ram"]["percent"] == 58.0 and st["activity"]["busy"] is True)

# Stats object degrades honestly off Windows (no fake zeros).
ss = ov.SystemStats()
check("SystemStats.cpu_percent is None off Windows (honest, not 0)",
      ss.cpu_percent() is None)
check("SystemStats.gpu_percent is None with no nvidia-smi",
      ss.gpu_percent() is None)

check("overlay is ASCII-only (Billet rule)",
      all(b < 128 for b in (HERE / "billet_overlay.py").read_bytes()))
check("no 'Resolve' / 'DaVinci' in user-facing overlay code",
      "Resolve" not in (HERE / "billet_overlay.py").read_text()
      and "DaVinci" not in (HERE / "billet_overlay.py").read_text())

print(f"\n{passed} passed, {failed} failed")
sys.exit(1 if failed else 0)
