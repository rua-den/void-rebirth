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
