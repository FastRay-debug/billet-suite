#!/usr/bin/env python3
"""
Billet MCP Gateway — Blender + ComfyUI + Studio, one server.

Port 8001, fixed Bearer token, Tailscale only. Stdlib only (Python 3.12),
no pip install needed. Talks MCP streamable-HTTP style JSON-RPC 2.0:
  initialize / tools/list / tools/call, with mcp-session-id.
Blender (127.0.0.1:9877, socket JSON, via billet_blender_addon.py) and
ComfyUI (127.0.0.1:8188, native HTTP API) stay localhost-only — the
gateway is the only thing on the tailnet, and the only auth front door
(ComfyUI has zero built-in auth).

Ollama (127.0.0.1:11434, native HTTP API, bridges/ollama/) is local
only too: no cloud, no API key. The ollama_* tools talk to the local
qwen3-coder:30b model silently — no terminal window, no typing on
Fast's screen. Qwen Code (the terminal app) is a different front end
to the same model, for Fast to type to; the gateway never drives it
by typing.

Ollama launch (v0.6.7): app_launch ollama now works — the ollama
launch spec was missing entirely (no process/exe names, so the PATH
check never ran and the custom Ollama install under Rap Tyght AI
Apps was never a candidate), so app_launch reported "ollama exe not
found" while ollama_status found the same exe via shutil.which.
app_launch runs `ollama serve` with OLLAMA_MODELS set to the first
existing models dir from config, so the served models are the ones
already downloaded — a bare `ollama serve` would default to the
Ollama models folder under the user profile and see none of them.

File copy + background activity (v0.6.6): billet_write_file copies a
file onto the tower silently through the gateway — no PowerShell
window, no typing on Fast's screen — but ONLY into allowlisted
Billet dirs, with a size cap and a SHA-256 check, and every copy
is logged. Every long tool call is also recorded in activity.json
next to the gateway, so the tray icon and the floating tachometer
can light up while background work is running (billet_activity).

Studio is a passthrough to the existing davinci-resolve-mcp on the
configured Billet MCP Suite bridge port (default 8000, see get_bridge_port).

Remote Control (Billet MCP Suite Remote Control, port 8002) is a
separate service - NOT Billet MCP Suite, NOT this gateway. The remote_*
tools below proxy to it on 127.0.0.1:8002 on the tower, so Muse can
click on the tower and see its screen (near-live stills, 1-5 fps,
not true video) through the gateway. They return honest ok:false
when Remote Control is not running - start it with
mcp/remote/Start-Billet-MCP-Remote.ps1, or the tray toggle.

Security:
  - Bearer token from env BILLET_MCP_TOKEN or the token file in config.
    No token value is ever in this repo, in chat, or in logs.
  - blender_exec_code is OFF unless BILLET_MCP_ALLOW_CODE_EXEC=1.
  - blender_run_script only runs files under the allowlist dirs.
  - Never silently abort: detection reports everything it checked.

Run:  python3 billet_mcp_server.py [--config billet_mcp_config.json]
        [--host 0.0.0.0] [--port 8001]
Test:   python3 test_billet_mcp.py
"""
import base64
import hashlib
import hmac
import importlib.util
import ipaddress
import threading
import json
import os
import re
import secrets
import shutil
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))
import billet_platform as BP  # noqa: E402  (Windows tower or Mac: paths, apps, data folder)
DEFAULT_CONFIG = HERE / "billet_mcp_config.json"
# Where the gateway writes (jobs, logs, activity). Next to itself on the tower;
# in ~/Library/Application Support/Billet Audio Works/MCP on a Mac (the app is read-only).
DATA = BP.data_dir(HERE)
VERSION = "0.8.0"

# Official download links — used whenever an app is NOT found, so the
# installer / gateway / tray can say where to get it instead of failing
# silently or claiming it works. Adobe apps are NEVER auto-downloaded:
# the link is to Creative Cloud, the user installs them there.
_APP_DOWNLOADS = {
    "studio": "https://www.blackmagicdesign.com/products/davinciresolve",
    "blender": "https://www.blender.org/download/",
    "comfyui": "https://www.comfy.org/",
    "luna": "https://www.uaudio.com/luna",
    "protools": "https://www.avid.com/pro-tools",
    "ableton": "https://www.ableton.com/en/live/",
    "flstudio": "https://www.image-line.com/fl-studio-download/",
    "premiere": "https://www.adobe.com/products/premierepro.html",
    "aftereffects": "https://www.adobe.com/products/aftereffects.html",
    "photoshop": "https://www.adobe.com/products/photoshop.html",
    "obs": "https://obsproject.com/download",
    "spotify": "https://www.spotify.com/download/",
    "ollama": "https://ollama.com/download",
    **BP.MAC_DOWNLOADS,
}

# One-time in-app steps, per app. These are the steps the installer
# CANNOT do from outside the app — every *_status must name its step
# plainly (setup_step / fix), never list the app as "supported" with
# the step hidden. Config setup_step wins when present.
_APP_SETUP_STEPS = {
    "studio": "Open Studio — the Billet MCP Suite bridge on port 8000 (configurable) must be running; see the Billet MCP Suite tray Test Connection.",
    "blender": "Open Blender once — the Billet MCP add-on v0.3.0 auto-starts its 127.0.0.1:9877 server on open. If it is not installed, run blender_fix_addon (tray: Fix Blender add-on).",
    "comfyui": "ComfyUI must listen on port 8188 (Billet MCP Suite uses 8000, the gateway 8001). If Comfy Desktop shows 'Port already in use', run the Billet-Fix-ComfyUI-Port-8188 script.",
    "luna": "Install the Billet LUNA Add On from the existing LUNA Builder SDK (installer LUNA component — the SDK is already on the tower, never re-download it), open LUNA 3.1.2+ with a session, open Add Ons > Windows > Billet LUNA Bridge, then start bridges/luna/Start-Billet-LUNA-Bridge.ps1 (Node 22+).",
    "protools": "ONE-TIME: free Avid developer signup + PTSL certificate at https://developer.avid.com/scripting — install the certificate on the tower, then open Pro Tools. Pro Tools launch also needs admin (elevation): if launch says elevation_required, use app_launch_admin (tray: Launch app as admin).",
    "ableton": "Install the Billet Remote Script (bridges/ableton/device_BilletMCPGateway.py) in Live's Remote Scripts, then in Live Preferences > Link / Tempo / MIDI select BilletMCPGateway as the Control Surface, then open Live.",
    "flstudio": "Install loopMIDI, create a port named 'FL MCP' and leave loopMIDI running; in FL Studio > Options > MIDI settings enable the 'FL MCP' port and set its Controller type to BilletMCPGateway; restart FL Studio.",
    "premiere": "Install the Billet Premiere CEP panel (installer Premiere component), set PlayerDebugMode for the unsigned panel, restart Premiere, then open Window > Extensions > Billet Premiere.",
    "aftereffects": "In After Effects: Edit > Preferences > Scripting & Expressions > Allow Scripts to Write Files and Access Network must be ON, or the bridge cannot read its job file or write its result.",
    "photoshop": "Load billet_photoshop_uxp.psjs with the UXP Developer Tool, and sign in to Creative Cloud (Generative Fill also needs Firefly credits).",
    "obs": "Open OBS Studio, then Tools > WebSocket Server Settings: enable the server, port 4455, set a password. The gateway reads the password from OBS's own config file — nothing else to set. If it cannot read it, set the password in the tray (Passwords / Connections) or set OBS_WS_PASSWORD on the tower.",
    "spotify": "One-time OAuth on the tower: create a Spotify developer app, then run bridges/spotify/spotify_auth.py and log in once. Playback needs Premium + an active device.",
    "ollama": "Open the Ollama desktop app on the tower — it must be running (127.0.0.1:11434) for any ollama_* tool. Models are already downloaded (qwen3-coder:30b, qwen2.5-coder:14b); check ollama_list_models before pulling anything.",
}

_MAC_SETUP_STEPS = {
    "studio": "Open DaVinci Resolve Studio and, in DaVinci Resolve > Settings > System > General, set 'External scripting using' to Local, then restart Resolve. The Billet app runs the Resolve bridge on port 8000 by itself (menu: DaVinci Resolve bridge: ON). The free DaVinci Resolve does not allow control from another app - that needs Resolve Studio.",
    "blender": "Open Blender once. If blender_status says the add-on is missing, run blender_fix_addon (it copies the add-on into every Blender version), then quit and reopen Blender: it starts its 127.0.0.1:9877 server by itself.",
    "comfyui": "Install Comfy Desktop (ComfyUI.app) and open it; it must listen on port 8188.",
    "ableton": "Copy bridges/ableton/device_BilletMCPGateway.py into a folder named BilletMCPGateway inside ~/Music/Ableton/User Library/Remote Scripts, then in Live > Settings > Link, Tempo & MIDI choose BilletMCPGateway as a Control Surface, and restart Live.",
    "flstudio": "Open Audio MIDI Setup > Window > Show MIDI Studio > IAC Driver: tick 'Device is online' and add a port named 'FL MCP'. In FL Studio > Options > MIDI settings enable 'FL MCP' with Controller type BilletMCPGateway, then restart FL Studio.",
    "obs": "Open OBS, then Tools > WebSocket Server Settings: enable the server on port 4455 and set a password.",
    "ollama": "Install Ollama (Ollama.app) and open it - it must be running (127.0.0.1:11434) for any ollama_* tool.",
    "aftereffects": "Open After Effects with a project. In After Effects > Settings > Scripting & Expressions turn on 'Allow Scripts to Write Files and Access Network'. The first time, macOS asks to let Billet MCP Gateway control After Effects: press OK (System Settings > Privacy & Security > Automation if you pressed Don't Allow).",
    "photoshop": "Open Photoshop. The first time, macOS asks to let Billet MCP Gateway control Photoshop: press OK (System Settings > Privacy & Security > Automation if you pressed Don't Allow). Generative Fill also needs the UXP bridge loaded in the UXP Developer Tool.",
    "premiere": "In the Billet menu choose 'Set Up Adobe Bridges', then quit and reopen Premiere Pro and open Window > Extensions > Billet Premiere (keep it open).",
    "logic": "Logic Pro: app_launch opens it; there is no Logic bridge yet (use Remote Control to work in it).",
    "garageband": "GarageBand: app_launch opens it; there is no GarageBand bridge (use Remote Control to work in it).",
    "finalcut": "Final Cut Pro: app_launch opens it; there is no Final Cut bridge (use Remote Control to work in it).",
}
if BP.IS_MAC:
    _APP_SETUP_STEPS.update(_MAC_SETUP_STEPS)


# Glob patterns (relative to a Program Files / app-data root) used by
# general detection, so a custom install on another drive or an older
# version is found instead of reported "not found".
_APP_EXE_PATTERNS = {
    "blender": ["Blender Foundation/Blender */blender.exe"],
    "ableton": ["Ableton/Live */Program/Ableton Live *.exe"],
    "flstudio": ["Image-Line/FL Studio */FL64.exe", "Image-Line/FL Studio */FL.exe"],
    "premiere": ["Adobe/Adobe Premiere Pro */Adobe Premiere Pro.exe"],
    "aftereffects": ["Adobe/Adobe After Effects */Support Files/AfterFX.exe"],
    "photoshop": ["Adobe/Adobe Photoshop */Photoshop.exe"],
    "protools": ["Avid/Pro Tools/ProTools.exe"],
    "obs": ["obs-studio/bin/64bit/obs64.exe"],
    "luna": ["Universal Audio/LUNA*/LUNA.exe", "Universal Audio/LUNA Studio/LUNA.exe"],
    "spotify": ["Spotify/Spotify.exe"],
}

_DRIVES = ("C:", "D:", "E:", "F:", "G:")


def _drive_variants(path):
    """Same relative path on every drive, so D:/E:/F:/G: installs are
    found, not just C:. Returns the original first."""
    import glob as _glob
    out = []
    m = re.match(r"^([A-Za-z]):(.*)$", path or "")
    if not m:
        return [path] if path else []
    rel = m.group(2)
    for drive in _DRIVES:
        cand = drive + rel
        if cand not in out:
            out.append(cand)
    return out


def _registry_search(keys):
    """Read Windows registry (HKLM/HKCU, both 32/64-bit views) for
    install paths. On Linux this honestly reports the keys it would
    have checked and finds nothing — never a fake hit."""
    checked, found = [], []
    if os.name != "nt":
        return [f"registry (Windows only, not read on {sys.platform}): {k}"
                for k in keys], found
    try:
        import winreg
    except Exception:
        return [f"registry unreadable: {k}" for k in keys], found
    views = (0, winreg.KEY_WOW64_64KEY, winreg.KEY_WOW64_32KEY)
    roots = {"HKLM": winreg.HKEY_LOCAL_MACHINE, "HKCU": winreg.HKEY_CURRENT_USER}
    for key in keys or []:
        checked.append(f"registry: {key}")
        root_name, _, sub = key.partition("\\")
        root = roots.get(root_name)
        if root is None:
            continue
        for view in views:
            try:
                with winreg.OpenKey(root, sub, 0, winreg.KEY_READ | view) as h:
                    for value_name in ("InstallPath", "InstallDir", "Path",
                                       "DisplayIcon", "UninstallString", ""):
                        try:
                            val, _ = winreg.QueryValueEx(h, value_name)
                        except Exception:
                            continue
                        if isinstance(val, str) and val:
                            val = val.strip('"')
                            if os.path.isfile(val):
                                found.append(val)
                            elif os.path.isdir(val):
                                found.append(val)
                    # Subkeys (e.g. Adobe version subkeys) — one level.
                    try:
                        i = 0
                        while True:
                            subname = winreg.EnumKey(h, i); i += 1
                            try:
                                with winreg.OpenKey(h, subname, 0, winreg.KEY_READ | view) as sh:
                                    for value_name in ("InstallPath", "InstallDir", ""):
                                        try:
                                            val, _ = winreg.QueryValueEx(sh, value_name)
                                        except Exception:
                                            continue
                                        if isinstance(val, str) and val.strip('"') and os.path.exists(val.strip('"')):
                                            found.append(val.strip('"'))
                            except Exception:
                                continue
                    except OSError:
                        pass
            except Exception:
                continue
    return checked, found


def _lnk_targets(exe_names):
    """Parse Start Menu shortcuts (.lnk) and return the .exe targets
    whose basename matches one of exe_names. .lnk files carry the
    target as a plain path string, so a byte-level scan is enough —
    no shell / COM needed, and it works the same in tests."""
    import glob as _glob
    exe_names = {n.lower() for n in (exe_names or [])}
    checked, found = [], []
    roots = []
    for var in ("%APPDATA%", "%PROGRAMDATA%"):
        base = expand_win(var)
        if base and "%" not in base:
            roots.append(os.path.join(base, "Microsoft", "Windows",
                                      "Start Menu", "Programs"))
    for root in roots:
        checked.append(f"start_menu: {root} (**/*.lnk)")
        if not os.path.isdir(root):
            continue
        for lnk in _glob.glob(os.path.join(root, "**", "*.lnk"), recursive=True):
            try:
                data = Path(lnk).read_bytes()
            except Exception:
                continue
            for m in re.finditer(rb"([A-Za-z]:\\[^\x00-\x1f\"<>|]*?\.exe)", data):
                try:
                    target = m.group(1).decode(errors="replace")
                except Exception:
                    continue
                if os.path.basename(target).lower() in exe_names and os.path.isfile(target):
                    if target not in found:
                        found.append(target)
    return checked, found


def _glob_drive_patterns(key):
    """Search the known folder patterns on every drive / Program Files
    root, so older versions (CC 2019, Live 10/11) and custom drives
    are found. Returns (checked, found)."""
    import glob as _glob
    checked, found = [], []
    roots = []
    for base in (expand_win("%PROGRAMFILES%"), expand_win("%PROGRAMFILES(X86)%"),
                 expand_win("%LOCALAPPDATA%"), expand_win("%USERPROFILE%")):
        if base and "%" not in base:
            roots.append(base)
    for drive in _DRIVES:
        roots.append(os.path.join(drive, "Program Files"))
        roots.append(os.path.join(drive, "Program Files (x86)"))
        roots.append(drive + "\\")
    seen_roots = []
    for r in roots:
        if r not in seen_roots:
            seen_roots.append(r)
    for pattern in _APP_EXE_PATTERNS.get(key, []):
        for root in seen_roots:
            pat = os.path.join(root, pattern)
            checked.append(f"drive_scan: {pat}")
            try:
                for hit in _glob.glob(pat):
                    if os.path.isfile(hit) and hit not in found:
                        found.append(hit)
            except Exception:
                continue
    return checked, found


def _general_find(cfg, key):
    """General detection for one app. Checks, in order: the manual
    custom path, config exe_candidates, the same candidates on every
    drive, folder glob patterns, registry, Start Menu shortcuts, and
    PATH. Returns (found, checked, extra) where extra carries
    registry_found / start_menu_found / running / exe_names."""
    sec = cfg.get(key, {}) if isinstance(cfg.get(key), dict) else {}
    checked, found = [], None

    def _take(cand):
        nonlocal found
        if not cand:
            return
        e = check_path(cand)
        checked.append(e)
        if found is None and e["exists"] and str(cand).lower().endswith((".exe", ".app")):
            found = e["expanded"]

    custom = cfg.get("custom_paths", {}).get(key + "_exe", "")
    if custom:
        _take(custom)
    if BP.IS_MAC:
        mac_found, mac_checked = BP.find_mac_app(key)
        checked.extend({"checked": c, "expanded": c, "exists": False} for c in mac_checked)
        if found is None and mac_found:
            checked[-1]["exists"] = True
            found = mac_found
    for cand in sec.get("exe_candidates", []) or []:
        _take(cand)
    # Same candidates on every drive (D:/E:/F:/G: installs).
    for cand in list(sec.get("exe_candidates", []) or []):
        for variant in _drive_variants(expand_win(cand)):
            if variant == expand_win(cand):
                continue
            e = {"checked": variant, "expanded": variant,
                 "exists": os.path.isfile(variant)}
            checked.append(e)
            if found is None and e["exists"]:
                found = variant
    # Folder glob patterns (older versions, custom drives).
    g_checked, g_found = _glob_drive_patterns(key)
    checked.extend({"checked": c, "expanded": c, "exists": True}
                   for c in g_checked)
    if found is None and g_found:
        found = g_found[0]
    # Registry.
    reg_checked, reg_found = _registry_search(sec.get("registry_keys", []) or [])
    checked.extend({"checked": c, "expanded": c, "exists": False}
                   for c in reg_checked)
    reg_exe = []
    exe_names = set()
    for n in (sec.get("launch", {}) or {}).get("process_names", []) or []:
        exe_names.add(n)
    for n in sec.get("launch", {}).get("exe_names", []) or []:
        exe_names.add(n)
    for p in reg_found:
        if os.path.isfile(p) and os.path.basename(p).lower() in {e.lower() for e in exe_names}:
            reg_exe.append(p)
        elif os.path.isdir(p):
            for n in exe_names:
                cand = os.path.join(p, n)
                if os.path.isfile(cand):
                    reg_exe.append(cand)
    if found is None and reg_exe:
        found = reg_exe[0]
    # Start Menu shortcuts.
    sm_checked, sm_found = _lnk_targets(exe_names)
    checked.extend({"checked": c, "expanded": c, "exists": False}
                   for c in sm_checked)
    if found is None and sm_found:
        found = sm_found[0]
    # PATH.
    path_found = None
    for n in sorted(exe_names):
        hit = shutil.which(n)
        checked.append({"checked": f"PATH: {n}", "expanded": hit or "",
                        "exists": bool(hit)})
        if hit and path_found is None:
            path_found = hit
    if found is None and path_found:
        found = path_found
    running = _process_running(list(exe_names)) if exe_names else None
    extra = {"registry_found": reg_exe, "start_menu_found": sm_found,
             "path_found": path_found, "running_process": running,
             "exe_names": sorted(exe_names)}
    return found, checked, extra


# ---------------------------------------------------------------- detection
# Windows %VAR% expansion that also works (as "not found") on Linux, so the
# same code can be tested here and run on the tower unchanged.
# PITFALL (v1.2.7 audit): the old defaults were Fast's tower paths
# (C:\Users\Dell) - on any other machine with LOCALAPPDATA / USERPROFILE
# unset, detection would have checked Dell's folder. Now the fallback is
# the CURRENT user's home folder, on any machine. (On a real Windows
# machine the env vars are always set, so this fallback is only hit in
# tests / broken environments - but it must never point at one user.)
_WIN_DEFAULTS = {
    "PROGRAMFILES": r"C:\Program Files",
    "PROGRAMFILES(X86)": r"C:\Program Files (x86)",
}


def expand_win(path):
    """Expand %VAR% using the real env, else known Windows defaults.
    On a Mac: the same config paths as real Mac paths (billet_platform)."""
    if BP.IS_MAC:
        return BP.expand_mac(path)
    def repl(m):
        name = m.group(1).upper()
        v = os.environ.get(name) or os.environ.get(name.lower())
        if v:
            return v
        if name == "LOCALAPPDATA":
            return str(Path.home() / "AppData" / "Local")
        if name == "USERPROFILE":
            return str(Path.home())
        return _WIN_DEFAULTS.get(name, "%" + name + "%")
    return re.sub(r"%([^%]+)%", repl, path)


def check_path(path):
    """Return a checked-entry dict: what was checked, does it exist here?"""
    expanded = expand_win(path)
    return {"checked": path, "expanded": expanded,
            "exists": os.path.exists(expanded)}


# ---------------------------------------------------------------------------
# Security helpers (v0.6.8)
# ---------------------------------------------------------------------------

# Who may connect. Tailscale (IPv4 CGNAT range + its IPv6 range) and this
# machine only. Add networks in billet_mcp_config.json gateway.allowed_networks
# if you really want another network to reach the gateway.
DEFAULT_ALLOWED_NETWORKS = ("127.0.0.0/8", "::1/128", "100.64.0.0/10",
                            "fd7a:115c:a1e0::/48")


def client_allowed(ip_text, cfg):
    """True when the caller's address is on an allowed network."""
    nets = (cfg.get("gateway", {}) or {}).get("allowed_networks") \
        or DEFAULT_ALLOWED_NETWORKS
    try:
        ip = ipaddress.ip_address(str(ip_text).split("%")[0])
        if getattr(ip, "ipv4_mapped", None):
            ip = ip.ipv4_mapped
    except Exception:
        return False
    for n in nets:
        try:
            if ip in ipaddress.ip_network(str(n), strict=False):
                return True
        except Exception:
            continue
    return False


def path_under(path, root):
    """True only when path is root itself or inside it. A plain
    startswith() also accepted sibling folders ('3D Library-x' passed
    for '3D Library'); this compares whole path parts, and resolves
    links so a shortcut inside the root cannot point outside it."""
    try:
        p = os.path.normcase(os.path.realpath(expand_win(str(path))))
        r = os.path.normcase(os.path.realpath(expand_win(str(root))))
        return bool(p) and bool(r) and os.path.commonpath([p, r]) == r
    except Exception:
        return False


def _gate_on(cfg, key):
    """A default-OFF switch, same pattern as allow_code_exec: on only
    when Fast sets the config flag or the matching env var on the tower."""
    g = cfg.get("gateway", {}) or {}
    env = g.get(key + "_env", "BILLET_MCP_" + key.upper())
    return os.environ.get(env, "") == "1" or g.get(key) is True


# File types that run, or that change what runs. Writing one of these
# is the same power as running code, so it needs the same switch.
_CODE_SUFFIXES = (
    ".py", ".pyw", ".pyc", ".pyd", ".pyscript", ".ps1", ".psm1", ".psd1",
    ".bat", ".cmd", ".com", ".exe", ".dll", ".msi", ".scr", ".vbs", ".vbe",
    ".js", ".jse", ".mjs", ".cjs", ".jsx", ".jsxbin", ".psjs", ".wsf",
    ".wsh", ".hta", ".lnk", ".url", ".reg", ".inf", ".sys", ".cpl", ".jar",
    ".sh", ".command", ".app", ".scpt", ".nsi", ".lua", ".fuse", ".setting",
    ".comp", ".sql", ".php", ".pl", ".rb", ".node", ".so", ".dylib")
_PROTECTED_NAMES = (".billet-mcp-token", ".mcp-token", "billet_mcp_config.json",
                    "billet_mcp_local.json", "tools.json", "approver.json")

# Per-machine settings. The owner of a machine decides how much control
# a connected agent gets, in a small file that lives on that machine
# only: it is not in the repo, the installer never overwrites it, and
# billet_write_file can never write it. Only these keys are read.
LOCAL_OVERRIDE_DEFAULT = r"%LOCALAPPDATA%\Billet Audio Works\MCP\billet_mcp_local.json"
_LOCAL_BOOL_KEYS = ("allow_code_write", "allow_launch_switches", "allow_code_exec", "allow_remote_anywhere")


def apply_local_overrides(cfg, path=None):
    """Merge this machine's own settings over the shipped config.
    Returns a list of plain lines saying what was applied."""
    g = cfg.setdefault("gateway", {})
    path = expand_win(path or g.get("local_override_file") or LOCAL_OVERRIDE_DEFAULT)
    try:
        raw = Path(path).read_text(encoding="utf-8-sig")
    except OSError:
        return []
    try:
        local = json.loads(raw)
        if not isinstance(local, dict):
            raise ValueError("not a JSON object")
    except Exception as exc:
        return [f"IGNORED {path}: not valid JSON ({exc}). Shipped defaults are in use."]
    notes = []
    for k in _LOCAL_BOOL_KEYS:
        if k in local:
            if isinstance(local[k], bool):
                g[k] = local[k]
                notes.append(f"{k} = {'ON' if local[k] else 'OFF'}")
            else:
                notes.append(f"IGNORED {k}: must be true or false")
    nets = local.get("allowed_networks")
    if nets is not None:
        good = []
        for n in nets if isinstance(nets, list) else []:
            try:
                ipaddress.ip_network(str(n), strict=False)
                good.append(str(n))
            except Exception:
                notes.append(f"IGNORED network {n!r}: not a valid network")
        if good:
            g["allowed_networks"] = good
            notes.append("allowed_networks = " + ", ".join(good))
    return [f"local settings from {path}:"] + notes if notes else []


def control_summary(cfg):
    """One plain line for the startup banner and status tools."""
    on = [name for key, name in (("allow_code_write", "script writing"),
                                 ("allow_launch_switches", "launch switches"),
                                 ("allow_code_exec", "Blender code exec"))
          if _gate_on(cfg, key)]
    if (cfg.get("gateway", {}) or {}).get("allow_remote_anywhere") is True:
        on.append("whole-screen Remote Control")
    if len(on) >= 2 and _gate_on(cfg, "allow_code_write"):
        return "FULL CONTROL for the token holder (" + ", ".join(on) + " ON)"
    if on:
        return "limited control (" + ", ".join(on) + " ON)"
    return "locked (script writing, launch switches and code exec OFF)"


