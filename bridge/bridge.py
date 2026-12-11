#!/usr/bin/env python3
"""Billet Muse-Claude Bridge.

A file-based messenger between two agents (muse, claude) with Fast as the
only approver. Standard library only. No server, no port, no network calls,
and nothing in a message is ever executed.

All state lives under ONE root folder (see Bridge.paths) plus one PIN file
outside the repo. Tests must redirect both.
"""
import argparse
import datetime as dt
import getpass
import hashlib
import hmac
import json
import os
import re
import secrets
import sys
import time
from contextlib import contextmanager
from pathlib import Path

VERSION = "1.2.0"
AGENTS = ("muse", "claude")
KINDS = ("review", "task", "note", "reply")
MSG_STATUSES = ("unread", "read", "done")
TASK_STATUSES = ("open", "in-progress", "blocked", "approved", "done")
VERDICTS = ("pass", "needs-work", "blocked")
GATED_ACTIONS = ("deploy", "push", "execute", "build-exe", "install")
APPROVAL_DAYS = 7
CLOCK_SKEW = dt.timedelta(minutes=5)
MAX_BODY = 20000
MAX_SUBJECT = 200
MAX_FILES = 20
ID_RE = re.compile(r"^(muse|claude)-\d{8}T\d{6}Z-[0-9a-f]{6}$")
MSG_KEYS = {"id", "from", "to", "timestamp", "kind", "subject", "body",
            "files", "requires_approval", "status"}

EXIT_OK, EXIT_REFUSED, EXIT_NOT_APPROVED = 0, 2, 3

# Safety net only. It cannot catch every secret: never paste one.
SECRET_PATTERNS = [
    (r"(?i)\bbearer\s+[A-Za-z0-9._~+/=-]{8,}", "Bearer token"),
    (r"\bgh[pousr]_[A-Za-z0-9]{20,}", "GitHub token"),
    (r"\bgithub_pat_[A-Za-z0-9_]{20,}", "GitHub fine-grained token"),
    (r"\bsk-[A-Za-z0-9_-]{16,}", "sk- API key"),
    (r"\b(?:AKIA|ASIA)[0-9A-Z]{16}\b", "AWS access key"),
    (r"\bAIza[0-9A-Za-z_-]{30,}", "Google API key"),
    (r"\bxox[abprs]-[A-Za-z0-9-]{10,}", "Slack token"),
    (r"\bhf_[A-Za-z0-9]{20,}", "Hugging Face token"),
    (r"\bglpat-[A-Za-z0-9_-]{16,}", "GitLab token"),
    (r"-----BEGIN [A-Z ]*PRIVATE KEY-----", "private key"),
    (r"\beyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}", "JWT"),
    (r"(?i)\b(?:pass(?:word|wd)?|pwd|secret|token|api[_-]?key|access[_-]?key"
     r"|client[_-]?secret)\b\s*[:=]\s*\S{4,}", "credential assignment"),
    (r"(?i)\b[a-z][a-z0-9+.-]*://[^/\s:@]+:[^/\s:@]+@", "URL with a login in it"),
]
_SECRET_RES = [(re.compile(p), name) for p, name in SECRET_PATTERNS]

ROUTE_GATED = r"\b(deploy\w*|push\w*|exe|build-exe|install\w*|execut\w*|release\w*|ship\w*)\b"
ROUTE_CLAUDE = r"\b(review\w*|audit\w*|pitfall\w*|code\s*check)\b"
ROUTE_MUSE = r"\b(tower|live|blender|gateway|ollama|render\w*|3d|comfyui)\b"
ROUTE_DOCS = r"\b(docs?|readme|documentation|changelog)\b"


class BridgeError(Exception):
    """A refused action. The CLI prints it and exits 2."""


def find_secret(text):
    """Return the name of the first secret pattern found in text, else None."""
    for rx, name in _SECRET_RES:
        if rx.search(text):
            return name
    return None


def refuse_secrets(*texts):
    for t in texts:
        hit = find_secret(str(t))
        if hit:
            # Never echo the text itself: that would put the secret in a log.
            raise BridgeError("refused: looks like it contains a secret (%s). "
                              "Remove it and try again." % hit)


def clean_rel_path(p):
    """Accept only repo-relative paths. Returns the normalised forward-slash form."""
    if not isinstance(p, str) or not p or p != p.strip():
        raise BridgeError("refused: file path is empty or has stray spaces")
    if any(ord(c) < 32 for c in p):
        raise BridgeError("refused: file path has control characters")
    if p.startswith(("/", "\\", "~")) or re.match(r"^[A-Za-z]:", p):
        raise BridgeError("refused: file paths must be repo-relative, not absolute: %r" % p)
    parts = re.split(r"[\\/]", p)
    if ".." in parts:
        raise BridgeError("refused: '..' is not allowed in file paths: %r" % p)
    parts = [x for x in parts if x not in ("", ".")]
    if not parts:
        raise BridgeError("refused: file path points at nothing")
    return "/".join(parts)


