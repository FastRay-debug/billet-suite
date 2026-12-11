# Billet Overlay — floating 3D tachometer (Windows)

A tiny window that floats on top of everything else. Drag it anywhere.
It shows, live: **GPU usage** on a tachometer, **GPU memory (VRAM)**,
**CPU** and **RAM**, and **what background work is running right now**
— the same activity the tray icon lights up for.

## The gauge is a real 3D part, not a painted gauge

The gauge face is the **Billet Tachometer part** from the 3D Library
(`C:\Rap Tyght\AI\3D Library\Dials\Billet-Tachometer.blend`), built
2026-12-10 in Blender in Look A Gunmetal Orange: gunmetal bezel, dark
face, orange glow ring, real 3D tick marks every 4%, 3D numbers 0-100,
redline past 85, "BILLET" brand, centre hub + gold bolt. The needle is
drawn live on top of it, sweeping -120°…+120° as GPU usage goes
0–100%. The face carries its own scale and redline, so the overlay
draws no extra arc over it.

Why a new part: the old Billet Dial is a blank disc (body + orange
ring + gold hub) with no ticks or numbers. Used as a gauge face it
looked like a flat grey circle — Fast called it ugly, and he was
right. Per his rule, if a part does not exist, make a new one:
`editor/scripts/3d-parts/Billet-Tachometer-Face.py` builds the part
and renders `Billet-Tachometer-skin1.png` (512x512, transparent) into
`Renders\Skins\gui\`, the Skin 1 hero folder, and straight into the
overlay's `textures\` folder on the tower. If the Tachometer render
is not on the machine, it falls back to the Billet Dial render, then
the Billet Knob render (shipped in `textures/knob-1.png`), and if
neither exists it draws a plain orange tachometer and says so on the
face — never a blank window, never a fake reading.

## Where the numbers come from (all local)

| Number | Source |
|---|---|
| GPU % | `nvidia-smi` (the NVIDIA card's own tool). No NVIDIA card → the gauge falls back to CPU % and says "(no GPU)" |
| CPU % | Windows `GetSystemTimes` |
| RAM % + GB | Windows `GlobalMemoryStatusEx` |
| Background activity | The gateway's `activity.json` (gateway v0.6.6+) — e.g. "Blender render", "Copying file: …", "Asking local AI". Idle when nothing runs |

Nothing leaves the machine. No cloud, no account, no key.

## Run it

```
pythonw billet_overlay.py        (no black console window)
Start-Billet-Overlay.ps1         (finds Python, starts it hidden)
BILLET_OVERLAY_MOCK=1 python billet_overlay.py   (demo numbers, for a screenshot)
```

Drag anywhere on the window to move it. Click **X** (top-right) to
close it. It never needs Blender, ComfyUI, or the internet at run
time — the gauge face is a PNG render of the real 3D Dial part.

## Look

Look A Gunmetal Orange, Billet Audio Works racing look: almost-black
`#1a1a1c`, orange `#ff7a1a`, orange glow, cyan `#22d3ee` for CPU.
Same design language as the Usage Overlay (web artifact
`usage-overlay` + Android app in `usage-overlay-android/`): a small
draggable tachometer, tap/click to close, orange glow, cyan accent —
reused here for the Windows machine instead of the phone.

## Files

- `billet_overlay.py` — the app (stdlib + tkinter only)
- `textures/knob-1.png`, `textures/skin1-panel.png` — shipped fallback
  faces (real 3D part renders from the Editor branding set)
- `Start-Billet-Overlay.ps1` — hidden launcher, general Python detection
- `test_overlay.py` — tests (no GPU, no window needed): `python3 test_overlay.py`
- `README.md`, `INSTRUCTIONS.md`

## Not done / not claimed

- **Not live-tested on Windows yet** — mock-tested in the VM only
  (tests + Xvfb preview). Live test on the tower still needed: real
  GPU via nvidia-smi, real activity.json, drag + close, topmost over
  other apps.
- The Dial hero render (`Billet-Dial-skin1.png`) lives in the tower's
  3D Library, not in this folder — the overlay finds it at run time on
  the tower. The installer must copy it into the overlay's `textures/`
  folder for machines without the library.
