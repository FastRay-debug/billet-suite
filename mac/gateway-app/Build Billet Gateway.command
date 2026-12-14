#!/bin/bash
# Billet MCP Gateway 0.9.0 - build it on THIS Mac, test it like a fresh download, show the SHA-256.
# Takes about 15 minutes. Needs internet. It may ask for your Mac password once (to install
# python.org Python 3.12, signed by the Python Software Foundation) - type it here, in Terminal.
set -uo pipefail
cd "$(dirname "$0")"
KIT="$(pwd)"
APP="Billet MCP Gateway"
VERSION="0.9.0"
REPORT="$HOME/Desktop/Billet Gateway $VERSION Build Report.txt"
say() { echo "$*" | tee -a "$REPORT"; }
: > "$REPORT"
say "Billet MCP Gateway $VERSION - build report ($(date))"
say "Mac: $(sw_vers -productName) $(sw_vers -productVersion), chip $(uname -m)"
say ""

# 1. Apple's command line tools (codesign, lipo, hdiutil come with macOS; git/clang come with these)
if ! xcode-select -p >/dev/null 2>&1; then
  say "Apple's Command Line Tools are not installed. A window opens to install them (free, ~5 min)."
  say "When it finishes, double-click this file again."
  xcode-select --install
  read -r -p "Press Return to close." _; exit 1
fi

# 1b. python.org Python 3.12 (universal) - installed here, in the open, so the password prompt shows
PY="/Library/Frameworks/Python.framework/Versions/3.12/bin/python3.12"
if [ ! -x "$PY" ]; then
  say "Installing python.org Python 3.12.10 (signed by the Python Software Foundation)..."
  PKG="$KIT/python-3.12.10-macos11.pkg"
  curl -fsSL -o "$PKG" "https://www.python.org/ftp/python/3.12.10/python-3.12.10-macos11.pkg" || { say "Download failed - check the internet."; read -r -p "Press Return." _; exit 1; }
  if ! pkgutil --check-signature "$PKG" | grep -q "Developer ID Installer: Python Software Foundation"; then
    say "The Python installer is NOT signed by the Python Software Foundation - stopping."; read -r -p "Press Return." _; exit 1
  fi
  say "Your Mac password is needed once to install it (nothing shows while you type):"
  sudo installer -pkg "$PKG" -target / || { say "Python install failed."; read -r -p "Press Return." _; exit 1; }
fi

# 2. Build (the same script the GitHub Mac machines run)
say "STEP 1 of 4 - building (10-15 min)..."
if ! bash "$KIT/mac/gateway-app/build_mac.sh" > "$KIT/build.log" 2>&1; then
  say "BUILD FAILED. Last lines:"; tail -30 "$KIT/build.log" | tee -a "$REPORT"
  read -r -p "Press Return to close." _; exit 1
fi
grep -E "credential scan|arm64|BUILD OK" "$KIT/build.log" | tee -a "$REPORT"
DIST="$KIT/mac/gateway-app/dist"
DMG="$DIST/Billet-MCP-Gateway-$VERSION-Mac.dmg"
BUILT="$DIST/$APP.app"

# 3. Self-test of the built app (gateway, token, listeners, screenshot scope, access log, Keychain)
say ""; say "STEP 2 of 4 - self-test..."
"$BUILT/Contents/MacOS/$APP" --selftest "$KIT/selftest.txt" >/dev/null 2>&1
cat "$KIT/selftest.txt" | tee -a "$REPORT"

# 4. Fresh-download test: mark a copy of the DMG exactly like Safari/Chrome do
say ""; say "STEP 3 of 4 - testing it like a fresh download..."
Q="$KIT/downloaded-copy.dmg"; cp "$DMG" "$Q"
xattr -w com.apple.quarantine "0083;$(printf %x $(date +%s));Safari;$(uuidgen)" "$Q"
MNT=$(hdiutil attach -nobrowse -readonly "$Q" | awk -F'\t' '/\/Volumes\//{print $NF}')
say "DMG holds: $(ls -A "$MNT" | tr '\n' ' ')"
say "credential-style files in the app: $(find "$MNT/$APP.app" \( -name .npmrc -o -name .env -o -name .billet-mcp-token \) | wc -l | tr -d ' ')"
say "app signature: $(codesign --verify --deep --strict "$MNT/$APP.app" 2>&1 && echo OK)"
say "architectures: $(lipo -archs "$MNT/$APP.app/Contents/MacOS/$APP")"
say "Gatekeeper on a downloaded copy: $(spctl -a -vv -t exec "$MNT/$APP.app" 2>&1 | head -2 | tr '\n' ' ')"
say "  (expected: rejected - ad-hoc signed, no Apple Developer ID; Open Anyway is needed once for downloaded copies)"
hdiutil detach -quiet "$MNT"; rm -f "$Q"

# 5. Hash
say ""; say "STEP 4 of 4 - SHA-256 of the DMG:"
shasum -a 256 "$DMG" | tee -a "$REPORT"
say ""
say "TO INSTALL: quit the old Billet MCP Gateway if it is open, then open the DMG (Finder window opens)"
say "and drag the app to Applications, replacing the old one. Because you built it on this Mac it is"
say "not quarantined, so it opens with a normal double-click. The first time, 0.9.0 moves your token"
say "into the Keychain; use 'New Token' in the menu if you want a fresh one."
open -R "$DMG"
open "$REPORT"
read -r -p "Done. Press Return to close." _
