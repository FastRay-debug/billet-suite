#!/usr/bin/env python3
"""Tests for the Billet Bridge. Run: python3 test_bridge.py

Every test gets its own temp folder for ALL bridge state (queue, logs, repo
and PIN file). The last test proves nothing leaked into the real folders.
"""
import datetime as dt
import hashlib
import io
import json
import os
import shutil
import sys
import tempfile
import traceback
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import bridge as B  # noqa: E402

PIN = "test-pin-not-real"
REAL = B.Bridge()  # the real locations; tests must never write here


def snapshot():
    out = {}
    for name, p in REAL.paths.items():
        if p.is_dir():
            out[name] = sorted((str(f.relative_to(p)), f.stat().st_mtime_ns) for f in p.rglob("*"))
        elif p.exists():
            out[name] = p.stat().st_mtime_ns
        else:
            out[name] = None
    return out


BEFORE = snapshot()


class Env:
    def __init__(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="bridge-test-"))
        self.repo = self.tmp / "repo"
        (self.repo / "bridge").mkdir(parents=True)
        self.b = self.make()
        self.clock = dt.datetime(2026, 12, 11, 12, 0, 0, tzinfo=dt.timezone.utc)
        self.b.now = lambda: self.clock

    def make(self):
        b = B.Bridge(root=self.repo / "bridge", repo=self.repo, pin_file=self.tmp / "home" / "approver.json")
        b.now = lambda: self.clock
        return b

    def fast_at_keyboard(self, b=None, pin=PIN):
        b = b or self.b
        b._isatty = lambda: True
        b._getpass = lambda prompt="": pin

    def set_pin(self):
        self.fast_at_keyboard()
        self.b.set_pin()

    def close(self):
        shutil.rmtree(self.tmp, ignore_errors=True)


def refused(fn, *a, **k):
    try:
        fn(*a, **k)
    except B.BridgeError as e:
        return str(e)
    raise AssertionError("expected a refusal, but it went through")


def test_send_and_sync(e):
    m = e.b.send("muse", "claude", "note", "hello", "body", ["src/a.py"])
    assert [x["id"] for x in e.b.sync("claude")] == [m["id"]]
    assert e.b.sync("muse") == []
    B.validate_message(json.loads((e.b.paths["outbox"] / (m["id"] + ".json")).read_text()))


def test_done_copy_wins_over_outbox(e):
    m = e.b.send("muse", "claude", "note", "hello")
    stale = (e.b.paths["outbox"] / (m["id"] + ".json")).read_text()
    e.b.set_message_status(m["id"], "claude", "done")
    # A late sync brings the old unread outbox copy back.
    (e.b.paths["outbox"] / (m["id"] + ".json")).write_text(stale)
    assert e.b.sync("claude") == []
    assert e.b.messages()[0]["status"] == "done"


def test_only_recipient_can_ack(e):
    m = e.b.send("muse", "claude", "note", "hello")
    assert "only the recipient" in refused(e.b.set_message_status, m["id"], "muse", "done")


def test_ids_do_not_collide(e):
    ids = {e.b.send("muse", "claude", "note", "n%d" % i)["id"] for i in range(50)}
    assert len(ids) == 50  # same second, same sender, still unique


def test_secrets_refused(e):
    fakes = [
        "Bearer " + "a1B2" * 6, "ghp_" + "a" * 36, "github_pat_" + "b" * 30, "sk-" + "c" * 24,
        "AKIA" + "A" * 16, "xoxb-" + "1" * 12, "-----BEGIN RSA PRIVATE KEY-----",
        "password: hunter22", "api_key=abcd1234", "https://user:pw12@example.com/x",
        "eyJ" + "a" * 10 + "." + "b" * 10 + "." + "c" * 10,
    ]
    for f in fakes:
        msg = refused(e.b.send, "muse", "claude", "note", "s", "see " + f)
        assert f not in msg, "the refusal must not echo the secret"
        refused(e.b.send, "muse", "claude", "note", f)
        refused(e.b.task_add, "do " + f)
        refused(e.b.notify, "muse", "build-done", f)
        refused(e.b.review, "claude", "muse", "pass", "s", "", [f])
    assert e.b.messages() == [] and e.b.task_list()["tasks"] == []
    e.b.send("muse", "claude", "note", "the password reset flow needs a token refresh")


