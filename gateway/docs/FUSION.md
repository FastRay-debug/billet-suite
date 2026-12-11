# Fusion in Billet MCP Gateway — plain words

## What "the Fusion path" means

There are two different kinds of keyframes in Studio, and they
are not the same thing:

1. **Inspector keyframes (Edit page).** These are the little diamonds
   next to Zoom / Position in the Inspector on the Edit page. They are
   the ones you would use by hand to make a clip zoom in over time.
   **Studio's scripting API does not expose them.** On Studio 21.2.1.7,
   `timeline_item get_keyframes / add_keyframe` returns
   `KEYFRAME_API_UNAVAILABLE`, and `GetKeyframeCount` is not even in the
   scripting API. So Muse cannot do animated zoom that way — on any
   version we have tested. That is a Studio limit, not a Billet limit.

2. **Fusion keyframes.** Fusion is a separate effects workspace that
   lives *inside* a clip. A clip can have a Fusion Composition — a little
   node graph that starts with MediaIn (your footage) and ends with
   MediaOut (the picture that goes back to the timeline). If you put a
   **Transform** node in the middle and wire it
   MediaIn -> Transform -> MediaOut, the Transform node's **Size**
   (zoom), **Center** (pan) and **Angle** (rotation) can be keyframed —
   and **that IS exposed to Muse** through the MCP server's `fusion_comp`
   tools. So animated zoom works there.

In short: **Edit-page keyframes = closed. Fusion keyframes = open.
Animated zoom goes through Fusion.**

## What Muse can do in Fusion (all verified live 2026-12-09)

Verified live on Studio 21.2.1.7 + MCP 5.14.34, on the
last clip of "Bay 8 Anime Clips" (fx30.20250927_0583.MP4). Timeline 1
was never touched, no render was started, the project was not saved.

| What | Tool / action | Live result |
|---|---|---|
| Add a Fusion comp to a clip | `timeline_item_fusion add_comp` | Success — comp "Composition 1" |
| List comps | `timeline_item_fusion get_comp_count` / `get_comp_names` | 1 comp |
| Look inside a comp | `fusion_comp probe_fusion_comp` | "Composition2", 2 tools, frame range -6 to 95 |
| List nodes | `fusion_comp get_tool_list` | MediaIn1, MediaOut1 |
| Add a node | `fusion_comp add_tool` (Transform, name "BilletZoom") | Success |
| Wire nodes together | `fusion_comp connect` | MediaIn1 -> BilletZoom -> MediaOut1, both success |
| Read a node's inputs | `fusion_comp get_inputs` | Size, Center, Angle, etc. |
| Keyframe a zoom | `fusion_comp add_keyframe` (Size, time, value) | Success at 0, 4, 8 |
| Read the keyframes back | `fusion_comp get_keyframes` | [{0, 1.0}, {4, 1.18}, {8, 1.0}] — verified |
| Read the value at a frame | `fusion_comp get_input` (Size, time=4) | 1.18 — verified |
| Delete a keyframe | `fusion_comp delete_keyframe` | Available (not used in the test) |
| Set an input value | `fusion_comp set_input` / `safe_set_inputs` | Available |
| Text | `fusion_comp set_text_plus` / `get_text_plus` | Available |
| Masks | `fusion_comp add_fusion_mask` (Rectangle / Ellipse) | Available |
| Import / export a comp | `timeline_item_fusion import_comp` / `export_comp` | Available |
| Save a group as a preset | `fusion_comp group_settings_export` / `group_settings_load` | Available |

Other Fusion tools available: `delete_tool`, `find_tool`, `disconnect`,
`get_outputs`, `set_attrs`, `get_attrs`, `add_modifier`, `get_position`,
`set_position`, `copy_tool`, `auto_arrange`, `set_frame_range`,
`get_frame_range`, `render`, `start_undo`, `end_undo`, `bulk_set_inputs`,
`bulk_set_expressions`, `fusion_graph_capabilities`,
`probe_fusion_tool`, `safe_add_tool`, `safe_connect_tools`,
`fusion_boundary_report`, `probe_group_published_inputs`,
`group_settings_splice_inputs`.

Common node types: Merge, Background, TextPlus, Transform, Blur,
ColorCorrector, RectangleMask, EllipseMask, Tracker, MediaIn, MediaOut,
Loader, Saver, Glow, FilmGrain, CornerPositioner, DeltaKeyer, UltraKeyer.

## The animated zoom recipe (zoom punch)

This is the exact recipe that was verified live:

1. `timeline_item_fusion add_comp` on the clip (skip if it already has one).
2. `fusion_comp add_tool` — tool_type "Transform", name "BilletZoom".
3. `fusion_comp connect` — MediaIn1 Output -> BilletZoom Input.
4. `fusion_comp connect` — BilletZoom Output -> MediaOut1 Input.
5. `fusion_comp add_keyframe` — tool "BilletZoom", input "Size",
   time 0, value 1.0 (normal size at the start).
6. `fusion_comp add_keyframe` — same, time 4, value 1.18 (zoomed in
   4 frames later — the punch, on the beat).
7. `fusion_comp add_keyframe` — same, time 8, value 1.0 (back to
   normal — the snap back).
8. `fusion_comp get_keyframes` — read it back and check the three
   keyframes are there. Times are **comp-relative frames** (the clip
   starts at 0). The test comp's frame range was -6 to 95.

