# Atlas runtime RC (opt-in experiment)

Launch the existing game with `-- --warrior-body-atlas --grunt-part-atlas` to try both. Omit flags for the stock renderer. Each flag may also be enabled independently. The new flag selects the Warrior body renderer only; Mage still uses its existing body. With ink explicitly disabled or the debug skeleton enabled, Warrior draws the stock body. Sword, mounts, staff, armor, trinkets, visual FX, and simulation are not replaced. The fitted sword/glove/bow textures from the gear lab remain presentation auditions, not tier-skin replacements in the runtime RC.

The raster body uses the Lab Lock 01 masked body sheet, including the muted silhouette radius 3, as two passes over the same solved joints: all rim masks first, then all fill masks. No per-frame geometry is baked into frames. Grunt keeps the established vector fallback for hurt flash and other existing conditions. No production default, release tag, gameplay, hitbox, timing, save or balance change.

## Reproduce

Use Godot 4.7.2, Compatibility, an isolated user-data directory and a native display. The tool opens the original MVP scene with an isolated fixed level/seed/equipment Farm fixture. It reports wall-time frame, draw and simulation measurements, not rendered-video playback FPS. Use no fixed-FPS switch for benchmarks.

```sh
godot --path . --resolution 1280x720 --audio-driver Dummy --script tools/visual/bench_live_atlas_rc.gd -- /absolute/output warrior 4 12 bench --warrior-body-atlas --grunt-part-atlas
```

For a visuals-only capture substitute `clip` for `bench`, set speed to 1, duration to 7, and add `--fixed-fps 30` before `--`. Do not use that footage as FPS evidence. Compare at equal viewport/seed and note any live enemy-load differences. Do not infer minimum hardware from software renderers. See results before adopting either flag by default.
