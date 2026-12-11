# Billet Character Style Presets

Five original Billet Audio Works character-style presets for the Billet Quick Editor.
Each character gets a LUT (`.cube`), a CDL (`.json`) and a Fusion template (`.setting`).

> **Honest note:** these are *style inspirations*, not copies. No footage, logos,
> artwork, or copyrighted assets from any show were used. Palettes and effect ideas
> were researched from public descriptions of each character's look, then rebuilt
> from scratch as original Billet presets. Apply them to your own footage.

## How to use

1. Drop the `.cube` on a clip (or the matching `.json` CDL values in a Color
   Corrector node) for the base grade.
2. Drop the `.setting` in Fusion for the effect stack starting point.
3. Add keyframes by hand in Fusion for the animated motion — the templates are
   static starting points.

## MCP limit (Studio 21.0.2.4)

On Studio 21.0.2.4 the MCP bridge cannot set speed ramps, transitions, fades,
or keyframes — that needs Studio 21.1+. On this version the presets use
**cut-pattern + static punch**: hard cuts on the beat, static zoom/shake/glow
values, no animated ramps. Upgrade to 21.1+ (or keyframe by hand in Fusion)
for the full animated versions.

## 1. David Martinez — Cyberpunk: Edgerunners

| | |
|---|---|
| **Files** | `luts/Billet-David-Martinez.cube`, `cdl/Billet-David-Martinez.json`, `fusion/Billet-David-Martinez.setting` |
| **Palette** | Near-black `#0A0A0F`, neon cyan `#00F0FF`, hot red / pink `#FF2A55`, acid yellow jacket accent `#FFD400`, sickly green `#7CFF00` |
| **Grade** | Crushed blacks, high saturation (1.45), cyan shadows, red/pink highlights. Slope `[1.15, 1.05, 1.18]`, offset `[-0.02, 0, 0.02]`, power `[0.95, 1.0, 0.92]` |
| **Signature effects** | Sandevistan afterimages (duplicate clip 2 frames back, 40% opacity, cyan/red tint offset), speed lines, glitch burst (3–5 frames), flash frame on the drop, zoom punch + small shake |
| **Cut pacing** | Fast and frantic — 4–8 frame bursts on the Sandevistan hits, then a frozen-time hold so the afterimages read. Tragic, gritty, never clean |
| **Text style** | Bold condensed caps, cyan with a red glitch shadow; short tags like `SANDEVISTAN` / `NIGHT CITY` |
| **Music feel** | Dark synthwave / phonk, distorted bass, sirens; the drop lands on the chrome-out moment |

## 2. Ichigo Kurosaki — Bleach

| | |
|---|---|
| **Files** | `luts/Billet-Ichigo-Kurosaki.cube`, `cdl/Billet-Ichigo-Kurosaki.json`, `fusion/Billet-Ichigo-Kurosaki.setting` |
| **Palette** | Black `#000000`, white `#FFFFFF`, deep red `#C40000`, hollow-mask white, orange hair accent `#FF7A00` |
| **Grade** | Maximum contrast S-curve, red channel pushed (slope R 1.25), green/blue pulled down in the shadows, saturation 1.15. Slope `[1.25, 1.0, 1.0]`, offset `[0, -0.02, -0.02]`, power `[0.9, 1.05, 1.05]` |
| **Signature effects** | Getsuga Tensho energy slash (red/black crescent energy), glitch + scan lines, chromatic aberration held through the slash, white flash frame on impact, hard zoom punch |
| **Cut pacing** | Slow stare-down, then one violent slash — hold the silence, cut hard on the impact, freeze on the crescent |
| **Text style** | Huge bold condensed type, white with a red edge: `GETSUGA` then `TENSHO`, slammed in on the beat |
| **Music feel** | Aggressive, dramatic — shouted vocal chop on the attack name, heavy drums, no melody during the slash |

## 3. Goku — Dragon Ball

| | |
|---|---|
| **Files** | `luts/Billet-Goku.cube`, `cdl/Billet-Goku.json`, `fusion/Billet-Goku.setting` |
| **Palette** | Gold `#FFD700`, Super Saiyan yellow `#FFE95A`, cosmic blue `#1E4FFF`, silver / white `#E8E8E8`, orange gi `#FF6A00` |
| **Grade** | Warm gold highlights, cool blue shadows, bright and saturated (1.35). Slope `[1.18, 1.10, 1.05]`, offset `[0, 0, 0.03]`, power `[0.95, 1.0, 1.0]` |
| **Signature effects** | Crackling aura glow (gold, then blue, then silver as the form rises), motion blur on the snap, flash frame on the transformation, power-up hold + snap back to fast cuts |
| **Cut pacing** | Phonk beat sync — long power-up hold (8–12 frames) through the build, then snap cuts on every drop hit |
| **Text style** | Big glowing overlays: `ULTRA INSTINCT`, `KAMEHAMEHA`, gold with a white-hot edge |
| **Music feel** | Phonk / drift phonk, driving bass; the transformation lands on the drop, aura crackle on the off-beats |