def check_launch_args(cfg, extra_args):
    """Validate caller-supplied launch arguments. Returns (args, error).

    A launch argument that starts with '-' (or '/' on Windows) is a
    switch, and switches are how an app is told to run a script
    (blender --python-expr ...). Only plain values such as a file to
    open are allowed unless Fast turns on allow_launch_switches."""
    if extra_args is None:
        return [], None
    if isinstance(extra_args, str) or not isinstance(extra_args, (list, tuple)):
        return None, "launch args must be a list of text values"
    out = []
    for a in extra_args:
        if not isinstance(a, str) or not a or len(a) > 1024 \
                or any(ord(c) < 32 for c in a) or '"' in a or "`" in a:
            return None, ("launch args must be plain text values, no quotes, "
                          "backticks or control characters")
        is_switch = a.startswith("-") or (os.name == "nt" and a.startswith("/")
                                          and not os.path.exists(a))
        if is_switch and not _gate_on(cfg, "allow_launch_switches"):
            return None, (f"launch switch {a!r} refused. Only a file to open "
                          "may be passed. Switches are OFF by default because "
                          "they can make an app run a script; Fast can set "
                          "BILLET_MCP_ALLOW_LAUNCH_SWITCHES=1 on the tower "
                          "for a task he authorised.")
        out.append(a)
    return out, None


def _ps_quote(text):
    """One PowerShell single-quoted literal. Nothing inside it is
    expanded or run; a single quote is doubled."""
    return "'" + str(text).replace("'", "''") + "'"


def detect_blender(cfg):
    b = cfg.get("blender", {})
    custom = cfg.get("custom_paths", {}).get("blender_exe", "")
    checked, found = [], None
    if custom:
        e = check_path(custom); checked.append(e)
        if e["exists"]:
            found = e["expanded"]
    for cand in b.get("exe_candidates", []):
        e = check_path(cand); checked.append(e)
        if found is None and e["exists"]:
            found = e["expanded"]
    # General detection too (issue 1): same candidates on every drive,
    # folder globs for older versions, registry, Start Menu, PATH —
    # a Blender on D: or an older 4.x is found, not "not found".
    _g_found, _g_checked, _g_extra = _general_find(cfg, "blender")
    checked.extend(_g_checked)
    if found is None and _g_found:
        found = _g_found
    _blender_general = {"registry_found": _g_extra.get("registry_found", []),
                        "start_menu_found": _g_extra.get("start_menu_found", []),
                        "path_found": _g_extra.get("path_found"),
                        "download_url": _APP_DOWNLOADS.get("blender", ""),
                        "setup_step": _APP_SETUP_STEPS.get("blender", "")}
    # Running process? (Windows: tasklist; Linux: pgrep — best effort only)
    running = False
    try:
        import subprocess
        out = subprocess.run(["pgrep", "-f", "blender"],
                             capture_output=True, text=True, timeout=5)
        running = bool(out.stdout.strip())
    except Exception:
        running = False
    live = blender_ping(b.get("socket_host", "127.0.0.1"),
                        b.get("socket_port", 9877))
    # ADDON INSTALLED? (v0.6.1, Fast: future-proof Blender) The add-on
    # lives in the user's Blender addons folder per version, NOT in the
    # installer folder - check %APPDATA%\Blender Foundation\Blender\
    # <ver>\scripts\addons\billet_blender_addon.py for every version
    # 4.0-5.3, plus the startup safety net. A fresh user should never
    # have to guess whether the add-on is installed: this says so.
    addon_checked, addon_installed, startup_installed = [], False, False
    appdata = expand_win("%APPDATA%")
    blender_root = (os.path.join(appdata, "Blender") if BP.IS_MAC
                    else os.path.join(appdata, "Blender Foundation", "Blender"))
    for ver in ("4.0", "4.1", "4.2", "4.3", "4.4", "4.5", "5.0", "5.1", "5.2", "5.3"):
        ad = os.path.join(blender_root, ver, "scripts", "addons",
                          "billet_blender_addon.py")
        addon_checked.append(ad)
        if os.path.isfile(ad):
            addon_installed = True
        sd = os.path.join(blender_root, ver, "scripts", "startup",
                          "billet_mcp_startup.py")
        if os.path.isfile(sd):
            startup_installed = True
    if not live and not addon_installed:
        fix = ("Blender add-on is NOT installed in any Blender version. "
               "One-click fix: run blender_fix_addon" + ("" if BP.IS_MAC else " (tray: Fix Blender "
               "add-on)") + " - it installs + enables it for every Blender "
               "found, no manual steps. Blender itself is not installed "
               "either" if not found else
               "Blender is installed - the add-on just is not in it yet. "
               "Run blender_fix_addon (tray: Fix Blender add-on).")
    elif not live and addon_installed:
        fix = ("Add-on is installed but its 9877 server is not answering. "
               "Open Blender once - the server auto-starts on open since "
               "add-on v0.3.0. If it still does not answer, run "
               "blender_fix_addon (tray: Fix Blender add-on).")
    else:
        fix = ""
    return {"found": found, "checked": checked,
            "registry_keys_checked": b.get("registry_keys", []),
            "min_version": b.get("min_version", "4.0"),
            "running_process_seen": running, "live_addon": live,
            "addon_installed": addon_installed,
            "addon_startup_installed": startup_installed,
            "addon_files_checked": addon_checked,
            "download_url": _blender_general["download_url"],
            "setup_step": _blender_general["setup_step"],
            "registry_found": _blender_general["registry_found"],
            "start_menu_found": _blender_general["start_menu_found"],
            "path_found": _blender_general["path_found"],
            "install_warning": ("" if found else
                ("Blender is NOT installed (checked /Applications, ~/Applications, PATH). "
                 if BP.IS_MAC else
                 "Blender is NOT installed (checked config paths, every "
                 "drive C:-G:, registry, Start Menu, PATH). ") +
                "This is a warning, not a failed install — download it from "
                "https://www.blender.org/download/ and install it."),
            "fix": fix}


def blender_ping(host, port, timeout=2):
    try:
        with socket.create_connection((host, port), timeout=timeout) as s:
            s.sendall((json.dumps({"action": "ping"}) + "\n").encode())
            s.settimeout(timeout)
            return json.loads(s.recv(4096).decode() or "{}").get("ok") is True
    except Exception:
        return False


def detect_comfyui(cfg):
    c = cfg.get("comfyui", {})
    custom = cfg.get("custom_paths", {}).get("comfyui_dir", "")
    checked, found = [], None
    for cand in ([custom] if custom else []) + c.get("install_candidates", []):
        if not cand:
            continue
        e = check_path(cand); checked.append(e)
        if found is None and e["exists"]:
            found = e["expanded"]
    if BP.IS_MAC and found is None:
        found, mac_checked = BP.find_mac_app("comfyui")
        checked.extend({"checked": m, "expanded": m, "exists": False} for m in mac_checked)
    port = cfg.get("custom_paths", {}).get("comfyui_port") or c.get("port", 8188)
    host = c.get("host", "127.0.0.1")
    # General detection too (issue 1): same install dirs on every drive.
    for cand in list(c.get("install_candidates", [])):
        for variant in _drive_variants(expand_win(cand)):
            if variant == expand_win(cand):
                continue
            e = {"checked": variant, "expanded": variant,
                 "exists": os.path.isdir(variant)}
            checked.append(e)
            if found is None and e["exists"]:
                found = variant
    up, stats = False, {}
    try:
        with urllib.request.urlopen(
                f"http://{host}:{port}/system_stats", timeout=3) as r:
            stats = json.loads(r.read().decode()); up = True
    except Exception:
        up = False
    setup_step = c.get("setup_step") or _APP_SETUP_STEPS.get("comfyui", "")
    if not found:
        fix = ("ComfyUI is NOT installed (checked install candidates, "
               "every drive C:-G:). This is a warning, not a failed "
               "install — download it from https://www.comfy.org/ . "
               + setup_step)
    elif not up:
        fix = ("ComfyUI is installed but not answering on port "
               f"{port}. " + setup_step)
    else:
        fix = ""
    return {"found": found, "checked": checked, "host": host, "port": port,
            "up": up, "system_stats": stats, "setup_step": setup_step,
            "download_url": _APP_DOWNLOADS.get("comfyui", ""), "fix": fix,
            "install_warning": ("" if found else fix)}


# --- All-apps generic detection --------------------------------------
# Each app section in billet_mcp_config.json has exe_candidates (checked
# in order) and, where it has one, a localhost port to ping. This is
# honest detection, not control: *_status tools report what was checked,
# what was found, and whether the app's bridge is reachable. The real
# bridges (CEP panel, PTSL, obs-websocket, etc.) are per-app installs —
# see ALL_APPS.md. No app is claimed "working" until its bridge answers.
_APP_PORTS = {
    "protools": 31416, "obs": 4455, "luna": 8790,
    "photoshop": 38452, "ableton": 9878,
}


def _port_up(port, timeout=2):
    try:
        with socket.create_connection(("127.0.0.1", port), timeout=timeout):
            return True
    except Exception:
        return False


def detect_app(cfg, key):
    """Generic detection for one app section in the config — general,
    not one hard-coded path: custom path, config candidates, every
    drive, folder glob patterns (older versions), registry (both
    views), Start Menu shortcuts, PATH, running process. Reports what
    was checked, what was found, the one-time setup step, and the
    official download link when it is not installed. Never claims
    an app works when only its exe was found: bridge_up says whether
    its bridge actually answers."""
    sec = cfg.get(key, {}) if isinstance(cfg.get(key), dict) else {}
    found, checked, extra = _general_find(cfg, key)
    port = sec.get("websocket_port") or sec.get("bridge_port") \
        or sec.get("ptsl_port") or _APP_PORTS.get(key)
    if key in ("aftereffects", "photoshop"):
        note = ("Bridge BUILT (COM runner + .jsx/.psjs, installer component) — "
                "needs a live Windows test with the app open. "
                "See bridges/README_ADOBE_FFMPEG.md for the per-app test.")
    else:
        note = ("Bridge not installed yet — this status only reports "
                "detection. See ALL_APPS.md for the per-app install.")
    setup_step = sec.get("setup_step") or _APP_SETUP_STEPS.get(key, "")
    download_url = sec.get("download_url") or _APP_DOWNLOADS.get(key, "")
    bridge_up = _port_up(port) if port else None
    if not found:
        where = ("/Applications, ~/Applications, config paths, PATH" if BP.IS_MAC else
                 "config paths, every drive C:-G:, registry, Start Menu shortcuts, PATH")
        fix = (f"{key} is NOT installed (checked: {where}). "
               f"This is a warning, not a failed install — Billet MCP "
               f"Pro keeps working without it. Download it from "
               f"{download_url} and install it, then re-run "
               f"{key}_status. " + setup_step)
        install_warning = fix
    elif bridge_up is False:
        fix = (f"{key} is installed ({found}) but its bridge on port "
               f"{port} is not answering. One-time step: {setup_step}")
        install_warning = ""
    elif bridge_up is True:
        fix = ""
        install_warning = ""
    else:
        fix = (f"{key} is installed ({found}) — it has no localhost "
               f"bridge port to check. One-time step: {setup_step}")
        install_warning = ""
    out = {"app": key, "found": found, "checked": checked,
           "registry_keys_checked": sec.get("registry_keys", []),
           "registry_found": extra.get("registry_found", []),
           "start_menu_found": extra.get("start_menu_found", []),
           "path_found": extra.get("path_found"),
           "running_process": extra.get("running_process"),
           "api": sec.get("api", ""),
           "bridge": sec.get("bridge", ""),
           "blocker": sec.get("blocker", ""),
           "port": port, "bridge_up": bridge_up,
           "note": note, "setup_step": setup_step,
           "download_url": download_url, "fix": fix,
           "install_warning": install_warning}
    if key == "protools":
        # PTSL certificate: free Avid developer signup. The exact
        # cert file name varies, so search the Avid folders for
        # certificate-like files and say plainly what was checked —
        # never claim the cert is installed when it was not seen.
        import glob as _glob
        cert_checked, cert_found = [], None
        for base in (expand_win("%APPDATA%"), expand_win("%LOCALAPPDATA%")):
            if not base or "%" in base:
                continue
            for pat in (os.path.join(base, "Avid", "**", "*ptsl*"),
                        os.path.join(base, "Avid", "**", "*certificat*"),
                        os.path.join(base, "Avid", "**", "*.crt"),
                        os.path.join(base, "Avid", "**", "*.pem")):
                cert_checked.append(pat)
                try:
                    for hit in _glob.glob(pat, recursive=True):
                        if os.path.isfile(hit):
                            cert_found = hit
                            break
                except Exception:
                    continue
                if cert_found:
                    break
            if cert_found:
                break
        out["ptsl_certificate"] = {
            "found": cert_found, "checked": cert_checked,
            "setup_step": ("Free Avid developer signup + PTSL certificate: "
                           "https://developer.avid.com/scripting — sign up "
                           "once, install the certificate on the tower. "
                           "Without it the gateway cannot talk to Pro Tools.") }
        if not cert_found:
            out["fix"] = (out["fix"] + " PTSL certificate NOT verified — "
                          "see ptsl_certificate.setup_step.")
    return out


def detect_library(cfg):
    lib = cfg.get("library", {})
    custom = cfg.get("custom_paths", {}).get("library_root", "")
    root = custom or os.environ.get(lib.get("root_env", "")) or lib.get("root", "")
    e = check_path(root) if root else {"checked": "", "expanded": "", "exists": False}
    cats = {}
    for cat in lib.get("categories", []):
        p = os.path.join(e["expanded"], cat) if e["expanded"] else cat
        cats[cat] = os.path.exists(p)
    return {"root": e, "categories_exist": cats}


def list_models(cfg):
    """List real model files under every ComfyUI models dir found.

    This is the tool that confirms Fast's exact checkpoint filenames —
    no guessing. On this Linux box the Windows paths do not exist, so it
    honestly returns empty + the checked list. Confirmed model names
    (2026-12-09, from Fast's screenshots) are always returned in
    "confirmed_models" so a workflow can use them even when ComfyUI is
    down: qwen_image_2512_fp8_e4m3fn.safetensors (Qwen, diffusion_models),
    z_image_turbo_int8_convrot.safetensors (ZImageTurbo, diffusion_models),
    hunyuan_3d_v2.1.safetensors (Hunyuan3D v2.1, checkpoints).
    flux-2-klein-4b.safetensors.part is an incomplete download — never use it.
    """
    c = cfg.get("comfyui", {})
    out, checked = {}, []
    bases = []
    for cand in c.get("user_data_candidates", []) + c.get("install_candidates", []):
        e = check_path(cand)
        if e["exists"]:
            bases.append(e["expanded"])
    for base in bases:
        for sub in c.get("models_subdirs", []):
            d = os.path.join(base, sub)
            checked.append({"checked": d, "exists": os.path.isdir(d)})
            if os.path.isdir(d):
                try:
                    files = sorted(f for f in os.listdir(d)
                                   if os.path.isfile(os.path.join(d, f)))
                except Exception:
                    files = []
                out[sub] = [f for f in files if not f.endswith(".part")]
    return {"models": out, "checked": checked,
            "confirmed_models": c.get("models", {}),
            "note": "Empty here means the dir was not found on this machine, "
                    "not that the model does not exist on the tower. "
                    "'.part' files are incomplete downloads and are excluded. "
                    "Confirmed models (2026-12-09, Fast's screenshots) are in "
                    "confirmed_models — use those names, never guess."}



# ---------------------------------------------------------------- full-control helpers
# Every helper returns {"ok": False, "error": ...} honestly when its bridge
# is not installed / not running — never a fake success.

def _scope(args):
    return {"track_type": args.get("track_type", "video"),
            "track_index": args.get("track_index", 1),
            "item_index": args.get("item_index", 0)}

def _rcall(cfg, tool, action, params=None):
    return resolve_passthrough(cfg, tool,
                               {"action": action, "params": params or {}})

def _fusion_dispatch(cfg, name, args):
    sc = _scope(args)
    if name == "fusion_add_comp":
        return _rcall(cfg, "timeline_item_fusion", "add_comp", sc)
    if name == "fusion_list_comps":
        c = _rcall(cfg, "timeline_item_fusion", "get_comp_count", sc)
        n = _rcall(cfg, "timeline_item_fusion", "get_comp_names", sc)
        return {"ok": True, "count": c, "names": n}
    if name == "fusion_add_transform":
        tool = args.get("tool_name", "BilletZoom")
        r1 = _rcall(cfg, "fusion_comp", "add_tool",
                    {"timeline_item": sc, "tool_type": "Transform",
                     "name": tool, "x": args.get("x", 550), "y": args.get("y", 100)})
        r2 = _rcall(cfg, "fusion_comp", "connect",
                    {"timeline_item": sc, "source_tool": "MediaIn1",
                     "target_tool": tool, "input_name": "Input", "output_name": "Output"})
        r3 = _rcall(cfg, "fusion_comp", "connect",
                    {"timeline_item": sc, "source_tool": tool,
                     "target_tool": "MediaOut1", "input_name": "Input", "output_name": "Output"})
        return {"ok": True, "tool": tool, "add_tool": r1, "connect_in": r2, "connect_out": r3,
                "note": "MediaIn1/MediaOut1 are the names measured live 2026-12-09; run fusion_probe_comp first if a comp names them differently."}
    if name == "fusion_set_node":
        p = {"timeline_item": sc, "tool_name": args.get("tool_name"),
             "input_name": args.get("input_name"), "value": args.get("value")}
        if args.get("inputs"):
            return _rcall(cfg, "fusion_comp", "safe_set_inputs",
                          {"timeline_item": sc, "tool_name": args.get("tool_name"), "inputs": args["inputs"]})
        return _rcall(cfg, "fusion_comp", "set_input", p)
    if name in ("fusion_add_keyframe", "fusion_get_keyframes", "fusion_delete_keyframe"):
        act = {"fusion_add_keyframe": "add_keyframe", "fusion_get_keyframes": "get_keyframes",
               "fusion_delete_keyframe": "delete_keyframe"}[name]
        p = {"timeline_item": sc, "tool_name": args.get("tool_name"),
             "input_name": args.get("input_name")}
        if "time" in args: p["time"] = args["time"]
        if "value" in args: p["value"] = args["value"]
        if args.get("comp_index") is not None: p["comp_index"] = args["comp_index"]
        return _rcall(cfg, "fusion_comp", act, p)
    if name == "fusion_probe_comp":
        out = {}
        for act in ("probe_fusion_comp", "get_comp_info", "get_tool_list", "get_frame_range"):
            out[act] = _rcall(cfg, "fusion_comp", act, {"timeline_item": sc})
        return {"ok": True, **out}
    if name == "fusion_render_frame":
        p = {"timeline_item": sc}
        if args.get("frame") is not None: p["frame"] = args["frame"]
        if args.get("output"): p["output"] = args["output"]
        r = _rcall(cfg, "fusion_comp", "render", p)
        return {"ok": True, "result": r,
                "note": "Fusion render action is listed, not live-proven on 21.2.1.7 — check the rendered frame against the no-comp baseline before claiming the effect works."}
    if name == "fusion_animated_zoom":
        preset = args.get("preset", "punch")
        tool = args.get("tool_name", "BilletZoom")
        presets = {
            "punch": [("Size", [(0, 1.0), (4, 1.18), (8, 1.0)]), ("Center", [(0, [0.5, 0.5]), (8, [0.5, 0.5])])],
            "slow_push_in": [("Size", [(0, 1.0), (24, 1.15)]), ("Center", [(0, [0.5, 0.5]), (24, [0.5, 0.5])])],
            "zoom_out": [("Size", [(0, 1.15), (24, 1.0)]), ("Center", [(0, [0.5, 0.5]), (24, [0.5, 0.5])])],
            "pan": [("Size", [(0, 1.0), (24, 1.0)]),
                    ("Center", [(0, args.get("pan_from") or [0.35, 0.5]), (24, args.get("pan_to") or [0.65, 0.5])])],
        }
        if preset not in presets:
            return {"ok": False, "error": f"unknown preset {preset!r}; use punch | slow_push_in | zoom_out | pan"}
        steps = []
        cnt = _rcall(cfg, "timeline_item_fusion", "get_comp_count", sc)
        steps.append({"get_comp_count": cnt})
        steps.append({"add_transform": _fusion_dispatch(cfg, "fusion_add_transform", {**args, "tool_name": tool})})
        peak = args.get("peak")
        for inp, kfs in presets[preset]:
            for t, v in kfs:
                if inp == "Size" and peak is not None and preset == "punch" and t == 4:
                    v = peak
                steps.append({f"keyframe {inp}@{t}": _rcall(cfg, "fusion_comp", "add_keyframe",
                    {"timeline_item": sc, "tool_name": tool, "input_name": inp, "time": t, "value": v})})
        steps.append({"readback": _rcall(cfg, "fusion_comp", "get_keyframes",
            {"timeline_item": sc, "tool_name": tool, "input_name": "Size"})})
        return {"ok": True, "preset": preset, "tool": tool, "steps": steps}
    if name == "fusion_apply_setting":
        return _rcall(cfg, "timeline_item_fusion", "import_comp",
                      {**sc, "setting_file": args.get("setting_file"),
                       "path": args.get("setting_file")})
    if name == "fusion_export_setting":
        return _rcall(cfg, "timeline_item_fusion", "export_comp",
                      {**sc, "output": args.get("output"), "path": args.get("output")})
    if name == "studio_speed":
        if args.get("mode") == "get" or args.get("speed") is None:
            return _rcall(cfg, "timeline_item", "get_speed", sc)
        p = {**sc, "speed": args["speed"]}
        if args.get("pitch_correction") is not None: p["pitch_correction"] = args["pitch_correction"]
        r = _rcall(cfg, "timeline_item", "set_speed", p)
        return {"ok": True, "set": r, "readback": _rcall(cfg, "timeline_item", "get_speed", sc)}
    if name == "studio_transition":
        if args.get("mode") == "list":
            return _rcall(cfg, "timeline", "get_items",
                          {"track_type": "video", "index": args.get("track_index", 1)})
        p = {**sc, "transition": args.get("transition", "Cross Dissolve"),
             "duration": args.get("duration", 12)}
        if args.get("position"): p["position"] = args["position"]
        return {"ok": True, "result": _rcall(cfg, "timeline_item", "add_transition", p),
                "warning": "Adding a transition inserts it as a timeline item and shifts later clip indices — re-list items (timeline get_items) before addressing any clip by index afterwards. No verified remove-transition action exists."}
    if name == "studio_fades":
        if args.get("mode") == "get":
            return _rcall(cfg, "timeline_item", "get_fades", sc)
        p = {**sc, "options": {"FadeIn": args.get("fade_in", 0), "FadeOut": args.get("fade_out", 0)}}
        r = _rcall(cfg, "timeline_item", "set_fades", p)
        return {"ok": True, "set": r, "readback": _rcall(cfg, "timeline_item", "get_fades", sc)}
    if name == "studio_cdl":
        if args.get("mode") == "get":
            return _rcall(cfg, "timeline_item_color", "probe_grade_item", sc)
        cdl = {"NodeIndex": args.get("node_index", 1),
               "Slope": args.get("slope", [1.0, 1.0, 1.0]),
               "Offset": args.get("offset", [0.0, 0.0, 0.0]),
               "Power": args.get("power", [1.0, 1.0, 1.0]),
               "Saturation": args.get("saturation", 1.0)}
        r = _rcall(cfg, "timeline_item_color", "safe_set_cdl", {**sc, "cdl": cdl})
        return {"ok": True, "set": r, "readback": _rcall(cfg, "timeline_item_color", "probe_grade_item", sc),
                "note": "There is no get_cdl action in MCP 5.14.34 — probe_grade_item / node graph is the readback path."}
    if name == "studio_transform":
        if args.get("mode") == "get":
            return _rcall(cfg, "timeline_item", "get_transform", sc)
        p = {k: args[k] for k in ("ZoomX", "ZoomY", "Pan", "Tilt", "RotationAngle", "AnchorPointX",
                                  "AnchorPointY", "Pitch", "Yaw", "FlipX", "FlipY", "ZoomGang") if k in args}
        # also accept snake_case aliases
        for src, dst in (("zoom_x","ZoomX"),("zoom_y","ZoomY"),("pan","Pan"),("tilt","Tilt"),
                         ("rotation_angle","RotationAngle"),("anchor_point_x","AnchorPointX"),
                         ("anchor_point_y","AnchorPointY"),("pitch","Pitch"),("yaw","Yaw"),
                         ("flip_x","FlipX"),("flip_y","FlipY"),("zoom_gang","ZoomGang")):
            if src in args: p[dst] = args[src]
        r = _rcall(cfg, "timeline_item", "set_transform", {**sc, **p})
        return {"ok": True, "set": r, "readback": _rcall(cfg, "timeline_item", "get_transform", sc)}
    if name == "studio_keyframe_check":
        prop = args.get("property", "ZoomX")
        return {"ok": True, "inspector_keyframes": "UNAVAILABLE",
                "evidence": "timeline_item get_keyframes returns KEYFRAME_API_UNAVAILABLE on Studio 21.2.1.7 — GetKeyframeCount is not in the scripting API.",
                "version_support": _rcall(cfg, "resolve_control", "check_version_support",
                                          {"symbol": "TimelineItem.GetKeyframeCount"}),
                "get_keyframes": _rcall(cfg, "timeline_item", "get_keyframes", {**sc, "property": prop}),
                "static_override_probe": _rcall(cfg, "timeline_item", "probe_keyframe_override", {**sc, "property": prop}),
                "use_instead": "fusion_animated_zoom — keyframe a Fusion Transform node's Size/Center; that path is verified live."}
    if name == "studio_render_job":
        return {"ok": False, "error": "studio_render_job is UNVERIFIED: no render action was ever probed on the tower (no render was started in any 2026-12-09 check). Run resolve_control describe_api / search_api for the 'render' tool on the tower first — the gateway will not guess an action name."}
    if name == "studio_verify_output":
        out = args.get("output", "")
        exp = expand_win(out)
        return {"ok": os.path.isfile(exp), "output": exp,
                "exists": os.path.isfile(exp),
                "size_bytes": os.path.getsize(exp) if os.path.isfile(exp) else 0,
                "note": "Filesystem check only — no render was started, so this verifies a file Fast / a render job already produced."}
    if name == "studio_snapshot":
        return {"ok": False, "error": "studio_snapshot is UNVERIFIED: no timeline_versioning action was ever probed. Use project_manager snapshot (resolve_passthrough tool='project_manager', action='snapshot') for a read-only readout, or probe the versioning actions on the tower first."}
    if name == "studio_lint":
        out = {"version": _rcall(cfg, "resolve_control", "get_version", {}),
               "version_support": _rcall(cfg, "resolve_control", "check_version_support", {}),
               "project_settings": _rcall(cfg, "project_settings", "get_setting", {}),
               "timeline_items": _rcall(cfg, "timeline", "get_items", {"track_type": "video", "index": 1}),
               "colour_pipeline_note": "If input is Rec.709 and timeline is S-Log3 with no S-Log3 tag on the files, do NOT apply a blind log-to-Rec.709 CST."}
        return {"ok": True, **out}
    return {"ok": False, "error": f"unknown fusion/studio tool: {name}"}

