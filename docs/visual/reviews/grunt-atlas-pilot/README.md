# Grunt part-atlas pilot (opt-in, production-character-lab)

**Scope:** the existing Grunt only, with the existing scene, source art, animation tracks, rig transforms, shadow, hit flash and death, feet, HP-bar and contact anchors. There is no change to enemy identity, simulation, clock, spawn schedules, damage, hitboxes or art for any other class. Normal launch retains the original vector renderer. The switch `-- --grunt-part-atlas` enables the experiment. It does not enable a new shipping setting.

The atlas contains authored part artwork at 2× including sixteen existing tone/hue combinations and both rim-light sides where relevant. It is shared across all pilot Grunts, rather than allocating a texture per instance. No new node is added to each enemy. The original painter stays in place for hit flash, when a part entry is absent, or when the asset is unavailable. Texture rect and local pivot offsets are recorded in the Godot resource `manifest.tres`; the existing rig owns all transforms and timeline sampling. PNG bytes on disk are not the resident RGBA memory size.

## Reproduce

Use pinned Godot 4.7.2 with a native Compatibility renderer, not headless, to bake and capture. Do not enable the atlas during baking:

```sh
godot --headless --path . --import
godot --path . --audio-driver Dummy --script tools/visual/bake_grunt_part_atlas.gd
godot --headless --path . --import
godot --path . --audio-driver Dummy --resolution 1280x720 --script tools/visual/bench_grunt_part_atlas.gd -- /absolute/out-a bench
godot --path . --audio-driver Dummy --resolution 1280x720 --script tools/visual/bench_grunt_part_atlas.gd -- /absolute/out-b bench --grunt-part-atlas
```

For the deterministic 150-frame comparison, replace `bench` with `clip` and use fresh output directories. A capture writes pose trace and actual rendered PNG frames; compare trace bytes and visual motion (idle, walk both ways, attack, hit flash, death). The draw-cost ladder is a fixed-pose pure Grunt fixture, not playthrough FPS or a minimum-spec certification. Alternate A/B order and keep device, viewport, renderer and workload fixed. Report the version pin and raw frame intervals along with any timing variability or visual deviations.