## 4. Reggie Star — Jujutsu Kaisen (CORRECTED 2026-12-09)

| | |
|---|---|
| **Files** | `luts/Billet-Reggie-Star.cube`, `cdl/Billet-Reggie-Star.json`, `fusion/Billet-Reggie-Star.setting` |
| **Palette** | Paper-cream `#F5F0E6`, sepia `#C9A86A`, ink-black `#111111` |
| **Grade** | Paper Trick: slope `[1.08, 1.06, 1.00]`, offset `[0.02, 0.01, 0.00]`, power `[1.00, 1.00, 1.02]`, saturation 1.15 |
| **Signature effects** | Receipt typewriter text pop, object fly-in (Zoom punch 1.15), heal flash, calm 1-2s then a 0.3s burst |
| **Cut pacing** | Calm hold, then sudden ambush — trickster timing |
| **Text style** | Receipt-style mono font for the contract gags, big `+POINTS` pops |

> **CORRECTION 2026-12-09:** Reggie is the JJK character, NOT the TikTok editor. The TikTok-editor format preset (`presets/formats/Billet-Reggie-Star-Format.json`, team-pick grid / VS cards) was dropped and deleted. Do not use any TikTok creator's name/handle/footage in Billet marketing.

## 5. Megumi Fushiguro — Jujutsu Kaisen

| | |
|---|---|
| **Files** | `luts/Billet-Megumi-Fushiguro.cube`, `cdl/Billet-Megumi-Fushiguro.json`, `fusion/Billet-Megumi-Fushiguro.setting` |
| **Palette** | Near-black `#0D0D1A`, deep navy `#1A1A2E`, uniform blue `#2B3A67`, jade eye accent `#4A9E8F`, pale skin `#F0D5B0` |
| **Grade** | Purple per research (2026-12-09): purple shadows / black crush, violet highlight glow, saturation 1.30. Slope `[1.02, 0.98, 1.16]`, offset `[0.00, 0.00, 0.02]`, power `[1.00, 1.00, 1.04]` |
| **Signature effects** | Ten Shadows: blue mist / shadow pooling at the feet, hand-sign beat, shikigami silhouette flash (wolf / bird), slow push-in, then flash + shake when the shadows explode |
| **Cut pacing** | Slow build — long quiet holds, stoic stillness — then everything at once on the drop. The restraint is the point |
| **Text style** | Minimal. Small, quiet, spaced-out caps if any (`TEN SHADOWS`), no shouting |
| **Music feel** | Somber orchestral / dark ambient, low strings; the drop is a single hit, not a rave |

## File list

```
presets/luts/Billet-David-Martinez.cube
presets/luts/Billet-Ichigo-Kurosaki.cube
presets/luts/Billet-Goku.cube
presets/luts/Billet-Reggie-Star.cube
presets/luts/Billet-Megumi-Fushiguro.cube
presets/cdl/Billet-David-Martinez.json
presets/cdl/Billet-Ichigo-Kurosaki.json
presets/cdl/Billet-Goku.json
presets/cdl/Billet-Reggie-Star.json
presets/cdl/Billet-Megumi-Fushiguro.json
presets/fusion/Billet-David-Martinez.setting
presets/fusion/Billet-Ichigo-Kurosaki.setting
presets/fusion/Billet-Goku.setting
presets/fusion/Billet-Reggie-Star.setting
presets/fusion/Billet-Megumi-Fushiguro.setting
```

Generator: `scripts/generate-character-luts.py` — every `.cube` is computed from
the identity grid with per-character curves/tints/saturation; no `.cube` was
copied and renamed. No Power Grades (`.drx`) are included or claimed.

---

## CORRECTION — 2026-12-09: Reggie is the JJK character after all

Fast confirmed: Reggie Star = the Jujutsu Kaisen character (Contractual Re-Creation / Paper Trick). The TikTok-editor format preset was dropped and `presets/formats/Billet-Reggie-Star-Format.json` deleted. Megumi is purple/violet per research (Sat 1.30), not dark blue-black.
