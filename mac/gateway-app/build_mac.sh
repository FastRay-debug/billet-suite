#!/bin/bash
# Builds "Billet MCP Gateway.app" (one app for Apple Silicon AND Intel Macs) and its DMG.
# Runs on a Mac (the GitHub macOS build machine, or any Mac with internet).
#   1. python.org Python 3.12 (universal2), its installer signature checked
#   2. pinned build tools, every file hash-checked
#   3. PyInstaller -> the .app, ad-hoc signed, both CPU types checked
#   4. DMG with the app, an Applications shortcut and the read-me
set -euo pipefail
cd "$(dirname "$0")"
HERE="$(pwd)"
SUITE="$(cd ../.. && pwd)"
VERSION="0.7.0"
APP="Billet MCP Gateway"
OUT="$HERE/dist"
PY_VER="3.12.10"
PY_PKG="python-${PY_VER}-macos11.pkg"
PY="/Library/Frameworks/Python.framework/Versions/3.12/bin/python3.12"

rm -rf "$OUT" build work venv
mkdir -p "$OUT" work

if [ ! -x "$PY" ]; then
  curl -fsSL -o "work/$PY_PKG" "https://www.python.org/ftp/python/${PY_VER}/${PY_PKG}"
  # The installer must be signed by the Python Software Foundation and accepted by Apple.
  pkgutil --check-signature "work/$PY_PKG" | tee work/python-signature.txt
  grep -q "Developer ID Installer: Python Software Foundation" work/python-signature.txt
  sudo installer -pkg "work/$PY_PKG" -target / >/dev/null
fi
"$PY" -c "import sys, platform; print(sys.version); assert sys.version_info[:2] == (3, 12)"
lipo -archs "$PY" | tee work/python-archs.txt
grep -q arm64 work/python-archs.txt && grep -q x86_64 work/python-archs.txt

"$PY" -m venv venv
source venv/bin/activate
pip install -q --require-hashes --only-binary=:all: -r <(grep -v '^rumps' requirements-build.txt)
pip install -q --require-hashes --no-build-isolation --no-deps -r <(grep '^rumps' requirements-build.txt)
python -c "import rumps, Quartz, AppKit, ApplicationServices, PyInstaller; print('build tools ok')"

# The gateway files that ship inside the app (no tests, no Windows-only tooling).
STAGE="work/gateway"
mkdir -p "$STAGE"
rsync -a --exclude '__pycache__' --exclude 'test_*.py' --exclude '*.ps1' --exclude '*.bat' \
      --exclude 'logs' --exclude 'jobs' --exclude 'activity.json' --exclude '\\tmp*' \
      --exclude 'bridges/virtual-display' --exclude 'bridges/luna/node_modules' \
      "$SUITE/gateway/" "$STAGE/"
test -f "$STAGE/billet_mcp_server.py" && test -f "$STAGE/remote/billet_remote_mac.py" && test -f "$STAGE/billet_platform.py"

# Every module the gateway, Remote Control and the bridges import, so the frozen app has them.
HIDDEN=$(python - "$STAGE" <<'PYEOF'
import ast, pathlib, sys
mods = set()
for f in pathlib.Path(sys.argv[1]).rglob("*.py"):
    try:
        tree = ast.parse(f.read_text(encoding="utf-8", errors="ignore"))
    except SyntaxError:
        continue
    for n in ast.walk(tree):
        if isinstance(n, ast.Import):
            mods.update(a.name for a in n.names)
        elif isinstance(n, ast.ImportFrom) and n.module and n.level == 0:
            mods.add(n.module)
skip = {"bpy", "mathutils", "bmesh", "winreg", "msvcrt", "_winapi", "DaVinciResolveScript", "fusionscript",
        "Live", "_Framework", "ableton", "device", "midi", "transport", "mixer", "channels", "patterns",
        "playlist", "arrangement", "ui", "general", "plugins", "flpianoroll", "billet_platform",
        "billet_remote_mac", "billet_remote_server", "billet_mcp_server", "obs_client", "spotify_client",
        "ollama_client", "billet_ptsl_bridge", "grpc", "PTSL_pb2", "PTSL_pb2_grpc", "websocket", "requests"}
import importlib.util
out = []
for m in sorted(mods):
    top = m.split(".")[0]
    if top in skip or m in skip:
        continue
    try:
        if importlib.util.find_spec(top) is not None:
            out.append(m)
    except Exception:
        pass
print(" ".join("--hidden-import=" + m for m in out))
PYEOF
)
echo "hidden imports: $HIDDEN" > work/hidden-imports.txt