def parse_ts(s):
    try:
        t = dt.datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ")
    except (TypeError, ValueError):
        raise BridgeError("bad timestamp: %r" % (s,))
    return t.replace(tzinfo=dt.timezone.utc)


def fmt_ts(t):
    return t.astimezone(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def sha256_bytes(b):
    return hashlib.sha256(b).hexdigest()


def validate_message(m):
    """Enforce schema.json by hand (stdlib has no JSON Schema validator)."""
    if not isinstance(m, dict) or set(m) != MSG_KEYS:
        raise BridgeError("message must have exactly these fields: %s" % ", ".join(sorted(MSG_KEYS)))
    if not isinstance(m["id"], str) or not ID_RE.match(m["id"]):
        raise BridgeError("bad message id")
    if m["from"] not in AGENTS or m["to"] not in AGENTS or m["from"] == m["to"]:
        raise BridgeError("from/to must be muse and claude, and different")
    if not m["id"].startswith(m["from"] + "-"):
        raise BridgeError("message id does not match its sender")
    parse_ts(m["timestamp"])
    if m["kind"] not in KINDS:
        raise BridgeError("kind must be one of: %s" % ", ".join(KINDS))
    if not isinstance(m["subject"], str) or not m["subject"].strip() or len(m["subject"]) > MAX_SUBJECT:
        raise BridgeError("subject must be 1-%d characters" % MAX_SUBJECT)
    if not isinstance(m["body"], str) or len(m["body"]) > MAX_BODY:
        raise BridgeError("body must be text of at most %d characters" % MAX_BODY)
    if not isinstance(m["files"], list) or len(m["files"]) > MAX_FILES:
        raise BridgeError("files must be a list of at most %d paths" % MAX_FILES)
    for f in m["files"]:
        if clean_rel_path(f) != f:
            raise BridgeError("file path is not in normal repo-relative form: %r" % f)
    if not isinstance(m["requires_approval"], bool):
        raise BridgeError("requires_approval must be true or false")
    if m["status"] not in MSG_STATUSES:
        raise BridgeError("status must be one of: %s" % ", ".join(MSG_STATUSES))
    refuse_secrets(m["subject"], m["body"], *m["files"])
    return m


class Bridge:
    def __init__(self, root=None, repo=None, pin_file=None):
        self.root = Path(root or os.environ.get("BRIDGE_ROOT") or Path(__file__).resolve().parent)
        self.repo = Path(repo or os.environ.get("BRIDGE_REPO") or self.root.parent)
        self.pin_file = Path(pin_file or os.environ.get("BRIDGE_PIN_FILE")
                             or Path.home() / ".billet-bridge" / "approver.json")
        # Injectable for tests. Never read from environment variables.
        self.now = lambda: dt.datetime.now(dt.timezone.utc)
        self._isatty = lambda: sys.stdin.isatty()
        self._getpass = getpass.getpass

    # ---- every file the bridge writes is listed here, nowhere else ----
    @property
    def paths(self):
        q = self.root / "queue"
        return {
            "queue": q, "inbox": q / "inbox", "outbox": q / "outbox", "done": q / "done",
            "tasks": q / "tasks.json", "reviews": q / "reviews.jsonl",
            "approvals": q / "approvals.json", "pitstop": q / "pitstop.jsonl",
            "lock": q / ".lock", "guard_log": self.root / "version-guard.log",
            "pin": self.pin_file, "pin_tries": self.pin_file.with_name(self.pin_file.name + ".tries"),
        }

    # ---- low-level file helpers ----
    def _atomic_write(self, path, data):
        path.parent.mkdir(parents=True, exist_ok=True)
        tmp = path.with_name(path.name + ".tmp-" + secrets.token_hex(4))
        with open(tmp, "wb") as f:
            f.write(data)
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp, path)

    def _write_json(self, path, obj):
        self._atomic_write(path, (json.dumps(obj, indent=2, ensure_ascii=False) + "\n").encode("utf-8"))

    def _read_json(self, path, default):
        if not path.exists():
            return default
        try:
            return json.loads(path.read_text(encoding="utf-8"))
        except (ValueError, UnicodeDecodeError):
            raise BridgeError("%s is not valid JSON (merge conflict or bad copy?). "
                              "Fix it by hand before going on." % path.name)

    def _append_line(self, path, obj):
        path.parent.mkdir(parents=True, exist_ok=True)
        with open(path, "a", encoding="utf-8", newline="\n") as f:
            f.write(json.dumps(obj, ensure_ascii=False) + "\n")

    @contextmanager
    def _lock(self):
        lp = self.paths["lock"]
        lp.parent.mkdir(parents=True, exist_ok=True)
        deadline = time.time() + 10
        while True:
            try:
                fd = os.open(str(lp), os.O_CREAT | os.O_EXCL | os.O_WRONLY)
                break
            except FileExistsError:
                try:
                    if time.time() - lp.stat().st_mtime > 30:
                        lp.unlink()
                        continue
                except FileNotFoundError:
                    continue
                if time.time() > deadline:
                    raise BridgeError("the queue is busy (locked by another run). Try again.")
                time.sleep(0.05)
        try:
            yield
        finally:
            os.close(fd)
            try:
                lp.unlink()
            except FileNotFoundError:
                pass

    def _pitstop(self, event, **data):
        rec = {"at": fmt_ts(self.now()), "event": event}
        rec.update(data)
        self._append_line(self.paths["pitstop"], rec)

    # ---- messages ----
    def _new_id(self, sender):
        # Time + random suffix. No shared counter: two agents on stale copies
        # of the queue can never mint the same id.
        return "%s-%s-%s" % (sender, self.now().strftime("%Y%m%dT%H%M%SZ"), secrets.token_hex(3))

    def send(self, sender, to, kind, subject, body="", files=(), requires_approval=False):
        msg = validate_message({
            "id": self._new_id(sender), "from": sender, "to": to,
            "timestamp": fmt_ts(self.now()), "kind": kind, "subject": subject,
            "body": body, "files": [clean_rel_path(f) for f in files],
            "requires_approval": bool(requires_approval or kind == "task"), "status": "unread",
        })
        with self._lock():
            self._write_json(self.paths["outbox"] / (msg["id"] + ".json"), msg)
        return msg

    def import_message(self, src):
        """Bring a message file from the other side into inbox/. Validated first."""
        try:
            msg = json.loads(Path(src).read_text(encoding="utf-8"))
        except (OSError, ValueError, UnicodeDecodeError):
            raise BridgeError("could not read that file as a JSON message")
        validate_message(msg)
        with self._lock():
            if msg["id"] in self._all_messages()[0]:
                raise BridgeError("message %s is already in the queue" % msg["id"])
            self._write_json(self.paths["inbox"] / (msg["id"] + ".json"), msg)
        return msg

    def _all_messages(self):
        """Return ({id: message}, [problems]).

        De-dup rule: a message can exist in more than one folder after a sync.
        done/ beats inbox/ beats outbox/, and inside one folder the further-
        along status wins. So an acked message never shows as unread again.
        """
        found, problems = {}, []
        for rank, folder in enumerate(("outbox", "inbox", "done")):
            d = self.paths[folder]
            if not d.is_dir():
                continue
            for p in sorted(d.glob("*.json")):
                try:
                    m = validate_message(json.loads(p.read_text(encoding="utf-8")))
                    if m["id"] != p.stem:
                        raise BridgeError("file name does not match message id")
                except (BridgeError, ValueError, UnicodeDecodeError, OSError) as e:
                    problems.append("%s/%s: %s" % (folder, p.name, e))
                    continue
                if folder == "done":
                    m["status"] = "done"
                key = (rank, MSG_STATUSES.index(m["status"]))
                if m["id"] not in found or key > found[m["id"]][0]:
                    found[m["id"]] = (key, m)
        return {k: v[1] for k, v in found.items()}, problems

    def messages(self, to=None, status=None):
        out = [m for m in self._all_messages()[0].values()
               if (to is None or m["to"] == to) and (status is None or m["status"] == status)]
        return sorted(out, key=lambda m: (m["timestamp"], m["id"]))

    def sync(self, agent):
        if agent not in AGENTS:
            raise BridgeError("agent must be muse or claude")
        return self.messages(to=agent, status="unread")

    def set_message_status(self, msg_id, by, status):
        if status not in ("read", "done"):
            raise BridgeError("status must be read or done")
        with self._lock():
            m = self._all_messages()[0].get(msg_id)
            if not m:
                raise BridgeError("no message with id %s" % msg_id)
            if by != m["to"]:
                raise BridgeError("only the recipient (%s) can mark this message" % m["to"])
            if MSG_STATUSES.index(status) <= MSG_STATUSES.index(m["status"]):
                return m
            m["status"] = status
            name = msg_id + ".json"
            if status == "done":
                self._write_json(self.paths["done"] / name, m)
                for folder in ("inbox", "outbox"):
                    p = self.paths[folder] / name
                    if p.exists():
                        p.unlink()
            else:
                for folder in ("inbox", "outbox"):
                    p = self.paths[folder] / name
                    if p.exists():
                        self._write_json(p, m)
        return m

    def notify(self, sender, event, detail=""):
        to = "claude" if sender == "muse" else "muse"
        if sender not in AGENTS:
            raise BridgeError("--from must be muse or claude")
        return self.send(sender, to, "note", "[auto-sync] %s" % event, detail)

    def review(self, sender, to, verdict, subject, body="", pitfalls=(), files=()):
        if verdict not in VERDICTS:
            raise BridgeError("verdict must be one of: %s" % ", ".join(VERDICTS))
        pitfalls = [str(p) for p in pitfalls]
        refuse_secrets(*pitfalls)
        text = body
        if pitfalls:
            text = (body + "\n\n" if body else "") + "Pitfalls:\n" + "\n".join("- " + p for p in pitfalls)
        msg = self.send(sender, to, "review", "[%s] %s" % (verdict, subject), text, files)
        rec = {"id": msg["id"], "from": sender, "to": to, "verdict": verdict, "pitfalls": pitfalls}
        with self._lock():
            self._append_line(self.paths["reviews"], rec)
            self._pitstop("review", **rec)
        # A review never applies its own findings. It is only a message.
        return msg

    # ---- tasks ----
    def _load_tasks(self):
        data = self._read_json(self.paths["tasks"], {"rev": 0, "tasks": []})
        if isinstance(data, list):  # board written by Muse's bridge v1.1.0
            data = {"rev": 0, "tasks": data}
        if not isinstance(data, dict) or not isinstance(data.get("tasks"), list) \
                or not isinstance(data.get("rev"), int) \
                or not all(isinstance(t, dict) and isinstance(t.get("id"), str)
                           and isinstance(t.get("title"), str)
                           and t.get("status") in TASK_STATUSES for t in data["tasks"]):
            raise BridgeError("tasks.json has the wrong shape. Fix it by hand.")
        return data

    def _save_tasks(self, data):
        data["rev"] += 1
        self._write_json(self.paths["tasks"], data)

    @staticmethod
    def _norm_title(t):
        return " ".join(t.lower().split())

    def _check_rev(self, data, expected_rev):
        if expected_rev is not None and expected_rev != data["rev"]:
            raise BridgeError("refused: the task board changed (rev %d, you read rev %d). "
                              "Sync and look again." % (data["rev"], expected_rev))

    def task_add(self, title, owner=None, by=None):
        title = " ".join(str(title).split())
        if not title or len(title) > MAX_SUBJECT:
            raise BridgeError("task title must be 1-%d characters" % MAX_SUBJECT)
        refuse_secrets(title)
        if owner is not None and owner not in AGENTS:
            raise BridgeError("owner must be muse or claude")
        with self._lock():
            data = self._load_tasks()
            for t in data["tasks"]:
                if t["status"] != "done" and self._norm_title(t["title"]) == self._norm_title(title):
                    raise BridgeError("refused: an open task with that title already exists (%s)" % t["id"])
            now = fmt_ts(self.now())
            task = {"id": "t-" + secrets.token_hex(3), "title": title, "owner": owner,
                    "status": "open", "created": now, "updated": now, "updated_by": by or owner}
            data["tasks"].append(task)
            self._save_tasks(data)
        return task

    def task_list(self):
        return self._load_tasks()

    def _find_task(self, data, task_id):
        for t in data["tasks"]:
            if t["id"] == task_id:
                return t
        raise BridgeError("no task with id %s" % task_id)

    def task_claim(self, task_id, owner, expected_rev=None):
        if owner not in AGENTS:
            raise BridgeError("owner must be muse or claude")
        with self._lock():
            data = self._load_tasks()
            self._check_rev(data, expected_rev)
            t = self._find_task(data, task_id)
            if t["status"] in ("done", "approved"):
                raise BridgeError("refused: task is already %s" % t["status"])
            if t.get("owner") not in (None, owner) and t["status"] == "in-progress":
                raise BridgeError("refused: %s is already working on this task" % t.get("owner"))
            t.update(owner=owner, status="in-progress", updated=fmt_ts(self.now()), updated_by=owner)
            self._save_tasks(data)
        return t

    def task_set(self, task_id, status, by, expected_rev=None, pin=None):
        if status not in TASK_STATUSES:
            raise BridgeError("status must be one of: %s" % ", ".join(TASK_STATUSES))
        if status == "approved" and pin is not None:
            if by != "fast":
                raise BridgeError("refused: only Fast can approve")
            self.check_pin_limited(pin)   # web board: Fast typed his PIN in the page
        elif status == "approved":
            self._require_fast(by)
        elif by not in AGENTS + ("fast",):
            raise BridgeError("--by must be muse, claude or fast")
        with self._lock():
            data = self._load_tasks()
            self._check_rev(data, expected_rev)
            t = self._find_task(data, task_id)
            if by in AGENTS and t.get("owner") not in (None, by) and t["status"] == "in-progress":
                raise BridgeError("refused: %s owns this task and is working on it" % t.get("owner"))
            t.update(status=status, updated=fmt_ts(self.now()), updated_by=by)
            self._save_tasks(data)
        return t

    # ---- Fast approval gate ----
    def _pin_hash(self, pin, salt):
        return hashlib.pbkdf2_hmac("sha256", pin.encode("utf-8"), bytes.fromhex(salt), 200000).hex()

    def set_pin(self):
        if not self._isatty():
            raise BridgeError("refused: the PIN can only be set by Fast typing at a keyboard")
        if self.pin_file.exists():
            self._check_pin(self._getpass("Current PIN: "))
        pin = self._getpass("New PIN (4+ characters): ")
        if len(pin) < 4:
            raise BridgeError("PIN must be at least 4 characters")
        if self._getpass("Type it again: ") != pin:
            raise BridgeError("the two PINs did not match")
        salt = secrets.token_hex(16)
        self._write_json(self.pin_file, {"salt": salt, "hash": self._pin_hash(pin, salt)})

    def _check_pin(self, pin):
        rec = self._read_json(self.pin_file, None)
        if not rec or not hmac.compare_digest(self._pin_hash(pin, rec["salt"]), rec["hash"]):
            raise BridgeError("refused: wrong PIN")

    def _require_fast(self, by):
        if by != "fast":
            raise BridgeError("refused: only Fast can approve")
        if not self._isatty():
            raise BridgeError("refused: approval must be typed by Fast at a keyboard, "
                              "not run by an agent or a script")
        if not self.pin_file.exists():
            raise BridgeError("refused: no approval PIN is set yet. Fast runs: bridge.py set-pin")
        self._check_pin(self._getpass("Fast's approval PIN: "))

    # ---- approval from the web board: Fast types his PIN in the page ----
    PIN_TRIES = 5
    PIN_LOCK_SECONDS = 300

    def _pin_guard_path(self):
        return self.pin_file.with_name(self.pin_file.name + ".tries")

    def check_pin_limited(self, pin):
        """Check the PIN with a lockout: 5 wrong tries locks approvals for 5 minutes.
        The counter lives next to the PIN file, outside the repo."""
        if not self.pin_file.exists():
            raise BridgeError("refused: no approval PIN is set yet")
        guard = self._pin_guard_path()
        try:
            st = json.loads(guard.read_text(encoding="utf-8"))
            st = {"n": int(st.get("n", 0)), "at": float(st.get("at", 0))}
        except (OSError, ValueError, TypeError, AttributeError):
            st = {"n": 0, "at": 0.0}
        now = self.now().timestamp()
        if st["n"] >= self.PIN_TRIES:
            wait = self.PIN_LOCK_SECONDS - (now - st["at"])
            if wait > 0:
                raise BridgeError("refused: too many wrong PINs. Try again in %d seconds." % int(wait + 1))
            st = {"n": 0, "at": 0.0}
        try:
            self._check_pin(str(pin))
        except BridgeError:
            self._write_json(guard, {"n": st["n"] + 1, "at": now})
            raise
        if st["n"]:
            self._write_json(guard, {"n": 0, "at": 0.0})

    def set_pin_web(self, new_pin, old_pin=None):
        if self.pin_file.exists():
            self.check_pin_limited(old_pin or "")
        if not isinstance(new_pin, str) or len(new_pin) < 4 or len(new_pin) > 128:
            raise BridgeError("PIN must be 4 to 128 characters")
        salt = secrets.token_hex(16)
        self._write_json(self.pin_file, {"salt": salt, "hash": self._pin_hash(new_pin, salt)})

    def approve_with_pin(self, pin, action, scope):
        scope = self._check_gate_args(action, scope)
        self.check_pin_limited(pin)
        rec = {"action": action, "scope": scope, "approved_by": "fast",
               "approved_at": fmt_ts(self.now()), "revoked": False}
        with self._lock():
            data = self._load_approvals()
            data["approvals"].append(rec)
            self._write_json(self.paths["approvals"], data)
            self._pitstop("approve", action=action, scope=scope, via="web")
        return rec

    def revoke_with_pin(self, pin, action, scope):
        scope = self._check_gate_args(action, scope)
        self.check_pin_limited(pin)
        with self._lock():
            data = self._load_approvals()
            n = 0
            for a in data["approvals"]:
                if isinstance(a, dict) and a.get("action") == action and a.get("scope") == scope \
                        and not a.get("revoked"):
                    a["revoked"] = True
                    n += 1
            self._write_json(self.paths["approvals"], data)
            self._pitstop("revoke", action=action, scope=scope, count=n, via="web")
        return n

    def current_approvals(self):
        """Approvals that would pass the gate right now, newest first."""
        out, now = [], self.now()
        for a in self._load_approvals()["approvals"]:
            if not isinstance(a, dict) or a.get("approved_by") != "fast" or a.get("revoked"):
                continue
            try:
                at = parse_ts(a.get("approved_at"))
            except BridgeError:
                continue
            if at > now + CLOCK_SKEW or now - at >= dt.timedelta(days=APPROVAL_DAYS):
                continue
            if a.get("action") in GATED_ACTIONS and isinstance(a.get("scope"), str):
                out.append({"action": a["action"], "scope": a["scope"], "approved_at": a["approved_at"],
                            "expires": fmt_ts(at + dt.timedelta(days=APPROVAL_DAYS))})
        return sorted(out, key=lambda r: r["approved_at"], reverse=True)

    @staticmethod
    def _check_gate_args(action, scope):
        if action not in GATED_ACTIONS:
            raise BridgeError("unknown gated action %r. Gated actions: %s" % (action, ", ".join(GATED_ACTIONS)))
        scope = (scope or "").strip()
        if not scope:
            raise BridgeError("a scope is required (for example a version: v1.3.11)")
        refuse_secrets(scope)
        return scope

    def _load_approvals(self):
        data = self._read_json(self.paths["approvals"], {"approvals": []})
        if not isinstance(data, dict) or not isinstance(data.get("approvals"), list):
            raise BridgeError("approvals.json has the wrong shape. Fix it by hand.")
        return data

    def approve(self, by, action, scope):
        scope = self._check_gate_args(action, scope)
        self._require_fast(by)
        rec = {"action": action, "scope": scope, "approved_by": "fast",
               "approved_at": fmt_ts(self.now()), "revoked": False}
        with self._lock():
            data = self._load_approvals()
            data["approvals"].append(rec)
            self._write_json(self.paths["approvals"], data)
            self._pitstop("approve", action=action, scope=scope)
        return rec

    def revoke(self, by, action, scope):
        scope = self._check_gate_args(action, scope)
        self._require_fast(by)
        with self._lock():
            data = self._load_approvals()
            n = 0
            for a in data["approvals"]:
                if isinstance(a, dict) and a.get("action") == action and a.get("scope") == scope \
                        and not a.get("revoked"):
                    a["revoked"] = True
                    n += 1
            self._write_json(self.paths["approvals"], data)
            self._pitstop("revoke", action=action, scope=scope, count=n)
        return n

    def gate(self, action, scope):
        """Return (approved, plain-language reason). Exact action + exact scope only."""
        scope = self._check_gate_args(action, scope)
        now = self.now()
        best = None
        for a in self._load_approvals()["approvals"]:
            if not isinstance(a, dict) or a.get("action") != action or a.get("scope") != scope:
                continue
            if a.get("approved_by") != "fast" or a.get("revoked"):
                continue
            try:
                at = parse_ts(a.get("approved_at"))
            except BridgeError:
                continue
            if at > now + CLOCK_SKEW:
                continue  # dated in the future: not trusted
            if now - at >= dt.timedelta(days=APPROVAL_DAYS):
                continue  # expired
            if best is None or at > best:
                best = at
        if best is None:
            return False, "NOT APPROVED: %s %s has no current approval from Fast" % (action, scope)
        expires = best + dt.timedelta(days=APPROVAL_DAYS)
        return True, "APPROVED: %s %s (by Fast, good until %s)" % (action, scope, fmt_ts(expires))

    # ---- version guard ----
    def guarded_write(self, rel_path, content, expected_sha256, by="unknown"):
        """Write only if the file still has the hash the writer read.

        expected_sha256 is the current file's SHA-256, or the word "new" for a
        file that must not exist yet.
        """
        rel = clean_rel_path(rel_path)
        parts = rel.split("/")
        if ".git" in parts:
            raise BridgeError("refused: will not write inside .git")
        repo = self.repo.resolve()
        target = (repo / rel).resolve()
        if repo not in target.parents:
            raise BridgeError("refused: that path leaves the repo")
        protected = [self.paths["queue"].resolve(), self.paths["guard_log"].resolve()]
        if any(target == p or p in target.parents for p in protected):
            raise BridgeError("refused: guarded-write cannot touch the bridge's own queue or logs")
        if isinstance(content, str):
            content = content.encode("utf-8")
        expected = (expected_sha256 or "").strip().lower()
        with self._lock():
            if target.exists():
                if not target.is_file():
                    raise BridgeError("refused: that path is not a file")
                old = target.read_bytes()
                current = sha256_bytes(old)
                if expected != current:
                    self._guard_log("REFUSED", rel, by, current, expected or "(none given)")
                    raise BridgeError("refused: %s changed since you read it (now %s...). "
                                      "Read it again before writing." % (rel, current[:12]))
                self._atomic_write(target.with_name(target.name + ".bak"), old)
            else:
                current = "new"
                if expected != "new":
                    self._guard_log("REFUSED", rel, by, "missing", expected or "(none given)")
                    raise BridgeError("refused: %s does not exist. To create it, pass "
                                      "--expected-sha256 new" % rel)
            self._atomic_write(target, content)
            new_hash = sha256_bytes(content)
            self._guard_log("WROTE", rel, by, current, new_hash)
            self._pitstop("guarded-write", path=rel, by=by, old=current, new=new_hash)
        return new_hash

    def _guard_log(self, what, rel, by, old, new):
        p = self.paths["guard_log"]
        p.parent.mkdir(parents=True, exist_ok=True)
        with open(p, "a", encoding="utf-8", newline="\n") as f:
            f.write("%s %s %s by=%s old=%s new=%s\n" % (fmt_ts(self.now()), what, rel, by, old, new))

    # ---- routing, health, digest ----
    @staticmethod
    def route(topic):
        """Return (owner, note). owner is claude, muse, either or fast-approval."""
        t = topic.lower()
        gated = re.search(ROUTE_GATED, t)
        note = "Fast must approve before any deploy, push, EXE build, install or run." if gated else ""
        if re.search(ROUTE_CLAUDE, t):
            return "claude", note
        if gated:
            return "fast-approval", note
        if re.search(ROUTE_MUSE, t):
            return "muse", note
        if re.search(ROUTE_DOCS, t):
            return "either", note
        return "either", "No rule matched. Either agent can take it."

    def health(self):
        warnings = []
        try:
            tasks = self._load_tasks()["tasks"]
        except BridgeError as e:
            tasks = []
            warnings.append(str(e))
        seen = {}
        for t in tasks:
            if t.get("status") == "done":
                continue
            seen.setdefault(self._norm_title(t.get("title", "")), []).append(t.get("id"))
            if t.get("status") == "blocked":
                warnings.append("blocked task: %s (%s)" % (t.get("title"), t.get("id")))
        for title, ids in seen.items():
            if len(ids) > 1:
                warnings.append("duplicate open tasks: %r (%s)" % (title, ", ".join(ids)))
        msgs, problems = self._all_messages()
        for m in sorted(msgs.values(), key=lambda m: m["timestamp"]):
            if m["kind"] == "review" and m["status"] == "unread":
                warnings.append("unread review for %s: %s (%s)" % (m["to"], m["subject"], m["id"]))
        warnings += ["bad message file skipped: " + p for p in problems]
        try:
            self._load_approvals()
        except BridgeError as e:
            warnings.append(str(e))
        return warnings

    def digest(self):
        lines = ["Billet Bridge digest, %s" % fmt_ts(self.now()), ""]
        try:
            open_tasks = [t for t in self._load_tasks()["tasks"] if t["status"] != "done"]
        except BridgeError:
            open_tasks = []
        lines.append("Open tasks (%d):" % len(open_tasks))
        for t in open_tasks:
            lines.append("- [%s] %s (owner: %s, id %s)" % (t["status"], t["title"], t.get("owner") or "nobody", t["id"]))
        for agent in AGENTS:
            unread = self.sync(agent)
            lines += ["", "Unread for %s (%d):" % (agent, len(unread))]
            for m in unread:
                flag = " [needs Fast approval]" if m["requires_approval"] else ""
                lines.append("- %s from %s: %s%s (id %s)" % (m["kind"], m["from"], m["subject"], flag, m["id"]))
        warnings = self.health()
        lines += ["", "Pit-lane warnings (%d):" % len(warnings)]
        lines += ["- " + w for w in warnings] or ["- none"]
        return "\n".join(lines)


