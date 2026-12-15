# Motion First V0.5 — true stickman

This is an isolated, asset-independent articulated stickman experiment. The actual new rig draws rounded lines and circles, uses real Bone2D pivots, and attaches a small procedural sword to a named grip. No new artwork is necessary. Existing research versions are preserved.

From repository root after checking out the candidate, open `game/presentation/characters/production_lab/motion_v05/motion_lab.tscn` and press F6. F5 is unchanged.

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . -s res://game/presentation/characters/production_lab/motion_v05/smoke_test.gd
godot --path . res://game/presentation/characters/production_lab/motion_v05/motion_lab.tscn
```

Use the exact Godot version pinned by tools/bootstrap/toolchain.json. Run in an isolated checkout and save environment. Inspect exit codes and errors. All new controls and engine tests require independent verification; author math only.

- Default: continuous unarmed Run. Toggle Sword for the separate carry pose; Joints shows pivots, Mirror flips both body and weapon, Run belt shows sole contact reference. Space pauses/resumes. Step +/- and drag the timeline to inspect a pose. Action sequence switches to a three-second Run / sword strike / Run preview; sword is forced on in this mode. Other panels remain Run references.
- The middle column is optional: extract the previously supplied V0.4 exact-hash asset ZIP and import its atlas if desired. New stickman and V0.3 comparison work without it. This lab does not fix the historical V0.4 scene.
- 460 logical px/s is the treadmill reference, never gameplay velocity. Character shape, motion and sword are prototypes. No production or combat acceptance until independent video and owner review.

See [candidate report](../../../../../docs/visual/reviews/motion-first-v05/CANDIDATE.md).