# ---------------------------------------------------------------- Adobe (After Effects / Photoshop) — real COM dispatch
# v0.4.2 (2026-12-09): the gateway REALLY runs the Adobe bridges on
# Windows now. Before this, aftereffects_*/photoshop_* tools only reached
# _bridge_job, which wrote a job file and returned ok:false — the .jsx /
# .psjs bridges existed but nothing ever executed them, and the
# project_info / create_comp / render / preview_frame / document_info /
# export / batch_export tools fell through to a generic "not installed"
# error without even writing a job. Now the path is:
#   gateway writes <app>_job.json to the %LOCALAPPDATA% jobs dir (the exact
#   path the .jsx bridges read by default) -> runs run_ae_bridge.ps1 /
#   run_photoshop_bridge.ps1 -> that script reaches the OPEN app through
#   COM (AfterFX.Application / Photoshop.Application) and runs the bridge
#   -> reads <app>_result.json back and returns the bridge's own answer.
#   photoshop_generative_fill goes through the UXP job files instead
#   (photoshop_uxp_job.json): the loaded .psjs picks it up; if no result
#   appears the runner says the UXP bridge is not loaded.
# On non-Windows the same call writes the job file and returns ok:false
# with the install step — honest, never faked — so the Linux test suite
# can verify the wiring without an app. Nothing here is claimed
# live-tested until it runs on the tower with the app open.
_AE_BRIDGE_FILE = "billet_ae_bridge.jsx"
_AE_RUNNER_FILE = "run_ae_bridge.ps1"
_AE_INSTALLER_FILE = "Install-Billet-AE-Bridge.ps1"
_AE_AERENDER_FILE = "aerender_run.ps1"
_PS_BRIDGE_FILE = "billet_photoshop_bridge.jsx"
_PS_RUNNER_FILE = "run_photoshop_bridge.ps1"
_PS_INSTALLER_FILE = "Install-Billet-Photoshop-Bridge.ps1"
_PS_UXP_FILE = "billet_photoshop_uxp.psjs"

# Gateway tool suffix -> bridge action name (bridge actions are the same
# words minus the app prefix, except where noted).
# Install steps named by every honest ok:false in the FL / Premiere
# dispatches (defined here, above _ADOBE_INSTALL_STEP, because that
# table references _PREMIERE_INSTALL_STEP).
_FL_INSTALL_STEP = (
    "Install the FL Studio bridge first: run Billet-MCP-Suite-Setup.exe with "
    "the FL Studio component ticked (it copies device_BilletMCPGateway.py "
    "into FL's Settings\\Hardware\\BilletMCPGateway\\ and "
    "Billet_PianoRoll.pyscript into the Piano roll scripts folder, and "
    "tries to install loopMIDI). Then: in loopMIDI create a port named "
    "'FL MCP' and leave loopMIDI running; in FL Studio > Options > MIDI "
    "settings enable the 'FL MCP' port and set its Controller type to "
    "BilletMCPGateway; restart FL Studio. See "
    "bridges/flstudio/LOOPMIDI_SETUP.md.")
_PREMIERE_INSTALL_STEP = (
    "Install the Premiere bridge first: run Billet-MCP-Suite-Setup.exe with "
    "the Premiere Pro component ticked (it copies the Billet Premiere "
    "CEP panel into %APPDATA%\\Adobe\\CEP\\extensions\\"
    "com.billetaudioworks.premiere\\ and sets PlayerDebugMode for the "
    "unsigned panel). Then restart Premiere Pro, open a project, and "
    "open Window > Extensions > Billet Premiere. See "
    "bridges/premiere/CEP_INSTALL.md. Premiere must be open — there is "
    "no headless mode and no CLI.")

_AE_ACTION_MAP = {
    "project_info": "project_info", "create_comp": "create_comp",
    "add_text_layer": "add_text_layer", "add_shape_layer": "add_shape_layer",
    "add_solid": "add_solid", "add_keyframe": "add_keyframe",
    "set_effect": "set_effect", "set_expression": "set_expression",
    "import_media": "import_media",
    "add_to_render_queue": "add_to_render_queue",
    "render_queue_start": "render_queue_start",
    "preview_frame": "preview_frame",
}
_PS_ACTION_MAP = {
    "document_info": "document_info", "new_document": "new_document",
    "open_document": "open_document", "add_text_layer": "add_text_layer",
    "add_adjustment_layer": "add_adjustment_layer",
    "apply_filter": "apply_filter", "resize": "resize_canvas",
    "export": "export", "batch_export": "batch_export",
}
_ADOBE_INSTALL_STEP = {
    "aftereffects": "Install the bridge first: run Billet-MCP-Suite-Setup.exe with the After Effects component ticked (it copies the bridge files and finds AfterFX.exe). Then in After Effects: Edit > Preferences > Scripting & Expressions > turn ON 'Allow Scripts to Write Files and Access Network', open After Effects with a project, and try again.",
    "photoshop": "Install the bridge first: run Billet-MCP-Suite-Setup.exe with the Photoshop component ticked (it copies the bridge files and finds Photoshop.exe). Then open Photoshop and try again. Generative Fill also needs the UXP bridge loaded (UXP Developer Tool > load billet_photoshop_uxp.psjs) plus Creative Cloud sign-in and Firefly credits.",
    "premiere": _PREMIERE_INSTALL_STEP,
}
if BP.IS_MAC:
    # On a Mac the Adobe apps are reached through AppleScript (osascript), not COM.
    _PREMIERE_INSTALL_STEP = _MAC_SETUP_STEPS["premiere"]
    _ADOBE_INSTALL_STEP.update({k: _MAC_SETUP_STEPS[k] for k in ("aftereffects", "photoshop", "premiere")})


def _adobe_jobs_dir(cfg):
    """Jobs dir the .jsx bridges read: %LOCALAPPDATA% on Windows, the
    gateway's own jobs/ dir anywhere else (Linux test runs)."""
    if os.name == "nt" or BP.IS_MAC:
        return str(BP.mcp_dir() / "jobs")
    return str(HERE / "jobs")


def _adobe_scripts_dir(cfg, app):
    """Where the installed bridge files live on the tower."""
    if os.name == "nt":
        base = expand_win("%LOCALAPPDATA%")
        return os.path.join(base, "Billet Audio Works", "MCP", "scripts", app)
    return str(HERE / "bridges" / app)


def _adobe_find_file(cfg, app, filename):
    """Installed scripts dir first, repo bridges/ dir as fallback. Returns
    (path or None, [checked])."""
    checked = []
    for cand in (os.path.join(_adobe_scripts_dir(cfg, app), filename),
                 str(HERE / "bridges" / app / filename)):
        checked.append({"checked": cand, "exists": os.path.isfile(cand)})
        if os.path.isfile(cand):
            return cand, checked
    return None, checked


def _adobe_not_windows(cfg, app, name, args, job_file):
    """Honest answer off Windows: the job is written (so the wiring is
    testable), nothing ran, and the install step is named."""
    return {"ok": False, "error": f"{app}_bridge_not_available_here",
            "message": f"{name} was NOT applied: this gateway is not on Windows, so it cannot reach {app} through COM. The job was written to {job_file} — on the tower the same call runs it in the open app. " + _ADOBE_INSTALL_STEP[app],
            "install_step": _ADOBE_INSTALL_STEP[app],
            "job_file": job_file, "action": name}


# ---- Mac: After Effects / Photoshop through AppleScript ------------------
# Windows reaches the open app through COM; on a Mac the same bridge .jsx runs
# inside the open app through AppleScript: After Effects "DoScript", Photoshop
# "do javascript", each evaluating the bridge file. The first time, macOS asks
# whether Billet MCP Gateway may control the app (Automation permission).
_MAC_APP_NAMES = {"aftereffects": "After Effects", "photoshop": "Photoshop",
                  "premiere": "Premiere Pro"}


def _adobe_mac_eval(app, app_path, script_path, timeout):
    """Run one ExtendScript file inside the open app. Returns (ok, detail)."""
    from urllib.parse import quote
    js = "$.evalFile(new File(decodeURI('%s')))" % quote(script_path, safe="/")
    verb = "DoScript" if app == "aftereffects" else "do javascript"
    # The app's own name ("Adobe After Effects 2026") picks the open copy when several years are installed.
    app_name = os.path.splitext(os.path.basename(app_path.rstrip("/")))[0]
    src = ("with timeout of %d seconds\n tell application %s\n %s %s\n end tell\nend timeout"
           % (int(timeout), BP.applescript_str(app_name), verb, BP.applescript_str(js)))
    try:
        r = subprocess.run(["/usr/bin/osascript", "-e", src], capture_output=True,
                           text=True, timeout=timeout + 30)
    except subprocess.TimeoutExpired:
        return False, "timeout"
    except Exception as exc:
        return False, "osascript failed: %s" % exc
    if r.returncode != 0:
        return False, (r.stderr or r.stdout or "").strip()[-600:]
    return True, (r.stdout or "").strip()[-600:]


def _adobe_mac_error(app, detail, extra=None):
    name = _MAC_APP_NAMES[app]
    if detail == "timeout":
        msg = (f"{name} did not finish in time - it may be showing a dialog or still rendering. "
               f"Check {name} on the Mac, then try again.")
        err = "bridge_runner_timeout"
    elif "-1743" in detail or "Not authorized" in detail or "not allowed" in detail.lower():
        msg = (f"macOS blocked Billet MCP Gateway from controlling {name}. Open System Settings > "
               f"Privacy & Security > Automation > Billet MCP Gateway and turn on {name}, then try again.")
        err = "automation_permission_needed"
    else:
        msg = f"{name} refused the script: {detail}"
        err = "applescript_error"
    out = {"ok": False, "error": err, "message": msg, "detail": detail,
           "install_step": _ADOBE_INSTALL_STEP[app], "via": "applescript"}
    out.update(extra or {})
    return out


def _adobe_mac_not_open(app, job_file=None):
    name = _MAC_APP_NAMES[app]
    installed = BP.find_mac_apps(app)
    why = ("is not open" if installed else "is not installed (install it from Creative Cloud)")
    return {"ok": False, "error": f"{app}_not_running",
            "message": f"{name} {why} on this Mac, so nothing was run. Open {name} and try again. "
                       + _ADOBE_INSTALL_STEP[app],
            "install_step": _ADOBE_INSTALL_STEP[app], "installed": installed,
            **({"job_file": job_file} if job_file else {})}


def _adobe_mac_bridge(cfg, app, job_file, result_file, timeout):
    app_path = BP.running_mac_app(app)
    if not app_path:
        return _adobe_mac_not_open(app, job_file)
    bridge_file = _AE_BRIDGE_FILE if app == "aftereffects" else _PS_BRIDGE_FILE
    bridge = str(HERE / "bridges" / app / bridge_file)
    if not os.path.isfile(bridge):
        return {"ok": False, "error": f"{app}_bridge_files_missing",
                "message": f"{bridge} is missing from the app. Nothing was run. Reinstall Billet MCP Gateway.",
                "install_step": _ADOBE_INSTALL_STEP[app]}
    try:
        os.remove(result_file)
    except OSError:
        pass
    ok, detail = _adobe_mac_eval(app, app_path, bridge, timeout)
    if not ok:
        return _adobe_mac_error(app, detail, {"job_file": job_file})
    for _ in range(40):                    # the bridge writes its result before returning; allow 10 s slack
        if os.path.isfile(result_file):
            break
        time.sleep(0.25)
    if not os.path.isfile(result_file):
        extra = (" In After Effects > Settings > Scripting & Expressions, turn on 'Allow Scripts to Write "
                 "Files and Access Network'." if app == "aftereffects" else "")
        return {"ok": False, "error": "bridge_no_result",
                "message": f"The bridge ran in {_MAC_APP_NAMES[app]} but wrote no result to {result_file}.{extra}",
                "install_step": _ADOBE_INSTALL_STEP[app], "applescript_said": detail}
    try:
        res = json.loads(Path(result_file).read_text(encoding="utf-8-sig"))
    except Exception as exc:
        return {"ok": False, "error": f"bridge result is not JSON: {exc}",
                "install_step": _ADOBE_INSTALL_STEP[app]}
    if isinstance(res, dict):
        res.setdefault("via", "applescript")
    return res


def _adobe_mac_script(cfg, app, script, timeout):
    app_path = BP.running_mac_app(app)
    if not app_path:
        return _adobe_mac_not_open(app)
    ok, detail = _adobe_mac_eval(app, app_path, script, timeout)
    if not ok:
        return _adobe_mac_error(app, detail, {"script": script})
    return {"ok": True, "script": script, "via": "applescript", "returned": detail,
            "note": "The script ran inside the open app without an error. It writes no result file, so check its effect in the app."}


def _adobe_mac_uxp(cfg, job_file, result_file, timeout):
    if not BP.running_mac_app("photoshop"):
        return _adobe_mac_not_open("photoshop", job_file)
    deadline = time.time() + timeout
    while time.time() < deadline:
        if os.path.isfile(result_file):
            try:
                res = json.loads(Path(result_file).read_text(encoding="utf-8-sig"))
                if isinstance(res, dict):
                    res.setdefault("via", "uxp")
                return res
            except Exception:
                pass
        time.sleep(0.5)
    return {"ok": False, "error": "uxp_bridge_not_loaded",
            "message": "Photoshop did not answer the Generative Fill job: the Billet UXP bridge is not loaded. Open the UXP Developer Tool, load billet_photoshop_uxp.psjs, then try again. Generative Fill also needs Creative Cloud sign-in and Firefly credits.",
            "install_step": _ADOBE_INSTALL_STEP["photoshop"], "job_file": job_file}


def _aerender_mac(cfg, project, comp, output):
    app_path = (BP.find_mac_apps("aftereffects") or [None])[0]
    exe = os.path.join(os.path.dirname(app_path), "aerender") if app_path else None
    if not exe or not os.path.isfile(exe):
        return {"ok": False, "error": "aerender_not_found",
                "message": "After Effects (and its aerender tool) is not installed on this Mac. Install After Effects from Creative Cloud. Nothing was rendered.",
                "install_step": _ADOBE_INSTALL_STEP["aftereffects"]}
    try:
        r = subprocess.run([exe, "-project", project, "-comp", comp, "-output", output],
                           capture_output=True, text=True, timeout=1800)
    except subprocess.TimeoutExpired:
        return {"ok": False, "error": "aerender_timeout",
                "message": "aerender did not finish within 30 minutes.",
                "install_step": _ADOBE_INSTALL_STEP["aftereffects"]}
    rendered = os.path.isfile(output)
    return {"ok": r.returncode == 0 and rendered, "returncode": r.returncode, "output": output,
            "output_exists": rendered, "size_bytes": os.path.getsize(output) if rendered else 0,
            "aerender": exe, "log": (r.stdout or "")[-2000:] + (r.stderr or "")[-1000:],
            "error": None if (r.returncode == 0 and rendered)
                     else f"aerender exit {r.returncode}; output present: {rendered}."}


