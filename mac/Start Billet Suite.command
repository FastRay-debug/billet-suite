#!/bin/sh
# Double-click to start Billet Suite and open it in your browser.
# Keep this window open while you use it. Close it to stop.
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
PORT=8010
( sleep 2; if command -v open >/dev/null 2>&1; then open "http://127.0.0.1:$PORT"; elif command -v xdg-open >/dev/null 2>&1; then xdg-open "http://127.0.0.1:$PORT"; fi ) &
echo "Billet Suite is starting. Your browser will open http://127.0.0.1:$PORT"
echo "Keep this window open. Close it to stop Billet Suite."
exec "$PY" web/billet_web.py --port "$PORT"
