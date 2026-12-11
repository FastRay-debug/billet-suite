# Billet Ollama bridge — local LLM on the tower

Ollama runs on the tower at `127.0.0.1:11434`, **localhost only**
(Cloud OFF, "Expose Ollama to the network" OFF). No cloud, no API
key, no account, no usage charged. The gateway talks to it over plain
HTTP, the same way it talks to ComfyUI on 8188.

## Two ways to use the same local model — don't mix them up

- **Qwen Code** (terminal app, `ollama launch qwen --model
  qwen3-coder:30b`, v0.29.8) — for **Fast to type to**. It is a
  terminal app; the only way to talk to it is typing in its window.
- **This bridge (`ollama_*` gateway tools)** — for **Muse to talk to
  the same model silently**. No terminal window, no typing on Fast's
  screen. It calls Ollama's HTTP API (`/api/chat`, `/api/generate`,
  `/api/tags`, `/api/ps`) directly.

## Models already on the tower (2026-12-10, verified — do NOT pull again)

| Model | Size | Use |
|---|---|---|
| `qwen3-coder:30b` | ~17.3 GB | Default — best local coder on the tower |
| `qwen2.5-coder:14b` | ~8.4 GB | Fast fallback |
| `qwen2.5-coder:1.5b-base` | ~0.94 GB | Tiny, not for real coding |

Model dir is custom, not the Ollama default:
`C:\Rap Tyght\AI\.ollama\models` (set in Ollama Settings).
C: has only ~3.6 GB free — another big model will not fit there.

The ComfyUI Qwen files (`qwen_image_*`, `qwen_2.5_vl_7b`, …) are
**image models, not coder models** — `.safetensors` diffusion weights,
not GGUF language models. Ollama cannot load them and they cannot be
reused for coding.

## Gateway tools (v0.6.5)

- `ollama_status` — is Ollama up, which models are installed, which
  is loaded, default model. Honest `ok: false` + setup step when it
  is down.
- `ollama_list_models` — installed models only. Check this before
  pulling anything.
- `ollama_chat` — send a chat prompt. Params: `prompt` (required),
  `model` (default `qwen3-coder:30b`), `system` (optional),
  `temperature` (optional), `timeout` (default 600s).
- `ollama_generate` — plain completion via `/api/generate`. Same
  params as `ollama_chat`.
- `ollama_review_code` — ask the local model to review code. Params:
  `file` (path under the allowlist — 3D Library / Billet scripts /
  gateway dir) or `code` (inline, capped at 12,000 chars),
  `model`, `timeout`. Returns the model's findings plus timing.

First reply after Ollama has been idle can take ~3.5 minutes: the
17 GB model has to load (partial CPU offload on the 12 GB RTX 3060).
While the model stays loaded, replies are much faster. That is why
the default timeout is 600 seconds — a short timeout would look like
a failure when the model is just loading.

## Honest limits

Even `qwen3-coder:30b` will not match Muse / Claude on big multi-file
Billet work — it is the best local option on this hardware, good for
everyday coding, fixing functions, and small-to-medium edits, weaker
at holding a whole project in its head. Its findings are a second
opinion, not a verdict: verify before acting on them.
