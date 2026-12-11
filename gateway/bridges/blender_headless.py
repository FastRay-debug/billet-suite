#!/usr/bin/env python3
"""Billet MCP Gateway — Blender headless runner (tower).

Runs Blender in the background (no GUI) with a Billet parts script, for
when Blender is not open with the add-on server running. Stdlib only.

    python3 blender_headless.py --script Billet-Parts-Blender.py
    python3 blender_headless.py --blend scene.blend --script render.py --render
    python3 blender_headless.py --list

Detection follows Fast's standing rule: never hard-code one install.
Blender is found generally, in order: BILLET_BLENDER_EXE env, --blender
flag, the config candidate list (Program Files 5.3 / 4.3 / 4.2 / 4.1 /
4.0, Program Files (x86), %LOCALAPPDATA%, %USERPROFILE%), then PATH.
What was checked is printed, and if nothing is found the script says so
instead of pretending success.

Script safety mirrors the gateway: a script must live under an
allowlist dir — the 3D Library (BILLET_3D_LIBRARY env or
C:\\Rap Tyght\\AI\\3D Library), the Billet MCP / Editor scripts dirs,
or the folder this runner ships in (mcp/bridges). Anything else is
refused with the allowlist printed.

Usage:
    --script NAME_OR_PATH   script file to run with --python (required
                            unless --list)
    --blend FILE            .blend to open first
    --render                render a still after the script (-f 1)
    --render-animation      render the animation after the script (-a)
    --output PATH           render output path (-o)
    --frame N               frame for --render (default 1)
    --blender PATH          Blender exe override
    --extra-args ...        extra args passed after '--' to the script
    --timeout SECONDS       kill the run after this long (default 600)
    --list                  list the Blender installs found and exit
"""
import argparse
import os
import pathlib
import shutil
import subprocess
import sys

DEFAULT_LIBRARY = r"C:\Rap Tyght\AI\3D Library"
# PITFALL (v1.2.7 audit): the old defaults were Fast's tower paths
# (C:\Users\Dell). Now the fallback is the CURRENT user's home folder.
# (On a real Windows machine the env vars are always set; this fallback
# is only hit in tests / broken environments.)
WIN_DEFAULTS = {
    "PROGRAMFILES": r"C:\Program Files",
    "PROGRAMFILES(X86)": r"C:\Program Files (x86)",
}

EXE_CANDIDATES = [
    r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe",
    r"C:\Program Files\Blender Foundation\Blender 4.3\blender.exe",
    r"C:\Program Files\Blender Foundation\Blender 4.2\blender.exe",
    r"C:\Program Files\Blender Foundation\Blender 4.1\blender.exe",
    r"C:\Program Files\Blender Foundation\Blender 4.0\blender.exe",
    r"C:\Program Files (x86)\Blender Foundation\Blender 5.3\blender.exe",
    r"%LOCALAPPDATA%\Blender Foundation\Blender 5.3\blender.exe",
    r"%USERPROFILE%\Blender Foundation\Blender 5.3\blender.exe",
]


def expand_win(path):
    import re

    def repl(m):
        name = m.group(1).upper()
        v = os.environ.get(name) or os.environ.get(name.lower())
        if v:
            return v
        if name == "LOCALAPPDATA":
            return str(pathlib.Path.home() / "AppData" / "Local")
        if name == "USERPROFILE":
            return str(pathlib.Path.home())
        return WIN_DEFAULTS.get(name, "%" + name + "%")
    return re.sub(r"%([^%]+)%", repl, path)


def find_blenders():
    """Return (found_exe_or_None, checked_list)."""
    checked, found = [], None
    env_exe = os.environ.get("BILLET_BLENDER_EXE", "")
    for cand in ([env_exe] if env_exe else []) + EXE_CANDIDATES:
        if not cand:
            continue
        expanded = expand_win(cand)
        exists = os.path.isfile(expanded)
        checked.append({"checked": cand, "expanded": expanded,
                        "exists": exists})
        if found is None and exists:
            found = expanded
    which = shutil.which("blender")
    checked.append({"checked": "PATH: blender", "expanded": which or "",
                    "exists": bool(which)})
    if found is None and which:
        found = which
    return found, checked


