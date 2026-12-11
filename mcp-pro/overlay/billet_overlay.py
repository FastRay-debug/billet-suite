#!/usr/bin/env python3
# -*- coding: ascii -*-
"""Billet Overlay -- small draggable floating tachometer for Windows.
Billet Audio Works. Look A: Gunmetal Orange, racing look.

What it is, in plain words:
  A tiny window that floats on top of everything else. Drag it anywhere.
  It shows, live:
    - GPU usage on a 3D tachometer gauge (the gauge face is the real
      Billet Tachometer part from the 3D Library, rendered in Blender in
      Look A Gunmetal Orange -- bezel, 3D tick marks, 3D numbers 0-100,
      redline past 85, not a painted flat gauge. The needle is drawn
      live on top of it.)
    - GPU memory (VRAM) usage, e.g. "GPU MEM 8.2/12.0 GB  68%", from
      nvidia-smi. No NVIDIA card -> says "(no GPU)", never fake zeros.
    - CPU usage and RAM usage as numbers
    - What background work is running right now (Blender render, file
      copy, Ollama chat...) -- the same activity the tray icon lights
      up for. When nothing is running it says "idle".

Where the numbers come from (all local, nothing leaves the machine):
  - GPU: nvidia-smi (the RTX card's own tool). No NVIDIA card, or no
    nvidia-smi: the gauge falls back to CPU usage and says so plainly.
  - CPU / RAM: Windows itself (GetSystemTimes / GlobalMemoryStatusEx).
  - Background activity: the gateway's activity.json (gateway v0.6.6+)
    in %LOCALAPPDATA%\\Billet Audio Works\\Billet Pro\\mcp\\.

How to run it:
  pythonw billet_overlay.py        (no black console window)
  or Start-Billet-Overlay.ps1      (finds Python, starts it hidden)
  Drag anywhere on the window to move it. Click the X (top-right) to
  close it. It never needs Blender, ComfyUI, or the internet at run
  time -- the gauge face is a PNG render of the real 3D Dial part.

Mock mode (for a screenshot / preview without a GPU):
  BILLET_OVERLAY_MOCK=1 python billet_overlay.py
"""
import ctypes
import json
import math
import os
import subprocess
import sys
import time

try:
    import tkinter as tk
    HAS_TK = True
except Exception:  # pragma: no cover - headless machines
    tk = None
    HAS_TK = False

APP_NAME = "Billet Overlay"
APP_VERSION = "1.0.1"
COMPANY = "Billet Audio Works"

# Look A - Gunmetal Orange (same as the tray / Editor Skin 1)
BG = "#1a1a1c"
PANEL = "#232326"
TEXT = "#f2f2f2"
MUTED = "#b0b0b5"
ORANGE = "#ff7a1a"
ORANGE_GLOW = "#ffb347"
CYAN = "#22d3ee"
GREEN = "#4ade80"
RED = "#f87171"
BORDER = "#3f3f46"

WIN_W, WIN_H = 300, 400
GAUGE_CX, GAUGE_CY, GAUGE_R = 150, 108, 84
FACE_PX = 168  # gauge face image size on screen (render is 512x512)

# Gauge face: the real Billet Tachometer part, rendered in Blender. It is
# a NEW part (built 2026-12-10 because the old Billet-Dial is a blank disc
# with no tick marks or numbers -- used as a gauge face it looked flat and
# Fast called it ugly, rightly). Searched in this order; first hit wins.
# The shipped knob-1.png is the last fallback face (also a real 3D part
# render, the Billet Knob, top view). If nothing is found the gauge is
# drawn with canvas arcs instead -- still orange, still a tachometer,
# never a crash, and the label says so plainly.
FACE_CANDIDATES = [
    ("ship", "Billet-Tachometer-skin1.png"),
    ("env", "BILLET_OVERLAY_TEXTURES", "Billet-Tachometer-skin1.png"),
    ("lib", r"C:\Rap Tyght\AI\3D Library\Renders\Skins\gui",
     "Billet-Tachometer-skin1.png"),
    ("lib", r"C:\Rap Tyght\AI\3D Library\Renders\Skins\Skin1-GunmetalOrange",
     "Billet-Tachometer-skin1.png"),
    ("env", "BILLET_OVERLAY_TEXTURES", "Billet-Dial-skin1.png"),
    ("lib", r"C:\Rap Tyght\AI\3D Library\Renders\Skins",
     "Billet-Dial-skin1.png"),
    ("lib", r"C:\Rap Tyght\AI\3D Library\Renders\Skins\Skin1-GunmetalOrange",
     "Billet-Dial-skin1.png"),
    ("lib", r"C:\Rap Tyght\AI\3D Library\Renders\Skins\gui",
     "Billet-Dial-skin1.png"),
    ("lib", r"C:\Rap Tyght\AI\3D Library\Renders",
     "Billet-Dial-skin1.png"),
]


