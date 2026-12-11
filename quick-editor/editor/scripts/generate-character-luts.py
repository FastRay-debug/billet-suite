#!/usr/bin/env python3
"""Generate Billet character-style 32^3 .cube LUTs from identity.

Each preset applies a distinct per-channel curve (gain/lift/gamma),
a luminance-dependent tint (shadow tint + highlight tint), an
S-curve contrast amount, and a saturation shift. Nothing is copied
from another .cube -- every value is computed from the identity grid.
"""
import json
import math
import os

BASE = os.path.expanduser(
    "~/workspace/goals/billet-audio-works-plugin-company/files/editor/presets"
)
SIZE = 32


def clamp(x):
    return max(0.0, min(1.0, x))


def scurve(x, amount):
    """amount 0 = identity, 1 = full smoothstep-ish S-curve."""
    if amount == 0:
        return x
    s = x * x * (3 - 2 * x)
    return clamp(x + (s - x) * amount)


def make_lut(p):
    lines = [
        f'TITLE "Billet {p["title"]}"',
        f"LUT_3D_SIZE {SIZE}",
        "DOMAIN_MIN 0.0 0.0 0.0",
        "DOMAIN_MAX 1.0 1.0 1.0",
    ]
    gain, lift, gamma = p["gain"], p["lift"], p["gamma"]
    sh_tint, hi_tint = p["shadow_tint"], p["highlight_tint"]
    sat, contrast = p["saturation"], p["contrast"]
    for b in range(SIZE):
        for g in range(SIZE):
            for r in range(SIZE):
                rgb = [r / (SIZE - 1), g / (SIZE - 1), b / (SIZE - 1)]
                # per-channel gain / lift / gamma
                out = []
                for i in range(3):
                    v = rgb[i] * gain[i] + lift[i]
                    v = math.pow(max(v, 0.0), gamma[i])
                    out.append(v)
                # contrast S-curve
                out = [scurve(v, contrast) for v in out]
                # luminance-dependent tints
                lum = 0.2126 * out[0] + 0.7152 * out[1] + 0.0722 * out[2]
                sh_w = (1.0 - lum) ** 2  # strongest in shadows
                hi_w = lum ** 2  # strongest in highlights
                for i in range(3):
                    out[i] += sh_tint[i] * sh_w + hi_tint[i] * hi_w
                # saturation shift around luminance
                lum2 = 0.2126 * out[0] + 0.7152 * out[1] + 0.0722 * out[2]
                out = [clamp(lum2 + (v - lum2) * sat) for v in out]
                lines.append(
                    f"{out[0]:.6f} {out[1]:.6f} {out[2]:.6f}"
                )
    return "\n".join(lines) + "\n"


PRESETS = {
    "David-Martinez": {
        "title": "David Martinez - Cyberpunk Neon",
        "gain": [1.15, 1.05, 1.18],
        "lift": [-0.02, 0.00, 0.02],
        "gamma": [0.95, 1.00, 0.92],
        # cyan shadows, hot red/pink highlights
        "shadow_tint": [0.00, 0.045, 0.065],
        "highlight_tint": [0.055, -0.015, -0.01],
        "saturation": 1.45,
        "contrast": 0.35,
        "cdl": {
            "slope": [1.15, 1.05, 1.18],
            "offset": [-0.02, 0.0, 0.02],
            "power": [0.95, 1.0, 0.92],
            "saturation": 1.45,
        },
    },
    "Ichigo-Kurosaki": {
        "title": "Ichigo Kurosaki - Getsuga Slash",
        "gain": [1.25, 1.00, 1.00],
        "lift": [0.00, -0.02, -0.02],
        "gamma": [0.90, 1.05, 1.05],
        # deep red in the highlights, cold black shadows
        "shadow_tint": [-0.01, -0.01, 0.005],
        "highlight_tint": [0.07, -0.02, -0.02],
        "saturation": 1.15,
        "contrast": 0.55,
        "cdl": {
            "slope": [1.25, 1.0, 1.0],
            "offset": [0.0, -0.02, -0.02],
            "power": [0.9, 1.05, 1.05],
            "saturation": 1.15,
        },
    },
    "Goku": {
        "title": "Goku - Super Saiyan Aura",
        "gain": [1.18, 1.10, 1.05],
        "lift": [0.00, 0.00, 0.03],
        "gamma": [0.95, 1.00, 1.00],
        # cosmic blue shadows, gold highlights
        "shadow_tint": [-0.01, 0.005, 0.045],
        "highlight_tint": [0.06, 0.03, -0.03],
        "saturation": 1.35,
        "contrast": 0.25,
        "cdl": {
            "slope": [1.18, 1.10, 1.05],
            "offset": [0.0, 0.0, 0.03],
            "power": [0.95, 1.0, 1.0],
            "saturation": 1.35,
        },
    },
    "Reggie-Star": {
        "title": "Reggie Star - Paper Trick (Jujutsu Kaisen)",
        "gain": [1.08, 1.06, 1.00],
        "lift": [0.02, 0.01, 0.00],
        "gamma": [1.00, 1.00, 1.02],
        # paper-cream / sepia / ink-black: warm paper highlights, cool ink shadows
        "shadow_tint": [0.02, 0.01, -0.01],
        "highlight_tint": [0.04, 0.02, -0.02],
        "saturation": 1.15,
        "contrast": 0.20,
        "cdl": {
            "slope": [1.08, 1.06, 1.00],
            "offset": [0.02, 0.01, 0.00],
            "power": [1.00, 1.00, 1.02],
            "saturation": 1.15,
        },
    },
    "Megumi-Fushiguro": {
        "title": "Megumi Fushiguro - Ten Shadows (Purple)",
        "gain": [1.02, 0.98, 1.16],
        "lift": [0.00, 0.00, 0.02],
        "gamma": [1.00, 1.00, 1.04],
        # purple shadows / black crush, violet highlight glow
        "shadow_tint": [0.03, -0.01, 0.06],
        "highlight_tint": [0.02, -0.01, 0.04],
        "saturation": 1.30,
        "contrast": 0.30,
        "cdl": {
            "slope": [1.02, 0.98, 1.16],
            "offset": [0.00, 0.00, 0.02],
            "power": [1.00, 1.00, 1.04],
            "saturation": 1.30,
        },
    },
}

for name, p in PRESETS.items():
    cube = make_lut(p)
    with open(os.path.join(BASE, "luts", f"Billet-{name}.cube"), "w") as f:
        f.write(cube)
    with open(os.path.join(BASE, "cdl", f"Billet-{name}.json"), "w") as f:
        json.dump(p["cdl"], f, indent=2)
        f.write("\n")
    print(f"wrote Billet-{name}.cube + .json")
print("done")