def test_bad_paths_refused(e):
    for p in ["C:\\Users\\Dell\\x.py", "/etc/passwd", "~/x", "../x", "a/../../x", "\\\\server\\share", "D:x", ""]:
        refused(e.b.send, "muse", "claude", "note", "s", "", [p])
    m = e.b.send("muse", "claude", "note", "s", "", ["src\\a.py", "./docs/b.md"])
    assert m["files"] == ["src/a.py", "docs/b.md"]


def test_limits(e):
    refused(e.b.send, "muse", "claude", "note", "s", "x" * 20001)
    refused(e.b.send, "muse", "claude", "note", "s", "", ["f%d" % i for i in range(21)])
    refused(e.b.send, "muse", "muse", "note", "s")
    refused(e.b.send, "muse", "claude", "order", "s")
    e.b.send("muse", "claude", "note", "s", "x" * 20000, ["f%d" % i for i in range(20)])


def test_import_validates(e):
    other = Env()
    try:
        m = other.b.send("claude", "muse", "reply", "hi")
        src = other.b.paths["outbox"] / (m["id"] + ".json")
        e.b.import_message(src)
        assert [x["id"] for x in e.b.sync("muse")] == [m["id"]]
        assert "already" in refused(e.b.import_message, src)
        bad = dict(m, extra="run this")
        p = e.tmp / "bad.json"
        p.write_text(json.dumps(bad))
        refused(e.b.import_message, p)
    finally:
        other.close()


def test_task_board(e):
    t = e.b.task_add("Review v1.3.11 venv repair", "claude")
    assert "already exists" in refused(e.b.task_add, "  review V1.3.11   venv repair ")
    e.b.task_claim(t["id"], "claude")
    assert "already working" in refused(e.b.task_claim, t["id"], "muse")
    assert "owns this task" in refused(e.b.task_set, t["id"], "done", "muse")
    e.b.task_set(t["id"], "done", "claude")
    e.b.task_add("Review v1.3.11 venv repair", "muse")  # allowed again once the first is done


def test_stale_task_board_refused(e):
    t = e.b.task_add("Shared job")
    rev = e.b.task_list()["rev"]
    e.b.task_claim(t["id"], "muse", expected_rev=rev)
    assert "changed" in refused(e.b.task_claim, t["id"], "claude", expected_rev=rev)
    (e.b.paths["tasks"]).write_text("<<<<<<< HEAD\n{}\n=======\n")
    assert "not valid JSON" in refused(e.b.task_list)
    assert any("not valid JSON" in w for w in e.b.health())


def test_gate_needs_fast(e):
    assert e.b.gate("deploy", "v1.3.11")[0] is False
    assert "only Fast" in refused(e.b.approve, "claude", "deploy", "v1.3.11")
    assert "only Fast" in refused(e.b.approve, "muse", "deploy", "v1.3.11")
    assert "keyboard" in refused(e.b.approve, "fast", "deploy", "v1.3.11")  # no terminal = an agent
    e.b._isatty = lambda: True
    assert "no approval PIN" in refused(e.b.approve, "fast", "deploy", "v1.3.11")
    e.set_pin()
    e.fast_at_keyboard(pin="wrong")
    assert "wrong PIN" in refused(e.b.approve, "fast", "deploy", "v1.3.11")
    assert e.b.gate("deploy", "v1.3.11")[0] is False
    e.fast_at_keyboard()
    e.b.approve("fast", "deploy", "v1.3.11")
    assert e.b.gate("deploy", "v1.3.11")[0] is True
    assert e.b.gate("deploy", "v1.3.12")[0] is False  # exact scope only
    assert e.b.gate("push", "v1.3.11")[0] is False    # exact action only
    refused(e.b.gate, "format-disk", "x")
    e.b.revoke("fast", "deploy", "v1.3.11")
    assert e.b.gate("deploy", "v1.3.11")[0] is False
    assert "PIN" not in e.b.paths["pitstop"].read_text() and PIN not in e.b.paths["approvals"].read_text()


