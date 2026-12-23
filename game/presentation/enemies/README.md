# Enemy scenes (Swarmer, Grunt, Brute, Hollow Warden)

`scenes/swarmer.tscn`, `grunt.tscn`, `brute.tscn` and `warden.tscn` are real scenes, like the player rigs: the
whole node hierarchy is saved in the file (every node owned by the scene root), so you can open and edit them in
the Godot editor without running anything.

## Open and edit

```sh
godot -e --path . res://game/presentation/enemies/scenes/brute.tscn
```

- Scene dock: root `EnemyRig` (script `rig/enemy_rig.gd`) > `Body` > `Pelvis` > legs (`BackThigh > BackCalf >
  BackFoot`, `FrontThigh ...`) and `Torso` > shoulders/arms, `Head`, gear. Every node is an `EnemyPart`
  (`rig/enemy_part.gd`, a `@tool` script, so the art shows in the editor). Joints are parts without a shape; limbs,
  polygons, discs, eyes, strokes, flames and glows are the same node with a different `shape`.
- Inspector: shape, `color`, `rim` (light-side edge), `hot` (colour at full enrage), `points` (polygon), limb
  `length`/`width`, `radius`, `enrage_only`, `enrage_grow`. Root exports hold the gait (`cycle_length`, `duty`,
  `lift`, `leg_phases`, `foot_nodes`), the HP bar width and the shadow size.
- Drawing: every shape (and the contact shadow) is emitted through `rig/enemy_shape_batch.gd` as four-point
  `draw_primitive` commands against one shared mip-mapped disc texture, with antialiasing from vertex alpha. The
  Compatibility renderer merges consecutive commands that share one texture and point count into one GPU call, so a
  wave of ten enemies costs about one call instead of about two thousand. Keep new shapes on that path (no
  `draw_colored_polygon`, `draw_circle`, `draw_polyline` or `draw_arc` in enemy art) and keep every primitive at four
  points, or the batch breaks again. Parts and views set `texture_filter` to linear-with-mipmaps for the same reason.
- Axes: feet centre is the origin, +X is forward, +Y is down. A limb is drawn along its own +Y: rotation 0 hangs
  straight down, a positive rotation swings the free end backward. Draw order is tree order (use
  `show_behind_parent` for far-side parts); never z_index, because an EnemyLayer y-sorts whole enemies.
- The `AnimationPlayer` holds the clips `idle` (loop), `walk` (loop, exactly one stride = one cycle of
  `cycle_length`), `attack`, `hurt`, `death`, and for the Warden also `enrage`. Each clip keys joint
  `rotation`, `position` or `scale` (Body/Pelvis, spine, head, limbs, weapon, tail, wings, cape, flames, core).
  Open the Animation panel, pick a clip, scrub, edit or add keys.

## How the game uses it

`EnemyView.configure()` instances the scene for the actor's definition id (`EnemyView.SCENES`) and `EnemyAnimator`
samples the clips; it does not play the AnimationPlayer. Idle runs by the presentation clock, walk by distance
travelled (`phase * walk.length`, so a planted foot does not slide), attack/hurt/enrage by event time, death by
elapsed time. Priority: death > enrage burst > hurt > attack > walk > idle, blended in code. Facing (mirror),
the 2x/4x/pause clock, hit flash, per-actor tone/hue, the contact shadow, burst ring and death motes stay in
code. Your edits show up in the game. Keep the node names and track paths; a track missing from a clip falls
back to the idle value. The enrage-only parts (halo, flames, extra horns, blade fire) draw only while
`EnemyRig.enrage > 0`, and the enrage transformation still plays once per enrage.

## Re-test

```sh
godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gdir=res://tests/unit/V04,res://tests/scenarios/V04 -ginclude_subdirs -gexit
```

`tests/unit/V04/test_enemy_scenes.gd` loads the scenes, checks node names, ownership, keyed clips, that an edited
key reaches a running `EnemyView`, and the clip behaviour. `test_enemy_view.gd` still checks the no-slide stance
feet and the size classes from the live joints. Preview board (real EnemyLayer, flat floor or arena floor):
`godot --path . res://tests/scenarios/V04/enemy_preview.tscn -- showcase` (also `enrage`, `crowd`, add `plain`).

## Rebake (overwrites hand edits!)

The scenes are generated from code: `rig/def_*.gd` (node tree via `build()`, poses per clip via `pose()`) with
`rig/enemy_def.gd` as the shared builder and IK. After changing a def, the part geometry or the node structure run:

```sh
godot --headless --path . --import
godot --headless --path . -s tools/visual/bake_enemy_scenes.gd
```

Hand edits in the editor are lost on rebake, so either edit the scenes (and stop rebaking) or change the defs and
rebake. Keep the walk clip at 100 keys per cycle: a key on every gait kink keeps stance feet from sliding.

## Crowd detail and eye accents (owner-requested visual refresh, 2026-12-20)

- `EnemyLayer` sets `EnemyRig.detail` (0 full, 1 reduced above 24 live, 2 minimal above 60, with a 3-enemy
  hysteresis). Detail only trims cosmetic extras (feathered outlines, rim lights, glow rings, eye halos) and
  re-poses plain walking bodies every 2nd/3rd frame; the boss, event animations and facing changes always pose.
  Silhouette, hitbox size and simulation are unaffected.
- `EnemyPart.eye_accent_enabled` (default on) lets the rig's kind recolour an eye through `EYE_ACCENTS`: swarmer
  hot pink, brute amber (grunt and warden keep the violet default). The part's `hot` colour still takes over with
  the enrage blend. Turn it off on an eye that must keep its authored colour.
- `tests/scenarios/V04/enemy_bench.tscn` is the windowed benchmark/capture harness
  (`-- out=<dir> tag=<label> counts=30,60,100 frames=180 shots=1`).

## Area 02 and 03 enemies

- `spitter`, `shieldbearer`, `mire_matron` (`scenes/matron.tscn`) and `quarry_colossus` (`scenes/colossus.tscn`)
  are original in-repo shapes baked the same way from their `rig/def_*.gd`; they add a `windup` clip that plays
  over the published release delay. Bake only chosen ids with `bake_enemy_scenes.gd -- spitter mire_matron`.
- Every id in `BossCatalog.is_boss` is exempt from crowd detail reduction.
- Guarded kinds draw their frontal arc from content and face the snapshot heading only.
- Captures and the 40-enemy frame comparison: `tools/visual/capture_area_view.gd` (header lists the modes).