def _here():
    return os.path.dirname(os.path.abspath(__file__))


def find_gauge_face():
    """Return (path, kind) for the gauge face, or (None, 'drawn')."""
    for cand in FACE_CANDIDATES:
        if cand[0] == "ship":
            path = os.path.join(_here(), "textures", cand[1])
            if os.path.isfile(path):
                return path, "tachometer-3d-part"
            continue
        kind, base, name = cand
        d = os.environ.get(base, "") if kind == "env" else base
        if not d:
            continue
        path = os.path.join(d, name)
        if os.path.isfile(path):
            return path, ("tachometer-3d-part"
                          if "Tachometer" in name else "dial-3d-part")
    shipped = os.path.join(_here(), "textures", "knob-1.png")
    if os.path.isfile(shipped):
        return shipped, "knob-3d-part"
    return None, "drawn"


def format_gpu_mem(gpu):
    """GPU VRAM line. Never fakes it: no card / no numbers -> says so.
    gpu is the dict from SystemStats.gpu_percent() (or None)."""
    if not gpu:
        return "GPU MEM -- (no GPU)", 0.0
    used = gpu.get("mem_used_gb")
    total = gpu.get("mem_total_gb")
    if used is None or total is None or not total:
        return "GPU MEM -- (no GPU)", 0.0
    pct = max(0.0, min(100.0, 100.0 * used / total))
    return "GPU MEM %.1f/%.1f GB  %d%%" % (used, total, round(pct)), pct


def needle_angle(value):
    """0-100% -> tachometer angle in degrees, -120 (left) .. +120 (right).
    0 degrees is straight up (12 o'clock), clockwise is positive."""
    v = max(0.0, min(100.0, float(value)))
    return -120.0 + (v / 100.0) * 240.0


def needle_xy(value, cx=GAUGE_CX, cy=GAUGE_CY, r=GAUGE_R):
    """Needle tip (x, y) on the canvas for a 0-100 value."""
    a = math.radians(needle_angle(value))
    return (cx + r * math.sin(a), cy - r * math.cos(a))


# ------------------------------------------------------------- live stats
class SystemStats:
    """CPU / RAM / GPU, stdlib only on Windows. Every method returns
    None when it cannot measure (no GPU, not Windows) -- the overlay
    says so plainly instead of showing a fake zero."""

    def __init__(self):
        self._prev = None
        self._prev_time = None

    def cpu_percent(self):
        if os.name != "nt":
            return None
        try:
            k32 = ctypes.windll.kernel32
            idle = ctypes.c_ulonglong()
            kernel = ctypes.c_ulonglong()
            user = ctypes.c_ulonglong()
            if not k32.GetSystemTimes(ctypes.byref(idle),
                                      ctypes.byref(kernel),
                                      ctypes.byref(user)):
                return None
            now = time.time()
            total = kernel.value + user.value
            if self._prev is None:
                self._prev = (idle.value, total)
                self._prev_time = now
                return None
            idle_d = idle.value - self._prev[0]
            total_d = total - self._prev[1]
            self._prev = (idle.value, total)
            self._prev_time = now
            if total_d <= 0:
                return 0.0
            return round(max(0.0, min(100.0,
                                       100.0 * (1.0 - idle_d / total_d))), 1)
        except Exception:
            return None

    def ram_percent(self):
        if os.name != "nt":
            return None
        try:
            class _Mem(ctypes.Structure):
                _fields_ = [("dwLength", ctypes.c_ulong),
                            ("dwMemoryLoad", ctypes.c_ulong),
                            ("ullTotalPhys", ctypes.c_ulonglong),
                            ("ullAvailPhys", ctypes.c_ulonglong),
                            ("ullTotalPageFile", ctypes.c_ulonglong),
                            ("ullAvailPageFile", ctypes.c_ulonglong),
                            ("ullTotalVirtual", ctypes.c_ulonglong),
                            ("ullAvailVirtual", ctypes.c_ulonglong),
                            ("ullAvailExtendedVirtual", ctypes.c_ulonglong)]
            m = _Mem()
            m.dwLength = ctypes.sizeof(_Mem)
            if not ctypes.windll.kernel32.GlobalMemoryStatusEx(
                    ctypes.byref(m)):
                return None
            return {"percent": float(m.dwMemoryLoad),
                    "total_gb": round(m.ullTotalPhys / (1024 ** 3), 1),
                    "used_gb": round((m.ullTotalPhys - m.ullAvailPhys)
                                     / (1024 ** 3), 1)}
        except Exception:
            return None

    def gpu_percent(self):
        """nvidia-smi, the NVIDIA card's own tool. Returns
        {"percent":, "mem_used_gb":, "mem_total_gb":} or None."""
        try:
            exe = "nvidia-smi.exe" if os.name == "nt" else "nvidia-smi"
            kw = {}
            if os.name == "nt":
                kw["creationflags"] = 0x08000000  # CREATE_NO_WINDOW
            out = subprocess.run(
                [exe, "--query-gpu=utilization.gpu,memory.used,memory.total",
                 "--format=csv,noheader,nounits"],
                capture_output=True, text=True, timeout=5, **kw)
            line = (out.stdout or "").strip().splitlines()
            if not line:
                return None
            parts = [p.strip() for p in line[0].split(",")]
            if len(parts) < 3:
                return None
            return {"percent": float(parts[0]),
                    "mem_used_gb": round(float(parts[1]) / 1024, 1),
                    "mem_total_gb": round(float(parts[2]) / 1024, 1)}
        except Exception:
            return None


