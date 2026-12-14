#!/usr/bin/env python3
"""Billet Ollama client — local LLM on the tower, stdlib only.

Ollama (127.0.0.1:11434) is LOCAL ONLY: no cloud, no API key, no
account. The gateway talks to it over plain HTTP on the tower, the
same way it talks to ComfyUI on 8188 — the gateway is the only thing
on the tailnet, and Ollama itself stays bound to localhost (Cloud OFF,
"Expose Ollama to the network" OFF in Ollama Settings).

Models already on the tower (2026-12-10, verified live — do NOT pull
them again):
  - qwen3-coder:30b   (~17.3 GB) — default, best local coder on the tower
  - qwen2.5-coder:14b (~8.4 GB)  — fast fallback
  - qwen2.5-coder:1.5b-base (~0.94 GB)
Model dir is custom, not the Ollama default:
  C:\\Rap Tyght\\AI\\.ollama\\models

Qwen Code (the terminal app, `ollama launch qwen --model
qwen3-coder:30b`) is for FAST to type to. This client is for MUSE to
talk to the SAME model silently — no terminal window, no typing on
Fast's screen. The two are different front ends to the same local
model; the ComfyUI Qwen-Image models (.safetensors) are NOT usable
here — different architecture, different format.

First reply after Ollama has been idle can take minutes: the 17 GB
model has to load (partial CPU offload on the 12 GB RTX 3060), so the
default timeout here is 600 seconds. While the model stays loaded,
replies are much faster.
"""
import json
import time
import urllib.error
import urllib.request

DEFAULT_MODEL = "qwen3-coder:30b"
FALLBACK_MODEL = "qwen2.5-coder:14b"
DEFAULT_TIMEOUT = 600  # seconds — first load of the 17 GB model is slow
MAX_CODE_CHARS = 12000

REVIEW_SYSTEM = (
    "You are Qwen, a code reviewer looking at Billet Audio Works code "
    "(Billet MCP Suite / Billet MCP Gateway / Billet Quick Editor — "
    "Python, PowerShell, NSIS installer scripts). Be plain and specific: "
    "list real bugs, pitfalls, and concrete improvements with file/line "
    "references where you can. Say plainly if something is fine. Do not "
    "invent features that are not in the code, and do not claim a fix "
    "works until it is tested."
)


def ollama_base(cfg):
    o = (cfg or {}).get("ollama", {})
    return "http://%s:%d" % (o.get("host", "127.0.0.1"),
                             o.get("port", 11434))


def ollama_default_model(cfg):
    return (cfg or {}).get("ollama", {}).get("default_model", DEFAULT_MODEL)