def test_approval_expiry(e):
    e.set_pin()
    e.b.approve("fast", "push", "bridge-v1.1.0")
    start = e.clock
    e.clock = start + dt.timedelta(days=7) - dt.timedelta(seconds=1)
    assert e.b.gate("push", "bridge-v1.1.0")[0] is True
    e.clock = start + dt.timedelta(days=7)
    assert e.b.gate("push", "bridge-v1.1.0")[0] is False
    # Hand-edited records are not trusted: future-dated, wrong approver, junk.
    e.clock = start
    fake = {"approvals": [
        {"action": "deploy", "scope": "x", "approved_by": "fast", "approved_at": "2027-06-01T00:00:00Z"},
        {"action": "deploy", "scope": "x", "approved_by": "claude", "approved_at": B.fmt_ts(start)},
        {"action": "deploy", "scope": "x", "approved_by": "fast", "approved_at": "yesterday"},
        "junk"]}
    e.b.paths["approvals"].write_text(json.dumps(fake))
    assert e.b.gate("deploy", "x")[0] is False


def test_task_approved_needs_fast(e):
    t = e.b.task_add("Ship it", "claude")
    assert "only Fast" in refused(e.b.task_set, t["id"], "approved", "claude")
    e.set_pin()
    assert e.b.task_set(t["id"], "approved", "fast")["status"] == "approved"


def test_guarded_write(e):
    f = e.repo / "src" / "a.txt"
    assert "does not exist" in refused(e.b.guarded_write, "src/a.txt", "v1", "")
    h1 = e.b.guarded_write("src/a.txt", "v1", "new", "muse")
    assert h1 == hashlib.sha256(b"v1").hexdigest() and f.read_text() == "v1"
    h2 = e.b.guarded_write("src/a.txt", "v2", h1, "claude")
    assert f.read_text() == "v2" and (e.repo / "src" / "a.txt.bak").read_text() == "v1"
    assert "changed since" in refused(e.b.guarded_write, "src/a.txt", "old", h1, "muse")  # stale writer
    assert "changed since" in refused(e.b.guarded_write, "src/a.txt", "old", "new", "muse")
    assert f.read_text() == "v2"
    log = e.b.paths["guard_log"].read_text()
    assert log.count("WROTE") == 2 and log.count("REFUSED") == 3 and h2 in log


def test_guarded_write_stays_in_bounds(e):
    for p in ["../outside.txt", "/tmp/x", "C:\\x", ".git/config", "bridge/queue/approvals.json",
              "bridge/queue/tasks.json", "bridge/version-guard.log"]:
        refused(e.b.guarded_write, p, "x", "new")
    outside = e.tmp / "outside"
    outside.mkdir()
    try:
        os.symlink(outside, e.repo / "link")
    except (OSError, NotImplementedError):
        return  # no symlink rights on this machine (plain Windows user)
    assert "leaves the repo" in refused(e.b.guarded_write, "link/x.txt", "x", "new")
    assert not (outside / "x.txt").exists()


def test_review_loop(e):
    m = e.b.review("claude", "muse", "needs-work", "venv repair", "see notes", ["one", "two"], ["src/a.py"])
    rec = json.loads(e.b.paths["reviews"].read_text().strip())
    assert rec == {"id": m["id"], "from": "claude", "to": "muse", "verdict": "needs-work", "pitfalls": ["one", "two"]}
    assert m["kind"] == "review" and "- one" in m["body"]
    assert any("unread review for muse" in w for w in e.b.health())
    refused(e.b.review, "claude", "muse", "great", "s")
    assert '"event": "review"' in e.b.paths["pitstop"].read_text()
    assert not (e.repo / "src").exists()  # a review writes nothing but its own records


