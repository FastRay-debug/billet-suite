#!/usr/bin/env python3
r"""Billet parts - ComfyUI ZImageTurbo polish (tower-local, run on the tower).

Step two, second half: Blender renders first (Billet-Parts-Render-Skins.py),
ComfyUI render second. This script polishes the Blender skin renders with
ZImageTurbo (confirmed model: diffusion_models/z_image_turbo_int8_convrot.safetensors)
via the ComfyUI HTTP API on 127.0.0.1:8188.

NO NODE NAMES ARE GUESSED: the script reads /object_info from the LIVE
ComfyUI on the tower and picks the loader nodes + model/clip/vae filenames
ComfyUI itself reports. If ComfyUI is down, or the ZImage loader / a text
encoder / a VAE cannot be found, it prints a plain POLISH SKIPPED line and
exits 0 - the Blender renders ARE the GUI textures, polish is enhancement
only. Never hangs: every HTTP call has a timeout and polling is capped.

Usage (tower, PowerShell):
  python Billet-Parts-ComfyUI-Polish.py [library-root]
  library default: C:\Rap Tyght\AI\3D Library
Inputs : <library>\Renders\Skins\gui\*.png  (Blender renders)
Outputs: <library>\Renders\Skins\polished\*.png (ZImage-polished, same names)
         The runner copies polished files over the gui files only when a
         polished file exists and is non-empty; otherwise gui files stay.
"""
import json, os, sys, time, urllib.request, urllib.error

LIB = sys.argv[1] if len(sys.argv) > 1 else r"C:\Rap Tyght\AI\3D Library"
COMFY = "http://127.0.0.1:8188"
ZIMAGE = "z_image_turbo_int8_convrot.safetensors"
COMFY_INPUT = r"C:\Users\Dell\Documents\ComfyUI\input"

def http(method, path, payload=None, timeout=30):
    req = urllib.request.Request(COMFY + path,
                                 data=json.dumps(payload).encode() if payload is not None else None,
                                 headers={"Content-Type": "application/json"}, method=method)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read() or b"{}")

def pick_loader(object_info):
    """Find (node, input-key, filename) for the ZImage diffusion model,
    a text encoder, and a VAE - from what live ComfyUI reports."""
    model = clip = vae = None
    for node, spec in object_info.items():
        req = (spec.get("input") or {}).get("required", {})
        for key, val in req.items():
            if not (isinstance(val, list) and val and isinstance(val[0], list) and val[0]):
                continue
            k = key.lower()
            files = val[0]
            if "z_image" in str(files) or ZIMAGE in files:
                if model is None and any(w in k for w in ("model", "unet", "diffusion")):
                    model = (node, key, ZIMAGE)
            if clip is None and "clip" in k:
                qwen = [f for f in files if "qwen" in f.lower()]
                clip = (node, key, qwen[0] if qwen else files[0])
            if vae is None and "vae" in k:
                z = [f for f in files if "z_image" in f.lower()]
                vae = (node, key, z[0] if z else files[0])
    return model, clip, vae

