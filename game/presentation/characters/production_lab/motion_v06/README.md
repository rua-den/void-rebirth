# External Motion V0.6 — import and retarget trial

The owner requested reuse of a professionally authored modular stickman animation pack rather than continuing to invent all gait equations. This experiment consumes Adobe Animate timeline transforms, keeps the existing V0.5 stickman renderer/15 bones/eight sockets, and compares with the original import. It does not replace the game rig or change existing V0.5 clips.

## Source and setup

- Stableimage: https://stableimage.itch.io/2d-modular-stickman-animation-pack-50-animation (free demo; paid packs optional; commercial project use and modification permitted, no standalone redistribution).
- Runtime-only AATTAAI v2.1.0 tag resolves to `f51542e76e5f5442ac66c7ec7a3863eecb1fb24d`. Exact MIT runtime, sprite and wrapper scripts plus MIT notice are vendored; no editor plugin enable, sample art, or third-party animation payload committed. Upstream sample assets have a separate, restrictive game asset license and are downloaded locally only for evaluation.
- Node.js 18+ (standard library only) is required for the offline preparation CLI. No new game runtime dependency other than the isolated importer script. Godot uses the existing pinned engine.
- Author initially could not download itch.io. Independent verification at `0065699` subsequently downloaded the publisher demo and confirmed the default map on Walk and Punch. The demo contains Walk, Punch, Waving and Crouch, **no Run**. Its license also bars use in AI creations; keep licensed material local, use only permitted deterministic integration, and do not use it as AI training or generation input. No purchase or redistribution. See the independent [review](../../../../../docs/visual/reviews/external-motion-v06/REVIEW.md).

### One-command upstream sample

From repository root:
```sh
node tools/art/external_motion/prepare.mjs --sample walk
```
This obtains the exact pinned **upstream AATTAAI example**, not the Stableimage demo. It fetches walk/punch/kick JSON, atlas and separate asset license into ignored local storage and verifies every Git blob hash. Use `--sample punch` or `--sample kick` for one-shot action motion. The upstream walk clip is named `stick_man walk fast`; do not describe it as Run.

### Real Stableimage demo / purchased pack

Download the free demo directly from the author page, extract it outside the repo, and keep its license locally. No payment is necessary for the free demo. Run:
```sh
node tools/art/external_motion/prepare.mjs --list "/path/to/animation.json"
node tools/art/external_motion/prepare.mjs --prepare "/path/to/animation.json" --clip "run fast" --loop --atlas-dir "/path/to/atlas-folder"
```
Use the exact name listed, not an assumed name. For one-shot clips pass `--once` instead of `--loop`. If the source has multiple JSONs, select the exact clip file. The default role map is validated against the upstream 13-layer topology; use `--map /path/to/mapping.json` only if inspection proves a different order. Unknown or incompatible layouts, missing frames, mismatched linked axes, nonfinite transforms, and duplicate layer bindings are rejected, never substituted with guessed motion. CLI prints layer indices and names for diagnosis. Actual mapping of a different pack is a development task, not a tester obligation.

`local/` is ignored by both Git and Godot import. Preparation writes `motion.json` and optional exact atlas plus selected native animation locally. **Never force-add or share the licensed source, prepared animation files, sample artwork, or an asset bundle.** Native preview reads raw local PNG in the editor only; no PCK/export contract claimed. The data converter performs an experimental fixed-length directional retarget: reconstruct joint angles from source link origins and local part axes, normalize source hip movement, use a single floor calibration across the clip, interpolate adjacent directions, then reconstruct the V0.5 endpoints. It does not guarantee source perspective, foot lock after proportion changes, or velocity continuity between clips. The original imported clip remains the comparison. Source floor estimate in the middle column and visual calibration are experimental.

## Godot verification

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . -s res://game/presentation/characters/production_lab/motion_v06/smoke_test.gd -- --require-source
godot --path . res://game/presentation/characters/production_lab/motion_v06/external_lab.tscn
```

Or open `external_lab.tscn` and press F6. Left: V0.5 procedural Run at its own cadence (reference, not gait-phase normalized). V0.6.1 advances the 0.72 s reference and the source clock independently by the same elapsed interval. Source wrapping cannot reset the reference. Absolute timeline scrubbing intentionally realigns the clocks to the selected source-local time; relative steps preserve reference phase. Both pause together and replay a completed one-shot from the start. Middle: native source imported with pinned AATTAAI if optional local atlas present. Right: same source directions retargeted to the unchanged V0.5 body and actual skeletal sockets. Close-up and gameplay-size rows, mirror, pause, speeds, frame step, scrub, joint overlay, optional sword socket demonstration. No weapon attack is claimed from an unarmed source clip. No new action transitions or gameplay integration.

With no prepared source, the lab remains usable as a clearly labelled V0.5 reference; smoke without `--require-source` executes the synthetic unit fixture and reports real-source NOT_RUN. Use `--require-source` for the actual external test. Test imported Walk first, then real Run once the demo is available, then a single action clip. Owner approves motion before expanding. See [candidate](../../../../../docs/visual/reviews/external-motion-v06/CANDIDATE.md).
