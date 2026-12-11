# Fusion + Studio — the full-control tool set for Billet MCP Gateway

Plain words, for Fast and for Muse. The tool definitions live in
[`fusion_resolve_tools.json`](sandbox://workspace/goals/billet-audio-works-plugin-company/files/mcp/fusion_resolve_tools.json)
(22 tools: 12 `fusion_*`, 10 `studio_*`). The deep dive with the full
live-test tables is in [`docs/FUSION.md`](sandbox://workspace/goals/billet-audio-works-plugin-company/files/mcp/docs/FUSION.md).
Status: Studio **21.2.1.7** + davinci-resolve-mcp
**5.14.34**, verified live 2026-12-09 on the last clip of
"Bay 8 Anime Clips". Timeline 1 was never touched, no render was
started, the project was not saved.

## The one thing to understand first: two kinds of keyframes

There are two different keyframes in Studio, and they are not the same:

1. **Inspector keyframes (Edit page).** The little diamonds next to
   Zoom / Position in the Inspector. The ones you would use by hand to
   zoom a clip in over time. **Studio's scripting API does not expose
   them — on any version tested.** On Studio 21.2.1.7,
   `timeline_item get_keyframes / add_keyframe / delete_keyframe`
   all return `KEYFRAME_API_UNAVAILABLE`, and `GetKeyframeCount` is
   not even in the scripting API. That is a Studio limit, not a
   Billet limit. Muse cannot do animated zoom that way. Ever. Do not
   let anyone claim otherwise — `studio_keyframe_check` is the tool
   that proves it and says so out loud.
2. **Fusion keyframes.** Fusion is a separate effects graph that lives
   *inside* a clip: MediaIn (your footage) -> nodes -> MediaOut (the
   picture back to the timeline). Put a **Transform** node in the
   middle and keyframe its **Size** (zoom), **Center** (pan) and
   **Angle** (rotation) — and **that IS open to Muse** through the
   MCP server's `fusion_comp` tools.

In short: **Edit-page keyframes = closed. Fusion keyframes = open.
Animated zoom goes through Fusion.**

## How Muse reaches Studio at all

One gateway call, two hops. Muse calls a `fusion_*` / `studio_*`
wrapper tool on the Billet MCP Gateway (port 8001). The gateway
forwards it through the existing `resolve_passthrough` to the
davinci-resolve-mcp server on port 8000, which calls Studio's
scripting API. The wrappers exist because the raw passthrough is easy
to get wrong: the Fusion calls need the clip nested in a special way,
speed/fades/CDL each have their own shape, and a transition changes
the clip numbers. The wrapper gets the shape right so Muse does not
have to remember it every time. `resolve_passthrough` itself is
unchanged and is not duplicated here.

## The tool set (what each wrapper does)

### Fusion — `fusion_*` (12 tools)

| Tool | What it does | Passthrough it maps to | Status |
|---|---|---|---|
| `fusion_add_comp` | Add a Fusion comp to a clip | `timeline_item_fusion` / `add_comp` (flat clip identity) | Verified live |
| `fusion_list_comps` | Count + names of a clip's comps | `timeline_item_fusion` / `get_comp_count` + `get_comp_names` | Verified live |
| `fusion_add_transform` | Add a Transform node, wire MediaIn -> Transform -> MediaOut | `fusion_comp` / `add_tool` (Transform) + `connect` x2 (nested scope) | Verified live |
| `fusion_set_node` | Set a static value on a node input (e.g. Size 1.25) | `fusion_comp` / `set_input` (or `safe_set_inputs` for bulk) | Listed, not live-tested |
| `fusion_add_keyframe` | Keyframe a node input at a comp-relative frame | `fusion_comp` / `add_keyframe` (nested scope) | Verified live |
| `fusion_get_keyframes` | Read the keyframes back — the proof | `fusion_comp` / `get_keyframes` (nested scope) | Verified live |
| `fusion_delete_keyframe` | Delete one keyframe at a frame | `fusion_comp` / `delete_keyframe` (nested scope) | Listed, not live-tested |
| `fusion_probe_comp` | Look inside a comp: name, tools, frame range | `fusion_comp` / `probe_fusion_comp` + `get_comp_info` + `get_tool_list` + `get_frame_range` | Verified live |
| `fusion_render_frame` | Render one frame of the comp to see it | `fusion_comp` / `render` | Listed, not proven to render |
| `fusion_animated_zoom` | One-call zoom preset (punch / push-in / zoom-out / pan) | Full sequence: add_comp (if needed) -> add_tool -> connect x2 -> add_keyframe(s) -> get_keyframes | Punch verified live |
| `fusion_apply_setting` | Import a `.setting` preset file into a comp | `timeline_item_fusion` / `import_comp` | Listed, not live-tested |
| `fusion_export_setting` | Export a comp to a `.setting` file | `timeline_item_fusion` / `export_comp` | Listed, not live-tested |

### Studio — `studio_*` (10 tools)

| Tool | What it does | Passthrough it maps to | Status |
|---|---|---|---|
| `studio_speed` | Set/get clip speed | `timeline_item` / `set_speed` + `get_speed` | Verified live |
| `studio_transition` | Add/list transitions | `timeline_item` / `add_transition`; list via `timeline` / `get_items` | Verified live |
| `studio_fades` | Set/get fade in/out (frames) | `timeline_item` / `set_fades` + `get_fades` | Verified live |
| `studio_cdl` | Set a CDL grade + probe it back (there is NO `get_cdl`) | `timeline_item_color` / `safe_set_cdl` (+ `set_cdl` fallback); readback `probe_grade_item` | Verified live |
| `studio_transform` | Set/get static transform (Zoom/Pan/Tilt/Rotation/...) | `timeline_item` / `set_transform` + `get_transform` | Verified live |
| `studio_keyframe_check` | Honest check: Inspector keyframes unavailable, routes to Fusion | `resolve_control` / `check_version_support` + `timeline_item` / `get_keyframes` + `probe_keyframe_override` | Verified live |
| `studio_render_job` | Queue + start a render | `render` / action **not yet confirmed** | UNVERIFIED — do not call |
| `studio_verify_output` | Verify a rendered file (exists, size, duration) | Filesystem check + `render`/`timeline_frame` readback | UNVERIFIED — do not rely on yet |
| `studio_snapshot` | Snapshot the timeline before destructive edits | `timeline_versioning` / action **not yet confirmed** | UNVERIFIED — do not call |
| `studio_lint` | Read-only health check (versions, colour pipeline, comps, keyframes) | Sequence of verified read-only calls only | Verified live |

"Verified live" means it ran on 21.2.1.7 + MCP 5.14.34 on 2026-12-09
and the result was read back. "Listed, not live-tested" means the
action name appears in the server's own tool list (see
`docs/FUSION.md`) but nobody has run it yet — confirm it with
`resolve_control` / `describe_api` before the first use. "Unverified"
means no action name was ever probed at all — the tool is a placeholder
with `action: null` in the JSON on purpose, so nobody can call it by
accident and think it worked.

## Clip identity — how Muse points at a clip

Every tool takes the same clip identity:

- `track_type`: `"video"` (or `"audio"`), `track_index`: **1-based**
  (V1 = 1), `item_index`: **0-based** (first clip on the track = 0).
- Prefer `timeline_item_id` (the stable id from `timeline get_items`)
  whenever you have it — it does not move when indices shift.

And there are two shapes, which is the single easiest thing to get wrong:

- **`timeline_item` / `timeline_item_fusion` calls: FLAT.**
  `params: { "track_type": "video", "track_index": 1, "item_index": 15 }`
- **`fusion_comp` calls: NESTED.**
  `params: { "timeline_item": { "track_type": "video", "track_index": 1,
  "item_index": 15 }, ... }`

Passing flat fields to `fusion_comp` fails with
"No active Fusion composition" — that exact failure happened on the
first Fusion attempt on 2026-12-09, and the nested shape passed on the
retry. The `fusion_*` wrappers do the nesting for Muse, so this only
matters if someone calls the raw passthrough by hand.

## The three shape traps (speed, fades, CDL)

Each of these looks like it should take the same shape. It does not.
Each one was learned the hard way on 2026-12-09, with a failed call
first and a working call second:

- **Speed — top-level number.** `set_speed` takes
  `{ ..., "speed": 1.5 }` (1.5 = 150%). The wrapped form
  `{ "options": { "speed": 1.5 } }` fails: "Unknown options: speed".
  `get_speed` returns `{ "speed": { "Percentage": 150.0,
  "PitchCorrection": true } }`. One flat speed for the whole clip —
  a multi-point speed ramp has no verified shape yet.
- **Fades — inside `options`, capitalised.**
  `set_fades` takes `{ ..., "options": { "FadeIn": 12, "FadeOut": 12 } }`
  (frames). The flat form `{ "fade_in": 12, "fade_out": 12 }` fails:
  "options must be a non-empty dictionary". `get_fades` returns
  `{ "fades": { "FadeIn": 12.0, "FadeOut": 12.0 } }`. Always read the
  fades first and restore them after a test.
- **CDL — one `cdl` object.** `safe_set_cdl` takes
  `{ ..., "cdl": { "NodeIndex": 1, "Slope": [1.08, 1.02, 0.96],
  "Offset": [0.01, 0.0, -0.01], "Power": [1.0, 1.0, 1.02],
  "Saturation": 1.35 } }`. Flat top-level slope/offset/power params
  fail: "cdl must be an object" (code `INVALID_CDL`). There is **no
  `get_cdl`** — read the grade back with `probe_grade_item` (node
  count, versions, methods) and `get_node_graph`. If the probe says
  "item has no node graph", `safe_set_cdl` refuses: the clip needs a
  colour node first (open it on the Colour page). `NodeIndex: 1` is
  the first node — check the probe before using any other index.

## The transition-index trap

**Adding a transition inserts a timeline item and shifts the indices.**
On 21.1+, a transition becomes a timeline item of its own
(`kind: "transition"` in `timeline get_items`). Measured live on
2026-12-09: after adding a 12-frame Cross Dissolve to the last clip of
"Bay 8 Anime Clips", `get_items` showed the transition sitting between
the clips — the last clip's `item_index` moved from 14 to 15, and the
transition itself took the freed slot. So:

1. **Never reuse an `item_index` from before a transition was added.**
   Re-list with `timeline get_items` after every `studio_transition`
   add, and use the fresh index (or the stable `timeline_item_id`).
2. There is **no verified remove-transition action** through MCP. An
   added transition cannot be undone by Muse — remove it by hand in
   Studio, or restore from a snapshot (once `studio_snapshot` is
   verified). Test transitions on a test timeline, never Timeline 1.

## Animated-zoom recipes (Fusion Transform, Size + Center)

Times are **comp-relative frames** (the clip starts at frame 0). The
test comp's frame range was -6 to 95. Every recipe is the same five
steps: `fusion_add_comp` (if the clip has none) -> `fusion_add_transform`
(node "BilletZoom") -> connect MediaIn -> BilletZoom -> connect
BilletZoom -> MediaOut -> `fusion_add_keyframe` (Size, and Center for
pan) -> `fusion_get_keyframes` to prove it. Or one call:
`fusion_animated_zoom` with the preset name.

### Punch — the beat hit (VERIFIED live 2026-12-09)

The one that was actually run and read back, on the last clip of
"Bay 8 Anime Clips" (fx30.20250927_0583.MP4):

| Frame | Size | Center |
|---|---|---|
| 0 | 1.00 | [0.5, 0.5] |
| 4 | 1.18 | [0.5, 0.5] |
| 8 | 1.00 | [0.5, 0.5] |

Zoom in hard over 4 frames, snap back over the next 4 — a punch on
the beat. Read back as `[{0, 1.0}, {4, 1.18}, {8, 1.0}]`, and
`get_input(Size, time=4)` returned 1.18. Preset file:
`bridges/fusion/Animated_Zoom_Punch.setting`.

### Slow push-in (same mechanism, different values)

| Frame | Size | Center |
|---|---|---|
| 0 | 1.00 | [0.5, 0.5] |
| 24 | 1.15 | [0.5, 0.5] |

Smooth ~1-second push (24 frames at 23.976 fps), eased, good for a
hold or a build-up before a drop, or a clean professional social clip.
Preset file: `bridges/fusion/Slow_Push_In.setting`.

### Zoom-out / reveal

| Frame | Size | Center |
|---|---|---|
| 0 | 1.15 | [0.5, 0.5] |
| 24 | 1.00 | [0.5, 0.5] |

Start close, pull back to reveal the scene. Same calls as push-in,
values reversed.

### Pan (hold the zoom, move the frame)

| Frame | Size | Center |
|---|---|---|
| 0 | 1.00 | [0.42, 0.5] |
| 24 | 1.00 | [0.58, 0.5] |

Size stays at 1.0 (or a touch above, 1.05, so the edges never show);
Center slides left-to-right. Same Transform node, keyframe the
`Center` input instead of (or as well as) `Size`. Center is `[x, y]`
in 0-1, with [0.5, 0.5] dead centre.

## Two more Fusion traps

1. **Stray key at the current time.** Connecting an empty BezierSpline
   to an input adds a key at the comp's *current* time holding the
   input's old value — and later keys do not remove it. Measured:
   attach at time 0, then set keys at 10 and 20, and you get keys at
   [0, 10, 20] with the old value at 0, so the zoom drifts before your
   first intended key. Fix: set the comp time to your first keyframe
   time before attaching, or delete the stray key with
   `fusion_delete_keyframe` afterwards and re-read with
   `fusion_get_keyframes`.
2. **Never keyframe a NestControl header.** Some inputs in
   `get_inputs` are not values at all — they are fold-down group
   headers in the Fusion UI (their control type is `NestControl`).
   Keyframing one does nothing. Keyframe the folded controls
   underneath it instead (e.g. TextPlus `Softness1` is a header; its
   members are `SoftnessX1`, `SoftnessY1`, ...). For a Transform node,
   `Size` / `Center` / `Angle` are real values — this trap bites on
   TextPlus and follower controls, not on the zoom recipe.

Also: the comp list name and the probe name can disagree (list said
"Composition 1", probe said "Composition2"). Use the comp index / clip
scope, not the name.

## Static transform (no motion)

`studio_transform` sets Inspector values directly: ZoomX / ZoomY,
Pan, Tilt, RotationAngle, AnchorPointX / AnchorPointY, Pitch, Yaw,
FlipX / FlipY, ZoomGang. Verified: `{ZoomX: 1.25, ZoomY: 1.25}`
returned `{success: true, ZoomX: true, ZoomY: true}` and read back
1.25 / 1.25. **But:** a property that already carries Inspector
keyframes *ignores* `set_transform` at render time. If a clip came
from an AAF import (or anywhere with keyframes on it), run
`studio_keyframe_check` first — `probe_keyframe_override` nudges the
value, checks the rendered frame actually changed, and restores it
(verdict `writes_render` on the test clip). If the write does not
reach the render, remove the keyframes by hand in the Inspector, or
rebuild the clip from the Media Pool, and use Fusion for the motion.

## Colour pipeline — do not "fix" it blindly

`studio_lint` reports it every time: input **Rec.709**, timeline
**S-Log3**, output **HLG**. That is mismatched, and it is a real
problem — but the Bay 8 FX30 footage is 10-bit H.264 with **no
S-Log3 tag**, so a blind log-to-Rec.709 conversion would be wrong
too. Never apply a conversion without checking the footage first.
`studio_cdl` is the safe grade path (one node, read back via probe).

## What still cannot be controlled

- **Inspector keyframes** — read, add, delete: all closed on
  21.2.1.7. `KEYFRAME_API_UNAVAILABLE`. Use Fusion. (If Blackmagic
  ever adds `GetKeyframeCount` to the scripting API,
  `studio_keyframe_check` is the tool that will notice first — it
  probes with `name in dir(obj)`, never `hasattr`, because `hasattr`
  returns True for *every* name on a Studio API object, real or
  invented, measured on 19.1.3.7.)
- **Removing a transition** through MCP — no verified action.
- **Render jobs / snapshots / output verification** — the tools exist
  as placeholders (`studio_render_job`, `studio_verify_output`,
  `studio_snapshot`) with `action: null` until their actions are
  confirmed live on the tower. Do not call them yet.
- **Proof a Fusion comp renders** — keyframes are verified by
  readback (the values are really in the comp), but a rendered frame
  proving the comp changes the picture on 21.2.1.7 is still missing.
  On Studio 21.0.4 an API-made comp rendered bit-identical to the
  no-comp baseline. **Never call a Fusion effect done until a
  rendered frame or a gallery still proves it.**
- **Animated Center / Angle** — same recipe as Size, not live-tested
  yet. Expected to work; the pan preset above is the first test to run.

## Files

- `fusion_resolve_tools.json` — the 22 wrapper tools (this doc's
  table, in MCP tool format, with the exact passthrough mapping and
  the verification status on every tool).
- `bridges/fusion/Animated_Zoom_Punch.setting` — punch preset
  (Size 1.00 -> 1.18 -> 1.00 @ 0/4/8, Center held at [0.5, 0.5]).
- `bridges/fusion/Slow_Push_In.setting` — push-in preset
  (Size 1.00 -> 1.15 over 24 frames, Center held).
- `docs/FUSION.md` — the deep dive: full live-test tables, the
  complete `fusion_comp` action list, node types, the other presets
  in `editor/presets/fusion/`.
- Live evidence: `home-machine-video-access-via-tailscale/hidden_files/`
  `davinci-upgrade-check-v2-*.json` (speed / fades / transitions /
  CDL / keyframes) and `fusion-zoom-test2-20261209-195942.json`
  (the animated zoom punch).