# ------------------------------ CLI ------------------------------
def _read_content(args):
    if args.content is not None and args.content_file is not None:
        raise BridgeError("give --content or --content-file, not both")
    if args.content_file is not None:
        if args.content_file == "-":
            return sys.stdin.buffer.read()
        return Path(args.content_file).read_bytes()
    if args.content is None:
        raise BridgeError("give --content or --content-file")
    return args.content


def build_parser():
    p = argparse.ArgumentParser(prog="bridge.py", description="Billet Muse-Claude Bridge v" + VERSION)
    p.add_argument("--root", help="bridge folder (default: where bridge.py lives)")
    p.add_argument("--version", action="version", version=VERSION)
    sub = p.add_subparsers(dest="cmd", required=True)

    s = sub.add_parser("send", aliases=["post"], help="post a message")
    s.add_argument("--from", dest="sender", required=True, choices=AGENTS)
    s.add_argument("--to", required=True, choices=AGENTS)
    s.add_argument("--kind", required=True, choices=KINDS)
    s.add_argument("--subject", required=True)
    s.add_argument("--body", default="")
    s.add_argument("--file", action="append", default=[])
    s.add_argument("--requires-approval", action="store_true")

    s = sub.add_parser("import", help="bring in a message file from the other side")
    s.add_argument("path")

    s = sub.add_parser("sync", help="show what is new for an agent")
    s.add_argument("--for", dest="agent", required=True, choices=AGENTS)

    s = sub.add_parser("list", help="list messages")
    s.add_argument("--to", choices=AGENTS)
    s.add_argument("--status", choices=MSG_STATUSES)
    s = sub.add_parser("show", help="print one message")
    s.add_argument("id")
    sub.add_parser("status", help="queue counts")

    for name, hlp in (("read", "mark a message read"), ("ack", "mark a message done")):
        s = sub.add_parser(name, help=hlp)
        s.add_argument("--id", required=True)
        s.add_argument("--by", required=True, choices=AGENTS)

    s = sub.add_parser("notify", help="post an [auto-sync] event to the other agent")
    s.add_argument("--from", dest="sender", required=True, choices=AGENTS)
    s.add_argument("--event", required=True)
    s.add_argument("--detail", default="")

    s = sub.add_parser("review", help="post a review and log it")
    s.add_argument("--from", dest="sender", required=True, choices=AGENTS)
    s.add_argument("--verdict", required=True, choices=VERDICTS)
    s.add_argument("--subject", required=True)
    s.add_argument("--body", default="")
    s.add_argument("--pitfall", action="append", default=[])
    s.add_argument("--file", action="append", default=[])

    t = sub.add_parser("task", help="shared task board").add_subparsers(dest="task_cmd", required=True)
    s = t.add_parser("add")
    s.add_argument("--title", required=True)
    s.add_argument("--owner", choices=AGENTS)
    t.add_parser("list")
    s = t.add_parser("claim")
    s.add_argument("--id", required=True)
    s.add_argument("--owner", required=True, choices=AGENTS)
    s.add_argument("--expected-rev", type=int)
    s = t.add_parser("set")
    s.add_argument("--id", required=True)
    s.add_argument("--status", required=True, choices=TASK_STATUSES)
    s.add_argument("--by", required=True, choices=AGENTS + ("fast",))
    s.add_argument("--expected-rev", type=int)

    sub.add_parser("set-pin", help="Fast sets his approval PIN (typed, never stored in the repo)")
    for name in ("approve", "revoke"):
        s = sub.add_parser(name, help="Fast only")
        s.add_argument("--by", required=True)
        s.add_argument("--action", required=True)
        s.add_argument("--scope", required=True)
    s = sub.add_parser("gate", help="exit 0 if Fast approved this exact action + scope, else 3")
    s.add_argument("--action", required=True)
    s.add_argument("--scope", required=True)

    s = sub.add_parser("guarded-write", help="write a repo file only if its hash is unchanged")
    s.add_argument("path")
    s.add_argument("--content")
    s.add_argument("--content-file", help="read content from a file, or - for stdin")
    s.add_argument("--expected-sha256", required=True, help="current file hash, or 'new'")
    s.add_argument("--by", default="unknown", choices=AGENTS + ("fast", "unknown"))

    s = sub.add_parser("route", help="who should take this topic")
    s.add_argument("topic")
    sub.add_parser("health", help="pit-lane warnings")
    sub.add_parser("digest", help="one-paste summary for Fast")
    return p


