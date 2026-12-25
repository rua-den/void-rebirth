# Rust Labyrinth · native Godot review

These images are actual stock F5 scene frames, not concept art. Read the [file and pixel manifest](manifest.csv) to compare original PNGs to the lossless WebP images.

| Encounter | Original-sized native frames | What happens |
|---|---|---|
| World picker | [720p](picker-1280x720.webp) · [1080p](picker-1920x1080.webp) | Rank I Lv55 Archer with the actual Overforged Slingshot and Forgeheart Ring selected. The card contrasts the wave-1 and wave-10 drop pools. |
| Ordinary wave 14 | [720p](ordinary-1280x720.webp) · [1080p](ordinary-1920x1080.webp) | Small active Turrets in the formation are separate from fixed machinery and floor vents. |
| Iron Bailiff | [720p](miniboss-1280x720.webp) · [1080p](miniboss-1920x1080.webp) | Named wave-10 miniboss winds up an escapable steam vent. |
| Bailiff counter-charge | [720p](charge-1280x720.webp) · [1080p](charge-1920x1080.webp) | The next real action locks its gold lane. Contact and the 40-tick miss recovery are verified in simulation, not inferred from this still. |
| Gearwright phase I | [720p](phase1-1280x720.webp) · [1080p](phase1-1920x1080.webp) | Living scripted Turrets have deployed; a genuine hostile copper rivet is still in flight, separate from its source. |
| Phase II: Overheat | [720p](phase2-1280x720.webp) · [1080p](phase2-1920x1080.webp) | Warm circular danger, marked in the boss HUD, moments before impact. |
| Phase II: Exposed | [720p](exposed-1280x720.webp) · [1080p](exposed-1920x1080.webp) | Cool-colored +30% vulnerability and remaining time are read from the real boss clock, only after impact. |

## Reproduce

Use Godot 4.8 Standard on an imported checkout with native window output. Run each resolution with a separate new scratchpad user directory; this tool deliberately refuses an existing save and a headless renderer.

```sh
XDG_DATA_HOME="$(mktemp -d -t scratchpad-rust-XXXXXX)" godot --path . --audio-driver Dummy \
  --rendering-driver opengl3 --resolution 1280x720 --single-window --max-fps 30 \
  -s res://tools/visual/capture_campaign.gd -- /absolute/output area_06
```

Repeat with 1920x1080. The capture uses an isolated legal Lv55 character, stages the two named Tier III items through actual admission/equip, cold reloads them, starts real waves with saved frontiers, and samples real published actions. It heals the staged player and crosses the second-phase threshold through the typed damage path to make those views reproducible. It does **not** prove unaided victory, pacing or acquisition. The separate [organic playtest](../../../../v1.0.1/W8_PLAYTEST.md) and earned-refit run do not use these staging actions.

Linux Godot 4.8.0 stable (6b1d9928d), Compatibility / Mesa llvmpipe software rendering. No Windows/iGPU, Android, human playtest or performance verdict follows from the images.

**Pixel source.** All 14 frames were recaptured after the Rust ranged-enemy reach correction. Relative to the [earlier candidate](https://github.com/rua-den/void-rebirth/commit/61132de97f467ce142d76f6dd06172c7dc49b094), the only gameplay change in that capture was the two authored Riveter / Vent Keeper engagement radii: the repaired `enemy_archetype_content.gd` SHA-256 is `34e95ffdc8982bc888c131f67f36036f916608e80990fb21279a6776dabe7007`. At both sizes the sampled miniboss warning is tick 143, its actual counter-charge tick 466, first-phase live Turret rivet tick 99, Overheat tick 602 and the first Exposed frame tick 644. Both logs ended `CAMPAIGN_CAPTURE_OK` for all seven scenes. Use the full, unscaled frames for visual inspection; the integration PR records independent acceptance on the exact final candidate.
