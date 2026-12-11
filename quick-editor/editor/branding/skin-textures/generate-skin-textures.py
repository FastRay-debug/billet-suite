#!/usr/bin/env python3
"""Generate baked skin textures for the Billet Quick Editor GUI (WPF).

Why: the v3 skin renders are AI images with real brushed metal, carbon
fibre, riveted steel and 3D knobs. The live GUI was flat 2-stop gradients
only. WPF cannot do true 3D bevels/glow by itself, and the Blender parts
batch only exports .blend/.fbx (3D models, no 2D textures). So the exact
look is achieved the way real hardware-plugin UIs do it: baked 2D
textures, drawn once, used as panel backgrounds and knob faces.

Outputs (branding/skin-textures/):
  skin<N>-panel.png  - 512x512 tileable panel texture per skin
  knob-<N>.png       - 256x256 3D knob face (transparent), accent ring
Regenerate with: python3 generate-skin-textures.py
"""
import math, random
from PIL import Image, ImageDraw, ImageFilter

OUT = "/home/hatch/workspace/goals/billet-audio-works-plugin-company/files/editor/branding/skin-textures"
import os
os.makedirs(OUT, exist_ok=True)

def tileable_noise(size, scale=6.0, seed=1):
    """Periodic value noise: seamless when tiled (wraps in both axes)."""
    rnd = random.Random(seed)
    gw = 16
    grid = [[rnd.random() for _ in range(gw + 1)] for _ in range(gw + 1)]
    for y in range(gw + 1):
        grid[y][gw] = grid[y][0]
    for x in range(gw + 1):
        grid[gw][x] = grid[0][x]
    img = Image.new("L", (size, size))
    px = img.load()
    for y in range(size):
        fy = (y / size) * gw
        y0, y1, ty = int(fy) % gw, (int(fy) + 1) % gw, fy - int(fy)
        for x in range(size):
            fx = (x / size) * gw
            x0, x1, tx = int(fx) % gw, (int(fx) + 1) % gw, fx - int(fx)
            v = (grid[y0][x0] * (1 - tx) + grid[y0][x1] * tx) * (1 - ty) + \
                (grid[y1][x0] * (1 - tx) + grid[y1][x1] * tx) * ty
            px[x, y] = int(v * 255)
    return img.filter(ImageFilter.GaussianBlur(1.2))

def brushed(base, streak, size=512, seed=1, vertical=False):
    """Brushed metal: base colour + horizontal streaks + fine noise."""
    rnd = random.Random(seed)
    img = Image.new("RGB", (size, size), base)
    noise = tileable_noise(size, seed=seed)
    d = ImageDraw.Draw(img)
    # long horizontal streaks (periodic in y so the tile wraps)
    for i in range(600):
        y = rnd.randrange(size)
        length = rnd.randrange(40, 220)
        x0 = rnd.randrange(size)
        light = rnd.random() < 0.5
        col = tuple(min(255, c + rnd.randrange(12, 30)) if light else
                    max(0, c - rnd.randrange(12, 28)) for c in streak)
        d.line([(x0, y), (x0 + length, y)], fill=col, width=1)
    img = Image.blend(img, Image.merge("RGB", (noise, noise, noise)), 0.12)
    # subtle vertical vignette so panels read as 3D (darker at edges)
    vig = Image.new("L", (size, size), 0)
    vd = ImageDraw.Draw(vig)
    vd.rectangle([0, 0, size - 1, 10], fill=28)
    vd.rectangle([0, size - 11, size - 1, size - 1], fill=36)
    vd.rectangle([0, 0, 10, size - 1], fill=18)
    vd.rectangle([size - 11, 0, size - 1, size - 1], fill=18)
    black = Image.new("RGB", (size, size), (0, 0, 0))
    img = Image.composite(black, img, vig.filter(ImageFilter.GaussianBlur(6)))
    return img

