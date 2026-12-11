# Billet Suite web interface

One browser app for Windows, Mac and phones. The whole look is live 3D
parts built in code (`static/parts3d.js`), so there are no pictures or
downloaded models to license.

    python billet_web.py              # then open http://127.0.0.1:8010
    python billet_web.py --tailscale  # also reachable from your phone on Tailscale;
                                      # it prints a link with an access key
    python test_web.py                # expect: 9 passed, 0 failed
    python test_render.py             # expect: 6 passed, 0 failed (needs ffmpeg)

| Screen | What it does today |
| --- | --- |
| Control | Which Billet services answer on this machine, CPU / RAM / GPU load, the gateway's agent control level, Kill Switch (Windows only) |
| Quick Editor | Pick a footage folder and a song. It finds the tempo and beats from the audio, cuts the clips so every cut lands on a beat, renders an MP4 with the song under it, and plays it back over the waveform. Also writes an EDL for Studio. The older style plan (no render) is still there. |
| Bridge | Task board, messages between Muse and Claude, Fast's PIN approvals, pit-lane warnings, copy digest |

Known limits, said plainly:

- Beat detection fits a steady-tempo grid to the drum hits. It is proven on test songs made at known tempos (87.5 to 160 BPM, within 0.12 BPM and 30 ms); it has not been run on real released music yet. A live take with a drifting tempo will not fit; the fit % says so.
- It finds beats, not bar starts, and clips are taken in order from each file, not chosen by how good the moment is.
- Rendering uses the CPU (libx264). NVENC is not wired in yet. Needs FFmpeg on the machine.
- The styles (Anime, Cruise...) only affect the Studio plan, not the rendered video yet.
- CPU and RAM readings on Mac, and all readings on Windows, are written but
  have only been run on Linux so far. A gauge with no reading shows `--`.
- The Kill Switch calls the existing Windows script; untested from the web app.
- `static/look-sample.html` is the look demo with made-up numbers.

Security: it listens on this machine only unless `--tailscale` is given.
Changes need a session value only the page can read, the Host header is
checked, and Tailscale callers need the access key. LAN addresses are
never accepted.
