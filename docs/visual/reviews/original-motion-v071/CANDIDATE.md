# V0.7.1 original motion polish

Base: `ddcc7f1ce53316f6a57348e1799e97a2ca7f33be`. Owner supplied independent feedback to polish only Run, Slash I and Cast. Status: REVIEW; Godot execution and visual acceptance NOT_RUN.

## Changes
- Run retains the exact 0.64 s gait, foot position/pitch/clearance equations, 520 logical px/s virtual belt, phase-zero pose and all original limb lengths. A run-only periodic correction shifts pelvis X ±6 px, redistributes hip height, and counter-leans the torso instead of increasing head bob. It is zero at phase zero so existing run-start/stop endpoints still match. No actor root movement.
- Slash I retains 0.52 s and original ready endpoints. New poses at 0.075 (load), 0.125 (wind), 0.165 (hip/torso lead), 0.225 (strike), 0.290 (follow-through), 0.340 (settle), 0.520 (ready). Continuous monotone Hermite interpolation through the strike; intentional anticipation and final settling can decelerate. Weapon kept forward of the head. No gameplay hit cue or timing changed.
- Cast retains 0.72 s and original ready endpoints. New poses at 0.110 (gather), 0.200 (charge), 0.265 (body lead), 0.320 (release), 0.390 (staff follow-through), 0.490 (settle), 0.720 (ready). Crisp release and slower staff return; no particles or projectile.
- The 30 remaining clip definitions, both drill definitions, rig/renderer, bone lengths, weapon geometry, silhouettes and gameplay files are unchanged. Warrior drill inherits Run polish, not any reauthored combo poses.
- Dedicated `polish_lab.tscn` compares the exact three archived base tracks with current tracks, same renderer, clock, ground, gear and scales (1.05x and 0.32x). Clip selector, speed, mirror, step, scrub, pause, replay, completed-loop counter, one-shot terminal hold. No imported motion or VFX.

## Executed developer math (not Godot)
See [POLISH_METRICS.json](POLISH_METRICS.json): equivalent equations at 0.1 ms. Run foot paths and sole-lock residual unchanged (~1.32e-13 logical px); head vertical range 12.673 → 7.997 logical px. Trailing right knee interior angle at takeoff 0.200 s: 113.95 → 120.91 degrees (more extended). At 0, 0.200, 0.320, 0.520 and 0.640 s, ankle velocity finite-difference discrepancy across ±10 µs is at most 0.048 px/s in both versions. No discontinuity was detected mathematically in original or polished foot paths; no claim that a visually perceived pop is fixed.
- Slash I minimum modeled sword/head clearance −9.36 px at 0.0457 s → +32.37 px at 0.1229 s. At old strike key 0.240 s, old grip speed was about 0.46 px/s (mean of two one-sided samples); new grip speed 104.13 px/s; at new strike 0.225 s ~160.96 px/s and blade ~691.31 degrees/s. Blade remains in motion through the strike; end speed approaches zero. This is geometric evidence, not a subjective impact score.
- Cast minimum modeled staff/head clearance −32.43 px at 0.200 s → +30.98 px at 0.192 s. Staff angular speed at 0.300 s 498.54 → 739.33 degrees/s; continues through 0.340 s rather than stopping there, then settles toward ready at 0.720 s.
- Full original-library geometry oracle rerun in author JS tool: 50,800 samples (all 33 clips + 2 drills, locomotion gear variants), zero failed sampled geometry gates, max hip-ankle reach 142.498 of 152 px, max segment residual 4.263e-14. See [FULL_OFFLINE_GEOMETRY.json](FULL_OFFLINE_GEOMETRY.json). Data-level comparison confirmed exactly three changed clip definitions and exact archived original tracks. No Godot or Node CLI execution claimed.

## Independent review handoff
From candidate checkout, use pinned Godot:
```sh
godot --headless --path . --editor --import --quit
godot --headless --path . -s res://game/presentation/characters/production_lab/motion_v07/smoke_test.gd
godot --headless --path . -s res://game/presentation/characters/production_lab/motion_v07/polish_smoke.gd
godot --path . res://game/presentation/characters/production_lab/motion_v07/polish_lab.tscn
```
Optional offline oracle: `node tools/art/original_motion/verify.mjs`. The new smoke exercises actual bone/weapon transforms, head clearance on actual polygons, foot-path parity, seam finite differences and synchronized A/B UI. Old smoke unchanged. Run canonical regressions. Record actual commands, exits and pinned engine version.

Capture uninterrupted A/B at 1x and 0.25x in same view: Run at least ten complete cycles (Replay, loop counter), each Slash I and Cast from start to recovery and held terminal pose. Include gameplay scale in all captures; mirror and gear checks. No VFX, camera cuts or selective frame omission. Identify exact times and remaining defects: Run 0/.2/.32/.52/.64, Slash .125/.165/.225/.24/.29/.34/.52, Cast .20/.265/.30/.32/.34/.39/.49/.72. Report technical and visual separately. No tester-side code changes; owner decides quality. Push review and evidence only to existing branch, no main merge.

## Limitations
Author environment has no Godot binary. All engine imports, old/new smoke, footage, regression, actual visual smoothness and owner approval remain NOT_RUN. Head/weapon metrics use sampled mathematical polygons, not antialiased pixels or actual rendering. Run pelvis/torso correction can change perceived horizontal head travel; inspect it. Existing arbitrary state transitions and combo timing remain outside scope.
