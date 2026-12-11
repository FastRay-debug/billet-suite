# Premiere Pro — UXP Migration Note

**Status 2026-12-09: the CEP bridge is BUILT (panel + .jsx + gateway
wiring, tested with mocks here — see bridges/README_ADOBE_FFMPEG.md);
it still needs a live Windows test with Premiere open on the tower.
UXP is the destination. Nothing here is built yet — this is the plan
so the parent / installer work does not build on a dead end.**

## The deadline (Adobe's own dates)

- **CEP retires December 2029** — CEP panels are removed from new versions
  of Premiere Pro (and After Effects) after that date.
- **UXP is the replacement.** Premiere Pro's UXP API is officially available
  from **Premiere 25.6** (2025). After Effects UXP is beta from AE 27.1.
- CEP is already **disabled by default in After Effects from Dec 2028**
  (per Adobe's migration timeline) — Premiere follows the same path.

## What that means for the Billet Premiere bridge

| Piece | Today (CEP) | After migration (UXP) |
|---|---|---|
| Panel hosting | CEP extension (HTML/JS panel, `CSXS` manifest, `PlayerDebugMode` for unsigned) — file transport via `premiere_job.json` / `premiere_result.json` | UXP plugin (`.ccx` / UXP Developer Tool load), manifest v5+, same localhost socket |
| Script engine | ExtendScript (`.jsx`, ES3) + QE DOM via `app.enableQE()` | UXP JavaScript (modern JS) + Premiere UXP APIs |
| Job transport | Panel writes `premiere_job.json`, runs `billet_premiere_bridge.jsx` via `$.evalFile()`, reads `premiere_result.json` | Same JSON job/result files — the gateway does not change. Only the panel side changes. |
| Tool names | `premiere_*` in `adobe_ffmpeg_tools.json` | **Unchanged.** The gateway keeps the same tool names; only the bridge implementation swaps. |

**The gateway is insulated on purpose:** it only ever writes a job file and
reads a result file. When the UXP panel ships, the tools, the token, the
port (8001) and Fast's workflow stay exactly the same.

## What is NOT yet in the UXP API (check before migrating)

As of Premiere 25.6, the UXP API covers: project, sequences, tracks, clips,
markers, effects (add), captions, export via Media Encoder. These are the
things to **verify live on the tower** before claiming parity:

1. **QE-only calls** — `insertClip` / `overwriteClip` / `setInPoint` /
   `setOutPoint` / `move` live in the QE DOM today. Confirm the UXP API
   exposes equivalents (timeline editing) in the installed Premiere
   version. If it does not, the UXP panel may need to keep a small
   ExtendScript shim for those calls until Adobe closes the gap.
2. **Effect parameter setting** — today the bridge sets parameters through
   the public `Component.properties` API. Confirm the UXP equivalent.
3. **Caption import** — confirm `createCaptionTrack` / caption import exists
   in UXP; the `.jsx` bridge already has a three-route fallback because
   this API is version-dependent.
4. **Media Encoder queue** — confirm `encodeSequence` (or its UXP
   equivalent) still queues to AME the same way.

## Migration plan (do not start until the CEP bridge is proven on the tower)

1. **Phase 1 — now:** ship the CEP bridge (`billet_premiere_bridge.jsx`).
   It is the only way to get full control today on Premiere 2023–2026.
2. **Phase 2 — when Fast upgrades to Premiere 25.6+:** build a UXP panel
   that speaks the same job/result JSON. Run it side-by-side with the CEP
   panel on the tower and compare every `premiere_*` tool result.
3. **Phase 3 — before Dec 2029:** switch the gateway to the UXP panel,
   keep the CEP panel as a fallback for older Premiere installs only,
   remove CEP when Adobe removes it.
4. **Never:** change a `premiere_*` tool name or its input schema for the
   migration. Fast's saved workflows must not break.

## The gaps that do NOT get fixed by UXP

These are missing from **both** ExtendScript and UXP, so the migration does
not unlock them — do not promise them:

- Change a timeline clip's **speed or direction** (no setter anywhere).
- **Remove an effect** from a clip via script.
- **Generative Media / Generative Extend** via script.
- Run Premiere **headless** (no CLI, Premiere must be open).

## References

- Adobe CEP retirement announcement: CEP removed from new versions Dec 2029.
- Premiere Pro UXP API: available from Premiere 25.6 (2025).
- After Effects UXP: beta from AE 27.1; CEP disabled by default Dec 2028.
- Current bridge: `billet_premiere_bridge.jsx` in this folder.
- Gateway contract: `../../adobe_ffmpeg_tools.json` (`premiere_*` tools).
