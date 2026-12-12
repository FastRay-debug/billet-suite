#!/usr/bin/env python3
"""Build Billet-Suite-Setup.exe and the delivery zip.

Needs: makensis (NSIS 3) and the official Python embeddable zip for Windows.
    python tools/build_installer.py --python-zip path/to/python-3.12.10-embed-amd64.zip

The Python zip is checked against a pinned SHA-256, so a swapped or damaged
download cannot end up inside the installer.
"""
import argparse
import hashlib
import re
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / "build"
PYTHON_SHA256 = {"python-3.12.10-embed-amd64.zip": "4acbed6dd1c744b0376e3b1cf57ce906f9dc9e95e68824584c8099a63025a3c3"}
# Sharper "best moments" (focus and faces). Official PyPI wheels, pinned the same way.
# opencv-python-headless is Apache 2.0, numpy is BSD-3-Clause.
WHEELS = {"numpy-2.2.6-cp312-cp312-win_amd64.whl": "c1f9540be57940698ed329904db803cf7a402f3fc200bfe599334c9bd84a40b2",
          "opencv_python_headless-4.14.0.94-cp37-abi3-win_amd64.whl": "cbed65415b8f6a9541c705afe3e64795840524d0ff3bc58f507826284a1dc64b"}
SKIP = shutil.ignore_patterns("__pycache__", "*.pyc", "test_*.py", "queue", "logs", "*.part.*", "look-sample.html")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--python-zip", required=True)
    ap.add_argument("--wheels", required=True, help="folder holding the pinned numpy and OpenCV wheels")
    args = ap.parse_args()
    pz = Path(args.python_zip)
    want = PYTHON_SHA256.get(pz.name)
    got = hashlib.sha256(pz.read_bytes()).hexdigest()
    if want is None or got != want:
        sys.exit("refused: %s is not the pinned Python package (sha256 %s)" % (pz.name, got))
    version = re.search(r'^VERSION = "([0-9.]+)"', (ROOT / "web" / "billet_web.py").read_text(), re.M).group(1)
    payload = BUILD / "payload"
    if BUILD.exists():
        shutil.rmtree(BUILD)
    payload.mkdir(parents=True)
    with zipfile.ZipFile(pz) as z:
        z.extractall(payload / "python")
    site = payload / "python" / "Lib" / "site-packages"
    site.mkdir(parents=True)
    for name, sha in WHEELS.items():
        w = Path(args.wheels) / name
        if not w.is_file() or hashlib.sha256(w.read_bytes()).hexdigest() != sha:
            sys.exit("refused: %s is missing or is not the pinned wheel" % name)
        with zipfile.ZipFile(w) as z:
            z.extractall(site)
    pth = next((payload / "python").glob("python3*._pth"))
    lines = pth.read_text().splitlines()
    if "Lib\\site-packages" not in lines:
        lines.insert(1, "Lib\\site-packages")
    pth.write_text("\n".join(lines) + "\n")
    shutil.copytree(ROOT / "web", payload / "web", ignore=SKIP)
    (payload / "bridge").mkdir()
    for f in ("bridge.py", "schema.json", "README.md"):
        shutil.copy(ROOT / "bridge" / f, payload / "bridge" / f)
    ed = payload / "quick-editor" / "editor"
    (ed / "scripts").mkdir(parents=True)
    shutil.copy(ROOT / "quick-editor/editor/scripts/BilletQuickEditor-Engine.py", ed / "scripts")
    shutil.copytree(ROOT / "quick-editor/editor/presets", ed / "presets", ignore=SKIP)
    shutil.copy(ROOT / "quick-editor/editor/BilletAudioWorks-License.txt", ed)
    for f in ("LICENSE.txt", "CHANGELOG.txt", "README.txt"):
        shutil.copy(ROOT / "installer" / f, payload / f)
    # nothing secret, nothing half-built
    for p in payload.rglob("*"):
        if p.is_file() and re.search(r"token|\.pem$|\.key$|approver|web-key", p.name, re.I) and "python" not in p.parts:
            sys.exit("refused: %s looks like a secret and must not ship" % p)
    r = subprocess.run(["makensis", "-V2", "-DVERSION=" + version, "Billet-Suite-Setup.nsi"], cwd=ROOT / "installer",
                       capture_output=True, text=True)
    print(r.stdout[-1500:], r.stderr[-800:])
    exe = BUILD / "Billet-Suite-Setup.exe"
    if r.returncode != 0 or not exe.is_file():
        sys.exit("makensis failed")
    if "warning" in (r.stdout + r.stderr).lower():
        sys.exit("makensis reported warnings: fix them before shipping")
    out = BUILD / ("Billet-Suite-%s-Windows.zip" % version)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        z.write(exe, "Billet-Suite-Setup.exe")
        for f in ("README.txt", "LICENSE.txt", "CHANGELOG.txt"):
            z.write(ROOT / "installer" / f, f)
    print("built %s (%.1f MB), setup sha256 %s" % (out, out.stat().st_size / 1048576, hashlib.sha256(exe.read_bytes()).hexdigest()))


if __name__ == "__main__":
    main()
