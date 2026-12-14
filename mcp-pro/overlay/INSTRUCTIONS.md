# Billet Overlay — Instruction Manual

A tiny window that floats on top of everything else and shows, live,
how hard your computer is working and what background work is running.
Billet Audio Works, Look A Gunmetal Orange.

## 1. Start it

- **From the tray:** right-click the Billet tray icon (bottom-right,
  by the clock) → **Floating tachometer (show)**.
- **From the Start Menu:** Billet Audio Works → Billet MCP Suite →
  **Billet Overlay (floating tachometer)**.
- **By hand:** run `Start-Billet-Overlay.ps1` (it finds Python and
  starts the overlay with no black window).

If Python is missing, the launcher says so plainly and gives you the
official download link (python.org). It never fails silently.

## 2. What you see

- **The big gauge:** GPU usage, 0–100%. The gauge face is the real
  Billet Tachometer part from the 3D Library, rendered in Look A
  Gunmetal Orange — bezel, 3D tick marks, 3D numbers 0–100, redline
  past 85. The needle moves live.
  - No NVIDIA card on the machine? The gauge shows CPU instead and
    says **(no GPU)** under the number. It never shows a fake zero.
- **CPU xx%** (cyan) and **RAM xx%  used/total GB** (orange).
- **GPU MEM xx/xx GB  xx%** + orange bar — video memory used out of
  the card's total (RTX 3060: 12.0 GB). No NVIDIA card? It says
  **GPU MEM -- (no GPU)** and the bar stays empty. Never fake zeros.
- **WORKING: …** — what background work is running right now
  (for example "Blender render", "Copying file: …", "Asking local AI").
  When nothing is running it says **idle — nothing running in the
  background**. This is the same activity that makes the tray icon
  light up orange.

## 3. Move it, close it

- **Drag it:** hold the mouse anywhere on the window and drag.
- **Close it:** click the **X** at the top-right.
- It always stays on top of other windows, so you can watch it while
  you work in something else.

## 4. If it does not start

1. Make sure Python 3.10 or newer is installed:
   https://www.python.org/downloads/ — tick "Add python.exe to PATH"
   during install.
2. Run `Start-Billet-Overlay.ps1` from a PowerShell window once and
   read what it says — it names the exact problem.
3. If the gauge face says **"Gauge: drawn (no 3D part found)"**,
   the Tachometer render is not on this machine and no fallback was
   found. It still works — it is just a plain drawn gauge. Copy
   `Billet-Tachometer-skin1.png` (from the 3D Library's Renders
   folder) into the overlay's `textures` folder to get the real 3D
   face back.

## 5. Keyboard shortcuts

- There are none — it is a 300-pixel window. Drag to move, X to close.

## 6. What it does NOT do

- It never changes anything on your machine, never sends anything
  anywhere, never needs an account or the internet. It only reads
  local numbers (GPU, CPU, RAM) and the gateway's `activity.json`.