def _adobe_run_runner(cfg, app, runner, argv, timeout):
    """Run a PowerShell runner and parse its one-JSON-object stdout."""
    ps = shutil.which("powershell.exe") or shutil.which("powershell")
    if not ps:
        return {"ok": False, "error": "powershell_not_found",
                "message": "PowerShell was not found, so the bridge runner could not start. " + _ADOBE_INSTALL_STEP[app],
                "install_step": _ADOBE_INSTALL_STEP[app]}
    try:
        r = subprocess.run([ps, "-NoProfile", "-ExecutionPolicy", "Bypass",
                            "-File", runner] + argv,
                           capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        return {"ok": False, "error": "bridge_runner_timeout",
                "message": f"The {app} bridge runner did not answer within {timeout}s — the app may be stuck on a dialog, or a render is still running. Check the app, then try again.",
                "install_step": _ADOBE_INSTALL_STEP[app]}
    except Exception as exc:
        return {"ok": False, "error": f"bridge_runner_failed: {exc}",
                "install_step": _ADOBE_INSTALL_STEP[app]}
    out = (r.stdout or "").strip()
    if not out:
        return {"ok": False, "error": "bridge_runner_no_output",
                "message": f"The {app} bridge runner printed nothing (exit {r.returncode}, stderr: {(r.stderr or '')[-500:]}).",
                "install_step": _ADOBE_INSTALL_STEP[app]}
    try:
        return json.loads(out)
    except Exception:
        return {"ok": False, "error": "bridge_runner_bad_output",
                "message": f"The {app} bridge runner printed something that is not JSON: {out[-500:]}",
                "install_step": _ADOBE_INSTALL_STEP[app]}


def _adobe_bridge_call(cfg, app, action, params, timeout=300):
    """One bridge action through COM: write the job, run the runner, read
    the bridge's own result. Returns the bridge's result dict verbatim
    (ok / action / result / error) on Windows."""
    jobs_dir = _adobe_jobs_dir(cfg)
    os.makedirs(jobs_dir, exist_ok=True)
    job_name = {"aftereffects": "ae_job.json",
                "photoshop": "photoshop_job.json"}[app]
    result_name = {"aftereffects": "ae_result.json",
                   "photoshop": "photoshop_result.json"}[app]
    job_file = os.path.join(jobs_dir, job_name)
    result_file = os.path.join(jobs_dir, result_name)
    job = {"action": action, "params": params or {}}
    try:
        Path(job_file).write_text(json.dumps(job, indent=2))
    except Exception as exc:
        return {"ok": False, "error": f"could not write job file {job_file}: {exc}",
                "install_step": _ADOBE_INSTALL_STEP[app]}
    if BP.IS_MAC:
        return _adobe_mac_bridge(cfg, app, job_file, result_file, timeout)
    if os.name != "nt":
        return _adobe_not_windows(cfg, app, f"{app}_{action}", params, job_file)
    bridge_file = _AE_BRIDGE_FILE if app == "aftereffects" else _PS_BRIDGE_FILE
    runner_file = _AE_RUNNER_FILE if app == "aftereffects" else _PS_RUNNER_FILE
    bridge, checked_b = _adobe_find_file(cfg, app, bridge_file)
    runner, checked_r = _adobe_find_file(cfg, app, runner_file)
    if not bridge or not runner:
        missing = [c["checked"] for c in checked_b + checked_r if not c["exists"]]
        return {"ok": False, "error": f"{app}_bridge_files_missing",
                "message": f"The {app} bridge files are not installed on this machine (missing: {missing}). Nothing was run. " + _ADOBE_INSTALL_STEP[app],
                "install_step": _ADOBE_INSTALL_STEP[app],
                "checked": checked_b + checked_r, "job_file": job_file}
    return _adobe_run_runner(
        cfg, app, runner,
        ["-Mode", "bridge", "-BridgeScript", bridge,
         "-JobFile", job_file, "-ResultFile", result_file,
         "-TimeoutSeconds", str(timeout)],
        timeout=timeout + 60)


def _adobe_uxp_call(cfg, action, params, timeout=120):
    """Generative Fill (and any future UXP-only action): write the UXP job
    file and wait for the loaded .psjs to answer. No COM involved."""
    jobs_dir = _adobe_jobs_dir(cfg)
    os.makedirs(jobs_dir, exist_ok=True)
    job_file = os.path.join(jobs_dir, "photoshop_uxp_job.json")
    result_file = os.path.join(jobs_dir, "photoshop_uxp_result.json")
    try:
        Path(job_file).write_text(
            json.dumps({"action": action, "params": params or {}}, indent=2))
    except Exception as exc:
        return {"ok": False, "error": f"could not write UXP job file {job_file}: {exc}",
                "install_step": _ADOBE_INSTALL_STEP["photoshop"]}
    if BP.IS_MAC:
        try:
            os.remove(result_file)
        except OSError:
            pass
        return _adobe_mac_uxp(cfg, job_file, result_file, timeout)
    if os.name != "nt":
        return _adobe_not_windows(cfg, "photoshop", f"photoshop_{action}",
                                  params, job_file)
    runner, checked = _adobe_find_file(cfg, "photoshop", _PS_RUNNER_FILE)
    if not runner:
        return {"ok": False, "error": "photoshop_bridge_files_missing",
                "message": "The Photoshop bridge files are not installed on this machine. Nothing was run. " + _ADOBE_INSTALL_STEP["photoshop"],
                "install_step": _ADOBE_INSTALL_STEP["photoshop"],
                "checked": checked, "job_file": job_file}
    return _adobe_run_runner(
        cfg, "photoshop", runner,
        ["-Mode", "uxp", "-JobFile", job_file, "-ResultFile", result_file,
         "-TimeoutSeconds", str(timeout)],
        timeout=timeout + 60)


def _adobe_allowlisted_script(cfg, app, script):
    """Resolve a run_script path against the app's allowlist (same rule as
    blender_run_script). Returns (resolved path or None, error dict or None)."""
    allowed = [expand_win(d) for d in
               cfg.get(app, {}).get("script_allowlist_dirs", [])]
    resolved = script if os.path.isabs(expand_win(script)) else None
    if resolved is None:
        for d in allowed:
            cand = os.path.join(d, script)
            if os.path.isfile(cand):
                resolved = cand
                break
    if resolved is None or not any(path_under(resolved, d) for d in allowed):
        return None, {"ok": False,
                      "error": f"script '{script}' is not under the allowlist. Put it in the Billet MCP scripts dir or the 3D Library — never an arbitrary path. Allowlist: {allowed}",
                      "install_step": _ADOBE_INSTALL_STEP[app]}
    return resolved, None


def _adobe_aerender(cfg, args):
    """aftereffects_render with a project path: headless aerender CLI."""
    project = expand_win(args.get("project", ""))
    comp = args.get("comp", "")
    output = expand_win(args.get("output", ""))
    if not project or not comp or not output:
        return {"ok": False,
                "error": "aftereffects_render (aerender) needs project (a .aep path), comp, and output. Without a project, use the render queue instead: aftereffects_add_to_render_queue + aftereffects_render_queue_start.",
                "install_step": _ADOBE_INSTALL_STEP["aftereffects"]}
    if BP.IS_MAC:
        return _aerender_mac(cfg, project, comp, output)
    if os.name != "nt":
        jobs_dir = _adobe_jobs_dir(cfg)
        os.makedirs(jobs_dir, exist_ok=True)
        job_file = os.path.join(jobs_dir, "ae_job.json")
        Path(job_file).write_text(json.dumps(
            {"action": "aerender", "params": args}, indent=2))
        return _adobe_not_windows(cfg, "aftereffects", "aftereffects_render",
                                  args, job_file)
    script, checked = _adobe_find_file(cfg, "aftereffects", _AE_AERENDER_FILE)
    if not script:
        return {"ok": False, "error": "aerender wrapper missing",
                "message": "aerender_run.ps1 is not installed on this machine. Nothing was rendered. " + _ADOBE_INSTALL_STEP["aftereffects"],
                "install_step": _ADOBE_INSTALL_STEP["aftereffects"],
                "checked": checked}
    ps = shutil.which("powershell.exe") or shutil.which("powershell")
    try:
        r = subprocess.run(
            [ps, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script,
             "-Project", project, "-Comp", comp, "-Output", output],
            capture_output=True, text=True, timeout=1800)
    except subprocess.TimeoutExpired:
        return {"ok": False, "error": "aerender_timeout",
                "message": "aerender did not finish within 30 minutes. Check the render log in %LOCALAPPDATA%\\Billet Audio Works\\MCP\\logs\\.",
                "install_step": _ADOBE_INSTALL_STEP["aftereffects"]}
    rendered = os.path.isfile(output)
    return {"ok": r.returncode == 0 and rendered,
            "returncode": r.returncode, "output": output,
            "output_exists": rendered,
            "size_bytes": os.path.getsize(output) if rendered else 0,
            "log": (r.stdout or "")[-2000:] + (r.stderr or "")[-1000:],
            "error": None if (r.returncode == 0 and rendered)
                     else f"aerender exit {r.returncode}; output present: {rendered}. See the aerender log."}


def _adobe_dispatch(cfg, name, args):
    """All aftereffects_*/photoshop_* tools (except *_status, which is
    generic detection). Never returns a fake success."""
    app = "aftereffects" if name.startswith("aftereffects_") else "photoshop"
    suffix = name[len(app) + 1:]
    timeouts = {"render_queue_start": 1800, "batch_export": 600}
    timeout = timeouts.get(suffix, 300 if app == "aftereffects" else 120)
    if name == "aftereffects_render":
        if args.get("project"):
            return _adobe_aerender(cfg, args)
        # No project: render queue inside the open app.
        comp = args.get("comp", "")
        if not comp:
            return {"ok": False,
                    "error": "aftereffects_render needs comp (and output), or project (a .aep path) for a headless aerender render.",
                    "install_step": _ADOBE_INSTALL_STEP["aftereffects"]}
        queued = _adobe_bridge_call(
            cfg, app, "add_to_render_queue",
            {"comp": comp, **({"output": expand_win(args["output"])} if args.get("output") else {})},
            timeout=120)
        if not queued.get("ok"):
            return queued
        return _adobe_bridge_call(cfg, app, "render_queue_start", {},
                                  timeout=1800)
    if suffix == "run_script":
        script = args.get("script", "")
        if not script:
            return {"ok": False,
                    "error": f"{name} needs script (a .jsx file under the allowlist).",
                    "install_step": _ADOBE_INSTALL_STEP[app]}
        if app == "photoshop" and script.lower().endswith(".psjs"):
            return {"ok": False,
                    "error": f"A .psjs file cannot run through COM ({script}).",
                    "message": "Load the .psjs in Photoshop with the UXP Developer Tool (File > Load) — a .psjs does NOT run from File > Scripts and cannot run through COM. Use the UXP bridge actions (e.g. photoshop_generative_fill) instead.",
                    "install_step": _ADOBE_INSTALL_STEP[app]}
        resolved, err = _adobe_allowlisted_script(cfg, app, script)
        if err:
            return err
        if BP.IS_MAC:
            return _adobe_mac_script(cfg, app, resolved, timeout)
        if os.name != "nt":
            jobs_dir = _adobe_jobs_dir(cfg)
            os.makedirs(jobs_dir, exist_ok=True)
            job_file = os.path.join(jobs_dir, f"{app}-run-script.json")
            Path(job_file).write_text(json.dumps(
                {"action": "run_script", "params": {"script": resolved}},
                indent=2))
            return _adobe_not_windows(cfg, app, name, args, job_file)
        runner_file = _AE_RUNNER_FILE if app == "aftereffects" else _PS_RUNNER_FILE
        runner, checked = _adobe_find_file(cfg, app, runner_file)
        if not runner:
            return {"ok": False, "error": f"{app}_bridge_files_missing",
                    "message": f"The {app} bridge runner is not installed on this machine. Nothing was run. " + _ADOBE_INSTALL_STEP[app],
                    "install_step": _ADOBE_INSTALL_STEP[app],
                    "checked": checked}
        return _adobe_run_runner(
            cfg, app, runner,
            ["-Mode", "script", "-Script", resolved,
             "-TimeoutSeconds", str(timeout)],
            timeout=timeout + 60)
    if app == "photoshop" and suffix == "generative_fill":
        return _adobe_uxp_call(cfg, "generative_fill", args, timeout=120)
    action_map = _AE_ACTION_MAP if app == "aftereffects" else _PS_ACTION_MAP
    action = action_map.get(suffix)
    if not action:
        return {"ok": False, "error": f"unknown {app} tool: {name}",
                "install_step": _ADOBE_INSTALL_STEP[app]}
    return _adobe_bridge_call(cfg, app, action, args, timeout=timeout)


def _ffmpeg_allowlist(cfg):
    roots = [expand_win(cfg.get("library", {}).get("root", "")),
             expand_win(r"C:\Rap Tyght"), "/home/hatch/workspace",
             str(HERE)]
    return [os.path.normcase(os.path.abspath(r)) for r in roots if r]

def _ffmpeg_check(cfg, *paths):
    roots = _ffmpeg_allowlist(cfg)
    for p in paths:
        if not p: continue
        if not any(path_under(p, r) for r in roots):
            return {"ok": False, "error": f"path outside the FFmpeg allowlist: {p}. Allowed roots: {roots}"}
    return None

def _ffmpeg_run(cfg, argv, timeout=300):
    exe = shutil.which("ffmpeg")
    if not exe:
        return {"ok": False, "error": "ffmpeg not found on this machine — it is on the tower; run this tool there."}
    try:
        r = subprocess.run([exe] + argv, capture_output=True, text=True, timeout=timeout)
        return {"ok": r.returncode == 0, "returncode": r.returncode,
                "stdout": r.stdout[-2000:], "stderr": r.stderr[-2000:]}
    except Exception as exc:
        return {"ok": False, "error": str(exc)}

def _obs_dispatch(cfg, name, args):
    try:
        spec = importlib.util.spec_from_file_location(
            "billet_obs_client", HERE / "bridges/obs/obs_client.py")
        mod = importlib.util.module_from_spec(spec); spec.loader.exec_module(mod)
        client = mod.BilletOBSClient()
        cmd = {"obs_status": "status",
               "obs_scene_list": "scene_list", "obs_set_scene": "set_scene",
               "obs_record": "record", "obs_stream": "stream", "obs_stats": "stats",
               "obs_get_version": "get_version", "obs_get_source_list": "get_source_list",
               "obs_set_source_filter_enabled": "set_source_filter_enabled",
               "obs_set_current_transition": "set_current_transition",
               "obs_replay_buffer": "replay_buffer"}.get(name)
        if not cmd:
            return {"ok": False, "error": f"unknown OBS tool: {name}",
                    "setup_step": _APP_SETUP_STEPS["obs"],
                    "download_url": _APP_DOWNLOADS["obs"]}
        _res = client.call(cmd, args)
        if isinstance(_res, dict):
            _res.setdefault("setup_step", _APP_SETUP_STEPS["obs"])
            _res.setdefault("download_url", _APP_DOWNLOADS["obs"])
            if name == "obs_status":
                # Merge general detection (issue 1/5): exe found, what
                # was checked, download link, not-installed warning —
                # the client's own WebSocket check stays as bridge_checked.
                _det = detect_app(cfg, "obs")
                _res = {**_det, **_res, "checked": _det["checked"],
                        "bridge_checked": _res.get("checked")}
        return _res
    except Exception as exc:
        return {"ok": False, "error": f"obs_bridge_error: {exc}. Is OBS open with Tools > WebSocket Server Settings enabled (port 4455)?",
                "setup_step": _APP_SETUP_STEPS["obs"],
                "download_url": _APP_DOWNLOADS["obs"]}

def _spotify_dispatch(cfg, name, args):
    # Real client: bridges/spotify/spotify_client.py — token file +
    # automatic refresh, honest errors, never returns a token value.
    # (The old inline version only read SPOTIFY_ACCESS_TOKEN and could
    # never refresh; it is replaced, not kept alongside.)
    try:
        spec = importlib.util.spec_from_file_location(
            "billet_spotify_client",
            HERE / "bridges/spotify/spotify_client.py")
        mod = importlib.util.module_from_spec(spec); spec.loader.exec_module(mod)
        client = mod.BilletSpotifyClient()
        cmd = {"spotify_status": "status",
               "spotify_search": "search",
               "spotify_playback": "playback",
               "spotify_queue": "queue",
               "spotify_playlist_create": "playlist_create",
               "spotify_devices": "devices",
               "spotify_currently_playing": "currently_playing",
               "spotify_set_volume": "set_volume",
               "spotify_seek": "seek",
               "spotify_playlist_add": "playlist_add",
               "spotify_library": "library"}.get(name)
        if not cmd:
            return {"ok": False, "error": f"unknown Spotify tool: {name}",
                    "setup_step": _APP_SETUP_STEPS["spotify"],
                    "download_url": _APP_DOWNLOADS["spotify"]}
        _res = client.command(cmd, args)
        if isinstance(_res, dict):
            _res.setdefault("setup_step", _APP_SETUP_STEPS["spotify"])
            _res.setdefault("download_url", _APP_DOWNLOADS["spotify"])
            if name == "spotify_status":
                # Merge general detection (issue 1/5): desktop exe
                # found, what was checked, download link, warning —
                # the client's OAuth credential checks stay as auth_checked.
                _det = detect_app(cfg, "spotify")
                _res = {**_det, **_res, "checked": _det["checked"],
                        "auth_checked": _res.get("checked")}
        return _res
    except Exception as exc:
        return {"ok": False,
                "error": f"spotify_bridge_error: {exc}. Do the one-time "
                         "OAuth on the tower (see bridges/spotify/"
                         "spotify_oauth_setup.md) — refresh token stays on "
                         "the tower only. Playback also needs Premium + an "
                         "active device.",
                "setup_step": _APP_SETUP_STEPS["spotify"],
                "download_url": _APP_DOWNLOADS["spotify"]}

def _luna_dispatch(cfg, name, args):
    import urllib.parse
    import glob as _glob
    # LUNA Add On installed? The Add On lives under the LUNA Add Ons
    # folders — search them for a Billet folder and say plainly what
    # was checked. On the tower 2026-12-10 it was NOT there (Add Ons
    # Browser showed only Standalone Paradise), so this must not claim
    # it is installed on a name match alone.
    _addon_checked, _addon_found = [], None
    for base in (expand_win("%APPDATA%"), expand_win("%LOCALAPPDATA%"),
                 expand_win("%PROGRAMDATA%")):
        if not base or "%" in base:
            continue
        for pat in (os.path.join(base, "**", "*Billet*LUNA*"),
                    os.path.join(base, "**", "*LUNA*Bridge*")):
            _addon_checked.append(pat)
            try:
                for hit in _glob.glob(pat, recursive=True):
                    _addon_found = hit
                    break
            except Exception:
                continue
            if _addon_found:
                break
        if _addon_found:
            break
    _luna_extra = {"setup_step": _APP_SETUP_STEPS["luna"],
                   "download_url": _APP_DOWNLOADS["luna"],
                   "addon_installed": bool(_addon_found),
                   "addon_found": _addon_found,
                   "addon_checked": _addon_checked}
    # luna_status is the bridge health check, not a spec endpoint.
    # Merge general detection (issue 1/5) so it also says whether
    # LUNA itself was found, what was checked, and the download link.
    _det = detect_app(cfg, "luna")
    if name == "luna_status":
        try:
            with urllib.request.urlopen("http://127.0.0.1:8790/health", timeout=5) as r:
                return {**_det, "ok": True, "data": json.loads(r.read().decode()),
                        **_luna_extra}
        except Exception as exc:
            return {**_det, "ok": False, "error": f"luna_bridge_not_running: {exc}. Start the Billet LUNA Bridge server (bridges/luna/Start-Billet-LUNA-Bridge.ps1, Node 22+) and open LUNA 3.1.2+ with a session — see bridges/luna/README-Billet-LUNA-Bridge.md.",
                    **_luna_extra}
    spec = None
    try:
        spec = json.loads((HERE / "bridges" / "luna" / "luna_tools_spec.json").read_text())
    except Exception:
        spec = {"endpoints": []}
    ep = next((e for e in spec.get("endpoints", []) if e.get("gateway_tool") == name), None)
    if not ep:
        return {"ok": False, "error": f"no LUNA endpoint spec for {name} — see bridges/luna/luna_tools_spec.json.",
                **_luna_extra}
    url = "http://127.0.0.1:8790" + ep["path"]
    method = ep.get("method", "GET")
    data = json.dumps(args).encode() if method == "POST" else None
    req = urllib.request.Request(url, data=data, method=method,
                                 headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return {"ok": True, "data": json.loads(r.read().decode()),
                    **_luna_extra}
    except Exception as exc:
        return {"ok": False, "error": f"luna_bridge_not_running: {exc}. Start the Billet LUNA Bridge server (bridges/luna/Start-Billet-LUNA-Bridge.ps1, Node 22+), open LUNA 3.1.2+ with a session, and open Add Ons > Windows > Billet LUNA Bridge — see bridges/luna/README-Billet-LUNA-Bridge.md.",
                **_luna_extra}

def _subprocess_bridge(cfg, script, command, params, timeout=30):
    """Run a JSON-lines bridge CLI (PTSL / OBS fallback) — one line in, one out."""
    path = HERE / script
    if not path.is_file():
        return {"ok": False, "error": f"bridge script missing: {script}"}
    try:
        p = subprocess.run([sys.executable, str(path)], input=json.dumps({"command": command, "params": params}) + "\n",
                           capture_output=True, text=True, timeout=timeout)
        out = (p.stdout or "").strip().splitlines()
        if out:
            return json.loads(out[-1])
        return {"ok": False, "error": f"bridge {script} produced no output (stderr: {p.stderr[-500:]})"}
    except Exception as exc:
        return {"ok": False, "error": f"bridge {script} failed: {exc}"}

def _ableton_dispatch(cfg, name, args):
    cmd = name[len("ableton_"):]
    try:
        with socket.create_connection(("127.0.0.1", 9878), timeout=5) as s:
            s.sendall((json.dumps({"command": cmd, "params": args}) + "\n").encode())
            s.settimeout(10)
            # Read until the newline that ends the reply. One recv() is
            # not enough: a big set_info reply (many tracks/devices)
            # arrives in several TCP segments, and a truncated read
            # would fail json.loads and look like a bridge failure.
            buf = b""
            while b"\n" not in buf:
                chunk = s.recv(65536)
                if not chunk:
                    break
                buf += chunk
            if not buf:
                return {"ok": False, "error": "ableton_bridge_no_reply: Remote Script closed the connection without a reply.",
                        "setup_step": _APP_SETUP_STEPS["ableton"],
                        "download_url": _APP_DOWNLOADS["ableton"]}
            return json.loads(buf.decode().split("\n", 1)[0] or "{}")
    except Exception as exc:
        return {"ok": False, "error": f"ableton_bridge_not_running: {exc}. Install the Billet Remote Script (bridges/ableton/device_BilletMCPGateway.py) in Live's Remote Scripts and select BilletMCPGateway in Preferences, then open Live.",
                "setup_step": _APP_SETUP_STEPS["ableton"],
                "download_url": _APP_DOWNLOADS["ableton"]}

# ---------------------------------------------------------------- FL Studio — real mailbox dispatch
# v0.5.0 (2026-12-09): the gateway REALLY drives FL Studio now. Before
# this, _flstudio_dispatch only returned ok:false "flstudio_bridge_queued"
# and never wrote anything — the device script existed but nothing ever
# talked to it. Now the path is:
#   gateway writes one JSON command to %USERPROFILE%\.fl-studio-mcp\
#   mailbox_in.json (atomic write, request id) -> the device script
#   running inside FL picks it up in OnIdle(), runs it with the FL API,
#   writes mailbox_out.json -> gateway polls the reply (id-matched) and
#   returns the device script's own answer verbatim.
#   flstudio_program_pattern does NOT go through the mailbox: the piano
#   roll interpreter has no file I/O, so the gateway stages the notes
#   straight into Billet_PianoRoll.pyscript (embedded note data) and
#   Fast applies them with one click in FL.
#   flstudio_export does NOT go through the device script (the API has
#   no render call): the gateway renders with FL's command-line render
#   on the saved project — FL must be CLOSED for the render.
# Nothing here is claimed live-tested until it runs on the tower with
# FL Studio open and the device script loaded.
_FL_CMD_MAP = {
    "project_info": "project_info",
    "transport": "transport",
    "set_tempo": "set_tempo",
    "mixer_set": "mixer_set",
    "set_mixer": "mixer_set",
    "create_pattern": "create_pattern",
    "add_channel": "add_channel",
}


def _flstudio_mailbox_dir(cfg):
    return expand_win(cfg.get("flstudio", {}).get(
        "mailbox", "%USERPROFILE%\\.fl-studio-mcp"))


def _flstudio_find_exe(cfg):
    """First FL64.exe that exists, custom path first. Returns (path, checked)."""
    sec = cfg.get("flstudio", {})
    custom = cfg.get("custom_paths", {}).get("flstudio_exe", "")
    checked = []
    for cand in ([custom] if custom else []) + sec.get("exe_candidates", []):
        if not cand:
            continue
        e = check_path(cand)
        checked.append(e)
        if e["exists"]:
            return e["expanded"], checked
    return None, checked


def _flstudio_mailbox_call(cfg, command, params, timeout=15):
    """One command through the device-script mailbox. Returns the device
    script's reply (ok / result / error), except a nested result.ok:false
    is surfaced as top-level ok:false — the device script always answers
    top-level ok:true when the handler ran, so without this a client
    checking only top-level ok would see fake success. The full nested
    dict is kept in result / nested_result for detail. Returns an honest
    ok:false when FL is not running or the script does not answer."""
    if not _process_running(["FL64.exe"]):
        return {"ok": False, "error": "flstudio_not_running",
                "message": "FL Studio is not running, so this action was "
                           "NOT applied. Open FL Studio (with the Billet "
                           "device script loaded) and try again.",
                "install_step": _FL_INSTALL_STEP}
    mailbox = _flstudio_mailbox_dir(cfg)
    try:
        os.makedirs(mailbox, exist_ok=True)
    except Exception as exc:
        return {"ok": False, "error": f"could not create mailbox {mailbox}: {exc}",
                "install_step": _FL_INSTALL_STEP}
    job_id = str(uuid.uuid4())[:8]
    in_path = os.path.join(mailbox, "mailbox_in.json")
    out_path = os.path.join(mailbox, "mailbox_out.json")
    try:
        os.remove(out_path)
    except OSError:
        pass
    req = {"id": job_id, "command": command, "params": params or {}}
    try:
        tmp = in_path + ".tmp"
        Path(tmp).write_text(json.dumps(req), encoding="utf-8")
        os.replace(tmp, in_path)
    except Exception as exc:
        return {"ok": False, "error": f"could not write mailbox job: {exc}",
                "install_step": _FL_INSTALL_STEP}
    deadline = time.time() + max(1, min(timeout, 60))
    while time.time() < deadline:
        if os.path.isfile(out_path):
            try:
                reply = json.loads(Path(out_path).read_text(encoding="utf-8"))
            except Exception:
                time.sleep(0.2)
                continue
            if reply.get("id") == job_id:
                try:
                    os.remove(out_path)
                except OSError:
                    pass
                # The device script answers top-level ok:true whenever the
                # handler ran, even when the handler itself failed — the
                # failure lives nested in result.ok. Surface it at the top
                # level so a client checking only top-level ok does NOT see
                # fake success; keep the full nested dict for detail.
                nested = reply.get("result")
                if isinstance(nested, dict) and nested.get("ok") is False:
                    surfaced = {"ok": False,
                                "error": nested.get("error")
                                         or "flstudio_command_failed",
                                "result": nested,
                                "nested_result": nested,
                                "command": reply.get("command"),
                                "id": reply.get("id")}
                    if "message" in nested:
                        surfaced["message"] = nested["message"]
                    return surfaced
                return reply
            # Stale reply from an older job — keep waiting for ours.
        time.sleep(0.2)
    return {"ok": False, "error": "flstudio_bridge_not_responding",
            "message": f"FL Studio did not answer within {timeout}s — the "
                       "Billet device script may not be loaded (check MIDI "
                       "settings: 'FL MCP' port enabled, Controller type "
                       "BilletMCPGateway), or FL is stuck on a dialog. The "
                       "command was NOT applied.",
            "install_step": _FL_INSTALL_STEP,
            "mailbox": mailbox, "job_id": job_id}


def _flstudio_pianoroll_dir(cfg):
    """FL's 'Piano roll scripts' folder: first user-data candidate whose
    parent exists. Returns (path, checked).

    custom_paths.flstudio_piano_roll_dir is the Piano roll scripts
    folder ITSELF (the name says so) — a user-data root also still
    works, for anyone who set one before this was clarified."""
    sec = cfg.get("flstudio", {})
    custom = cfg.get("custom_paths", {}).get("flstudio_piano_roll_dir", "")
    checked = []
    if custom:
        base = expand_win(custom)
        # A user-data root has a Settings folder; a Piano roll scripts
        # folder does not — that disambiguates the two readings.
        alt = os.path.join(base, "Settings", "Piano roll scripts")
        e2 = {"checked": alt, "expanded": alt,
              "exists": os.path.isdir(alt),
              "parent_exists": os.path.isdir(os.path.dirname(alt))}
        checked.append(e2)
        if e2["exists"] or e2["parent_exists"]:
            return alt, checked
        e = {"checked": base, "expanded": base,
             "exists": os.path.isdir(base),
             "parent_exists": os.path.isdir(os.path.dirname(base))}
        checked.append(e)
        if e["exists"] or e["parent_exists"]:
            return base, checked
    for cand in sec.get("user_data_candidates", []):
        if not cand:
            continue
        base = os.path.join(expand_win(cand), "Settings", "Piano roll scripts")
        e = {"checked": base, "expanded": base,
             "exists": os.path.isdir(base),
             "parent_exists": os.path.isdir(os.path.dirname(base))}
        checked.append(e)
        if e["exists"] or e["parent_exists"]:
            return base, checked
    return None, checked


def _flstudio_program_pattern(cfg, args):
    """Stage notes into Billet_PianoRoll.pyscript (embedded note data).
    The piano roll interpreter has no file I/O, so a queue file cannot
    work — the gateway writes the notes into the script itself. Fast
    applies them with one click in FL (Tools > Scripts > Billet
    PianoRoll). Returns ok:true staged (applied:false) — the notes are
    NOT in the pattern until Fast clicks."""
    template = HERE / "bridges" / "flstudio" / "Billet_PianoRoll.pyscript"
    if not template.is_file():
        return {"ok": False, "error": "pianoroll_template_missing",
                "message": "Billet_PianoRoll.pyscript is not in the gateway's bridges/flstudio/ folder. Nothing was staged.",
                "install_step": _FL_INSTALL_STEP}
    notes_in = args.get("notes") or []
    if not isinstance(notes_in, list) or not notes_in:
        return {"ok": False, "error": "flstudio_program_pattern needs notes: [{pitch (0-127), start (beats), duration (beats), velocity (0-127, default 100), pan (0.0-1.0, default 0.5)}]",
                "install_step": _FL_INSTALL_STEP}
    notes, bad = [], []
    for n in notes_in:
        try:
            pitch = int(n["pitch"])
            start = float(n.get("start", 0.0))
            dur = float(n.get("duration", 1.0))
            vel = int(n.get("velocity", 100))
            pan = float(n.get("pan", 0.5))
            if not 0 <= pitch <= 127 or start < 0 or dur <= 0 \
                    or not 0 <= vel <= 127 or not 0.0 <= pan <= 1.0:
                raise ValueError("out of range")
            notes.append({"pitch": pitch, "start": start, "duration": dur,
                          "velocity": vel, "pan": pan})
        except Exception:
            bad.append(n)
    if bad:
        return {"ok": False, "error": "bad notes rejected (nothing staged)",
                "bad_notes": bad,
                "message": "Each note needs pitch 0-127, start >= 0 beats, duration > 0 beats, velocity 0-127, pan 0.0-1.0.",
                "install_step": _FL_INSTALL_STEP}
    dest_dir, checked = _flstudio_pianoroll_dir(cfg)
    if not dest_dir:
        return {"ok": False, "error": "pianoroll_scripts_dir_not_found",
                "message": "FL Studio's 'Piano roll scripts' folder was not found on this machine — the notes were NOT staged. Find FL's user data folder (FL Studio > Options > File settings) and set custom_paths.flstudio_piano_roll_dir, or copy Billet_PianoRoll.pyscript there by hand.",
                "install_step": _FL_INSTALL_STEP, "checked": checked}
    try:
        os.makedirs(dest_dir, exist_ok=True)
        text = template.read_text(encoding="utf-8")
        for marker, value in (
                ("NOTES = []  # __BILLET_NOTES__",
                 "NOTES = %r  # staged by Billet MCP Gateway — do not edit by hand" % (notes,)),
                ("PATTERN = None  # __BILLET_PATTERN__",
                 "PATTERN = %r  # __BILLET_PATTERN__" % (args.get("pattern"),)),
                ("CHANNEL = None  # __BILLET_CHANNEL__",
                 "CHANNEL = %r  # __BILLET_CHANNEL__" % (args.get("channel"),)),
                ("CLEAR_FIRST = False  # __BILLET_CLEAR_FIRST__",
                 "CLEAR_FIRST = %r  # __BILLET_CLEAR_FIRST__" % (bool(args.get("clearFirst", False)),))):
            if marker not in text:
                return {"ok": False, "error": "pianoroll_template_stale",
                        "message": f"The Billet_PianoRoll.pyscript template is missing its {marker.split('#')[-1].strip()} marker — the template and the gateway are out of sync. Nothing was staged.",
                        "install_step": _FL_INSTALL_STEP}
            text = text.replace(marker, value)
        dest = os.path.join(dest_dir, "Billet_PianoRoll.pyscript")
        tmp = dest + ".tmp"
        Path(tmp).write_text(text, encoding="utf-8")
        os.replace(tmp, dest)
    except Exception as exc:
        return {"ok": False, "error": f"could not stage piano-roll script: {exc}",
                "install_step": _FL_INSTALL_STEP}
    return {"ok": True, "staged": len(notes), "applied": False,
            "pattern": args.get("pattern"), "channel": args.get("channel"),
            "script": os.path.join(dest_dir, "Billet_PianoRoll.pyscript"),
            "next_step": "In FL Studio, open the Piano Roll for the right "
                         "channel / pattern, then Tools > Scripts > Billet "
                         "PianoRoll and press OK. The notes land ONLY after "
                         "that click — until then they are staged, not applied."}


def _flstudio_export(cfg, args):
    """Render a saved project with FL's command-line render. FL must be
    CLOSED: an open FL swallows the render command (exit 0, no file)."""
    project = expand_win(args.get("project", ""))
    output = expand_win(args.get("output", ""))
    if not project or not output:
        return {"ok": False,
                "error": "flstudio_export needs project (a saved .flp path) and output (audio file path). Save the project in FL first, then pass both.",
                "install_step": _FL_INSTALL_STEP}
    if not os.path.isfile(project):
        return {"ok": False, "error": f"project not found: {project}",
                "install_step": _FL_INSTALL_STEP}
    fmt = (args.get("format") or output.rsplit(".", 1)[-1] or "wav").lower()
    if fmt not in ("wav", "mp3", "flac", "ogg"):
        return {"ok": False, "error": f"unsupported export format {fmt!r} — use wav, mp3, flac or ogg.",
                "install_step": _FL_INSTALL_STEP}
    exe, checked = _flstudio_find_exe(cfg)
    if not exe:
        return {"ok": False, "error": "FL Studio not found on this machine",
                "message": "No FL64.exe in any checked location. Install FL Studio, or set custom_paths.flstudio_exe.",
                "install_step": _FL_INSTALL_STEP, "checked": checked}
    if _process_running(["FL64.exe"]):
        return {"ok": False, "error": "flstudio_open_blocks_render",
                "message": "FL Studio is open right now. An open FL swallows the command-line render (it exits 0 and writes nothing), so nothing was rendered. Save the project, CLOSE FL Studio completely, then run flstudio_export again.",
                "install_step": _FL_INSTALL_STEP}
    if os.name != "nt":
        return {"ok": False, "error": "flstudio_render_windows_only",
                "message": f"Render not run: this gateway is not on Windows. On the tower the same call runs: {exe} /R\"{output}\" /E{fmt} \"{project}\" (FL closed).",
                "install_step": _FL_INSTALL_STEP,
                "command": [exe, f"/R{output}", f"/E{fmt}", project]}
    out_dir = os.path.dirname(output)
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)
    timeout = max(60, min(int(args.get("timeout", 600) or 600), 1800))
    try:
        r = subprocess.run([exe, f"/R{output}", f"/E{fmt}", project],
                           capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        return {"ok": False, "error": "flstudio_render_timeout",
                "message": f"FL Studio did not finish rendering within {timeout}s. Check whether the file appeared anyway, then try again.",
                "install_step": _FL_INSTALL_STEP}
    except Exception as exc:
        return {"ok": False, "error": f"flstudio_render_failed: {exc}",
                "install_step": _FL_INSTALL_STEP}
    rendered = os.path.isfile(output) and os.path.getsize(output) > 0
    result = {"ok": r.returncode == 0 and rendered,
              "returncode": r.returncode, "output": output,
              "output_exists": rendered,
              "size_bytes": os.path.getsize(output) if rendered else 0,
              "log": ((r.stdout or "") + (r.stderr or ""))[-2000:]}
    if not (r.returncode == 0 and rendered):
        result["error"] = (f"FL render exit {r.returncode}; output present: "
                           f"{rendered}. The render may have been swallowed — "
                           "make sure FL Studio was fully closed.")
        result["install_step"] = _FL_INSTALL_STEP
    return result


def _flstudio_dispatch(cfg, name, args):
    suffix = name[len("flstudio_"):]
    if suffix == "program_pattern":
        return _flstudio_program_pattern(cfg, args)
    if suffix == "export":
        return _flstudio_export(cfg, args)
    command = _FL_CMD_MAP.get(suffix)
    if not command:
        return {"ok": False, "error": f"unknown FL Studio tool: {name}",
                "install_step": _FL_INSTALL_STEP}
    wait = int(args.get("wait_seconds", 15) or 15)
    return _flstudio_mailbox_call(cfg, command, args, timeout=wait)


def _flstudio_status(cfg):
    """What was checked: FL exe, FL running, device script + PianoRoll
    script installed, loopMIDI present, mailbox dir. The MIDI-settings
    step (port enabled + Controller type) cannot be checked from here —
    it is listed under still_needs until a tool answers."""
    base = detect_app(cfg, "flstudio")
    sec = cfg.get("flstudio", {})
    script_checks, pr_checks = [], []
    for base_dir in sec.get("user_data_candidates", []):
        cand = os.path.join(expand_win(base_dir), "Settings", "Hardware",
                            "BilletMCPGateway", "device_BilletMCPGateway.py")
        script_checks.append(check_path(cand))
        pr = os.path.join(expand_win(base_dir), "Settings",
                          "Piano roll scripts", "Billet_PianoRoll.pyscript")
        pr_checks.append(check_path(pr))
    script_found = next((c["expanded"] for c in script_checks if c["exists"]), None)
    pr_found = next((c["expanded"] for c in pr_checks if c["exists"]), None)
    loopmidi_checked = [check_path(p) for p in (
        r"C:\Program Files\loopMIDI\loopMIDI.exe",
        r"C:\Program Files (x86)\loopMIDI\loopMIDI.exe",
        r"%LOCALAPPDATA%\Programs\loopMIDI\loopMIDI.exe")]
    loopmidi_found = next((c["expanded"] for c in loopmidi_checked if c["exists"]), None)
    mailbox = _flstudio_mailbox_dir(cfg)
    fl_running = bool(_process_running(["FL64.exe"]))
    loopmidi_running = bool(_process_running(["loopMIDI.exe"]))
    still_needs = []
    if not script_found:
        still_needs.append("Copy device_BilletMCPGateway.py into FL's Settings\\Hardware\\BilletMCPGateway\\ (installer does this with the FL Studio component ticked).")
    if not loopmidi_found:
        still_needs.append("Install loopMIDI (tobias-erichsen.de) — see bridges/flstudio/LOOPMIDI_SETUP.md.")
    if not loopmidi_running:
        still_needs.append("Start loopMIDI and create the 'FL MCP' port (ports only exist while loopMIDI runs).")
    if not fl_running:
        still_needs.append("Open FL Studio.")
    still_needs.append("In FL: Options > MIDI settings — enable the 'FL MCP' port, Controller type BilletMCPGateway (cannot be checked from here; flstudio_project_info answering proves it).")
    return {"ok": True, **base,
            "device_script": {"found": script_found, "checked": script_checks},
            "piano_roll_script": {"found": pr_found, "checked": pr_checks},
            "loopmidi": {"found": loopmidi_found, "checked": loopmidi_checked,
                         "running": loopmidi_running},
            "mailbox": {"path": mailbox, "exists": os.path.isdir(mailbox)},
            "fl_running": fl_running,
            "bridge_files_ok": bool(script_found and pr_found),
            "still_needs": still_needs,
            "setup_step": _APP_SETUP_STEPS["flstudio"],
            "download_url": _APP_DOWNLOADS["flstudio"],
            "fix": ("; ".join(still_needs) if still_needs else ""),
            "note": "Bridge files + loopMIDI + FL running are checked here. Whether the 'FL MCP' port is enabled with Controller type BilletMCPGateway inside FL cannot be checked from the gateway — run flstudio_project_info: if it answers, the whole chain works."}


# ---------------------------------------------------------------- Premiere Pro — real CEP panel dispatch
# v0.5.0 (2026-12-09): the gateway REALLY drives Premiere Pro now.
# Before this, premiere_* tools only reached _bridge_job (wrote a job
# file, returned ok:false) or fell through to a generic "not installed"
# error — the .jsx bridge existed but nothing ever executed it. Now:
#   gateway writes premiere_job.json to the %LOCALAPPDATA% jobs dir (the
#   exact path billet_premiere_bridge.jsx reads) -> the Billet Premiere
#   CEP panel inside Premiere polls that file, runs the bridge with
#   $.evalFile(), reads premiere_result.json -> gateway polls the result
#   (id-matched) and returns the bridge's own answer verbatim.
# No WebSocket, no COM — the panel and the gateway share the jobs dir.
# The panel also writes a heartbeat file so premiere_status can tell
# whether the panel is loaded. Nothing here is claimed live-tested
# until it runs on the tower with Premiere open and the panel loaded.
_PREMIERE_ACTION_MAP = {
    "project_info": "project_info",
    "import_media": "import_media",
    "create_sequence": "create_sequence",
    "insert_clip": "insert_clip",
    "trim_clip": "trim_clip",
    "move_clip": "move_clip",
    "remove_clip": "remove_clip",
    "add_marker": "add_marker",
    "add_effect": "add_effect",
    "add_captions": "add_caption_track",
    "export": "export",
    "run_script": "run_script",
}


def _premiere_job(cfg, action, params, timeout=30):
    """One action through the CEP panel: write the job, wait for the
    result file. Returns the bridge's result dict verbatim."""
    if not (_process_running(["Adobe Premiere Pro.exe"]) or (BP.IS_MAC and BP.running_mac_app("premiere"))):
        return {"ok": False, "error": "premiere_not_running",
                "message": "Premiere Pro is not running, so this action "
                           "was NOT applied. Open Premiere Pro (with the "
                           "Billet Premiere panel loaded) and try again. " + _PREMIERE_INSTALL_STEP,
                "install_step": _PREMIERE_INSTALL_STEP}
    jobs_dir = _adobe_jobs_dir(cfg)
    try:
        os.makedirs(jobs_dir, exist_ok=True)
    except Exception as exc:
        return {"ok": False, "error": f"could not create jobs dir {jobs_dir}: {exc}",
                "install_step": _PREMIERE_INSTALL_STEP}
    job_file = os.path.join(jobs_dir, "premiere_job.json")
    result_file = os.path.join(jobs_dir, "premiere_result.json")
    job_id = str(uuid.uuid4())[:8]
    job = {"id": job_id, "action": action, "params": params or {}}
    try:
        os.remove(result_file)
    except OSError:
        pass
    try:
        tmp = job_file + ".tmp"
        Path(tmp).write_text(json.dumps(job, indent=2), encoding="utf-8")
        os.replace(tmp, job_file)
    except Exception as exc:
        return {"ok": False, "error": f"could not write job file: {exc}",
                "install_step": _PREMIERE_INSTALL_STEP}
    deadline = time.time() + max(1, min(timeout, 300))
    while time.time() < deadline:
        if os.path.isfile(result_file):
            try:
                result = json.loads(Path(result_file).read_text(encoding="utf-8"))
            except Exception:
                time.sleep(0.25)
                continue
            if result.get("id") == job_id:
                try:
                    os.remove(result_file)
                except OSError:
                    pass
                return result
            # Stale result from an older job — keep waiting for ours.
        time.sleep(0.25)
    return {"ok": False, "error": "premiere_bridge_not_responding",
            "message": f"Premiere Pro did not answer within {timeout}s — "
                       "the Billet Premiere panel may not be installed or "
                       "loaded (Window > Extensions > Billet Premiere), or "
                       "Premiere is stuck on a dialog. The action was NOT "
                       "applied.",
            "install_step": _PREMIERE_INSTALL_STEP,
            "job_file": job_file, "action": action}


def _premiere_timeline_edit(cfg, args):
    """premiere_timeline_edit is one tool for insert/overwrite/append/
    trim/move/remove — mapped onto the bridge actions."""
    action = (args.get("action") or "").lower()
    if action in ("insert", "overwrite"):
        params = {k: args[k] for k in ("clip", "mediaPath", "track", "time", "audio") if k in args}
        params["mode"] = action
        return _premiere_job(cfg, "insert_clip", params)
    if action == "append":
        info = _premiere_job(cfg, "project_info", {}, timeout=30)
        if not info.get("ok"):
            return info
        track = int(args.get("track", 0))
        audio = bool(args.get("audio", False))
        end = 0.0
        try:
            active = (info.get("result") or {}).get("activeSequence") or {}
            tracks = active.get("audioTracks" if audio else "videoTracks") or []
            if track < len(tracks):
                for clip in tracks[track].get("clips") or []:
                    if clip.get("end") is not None:
                        end = max(end, float(clip["end"]))
        except Exception:
            end = 0.0
        params = {k: args[k] for k in ("clip", "mediaPath", "audio") if k in args}
        params.update({"track": track, "time": end, "mode": "insert"})
        return _premiere_job(cfg, "insert_clip", params)
    if action == "trim":
        params = {k: args[k] for k in ("track", "clipIndex", "audio") if k in args}
        if "in" in args:
            params["inPoint"] = args["in"]
        if "out" in args:
            params["outPoint"] = args["out"]
        return _premiere_job(cfg, "trim_clip", params)
    if action == "move":
        params = {k: args[k] for k in ("track", "clipIndex", "time", "audio") if k in args}
        return _premiere_job(cfg, "move_clip", params)
    if action == "remove":
        params = {k: args[k] for k in ("track", "clipIndex", "audio") if k in args}
        return _premiere_job(cfg, "remove_clip", params)
    return {"ok": False,
            "error": f"unknown premiere_timeline_edit action {action!r} — use insert | overwrite | append | trim | move | remove.",
            "install_step": _PREMIERE_INSTALL_STEP}


def _premiere_dispatch(cfg, name, args):
    suffix = name[len("premiere_"):]
    if suffix == "timeline_edit":
        return _premiere_timeline_edit(cfg, args)
    if suffix == "run_script":
        script = args.get("script", "")
        if not script:
            return {"ok": False,
                    "error": "premiere_run_script needs script (a .jsx file under the allowlist).",
                    "install_step": _PREMIERE_INSTALL_STEP}
        resolved, err = _adobe_allowlisted_script(cfg, "premiere", script)
        if err:
            return err
        allowed = [expand_win(d) for d in
                   cfg.get("premiere", {}).get("script_allowlist_dirs", [])]
        return _premiere_job(cfg, "run_script",
                             {"script": resolved, "allowedRoots": allowed},
                             timeout=int(args.get("wait_seconds", 60) or 60))
    action = _PREMIERE_ACTION_MAP.get(suffix)
    if not action:
        return {"ok": False, "error": f"unknown Premiere tool: {name}",
                "install_step": _PREMIERE_INSTALL_STEP}
    timeout = 120 if action == "export" else 30
    wait = int(args.get("wait_seconds", timeout) or timeout)
    return _premiere_job(cfg, action, args, timeout=wait)


def _premiere_status(cfg):
    """What was checked: Premiere exe, Premiere running, CEP panel
    installed (manifest + bridge .jsx), panel heartbeat (written by the
    panel every few seconds while it is loaded), jobs dir."""
    base = detect_app(cfg, "premiere")
    sec = cfg.get("premiere", {})
    panel_dir = expand_win(sec.get(
        "panel_dir", "%APPDATA%\\Adobe\\CEP\\extensions\\com.billetaudioworks.premiere"))
    manifest = os.path.join(panel_dir, "CSXS", "manifest.xml")
    panel_jsx = os.path.join(panel_dir, "jsx", "billet_premiere_bridge.jsx")
    manifest_check = check_path(manifest)
    jsx_check = check_path(panel_jsx)
    jobs_dir = _adobe_jobs_dir(cfg)
    hb_file = os.path.join(jobs_dir, "premiere_panel_alive.json")
    panel_alive, hb_age = False, None
    try:
        if os.path.isfile(hb_file):
            hb_age = time.time() - os.path.getmtime(hb_file)
            panel_alive = hb_age < 30
    except Exception:
        panel_alive, hb_age = False, None
    premiere_running = bool(_process_running(["Adobe Premiere Pro.exe"]))
    still_needs = []
    if not manifest_check["exists"]:
        still_needs.append("Install the Billet Premiere CEP panel (installer does this with the Premiere Pro component ticked).")
    if not premiere_running:
        still_needs.append("Open Premiere Pro.")
    if manifest_check["exists"] and not panel_alive:
        still_needs.append("Open the panel in Premiere: Window > Extensions > Billet Premiere (the panel writes a heartbeat when it is loaded).")
    if not panel_alive:
        still_needs.append("Set PlayerDebugMode for the unsigned panel (installer sets CSXS.9–CSXS.13) and restart Premiere — see bridges/premiere/CEP_INSTALL.md.")
    return {"ok": True, **base,
            "panel": {"dir": panel_dir,
                      "manifest": manifest_check, "bridge_jsx": jsx_check,
                      "installed": bool(manifest_check["exists"] and jsx_check["exists"])},
            "panel_alive": panel_alive,
            "heartbeat_age_seconds": hb_age,
            "jobs_dir": {"path": jobs_dir, "exists": os.path.isdir(jobs_dir)},
            "premiere_running": premiere_running,
            "still_needs": still_needs,
            "setup_step": _APP_SETUP_STEPS["premiere"],
            "download_url": _APP_DOWNLOADS["premiere"],
            "fix": ("; ".join(still_needs) if still_needs else ""),
            "note": "Panel installed + heartbeat fresh + Premiere running means the chain is up — run premiere_project_info: if it answers, the whole chain works. CEP retires Dec 2029; see bridges/premiere/UXP_MIGRATION.md."}




# ---------------------------------------------------------------- app launch
# YES — Billet MCP Gateway can open/launch ComfyUI, Blender, LUNA and the other
# apps if needed. The gateway runs ON the tower, so it launches the real
# Windows exe it finds by general detection (candidates in config, custom
# path first, never one hard-coded path). Safety, in order:
#   1. If the app is already running (bridge port answers, or its process
#      is in tasklist/pgrep), do NOT start a second copy — return
#      already_running.
#   2. If no exe is found, return ok:false + everything that was checked —
#      never pretend a launch happened.
#   3. Launch detached (no console window held open), log stdout/stderr to
#      the gateway log dir, then health-check: poll the bridge port (if the
#      app has one) for up to wait_seconds. A launch whose process is alive
#      but whose bridge is not answering yet is reported as launched with a
#      warning, not as a failure and not as a success.
#   4. If the process exits immediately, return ok:false with the log tail.
_LAUNCH_DEFAULTS = {
    "blender":  {"process_names": ["blender.exe"], "port": 9877, "args": []},
    "comfyui":  {"process_names": ["ComfyUI.exe", "ComfyUI-Desktop.exe"],
                 "port": 8188, "args": [],
                 "exe_names": ["ComfyUI.exe", "ComfyUI-Desktop.exe", "ComfyUI Launcher.exe"],
                 "main_py": ["ComfyUI-Installs\\ComfyUI\\ComfyUI\\main.py",
                             "ComfyUI\\main.py", "main.py"],
                 "main_py_args": ["--listen", "127.0.0.1", "--port", "8188"]},
    "luna":    {"process_names": ["LUNA.exe"], "port": 8790, "args": []},
    "protools": {"process_names": ["ProTools.exe"], "port": 31416, "args": []},
    "ableton": {"process_names": ["Ableton Live 12 Suite.exe", "Ableton Live 11 Suite.exe"],
                "port": 9878, "args": []},
    "flstudio": {"process_names": ["FL64.exe"], "port": None, "args": []},
    "aftereffects": {"process_names": ["AfterFX.exe"], "port": None, "args": []},
    "premiere": {"process_names": ["Adobe Premiere Pro.exe"], "port": None, "args": []},
    "photoshop": {"process_names": ["Photoshop.exe"], "port": None, "args": []},
    "obs": {"process_names": ["obs64.exe"], "port": 4455, "args": []},
    "spotify": {"process_names": ["Spotify.exe"], "port": None, "args": []},
    "studio": {"process_names": ["Resolve.exe"], "port": 8000, "args": []},
    # v0.6.7: Ollama had NO launch spec at all — _general_find only
    # checks PATH for names in the launch spec's exe_names, so with no
    # spec the PATH check never ran and app_launch said "exe not
    # found" for an Ollama that ollama_status finds fine via
    # shutil.which. `serve` starts the 127.0.0.1:11434 API; the env
    # (OLLAMA_MODELS, set in _app_launch from config) makes it serve
    # the already-downloaded models instead of the default dir.
    "ollama": {"process_names": ["ollama.exe", "Ollama.exe"], "port": 11434,
               "args": ["serve"], "exe_names": ["ollama.exe", "Ollama.exe"]},
    # Mac only (v0.7.0): launch / status, no bridge of their own.
    "logic": {"process_names": ["Logic Pro", "Logic Pro X"], "port": None, "args": []},
    "garageband": {"process_names": ["GarageBand"], "port": None, "args": []},
    "finalcut": {"process_names": ["Final Cut Pro"], "port": None, "args": []},
}
if BP.IS_MAC:
    # On a Mac, `ollama serve` needs the ollama command (Ollama.app puts it on the PATH).
    _LAUNCH_DEFAULTS["ollama"]["exe_names"] = ["ollama"]


def _process_running(names):
    """Best-effort process check: tasklist on Windows, pgrep elsewhere."""
    for name in names or []:
        try:
            if os.name == "nt":
                out = subprocess.run(["tasklist", "/FI", f"IMAGENAME eq {name}",
                                      "/NH"], capture_output=True, text=True, timeout=10)
                if name.lower() in out.stdout.lower():
                    return name
            else:
                # Exact process name only (-x, ".exe" stripped): -f would
                # match any cmdline merely mentioning the name.
                base = name[:-4] if name.lower().endswith(".exe") else name
                out = subprocess.run(["pgrep", "-x", base], capture_output=True,
                                     text=True, timeout=5)
                if out.stdout.strip():
                    return name
        except Exception:
            continue
    return None


def _find_app_exe(cfg, key):
    """General detection for a launchable exe — custom path, config
    candidates, every drive, folder globs, registry, Start Menu, PATH.
    Returns (exe, checked, spec)."""
    sec = cfg.get(key, {})
    spec = dict(_LAUNCH_DEFAULTS.get(key, {}))
    spec.update(sec.get("launch", {}) or {})
    found, checked, _extra = _general_find(cfg, key)
    return found, checked, spec


def _find_comfyui_launch(cfg):
    """ComfyUI Desktop is a folder, not a single exe path: look for a
    launcher exe inside the install dir, else main.py to run with Python."""
    c = cfg.get("comfyui", {})
    spec = dict(_LAUNCH_DEFAULTS.get("comfyui", {}))
    spec.update(c.get("launch", {}) or {})
    det = detect_comfyui(cfg)
    checked, found = list(det.get("checked", [])), None
    install = det.get("found")
    if BP.IS_MAC:
        app, app_checked = BP.find_mac_app("comfyui")
        checked.extend({"checked": c, "expanded": c, "exists": False} for c in app_checked)
        if app:
            return ("app", app), checked, spec, app
    if install:
        for name in spec.get("exe_names", []):
            cand = os.path.join(install, name)
            checked.append({"checked": cand, "expanded": cand,
                            "exists": os.path.isfile(cand)})
            if found is None and os.path.isfile(cand):
                found = ("exe", cand)
        if found is None:
            for rel in spec.get("main_py", []):
                cand = os.path.join(install, rel)
                checked.append({"checked": cand, "expanded": cand,
                                "exists": os.path.isfile(cand)})
                if os.path.isfile(cand):
                    found = ("main.py", cand)
                    break
    return found, checked, spec, install


def _launch_admin(argv, log_path):
    """Launch argv as administrator on Windows (UAC prompt via
    PowerShell Start-Process -Verb RunAs). Returns (ok, detail)."""
    if os.name != "nt":
        return False, "run-as-admin is only available on the Windows tower."
    # Every value goes in as a single-quoted PowerShell literal, so
    # nothing a caller sends can end the string and add a command.
    # Each argument is wrapped in double quotes for the target app
    # (check_launch_args has already refused any that contain one).
    ps = "Start-Process -FilePath " + _ps_quote(argv[0])
    if len(argv) > 1:
        ps += " -ArgumentList @(" + ",".join(
            _ps_quote('"' + a + '"') for a in argv[1:]) + ")"
    ps += " -Verb RunAs -PassThru"
    try:
        proc = subprocess.run(["powershell.exe", "-NoProfile", "-Command", ps],
                              capture_output=True, text=True, timeout=120)
    except Exception as exc:
        return False, f"admin launch failed: {exc}"
    try:
        Path(log_path).write_bytes(
            ((proc.stdout or "") + (proc.stderr or "")).encode(errors="replace"))
    except Exception:
        pass
    if proc.returncode == 0:
        return True, "started as admin (UAC prompt accepted)."
    return False, (f"admin launch exit {proc.returncode}: "
                   f"{(proc.stderr or proc.stdout or '').strip()[-500:]}")


def launch_app(cfg, key, extra_args=None, wait_seconds=120, as_admin=False):
    """Launch one Billet MCP Gateway app if it is not already running.

    Slow starts (issue 4): default wait is now 120s (was 30s — Photoshop
    and OBS timed out at 30s on the tower and looked like failures).
    The health check polls the bridge port every 2s AND watches the
    process: a process that is alive but whose bridge is not answering
    yet is reported as launched / still_starting, never as a failure.
    Elevation (issue 3): WinError 740 is detected plainly and reported
    as elevation_required with the admin retry path, never a crash.
    Not installed (issue 5): a warning + official download link, never
    a failed install and never a fake launch."""
    key = (key or "").lower()
    extra_args, _arg_err = check_launch_args(cfg, extra_args)
    if _arg_err:
        return {"ok": False, "app": key, "error": "launch_args_refused",
                "message": _arg_err}
    if key not in cfg and key not in _LAUNCH_DEFAULTS:
        return {"ok": False, "error": f"unknown app: {key!r}. Known apps: "
                f"{sorted(set(cfg) | set(_LAUNCH_DEFAULTS))}"}
    log_dir = expand_win(cfg.get("gateway", {}).get("log_dir", "")) or str(DATA / "logs")
    try:
        os.makedirs(log_dir, exist_ok=True)
    except Exception:
        log_dir = str(DATA / "logs")
        os.makedirs(log_dir, exist_ok=True)
    if key == "comfyui":
        found, checked, spec, install = _find_comfyui_launch(cfg)
        port = spec.get("port", 8188)
    else:
        found, checked, spec = _find_app_exe(cfg, key)
        port = spec.get("port")
        if port is None:
            port = (cfg.get(key, {}).get("websocket_port")
                    or cfg.get(key, {}).get("bridge_port")
                    or cfg.get(key, {}).get("ptsl_port")
                    or _APP_PORTS.get(key))
    # 1. Already running? Bridge port first, then process name.
    if port and _port_up(port, timeout=2):
        return {"ok": True, "app": key, "already_running": True,
                "how": f"bridge port {port} already answering — no second copy started."}
    running = _process_running(spec.get("process_names", []))
    if not running and BP.IS_MAC and key != "comfyui":
        _mf, _ = BP.find_mac_app(key)
        if _mf and BP.mac_app_running(_mf):
            running = os.path.basename(_mf)
    if running:
        return {"ok": True, "app": key, "already_running": True,
                "how": f"process {running} already running — no second copy started.",
                "note": "Its bridge port is not answering yet; give the app a moment to finish starting, or check it in the app itself."}
    # 2. Find something to launch.
    download_url = _APP_DOWNLOADS.get(key, "")
    setup_step = (cfg.get(key, {}).get("setup_step")
                  if isinstance(cfg.get(key), dict) else None) \
        or _APP_SETUP_STEPS.get(key, "")
    if key == "comfyui":
        if found is None:
            return {"ok": False, "app": key, "error": "ComfyUI not found — nothing launched.",
                    "checked": checked, "download_url": download_url,
                    "setup_step": setup_step,
                    "install_warning": ("ComfyUI is not installed — this is "
                        "a warning, not a failed install. Download it from "
                        f"{download_url} . The rest of Billet MCP Gateway keeps working."),
                    "note": "Install Comfy Desktop, or set custom_paths.comfyui_dir in billet_mcp_config.json. The smart installer can download it."}
        kind, target = found
        if kind == "app":
            argv = BP.mac_launch_argv(target, list(extra_args or []))
        elif kind == "exe":
            argv = [target] + list(extra_args or []) + list(spec.get("args", []))
        else:
            py = sys.executable
            argv = [py, target] + list(spec.get("main_py_args", [])) + list(extra_args or [])
        exe_label = target
    else:
        if found is None:
            if BP.IS_MAC and key in ("aftereffects", "photoshop", "premiere"):
                note = ("Adobe apps are NEVER auto-downloaded — install it from Creative Cloud: "
                        + download_url + " , then try again.")
            elif BP.IS_MAC:
                note = ("Install it from " + download_url + " (into Applications), then try again. "
                        "An app in another folder: set custom_paths." + key + "_exe to its .app in "
                        "billet_mcp_config.json.")
            elif key in ("aftereffects", "photoshop", "premiere"):
                note = ("Set custom_paths." + key + "_exe in billet_mcp_config.json. "
                        "Adobe apps are NEVER auto-downloaded — install from Creative Cloud: "
                        + download_url)
            else:
                note = ("Set custom_paths." + key + "_exe in billet_mcp_config.json, "
                        "or let the smart installer download the app from "
                        + download_url)
            return {"ok": False, "app": key, "error": f"{key} {'app' if BP.IS_MAC else 'exe'} not found — nothing launched.",
                    "checked": checked, "note": note,
                    "download_url": download_url, "setup_step": setup_step,
                    "install_warning": (f"{key} is not installed — this is a "
                        "warning, not a failed install. Download it from "
                        f"{download_url} and install it, then try again. "
                        "The rest of Billet MCP Gateway keeps working.")}
        exe_label = found
        if str(found).endswith(".app"):
            argv = BP.mac_launch_argv(found, list(extra_args or []) + list(spec.get("args", [])))
        else:
            argv = [found] + list(extra_args or []) + list(spec.get("args", []))
    # 3. Launch detached, log to a file.
    log_path = os.path.join(log_dir, f"launch-{key}-{int(time.time())}.log")
    if as_admin:
        ok, detail = _launch_admin(argv, log_path)
        if not ok:
            return {"ok": False, "app": key, "error": "elevation_required",
                    "message": f"{key} could not be started as admin: {detail}",
                    "fix": ("Right-click the app and choose 'Run as "
                            "administrator', or use the tray: Launch app as "
                            "admin. If the UAC prompt was declined, accept "
                            "it next time."),
                    "exe": exe_label, "checked": checked, "log": log_path}
        # Admin launch hands the process to Windows — no pid to poll.
        # Report launched + still_starting and let *_status verify.
        return {"ok": True, "app": key, "launched": True, "as_admin": True,
                "exe": exe_label, "log": log_path, "bridge_port": port,
                "status": "still_starting",
                "warning": (f"Started as admin ({detail}). The process is "
                            f"handed to Windows, so the gateway cannot poll "
                            f"its pid — re-check with {key}_status in a few "
                            "seconds; a bridge port that is not answering "
                            "yet means it is still starting, not failed.")}
    try:
        logf = open(log_path, "ab")
    except Exception:
        log_path = str(DATA / f"launch-{key}.log")
        logf = open(log_path, "ab")
    # v0.6.7: Ollama must serve the already-downloaded models. A bare
    # `ollama serve` defaults to %USERPROFILE%\.ollama\models and
    # would see none of them; point it at the first existing models
    # dir from config (Fast's tower: C:\Rap Tyght\AI\.ollama\models).
    launch_env = None
    if key == "ollama":
        for _d in (cfg.get("ollama", {}) or {}).get(
                "models_dir_candidates", []) or []:
            _p = expand_win(_d)
            if os.path.isdir(_p):
                launch_env = dict(os.environ)
                launch_env["OLLAMA_MODELS"] = _p
                break
    kwargs = {"stdin": subprocess.DEVNULL, "stdout": logf, "stderr": logf,
              "close_fds": True}
    if launch_env is not None:
        kwargs["env"] = launch_env
    if os.name == "nt":
        kwargs["creationflags"] = (subprocess.DETACHED_PROCESS
                                   | subprocess.CREATE_NEW_PROCESS_GROUP)
    else:
        kwargs["start_new_session"] = True
    try:
        proc = subprocess.Popen(argv, **kwargs)
    except Exception as exc:
        msg = str(exc)
        if "740" in msg or "elevation" in msg.lower() or "requires elevation" in msg.lower():
            try:
                Path(log_path).write_text(
                    f"elevation_required launching {exe_label}: {msg}\n",
                    encoding="utf-8")
            except Exception:
                pass
            return {"ok": False, "app": key, "error": "elevation_required",
                    "message": (f"{key} needs admin rights to start "
                                f"({msg}). Nothing was launched and nothing "
                                "crashed — this is a plain elevation block."),
                    "fix": ("Retry as admin: app_launch_admin (tool) with "
                            "the same app, or tray: Launch app as admin, or "
                            "right-click the app and choose 'Run as "
                            "administrator'."),
                    "exe": exe_label, "checked": checked, "log": log_path,
                    "setup_step": setup_step}
        return {"ok": False, "app": key, "error": f"launch failed: {exc}",
                "exe": exe_label, "checked": checked, "log": log_path,
                "setup_step": setup_step}
    # 4. Health check — poll, do not give up at 30s. Slow apps
    # (Photoshop, OBS) take longer than a quick timeout to answer.
    waited, port_up = 0.0, False
    deadline = time.time() + max(0, float(wait_seconds or 0))
    start = time.time()
    while time.time() < deadline:
        if proc.poll() is not None:
            break
        if port and _port_up(port, timeout=1):
            port_up = True
            break
        time.sleep(2)
        waited = time.time() - start
    alive = proc.poll() is None
    if not alive:
        tail = ""
        try:
            tail = Path(log_path).read_bytes()[-1000:].decode(errors="replace")
        except Exception:
            pass
        return {"ok": False, "app": key, "error": "app exited during launch.",
                "exe": exe_label, "pid": proc.pid, "log": log_path, "log_tail": tail,
                "setup_step": setup_step}
    result = {"ok": True, "app": key, "launched": True, "exe": exe_label,
              "pid": proc.pid, "log": log_path, "bridge_port": port,
              "bridge_port_up": port_up, "waited_seconds": round(waited, 1)}
    if port and not port_up:
        result["status"] = "still_starting"
        result["warning"] = (f"Process is alive (pid {proc.pid}) after "
                             f"{waited:.0f}s but bridge port {port} is not "
                             "answering yet — the app is still starting, "
                             "not failed. Re-check with "
                             f"{key}_status in a few seconds.")
    elif not port:
        result["status"] = "launched"
        result["note"] = "This app has no localhost bridge port to health-check; the process is alive."
    else:
        result["status"] = "running"
    return result


def _blender_fix_addon(cfg):
    """Run Install-Billet-Blender-Addon.ps1 on the tower and return its
    result. Returns ok False with the plain reason when there is no
    Blender, no script, or the script is not on Windows."""
    import subprocess
    if BP.IS_MAC:
        return _blender_fix_addon_mac(cfg)
    cands = []
    for base in (HERE, Path(expand_win(
            "%LOCALAPPDATA%")) / "Billet Audio Works" / "Billet Pro" / "mcp"):
        cands.append(Path(base) / "Install-Billet-Blender-Addon.ps1")
    script = next((c for c in cands if c.is_file()), None)
    if script is None:
        return {"ok": False, "error": "Install-Billet-Blender-Addon.ps1 "
                "not found (checked: " + "; ".join(str(c) for c in cands) +
                "). Re-run Billet-MCP-Suite-Setup.exe with the Blender "
                "add-on ticked, or run the script from the tray: "
                "Fix Blender add-on."}
    if sys.platform != "win32":
        return {"ok": False, "error": "blender_fix_addon only runs on "
                "the Windows tower (found script: " + str(script) + ")."}
    try:
        proc = subprocess.run(
            ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
             "-File", str(script), "-NonInteractive"],
            capture_output=True, text=True, timeout=300)
    except Exception as exc:
        return {"ok": False, "error": f"could not run the Blender "
                f"add-on installer: {exc}"}
    tail = "\n".join((proc.stdout or "").splitlines()[-20:])
    ok = proc.returncode == 0
    return {"ok": ok, "exit_code": proc.returncode,
            "script": str(script), "log_tail": tail,
            "note": ("Blender add-on installed + enabled + verified. "
                     "Open Blender and the 9877 server starts itself."
                     if ok else
                     "Add-on install did not verify - see log_tail. "
                     "Close Blender completely and run blender_fix_addon "
                     "again, or use the tray Fix Blender add-on button.")}


def _blender_fix_addon_mac(cfg):
    """Mac: copy the add-on and its startup safety net into every Blender version
    folder (~/Library/Application Support/Blender/<x.y>/scripts). The startup script
    enables the add-on and starts its 9877 server the next time Blender opens."""
    import plistlib
    app, checked = BP.find_mac_app("blender")
    root = Path(expand_win("%APPDATA%")) / "Blender"
    versions = set()
    if root.is_dir():
        versions |= {d.name for d in root.iterdir() if d.is_dir() and re.match(r"^\d+\.\d+$", d.name)}
    if app:
        try:
            info = plistlib.loads((Path(app) / "Contents" / "Info.plist").read_bytes())
            m = re.match(r"^(\d+\.\d+)", str(info.get("CFBundleShortVersionString", "")))
            if m:
                versions.add(m.group(1))
        except Exception:
            pass
    if not versions:
        return {"ok": False, "error": "Blender is not installed on this Mac (checked: " + "; ".join(checked) +
                ") and no Blender settings folder exists in " + str(root) + ". Install Blender from "
                + _APP_DOWNLOADS["blender"] + ", open it once, then run blender_fix_addon again."}
    done = []
    for ver in sorted(versions):
        for sub, name in (("addons", "billet_blender_addon.py"), ("startup", "billet_mcp_startup.py")):
            dst = root / ver / "scripts" / sub
            dst.mkdir(parents=True, exist_ok=True)
            shutil.copy2(HERE / name, dst / name)
        done.append(ver)
    return {"ok": True, "installed_for": done, "folder": str(root),
            "note": "Blender add-on copied for Blender " + ", ".join(done) + ". Quit Blender completely and open "
                    "it again: the add-on turns itself on and starts its 9877 server, no clicks needed."}


# ------------------------------------------------- virtual display (v0.6.4)
# VIRTUAL DISPLAY (Fast, 2026-12-10): Remote Control screenshots go
# black when the monitor is off. Default driver is the VirtualDrivers
# Virtual Display Driver (free, MIT, SignPath-signed, Win 10/11) -
# see mcp/bridges/virtual-display/README-Virtual-Display.md for the
# full free-options comparison (USBMMIdd, Parsec VDD, ZakoDisplay /
# SudoVDA, ge9 IddSampleDriver, HDMI dummy plug, and why Windows has
# no built-in virtual monitor).
_VIRTUAL_DISPLAY_DOWNLOAD = ("https://github.com/VirtualDrivers/"
                             "Virtual-Display-Driver/releases")
_VIRTUAL_DISPLAY_SETUP = (
    "Tick the installer component 'Virtual display driver' (OFF by "
    "default) or run virtual_display_fix (tray: Install virtual "
    "display driver). It downloads the official driver-only package, "
    "verifies its SignPath signature, installs it and creates the "
    "Root\\MttVDD device. Fallbacks: Amyuni USBMMIdd "
    "(https://www.amyuni.com/downloads/usbmmidd_v2.zip) or a $4-7 "
    "HDMI / DisplayPort dummy plug - see mcp/bridges/virtual-display/"
    "README-Virtual-Display.md.")
_VIRTUAL_DISPLAY_NAMES = ("MttVDD", "Virtual Display Driver",
                          "IddSampleDriver", "Parsec Virtual",
                          "USB Mobile Monitor", "VDD by MTT")


def detect_virtual_display(cfg):
    """Is a virtual display driver present on the Windows tower?
    Reports every display adapter + monitor Windows lists, and which
    virtual display driver (if any) they belong to. Honest on Linux:
    this can only run on the tower."""
    checked = ["Get-PnpDevice -Class Display",
               "Get-PnpDevice -Class Monitor",
               r"C:\VirtualDisplayDriver\vdd_settings.xml",
               r"C:\IddSampleDriver\option.txt"]
    if sys.platform != "win32":
        return {"ok": False, "present": False,
                "error": "virtual display detection only runs on the "
                         "Windows tower.",
                "checked": checked,
                "download_url": _VIRTUAL_DISPLAY_DOWNLOAD,
                "setup_step": _VIRTUAL_DISPLAY_SETUP,
                "fix": "Run virtual_display_status on the tower. " +
                       _VIRTUAL_DISPLAY_SETUP}
    ps = ("$d = Get-PnpDevice -Class Display -ErrorAction SilentlyContinue "
          "| Select-Object FriendlyName, InstanceId, Status; "
          "$m = Get-PnpDevice -Class Monitor -ErrorAction SilentlyContinue "
          "| Select-Object FriendlyName, InstanceId, Status; "
          "@{ displays = @($d); monitors = @($m); "
          "vdd_settings = (Test-Path 'C:\\VirtualDisplayDriver\\vdd_settings.xml'); "
          "idd_option = (Test-Path 'C:\\IddSampleDriver\\option.txt') } "
          "| ConvertTo-Json -Depth 3 -Compress")
    try:
        proc = subprocess.run(
            ["powershell.exe", "-NoProfile", "-Command", ps],
            capture_output=True, text=True, timeout=30)
        data = json.loads(proc.stdout or "{}")
    except Exception as exc:
        return {"ok": False, "present": False,
                "error": f"could not list display devices: {exc}",
                "checked": checked,
                "download_url": _VIRTUAL_DISPLAY_DOWNLOAD,
                "setup_step": _VIRTUAL_DISPLAY_SETUP,
                "fix": _VIRTUAL_DISPLAY_SETUP}
    displays = data.get("displays") or []
    monitors = data.get("monitors") or []
    if isinstance(displays, dict):
        displays = [displays]
    if isinstance(monitors, dict):
        monitors = [monitors]
    found = []
    for dev in displays:
        text = f"{dev.get('FriendlyName', '')} {dev.get('InstanceId', '')}"
        for name in _VIRTUAL_DISPLAY_NAMES:
            if name.lower() in text.lower():
                found.append({"name": dev.get("FriendlyName", ""),
                              "instance_id": dev.get("InstanceId", ""),
                              "status": dev.get("Status", ""),
                              "driver": name})
                break
    present = bool(found)
    ok_devices = [f for f in found if f.get("status") == "OK"]
    if present and ok_devices:
        fix = ""
    elif present:
        fix = ("A virtual display driver is installed but its device "
               f"reports {found[0].get('status', 'unknown')} - open "
               "Device Manager > Display adapters > Properties for the "
               "error code; a reboot fixes most first-install states. "
               "Or run virtual_display_fix to reinstall it.")
    else:
        fix = ("No virtual display driver found (checked Display "
               "adapters and Monitors). Remote Control screenshots go "
               "black when the monitor is off. " + _VIRTUAL_DISPLAY_SETUP)
    return {"ok": True, "present": present,
            "driver": (ok_devices[0] if ok_devices else
                       (found[0] if found else None)),
            "virtual_displays": found,
            "displays": displays, "monitors": monitors,
            "monitor_count": len(monitors),
            "vdd_settings_file": bool(data.get("vdd_settings")),
            "idd_option_file": bool(data.get("idd_option")),
            "checked": checked,
            "download_url": _VIRTUAL_DISPLAY_DOWNLOAD,
            "setup_step": _VIRTUAL_DISPLAY_SETUP, "fix": fix,
            "install_warning": ("" if present else fix)}


def _virtual_display_fix(cfg):
    """One-click fix: run Install-Billet-Virtual-Display.ps1 on the
    tower. Downloads the official Virtual Display Driver, verifies
    its signature, installs it and verifies the device. Honest on
    Linux / when the script is missing."""
    import subprocess
    cands = []
    for base in (HERE, Path(expand_win(
            "%LOCALAPPDATA%")) / "Billet Audio Works" / "Billet Pro" / "mcp"):
        cands.append(Path(base) / "bridges" / "virtual-display" /
                     "Install-Billet-Virtual-Display.ps1")
    script = next((c for c in cands if c.is_file()), None)
    if script is None:
        return {"ok": False, "error": "Install-Billet-Virtual-Display.ps1 "
                "not found (checked: " + "; ".join(str(c) for c in cands) +
                "). Re-run Billet-MCP-Suite-Setup.exe with the Virtual "
                "display driver ticked, or use the tray: Install virtual "
                "display driver."}
    if sys.platform != "win32":
        return {"ok": False, "error": "virtual_display_fix only runs on "
                "the Windows tower (found script: " + str(script) + ")."}
    try:
        proc = subprocess.run(
            ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
             "-File", str(script), "-NonInteractive"],
            capture_output=True, text=True, timeout=600)
    except Exception as exc:
        return {"ok": False, "error": f"could not run the virtual display "
                f"installer: {exc}"}
    tail = "\n".join((proc.stdout or "").splitlines()[-20:])
    ok = proc.returncode == 0
    return {"ok": ok, "exit_code": proc.returncode,
            "script": str(script), "log_tail": tail,
            "note": ("Virtual display installed + verified. Remote "
                     "Control screenshots now have a display to read "
                     "even with the monitor off."
                     if ok else
                     "Virtual display install did not verify - see "
                     "log_tail. The installer never fails the whole "
                     "install for this; retry from the tray, or install "
                     "by hand from " + _VIRTUAL_DISPLAY_DOWNLOAD)}


