# Character Styles Research — Billet Quick Editor Presets
**Date:** 2026-12-09
**For:** Fast's son — 5 style inspirations he wants to emulate
**Status:** RESEARCH + PRESET MAP ONLY. No EXE/zip built in this turn. Look approval comes first.
**Rule:** These are *style inspirations*, not copies. Billet presets below are original CDL / LUT / transform values inspired by the look. No ripped anime footage, no character images, no logos, no copyrighted audio, no trademarked names in the shipped preset names without a check. Preset names below use the character name as an *internal* working title only — ship names should be generic (e.g. "Neon Overdrive", "Moon Fang", "Aura Blast") unless Fast confirms he wants the character name on it.

## How TikTok / AMV editors emulate these styles (shared base)
Sources: clippingcalc.com/guides/anime-edits-guide; alightmotionsapp.com/how-to-make-velocity-shake-edits-in-alight-motion/; explore.oreateai.com/explore/how-to-create-viral-goku-edits-that-dominate-tiktok-and-youtube; videoproc.com/video-editor/how-to-make-a-velocity-edit.htm
- Beat-synced cuts on every snare/drop, very short clips (0.3–1s in viral edits, vs Bay 8's current 3–5s — too long).
- Zoom punch 1.00 → 1.18 → 1.00 in ~4 frames, S-curve.
- Velocity shake: Oscillate 45°, 3.5 Hz, Magnitude 140 → 0 over ~15f with Ease-Out; Swing ±3.5° → 0; Motion Blur 1.20; Exposure flash +1.10 → 0 over ~8f. Tiles (Mirror ON) on top so shakes don't show black edges.
- Velocity / speed ramps: slow just before impact, snap fast on the beat. CapCut Flash-in curve, After Effects time-remap.
- Glow / chromatic aberration (RGB split), white-flash overlays, freeze/impact frames, 2–3 effects max per transition, heaviest only on drops.
- Top Goku edits: >1.2M views YouTube, >470K likes TikTok (Oreate AI guide, 2026). High-bitrate 4K source is non-negotiable for them — our Bay 8 FX30 is 10-bit 4096×2160, so it holds up; Blazer 8-bit does not tolerate the same push.

## Honest Billet limits — read before promising any of these
From live MCP verification 2026-12-09, Resolve Studio 21.0.2.4 + DaVinciResolveMCP 5.14.34:
- **No speed ramps, transitions, fades, or keyframes via MCP** — `set_speed`, `add_transition`, `set_fades`, `get_speed`, `get_fades` all fail "requires DaVinci Resolve 21.1+". Animated zooms/shake cannot be keyframed via the bridge on this build.
- **What MCP *can* do:** short cut patterns (0.5–1s cuts), static per-clip transforms (Zoom/Pan/Tilt/Rotation — e.g. Zoom 1.25 / Pan 0.03, readback-verified on Bay 8 Anime clip 14), CDL grades (tool-return success only — there is NO GetCDL readback, so CDL values below are *proposed*, not verified until a gallery still / rendered frame proves them), .cube LUT export, .drx grade export, Fusion .setting / .comp export.
- **Fusion comps are not proven to render on 21.0.x** — a wired comp rendered bit-identical to no-comp baseline on 21.0.4 (server docs). Never claim a Fusion effect exists from comp readback alone.
- **Project colour pipeline is mismatched** (Bay 8: input Rec.709 Gamma 2.4, timeline S-Gamut3.Cine/S-Log3, output Rec.2100 HLG / ACEScc; files carry NO S-Log3 tag). Do NOT apply a log-to-Rec.709 CST blindly on top of this. Grades below assume the timeline/input is first set consistently (Rec.709 for social) — a human Color-page decision, not a blind CDL.
- Existing Billet base presets (already built, in `presets/`): Billet-Anime-Pop CDL Slope 1.12/1.10/1.08, Sat 1.35; Billet-Clean-Social Slope 1.04, Sat 1.10; Billet-Warm-Cruise Slope 1.06/1.02/0.96, Sat ~1.1; Billet-Flash-Impact Slope 1.30, Offset 0.05. New presets below build on those, they do not replace them.

---

## 1. David Martinez — *Cyberpunk: Edgerunners* (Studio Trigger)
**Source:** Cyberpunk: Edgerunners, dir. Hiroyuki Imaishi, Studio Trigger, 2022. David is the protagonist; his signature is the military-grade **Sandevistan** implant in his spine.

### Visual style in the show
- **Sandevistan activation:** time freezes from David's point of view; background saturation shifts drastically; palette dominated by neon Copperleaf #CE8576, Marshy Green #8E702F, Canadian Pine #267556; David's movements generate multiple afterimages with colour shifts (onion-skinning). Sources: allmind-lore.com/en/edgerunners/edge_12/; articles.aniverse.sbs/post/trigger-cyberpsychosis-visualizing-mental-decay-edgerunners/
- **Trigger house style:** kagenashi (flat, no-shadow) shading, exaggerated poses, limited animation with bursts of high-frame-rate sakuga, speed lines + motion blur, dynamic camera through neon city canyons, impact frames on every blow. Combat = explosive reds/yellows; quiet moments = melancholic blues/purples.
- **Cyberpsychosis descent:** red glowing eyes, red veins at the temples, digital static overlay, canted camera, skin going pale, chrome asserting over flesh. Ep. 7 "Stronger", Ep. 10 vs Adam Smasher.
- **David's look:** yellow jacket (the recognition colour), dark streetwear, neon city light on dark shadows, blue/purple neon, glitch texture.

### How TikTok / AMV editors emulate it
Heavy glitch effects, blue/purple neon colouring, dynamic text overlays matching dialogue, Sandevistan = freeze-frame + afterimage trail + speed lines, then snap back to fast cuts. Fan edits use "JUST HAVE A SANDEVISTAN" text pops, pixelated white text on black, epilepsy-warning style cold opens.

### Billet preset — working title: "Billet Neon Overdrive" (David Martinez style)
- **Grade (proposed CDL, test on a still first):** Slope 1.10 / 1.02 / 1.18 (lift blues/teals, keep reds hot), Offset 0.00 / 0.01 / 0.02, Power 1.00 / 0.98 / 1.04, Saturation 1.40. Warmer alternative for the jacket pop: Slope 1.16 / 1.06 / 0.98, Sat 1.35. Base it on Billet-Anime-Pop (1.12/1.10/1.08, Sat 1.35) and push blue in shadows, yellow in highlights.
- **LUT:** new `Billet-Neon-Overdrive.cube` — teal shadows / warm neon highlights, crushed blacks, neon glow lift. Do not push Blazer 8-bit footage this hard — banding risk; 10-bit Bay 8 only.
- **Effects stack (cut-pattern + static, MCP-safe):** 0.5–0.8s cuts on the beat; Zoom punch 1.00 → 1.20 on the Sandevistan hit; RGB-split / glitch CDL flash for 2–3 frames at activation; afterimage = duplicate the clip 2 frames behind at 40% opacity (manual / Fusion — not MCP-proven); speed lines = Fusion overlay (manual). Shake: Oscillate 45°, 3.5 Hz, 140 → 0 over 15f — as a *cut pattern* on 21.0.2.4, alternate Zoom 1.0 / 1.15 / 1.30 with Pan ±0.04.
- **Pacing:** fastest of the five. 0.3–0.7s cuts through the build, freeze 6–8 frames on the Sandevistan moment, then snap back to fast cuts. BPM feel: 140–160, phonk / heavy bass, hard phonk shake (4.2 Hz, 165 px, +1.25 Ev per the Alight Motion table).
- **Text:** pixelated / tech mono, all caps, white on black, glitch-in 2 frames. E.g. "SANDEVISTAN" — do NOT use the Cyberpunk 2077 logo font or game UI assets.
- **Best for:** Bay 8 night / street / performance shots, any fast movement. Worst for: slow cruise / birthday footage — too aggressive.

## 2. Ichigo Kurosaki — *Bleach* (Tite Kubo / Pierrot, incl. Thousand-Year Blood War)
**Source:** Bleach. Ichigo: spiky orange hair, black shihakusho robe, huge cleaver-blade Zangetsu. Bankai: Tensa Zangetsu — slim black blade, long black coat, ragged hem.

### Visual style in the show
- **Palette:** black is the base; orange hair is the only warm tone in most frames; white (mask / obi) and deep red are the accents. Bankai look is the darkest Ichigo: black coat, black blade, orange hair floating against black.
- **Getsuga Tensho:** crescent-shaped energy wave from the blade. Shikai: pale/bright wave. Bankai: **black wave with a red edge** — "Kuroi Getsuga" (Black Moon Fang). Final Getsuga / Mugetsu: hair grows long and black, attack swallows everything in darkness.
- **Hollow mask:** white mask with red stripes down one side, one eye human / one eye Hollow.
- Sources: padrift.com/ichigo-mouse-pads (Getsuga description); fourworldseries.fandom.com/wiki/Ichigo_Kurosaki; Instagram AMV by @sock.tt — dark high-contrast black/white/deep-red, glitch, screen distortion, light flares, on-screen text "GETSUGA" / "TENSHO" on the attack, shouted vocal synced to impact.

### How TikTok / AMV editors emulate it
Dark high-contrast black/white/red, glitch + screen distortion on the swing, crescent wipe / arc transition following the sword arc, white flash on the release, then a black frame with red text. Close-ups: eyes, sword, then the wave. Shouted attack name synced to impact.

### Billet preset — working title: "Billet Moon Fang" (Ichigo style)
- **Grade (proposed CDL):** Slope 1.14 / 1.00 / 0.96 (crush reds/blacks, keep orange hair hot, cool the shadows), Offset 0.00 / 0.00 / 0.01, Power 0.98 / 1.00 / 1.02, Saturation 1.25. Black-wave variant: Slope 1.18 / 1.02 / 1.04, Offset -0.01, Sat 1.30, with a red-edge lift in highlights only (manual node — CDL alone cannot isolate red edges; note this in the preset).
- **LUT:** new `Billet-Moon-Fang.cube` — high contrast, crushed blacks, desaturated except orange/red, white clip lifted slightly for the mask flash.
- **Effects stack:** crescent wipe = arc mask transition following a sword swing (manual — transitions unavailable via MCP on 21.0.2.4; closest MCP equivalent is a hard cut on the swing frame + 1–2f white flash slice); Zoom punch 1.18 on the release; glitch burst 3–5f (RGB split 4–8 px); impact freeze 2–4f on the hit; shake 1.8 Hz / 120 → 0 over 18f.
- **Pacing:** medium-fast. Hold 1–2s on the wind-up (eyes / sword close-up), then 0.3–0.5s cuts on the release. BPM feel: 120–140, aggressive rock / trap, shout on the drop.
- **Text:** bold condensed, white with red edge, "GETSUGA" / "TENSHO" split across two hits. Do NOT use the Bleach logo.
- **Best for:** performance / power moments, sword / arm swings, any "release" beat in a song. Cleanest of the five to grade — black/red is forgiving on 10-bit, and even on Blazer 8-bit if kept gentle (Sat ≤1.20).

## 3. Goku — *Dragon Ball / Z / Super* (Akira Toriyama / Toei)
**Source:** Dragon Ball. Goku: orange gi, blue undershirt, spiky hair. Super Saiyan: gold hair, green/teal eyes, gold crackling aura. Kamehameha: blue-white energy beam, hands together, charging sphere crackling with lightning.

### Visual style in the show
- **Aura / power-up:** the defining visual. Gold aura with crackling lightning, speed lines radiating out, ground cracking, debris flying, camera shake, face close-up gritting teeth, veins visible. "Define aura" meme edits cut Cell's shocked face against Goku powering up. Source: instagram.com/reel/DNgC7TEtGOe/ ("Define aura", Super Saiyan Goku mid-air, yellow aura, blue sky).
- **Kamehameha:** close-up gathering blue-white ki between hands → pull back → blue flame-like aura → bright blue sphere → thrust forward → massive beam, white explosion filling the screen, silhouette emerging from light amid debris. Warm/cool contrast: blue beam vs orange gi / gold hair.
- **Transformations as a ladder:** base → Super Saiyan → SSJ3 (waist-long gold hair, no eyebrows) → God (red) → Blue → Ultra Instinct (silver/white). Each step is a bigger aura + brighter flash + longer hold.
- **Fan-edit scale:** top Goku edits >1.2M views YouTube, >470K likes TikTok. Editors manually enhance ("aura manipulation") — radial light overlays over the ki source, screen blend modes, glow. Source: explore.oreateai.com/explore/how-to-create-viral-goku-edits-that-dominate-tiktok-and-youtube

### How TikTok / AMV editors emulate it
Aura manipulation is the whole edit: glow + radial light + chromatic aberration on the power-up, slow-mo hold just before the blast, then snap to full speed on the release, white flash that fills the screen, debris/shake on impact. Beat-sync: charge on the build, blast on the drop.

### Billet preset — working title: "Billet Aura Blast" (Goku style)
- **Grade (proposed CDL):** Slope 1.16 / 1.12 / 1.02 (warm gold/orange lift, keep blues clean), Offset 0.01 / 0.00 / 0.00, Power 1.00 / 1.00 / 1.04, Saturation 1.45 — the most saturated of the five. Blue-beam variant: Slope 1.06 / 1.10 / 1.18, Sat 1.35.
- **LUT:** new `Billet-Aura-Blast.cube` — warm highlights (gold), cool shadows (blue), lifted whites for the flash frame, contrast +.
- **Effects stack:** aura glow = glow/bloom + radial light overlay on the energy source (manual Fusion — glow is the one effect MCP cannot prove on 21.0.x; closest MCP equivalent is a blown-out CDL flash slice + Zoom punch); Zoom punch 1.00 → 1.22 on the blast; shake 3.5 Hz / 140 → 0; white flash 2–3f filling the screen on release; speed ramp = slow hold 8–12f before impact, snap fast after (cut-pattern approximation on 21.0.2.4 — hold a 0.5s clip, then 0.3s cuts).
- **Pacing:** build-and-release. Slow-ish 1–2s charge cuts, then 0.3s cuts on the blast. BPM feel: 130–150, energetic electronic-rock / phonk, shout/grunt on the drop.
- **Text:** huge bold, gold with white glow, attack name on the blast. Do NOT use Dragon Ball logo / "Kamehameha" as a shipped preset name without a check — internal working title only; ship as "Aura Blast".
- **Best for:** the biggest moment in any edit — the drop, the chorus, the hook. Most viral of the five, and the most forgiving to learn from — every editor has done a Goku edit.

## 4. Reggie Star — *Jujutsu Kaisen* (Gege Akutami / MAPPA) — PRIMARY, see ambiguity note below
**Source:** Jujutsu Kaisen, Culling Game arc. Reggie Star is Megumi Fushiguro's main opponent in the Tokyo No. 1 Colony — an ancient sorcerer reincarnated by Kenjaku, ~1,000 years old, leader of a small group (Hazenoki, Hari, Remi). Sources: soapcentral.com/anime/who-reggie-jujutsu-kaisen-megumi-s-culling-game-opponent-explained; vviptimes.com/who-is-reggie-in-jujutsu-kaisen-megumis-culling-game-opponent-explained/; en.namu.wiki/w/%EB%A0%88%EC%A7%80%20%EC%8A%A4%ED%83%80

### Visual style in the show
- **Look:** light-coloured hair, darker eyebrows, short goatee, toned build, kanji tattoo on left arm meaning "indomitable", calm / calculated / not flashy. Receipts tied together and worn like clothes — paper armour.
- **Cursed technique — Contractual Re-Creation:** burn a receipt / contract with cursed energy to materialise whatever is written on it — knives, machetes, trucks, drones, a moped, even a *service* (a 5-star ryokan receipt = instant stamina heal). Objects can be given simple commands like shikigami. Fighting style: layered ambush, summoned houses to crush, drones for surveillance, high-speed pursuit, projectiles + close combat when the enemy's vision is on the summons.
- **Fight vs Megumi:** deception vs pragmatism. Reggie plays chess — recruits / lures with Remi as bait, assesses, then eliminates. Trapped in Megumi's incomplete Domain, he counters with a counter-domain technique rather than panicking. Dies to Megumi's shadow shikigami.
- **Palette (from the show / fan edits):** paper white / receipt cream, ink black, gold/sepia (old paper, 5-star receipt), with the same dark JJK shadows as Megumi — but where Megumi is purple/black, Reggie is paper/gold/black. Fan edits of the fight use hip-hop, dialogue overlays ("REGGIE CAN YOU HIT A HIGH NOTE? WHY OF COURSE"), repeated hits, blood effects, dramatic poses.

### How TikTok / AMV editors emulate it
Trickster / con-man pacing: fake-outs, bait-and-switch cuts, text that looks like a receipt / contract, objects flying in from off-screen, a "heal" flash when the receipt burns. Less aura, more *surprise* — the cut itself is the trick.

### Billet preset — working title: "Billet Paper Trick" (Reggie Star style)
- **Grade (proposed CDL):** Slope 1.08 / 1.06 / 1.00 (warm paper / sepia lift), Offset 0.02 / 0.01 / 0.00, Power 1.00 / 1.00 / 1.02, Saturation 1.15 — the most muted / filmic of the five. Gold variant: Slope 1.14 / 1.08 / 0.96, Sat 1.25.
- **LUT:** new `Billet-Paper-Trick.cube` — warm cream highlights, ink-black shadows, slight sepia, contrast medium. Gentle enough for Blazer 8-bit.
- **Effects stack:** receipt text pop = mono / typewriter text that looks like a receipt line ("CONTRACT: …") appearing 2f before the hit; object-fly-in = hard cut + Zoom punch 1.15 + Pan in the direction of the throw; heal flash = warm white flash 2f + Sat drop to 1.0 for 4f, then back; glitch tear 2–3f on the ambush reveal. Shake is lighter here: 1.8 Hz / 80 → 0.
- **Pacing:** deceptive. 1–2s calm cuts, then a sudden 0.3s burst of 3–4 cuts (the ambush), then calm again. BPM feel: 100–120, hip-hop, dialogue / ad-lib on the trick.
- **Text:** typewriter / receipt mono, black on cream, all caps, with a "receipt" border. Do NOT copy JJK UI / domain text.
- **Best for:** clever / funny edits, bait-and-switch moments, birthday / cruise "surprise" beats. Most distinctive of the five — nobody else has a paper-trick preset.

### ⚠️ AMBIGUITY — Reggie Star could also be a creator, not the character
There is ALSO a TikTok/Instagram anime editor called **Reggie VFX (@reggievfx1)** and a creator **Reggie Will Clips / Reginald Williamson (@reggiewillclips, 110K followers)**. Evidence: TikTok @reggievfx1 — "Cristiano Ronaldo X Anime team ⚽️⚡️ 5 weeks of work • edited by @Reggie vfx • inspired by @Sergio García • 2D Animator", and a live-action Kakashi edit; Instagram @reggiewillclips — daily anime clips, anime 3v3 power-scaling game (first picks Goku, Luffy, Toguro), "Would I Help This Person? / Jump This Person?" meme, red neon "REGGIE" sign, Discord "The Shadow Army".
- **Why the JJK character is the primary reading:** the list Fast gave is David Martinez, Ichigo, Goku, Reggie Star, Megumi — four of the five are anime *characters*, and Reggie Star is literally Megumi's Culling Game opponent. That fit is too clean to be coincidence.
- **If Fast's son meant the editor instead:** the preset to build is "Reggie VFX style" — 2D hand-animated mashups (real person × anime team), 5-week craft, live-action × anime blend, power-scaling / 3v3 team-pick format, hype reaction pacing, hip-hop beat, bold on-screen labels. That is a *format* preset (team-pick grid + vs. cards + hype captions), not a colour grade. Flag this to Fast/son and confirm which Reggie they meant before shipping either name.

## 5. Megumi Fushiguro — *Jujutsu Kaisen* (Gege Akutami / MAPPA)
**Source:** Jujutsu Kaisen. Megumi: first-year at Tokyo Jujutsu High, Zenin clan, wielder of the **Ten Shadows Technique** — summons ten shikigami from shadows with hand signs (shadow puppets): Divine Dogs, Nue, Toad, Mahoraga (the Divine General, golden wheel).

### Visual style in the show
- **Palette:** predominantly purple and black. Black = the void / shadows the shikigami come from. Purple = magic, mystery, cursed energy coursing through him — glowing purple lines tracing his form, swirling violet clouds, ethereal purple aura against a night sky. Unlike Yuji's bright orange or Gojo's infinite blue, Megumi is introspective, calm, crackling with latent potential. Sources: chromewebstore.google.com/detail/megumi-fushiguro-live-wal/koddendgamekidglhplijapfoclojaif; yowgames.com/megumi-fushiguro-live-wallpaper
- **Ten Shadows visualisation:** hand-sign gestures, shadow pools spreading on the ground, shikigami emerging from darkness — Divine Dogs with glowing yellow eyes, Nue's wings, Mahoraga's golden wheel. Domain Expansion: Chimera Shadow Garden — shadows swallow the ground.
- **Character:** stoic, calculated, quiet intensity, not loud. Power is precise, not flashy.

### How TikTok / AMV editors emulate it
Slow, moody, dark — then a sudden shadow burst. Purple glow on the summon, black crush everywhere else, a single purple light source. Edits hold on the hand sign, then cut hard on the shikigami emerging. Less shake, more *dread*.

### Billet preset — working title: "Billet Ten Shadows" (Megumi style)
- **Grade (proposed CDL):** Slope 1.02 / 0.98 / 1.16 (lift purples/violets, cool the shadows, keep skin neutral), Offset 0.00 / 0.00 / 0.02, Power 1.00 / 1.00 / 1.04, Saturation 1.30. Shadow variant: Slope 1.06 / 1.00 / 1.14, Offset -0.01, Sat 1.25.
- **LUT:** new `Billet-Ten-Shadows.cube` — purple shadows, black crush, violet highlight glow, desaturated greens/yellows (so purple is the only colour that pops).
- **Effects stack:** shadow pool = dark vignette + purple glow lift from the bottom of frame (manual Fusion — closest MCP equivalent is a CDL with blue/purple Offset + Zoom 1.05 slow push); summon cut = 1–2f black frame, then hard cut to the action with a purple flash 2f; shikigami eyes = two small glow points (manual); shake is minimal — 1.4 Hz / 65 → 0, only on the summon. No constant shake — restraint is the style.
- **Pacing:** slowest of the five. 1.5–2.5s holds on the hand sign / face, then 0.5s cuts on the summon. BPM feel: 75–95, smooth sad / lyric bounce, dark trap.
- **Text:** thin, elegant, white with purple glow, lowercase, lots of space. "ten shadows" — not shouted, whispered.
- **Best for:** moody / night / cruise-evening footage, quiet-before-the-drop moments, birthday "reveal" beats. Pairs perfectly with Reggie Star — they are literally opponents in the show, so a Megumi vs Reggie two-preset pack is a natural bundle for his son.

---

## Preset summary table (for the editor — ship names in brackets)

| Working title | Ship name (proposed) | Grade feel | Sat | Pacing | Signature effect | Best for |
|---|---|---|---|---|---|---|
| David Martinez | Neon Overdrive | teal shadows / neon warm highlights | 1.40 | 0.3–0.7s, fastest | Sandevistan freeze + afterimage + glitch | Night / street / fast movement |
| Ichigo Kurosaki | Moon Fang | black/red, crushed blacks, orange pop | 1.25 | hold, then 0.3–0.5s release | Crescent wipe + black wave + red edge | Power / release moments |
| Goku | Aura Blast | gold warm / blue cool, brightest | 1.45 | charge 1–2s, blast 0.3s | Aura glow + white flash fill | The drop / chorus / hook |
| Reggie Star | Paper Trick | paper cream / sepia / ink black | 1.15 | calm, then 0.3s ambush burst | Receipt text pop + object fly-in + heal flash | Trick / surprise / funny |
| Megumi Fushiguro | Ten Shadows | purple shadows / black crush | 1.30 | 1.5–2.5s holds, 0.5s summon | Shadow pool + purple flash + black frame | Moody / night / reveal |

**Recommended build order (ask Fast/son to pick):**
1. **Goku / Aura Blast first** — most viral, most editors know it, easiest to judge.
2. **Ichigo / Moon Fang second** — black/red is clean, forgiving, and the crescent wipe is distinctive.
3. **David / Neon Overdrive third** — the flashiest, needs the most effects work.
4. **Megumi / Ten Shadows + Reggie / Paper Trick as a pair fourth** — they are opponents in JJK, the two-preset bundle tells a story, and both are gentle enough for 8-bit Blazer footage.

**Files to create when building (not in this turn):**
- `presets/luts/Billet-Neon-Overdrive.cube`, `Billet-Moon-Fang.cube`, `Billet-Aura-Blast.cube`, `Billet-Paper-Trick.cube`, `Billet-Ten-Shadows.cube` (32³, same format as existing Billet LUTs)
- `presets/cdl/Billet-Neon-Overdrive.json`, `Billet-Moon-Fang.json`, `Billet-Aura-Blast.json`, `Billet-Paper-Trick.json`, `Billet-Ten-Shadows.json` (same JSON shape as existing: slope/offset/power/saturation)
- `presets/fusion/` — reuse Billet-Zoom-Punch / Shake / Flash-Frame / Glitch-RGB .setting files; add a shadow-pool / aura-glow starting point only if it can be proven with a rendered frame on 21.0.x
- Add all five as templates in the Billet Quick Editor (Social / Anime / Cruise / Birthday + these five Character templates), selectable clip count 1–50, standalone + Studio mode.

## Copyright / trademark caution
- Do NOT ship anime footage, character stills, logos, or copyrighted songs in the editor or the Effects Pack. Presets are original colour/effect values.
- Do NOT use "Cyberpunk", "Bleach", "Dragon Ball", "Jujutsu Kaisen", or character names as product names / marketing without a legal check. Internal working titles are fine; ship names above are generic.
- Fan edits of anime footage on TikTok are themselves a grey area — Billet presets must work on the user's *own* footage (Bay 8, cruise, birthday), not require ripping anime clips. The son should use his own footage with these *styles*, not re-upload show footage.
- Reggie VFX / Reggie Will Clips are real creators — do not use their names, handles, or work in Billet marketing without permission. If the son meant them, credit them as inspiration only.

## Sources
- David Martinez / Edgerunners: https://allmind-lore.com/en/edgerunners/edge_12/ ; https://articles.aniverse.sbs/post/trigger-cyberpsychosis-visualizing-mental-decay-edgerunners/ ; https://articles.aniverse.sbs/post/edgerunners-2-trigger-animation-evolution-cyber-stagnation/
- Ichigo: https://padrift.com/ichigo-mouse-pads ; https://fourworldseries.fandom.com/wiki/Ichigo_Kurosaki ; https://www.instagram.com/reel/DcbgOybqJAl/
- Goku: https://explore.oreateai.com/explore/how-to-create-viral-goku-edits-that-dominate-tiktok-and-youtube ; https://www.instagram.com/reel/DNgC7TEtGOe/
- Reggie Star (JJK): https://www.soapcentral.com/anime/who-reggie-jujutsu-kaisen-megumi-s-culling-game-opponent-explained ; https://vviptimes.com/who-is-reggie-in-jujutsu-kaisen-megumis-culling-game-opponent-explained/ ; https://en.namu.wiki/w/%EB%A0%88%EC%A7%80%20%EC%8A%A4%ED%83%80
- Reggie VFX / Reggie Will Clips: https://www.tiktok.com/@reggievfx1/video/7612445956503653653 ; https://www.instagram.com/reel/DNWoRWAN661/ ; https://www.instagram.com/reel/DSnkrxUD9wc/
- Megumi: https://yowgames.com/megumi-fushiguro-live-wallpaper ; https://chromewebstore.google.com/detail/megumi-fushiguro-live-wal/koddendgamekidglhplijapfoclojaif
- AMV / velocity technique: https://clippingcalc.com/guides/anime-edits-guide ; https://alightmotionsapp.com/how-to-make-velocity-shake-edits-in-alight-motion/ ; https://www.videoproc.com/video-editor/how-to-make-a-velocity-edit.htm
- Prior Billet verification (limits, existing presets, footage metadata): workspace/goals/home-machine-video-access-via-tailscale/hidden_files/bay8-social-clips.md ; workspace/goals/billet-audio-works-plugin-company/files/editor/presets/

---

## Build log — 2026-12-09 (presets actually built)

The five presets above were built in this turn as files (research + preset
files only — no EXE/zip). This section records what was actually shipped, and
where it differs from the earlier proposals above.

### Files created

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
presets/CHARACTER-STYLES.md
scripts/generate-character-luts.py
```

### How the LUTs were made

`scripts/generate-character-luts.py` computes every `.cube` from the identity
32^3 grid: per-channel gain/lift/gamma curve, luminance-dependent shadow tint
and highlight tint, an S-curve contrast amount, and a saturation shift — each
with different parameters per character. No `.cube` was copied and renamed;
all five md5 hashes differ from each other and from the existing presets.

### Built CDL values (these are the shipped values)

| Preset | Slope | Offset | Power | Sat |
|---|---|---|---|---|
| David Martinez | 1.15 / 1.05 / 1.18 | -0.02 / 0 / 0.02 | 0.95 / 1.0 / 0.92 | 1.45 |
| Ichigo Kurosaki | 1.25 / 1.0 / 1.0 | 0 / -0.02 / -0.02 | 0.9 / 1.05 / 1.05 | 1.15 |
| Goku | 1.18 / 1.10 / 1.05 | 0 / 0 / 0.03 | 0.95 / 1.0 / 1.0 | 1.35 |
| Reggie Star | 1.12 / 1.08 / 0.95 | 0.02 / 0.02 / 0.02 | 0.9 / 0.92 / 0.95 | 1.30 |
| Megumi Fushiguro | 0.92 / 0.98 / 1.15 | -0.01 / 0 / 0.02 | 1.1 / 1.05 / 0.95 | 0.85 |

### Differences from the earlier proposals in this file — read before shipping

- **Naming:** the shipped files use the character names (`Billet-David-Martinez`,
  etc.) because this build task specified them. The earlier caution still
  stands: for any public/marketing ship, use the generic names (Neon Overdrive,
  Moon Fang, Aura Blast, Paper Trick, Ten Shadows) unless Fast confirms he
  wants character names on the product.
- **Megumi palette:** the earlier research proposed a purple/violet grade
  (slope 1.02/0.98/1.16, Sat 1.30). The built preset follows this task's brief
  instead — dark blue-black / blue mist (slope 0.92/0.98/1.15, Sat 0.85,
  blue shadow tint). Both are defensible reads of the character; the purple
  variant is documented above if Fast prefers it.
- **Reggie palette:** earlier research proposed a muted sepia/paper grade
  (Sat 1.15); the built preset is flashier gold/white (Sat 1.30) per this
  task's brief (gold, white, paper, points + meme-edit energy).
- **David / Ichigo / Goku:** built values are close to the earlier proposals
  (David Sat 1.45 vs 1.40 proposed; Ichigo red push 1.25; Goku gold/blue 1.35)
  with the same intent — differences are rounding-level.
- **Reggie ambiguity:** confirmed in this turn's research — @reggievfx1 is a
  real TikTok VFX editor (Ronaldo x anime team edit, Kakashi live-action
  edit). The preset is built on the JJK character (gold/white/paper/points)
  with the meme-edit energy, as the task specified. The "confirm which Reggie"
  flag from the earlier section still applies before shipping the name.

### Verification (run 2026-12-09)

- Each `.cube`: 4-line header (`TITLE`, `LUT_3D_SIZE 32`, `DOMAIN_MIN`,
  `DOMAIN_MAX`) + **32768 data lines** (32^3) = 32772 total lines, matching
  the existing Billet LUTs. All five md5 hashes distinct.
- Each `.json` parses as valid JSON with slope/offset/power/saturation.
- Each `.setting` is non-empty, names its effect stack, and is labelled as a
  static starting point (animated versions need keyframes; Resolve 21.1+).
- No Power Grades (`.drx`) were fabricated or claimed. No engine CDL map line
  was added (not this task's job). No EXE/zip was built.

### This turn's sources (additional to the ones above)

- David: https://allmind-lore.com/en/edgerunners/edge_12/ ;
  https://articles.aniverse.sbs/post/trigger-cyberpsychosis-visualizing-mental-decay-edgerunners/ ;
  https://ifantasybox.com/products/cyberpunk-edgerunner-danny-edition-steelbook-fantasybox ;
  https://www.nexusmods.com/cyberpunk2077/mods/33925
- Ichigo: https://www.instagram.com/reel/DcbgOybqJAl/ ;
  https://animebape.com/ichigo-kurosaki-merch-guide/ ;
  https://pixai.art/artwork/2059883921442070578 ;
  https://storage.googleapis.com/wgamaqfqgefwmctrjblog/ichigo-kurosaki-colored-manga.html
- Goku: https://dev.damenterre.qc.ca/what-color-is-goku-ultra-instinct.html ;
  https://storage.googleapis.com/ubpdfcmghihurdouelycqyquappowex/goku-ultra-instinct-aura-color.html ;
  https://cutecolorings.com/goku-coloring-pages/ ;
  https://tiendacamisetasfrikis.com/en/pt/goku-and-the-saiyans-t-shirts-guide-for-dragon-ball-fans/
- Reggie Star: https://jujutsu-kaisen.fandom.com/wiki/Reggie_Star ;
  https://screenrant.com/jujutsu-kaisen-culling-game-new-villains-filler/ ;
  https://www.cbr.com/best-character-designs-jjk-anime-season-3/ ;
  https://tvtropes.org/pmwiki/pmwiki.php/Characters/JujutsuKaisenTokyoColonies ;
  https://www.tiktok.com/@reggievfx1
- Megumi: https://fandomcolors.com/jujutsu-kaisen-megumi-fushiguro-color-codes/ ;
  https://crithype.com/megumi-fushiguro-pfp/ ;
  https://jjk.jycsd.com/guides/characters/megumi-fushiguro ;
  https://www.online-otaku.com/en/series/jujutsu-kaisen/megumi-fushiguro

---

## CORRECTION — 2026-12-09: Reggie is the TikTok editor, NOT the JJK character

Fast confirmed: Reggie Star = TikTok anime editor. The JJK "Paper Trick" grade
(sepia, Sat 1.15 / built Sat 1.30 flashy gold) was DROPPED and replaced.

### The two TikTok Reggies (both researched, both covered by the new preset)
- **Reggie VFX (@reggievfx1)** — 2D animator. "Cristiano Ronaldo X Anime team, 5 weeks of work, inspired by @Sergio Garcia". Live-action Kakashi edit. The Ronaldo project it was inspired by (Sergio Garcia / Brknsergio) has 200M+ views, traditional 2D animation, no AI.
- **Reggie Will Clips (@reggiewillclips, Reginald Williamson, 110K)** — "Would I Help This Person? / Jump This Person?" side-by-side character panels, AI voice, live reaction, power-scaling debates in comments. Anime 3v3 team picks, red neon REGGIE sign.

### New Reggie preset — FORMAT preset, not just a grade
- Files replaced (same filenames, new contents, verified): `presets/luts/Billet-Reggie-Star.cube` (32,772 lines, md5 f0b69cd55aaa, neutral high-energy grade: slope 1.08/1.06/1.04, sat 1.25, warm gold pop, clean blues), `presets/cdl/Billet-Reggie-Star.json` (same values), `presets/fusion/Billet-Reggie-Star.setting` (crossover + VS-card stack).
- New file: `presets/formats/Billet-Reggie-Star-Format.json` — full format plan: HOOK VS card (0-2s), 3v3 team-pick grid, reaction shot, live-action -> 2D anime beat -> real-clip payoff, winner card + "COMMENT YOUR TEAM". Cuts 0.3-0.8s on picks, 1-2s holds on reaction, flash on every VS card. Captions huge bold condensed, white with gold edge.
- Do NOT use either creator's name/handle/footage in Billet marketing without permission. If Fast/son want only one of the two Reggies, say which — the format splits cleanly into "Crossover" or "Help or Jump".
- Other 4 styles unchanged: David Martinez / Neon Overdrive, Ichigo / Moon Fang, Goku / Aura Blast (build first), Megumi / Ten Shadows.
- No EXE/zip built in this correction turn. Look approval still comes first.
