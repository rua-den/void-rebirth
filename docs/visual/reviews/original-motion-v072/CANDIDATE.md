# V0.7.2 Heroic Slash I — developer candidate

Base: `7ec4a9124b68c2e93116f8517dbb21605cc35172` (Milo's handoff). Motion comparison baseline: `89941f0b762814a8b11e6c2d269fa8f26ac6064b`. Owner requested implementation after reviewing the handoff. **Slash I only**, with Run and Cast as unchanged controls. No Cast polish before Slash visual review. No vendor motion, new state, body/weapon artwork or effects, root travel, combat timing, hitboxes, save changes or main merge.

## Blocking decision
Retain 0.52 s, all original V0.7.1 key timestamps, exact ready endpoints, fixed foot anchors and existing monotone Hermite interpolation/IK. Three major silhouettes:
- 0.125 s load: taller torso, pelvis back, front leg more extended, gripping arm raised and free arm behind rather than crowding the sword.
- 0.225 s extension: pelvis shifted forward, trailing leg lengthens, front leg supports, forward torso/weapon line, free arm counterbalances behind. 0.165 s is the intermediate torso lead.
- 0.340 s settle: lower hip, bent supporting leg, follow-through, free arm returns separately. 0.520 s exact original ready.
The load is not intended to be a literal frame copy from any reference. Three revised variants were sampled after an initial over-fast draft; selected variant 1 (see numerical file) retains more pronounced loading contrast than the smoother variant 2. This is an authoring decision awaiting actual visual A/B. No claim of production-ready heroic quality.

## Executed offline evidence
[OFFLINE_SLASH.json](OFFLINE_SLASH.json) records 5,201 samples per clip at 0.1 ms and before/after measurements from equivalent original equations and existing sword polygons:
- At 0.125 s knee interior angles (front/rear) 113.4/104.2 → 144.9/123.0 degrees; projected wrist separation 30.0 → 175.8 logical px. Free wrist changes from 78.0 px forward of shoulder to 61.9 px behind.
- At 0.225 s knee angles 110.5/123.3 → 115.3/143.9 degrees; wrist separation 120.3 → 189.1. Blade angular velocity remains approximately 585 deg/s (previous 692), strike key unchanged in time.
- Minimum sword/head polygon clearance 32.37 → 47.41 logical px. Maximum reach 144.93 / 152 px; modeled floor clearance passes. Both elbows stay on the original forward-bending branch (minimum angle difference 18.02 degrees, previously −10.26).
- Peak blade-tip speed 3,410 → 3,531 logical px/s (near 0.1503 s); peak head speed 1,939 → 1,690 px/s. The first rejected draft had a 4,563 px/s peak tip speed. Fast movement is not proof of a discontinuity; inspect 0.125–0.165 and 0.383–0.400 in video. Return tip speed near 0.390 is still brisk (about 1,444 px/s), an open readability concern.
- [POSE_BLOCKING.svg](POSE_BLOCKING.svg) is the original offline control-pose board, 0.32x with body-only and props-on rows. It is NOT a Godot capture; actual silhouettes and motion must be judged in-engine.
- Ran the existing full-library JS geometry function on revised data (not Node CLI): 50800 samples, zero sampled geometry failures. Exact data comparison to base: only slash_1 differs; 32 other clip definitions and both drills unchanged. [FULL_OFFLINE_GEOMETRY.json](FULL_OFFLINE_GEOMETRY.json).

## A/B and independent verification
Existing `polish_lab.tscn` now compares exact archived V0.7.1 tracks against V0.7.2, same clocks, geometry, scales and controls. Previous ddcc7f1 baseline is preserved for existing polish_smoke. Body only toggle hides the prop without altering wrist/pose. Select Slash I, scrub 0.125 / 0.225 / 0.340 for paired native 0.32x boards, both props-on and body-only. Full one-shot video prop-on at 1x and 0.25x, both directions through terminal ready. Check Run/Cast controls are identical. 
```sh
godot --headless --path . --editor --import --quit
godot --headless --path . -s res://game/presentation/characters/production_lab/motion_v07/smoke_test.gd
godot --headless --path . -s res://game/presentation/characters/production_lab/motion_v07/polish_smoke.gd
godot --headless --path . -s res://game/presentation/characters/production_lab/motion_v07/heroic_smoke.gd
godot --path . res://game/presentation/characters/production_lab/motion_v07/polish_lab.tscn
```
Run canonical gameplay/bootstrap regression. No reviewer implementation fixes; report exact errors or timestamps. Assess whether body-only load/action/settle is decisive at 0.32x; stable grounded contact, prop/head and wrist checks, no elbow reversal, no perceptible hitch. Save native screenshots, videos and review in this review directory. Owner approval remains pending. Only then consider Cast.

## Limits
Godot unavailable in author environment: clean import, three smoke scripts, runtime video, exact native body-only/prop-on boards, canonical regression, target Windows and art approval NOT_RUN. New heroic smoke is not yet executed. Offline geometry is not an art-direction acceptance test.