# ---------------------------------------------------------------- backends
def blender_call(cfg, action, params=None, timeout=30):
    b = cfg.get("blender", {})
    host, port = b.get("socket_host", "127.0.0.1"), b.get("socket_port", 9877)
    try:
        with socket.create_connection((host, port), timeout=5) as s:
            s.sendall((json.dumps({"action": action,
                                   "params": params or {}}) + "\n").encode())
            s.settimeout(timeout)
            buf = b""
            while True:
                chunk = s.recv(65536)
                if not chunk:
                    break
                buf += chunk
                if buf.endswith(b"\n"):
                    break
            return json.loads(buf.decode() or "{}")
    except Exception as exc:
        return {"ok": False, "error": f"blender addon not reachable "
                f"({host}:{port}): {exc}. Open Blender - the add-on server "
                "auto-starts on open since add-on v0.3.0 - or run "
                "blender_fix_addon (tray: Fix Blender add-on) to install "
                "and enable it for every Blender found, with no manual "
                "steps. Headless mode is the fallback."}


def comfyui_call(cfg, method, path, body=None, timeout=30):
    c = cfg.get("comfyui", {})
    url = f"http://{c.get('host', '127.0.0.1')}:{c.get('port', 8188)}{path}"
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method,
                                 headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            raw = r.read()
            try:
                return {"ok": True, "data": json.loads(raw.decode())}
            except Exception:
                return {"ok": True, "data_bytes": len(raw)}
    except urllib.error.HTTPError as exc:
        return {"ok": False, "error": f"ComfyUI HTTP {exc.code}: "
                f"{exc.read().decode(errors='replace')[:500]}"}
    except Exception as exc:
        return {"ok": False, "error": f"ComfyUI not reachable ({url}): {exc}. "
                "Start ComfyUI (Comfy Desktop) on the tower first."}


