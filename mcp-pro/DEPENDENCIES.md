# Smart Dependencies — Billet Audio Works installers

**Standing rule (Fast, 2026-12-09):** "The installer needs to be smart
enough to be able to go download whatever you need to make it work, for
whoever system is dealing with."

Shared module: `Billet-Dependencies.ps1` (canonical copy in
`editor/scripts/`; identical copies in the Billet MCP Suite installer folder
and in `mcp/` — verify with `Get-FileHash`). Used by the Billet Quick Editor
installer, the Billet MCP Suite installer, and the Billet MCP Gateway launcher.

## How it works, on any Windows machine

1. **Detect first, generally.** Multiple locations, registry (both
   views), PATH, running processes, custom folders, other drives,
   versions. Every place checked is written to the numbered install
   log, so a miss is diagnosable, never a guess.
2. **Skip if present and good.** Already installed and new enough =
   no download, no reinstall. Ever.
3. **Download only what is missing, from the official source only.**
   winget first where a verified winget id exists (Microsoft's own
   package manager pulls the publisher's package), direct download
   second. One retry on a network failure. Progress shows in the
   installer details list and the numbered log, so it never looks stuck.
4. **Verify.** File exists, sane size, Authenticode signature on
   `.exe`/`.msi` (a bad signature = failed download, file deleted).
   Install silently, then **re-verify** — an exit code alone is never
   taken as success.
5. **Offline mode.** No internet, or `-Offline` / `-NoDownloads`:
   the installer keeps going with what is there, lists exactly what
   is missing, and writes `manual-downloads.txt` (in the logs folder)
   with the official link + what to do for each one. Required-but-
   missing items are reported at the end — the install never claims
   success when something required is missing.
6. **Optional items never abort.** A missed FFmpeg / Blender /
   ComfyUI / OBS is a warning + a manual link, not a failed install.

## Dependency table — what each installer downloads

| Dependency | Needed for | Min. | How it is obtained (official source only) | If it cannot be obtained |
|---|---|---|---|---|
| Python 3.12 | Billet Quick Editor engine, Billet MCP Suite bridge, Billet MCP Gateway | 3.10 | winget `Python.Python.3.12`, else python.org `python-3.12.10-amd64.exe` | **Required — install fails visibly** with the manual link |
| Node.js 26 LTS | Billet MCP Suite bridge setup (`npx`) | 20.9 | winget `OpenJS.NodeJS.LTS`, else nodejs.org `node-v26.13.1-x64.msi` | **Required — install fails visibly** with the manual link |
| FFmpeg (gyan.dev build) | Beat detection, thumbnails, media features | — | winget `Gyan.FFmpeg`, else gyan.dev `ffmpeg-release-essentials.zip` (extracted to `%LOCALAPPDATA%\Programs\FFmpeg`, bin added to user PATH) | Optional — warning + manual link; beat detection degrades |
| Visual C++ 2015–2022 Redist (x64) | Native bridges / runtimes | — | winget `Microsoft.VCRedist.2015+.x64`, else `aka.ms/vc14/vc_redist.x64.exe` (Microsoft) | Optional — warning + manual link |
| .NET 8 Desktop Runtime (x64) | .NET-based bridges | 8.0 | `aka.ms/dotnet/8.0/windowsdesktop-runtime-win-x64.exe` (Microsoft) | Optional — warning + manual link |
| Blender 4.0+ | 3D parts, Billet MCP Gateway Blender tools | 4.0 | winget `BlenderFoundation.Blender` (only when the 3D Parts / Blender component was ticked) | Optional — warning + manual link to blender.org/download |
| ComfyUI Desktop | Image-to-3D / renders (Qwen, ZImageTurbo, TripoSG) | — | Detect + official page `comfy.org/download`. No stable direct installer URL exists, so the installer does **not** guess one. The ~2 GB portable build downloads only with `-AllowLargeDownloads` **and** 7-Zip present. | Optional — warning + manual link; gateway connects on 127.0.0.1:8188 once installed |
| OBS Studio | Recording / streaming (Billet MCP Gateway) | — | winget `OBSProject.OBSStudio` (only when ticked) | Optional — warning + manual link to obsproject.com/download |
| Spotify (desktop app) | Playback / search (Billet MCP Gateway) | — | winget `SpotifyAB.SpotifyMusic` (only when ticked) | Optional — warning + manual link to spotify.com/download. Premium + one-time OAuth still manual. |
| Studio 18.5+ | Editing (all Billet software) | 18.5 | **NEVER auto-downloaded** — needs a Blackmagic account, a licence choice (Free vs Studio), ~4 GB. Detect-only; manual link: blackmagicdesign.com/products/davinciresolve | **Required — install stops and tells you** (or continues only if the bridge is already installed) |
| LUNA | Music (Billet MCP Gateway) | — | **NEVER auto-downloaded** — paid / licensed. Detect-only; uaudio.com/luna. The UA LUNA Builder SDK is already on the tower — detected, never downloaded again. | Optional — built bridge (gateway v0.5.0), manual link |
| Pro Tools | Music (Billet MCP Gateway) | — | **NEVER auto-downloaded** — paid / licensed. Detect-only; avid.com/pro-tools | Optional — planned bridge, manual link |
| Adobe apps (Premiere / After Effects / Photoshop) | Video / photo (Billet MCP Gateway) | — | **NEVER auto-downloaded** — paid / Creative Cloud. Detect-only; adobe.com/creativecloud.html | Optional — planned bridge, manual link |

## Per-installer behaviour

| Installer | Always checks (downloads if missing) | Only when the component was ticked | Never downloads |
|---|---|---|---|
| Billet Quick Editor (`Install-Billet-Editor.ps1`) | Python, FFmpeg, VC++ Redist, .NET 8 Desktop Runtime | Blender (3D Parts), ComfyUI (Billet MCP Gateway) | Studio, LUNA, Pro Tools, Adobe |
| Billet MCP Suite (`Install-Billet-MCP-Pro.ps1`) | Python, Node.js, FFmpeg, VC++ Redist, .NET 8 Desktop Runtime | Blender (Blender add-on), ComfyUI (ComfyUI), OBS (OBS), Spotify (Spotify) | Studio, LUNA, Pro Tools, Adobe |
| Billet MCP Gateway launcher (`Start-Billet-MCP.ps1`) | Python (downloads it instead of failing) | — (reports Blender / ComfyUI status only) | Everything else — a launcher must not silently pull a ~350 MB Blender or ~2 GB ComfyUI on every start |

## Switches (PowerShell installers)

- `-Offline` / `-NoDownloads` — skip all downloads; missing items are
  listed in `manual-downloads.txt` and the install continues with what
  is there. Required items still fail visibly at the end.
- `-NeedBlender` / `-NeedComfyUI` / `-NeedOBS` / `-NeedSpotify` — passed by Setup.exe
  from the Components page; download those only when ticked.
- `-AllowLargeDownloads` — allows the ComfyUI portable build (~2 GB).

## What the user sees

- Components page: a "Required dependencies — auto-downloaded if
  missing" entry, with the list above in its description.
- During install: each phase in the details list + numbered log
  (`install-NNN.log`), e.g. `SKIP: Python already installed (3.12.10)
  at C:\Python312\python.exe — no download.` or `Downloading FFmpeg
  (attempt 1 of 2): ...`.
- After install: `manual-downloads.txt` in the logs folder **only if
  something is still missing**; `dependencies.json` in the Editor
  install folder records what the GUI can read (python / ffmpeg /
  blender / comfyui paths + missing list).

## Honest limits

- A download URL can go stale (a vendor renames a file). The module
  tries winget first for exactly that reason; if both routes fail it
  says so and gives the manual page — it never invents a URL.
- winget needs to be present (Windows 10 1809+ / Windows 11, built
  in). On a machine without winget, direct downloads are used.
- Signature checks apply to `.exe`/`.msi` only; `.zip` builds are
  checked by size + by finding the expected binary inside after
  extraction.
- Blender's direct MSI has no stable versioned URL, so Blender is
  winget-only (plus the manual page). If winget is missing *and*
  Blender is missing, the manual page is the answer.
