"""Billet MCP Gateway - what differs between the Windows tower and a Mac.

One place for it, so the gateway and Remote Control stay one code base:
  * where Billet keeps its files (token, logs, jobs, local settings),
  * turning the Windows-style paths in billet_mcp_config.json into real Mac paths,
  * finding apps (.app bundles) and starting them on a Mac.

Windows behaviour is unchanged. Set BILLET_FORCE_MAC=1 to exercise the Mac
code paths on Linux in tests (the Mac-only system calls are not made then).
"""
import glob
import os
import re
import subprocess
import sys
from pathlib import Path

IS_MAC = sys.platform == "darwin" or os.environ.get("BILLET_FORCE_MAC") == "1"
IS_WINDOWS = os.name == "nt" and not IS_MAC


def support_root():
    """~/Library/Application Support on a Mac. BILLET_SUPPORT_ROOT overrides it (self-test), and so
    does LOCALAPPDATA when someone set it on purpose (a Mac never sets it itself; the tests do)."""
    return Path(os.environ.get("BILLET_SUPPORT_ROOT") or os.environ.get("LOCALAPPDATA")
                or (Path.home() / "Library" / "Application Support"))


def billet_dir():
    """The Billet Audio Works folder: %LOCALAPPDATA%\\Billet Audio Works on Windows,
    ~/Library/Application Support/Billet Audio Works on a Mac."""
    if IS_MAC:
        return support_root() / "Billet Audio Works"
    base = os.environ.get("LOCALAPPDATA") or str(Path.home() / "AppData" / "Local")
    return Path(base) / "Billet Audio Works"


def mcp_dir():
    return billet_dir() / "MCP"


def data_dir(here):
    """Where the gateway may write (jobs, logs, activity). Next to the gateway on the
    tower, as before; on a Mac the app bundle is read-only, so the MCP folder."""
    env = os.environ.get("BILLET_DATA_DIR")
    if env:
        return Path(env)
    if IS_MAC:
        return mcp_dir()
    return Path(here)


_MAC_VARS = {
    "LOCALAPPDATA": lambda: str(support_root()),
    "APPDATA": lambda: str(support_root()),
    "USERPROFILE": lambda: str(Path.home()),
    "HOMEPATH": lambda: str(Path.home()),
    "PROGRAMFILES": lambda: "/Applications",
    "PROGRAMFILES(X86)": lambda: "/Applications",
    "PROGRAMDATA": lambda: "/Library/Application Support",
    "TEMP": lambda: os.environ.get("TMPDIR", "/tmp").rstrip("/"),
    "TMP": lambda: os.environ.get("TMPDIR", "/tmp").rstrip("/"),
}


def expand_mac(path):
    """A Windows-style config path as a Mac path: %LOCALAPPDATA% and friends become the
    Mac folders, backslashes become slashes, and a drive letter path (C:\\...) is left
    as something that simply does not exist here."""
    if not path:
        return path
    def repl(m):
        name = m.group(1).upper()
        if name in _MAC_VARS:
            return _MAC_VARS[name]()
        return os.environ.get(m.group(1)) or os.environ.get(name) or "%" + m.group(1) + "%"
    out = re.sub(r"%([^%]+)%", repl, str(path))
    if re.match(r"^[A-Za-z]:[\\/]", out):
        return "/nonexistent-windows-drive/" + out.replace("\\", "/")
    return out.replace("\\", "/")


# Where each app lives on a Mac. Globs, newest first after sorting, in /Applications
# and ~/Applications (and one folder down, where Adobe and Resolve put theirs).
MAC_APPS = {
    "studio": ["DaVinci Resolve.app", "DaVinci Resolve/DaVinci Resolve.app"],
    "blender": ["Blender.app"],
    "comfyui": ["ComfyUI.app"],
    "luna": ["LUNA.app", "Universal Audio/LUNA.app"],
    "protools": ["Pro Tools.app", "Avid/Pro Tools.app"],
    "ableton": ["Ableton Live*.app"],
    "flstudio": ["FL Studio*.app"],
    "premiere": ["Adobe Premiere Pro*/Adobe Premiere Pro*.app"],
    "aftereffects": ["Adobe After Effects*/Adobe After Effects*.app"],
    "photoshop": ["Adobe Photoshop*/Adobe Photoshop*.app"],
    "obs": ["OBS.app"],
    "spotify": ["Spotify.app"],
    "ollama": ["Ollama.app"],
    "logic": ["Logic Pro*.app"],
    "garageband": ["GarageBand.app"],
    "finalcut": ["Final Cut Pro*.app"],
}

MAC_DOWNLOADS = {
    "logic": "https://www.apple.com/logic-pro/",
    "garageband": "https://www.apple.com/mac/garageband/",
    "finalcut": "https://www.apple.com/final-cut-pro/",
}


def app_dirs():
    dirs = [Path("/Applications"), Path.home() / "Applications"]
    extra = os.environ.get("BILLET_MAC_APP_DIRS")          # tests and unusual installs
    if extra:
        dirs = [Path(p) for p in extra.split(os.pathsep) if p] + dirs
    return dirs


def find_mac_app(key):
    """(found .app path or None, [what was checked])."""
    checked = []
    for d in app_dirs():
        for pat in MAC_APPS.get(key, []):
            full = str(d / pat)
            checked.append(full)
            hits = sorted(glob.glob(full), reverse=True)        # "2026" before "2025"
            hits = [h for h in hits if os.path.isdir(h)]
            if hits:
                return hits[0], checked
    return None, checked


def find_mac_apps(key):
    """Every installed copy (e.g. After Effects 2025 and 2026), newest first."""
    out = []
    for d in app_dirs():
        for pat in MAC_APPS.get(key, []):
            for h in sorted(glob.glob(str(d / pat)), reverse=True):
                if os.path.isdir(h) and h not in out:
                    out.append(h)
    return out


def running_mac_app(key):
    """The installed copy of this app that is open right now, or None."""
    for path in find_mac_apps(key):
        if mac_app_running(path):
            return path
    return None


def applescript_str(text):
    """A string literal for AppleScript source."""
    return '"' + str(text).replace("\\", "\\\\").replace('"', '\\"') + '"'


def mac_app_running(app_path):
    """True when a process from inside this .app bundle is running."""
    if not app_path or not IS_MAC or sys.platform != "darwin":
        return False
    inner = os.path.join(app_path, "Contents", "MacOS") + "/"
    try:
        r = subprocess.run(["/bin/ps", "-axo", "comm="], capture_output=True, text=True, timeout=10)
    except Exception:
        return False
    return any(line.strip().startswith(inner) for line in r.stdout.splitlines())


def mac_launch_argv(app_path, extra_args=None):
    """open -W keeps 'open' alive while the app runs, so the launcher can watch it."""
    argv = ["/usr/bin/open", "-W", "-a", app_path]
    if extra_args:
        argv += ["--args"] + list(extra_args)
    return argv


def child_command(role):
    """How to start another Billet service (role 'gateway' or 'remote') with the same
    Python: inside the Mac app this is the app itself with --run-<role>."""
    if getattr(sys, "frozen", False):
        return [sys.executable, "--run-" + role]
    here = Path(__file__).resolve().parent
    script = here / "billet_mcp_server.py" if role == "gateway" else here / "remote" / "billet_remote_server.py"
    return [sys.executable, str(script)]