# ---------------------------------------------------------------- Ollama
# Local LLM on the tower (v0.6.5) — Ollama 127.0.0.1:11434, no cloud,
# no API key. The gateway talks to the local qwen3-coder:30b model
# silently through Ollama's HTTP API. Qwen Code (the terminal app) is
# a different front end to the same model, for Fast to type to — the
# gateway never drives it by typing on Fast's screen. The ComfyUI
# Qwen-Image models are NOT usable here (diffusion .safetensors, not
# GGUF language models).
def _ollama_client(cfg):
    return _load_bridge_module(
        "billet_ollama_client", "bridges/ollama/ollama_client.py")


def _ollama_call(cfg, method, path, body=None, timeout=30):
    mod = _ollama_client(cfg)
    if mod is None:
        return {"ok": False, "error": "Ollama bridge module missing "
                "(bridges/ollama/ollama_client.py). Reinstall the gateway."}
    return mod.ollama_call(cfg, method, path, body, timeout)


def detect_ollama(cfg):
    o = cfg.get("ollama", {})
    checked = []
    # General detection: exe candidates, PATH, running process, API,
    # models dirs — never one hard-coded path.
    exe = shutil.which("ollama")
    cands = list(o.get("exe_candidates", []))
    found_exe = exe or ""
    for c in cands:
        p = expand_win(c)
        checked.append(f"exe candidate: {c}")
        if os.path.isfile(p):
            found_exe = p
            break
    if exe:
        checked.append("PATH: ollama on PATH")
    running = _process_running(["ollama.exe", "Ollama.exe"])
    checked.append("process: ollama.exe")
    models_dirs = []
    for d in o.get("models_dir_candidates", []):
        p = expand_win(d)
        checked.append(f"models dir: {d}")
        if os.path.isdir(p):
            models_dirs.append(p)
    mod = _ollama_client(cfg)
    api = mod.ollama_status(cfg) if mod is not None else {
        "ok": False, "error": "Ollama bridge module missing."}
    found = bool(found_exe or models_dirs or api.get("ok"))
    return {"found": found, "exe": found_exe,
            "running": bool(api.get("running")) or running,
            "api_up": bool(api.get("ok")),
            "models": api.get("models", []),
            "loaded": api.get("loaded", []),
            "default_model": api.get("default_model",
                                     o.get("default_model",
                                           "qwen3-coder:30b")),
            "models_dirs": models_dirs,
            "checked": checked,
            "download_url": _APP_DOWNLOADS["ollama"],
            "setup_step": o.get("setup_step",
                                _APP_SETUP_STEPS["ollama"]),
            "note": "Local only — no cloud, no API key. First reply "
                    "after idle can take minutes while the 17 GB model "
                    "loads; default ollama_chat timeout is 600s.",
            **({} if api.get("ok") else
               {"error": api.get("error", "Ollama is not running.")})}


def _ollama_review_file(cfg, args):
    mod = _ollama_client(cfg)
    if mod is None:
        return {"ok": False, "error": "Ollama bridge module missing "
                "(bridges/ollama/ollama_client.py). Reinstall the gateway."}
    code = args.get("code", "")
    filename = args.get("file", "")
    if filename and not code:
        # Same allowlist rule as blender_run_script: only files under
        # the allowlisted dirs — the point is reviewing Billet source,
        # never an arbitrary path on the tower.
        allowed = [expand_win(d) for d in
                   cfg.get("blender", {}).get("script_allowlist_dirs", [])]
        allowed.append(str(HERE))
        lib = expand_win(cfg.get("library", {}).get("root", ""))
        if lib:
            allowed.append(lib)
        resolved = expand_win(filename)
        if not os.path.isabs(resolved):
            for d in allowed:
                cand = os.path.join(d, filename)
                if os.path.isfile(cand):
                    resolved = cand
                    break
        if not os.path.isfile(resolved) or not any(
                os.path.normcase(os.path.abspath(resolved)).startswith(
                    os.path.normcase(os.path.abspath(d)))
                for d in allowed):
            return {"ok": False, "error": f"file '{filename}' is not "
                    "under the allowlist. Review Billet source in the "
                    f"3D Library, the Billet scripts dir, or the gateway "
                    f"dir — never an arbitrary path. Allowlist: {allowed}"}
        try:
            code = Path(resolved).read_text(errors="replace")
        except Exception as exc:
            return {"ok": False, "error": f"could not read '{filename}': {exc}"}
        filename = resolved
    return mod.ollama_review_code(cfg, code, filename,
                                  model=args.get("model"),
                                  timeout=args.get("timeout"))


# v1.3.5 BRIDGE PORT: the Billet MCP Suite bridge port is configurable
# (default 8000). The installer / tray save it to the registry and to
# bridge-port.txt in %LOCALAPPDATA%\Billet Audio Works\Billet Pro.
# The gateway reads it at runtime so resolve_passthrough always dials
# the port the bridge is actually on. Priority: bridge-port.txt, then
# the registry, then studio.port in billet_mcp_config.json. An invalid
# or reserved stored value is warned about and the config port is used.
# ------------------------------------------------------------------
# File copy + background activity (v0.6.6) — the "real fix" for silent
# tower work. Before this, the only way to get a file onto the tower was
# typing base64 into a visible PowerShell window via Remote Control.
# billet_write_file does the same job through the gateway itself: the
# caller sends the file as text or base64, the gateway writes it only
# under an allowlisted Billet dir, verifies the SHA-256 when one is
# given, and logs the copy. It can never write an arbitrary path, never
# runs a shell, and never executes what it writes.
# ------------------------------------------------------------------
_FILE_WRITE_MAX_BYTES = 10 * 1024 * 1024  # 10 MB per file, hard cap
_FILE_WRITE_LOG = DATA / "logs" / "file-copies.log"

_ACTIVITY = {"jobs": {}, "recent": []}
_ACTIVITY_LOCK = threading.Lock()
_LONG_TOOLS = {
    "blender_run_script", "blender_render", "blender_render_animation",
    "blender_export", "blender_fix_addon", "ollama_chat", "ollama_generate",
    "ollama_review_code", "billet_write_file", "comfyui_queue_prompt",
    "comfyui_queue_zimage", "comfyui_queue_qwen", "ffmpeg_transcode",
    "ffmpeg_convert", "ffmpeg_extract_audio", "app_launch",
    "app_launch_admin", "virtual_display_fix", "blender_launch",
    "comfyui_launch",
}


def _activity_file():
    return DATA / "activity.json"


def _activity_write():
    snap = _activity_snapshot()
    tmp = DATA / "activity.json.tmp"
    try:
        tmp.write_text(json.dumps(snap, indent=2))
        os.replace(tmp, _activity_file())
    except Exception:
        pass  # activity is best-effort; a failed write never fails a job


def _activity_snapshot():
    with _ACTIVITY_LOCK:
        jobs = [dict(j) for j in _ACTIVITY["jobs"].values()]
        recent = [dict(r) for r in _ACTIVITY["recent"][-10:]]
    now = time.time()
    return {"ok": True, "version": VERSION, "busy": bool(jobs),
            "jobs": jobs, "recent": recent,
            "updated": time.strftime("%Y-%m-%dT%H:%M:%S", time.localtime(now)),
            "note": "busy = a gateway job is running right now. The tray "
                    "icon lights up while busy; the floating tachometer "
                    "shows the first job's label."}


def _activity_start(tool, summary=""):
    job = {"id": uuid.uuid4().hex[:12], "tool": tool,
           "summary": (summary or tool)[:200],
           "started": time.time(),
           "started_text": time.strftime("%H:%M:%S", time.localtime()),
           "long_running": tool in _LONG_TOOLS}
    with _ACTIVITY_LOCK:
        _ACTIVITY["jobs"][job["id"]] = job
    _activity_write()
    return job["id"]


def _activity_finish(job_id, ok):
    with _ACTIVITY_LOCK:
        job = _ACTIVITY["jobs"].pop(job_id, None)
        if job is not None:
            job = dict(job)
            job["ok"] = bool(ok)
            job["seconds"] = round(time.time() - job["started"], 1)
            del job["started"]
            _ACTIVITY["recent"].append(job)
            _ACTIVITY["recent"] = _ACTIVITY["recent"][-10:]
    _activity_write()


def _file_write_roots(cfg):
    """Allowlisted write roots. Same rule as the script allowlist, plus
    the Billet data tree and the gateway's own dir — never an arbitrary
    path, never a system dir, never another user's folder."""
    roots = [expand_win(d) for d in
             cfg.get("blender", {}).get("script_allowlist_dirs", [])]
    lib = expand_win(cfg.get("library", {}).get("root", ""))
    if lib:
        roots.append(lib)
    alt = expand_win(cfg.get("library", {}).get("alt_root", ""))
    if alt:
        roots.append(alt)
    local = os.environ.get("LOCALAPPDATA", "")
    if local and not BP.IS_MAC:
        roots.append(os.path.join(local, "Billet Audio Works"))
    if BP.IS_MAC:
        roots.append(str(BP.billet_dir()))
    roots.append(os.path.join(expand_win(r"C:\Rap Tyght\AI"),
                              "Billet-Review"))
    # v0.6.8: the gateway's own folder is NOT a write root. A caller
    # that can rewrite billet_mcp_server.py owns the tower.
    out = []
    for r in roots:
        if r and r not in out:
            out.append(r)
    return out