def allowlist_dirs():
    lib = os.environ.get("BILLET_3D_LIBRARY") or DEFAULT_LIBRARY
    dirs = [expand_win(lib),
            expand_win(r"%LOCALAPPDATA%\Billet Audio Works\MCP\scripts"),
            expand_win(r"%LOCALAPPDATA%\Billet Audio Works\Editor\scripts"),
            os.path.dirname(os.path.abspath(__file__))]
    return [os.path.normcase(os.path.abspath(d)) for d in dirs]


def resolve_script(script, checked):
    """Resolve a bare name or path against the allowlist. Returns path or None."""
    allowed = allowlist_dirs()
    expanded = expand_win(script)
    candidates = []
    if os.path.isabs(expanded):
        candidates.append(expanded)
    else:
        candidates.append(os.path.abspath(expanded))
        for d in allowed:
            candidates.append(os.path.join(d, script))
    for cand in candidates:
        if os.path.isfile(cand):
            norm = os.path.normcase(os.path.abspath(cand))
            if any(norm.startswith(d + os.sep) or norm == d for d in allowed):
                return cand
            return None  # exists but outside the allowlist
    return None


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--script", default="")
    ap.add_argument("--blend", default="")
    ap.add_argument("--render", action="store_true")
    ap.add_argument("--render-animation", action="store_true")
    ap.add_argument("--output", default="")
    ap.add_argument("--frame", type=int, default=1)
    ap.add_argument("--blender", default="")
    ap.add_argument("--timeout", type=int, default=600)
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--extra-args", nargs=argparse.REMAINDER, default=[])
    args = ap.parse_args()

    exe, checked = find_blenders()
    if args.blender:
        expanded = expand_win(args.blender)
        checked.insert(0, {"checked": args.blender, "expanded": expanded,
                           "exists": os.path.isfile(expanded)})
        exe = expanded if os.path.isfile(expanded) else None
    if args.list:
        print("Blender installs checked:")
        for c in checked:
            print(f"  {'FOUND ' if c['exists'] else 'no    '} {c['expanded']}")
        print(f"Selected: {exe or 'NONE FOUND'}")
        return 0 if exe else 1
    if not exe:
        print("Blender NOT FOUND. Checked:", flush=True)
        for c in checked:
            print(f"  {c['expanded']} (exists: {c['exists']})")
        print("Install Blender 4.0+ or set BILLET_BLENDER_EXE / --blender.")
        return 1
    if not args.script:
        print("--script is required (unless --list).")
        return 2
    script = resolve_script(args.script, checked)
    if script is None:
        print(f"Script refused: '{args.script}' is not under the allowlist.")
        print("Allowlist dirs:")
        for d in allowlist_dirs():
            print(f"  {d}")
        print("Put the script in the 3D Library or the Billet MCP scripts "
              "dir — never an arbitrary path.")
        return 2
    if args.blend and not os.path.isfile(expand_win(args.blend)):
        print(f"Blend file not found: {args.blend}")
        return 2

    cmd = [exe, "--background"]
    if args.blend:
        cmd += [expand_win(args.blend)]
    cmd += ["--python", script]
    if args.output:
        cmd += ["-o", expand_win(args.output)]
    if args.render_animation:
        cmd += ["-a"]
    elif args.render:
        cmd += ["-f", str(args.frame)]
    if args.extra_args:
        extra = [a for a in args.extra_args if a != "--"]
        if extra:
            cmd += ["--"] + extra
    print(f"Blender: {exe}")
    print(f"Script: {script}")
    print("Command: " + " ".join(f'"{c}"' if " " in c else c for c in cmd))
    try:
        proc = subprocess.run(cmd, timeout=args.timeout)
    except subprocess.TimeoutExpired:
        print(f"Blender run timed out after {args.timeout}s — killed.")
        return 124
    print(f"Blender exited with code {proc.returncode}.")
    return proc.returncode


if __name__ == "__main__":
    sys.exit(main())
