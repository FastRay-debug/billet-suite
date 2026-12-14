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
VERSION="0.9.0"
STUDIO_VER="5.14.48"   # davinci-resolve-mcp (MIT): the DaVinci Resolve bridge
STUDIO_SHA512="OTsYONd98jLsgI9vn2IFLPSClp5OqaglM+A5QpPSxeRVc2Vm+fQ4o/Z4z0651l948CgE0zrGviRAAZtlvDktzw=="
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
      --exclude '.npmrc' --exclude '.env' --exclude '.billet-mcp-token' --exclude '*.token' \
      "$SUITE/gateway/" "$STAGE/"
test -f "$STAGE/billet_mcp_server.py" && test -f "$STAGE/remote/billet_remote_mac.py" && test -f "$STAGE/billet_platform.py"

# ---- DaVinci Resolve bridge: the published npm package, checked against npm's own sha512.
curl -fsSL -o work/drmcp.tgz "https://registry.npmjs.org/davinci-resolve-mcp/-/davinci-resolve-mcp-${STUDIO_VER}.tgz"
GOT=$(openssl dgst -sha512 -binary work/drmcp.tgz | base64)
[ "$GOT" = "$STUDIO_SHA512" ] || { echo "davinci-resolve-mcp checksum mismatch: $GOT"; exit 1; }
mkdir -p work/drmcp && tar -xzf work/drmcp.tgz -C work/drmcp
STUDIO="work/studio-bridge"
mkdir -p "$STUDIO"
for d in src resolve-advanced scripts bin examples LICENSE package.json requirements.txt install.py; do
  [ -e "work/drmcp/package/$d" ] && cp -R "work/drmcp/package/$d" "$STUDIO/"
done
find "$STUDIO" -name '__pycache__' -prune -exec rm -rf {} +
test -f "$STUDIO/src/server.py"

# Its Python packages: every file hash-checked. Chip-specific ones are fused into universal2.
python -m venv work/delocate-venv
work/delocate-venv/bin/pip install -q --require-hashes --only-binary=:all: -r requirements-delocate.txt
for arch in arm64 x86_64; do
  if [ $arch = arm64 ]; then PLAT=(--platform macosx_11_0_arm64); else PLAT=(--platform macosx_10_12_x86_64 --platform macosx_10_13_x86_64 --platform macosx_10_9_x86_64 --platform macosx_11_0_x86_64); fi
  pip download -q --require-hashes --only-binary=:all: --no-deps --python-version 3.12 --implementation cp \
      "${PLAT[@]}" -d "work/wheels-$arch" -r requirements-studio.txt
done
mkdir -p work/wheels-u2
for w in work/wheels-arm64/*.whl; do
  name=$(basename "$w")
  case "$name" in
    *-none-any.whl|*universal2*.whl) cp "$w" work/wheels-u2/ ;;
    *)
      dist=${name%%-*}
      other=$(ls work/wheels-x86_64/"$dist"-*.whl)
      work/delocate-venv/bin/delocate-merge "$w" "$other" -w work/wheels-u2 >/dev/null
      ;;
  esac
done
ls work/wheels-u2 | tee work/studio-wheels.txt
LIBS="work/studio-libs"
pip install -q --no-deps --no-index --no-compile --target "$LIBS" work/wheels-u2/*.whl
rm -rf "$LIBS/bin"
python - "$LIBS" "$STUDIO" <<'PYEOF'
import sys
sys.path[:0] = [sys.argv[1], sys.argv[2]]
import mcp, pydantic_core, rpds, cffi, cryptography.hazmat.bindings._rust, uvicorn, starlette, aaf2
print("studio packages import ok")
PYEOF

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
# The DaVinci Resolve server runs from its own folder, so the app must carry the standard library it uses.
skip_std = {"tkinter", "turtle", "turtledemo", "idlelib", "test", "lib2to3", "ensurepip", "venv", "pydoc_data",
            "msilib", "winreg", "msvcrt", "_winapi", "nt", "winsound", "_msi", "_overlapped", "antigravity",
            "this", "_tkinter", "curses", "_curses", "_curses_panel", "readline", "nis", "ossaudiodev",
            "spwd", "crypt", "_crypt", "xxsubtype", "_testcapi", "_testinternalcapi", "_testbuffer",
            "_testimportmultiple", "_testmultiphase", "_ctypes_test", "_xxtestfuzz", "_testclinic", "_testsinglephase",
            "__phello__", "_scproxy" if sys.platform != "darwin" else "_x"}
for m in sorted(sys.stdlib_module_names):
    if m in skip_std or m.startswith("_test"):
        continue
    try:
        if importlib.util.find_spec(m) is not None:
            out.append(m)
    except Exception:
        pass
print(" ".join("--hidden-import=" + m for m in sorted(set(out))))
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
  --add-data "$HERE/$STUDIO:studio-bridge" --add-data "$HERE/$LIBS:studio-libs" \
  --collect-submodules asyncio --collect-submodules email --collect-submodules http --collect-submodules xml \
  --collect-submodules json --collect-submodules concurrent --collect-submodules logging --collect-submodules urllib \
  --collect-submodules importlib --collect-submodules multiprocessing --collect-submodules sqlite3 \
  --collect-submodules ctypes --collect-submodules encodings --collect-submodules unittest --collect-submodules wsgiref \
  --collect-submodules zoneinfo --collect-submodules html --collect-submodules dbm --collect-submodules collections \
  $HIDDEN \
  billet_gateway_app.py >work/pyinstaller.log 2>&1 || { tail -60 work/pyinstaller.log; exit 1; }

BUNDLE="$OUT/$APP.app"
PLIST="$BUNDLE/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $VERSION" "$PLIST" 2>/dev/null || /usr/libexec/PlistBuddy -c "Add :CFBundleVersion string $VERSION" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :LSUIElement bool true" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :LSMinimumSystemVersion string 11.0" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :NSHumanReadableCopyright string 'Billet Audio Works'" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :NSAppleEventsUsageDescription string 'So the agent can run its After Effects and Photoshop jobs inside those apps when you ask it to.'" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :NSLocalNetworkUsageDescription string 'So the agent you connected over Tailscale can reach Billet MCP Gateway on this Mac.'" "$PLIST"

# Nothing that can hold a credential ships in the app (0.9.0: the 0.8.0 app carried an npm .npmrc).
LEAKS=$(find "$BUNDLE" \( -name '.npmrc' -o -name '.env' -o -name '.billet-mcp-token' -o -name '*.token' \
        -o -name '.mcp-token' -o -name 'id_rsa*' -o -name '*.p12' \) -print)
# .pem/.key files: public CA bundles (certifi's cacert.pem) are fine; anything holding a private key is not
LEAKS="$LEAKS$(find "$BUNDLE" \( -name '*.pem' -o -name '*.key' \) -exec grep -l 'PRIVATE KEY' {} + 2>/dev/null)"
if [ -n "$LEAKS" ]; then echo "CREDENTIAL-STYLE FILES IN THE APP:"; echo "$LEAKS"; exit 1; fi
if grep -rIlE '(_authToken|npm_[A-Za-z0-9]{36}|ghp_[A-Za-z0-9]{36}|github_pat_|sk-[A-Za-z0-9]{20,}|tskey-)' "$BUNDLE/Contents/Resources/gateway" 2>/dev/null; then
  echo "TOKEN-LIKE TEXT IN THE SHIPPED GATEWAY FILES (above)"; exit 1
fi
echo "credential scan: clean"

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