def main(argv=None):
    args = build_parser().parse_args(argv)
    b = Bridge(root=args.root)
    try:
        c = args.cmd
        if c in ("send", "post"):
            m = b.send(args.sender, args.to, args.kind, args.subject, args.body, args.file, args.requires_approval)
            print("sent %s" % m["id"])
        elif c == "import":
            print("imported %s" % b.import_message(args.path)["id"])
        elif c == "list":
            for m in b.messages(args.to, args.status):
                print("%s [%s] %s %s->%s | %s" % (m["id"], m["status"], m["kind"], m["from"], m["to"], m["subject"]))
        elif c == "show":
            m = b._all_messages()[0].get(args.id)
            if not m:
                raise BridgeError("no message with id %s" % args.id)
            print(json.dumps(m, indent=2, ensure_ascii=False))
        elif c == "status":
            print("bridge v%s, %d message(s)" % (VERSION, len(b.messages())))
            for a in AGENTS:
                print("unread for %s: %d" % (a, len(b.sync(a))))
        elif c == "sync":
            new = b.sync(args.agent)
            print("%d new for %s" % (len(new), args.agent))
            for m in new:
                print("- %s | %s from %s | %s" % (m["id"], m["kind"], m["from"], m["subject"]))
        elif c in ("read", "ack"):
            m = b.set_message_status(args.id, args.by, "read" if c == "read" else "done")
            print("%s is now %s" % (m["id"], m["status"]))
        elif c == "notify":
            print("sent %s" % b.notify(args.sender, args.event, args.detail)["id"])
        elif c == "review":
            to = "claude" if args.sender == "muse" else "muse"
            m = b.review(args.sender, to, args.verdict, args.subject, args.body, args.pitfall, args.file)
            print("review %s logged (%s)" % (m["id"], args.verdict))
        elif c == "task":
            tc = args.task_cmd
            if tc == "add":
                t = b.task_add(args.title, args.owner)
                print("added %s: %s" % (t["id"], t["title"]))
            elif tc == "list":
                data = b.task_list()
                print("task board rev %d" % data["rev"])
                for t in data["tasks"]:
                    print("- %s [%s] %s (owner: %s)" % (t["id"], t["status"], t["title"], t.get("owner") or "nobody"))
            elif tc == "claim":
                t = b.task_claim(args.id, args.owner, args.expected_rev)
                print("%s claimed by %s" % (t["id"], t["owner"]))
            elif tc == "set":
                t = b.task_set(args.id, args.status, args.by, args.expected_rev)
                print("%s is now %s" % (t["id"], t["status"]))
        elif c == "set-pin":
            b.set_pin()
            print("PIN set")
        elif c == "approve":
            r = b.approve(args.by, args.action, args.scope)
            print("approved %s %s for %d days" % (r["action"], r["scope"], APPROVAL_DAYS))
        elif c == "revoke":
            print("revoked %d approval(s)" % b.revoke(args.by, args.action, args.scope))
        elif c == "gate":
            ok, why = b.gate(args.action, args.scope)
            print(why)
            return EXIT_OK if ok else EXIT_NOT_APPROVED
        elif c == "guarded-write":
            h = b.guarded_write(args.path, _read_content(args), args.expected_sha256, args.by)
            print("wrote %s sha256=%s" % (args.path, h))
        elif c == "route":
            owner, note = b.route(args.topic)
            print(owner)
            if note:
                print(note)
        elif c == "health":
            w = b.health()
            print("\n".join(w) if w else "all clear")
        elif c == "digest":
            print(b.digest())
        return EXIT_OK
    except BridgeError as e:
        print(str(e), file=sys.stderr)
        return EXIT_REFUSED
    except OSError as e:
        print("file error: %s" % e, file=sys.stderr)
        return EXIT_REFUSED


if __name__ == "__main__":
    sys.exit(main())