def read_activity():
    """Background work from the gateway's activity.json (v0.6.6+).
    Returns {"busy": bool, "summary": str} -- 'idle' when nothing runs
    or the gateway has never written the file (old gateway)."""
    cands = []
    local = os.environ.get("LOCALAPPDATA", "")
    if local:
        cands.append(os.path.join(
            local, "Billet Audio Works", "Billet Pro", "mcp",
            "activity.json"))
        cands.append(os.path.join(
            local, "Billet Audio Works", "MCP", "activity.json"))
    cands.append(os.path.join(_here(), "activity.json"))
    for path in cands:
        try:
            if not os.path.isfile(path):
                continue
            with open(path, "r", encoding="utf-8") as fh:
                data = json.load(fh)
            jobs = data.get("jobs") or []
            if data.get("busy") and jobs:
                return {"busy": True,
                        "summary": str(jobs[0].get("summary") or
                                       jobs[0].get("tool") or "working")}
            return {"busy": False, "summary": "idle"}
        except Exception:
            continue
    return {"busy": False, "summary": "idle"}


def mock_stats():
    """Fixed demo numbers for a preview / screenshot (no GPU needed)."""
    return {"gpu": {"percent": 65.0, "mem_used_gb": 7.8,
                    "mem_total_gb": 12.0},
            "cpu": 42.0,
            "ram": {"percent": 58.0, "total_gb": 64.0, "used_gb": 37.1},
            "activity": {"busy": True,
                         "summary": "Blender render (12s)"}}


