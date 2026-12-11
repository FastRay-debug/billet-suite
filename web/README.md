# Billet Suite web interface

One browser app for Windows, Mac and phones. The whole look is live 3D
parts built in code (`static/parts3d.js`), so there are no pictures or
downloaded models to license.

    python billet_web.py              # then open http://127.0.0.1:8010
    python billet_web.py --tailscale  # also reachable from your phone on Tailscale;
                                      # it prints a link with an access key
    python test_web.py                # expect: 8 passed, 0 failed

| Screen | What it does today |
| --- | --- |
| Control | Which Billet services answer on this machine, CPU / RAM / GPU load, the gateway's agent control level, Kill Switch (Windows only) |
| Quick Editor | Pick a footage folder, a style and a clip count; the engine writes an edit plan (cut list, EDL, CSV, export queue). It does not render video. |
| Bridge | Task board, messages between Muse and Claude, Fast's PIN approvals, pit-lane warnings, copy digest |

Known limits, said plainly:

- No video preview and no rendering yet. The timeline shows the plan.
- Beat positions are a tempo grid from the engine, not detected from the song.
- CPU and RAM readings on Mac, and all readings on Windows, are written but
  have only been run on Linux so far. A gauge with no reading shows `--`.
- The Kill Switch calls the existing Windows script; untested from the web app.
- `static/look-sample.html` is the look demo with made-up numbers.

Security: it listens on this machine only unless `--tailscale` is given.
Changes need a session value only the page can read, the Host header is
checked, and Tailscale callers need the access key. LAN addresses are
never accepted.
