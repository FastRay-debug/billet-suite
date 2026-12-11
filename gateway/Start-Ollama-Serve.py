# Start-Ollama-Serve.py - Billet MCP Gateway v0.6.7
# Starts `ollama serve` detached on the tower with OLLAMA_MODELS
# pointed at the already-downloaded models dir. Run ONCE via Blender
# headless (gateway blender_launch --background --python <this file>)
# when the gateway itself cannot start Ollama yet (e.g. before its
# restart picks up the v0.6.7 app_launch ollama fix). No window, no
# typing, no model downloads - the models are already on disk.
# Exits after spawning; Ollama keeps running detached.
import os
import subprocess

OLLAMA = r"C:\Rap Tyght\AI\Apps\Ollama\ollama.exe"
MODELS = r"C:\Rap Tyght\AI\.ollama\models"
LOG = (r"C:\Users\Dell\AppData\Local\Billet Audio Works\Billet Pro"
       r"\logs\ollama-serve.log")

for _p, _what in ((OLLAMA, "ollama.exe"), (MODELS, "models dir")):
    if not os.path.exists(_p):
        raise SystemExit("OLLAMA_SERVE_ABORT %s not found: %s" % (_what, _p))

os.makedirs(os.path.dirname(LOG), exist_ok=True)
_logf = open(LOG, "ab")
_env = dict(os.environ)
_env["OLLAMA_MODELS"] = MODELS
_proc = subprocess.Popen(
    [OLLAMA, "serve"], stdin=subprocess.DEVNULL,
    stdout=_logf, stderr=_logf, env=_env, close_fds=True,
    creationflags=(subprocess.DETACHED_PROCESS
                   | subprocess.CREATE_NEW_PROCESS_GROUP))
print("OLLAMA_SERVE_STARTED pid=%d models=%s" % (_proc.pid, MODELS), flush=True)