# ------------------------------------------------------------------- GUI
class BilletOverlayApp:
    """Tiny topmost window. Drag anywhere to move it, X to close it."""

    def __init__(self, root, mock=False):
        self.root = root
        self.mock = mock
        self.stats = SystemStats()
        self.face_path, self.face_kind = find_gauge_face()
        self.face_img = None
        self._drag = None
        self._build()
        self._tick()

    def _build(self):
        root = self.root
        root.title("%s %s" % (APP_NAME, APP_VERSION))
        root.configure(bg=BG)
        root.geometry("%dx%d+100+100" % (WIN_W, WIN_H))
        root.overrideredirect(True)  # no title bar -- drag it, X closes it
        root.attributes("-topmost", True)
        root.resizable(False, False)
        try:
            root.attributes("-alpha", 0.96)
        except Exception:
            pass

        head = tk.Frame(root, bg=PANEL, height=30)
        head.pack(fill="x")
        tk.Label(head, text="BILLET", bg=PANEL, fg=ORANGE,
                 font=("Segoe UI", 11, "bold")).pack(side="left", padx=8)
        tk.Label(head, text="OVERLAY", bg=PANEL, fg=MUTED,
                 font=("Segoe UI", 11, "bold")).pack(side="left")
        close = tk.Label(head, text=" X ", bg=PANEL, fg=TEXT,
                         font=("Segoe UI", 11, "bold"), cursor="hand2")
        close.pack(side="right", padx=4)
        close.bind("<Button-1>", lambda _e: root.destroy())
        for w in (head,):
            w.bind("<ButtonPress-1>", self._drag_start)
            w.bind("<B1-Motion>", self._drag_move)

        self.canvas = tk.Canvas(root, width=WIN_W, height=240, bg=BG,
                                highlightthickness=0)
        self.canvas.pack()
        self.canvas.bind("<ButtonPress-1>", self._drag_start)
        self.canvas.bind("<B1-Motion>", self._drag_move)
        self._draw_face()

        self.cpu_var = tk.StringVar(value="CPU --%")
        self.ram_var = tk.StringVar(value="RAM --%")
        row = tk.Frame(root, bg=BG)
        row.pack(fill="x", padx=10, pady=(0, 2))
        tk.Label(row, textvariable=self.cpu_var, bg=BG, fg=CYAN,
                 font=("Segoe UI", 11, "bold")).pack(side="left")
        tk.Label(row, textvariable=self.ram_var, bg=BG, fg=ORANGE,
                 font=("Segoe UI", 11, "bold")).pack(side="right")

        # GPU memory (VRAM): text line + thin bar. Never fake zeros.
        self.gpumem_var = tk.StringVar(value="GPU MEM -- (no GPU)")
        tk.Label(root, textvariable=self.gpumem_var, bg=BG, fg=MUTED,
                 font=("Segoe UI", 10, "bold"), anchor="w").pack(
                     fill="x", padx=10)
        self.mem_bar = tk.Canvas(root, width=280, height=6, bg=BG,
                                 highlightthickness=0)
        self.mem_bar.pack(fill="x", padx=10, pady=(2, 2))
        self.mem_bar.create_rectangle(0, 0, 280, 6, fill=PANEL,
                                      outline="")
        self.mem_fill = self.mem_bar.create_rectangle(
            0, 0, 0, 6, fill=ORANGE, outline="")

        self.act_var = tk.StringVar(value="idle")
        act = tk.Label(root, textvariable=self.act_var, bg=BG, fg=MUTED,
                       font=("Segoe UI", 10), wraplength=WIN_W - 20,
                       anchor="w", justify="left")
        act.pack(fill="x", padx=10)
        hint = tk.Label(root, text="Drag to move  |  Click X to close",
                        bg=BG, fg=MUTED, font=("Segoe UI", 8))
        hint.pack(pady=(2, 6))

    def _draw_face(self):
        c = self.canvas
        c.delete("all")
        # Gauge face: the real 3D Tachometer part render, if we found it.
        # The render is 512x512; the gauge on screen is FACE_PX, so
        # shrink it to fit (PIL when available, else Tk's own subsample).
        if self.face_path and self.face_img is None:
            try:
                img = tk.PhotoImage(file=self.face_path)
                if img.width() > FACE_PX or img.height() > FACE_PX:
                    try:
                        from PIL import Image, ImageTk
                        pil = Image.open(self.face_path).convert("RGBA")
                        pil.thumbnail((FACE_PX, FACE_PX), Image.LANCZOS)
                        self.face_img = ImageTk.PhotoImage(pil)
                    except Exception:
                        self.face_img = img.subsample(3, 3)
                else:
                    self.face_img = img
            except Exception:
                self.face_img = None
        if self.face_img is not None:
            c.create_image(GAUGE_CX, GAUGE_CY, image=self.face_img)
        else:
            # Drawn fallback: dark dial + orange arc + ticks. Still a
            # tachometer, never a blank window.
            c.create_oval(GAUGE_CX - GAUGE_R, GAUGE_CY - GAUGE_R,
                          GAUGE_CX + GAUGE_R, GAUGE_CY + GAUGE_R,
                          fill=PANEL, outline=BORDER, width=2)
            for v in range(0, 101, 10):
                x1, y1 = needle_xy(v, r=GAUGE_R - 6)
                x2, y2 = needle_xy(v, r=GAUGE_R - 16)
                c.create_line(x1, y1, x2, y2, fill=MUTED, width=2)
        # No Tk sweep arc here on purpose: the 3D face carries its own
        # tick marks, numbers and redline. A drawn arc on top of it just
        # clashed with the real scale -- that was part of the ugly look.
        # Needle (live, redrawn every tick): dark outline under a thick
        # orange needle so it reads over the 3D face, + centre bolt hub.
        self.needle_bg = c.create_line(GAUGE_CX, GAUGE_CY,
                                       *needle_xy(0, r=GAUGE_R - 22),
                                       fill="#111113", width=7,
                                       arrow="last", arrowshape=(10, 12, 5))
        self.needle = c.create_line(GAUGE_CX, GAUGE_CY,
                                    *needle_xy(0, r=GAUGE_R - 22),
                                    fill=ORANGE_GLOW, width=4,
                                    arrow="last", arrowshape=(8, 10, 4))
        c.create_oval(GAUGE_CX - 10, GAUGE_CY - 10,
                      GAUGE_CX + 10, GAUGE_CY + 10,
                      fill=PANEL, outline=ORANGE, width=2)
        self.gpu_var = tk.StringVar(value="GPU --%")
        self.gpu_lbl = tk.Label(self.canvas, textvariable=self.gpu_var,
                                bg=BG, fg=TEXT,
                                font=("Segoe UI", 13, "bold"))
        # Below the face, not on top of it: the old label sat at CY+62,
        # inside the bottom edge of the gauge -- another part of the ugly.
        self.gpu_win = c.create_window(GAUGE_CX, GAUGE_CY + 100,
                                       window=self.gpu_lbl)
        self.face_lbl = tk.Label(
            self.canvas,
            text=("3D gauge: Billet Tachometer part" if self.face_kind ==
                  "tachometer-3d-part" else
                  "3D gauge: Billet Dial part" if self.face_kind ==
                  "dial-3d-part" else
                  "3D gauge: Billet Knob part" if self.face_kind ==
                  "knob-3d-part" else "Gauge: drawn (no 3D part found)"),
            bg=BG, fg=MUTED, font=("Segoe UI", 8))
        c.create_window(GAUGE_CX, GAUGE_CY + 118, window=self.face_lbl)

    def _drag_start(self, event):
        self._drag = (event.x_root - self.root.winfo_x(),
                      event.y_root - self.root.winfo_y())

    def _drag_move(self, event):
        if self._drag:
            self.root.geometry("+%d+%d" % (
                event.x_root - self._drag[0],
                event.y_root - self._drag[1]))

    def _tick(self):
        if self.mock:
            st = mock_stats()
        else:
            gpu = self.stats.gpu_percent()
            cpu = self.stats.cpu_percent()
            ram = self.stats.ram_percent()
            st = {"gpu": gpu, "cpu": cpu, "ram": ram,
                  "activity": read_activity()}
        gpu = st.get("gpu") or {}
        gv = gpu.get("percent")
        if gv is None:
            # No NVIDIA card: the gauge falls back to CPU and says so.
            gv = st.get("cpu")
            glabel = "CPU %s%%" % ("--" if gv is None else round(gv))
            glabel += " (no GPU)"
        else:
            glabel = "GPU %s%%" % round(gv)
        self.gpu_var.set(glabel)
        x, y = needle_xy(gv if gv is not None else 0)
        self.canvas.coords(self.needle_bg, GAUGE_CX, GAUGE_CY, x, y)
        self.canvas.coords(self.needle, GAUGE_CX, GAUGE_CY, x, y)
        mem_text, mem_pct = format_gpu_mem(gpu)
        self.gpumem_var.set(mem_text)
        self.mem_bar.coords(self.mem_fill, 0, 0, 280 * mem_pct / 100.0, 6)
        cpu = st.get("cpu")
        self.cpu_var.set("CPU %s%%" % ("--" if cpu is None else round(cpu)))
        ram = st.get("ram") or {}
        rp = ram.get("percent")
        if rp is None:
            self.ram_var.set("RAM --%")
        else:
            self.ram_var.set("RAM %d%%  %.1f/%.1f GB" % (
                round(rp), ram.get("used_gb", 0), ram.get("total_gb", 0)))
        act = st.get("activity") or {"busy": False, "summary": "idle"}
        if act.get("busy"):
            self.act_var.set("WORKING: %s" % act.get("summary", "working"))
        else:
            self.act_var.set("idle - nothing running in the background")
        self.root.after(1000, self._tick)


def main(argv=None):
    mock = os.environ.get("BILLET_OVERLAY_MOCK", "") == "1"
    if not HAS_TK:
        print("Billet Overlay needs tkinter (comes with most Python "
              "installs). On Windows it is included with python.org "
              "Python.", file=sys.stderr)
        return 2
    root = tk.Tk()
    BilletOverlayApp(root, mock=mock)
    root.mainloop()
    return 0


if __name__ == "__main__":
    sys.exit(main())
