"""CI helper: one line about a gateway tool answer (no token, nothing secret)."""
import json
import sys

KEYS = ("ok", "error", "note", "started_by", "version", "screenshot_available", "mac_permissions",
        "message", "data", "saved", "found", "fix", "status", "install_warning", "already_running", "launched")
try:
    d = json.load(open(sys.argv[1]))
    print({k: d.get(k) for k in KEYS if k in d})
except Exception as exc:
    print("could not read %s: %s" % (sys.argv[1], exc))