def carbon(base, gold, size=512):
    """Carbon-fibre 2x2 twill weave, tileable (8 px cells)."""
    img = Image.new("RGB", (size, size), base)
    d = ImageDraw.Draw(img)
    cell = 16
    for cy in range(0, size, cell):
        for cx in range(0, size, cell):
            horiz = ((cx // cell) + (cy // cell)) % 2 == 0
            for i in range(cell):
                t = i / cell
                bright = 14 + int(22 * (1 - abs(t - 0.5) * 2))
                col = tuple(min(255, c + bright) for c in base)
                if horiz:
                    d.line([(cx, cy + i), (cx + cell - 1, cy + i)], fill=col)
                else:
                    d.line([(cx + i, cy), (cx + i, cy + cell - 1)], fill=col)
    # gold sheen diagonal
    sheen = Image.new("RGB", (size, size), (0, 0, 0))
    sd = ImageDraw.Draw(sheen)
    for i in range(-size, size * 2, 90):
        sd.line([(i, 0), (i + size, size)], fill=gold, width=14)
    sheen = sheen.filter(ImageFilter.GaussianBlur(30))
    img = Image.blend(img, Image.blend(img, sheen, 0.35), 0.18)
    return img

def blueprint(base, line, size=512):
    """Riveted blueprint steel: brushed blue + faint grid + panel seams."""
    img = brushed(base, line, size=size, seed=7)
    d = ImageDraw.Draw(img)
    for x in range(0, size + 1, 128):
        d.line([(x, 0), (x, size)], fill=tuple(min(255, c + 18) for c in line), width=2)
        d.line([(x + 2, 0), (x + 2, size)], fill=tuple(max(0, c - 14) for c in base), width=1)
    for y in range(0, size + 1, 128):
        d.line([(0, y), (size, y)], fill=tuple(min(255, c + 14) for c in line), width=1)
    return img

def hexcol(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))

def knob(accent, size=256):
    """3D knob face: chrome dome, knurled edge ticks, accent ring,
    top highlight, indicator line. Transparent outside the circle."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = cy = size // 2
    r = size // 2 - 6
    # body: dome shading - brighter toward the upper-left light source,
    # darker at the rim (drawn per-pixel via rings + offset highlight)
    for i in range(r, 0, -1):
        t = i / r
        base = 34 + int(72 * (1 - t) ** 1.4)
        col = (base + 16, base + 16, base + 22, 255)
        d.ellipse([cx - i, cy - i, cx + i, cy + i], fill=col)
    # knurl ticks around the rim
    for a in range(0, 360, 6):
        rad = math.radians(a)
        x0 = cx + int(math.cos(rad) * (r - 2)); y0 = cy + int(math.sin(rad) * (r - 2))
        x1 = cx + int(math.cos(rad) * (r - 12)); y1 = cy + int(math.sin(rad) * (r - 12))
        d.line([(x0, y0), (x1, y1)], fill=(175, 175, 184, 255), width=2)
    # accent ring
    d.ellipse([cx - r + 4, cy - r + 4, cx + r - 4, cy + r - 4],
              outline=hexcol(accent) + (255,), width=5)
    # top-left dome highlight, CLIPPED to the knob circle
    hl = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    hd = ImageDraw.Draw(hl)
    hd.ellipse([cx - r + 14, cy - r + 6, cx + 10, cy - r + 62], fill=(255, 255, 255, 80))
    hl = hl.filter(ImageFilter.GaussianBlur(8))
    mask = Image.new("L", (size, size), 0)
    md = ImageDraw.Draw(mask)
    md.ellipse([cx - r + 5, cy - r + 5, cx + r - 5, cy + r - 5], fill=255)
    img = Image.composite(Image.alpha_composite(img, hl), img, mask)
    # indicator line at top (12 o'clock), accent colour
    d = ImageDraw.Draw(img)
    d.line([(cx, cy - r + 16), (cx, cy - r + 38)], fill=hexcol(accent) + (255,), width=6)
    d.ellipse([cx - 5, cy - r + 12, cx + 5, cy - r + 22], fill=hexcol(accent) + (255,))
    # centre cap
    d.ellipse([cx - 16, cy - 16, cx + 16, cy + 16], fill=(12, 12, 16, 255),
              outline=(70, 70, 78, 255), width=2)
    return img

SKINS = {
    1: ("gunmetal", brushed((28, 28, 34), (58, 58, 66), seed=1), "#FF6B1A"),
    2: ("carbon", carbon((33, 29, 21), (212, 175, 55)), "#D4AF37"),
    3: ("blueprint", blueprint((23, 58, 94), (74, 118, 158), ), "#35E0E6"),
    4: ("bunker", brushed((29, 24, 48), (70, 58, 110), seed=4), "#A78BFA"),
}
for num, (name, panel, accent) in SKINS.items():
    panel.save(f"{OUT}/skin{num}-panel.png")
    knob(accent).save(f"{OUT}/knob-{num}.png")
    print(f"skin{num} {name}: panel + knob {accent}")
print("done:", sorted(os.listdir(OUT)))