def ollama_call(cfg, method, path, body=None, timeout=30):
    """One Ollama HTTP call. Returns {"ok": True, "data": ...} or
    {"ok": False, "error": ...} — never raises, never claims Ollama
    is up when it is not."""
    url = ollama_base(cfg) + path
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers={
        "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            raw = r.read()
            try:
                return {"ok": True, "data": json.loads(raw.decode())}
            except Exception:
                return {"ok": True, "data_text": raw.decode(errors="replace")}
    except urllib.error.HTTPError as exc:
        try:
            detail = exc.read().decode(errors="replace")[:500]
        except Exception:
            detail = ""
        return {"ok": False, "error": f"Ollama HTTP {exc.code}: {detail}"}
    except Exception as exc:
        return {"ok": False, "error": f"Ollama not reachable ({url}): {exc}. "
                "Start Ollama on the tower first (Ollama desktop app) — "
                "it must be running for any ollama_* tool to work."}


def ollama_status(cfg):
    """Is Ollama up, which models are installed, which is loaded."""
    root = ollama_call(cfg, "GET", "/", timeout=5)
    tags = ollama_call(cfg, "GET", "/api/tags", timeout=10)
    ps = ollama_call(cfg, "GET", "/api/ps", timeout=10)
    models = []
    if tags.get("ok") and isinstance(tags.get("data"), dict):
        models = [m.get("name", "") for m in tags["data"].get("models", [])]
    loaded = []
    if ps.get("ok") and isinstance(ps.get("data"), dict):
        loaded = [m.get("name", "") for m in ps["data"].get("models", [])]
    up = bool(root.get("ok") or tags.get("ok"))
    out = {"ok": up,
           "running": up,
           "version": (root.get("data_text", "") or "").strip(),
           "models": models,
           "loaded": loaded,
           "default_model": ollama_default_model(cfg),
           "fallback_model": (cfg or {}).get("ollama", {}).get(
               "fallback_model", FALLBACK_MODEL),
           "api": ollama_base(cfg),
           "note": "Local only — no cloud, no API key. "
                   "Cloud OFF, network expose OFF in Ollama Settings."}
    if not up:
        out["error"] = tags.get("error") or root.get("error") or \
            "Ollama is not running on the tower."
        out["setup_step"] = (cfg or {}).get("ollama", {}).get(
            "setup_step", "Open the Ollama desktop app on the tower.")
    return out


def ollama_list_models(cfg):
    st = ollama_status(cfg)
    if not st.get("ok"):
        return st
    return {"ok": True, "models": st.get("models", []),
            "loaded": st.get("loaded", []),
            "default_model": st.get("default_model"),
            "note": "These are the models already downloaded on the tower. "
                    "Do not pull a model that is already listed here."}


def _chat_result(cfg, model, data, started):
    msg = (data.get("message") or {}).get("content", "")
    return {"ok": True, "model": model,
            "reply": msg,
            "reply_chars": len(msg),
            "done": data.get("done"),
            "done_reason": data.get("done_reason"),
            "eval_count": data.get("eval_count"),
            "eval_duration_seconds": (data.get("eval_duration") or 0) / 1e9,
            "total_duration_seconds": (data.get("total_duration") or 0) / 1e9,
            "seconds": round(time.time() - started, 1),
            "note": "Reply came from the local Ollama model on the tower — "
                    "offline, no cloud, no usage charged."}


def ollama_chat(cfg, prompt, model=None, system=None, timeout=None,
                temperature=None):
    """Send a chat prompt to a local model. Default model
    qwen3-coder:30b. Timeout defaults to 600s — the first reply after
    idle can take minutes while the 17 GB model loads."""
    if not (prompt or "").strip():
        return {"ok": False, "error": "ollama_chat needs args.prompt."}
    model = model or ollama_default_model(cfg)
    timeout = DEFAULT_TIMEOUT if timeout is None else int(timeout)
    messages = []
    if system:
        messages.append({"role": "system", "content": system})
    messages.append({"role": "user", "content": prompt})
    body = {"model": model, "messages": messages, "stream": False}
    if temperature is not None:
        body["options"] = {"temperature": float(temperature)}
    started = time.time()
    r = ollama_call(cfg, "POST", "/api/chat", body, timeout=timeout)
    if not r.get("ok"):
        return r
    return _chat_result(cfg, model, r.get("data") or {}, started)


def ollama_generate(cfg, prompt, model=None, system=None, timeout=None,
                    temperature=None):
    """Plain completion (no chat history) via /api/generate."""
    if not (prompt or "").strip():
        return {"ok": False, "error": "ollama_generate needs args.prompt."}
    model = model or ollama_default_model(cfg)
    timeout = DEFAULT_TIMEOUT if timeout is None else int(timeout)
    body = {"model": model, "prompt": prompt, "stream": False}
    if system:
        body["system"] = system
    if temperature is not None:
        body["options"] = {"temperature": float(temperature)}
    started = time.time()
    r = ollama_call(cfg, "POST", "/api/generate", body, timeout=timeout)
    if not r.get("ok"):
        return r
    data = r.get("data") or {}
    return {"ok": True, "model": model,
            "reply": data.get("response", ""),
            "reply_chars": len(data.get("response", "")),
            "done": data.get("done"),
            "done_reason": data.get("done_reason"),
            "eval_count": data.get("eval_count"),
            "total_duration_seconds": (data.get("total_duration") or 0) / 1e9,
            "seconds": round(time.time() - started, 1),
            "note": "Reply came from the local Ollama model on the tower — "
                    "offline, no cloud, no usage charged."}


def ollama_review_code(cfg, code, filename="", model=None, timeout=None):
    """Ask the local model to review code. `code` is capped at
    MAX_CODE_CHARS so a whole repo is never pasted in one call —
    review one file (or one part) at a time."""
    if not (code or "").strip():
        return {"ok": False, "error": "ollama_review_code needs code — "
                "args.code (inline) or args.file (path under the allowlist)."}
    code = code[:MAX_CODE_CHARS]
    name = filename or "code snippet"
    prompt = ("Review this code and report real bugs, pitfalls, and "
              f"concrete improvements, plainly and specifically.\n\n"
              f"File: {name}\n```\n{code}\n```")
    r = ollama_chat(cfg, prompt, model=model, system=REVIEW_SYSTEM,
                    timeout=timeout)
    if not r.get("ok"):
        return r
    r["file"] = name
    r["code_chars"] = len(code)
    r["truncated"] = len(code) >= MAX_CODE_CHARS
    return r