def main():
    gui_dir = os.path.join(LIB, "Renders", "Skins", "gui")
    out_dir = os.path.join(LIB, "Renders", "Skins", "polished")
    os.makedirs(out_dir, exist_ok=True)
    inputs = sorted(f for f in os.listdir(gui_dir) if f.lower().endswith(".png")) if os.path.isdir(gui_dir) else []
    if not inputs:
        print("POLISH SKIPPED: no Blender renders in %s - run Billet-Parts-Render-Skins.py first" % gui_dir)
        return 0
    try:
        info = http("GET", "/object_info", timeout=30)
    except Exception as e:
        print("POLISH SKIPPED: ComfyUI is not answering on 127.0.0.1:8188 (%s). Blender renders stand as the GUI textures." % e)
        return 0
    model, clip, vae = pick_loader(info)
    if not model:
        print("POLISH SKIPPED: live ComfyUI reports no loader for %s. Blender renders stand." % ZIMAGE)
        return 0
    if not clip or not vae:
        print("POLISH SKIPPED: live ComfyUI is missing a text encoder or VAE for ZImage (clip=%s vae=%s). Blender renders stand." % (clip, vae))
        return 0
    print("POLISH: model %s via %s, clip %s via %s, vae %s via %s" % (model[2], model[0], clip[2], clip[0], vae[2], vae[0]))
    if not os.path.isdir(COMFY_INPUT):
        print("POLISH SKIPPED: ComfyUI input folder not found: %s" % COMFY_INPUT)
        return 0
    import shutil
    done = 0
    for fname in inputs:
        src = os.path.join(gui_dir, fname)
        shutil.copy(src, os.path.join(COMFY_INPUT, fname))
        # img2img: LoadImage -> VAEEncode -> KSampler -> VAEDecode -> SaveImage
        prompt = {
            "1": {"class_type": "LoadImage", "inputs": {"image": fname}},
            "2": {"class_type": model[0], "inputs": {model[1]: model[2]}},
            "3": {"class_type": clip[0], "inputs": {clip[1]: clip[2]}},
            "4": {"class_type": vae[0], "inputs": {vae[1]: vae[2]}},
            "5": {"class_type": "CLIPTextEncode", "inputs": {
                "text": "brushed gunmetal 3D hardware part, clean technical plugin UI texture, crisp machined metal, subtle glow, photoreal product render, dark background",
                "clip": ["3", 0]}},
            "6": {"class_type": "CLIPTextEncode", "inputs": {
                "text": "flat, cartoon, text, watermark, blurry, low detail",
                "clip": ["3", 0]}},
            "7": {"class_type": "VAEEncode", "inputs": {"pixels": ["1", 0], "vae": ["4", 0]}},
            "8": {"class_type": "KSampler", "inputs": {
                "model": ["2", 0], "positive": ["5", 0], "negative": ["6", 0],
                "latent_image": ["7", 0], "seed": 7, "steps": 8, "cfg": 1.0,
                "sampler_name": "euler", "scheduler": "simple", "denoise": 0.35}},
            "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["4", 0]}},
            "10": {"class_type": "SaveImage", "inputs": {"images": ["9", 0],
                "filename_prefix": "Billet-Polished-" + os.path.splitext(fname)[0]}},
        }
        try:
            resp = http("POST", "/prompt", {"prompt": prompt, "client_id": "billet-parts-polish"}, timeout=30)
        except Exception as e:
            print("POLISH FAIL: queue failed for %s (%s) - Blender render kept" % (fname, e))
            continue
        pid = resp.get("prompt_id")
        if not pid:
            print("POLISH FAIL: no prompt_id for %s - Blender render kept" % fname)
            continue
        ok = False
        for _ in range(60):  # max ~5 min per image, then move on
            time.sleep(5)
            try:
                hist = http("GET", "/history/%s" % pid, timeout=15)
            except Exception:
                continue
            entry = hist.get(pid, {})
            if entry.get("status", {}).get("status_str") == "success":
                ok = True
                break
            if entry.get("status", {}).get("completed"):
                break
        if not ok:
            print("POLISH FAIL: %s did not finish in 5 minutes - Blender render kept" % fname)
            continue
        outs = entry.get("outputs", {}).get("10", {}).get("images", [])
        if not outs:
            print("POLISH FAIL: no output image for %s - Blender render kept" % fname)
            continue
        img = outs[0]
        try:
            req = urllib.request.Request(COMFY + "/view?filename=%s&subfolder=%s&type=%s" % (
                img["filename"], img.get("subfolder", ""), img.get("type", "output")))
            with urllib.request.urlopen(req, timeout=30) as r:
                data = r.read()
        except Exception as e:
            print("POLISH FAIL: could not download %s (%s) - Blender render kept" % (fname, e))
            continue
        if not data:
            print("POLISH FAIL: empty download for %s - Blender render kept" % fname)
            continue
        with open(os.path.join(out_dir, fname), "wb") as f:
            f.write(data)
        print("BILLET POLISH OK: %s -> %s (%d bytes)" % (fname, os.path.join(out_dir, fname), len(data)))
        done += 1
    print("BILLET POLISH DONE: %d of %d polished (the rest keep their Blender renders)" % (done, len(inputs)))
    return 0

if __name__ == "__main__":
    sys.exit(main())
