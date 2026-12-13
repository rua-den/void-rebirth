# Original Motion Library V0.7

**Preview candidate; no production lock.** The owner redirected the external-motion experiment to an entirely original stickman motion library. All control poses and gait parameters are independently authored for Void Rebirth; no external animation JSON, source artwork, retargeted vendor poses, or importer is needed. This uses our existing V0.5 Skeleton2D, 15 bones and eight sockets. V0.6 is retired from the active tree; historical review/commits remain available.

## Coverage

33 individual clips and 2 one-shot choreography drills, selected in the lab:

| Group | Clip IDs |
|---|---|
| Locomotion (12) | idle, walk, run, sprint, run_start, run_stop, crouch, jump, fall, land, dash, dodge |
| Warrior (9) | combat_idle, slash_1, slash_2, slash_3, heavy_slash, thrust, combo_3, guard, block |
| Mage (4) | mage_idle, cast, channel, cast_release |
| Reaction (4) | hit, stagger, knockdown, get_up |
| Lifecycle (4) | death, dead_hold, victory, spawn |
| Drills (2) | warrior_drill (Run → three-hit combo → Run), mage_drill (Ready → Channel → Cast Release → Ready) |

Preview motions do not approve new gameplay features. Jump rise, dash, crouch, dodge, guard, knockdown, etc. are visual-only here. Fall is an airborne pose loop, not simulated gravity. No combat event, damage, hitbox, authoritative actor movement, class logic, project configuration, save, or main scene changes.

## Authoring contract

`library.json` owns explicit control poses, times, loop flags, gear and procedural gait parameters. Controls are h (pelvis height), lean/head (degrees), rx/rl/rf and lx/ll/lf (floor-space foot X, sole lift and pitch), ru/rlow and lu/llow (absolute limb angles from downward), sword (weapon angle from upward; also used by staff), x (pelvis X relative to fixed foot anchors) and rise (whole-body visual elevation). Poses are interpolated with monotone weighted-harmonic Hermite slopes and evaluated through the unchanged fixed-length V0.5 IK solver. Walk, Athletic Run and Sprint use procedural swing/support, symmetric half-cycles, heel/toe roll and an independent preview belt. The new run is 0.64 s rather than speeding up the old 0.72 s pose. Weapon is separate geometry: original sword from V0.5 or new staff at actual grip; equipment override for shared locomotion, class gear for class-specific clips. No claim of two-handed IK, final equipment design or final animation quality.

The two drills bridge control poses, then solve the rig; endpoint continuity is not a claim of continuous velocity, contact lock, hit synchronization or arbitrary interrupt support. No production state machine wiring. One-shots hold terminal pose until replay/selection; loops wrap; freeze on pause.

## Run locally

Use repository-pinned Godot, in an isolated checkout. Nothing to download, no asset ZIP, plugin or Node dependency for the lab.

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . -s res://game/presentation/characters/production_lab/motion_v07/smoke_test.gd
godot --path . res://game/presentation/characters/production_lab/motion_v07/original_lab.tscn
```

Or open `original_lab.tscn` and press F6. Select clip/drill, auto gear or unarmed/sword/staff for locomotion, normal or 0.25–4×, pause, mirror, joint overlay, gait belt, frame step, scrub and replay. Both scales use the same pose. V0.5 remains available as its independent baseline. Use `node tools/art/original_motion/verify.mjs` to reproduce the offline geometry oracle; Node CLI execution on developer machine has not been verified (pure JS oracle executed in author tool).

Read [candidate report](../../../../../docs/visual/reviews/original-motion-v07/CANDIDATE.md) before reviewing. Check actual motion at game scale, not just sample counts. Owner must approve the motion before any production integration.

## V0.7.1 three-clip polish

Only `run`, `slash_1`, and `cast` control tracks changed. Run retains its exact foot paths and 0.64 s period; the optional `weight_shift` profile is [pelvis height offset, horizontal shift amplitude, torso counter-lean amplitude]. Its correction is zero at phase zero. Slash I and Cast retain their original durations and ready endpoints. All other clip definitions and the renderer/rig are unchanged; the Warrior drill naturally consumes the polished Run. `polish_baseline.json` contains the three exact original control tracks from ddcc7f1 for comparison, not a new motion set.

Open `polish_lab.tscn` (F6) to compare both versions side by side, same rig, close-up and 0.32x, shared clock. Select Run, Slash I or Cast, use Replay, 1x/0.25x and pause/scrub/step. The loop counter supports 10 uninterrupted Run cycles; one-shots hold their final pose. Run gear may be selected identically on both sides. Run original smoke and new `polish_smoke.gd`. See [polish report](../../../../../docs/visual/reviews/original-motion-v071/CANDIDATE.md).

## V0.7.2 — Heroic Slash I

Only Slash I was reblocked from V0.7.1. Run and Cast are unchanged controls. In `polish_lab.tscn`, select Slash I and toggle Body only to inspect 0.125 / 0.225 / 0.340 seconds with identical grip transforms. The prior `polish_baseline.json` is retained for the existing smoke; `heroic_baseline.json` is the exact V0.7.1 A/B reference. Run both original smokes plus `heroic_smoke.gd`. See [candidate](../../../../../docs/visual/reviews/original-motion-v072/CANDIDATE.md).

## V0.7.3 — Heroic Cast

Only Cast was reblocked from V0.7.2. Run and Slash I are unchanged. `polish_lab.tscn` now compares the exact `cast_baseline.json` checkpoint to the current clips; select Cast and use Body only to inspect the off-hand gesture. Historical baselines remain. Run all four motion smokes, including `cast_smoke.gd`; heroic smoke retains the historical Cast parity against its archived checkpoint. See [candidate](../../../../../docs/visual/reviews/original-motion-v073/CANDIDATE.md) and [future motion speed contract](../../../../../docs/visual/MOTION_SPEED_CONTRACT.md).