# App icon from the Billet icon.
ICONSET=work/AppIcon.iconset
mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s AppIcon-1024.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) AppIcon-1024.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o work/AppIcon.icns

pyinstaller --noconfirm --clean --windowed --name "$APP" \
  --osx-bundle-identifier com.billetaudioworks.mcpgateway \
  --target-arch universal2 --icon "$HERE/work/AppIcon.icns" \
  --distpath "$OUT" --workpath work/pyi --specpath work \
  --add-data "$HERE/$STAGE:gateway" \
  --add-data "$HERE/menubar.png:." --add-data "$HERE/menubar@2x.png:." \
  --hidden-import rumps --hidden-import Quartz --hidden-import AppKit --hidden-import Foundation \
  --hidden-import ApplicationServices --hidden-import objc --hidden-import runpy \
  $HIDDEN \
  billet_gateway_app.py >work/pyinstaller.log 2>&1 || { tail -60 work/pyinstaller.log; exit 1; }

BUNDLE="$OUT/$APP.app"
PLIST="$BUNDLE/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $VERSION" "$PLIST" 2>/dev/null || /usr/libexec/PlistBuddy -c "Add :CFBundleVersion string $VERSION" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :LSUIElement bool true" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :LSMinimumSystemVersion string 11.0" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :NSHumanReadableCopyright string 'Billet Audio Works'" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :NSLocalNetworkUsageDescription string 'So the agent you connected over Tailscale can reach Billet MCP Gateway on this Mac.'" "$PLIST"

# Ad-hoc signature (free; Apple's paid Developer ID is what removes the 'unidentified developer' step).
codesign --force --deep --sign - "$BUNDLE"
codesign --verify --deep --strict "$BUNDLE"
MAIN="$BUNDLE/Contents/MacOS/$APP"
lipo -archs "$MAIN" | tee work/app-archs.txt
grep -q arm64 work/app-archs.txt && grep -q x86_64 work/app-archs.txt
# every native library inside must carry both CPU types too
BAD=$(find "$BUNDLE" -type f \( -name '*.so' -o -name '*.dylib' \) -exec sh -c 'a=$(lipo -archs "$1" 2>/dev/null); case "$a" in *arm64*x86_64*|*x86_64*arm64*) ;; *) echo "$1: $a";; esac' _ {} \;)
if [ -n "$BAD" ]; then echo "NOT UNIVERSAL:"; echo "$BAD"; exit 1; fi

# DMG: the app, an Applications shortcut, the read-me.
DMGROOT=work/dmg
mkdir -p "$DMGROOT"
cp -R "$BUNDLE" "$DMGROOT/"
ln -s /Applications "$DMGROOT/Applications"
cp "$HERE/READ ME FIRST.txt" "$DMGROOT/"
hdiutil create -quiet -volname "$APP" -srcfolder "$DMGROOT" -ov -format UDZO "$OUT/Billet-MCP-Gateway-$VERSION-Mac.dmg"
hdiutil verify -quiet "$OUT/Billet-MCP-Gateway-$VERSION-Mac.dmg"
shasum -a 256 "$OUT/Billet-MCP-Gateway-$VERSION-Mac.dmg" | tee "$OUT/Billet-MCP-Gateway-$VERSION-Mac.dmg.sha256"
du -sh "$BUNDLE" "$OUT"/*.dmg
echo "BUILD OK"
