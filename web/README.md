# Billet Suite web interface

One browser app for Windows, Mac and phones. The whole look is live 3D
parts built in code (`static/parts3d.js`), so there are no pictures or
downloaded models to license.

    python billet_web.py              # then open http://127.0.0.1:8010
    python billet_web.py --tailscale  # also reachable from your phone on Tailscale;
                                      # it prints a link with an access key
    python test_web.py                # expect: 10 passed, 0 failed
    python test_render.py             # expect: 9 passed, 0 failed (needs ffmpeg)

| Screen | What it does today |
| --- | --- |
| Control | Which Billet services answer on this machine, CPU / RAM / GPU load, the gateway's agent control level, Kill Switch (Windows only) |
| Quick Editor | Pick a footage folder and a song. It finds the tempo and beats from the audio, cuts the clips so every cut lands on a beat, renders an MP4 with the song under it, and plays it back over the waveform. Also writes an EDL for Studio. The older style plan (no render) is still there. |
| Bridge | Task board, messages between Muse and Claude, Fast's PIN approvals, pit-lane warnings, copy digest |

Known limits, said plainly:

- Beat detection fits a steady-tempo grid to the drum hits. Proven on synthetic songs at known tempos and on 16 of Fast's real 2025 beats (82 to 206 BPM, tempo within 0.02 BPM of the file name on all 16; five as half or double time). The triplet check was tuned on those same 16, so more beats should be tried. Whether the grid sits exactly on the kick has only been checked by ear on the synthetic songs.
- The bar start is a guess (hardest kick, and where sections change). On synthetic songs with a known bar it is right; on Fast's beats it mostly picks the first beat of the file, which is what a DAW export should give, but nobody has checked it by ear yet. The page has a Bar start shift.
- "Best moments" means most movement in the picture and not too dark. It does not know faces, focus or what is being said.
- Rendering uses the NVIDIA encoder when a test encode works, else the CPU. Needs FFmpeg on the machine.
- A live take with a drifting tempo will not fit a steady grid; the fit % says so.

Security: it listens on this machine only unless `--tailscale` is given.
Changes need a session value only the page can read, the Host header is
checked, and Tailscale callers need the access key. LAN addresses are
never accepted.