Other ready-made zooms (same recipe, different keyframes):

- **Push-in:** Size 1.00 at frame 0 -> 1.15 at frame 24 (slow, smooth).
- **Pull-out:** Size 1.15 at frame 0 -> 1.00 at frame 24 (reveal).
- **Shake / flash / glitch:** same Transform node, plus a Shake or
  Glow node — see the other `.setting` files in the effects folder.

## Two traps we hit (so you don't)

1. **Scope must be nested.** For `fusion_comp` calls, pass the clip as
   `params: { "timeline_item": { "track_type": "video",
   "track_index": 1, "item_index": 15 } }`. Passing the track fields
   flat (without the `timeline_item` wrapper) fails with
   "No active Fusion composition" — even though the flat shape works
   for `timeline_item_fusion`. (First attempt, 2026-12-09, failed on
   exactly this; the nested shape passed on the retry.)
2. **Adding a transition shifts item indexes.** On 21.1+, a transition
   becomes a timeline item, so a clip's `item_index` moves. Always
   re-list the items after adding a transition, and prefer the clip's
   stable `timeline_item_id` where possible.
3. **Comp naming:** the comp list says "Composition 1" but the probe
   calls it "Composition2". Use the comp index / the clip scope, not
   the name, to be safe.

## What is still NOT proven

- **That a Fusion comp actually renders.** Keyframes are verified by
  readback (the values are really in the comp), but the MCP server's
  own docs warn that a comp made through the API rendered
  bit-identical to the no-comp baseline on Studio 21.0.4. That was an
  old build and has not been re-tested on 21.2.1.7. **Never call a
  Fusion effect done until a rendered frame or a gallery still proves
  it.** That is the next check to run.
- **Inspector keyframes.** Still closed on 21.2.1.7. Use Fusion.
- **Animated Center / Angle.** Same recipe as Size, on the Center and
  Angle inputs — not live-tested yet, same tool, expected to work.

## Reusable presets

In `editor/presets/fusion/`:

- `Billet-Zoom-Punch-Animated.setting` — 1.00 -> 1.18 -> 1.00 @ 0/4/8
  (the live-verified one).
- `Billet-Zoom-Push-In.setting` — 1.00 -> 1.15 over 24 frames.
- `Billet-Zoom-Pull-Out.setting` — 1.15 -> 1.00 over 24 frames.
- `Billet-Zoom-Punch.setting` — the old **static** punch (Zoom 1.25,
  no motion). Kept for a one-frame hit; use the Animated one for motion.

Live test report:
`home-machine-video-access-via-tailscale/hidden_files/fusion-zoom-test2-20261209-195942.json`

## Render proof — 2026-12-09, Studio 21.2.1.7 (live test, token used transiently)

**PROVEN: Fusion comps DO change the rendered frame on Studio 21.2.1.7.**
Method: `timeline_frame` capture (the MCP docs' own WYSIWYG proof route — `ExportCurrentFrameAsStill`, frame-accurate), same timeline frame 87688 (clip start 87684 + 4), only the Fusion Transform Size value changed:
- Size 1.18 @ frame 4: capture sha256 `13288c4c…`, 38,528 bytes
- Keyframe deleted (Size interpolates to 1.0 @ frame 4, verified by `get_input` = 1.0): capture sha256 `4633a139…`, 42,531 bytes
- Keyframe restored (1.18, verified by readback): capture sha256 `13288c4c…` — **bit-identical to the original 1.18 capture (mean abs diff 0.0)**
- Pixel diff, Size 1.18 vs Size 1.0 at the SAME frame: mean abs diff **14.858**, **60.32%** of pixels differ by >10, max diff 157. Visually: the 1.18 frame is a tighter crop (left window / desk cropped out, hat larger); the 1.0 frame is wider.
- The deterministic restore (identical hash) rules out motion / timing / randomness as the cause — the ONLY thing that changed was the Fusion Size value.

Caveats, honest:
- Proof is via frame export (`timeline_frame` / ExportCurrentFrameAsStill), not a full Deliver-page render job. A full Deliver render of a Fusion comp has NOT been run yet.
- The first A/B attempt (delete_comp) FAILED: `timeline_item_fusion delete_comp` returned `success: false` with no error text (971 ms, timeline archived v5). Do not rely on delete_comp for A/B — use the keyframe-delete method above instead.
- The +0 / +4 / +8 cross-frame comparison is NOT diagnostic on its own: even two frames both at Size 1.0, 8 frames apart, differ by mean 17.1 / 92% pixels (handheld camera motion + the 12-frame Cross Dissolve at the clip start). Same-frame A/B is the only valid comparison.
- Test clip: Bay 8 Anime Clips, last clip fx30.20250927_0583.MP4, item_index 15, frames 87684–87780. Timeline 1 untouched, no full render, project NOT saved. Test marks left in the live session (not saved): Fusion comp "Composition 1" with BilletZoom Transform 1.00 → 1.18 → 1.00 @ 0/4/8, Cross Dissolve, CDL grade, static Zoom 1.25 / Pan 0.03.
- Frames + reports: `workspace/goals/home-machine-video-access-via-tailscale/hidden_files/fusion-render-proof/` (fusion-render-proof-*.json, with_comp_frame_start_plus*.jpg, size100_at_plus4.jpg, size118_restored_at_plus4.jpg)
