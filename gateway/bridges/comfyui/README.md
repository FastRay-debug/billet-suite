# ComfyUI expansion — gateway-side tools (no bridge file needed)

ComfyUI's native HTTP API already covers everything these tools do —
the gateway wraps it, it does not re-implement generation. That is why
there is no `comfyui_*.py` bridge file in this folder: the gateway
already speaks to ComfyUI on `127.0.0.1:8188` directly (see
`billet_mcp_server.py` — ComfyUI client).

## New tools (in `../daw_obs_spotify_comfy_tools.json`)

| Tool | ComfyUI API | What it does |
|---|---|---|
| `comfyui_get_image` | `GET /view?filename=…&subfolder=…&type=…` | Download an output image by filename into the 3D Library, categorised |
| `comfyui_queue_zimage` | `POST /prompt` | ZImageTurbo render workflow — fast high-quality renders (hero images, part renders, skins). Params: prompt_text, model, seed, width, height |
| `comfyui_queue_qwen` | `POST /prompt` | Qwen / TripoSG image-to-3D workflow — geometry from a reference image. Params: image, model, prompt_text |
| `comfyui_list_queue` | `GET /queue` | Running prompt + pending prompts |
| `comfyui_get_history` | `GET /history` and `GET /history/{prompt_id}` | All prompts, or one prompt's results |
| `comfyui_upload_image` | `POST /upload/image` | Upload an image into ComfyUI's input folder so a workflow can use it |

Existing ComfyUI tools (already in `tools.json`, not duplicated):
`comfyui_status`, `comfyui_queue_prompt`, `comfyui_get_output`,
`comfyui_list_models`, `comfyui_interrupt`, `comfyui_system_stats`.

## Pipeline — Qwen + ZImageTurbo + TripoSG

- **Qwen** — image-to-3D geometry. Makes the mesh from a reference image.
  Slower, structural.
- **TripoSG** — also image-to-3D (in ComfyUI's `diffusers/` models folder).
  Alternative to Qwen for geometry.
- **ZImageTurbo** — fast high-quality renders. Hero images, part renders,
  skin previews, product shots.
- **Pipeline: Qwen / TripoSG builds the part → ZImage renders it beautifully.**
  ZImage also works standalone for 2D hero / skin renders from a prompt.

## Standing rule — model names are never guessed

The `model` param on `comfyui_queue_zimage` / `comfyui_queue_qwen`
must be a checkpoint name confirmed by `comfyui_list_models` (real
filenames on disk). The workflow model slots are placeholders until
Fast confirms the exact ZImage + Qwen (+ TripoSG) checkpoint filenames.
Do not run with a guessed checkpoint.

## Port rule — ComfyUI MUST be on 8188 (fixed 2026-12-09)

ComfyUI Desktop defaults to port **8000**, not 8188 — and port 8000 is
already Billet MCP Suite (pythonw.exe, correct, do not kill it, do not move it).
So ComfyUI Desktop pops up "Port already in use — Port 8000 is already
in use by pythonw.exe" if its port is still 8000.

- **Fix (one click, already installed on the tower):** close Comfy
  Desktop first, then Studio > Workspace > Scripts > Utility >
  **Billet-Fix-ComfyUI-Port-8188**, then start ComfyUI again. It backs
  up every config it touches, changes an existing `--port 8000` to
  `--port 8188`, and prints what it could not change.
- **Standalone fix:** `Fix-ComfyUI-Port-8188.ps1` (+ `.bat`) in this
  folder — double-click it on the tower.
- **By hand:** new Comfy Desktop: Builds > build "ComfyUI" > Startup
  arguments > `--port 8188`; Legacy Desktop: Settings > Server Config >
  Port 8000 → 8188, Listen stays `127.0.0.1`.
- **Never** click "Use next available port" — that moves ComfyUI to a
  random port Billet MCP Gateway will not look at. **Never** kill pythonw.exe
  or move port 8000 — that is Billet MCP Suite.
- Verify: http://127.0.0.1:8188 loads ComfyUI; port 8000 still answers
  Billet MCP Suite (401 without a token = up, auth enforced).

## What ComfyUI cannot do

- Nothing without ComfyUI running (Comfy Desktop, port 8188).
- ComfyUI has zero built-in auth — the gateway (8001, fixed token,
  tailnet only) is the only front door. Never expose 8188 directly.
