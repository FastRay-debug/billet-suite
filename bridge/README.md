# Billet Muse-Claude Bridge v1.2.0

A messenger between Muse and Claude, with Fast as the only approver.
One Python file, standard library only. No EXE, no server, no port, no
network calls. Nothing in a message is ever run.

## Files

- `bridge.py` the whole tool
- `schema.json` the message format
- `test_bridge.py` the tests (`python3 test_bridge.py`, expect `24 passed, 0 failed`)
- `queue/` created on first use: `inbox/`, `outbox/`, `done/`, `tasks.json`,
  `reviews.jsonl`, `approvals.json`, `pitstop.jsonl`
- `version-guard.log` created on the first guarded write

`queue/` is what gets copied into the shared GitHub repo. The bridge never
talks to GitHub itself.

## Commands

| Job | Command |
| --- | --- |
| Post a message | `bridge.py send --from muse --to claude --kind note --subject "..." --body "..." --file src/a.py` |
| Bring in a message file from the other side | `bridge.py import path/to/message.json` |
| List / show / counts | `bridge.py list --to claude --status unread`, `bridge.py show ID`, `bridge.py status` |
| What is new for me | `bridge.py sync --for claude` |
| Mark read / done | `bridge.py read --id ID --by claude` / `bridge.py ack --id ID --by claude` |
| Auto-sync event | `bridge.py notify --from muse --event build-done --detail "..."` |
| Review | `bridge.py review --from claude --verdict needs-work --subject "..." --pitfall "..." --body "..."` |
| Task board | `bridge.py task add --title "..." --owner claude`, `task list`, `task claim --id ID --owner muse`, `task set --id ID --status done --by muse` |
| Who takes this | `bridge.py route "review the venv repair"` |
| Safe file write | `bridge.py guarded-write src/a.py --content-file new.py --expected-sha256 HASH --by claude` (use `new` as the hash to create a file) |
| Pit-lane check | `bridge.py health` |
| Summary for Fast | `bridge.py digest` |

Exit codes: 0 done, 2 refused, 3 gate not approved.

## Fast approval gate

Gated actions: `deploy`, `push`, `execute`, `build-exe`, `install`.

1. Once, Fast runs `python bridge.py set-pin` in a terminal and types a PIN.
   Only a salted hash is kept, in `~/.billet-bridge/approver.json`, outside
   the repo. The PIN is never passed on a command line, stored in the queue
   or written to a log.
2. To approve: `python bridge.py approve --by fast --action deploy --scope v1.3.11`
   then type the PIN. It must be a real keyboard: an agent or script is refused.
3. Before a gated action: `python bridge.py gate --action deploy --scope v1.3.11`.
   Exit 0 only when Fast approved that exact action and exact scope less than
   7 days ago. Otherwise exit 3.
4. `revoke` cancels an approval. Marking a task `approved` needs the PIN too.

## Rules built into the code

- Messages with something that looks like a token, key or password are
  refused, and the refusal never repeats the secret. This is a safety net,
  not a guarantee. Never paste a secret.
- File references must be repo-relative. `C:\...`, `/...`, `~` and `..` are refused.
- `guarded-write` only writes inside the repo, never inside `.git` or the
  bridge's own queue and logs, keeps a `.bak`, and logs every write and refusal.
- A message that says "run X" is a request to show Fast. The bridge has no
  code that can run anything.

## Known limits (read before relying on it)

- The gate is honest-agent protection. An agent that can edit files could
  still hand-write a line into `approvals.json`. The PIN stops approval
  through the tool, not tampering with the file. For anything that matters,
  Fast does the gated step himself.
- Two agents working from two stale copies of `tasks.json` can both claim
  the same task before a sync. The lock only protects one machine.
  `--expected-rev` and git merge conflicts catch it at sync time, and
  `health` reports a conflicted or duplicated board.
- Not yet run on the tower or on Windows. Not yet synced through GitHub.