def _file_write(cfg, args):
    path = args.get("path", "") or ""
    content = args.get("content")
    content_b64 = args.get("content_b64")
    want_sha = (args.get("sha256", "") or "").lower()
    overwrite = args.get("overwrite") is True
    if not path:
        return {"ok": False,
                "error": "billet_write_file needs path (where to write it, "
                         "under the allowlist) and content or content_b64."}
    if content is None and content_b64 is None:
        return {"ok": False,
                "error": "billet_write_file needs content (text) or "
                         "content_b64 (base64) — nothing to write."}
    try:
        if content_b64 is not None:
            data = base64.b64decode(content_b64, validate=True)
        else:
            data = str(content).encode("utf-8")
    except Exception as exc:
        return {"ok": False, "error": f"could not decode content: {exc}"}
    if len(data) > _FILE_WRITE_MAX_BYTES:
        return {"ok": False,
                "error": f"file is {len(data)} bytes — over the "
                         f"{_FILE_WRITE_MAX_BYTES} byte cap. Split it or "
                         "install it with the installer instead."}
    roots = _file_write_roots(cfg)
    target = os.path.abspath(expand_win(path))
    base = os.path.basename(target).lower()
    if base in _PROTECTED_NAMES or path_under(target, HERE) \
            or "token" in base or base.endswith((".pem", ".key")):
        return {"ok": False, "error": "protected_file",
                "message": f"'{path}' is a token, key, config or gateway "
                           "file. billet_write_file never writes those."}
    if base.endswith(_CODE_SUFFIXES) and not _gate_on(cfg, "allow_code_write"):
        return {"ok": False, "error": "code_write_off",
                "message": f"'{path}' is a script or program. Writing code "
                           "to the tower is OFF by default, because a file "
                           "that can be run is the same as running code. "
                           "Fast can set BILLET_MCP_ALLOW_CODE_WRITE=1 on "
                           "the tower for a deploy he approved. Data files "
                           "(images, models, text, JSON data) still work."}
    if not any(path_under(target, r) for r in roots):
        return {"ok": False,
                "error": f"path '{path}' is not under the allowlist. Write "
                         f"only into Billet dirs — 3D Library, Billet "
                         f"scripts, Billet Audio Works data or "
                         f"Billet-Review. Allowlist: {roots}"}
    existed = os.path.isfile(target)
    if existed and not overwrite:
        return {"ok": False,
                "error": f"'{path}' already exists — pass overwrite=true "
                         "to replace it (the old file is backed up first)."}
    try:
        os.makedirs(os.path.dirname(target), exist_ok=True)
        if existed:
            bak = target + ".bak"
            try:
                shutil.copyfile(target, bak)
            except Exception:
                bak = ""
        else:
            bak = ""
        tmp = target + ".tmp-billet"
        with open(tmp, "wb") as fh:
            fh.write(data)
        os.replace(tmp, target)
        sha = hashlib.sha256(data).hexdigest()
        if want_sha and want_sha != sha:
            return {"ok": False,
                    "error": f"SHA-256 mismatch after write: got {sha}, "
                             f"expected {want_sha}. The file was written "
                             "but does not match — re-send it."}
        try:
            _FILE_WRITE_LOG.parent.mkdir(parents=True, exist_ok=True)
            with open(_FILE_WRITE_LOG, "a", encoding="utf-8") as fh:
                fh.write("%s billet_write_file path=%s bytes=%d sha256=%s "
                         "overwrite=%s backup=%s\n" % (
                             time.strftime("%Y-%m-%dT%H:%M:%S",
                                           time.localtime()),
                             target, len(data), sha, overwrite, bak))
        except Exception:
            pass
        return {"ok": True, "path": target, "bytes": len(data),
                "sha256": sha, "overwritten": existed, "backup": bak,
                "note": "Written silently through the gateway — no "
                        "PowerShell window, no typing on Fast's screen."}
    except Exception as exc:
        return {"ok": False, "error": f"could not write '{path}': {exc}"}


BRIDGE_PORT_RESERVED = {8001, 8002, 8188, 9877, 9878, 4455, 31416,
                        4718, 8790, 38452, 80, 443}


def get_bridge_port(cfg):
    config_port = cfg.get("studio", {}).get("port", 8000)
    port = None
    try:
        # Path joins, not a backslash string: backslashes are not path
        # separators on Linux, and this must also be testable there.
        raw = (Path(expand_win("%LOCALAPPDATA%")) / "Billet Audio Works"
               / "Billet Pro" / "bridge-port.txt").read_text().strip()
        if raw.isdigit():
            port = int(raw)
    except Exception:
        port = None
    if port is None:
        try:
            import winreg
            with winreg.OpenKey(
                    winreg.HKEY_CURRENT_USER,
                    r"Software\Billet Audio Works\Billet Pro") as key:
                value, _ = winreg.QueryValueEx(key, "BridgePort")
                if str(value).isdigit():
                    port = int(value)
        except Exception:
            port = None
    if port is None:
        return config_port
    if 1024 <= port <= 65535 and port not in BRIDGE_PORT_RESERVED:
        return port
    print(f"WARNING: configured Billet MCP Suite bridge port {port} is invalid "
          f"or reserved - using the config port {config_port} instead.",
          flush=True)
    return config_port


_STUDIO_SESSION = {}          # url -> mcp-session-id (the Resolve server keeps a session per client)


def _studio_post(url, token, body, session=None, timeout=60):
    headers = {"Content-Type": "application/json",
               "Accept": "application/json, text/event-stream",
               "Authorization": f"Bearer {token}"}
    if session:
        headers["mcp-session-id"] = session
    req = urllib.request.Request(url, data=json.dumps(body).encode(), method="POST", headers=headers)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        raw = resp.read().decode(errors="replace")
        return resp.status, resp.headers.get("mcp-session-id"), raw


def _studio_json(raw):
    """A JSON-RPC answer, plain or as server-sent events ('data: {...}')."""
    raw = raw.strip()
    if raw.startswith("{"):
        return json.loads(raw)
    for line in raw.splitlines():
        if line.startswith("data:"):
            try:
                return json.loads(line[5:].strip())
            except Exception:
                continue
    return None


def _studio_session(url, token, timeout, fresh=False):
    if not fresh and _STUDIO_SESSION.get(url):
        return _STUDIO_SESSION[url]
    init = {"jsonrpc": "2.0", "id": str(uuid.uuid4()), "method": "initialize",
            "params": {"protocolVersion": "2025-03-26", "capabilities": {},
                       "clientInfo": {"name": "BilletMCPGateway", "version": VERSION}}}
    _st, sid, _raw = _studio_post(url, token, init, timeout=timeout)
    if sid:
        try:
            _studio_post(url, token, {"jsonrpc": "2.0", "method": "notifications/initialized"},
                         session=sid, timeout=timeout)
        except Exception:
            pass
    _STUDIO_SESSION[url] = sid
    return sid


def _studio_live_token(port):
    """The token the running Studio bridge is actually using: it records it (with its port)
    in its own private state file. Read only to call that bridge; never printed or logged."""
    d = os.environ.get("DAVINCI_RESOLVE_MCP_STATE_DIR") or os.path.join(os.path.expanduser("~"), ".davinci-resolve-mcp")
    try:
        st = json.loads(Path(d, "mcp_transport.json").read_text(encoding="utf-8"))
        if int(st.get("port") or 0) == int(port):
            return str(st.get("token") or "").strip()
    except Exception:
        pass
    return ""


def _studio_tokens(r):
    toks = [os.environ.get(r.get("token_env", "DAVINCI_MCP_TOKEN"), "")]
    tf = expand_win(r.get("token_file", ""))
    try:
        toks.append(Path(tf).read_text().strip() if tf else "")
    except Exception:
        pass
    toks.append(_studio_live_token(r.get("port", 8000)))
    out = []
    for t in toks:
        t = (t or "").strip()
        if t and t not in out:
            out.append(t)
    return out or [""]


def _studio_call(url, token, body, timeout):
    # The Studio bridge (streamable HTTP) wants an MCP session first; one is opened
    # and kept, and opened again if the bridge restarted and forgot it.
    for attempt in (0, 1):
        sid = _studio_session(url, token, timeout, fresh=attempt == 1)
        try:
            status, _sid, raw = _studio_post(url, token, body, session=sid, timeout=timeout)
        except urllib.error.HTTPError as exc:
            if exc.code in (400, 404) and attempt == 0:
                continue
            raise
        msg = _studio_json(raw)
        out = {"ok": True, "status": status, "data": raw[:4000]}
        if isinstance(msg, dict):
            if "error" in msg:
                out.update(ok=False, error=msg["error"].get("message") if isinstance(msg["error"], dict) else msg["error"])
            else:
                res = msg.get("result") or {}
                out["result"] = res
                if res.get("isError"):
                    out["ok"] = False
        return out


def resolve_passthrough(cfg, tool, arguments, timeout=60):
    r = dict(cfg.get("studio", {}))
    r["port"] = get_bridge_port(cfg)
    url = f"http://{r.get('host', '127.0.0.1')}:{r.get('port', 8000)}" \
          f"{r.get('mcp_path', '/mcp')}"
    body = {"jsonrpc": "2.0", "id": str(uuid.uuid4()), "method": "tools/call",
            "params": {"name": tool, "arguments": arguments}}
    try:
        # The configured token first, then the one the running bridge recorded for
        # itself (a bridge started with its own token refuses the configured one).
        last = None
        for token in _studio_tokens(r):
            try:
                return _studio_call(url, token, body, timeout)
            except urllib.error.HTTPError as exc:
                last = exc
                _STUDIO_SESSION.pop(url, None)
                if exc.code == 401:
                    continue
                raise
        raise last
    except Exception as exc:
        return {"ok": False, "error": f"Billet MCP Suite passthrough failed "
                f"({url}): {exc}. Is the Studio bridge running on port "
                f"{r.get('port', 8000)}? (Default 8000 - the tray status window "
                f"shows the current bridge port.)"}


# ---------------------------------------------------------------- remote
# Billet MCP Suite Remote Control (port 8002) proxy. Default OFF.
# On/off works for BOTH Fast and Muse: Fast turns it on/off locally
# (tray / Start Menu / Kill Switch); Muse turns it OFF any time via
# remote_stop (POST /api/shutdown) and ON via remote_start while this
# gateway is up. Chicken-and-egg: if this gateway is down too, Muse
# cannot turn Remote Control on from nothing - Fast must turn it on
# locally. A call while it is off is an honest ok:false.
def _remote_call(cfg, method, path, body=None, timeout=30, raw=False):
    r = cfg.get("remote", {})
    port = r.get("port", 8002)
    url = "http://127.0.0.1:%d%s" % (port, path)
    token, _source = load_token(cfg)
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers={
        "Content-Type": "application/json",
        "Authorization": "Bearer %s" % token})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            payload = resp.read()
            if raw:
                return {"ok": True, "status": resp.status, "bytes": payload}
            return json.loads(payload.decode() or "{}")
    except urllib.error.HTTPError as exc:
        try:
            return json.loads(exc.read().decode() or "{}")
        except Exception:
            return {"ok": False, "error": "Remote Control HTTP %d" % exc.code}
    except Exception as exc:
        return {"ok": False,
                "error": "Billet MCP Suite Remote Control is not running "
                "(port %d): %s. Start it with %s, then try again."
                % (port, exc, "the Billet menu (Remote Control: On) or remote_start" if BP.IS_MAC
                   else "mcp\\remote\\Start-Billet-MCP-Remote.ps1, or the tray toggle")}


def _remote_start(cfg):
    """Muse turns Remote Control ON (only works while this gateway is up)."""
    res = _remote_call(cfg, "POST", "/api/status", {})
    if res.get("ok"):
        return {"ok": True, "already_on": True,
                "note": "Billet MCP Suite Remote Control is already running."}
    if BP.IS_MAC:
        return _remote_start_mac(cfg)
    if os.name != "nt":
        return {"ok": False, "error": "remote_start needs Windows - "
                "the gateway is not running on the tower"}
    ps = shutil.which("powershell.exe") or shutil.which("powershell")
    if not ps:
        return {"ok": False, "error": "powershell_not_found"}
    script = HERE / "remote" / "Start-Billet-MCP-Remote.ps1"
    if not script.is_file():
        return {"ok": False, "error": "Start-Billet-MCP-Remote.ps1 not found"}
    try:
        subprocess.run([ps, "-NoProfile", "-ExecutionPolicy", "Bypass",
                        "-File", str(script), "-By", "Muse",
                        "-NonInteractive"],
                       capture_output=True, text=True, timeout=90)
    except subprocess.TimeoutExpired:
        pass
    except Exception as exc:
        return {"ok": False, "error": "remote_start failed: %s" % exc}
    for _ in range(10):
        time.sleep(2)
        res = _remote_call(cfg, "POST", "/api/status", {})
        if res.get("ok"):
            return {"ok": True, "started_by": "Muse", "via": "gateway",
                    "note": "Billet MCP Suite Remote Control is now ON. "
                    "Turn it off with remote_stop, the tray, or Kill Switch."}
    return {"ok": False, "error": "remote_start ran but Remote Control "
            "did not answer on port 8002 after 20 seconds - check "
            "remote-server-err.log on the tower"}


def _remote_start_mac(cfg):
    """Mac: start Remote Control with the same Billet app, hidden, with the gateway's token."""
    token, _src = load_token(cfg)
    env = dict(os.environ, BILLET_MCP_TOKEN=token)
    logs = DATA / "logs"
    logs.mkdir(parents=True, exist_ok=True)
    port = cfg.get("remote", {}).get("port", 8002)
    argv = BP.child_command("remote") + ["--host", "0.0.0.0", "--port", str(port), "--by", "Muse", "--via", "gateway"]
    try:
        with open(logs / "remote-server-out.log", "ab") as out, open(logs / "remote-server-err.log", "ab") as err:
            subprocess.Popen(argv, env=env, stdin=subprocess.DEVNULL, stdout=out, stderr=err,
                             start_new_session=True, close_fds=True)
    except Exception as exc:
        return {"ok": False, "error": "remote_start failed: %s" % exc}
    for _ in range(20):
        time.sleep(1)
        res = _remote_call(cfg, "POST", "/api/status", {})
        if res.get("ok"):
            return {"ok": True, "started_by": "Muse", "via": "gateway",
                    "note": "Billet Remote Control is now ON. Turn it off with remote_stop or the Billet menu."}
    return {"ok": False, "error": "remote_start ran but Remote Control did not answer on port %d after 20 seconds "
            "- see remote-server-err.log in %s" % (port, logs)}


def _remote_dispatch(cfg, name, args):
    if name == "remote_start":
        return _remote_start(cfg)
    if name == "remote_stop":
        res = _remote_call(cfg, "POST", "/api/shutdown", {"by": "Muse"})
        if res.get("ok"):
            return res
        return {"ok": False, "already_off": True,
                "error": "Billet MCP Suite Remote Control is not running "
                "(nothing to stop). Turn it on locally, or with "
                "remote_start while the gateway is up.",
                "detail": res.get("error", "")}
    if name == "remote_status":
        return _remote_call(cfg, "POST", "/api/status", {})
    if name == "remote_screenshot":
        res = _remote_call(cfg, "GET", "/screen.jpg", timeout=30, raw=True)
        if not res.get("ok"):
            return res
        data = res["bytes"]
        logdir = expand_win(cfg.get("gateway", {}).get(
            "log_dir", r"%LOCALAPPDATA%\Billet Audio Works\MCP\logs"))
        try:
            Path(logdir).mkdir(parents=True, exist_ok=True)
        except Exception:
            logdir = str(DATA / "logs")
            Path(logdir).mkdir(parents=True, exist_ok=True)
        out = os.path.join(logdir, "remote-screen-%d.jpg" % int(time.time()))
        Path(out).write_bytes(data)
        return {"ok": True, "saved": out, "bytes": len(data),
                "note": "Near-live still, not video. Open the saved JPEG "
                "on the tower to see the screen, or fetch /screen.jpg "
                "again for the next frame."}
    if name == "remote_click":
        return _remote_call(cfg, "POST", "/api/click",
                            {"x": args.get("x"), "y": args.get("y")})
    if name == "remote_click_button":
        return _remote_call(cfg, "POST", "/api/click_button",
                            {"window": args.get("window", ""),
                             "name": args.get("name", ""),
                             "timeout": args.get("timeout", 5)})
    if name == "remote_key":
        return _remote_call(cfg, "POST", "/api/key",
                            {"key": args.get("key", ""),
                             "modifiers": args.get("modifiers", [])})
    if name == "remote_type":
        return _remote_call(cfg, "POST", "/api/type",
                            {"text": args.get("text", "")})
    return {"ok": False, "error": "unknown remote tool: %s" % name}


# ---------------------------------------------------------------- tools
def load_tools():
    try:
        return json.loads((HERE / "tools.json").read_text())["tools"]
    except Exception:
        return []


# ---------------------------------------------------------------------------
# Passwords / Connections (v0.6.3) — one place that says, for every
# controller, what its secret is for, whether it is set, and how to set
# it. Statuses only: no token, password, or certificate value is ever
# read into a result, a log, or chat. OBS auth is never silently
# disabled: turning it on or off is an OBS setting (Tools > WebSocket
# Server Settings), not a gateway call.
# ---------------------------------------------------------------------------

def _load_bridge_module(mod_name, rel_path):
    try:
        spec = importlib.util.spec_from_file_location(
            mod_name, HERE / rel_path)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        return mod
    except Exception:
        return None


def _file_set(path):
    try:
        return bool(path) and os.path.isfile(path) and os.path.getsize(path) > 0
    except OSError:
        return False


def _passwords_status(cfg):
    entries = []

    # --- OBS WebSocket -------------------------------------------------
    obs_mod = _load_bridge_module(
        "billet_obs_client", "bridges/obs/obs_client.py")
    obs_cfg = None
    cred_set = False
    if obs_mod is not None:
        try:
            obs_cfg = obs_mod.read_obs_config_status()
        except Exception:
            obs_cfg = None
        try:
            cred_set = _file_set(obs_mod._credentials_file())
        except Exception:
            cred_set = False
    env_set = bool(os.environ.get("OBS_WS_PASSWORD", ""))
    if env_set:
        obs_source, obs_status = "env:OBS_WS_PASSWORD", "set"
    elif obs_cfg and obs_cfg.get("has_password"):
        obs_source, obs_status = "obs_config", "set"
    elif cred_set:
        obs_source, obs_status = "credentials_file", "set"
    else:
        obs_source, obs_status = "none", "missing"
    entries.append({
        "connection": "obs",
        "what_for": "OBS Studio WebSocket (127.0.0.1:4455) — record, stream, switch scenes. Auth on/off is OBS's own setting.",
        "status": obs_status,
        "source": obs_source,
        "obs_config_found": bool(obs_cfg and obs_cfg.get("config_found")),
        "obs_config_server_enabled": (obs_cfg or {}).get("server_enabled"),
        "how_to_set": "In OBS: Tools > WebSocket Server Settings > Enable Authentication + set a password. The gateway reads it from OBS's own config file — nothing else to set. Or set it in the tray (Passwords / Connections), which writes the tower-only credentials file (fallback).",
        "what_breaks": "If OBS auth is ON and no password is found, every OBS tool fails with obs_password_missing / obs_auth_failed. If auth is OFF in OBS, no password is needed at all. The gateway never turns auth off by itself.",
    })

    # --- Spotify OAuth ---------------------------------------------------
    sp_mod = _load_bridge_module(
        "billet_spotify_client", "bridges/spotify/spotify_client.py")
    creds_set = tokens_set = False
    if sp_mod is not None:
        try:
            creds_set = _file_set(str(sp_mod.CREDS_FILE))
        except Exception:
            creds_set = False
        try:
            tf = str(sp_mod.TOKENS_FILE)
            if os.path.isfile(tf):
                with open(tf, "r", encoding="utf-8") as fh:
                    data = json.load(fh)
                tokens_set = bool(
                    isinstance(data, dict) and data.get("refresh_token"))
        except Exception:
            tokens_set = False
    if tokens_set:
        sp_status, sp_source = "set", "tokens_file"
    elif creds_set:
        sp_status, sp_source = "missing", "credentials_only_no_tokens"
    else:
        sp_status, sp_source = "missing", "none"
    entries.append({
        "connection": "spotify",
        "what_for": "Spotify Web API — search, playback, playlists, devices. Needs Premium + an active device for playback.",
        "status": sp_status,
        "source": sp_source,
        "how_to_set": "One-time OAuth on the tower: create a Spotify developer app, then run bridges/spotify/spotify_auth.py and log in once (see bridges/spotify/spotify_oauth_setup.md). The refresh token stays on the tower only.",
        "what_breaks": "Without OAuth, every Spotify tool fails with spotify_not_authorised. Search needs the login too; playback also needs Premium.",
    })

    # --- Pro Tools PTSL certificate --------------------------------------
    pt_mod = _load_bridge_module(
        "billet_ptsl_bridge", "bridges/protools/billet_ptsl_bridge.py")
    cert_path = key_path = None
    if pt_mod is not None:
        try:
            cert_path, key_path = pt_mod._find_cert()
        except Exception:
            cert_path = key_path = None
    entries.append({
        "connection": "protools",
        "what_for": "Pro Tools PTSL (port 31416) — mutual TLS with the Avid developer certificate. Without it the gRPC handshake fails.",
        "status": "set" if cert_path else "missing",
        "source": "certificate_file" if cert_path else "none",
        "certificate_found": cert_path,
        "certificate_key_found": key_path,
        "how_to_set": "ONE-TIME: free Avid developer signup + PTSL certificate at https://developer.avid.com/scripting — install the certificate on the tower (bridges/protools/certs/, or BILLET_PTSL_CERT), then open Pro Tools. See bridges/protools/PTSL_SETUP.md.",
        "what_breaks": "Without the certificate, every Pro Tools tool fails with ptsl_certificate_missing. Pro Tools launch also needs admin (elevation).",
    })

    # --- LUNA bridge ------------------------------------------------------
    entries.append({
        "connection": "luna",
        "what_for": "Billet LUNA Bridge (127.0.0.1:8790) — the Node bridge that talks to LUNA's Add On. Localhost only, no token.",
        "status": "not_needed",
        "source": "none",
        "how_to_set": "Nothing to set — there is no LUNA password or token. Install the Billet LUNA Add On, open LUNA 3.1.2+ with a session, open Add Ons > Windows > Billet LUNA Bridge, then start bridges/luna/Start-Billet-LUNA-Bridge.ps1.",
        "what_breaks": "Nothing password-related. If the bridge is not running, LUNA tools fail with luna_bridge_not_running.",
    })

    # --- Blender / ComfyUI -------------------------------------------------
    for _app, _port, _what in (
            ("blender", 9877, "Blender add-on server (127.0.0.1:9877) — the Billet MCP add-on auto-starts it when Blender opens."),
            ("comfyui", 8188, "ComfyUI native HTTP API (127.0.0.1:8188) — queue prompts, list models, fetch outputs.")):
        entries.append({
            "connection": _app,
            "what_for": _what,
            "status": "not_needed",
            "source": "none",
            "how_to_set": "Nothing to set — no password, no token. ComfyUI has zero built-in auth; that is why it stays localhost-only behind this gateway.",
            "what_breaks": "Nothing password-related. If the app is not open, its tools fail with the bridge-not-running error.",
        })

    # --- Studio bridge token (status only, never the value) -----------------
    st = cfg.get("studio", {})
    st_env = st.get("token_env", "DAVINCI_MCP_TOKEN")
    st_file = expand_win(st.get("token_file", ""))
    if os.environ.get(st_env, ""):
        st_source, st_status = "env:" + st_env, "set"
    elif _file_set(st_file):
        st_source, st_status = "token_file", "set"
    else:
        st_source, st_status = "none", "missing"
    entries.append({
        "connection": "studio",
        "what_for": "Billet MCP Suite bridge (Studio, port 8000) — the fixed token Muse sends to drive Studio. Status only: the value is never shown.",
        "status": st_status,
        "source": st_source,
        "how_to_set": "The installer / tray generates the fixed token once and stores it in the token file. Tray: Show Token / Regenerate Token. Send it to Muse ONCE.",
        "what_breaks": "Without the fixed token, Muse cannot connect to the bridge — the server uses a session token that changes every start.",
    })

    # --- Gateway token (status only, never the value) -----------------------
    gw = cfg.get("gateway", {})
    gw_env = gw.get("token_env", "BILLET_MCP_TOKEN")
    gw_file = expand_win(gw.get("token_file", ""))
    if os.environ.get(gw_env, ""):
        gw_source, gw_status = "env:" + gw_env, "set"
    elif _file_set(gw_file):
        gw_source, gw_status = "token_file", "set"
    else:
        gw_source, gw_status = "none", "missing"
    entries.append({
        "connection": "gateway",
        "what_for": "This gateway (port 8001) — the Bearer token Muse sends on every call. Status only: the value is never shown.",
        "status": gw_status,
        "source": gw_source,
        "how_to_set": "The gateway launcher (mcp/Start-Billet-MCP.ps1) generates the fixed token once and stores it in the token file. Send it to Muse ONCE.",
        "what_breaks": "Without the fixed token, the gateway mints an ephemeral token every start and Muse cannot reconnect after a restart.",
    })

    return {"ok": True, "version": VERSION, "entries": entries,
            "note": ("Statuses only — no password, token, or certificate "
                     "value is ever shown, logged, or returned. "
                     "'missing' means that controller will fail until its "
                     "how_to_set step is done; 'not_needed' means there is "
                     "nothing to set at all.")}


def _passwords_set_obs(cfg, args):
    obs_mod = _load_bridge_module(
        "billet_obs_client", "bridges/obs/obs_client.py")
    if obs_mod is None:
        return {"ok": False, "error": "obs_client_missing",
                "message": "bridges/obs/obs_client.py is missing — reinstall the OBS component."}
    password = (args or {}).get("password", "")
    if not isinstance(password, str):
        return {"ok": False, "error": "bad_password",
                "message": "password must be a string."}
    # The password value is passed straight to the file writer and never
    # logged, returned, or echoed anywhere in this result.
    res = obs_mod.write_obs_credentials_password(password)
    if not res.get("ok"):
        return {"ok": False, **res}
    if res.get("removed"):
        return {"ok": True, "removed": True, "path": res["path"],
                "message": ("OBS password removed from the tower credentials "
                            "file. If OBS auth is ON, OBS tools will fail "
                            "until a matching password is set in OBS.")}
    return {"ok": True, "removed": False, "path": res["path"],
            "message": ("OBS password saved to the tower-only credentials "
                        "file (fallback). Set the SAME password in OBS: "
                        "Tools > WebSocket Server Settings > Enable "
                        "Authentication + password, then restart OBS. The "
                        "gateway reads OBS's own config first; this file "
                        "is only the fallback when OBS's config cannot be "
                        "read.")}