def test_reads_v110_task_board(e):
    old = [{"id": "T-001", "title": "Review v1.3.11 venv repair", "owner": "claude", "status": "open",
            "files": [], "created": "2026-12-11T17:24:55Z", "updated": "2026-12-11T17:24:55Z", "notes": []}]
    e.b.paths["queue"].mkdir(parents=True, exist_ok=True)
    e.b.paths["tasks"].write_text(json.dumps(old))
    assert e.b.task_list()["tasks"][0]["id"] == "T-001"
    assert "already exists" in refused(e.b.task_add, "review v1.3.11 venv repair")
    e.b.task_claim("T-001", "claude")
    data = json.loads(e.b.paths["tasks"].read_text())
    assert data["rev"] == 1 and data["tasks"][0]["status"] == "in-progress"
    e.b.paths["tasks"].write_text(json.dumps([{"id": 5}]))
    assert "wrong shape" in refused(e.b.task_list)


def test_task_message_needs_approval(e):
    assert e.b.send("claude", "muse", "task", "Fix X")["requires_approval"] is True
    assert e.b.send("claude", "muse", "note", "FYI")["requires_approval"] is False


def test_web_pin_approval_and_lockout(e):
    assert "no approval PIN" in refused(e.b.approve_with_pin, "x", "deploy", "v1")
    e.b.set_pin_web("7391")
    assert "wrong PIN" in refused(e.b.set_pin_web, "0000", "nope")      # changing it needs the old one
    e.b.approve_with_pin("7391", "deploy", "v1")
    assert e.b.gate("deploy", "v1")[0] is True
    assert e.b.current_approvals()[0]["scope"] == "v1"
    refused(e.b.approve_with_pin, "7391", "format-disk", "v1")
    for _ in range(5):                                                   # a correct PIN reset the count
        assert "wrong PIN" in refused(e.b.approve_with_pin, "0000", "push", "v1")
    assert "too many wrong" in refused(e.b.approve_with_pin, "7391", "push", "v1")   # locked, even with the right PIN
    assert e.b.gate("push", "v1")[0] is False
    e.clock = e.clock + dt.timedelta(seconds=301)
    e.b.approve_with_pin("7391", "push", "v1")
    assert e.b.revoke_with_pin("7391", "push", "v1") == 1 and e.b.gate("push", "v1")[0] is False
    assert "7391" not in e.b.paths["approvals"].read_text() + e.b.paths["pitstop"].read_text()


def test_notify(e):
    m = e.b.notify("muse", "build-done", "v1.3.11 built")
    assert m["to"] == "claude" and m["subject"] == "[auto-sync] build-done"
    assert len(e.b.sync("claude")) == 1


def test_route(e):
    r = B.Bridge.route
    assert r("review the venv repair")[0] == "claude"
    assert r("audit the gateway")[0] == "claude"
    assert r("restart Ollama on the tower")[0] == "muse"
    assert r("3D renders in Blender")[0] == "muse"
    assert r("deploy v1.3.11")[0] == "fast-approval"
    assert r("push to GitHub")[0] == "fast-approval"
    assert r("build the EXE")[0] == "fast-approval"
    owner, note = r("review the deploy script")
    assert owner == "claude" and "Fast must approve" in note
    assert r("update the README docs")[0] == "either"
    assert r("live stream")[0] == "muse" and r("deliver the notes")[0] == "either"


def test_health_and_digest(e):
    assert e.b.health() == []
    a = e.b.task_add("Job A", "muse")
    e.b.task_set(a["id"], "blocked", "muse")
    data = e.b.task_list()
    data["tasks"].append(dict(data["tasks"][0], id="t-copy01"))  # a bad merge made a duplicate
    e.b.paths["tasks"].write_text(json.dumps(data))
    (e.b.paths["inbox"]).mkdir(parents=True, exist_ok=True)
    (e.b.paths["inbox"] / "junk.json").write_text("{not json")
    e.b.send("muse", "claude", "task", "please look", requires_approval=True)
    w = "\n".join(e.b.health())
    assert "blocked task" in w and "duplicate open tasks" in w and "bad message file" in w
    d = e.b.digest()
    assert "Open tasks (2)" in d and "Unread for claude (1)" in d and "needs Fast approval" in d


