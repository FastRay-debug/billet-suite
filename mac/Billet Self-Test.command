#!/bin/sh
# Double-click to test Billet Suite on this Mac. Changes nothing on the computer.
cd "$(dirname "$0")/.." || exit 1
PY=""
for c in python3 /opt/homebrew/bin/python3 /usr/local/bin/python3 /Library/Frameworks/Python.framework/Versions/Current/bin/python3; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 9) else 1)' 2>/dev/null; then PY="$c"; break; fi
done
if [ -z "$PY" ]; then
  echo "Python 3.9 or newer was not found."
  echo "Install it from https://www.python.org/downloads/ then double-click this again."
  echo; printf "Press Return to close. "; read _; exit 1
fi
"$PY" mac/selftest.py
echo; printf "Press Return to close. "; read _