def call_tool(cfg, name, args):
    args = args or {}
    if name == "billet_status":
        _apps = {}
        for _k in ("studio", "blender", "comfyui", "ollama", "luna", "protools",
                   "ableton", "flstudio", "premiere", "aftereffects",
                   "photoshop", "obs", "spotify"):
            if _k == "blender":
                _apps[_k] = detect_blender(cfg)
            elif _k == "comfyui":
                _apps[_k] = detect_comfyui(cfg)
            elif _k == "ollama":
                _apps[_k] = detect_ollama(cfg)
            elif _k == "studio":
                _apps[_k] = {"port": cfg.get("studio", {}).get("port", 8000),
                             "download_url": _APP_DOWNLOADS["studio"],
                             "setup_step": _APP_SETUP_STEPS["studio"],
                             "note": "passthrough — see resolve_passthrough"}
            else:
                _apps[_k] = detect_app(cfg, _k)
        _not_installed = sorted(k for k, v in _apps.items()
                                if not v.get("found") and k != "studio")
        return {"ok": True, "version": VERSION,
                "blender": detect_blender(cfg),
                "comfyui": detect_comfyui(cfg),
                "ollama": detect_ollama(cfg),
                "virtual_display": detect_virtual_display(cfg),
                "library": detect_library(cfg),
                "studio": {"port": cfg.get("studio", {}).get("port", 8000),
                            "note": "passthrough — see resolve_passthrough"},
                "apps": _apps, "not_installed": _not_installed,
                "note": ("not_installed apps are warnings, not a failed "
                         "install — each app entry carries its download_url "
                         "and setup_step.")}
    if name == "billet_detect":
        return {"ok": True, "blender": detect_blender(cfg),
                "comfyui": detect_comfyui(cfg),
                "library": detect_library(cfg)}
    if name == "passwords_status":
        return _passwords_status(cfg)
    if name == "passwords_set_obs":
        return _passwords_set_obs(cfg, args)
    if name == "resolve_passthrough":
        return resolve_passthrough(cfg, args.get("tool", ""),
                                   args.get("arguments", {}))
    if name == "blender_status":
        return {"ok": True, **detect_blender(cfg)}
    if name == "blender_fix_addon":
        # One-click fix (v0.6.1): run Install-Billet-Blender-Addon.ps1
        # on the tower. It installs + enables the add-on for every
        # Blender found and verifies it. Honest on Linux / when the
        # script is missing: never claim a fix that did not run.
        return _blender_fix_addon(cfg)
    if name == "virtual_display_status":
        return {"ok": True, **detect_virtual_display(cfg)}
    if name == "virtual_display_fix":
        # One-click fix (v0.6.4): run Install-Billet-Virtual-Display.ps1
        # on the tower. Downloads the official Virtual Display Driver,
        # verifies its SignPath signature, installs it and verifies
        # the device. Honest on Linux / when the script is missing.
        return _virtual_display_fix(cfg)
    if name == "blender_scene_info":
        return blender_call(cfg, "scene_info")
    if name == "blender_run_script":
        script = args.get("script", "")
        allowed = [expand_win(d) for d in
                   cfg.get("blender", {}).get("script_allowlist_dirs", [])]
        # Allow a bare name if it lives in an allowlisted dir.
        resolved = script if os.path.isabs(expand_win(script)) else None
        if resolved is None:
            for d in allowed:
                cand = os.path.join(d, script)
                if os.path.isfile(cand):
                    resolved = cand
                    break
        if resolved is None or not any(path_under(resolved, d) for d in allowed):
            return {"ok": False, "error": f"script '{script}' is not under "
                    "the allowlist. Put it in the 3D Library or the Billet "
                    f"MCP scripts dir — never an arbitrary path. "
                    f"Allowlist: {allowed}"}
        return blender_call(cfg, "run_script",
                            {"script": resolved, "args": args.get("args", [])},
                            timeout=300)
    if name == "blender_exec_code":
        allowed = os.environ.get(
            cfg.get("gateway", {}).get("allow_code_exec_env",
                                       "BILLET_MCP_ALLOW_CODE_EXEC"), "") == "1" \
            or cfg.get("gateway", {}).get("allow_code_exec") is True
        if not allowed:
            return {"ok": False, "error": "blender_exec_code is OFF by "
                    "default. Set BILLET_MCP_ALLOW_CODE_EXEC=1 on the tower "
                    "to enable it, and only for a task Fast authorised. "
                    "Use blender_run_script with a script file instead."}
        return blender_call(cfg, "exec_code", {"code": args.get("code", "")},
                            timeout=120)
    if name == "blender_render":
        return blender_call(cfg, "render", args, timeout=600)
    if name == "blender_export":
        return blender_call(cfg, "export", args, timeout=300)
    if name == "blender_list_parts":
        lib = detect_library(cfg)
        root = lib["root"]["expanded"]
        cat = args.get("category")
        cats = [cat] if cat else cfg.get("library", {}).get("categories", [])
        out = {}
        for c in cats:
            d = os.path.join(root, c) if root else c
            out[c] = sorted(os.listdir(d)) if os.path.isdir(d) else []
        return {"ok": True, "library_root": root, "parts": out,
                "note": "Reuse a library part first — only generate when "
                        "no part will do."}
    if name == "comfyui_status":
        return {"ok": True, **detect_comfyui(cfg)}
    if name == "comfyui_queue_prompt":
        return comfyui_call(cfg, "POST", "/prompt",
                            {"prompt": args.get("workflow", {}),
                             "client_id": str(uuid.uuid4())})
    if name == "comfyui_get_output":
        pid = args.get("prompt_id", "")
        hist = comfyui_call(cfg, "GET", f"/history/{pid}")
        if not hist.get("ok"):
            return hist
        data = hist.get("data", {}).get(pid, {})
        outputs = data.get("outputs", {})
        return {"ok": True, "prompt_id": pid, "status": data.get("status", {}),
                "outputs": outputs,
                "note": "Download images via the gateway's /view fetch in "
                        "the full build; here the filenames are returned so "
                        "Muse can request them by name."}
    if name == "comfyui_list_models":
        # Live API first when ComfyUI is up: /object_info lists the exact
        # checkpoint names the loaders can actually load. Filesystem
        # listing is the fallback (and the only route when ComfyUI is down).
        api = comfyui_call(cfg, "GET", "/object_info", timeout=15)
        if api.get("ok") and isinstance(api.get("data"), dict):
            loaders = {}
            for node, spec in api["data"].items():
                req = (spec.get("input") or {}).get("required", {})
                for k, v in req.items():
                    if isinstance(v, list) and v and isinstance(v[0], list) and v[0]:
                        if any(w in k.lower() for w in ("ckpt", "checkpoint", "model", "lora", "vae", "clip", "diffusion")):
                            loaders.setdefault(node, {})[k] = v[0]
            return {"ok": True, "source": "comfyui_api",
                    "checkpoint_loaders": loaders,
                    "note": "Names come from ComfyUI itself — these are the exact checkpoint filenames to use in workflows. No guessing."}
        return {"ok": True, "source": "filesystem", **list_models(cfg)}
    if name == "comfyui_interrupt":
        return comfyui_call(cfg, "POST", "/interrupt")
    if name == "comfyui_system_stats":
        return comfyui_call(cfg, "GET", "/system_stats")
    # --- Ollama (v0.6.5) — local LLM, silent API, no screen typing ---
    if name == "ollama_status":
        return {"ok": True, **detect_ollama(cfg)}
    if name == "ollama_list_models":
        mod = _ollama_client(cfg)
        if mod is None:
            return {"ok": False, "error": "Ollama bridge module missing "
                    "(bridges/ollama/ollama_client.py). Reinstall the gateway."}
        return mod.ollama_list_models(cfg)
    if name == "ollama_chat":
        mod = _ollama_client(cfg)
        if mod is None:
            return {"ok": False, "error": "Ollama bridge module missing "
                    "(bridges/ollama/ollama_client.py). Reinstall the gateway."}
        return mod.ollama_chat(cfg, args.get("prompt", ""),
                               model=args.get("model"),
                               system=args.get("system"),
                               timeout=args.get("timeout"),
                               temperature=args.get("temperature"))
    if name == "ollama_generate":
        mod = _ollama_client(cfg)
        if mod is None:
            return {"ok": False, "error": "Ollama bridge module missing "
                    "(bridges/ollama/ollama_client.py). Reinstall the gateway."}
        return mod.ollama_generate(cfg, args.get("prompt", ""),
                                   model=args.get("model"),
                                   system=args.get("system"),
                                   timeout=args.get("timeout"),
                                   temperature=args.get("temperature"))
    if name == "ollama_review_code":
        return _ollama_review_file(cfg, args)
    # --- File copy + background activity (v0.6.6) ---
    if name == "billet_write_file":
        return _file_write(cfg, args)
    if name == "billet_activity":
        return _activity_snapshot()
    # --- Full-control dispatch (v0.4.0) ---
    if name.startswith(("fusion_", "studio_")):
        return _fusion_dispatch(cfg, name, args)
    if name.startswith("blender_") and name not in (
            "blender_status", "blender_scene_info", "blender_run_script",
            "blender_exec_code", "blender_render", "blender_export", "blender_list_parts",
            "blender_launch", "blender_fix_addon"):
        # New Blender actions: same action name, forwarded to the add-on.
        return blender_call(cfg, name[len("blender_"):], args, timeout=300)
    if name.startswith("comfyui_") and name not in (
            "comfyui_status", "comfyui_queue_prompt", "comfyui_get_output",
            "comfyui_list_models", "comfyui_interrupt", "comfyui_system_stats",
            "comfyui_launch"):
        if name == "comfyui_get_image":
            c = cfg.get("comfyui", {})
            q = urllib.parse.urlencode({"filename": args.get("filename", ""),
                                        "subfolder": args.get("subfolder", ""),
                                        "type": args.get("type", "output")})
            url = f"http://{c.get('host', '127.0.0.1')}:{c.get('port', 8188)}/view?{q}"
            try:
                with urllib.request.urlopen(url, timeout=30) as r:
                    data_bytes = r.read()
                root = expand_win(cfg.get("library", {}).get("root", ""))
                outdir = os.path.join(root, args.get("category", "Effects")) if root else str(DATA / "outputs")
                os.makedirs(outdir, exist_ok=True)
                out = os.path.join(outdir, os.path.basename(args.get("filename", "comfyui-output.png")))
                Path(out).write_bytes(data_bytes)
                return {"ok": True, "saved": out, "bytes": len(data_bytes)}
            except Exception as exc:
                return {"ok": False, "error": f"comfyui_get_image failed ({url}): {exc}"}
        if name in ("comfyui_queue_zimage", "comfyui_queue_qwen"):
            wf = args.get("workflow")
            if not wf:
                return {"ok": False, "error": f"{name} needs a workflow JSON (args.workflow) — confirmed models are qwen_image_2512_fp8_e4m3fn.safetensors (Qwen) and z_image_turbo_int8_convrot.safetensors (ZImageTurbo), see Billet-Parts-ComfyUI-Workflow.json. Use comfyui_queue_prompt with that workflow."}
            return comfyui_call(cfg, "POST", "/prompt", {"prompt": wf, "client_id": str(uuid.uuid4())})
        if name == "comfyui_list_queue":
            return comfyui_call(cfg, "GET", "/queue")
        if name == "comfyui_get_history":
            pid = args.get("prompt_id", "")
            return comfyui_call(cfg, "GET", f"/history/{pid}" if pid else "/history")
        if name == "comfyui_upload_image":
            return {"ok": False, "error": "comfyui_upload_image needs a multipart upload from the tower — use ComfyUI's /upload/image via the gateway's comfyui_call once the file is on the tower, or upload in the ComfyUI web UI. File path given: " + str(args.get("path", ""))}
    if name.startswith("ffmpeg_"):
        import urllib.parse as _up  # noqa: F401  (kept local; urllib.parse used below via full name)
        if name == "ffmpeg_probe":
            err = _ffmpeg_check(cfg, args.get("input", ""))
            if err: return err
            ffprobe = shutil.which("ffprobe")
            if ffprobe:
                try:
                    r = subprocess.run([ffprobe, "-v", "quiet", "-print_format", "json",
                                        "-show_format", "-show_streams", expand_win(args["input"])],
                                       capture_output=True, text=True, timeout=60)
                    return {"ok": r.returncode == 0, "returncode": r.returncode,
                            "probe": json.loads(r.stdout) if r.stdout.strip() else {},
                            "stderr": r.stderr[-1000:]}
                except Exception as exc:
                    return {"ok": False, "error": str(exc)}
            # ffmpeg -i with no output exits 1 by design; stream info in
            # stderr IS the probe result.
            r = _ffmpeg_run(cfg, ["-hide_banner", "-i", expand_win(args["input"])])
            return {"ok": "Stream #" in r.get("stderr", ""), "probe_stderr": r.get("stderr", "")}
        if name == "ffmpeg_transcode":
            err = _ffmpeg_check(cfg, args.get("input", ""), args.get("output", ""))
            if err: return err
            a = ["-y", "-i", expand_win(args["input"])]
            if args.get("codec"): a += ["-c:v", args["codec"]]
            if args.get("preset"): a += ["-preset", args["preset"]]
            if args.get("crf") is not None: a += ["-crf", str(args["crf"])]
            if args.get("width") or args.get("height"):
                a += ["-vf", f"scale={args.get('width', -1)}:{args.get('height', -1)}"]
            a += [expand_win(args["output"])]
            return _ffmpeg_run(cfg, a, timeout=600)
        if name == "ffmpeg_extract_audio":
            err = _ffmpeg_check(cfg, args.get("input", ""), args.get("output", ""))
            if err: return err
            return _ffmpeg_run(cfg, ["-y", "-i", expand_win(args["input"]), "-vn",
                                     "-c:a", "pcm_s16le" if args.get("format", "wav") == "wav" else "copy",
                                     expand_win(args["output"])])
        if name == "ffmpeg_thumbnail":
            err = _ffmpeg_check(cfg, args.get("input", ""), args.get("output", ""))
            if err: return err
            return _ffmpeg_run(cfg, ["-y", "-ss", str(args.get("time", "00:00:01")), "-i", expand_win(args["input"]),
                                     "-frames:v", "1", "-vf", f"scale={args.get('width', 1280)}:-1",
                                     expand_win(args["output"])])
        if name == "ffmpeg_trim":
            err = _ffmpeg_check(cfg, args.get("input", ""), args.get("output", ""))
            if err: return err
            a = ["-y", "-ss", str(args.get("start", 0)), "-i", expand_win(args["input"])]
            if args.get("duration"): a += ["-t", str(args["duration"])]
            if args.get("end"): a += ["-to", str(args["end"])]
            a += ["-c", "copy", expand_win(args["output"])]
            return _ffmpeg_run(cfg, a)
        if name == "ffmpeg_concat":
            err = _ffmpeg_check(cfg, *(args.get("inputs", []) + [args.get("output", "")]))
            if err: return err
            lst = DATA / "jobs" / "concat.txt"
            lst.parent.mkdir(parents=True, exist_ok=True)
            lst.parent.mkdir(exist_ok=True)
            lst.write_text("\n".join(f"file '{expand_win(p)}'" for p in args.get("inputs", [])))
            return _ffmpeg_run(cfg, ["-y", "-f", "concat", "-safe", "0", "-i", str(lst), "-c", "copy", expand_win(args["output"])])
        if name == "ffmpeg_convert":
            err = _ffmpeg_check(cfg, args.get("input", ""), args.get("output", ""))
            if err: return err
            return _ffmpeg_run(cfg, ["-y", "-i", expand_win(args["input"]), expand_win(args["output"])])
    if name.startswith("obs_"):
        return _obs_dispatch(cfg, name, args)
    if name.startswith("spotify_"):
        return _spotify_dispatch(cfg, name, args)
    if name.startswith("luna_") and name not in (
            "luna_status", "luna_session_brief", "luna_transport", "luna_track_list",
            "luna_set_track", "luna_render", "luna_export_stems", "luna_list_sessions",
            "luna_open_session", "luna_plugin_shootout", "luna_midi_edit", "luna_launch"):
        return _luna_dispatch(cfg, name, args)
    if name.startswith("luna_") and name != "luna_launch":
        return _luna_dispatch(cfg, name, args)
    if name.startswith("protools_") and name not in ("protools_status",):
        cmd = name[len("protools_"):]
        _r = _subprocess_bridge(cfg, "bridges/protools/billet_ptsl_bridge.py", cmd, args)
        if not _r.get("ok"):
            _r = {**_r, "setup_step": _APP_SETUP_STEPS["protools"],
                  "download_url": _APP_DOWNLOADS["protools"]}
        return _r
    if name.startswith("ableton_") and name not in ("ableton_status",):
        return _ableton_dispatch(cfg, name, args)
    if name.startswith("flstudio_") and name not in ("flstudio_status",):
        return _flstudio_dispatch(cfg, name, args)
    if name.startswith(("aftereffects_", "photoshop_")) and not name.endswith("_status"):
        # Real COM dispatch (v0.4.2) — runs the bridge in the open app on
        # Windows; honest ok:false + install step anywhere else.
        return _adobe_dispatch(cfg, name, args)
    if name.startswith("premiere_") and not name.endswith("_status"):
        return _premiere_dispatch(cfg, name, args)
    # Launch tools: Billet MCP Gateway can open an app if it is not running.
    # Default wait is 120s (issue 4): slow apps (Photoshop, OBS) timed
    # out at 30s and looked like failures. app_launch_admin retries a
    # launch as admin (issue 3, WinError 740) via a UAC prompt.
    if name in ("comfyui_launch", "blender_launch", "luna_launch"):
        key = name.rsplit("_launch", 1)[0]
        return launch_app(cfg, key, extra_args=args.get("args"),
                          wait_seconds=args.get("wait_seconds", 120))
    if name == "app_launch":
        return launch_app(cfg, args.get("app", ""), extra_args=args.get("args"),
                          wait_seconds=args.get("wait_seconds", 120),
                          as_admin=bool(args.get("admin") or args.get("as_admin")))
    if name == "app_launch_admin":
        return launch_app(cfg, args.get("app", ""), extra_args=args.get("args"),
                          wait_seconds=args.get("wait_seconds", 120),
                          as_admin=True)
    if name == "app_open":
        app = (args.get("app", "") or "").lower()
        path = args.get("path") or args.get("file") or ""
        if not app:
            return {"ok": False, "error": "app_open needs args.app (e.g. blender, luna, comfyui) and args.path (the file/session to open)."}
        # If the app is not running, launch it with the file as its argument.
        status = launch_app(cfg, app, extra_args=([path] if path else None),
                            wait_seconds=args.get("wait_seconds", 120))
        if status.get("already_running") and path and app == "blender":
            # Blender is up: open the .blend through the live add-on.
            return blender_call(cfg, "open_blend", {"path": path}, timeout=60)
        if status.get("already_running"):
            return {"ok": False, "app": app, "error": "app already running; opening a file into a running app needs that app's bridge (Blender: blender_open_blend). Use app_launch to start it, or open the file in the app itself.",
                    "path": path}
        return status
    # --- Billet MCP Suite Remote Control (port 8002) ---
    # Proxies to the Remote Control service on 127.0.0.1:8002 on the
    # tower. Remote Control is a separate service, NOT Billet MCP Suite
    # (port 8000) and NOT this gateway (port 8001). It only runs when
    # Fast turns it on. Every call returns honest ok:false when it is
    # not running - never a fake click or a fake screenshot.
    if name.startswith("remote_"):
        return _remote_dispatch(cfg, name, args)
    # All-apps status tools: <app>_status -> generic detection, except
    # FL Studio and Premiere Pro, which report their bridge checks too.
    if name.endswith("_status") and "_" in name:
        app = name.rsplit("_status", 1)[0]
        if app == "flstudio":
            return _flstudio_status(cfg)
        if app == "premiere":
            return _premiere_status(cfg)
        if app in cfg:
            return {"ok": True, **detect_app(cfg, app)}
    if name.endswith("_status"):
        return {"ok": False, "error": f"no app section for tool: {name}"}
    # All-apps action tools: honest not-yet-built, never fake success.
    _APP_PREFIXES = ("aftereffects_", "premiere_", "photoshop_",
                     "protools_", "luna_", "ableton_", "flstudio_",
                     "obs_", "spotify_")
    if name.startswith(_APP_PREFIXES):
        app = name.split("_", 1)[0]
        return {"ok": False, "error": f"{name} is designed in ALL_APPS.md "
                "but its bridge is not installed yet on this gateway. "
                f"Run {app}_status first, then install that app's bridge "
                "per ALL_APPS.md — the gateway will not pretend it worked."}
    return {"ok": False, "error": f"unknown tool: {name}"}


# ---------------------------------------------------------------- HTTP / MCP
def load_token(cfg):
    g = cfg.get("gateway", {})
    token = os.environ.get(g.get("token_env", "BILLET_MCP_TOKEN"), "")
    if token:
        return token, "env"
    tf = expand_win(g.get("token_file", ""))
    try:
        token = Path(tf).read_text().strip()
        if token:
            return token, "file"
    except Exception:
        pass
    # Prototype / first run: ephemeral token, printed once. The tower
    # launcher generates a FIXED token instead — see Start-Billet-MCP.ps1.
    return secrets.token_hex(32), "ephemeral"


class Handler(BaseHTTPRequestHandler):
    cfg = {}
    token = ""
    sessions = set()
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        ip = self.client_address[0] if self.client_address else "?"
        sys.stderr.write("[%s] %s %s\n" % (time.strftime("%H:%M:%S"), ip, a[0] % a[1:]))

    def _send(self, code, obj, ctype="application/json"):
        body = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _auth(self):
        auth = self.headers.get("Authorization", "")
        if not auth.startswith("Bearer "):
            return False
        return hmac.compare_digest(auth[7:].strip().encode("utf-8"),
                                   str(self.token).encode("utf-8"))

    def _client_ok(self):
        """403 unless the caller is on Tailscale or this machine."""
        ip = self.client_address[0] if self.client_address else ""
        if client_allowed(ip, self.cfg):
            return True
        sys.stderr.write("[%s] REJECTED non-Tailscale client %s %s\n"
                         % (time.strftime("%H:%M:%S"), ip, self.path))
        self.close_connection = True  # the request body is left unread
        self._send(403, {"error": "Billet MCP Gateway is Tailscale only - "
                                  "this client address is not allowed"})
        return False

    def do_GET(self):
        if not self._client_ok():
            return
        if self.path in ("/", "/health"):
            self._send(200, {"ok": True, "server": "BilletMCPGateway",
                             "version": VERSION})
            return
        self._send(404, {"error": "not found"})

    def do_POST(self):
        if not self._client_ok():
            return
        if self.path not in ("/mcp", "/mcp/"):
            self._send(404, {"error": "not found"})
            return
        if not self._auth():
            # Who knocked, so a wrong or old token can be traced. Never the token itself.
            auth = self.headers.get("Authorization", "")
            sys.stderr.write("[%s] REFUSED %s: %s, user agent %r\n" % (
                time.strftime("%H:%M:%S"), self.client_address[0] if self.client_address else "?",
                "wrong token" if auth.startswith("Bearer ") else "no token",
                (self.headers.get("User-Agent") or "none")[:80]))
            self.close_connection = True  # the request body is left unread
            self._send(401, {"error": "unauthorized: Authorization: Bearer "
                                      "<token> required"})
            return
        try:
            length = int(self.headers.get("Content-Length") or 0)
        except ValueError:
            length = -1
        if length < 0 or length > 64 * 1024 * 1024:
            self._send(400, {"error": "bad Content-Length"})
            return
        try:
            req = json.loads(self.rfile.read(length).decode() or "{}")
        except Exception:
            self._send(400, {"error": "invalid JSON"})
            return
        if not isinstance(req, dict):
            self._send(400, {"error": "request must be a JSON object"})
            return
        method, rid = req.get("method", ""), req.get("id")
        params = req.get("params", {}) or {}
        if method == "initialize":
            sid = str(uuid.uuid4())
            self.sessions.add(sid)
            self.send_response(200)
            body = json.dumps({"jsonrpc": "2.0", "id": rid, "result": {
                "protocolVersion": "2024-11-05",
                "serverInfo": {"name": "BilletMCPGateway", "version": VERSION},
                "capabilities": {"tools": {}}}}).encode()
            self.send_header("Content-Type", "application/json")
            self.send_header("Mcp-Session-Id", sid)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        if method == "notifications/initialized":
            self._send(202, {})
            return
        if method == "tools/list":
            self._send(200, {"jsonrpc": "2.0", "id": rid,
                             "result": {"tools": load_tools()}})
            return
        if method == "tools/call":
            name = params.get("name", "")
            args = params.get("arguments", {}) or {}
            _summary = name
            if name == "billet_write_file":
                _summary = "Copying file: %s" % str(
                    args.get("path", ""))[:120]
            elif name == "blender_run_script":
                _summary = "Blender script: %s" % str(
                    args.get("script", ""))[:120]
            elif name in ("ollama_chat", "ollama_generate"):
                _summary = "Asking local AI (%s)" % str(
                    args.get("model", "qwen3-coder:30b"))
            elif name == "ollama_review_code":
                _summary = "Local AI reviewing code: %s" % str(
                    args.get("file", "snippet"))[:120]
            elif name == "blender_render":
                _summary = "Blender render"
            _job = _activity_start(name, _summary)
            result = {"ok": False, "error": "tool crashed before returning"}
            try:
                result = call_tool(self.cfg, name, args)
            except KeyError as exc:
                # A missing argument used to kill the request (the caller saw a dropped connection).
                result = {"ok": False, "error": f"missing argument {exc} for {name} - see tools/list for its inputs"}
            except Exception as exc:
                result = {"ok": False, "error": f"{name} failed: {type(exc).__name__}: {exc}"}
            finally:
                _activity_finish(_job, isinstance(result, dict)
                                 and result.get("ok") is not False)
            self._send(200, {"jsonrpc": "2.0", "id": rid, "result": {
                "content": [{"type": "text",
                             "text": json.dumps(result, indent=2)}]}})
            return
        self._send(400, {"error": f"unknown method: {method}"})


def main():
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--config", default=str(DEFAULT_CONFIG))
    ap.add_argument("--host", default=None)
    ap.add_argument("--port", type=int, default=None)
    args = ap.parse_args()
    cfg = json.loads(Path(args.config).read_text())
    try:
        (DATA / "logs").mkdir(parents=True, exist_ok=True)
        (DATA / "jobs").mkdir(parents=True, exist_ok=True)
    except Exception:
        pass
    # v1.3.5: resolve the configured Billet MCP Suite bridge port once, so
    # every resolve_passthrough call dials the port the bridge is on.
    cfg.setdefault("studio", {})["port"] = get_bridge_port(cfg)
    print(f"Billet MCP Suite bridge port: {cfg['studio']['port']} (default 8000)",
          flush=True)
    for _line in apply_local_overrides(cfg):
        print(_line, flush=True)
    g = cfg.get("gateway", {})
    token, source = load_token(cfg)
    Handler.cfg, Handler.token = cfg, token
    print("Agent control level: " + control_summary(cfg), flush=True)
    print("Allowed networks: " + ", ".join(
        g.get("allowed_networks") or DEFAULT_ALLOWED_NETWORKS), flush=True)
    host = args.host or g.get("host", "0.0.0.0")
    port = args.port or g.get("port", 8001)
    print(f"Billet MCP Gateway {VERSION} — http://{host}:{port}/mcp", flush=True)
    print(f"Token source: {source} (never printed in full)", flush=True)
    print(f"Token fingerprint: {hashlib.sha256(token.encode()).hexdigest()[:12]}",
          flush=True)
    ThreadingHTTPServer((host, port), Handler).serve_forever()


if __name__ == "__main__":
    main()