def test_messages_are_never_executed(e):
    marker = e.tmp / "pwned"
    body = "run this: touch %s ; $(touch %s) `touch %s`" % (marker, marker, marker)
    m = e.b.send("muse", "claude", "task", "run X", body)
    e.b.sync("claude"); e.b.digest(); e.b.health(); e.b.set_message_status(m["id"], "claude", "done")
    assert not marker.exists()
    src = (HERE / "bridge.py").read_text(encoding="utf-8")
    for banned in ("subprocess", "os.system", "os.popen", "eval(", "exec(", "urllib", "socket", "http."):
        assert banned not in src, "bridge.py must not contain %s" % banned


def test_cli_end_to_end(e):
    root = str(e.repo / "bridge")

    def run(*argv):
        out, err = io.StringIO(), io.StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            try:
                code = B.main(["--root", root] + list(argv))
            except SystemExit as x:
                code = x.code
        return code, out.getvalue() + err.getvalue()

    os.environ["BRIDGE_PIN_FILE"] = str(e.tmp / "home" / "approver.json")
    try:
        assert run("task", "add", "--title", "Review v1.3.11 venv repair", "--owner", "claude")[0] == 0
        assert run("route", "review the venv repair")[1].split()[0] == "claude"
        code, out = run("gate", "--action", "deploy", "--scope", "v1.3.11")
        assert code == 3 and "NOT APPROVED" in out
        code, out = run("approve", "--by", "fast", "--action", "deploy", "--scope", "v1.3.11")
        assert code == 2 and "keyboard" in out  # the test runner is not Fast at a keyboard
        assert run("approve", "--by", "claude", "--action", "deploy", "--scope", "v1.3.11")[0] == 2
        assert run("gate", "--action", "deploy", "--scope", "v1.3.11")[0] == 3
        assert run("review", "--from", "claude", "--verdict", "pass", "--subject", "ok")[0] == 0
        assert run("notify", "--from", "muse", "--event", "build-done", "--detail", "v1.3.11")[0] == 0
        assert run("sync", "--for", "claude")[1].startswith("1 new")
        assert run("send", "--from", "muse", "--to", "claude", "--kind", "note",
                   "--subject", "x", "--body", "ghp_" + "z" * 36)[0] == 2
        assert run("health")[0] == 0 and "Open tasks (1)" in run("digest")[1]
        code, out = run("post", "--from", "muse", "--to", "claude", "--kind", "note", "--subject", "old name")
        assert code == 0 and out.startswith("sent ")
        mid = out.split()[1]
        assert mid in run("list", "--to", "claude", "--status", "unread")[1]
        assert '"subject": "old name"' in run("show", mid)[1]
        assert "unread for claude: 2" in run("status")[1]
    finally:
        del os.environ["BRIDGE_PIN_FILE"]


def test_isolation_covers_every_state_file(e):
    # Touch every code path that writes, then prove each file landed in temp.
    e.set_pin()
    e.b.approve("fast", "deploy", "iso")
    e.b.task_add("iso")
    m = e.b.review("claude", "muse", "pass", "iso")
    e.b.set_message_status(m["id"], "muse", "done")
    e.b.guarded_write("iso.txt", "x", "new")
    src = e.b.paths["done"] / (m["id"] + ".json")
    other = Env()
    try:
        other.b.import_message(src)
        assert any(other.b.paths["inbox"].iterdir())
    finally:
        other.close()
    for name, p in e.b.paths.items():
        assert e.tmp in p.parents, "%s is outside the test folder: %s" % (name, p)
        if name not in ("lock", "inbox", "pin_tries"):
            assert p.exists(), "%s was never written: the path list and the code disagree" % name
    assert snapshot() == BEFORE, "a test wrote into the REAL bridge folders"


def main():
    tests = [(n, f) for n, f in sorted(globals().items()) if n.startswith("test_") and callable(f)]
    # Isolation check runs last so it sees everything the other tests did.
    tests.sort(key=lambda nf: nf[0] == "test_isolation_covers_every_state_file")
    passed = failed = 0
    for name, fn in tests:
        env = Env()
        try:
            fn(env)
            passed += 1
        except Exception:
            failed += 1
            print("FAIL %s" % name)
            traceback.print_exc()
        finally:
            env.close()
    print("%d passed, %d failed" % (passed, failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
