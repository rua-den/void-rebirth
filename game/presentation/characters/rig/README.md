# Player rig scenes (Warrior and Mage)

`warrior_rig.tscn` and `mage_rig.tscn` are real scenes: the whole node hierarchy is saved in the file
(every node owned by the scene root), so you can edit them in the Godot editor without running anything.

## Open and edit

```sh
godot -e --path . res://game/presentation/characters/rig/warrior_rig.tscn
```

- Scene dock: `Pelvis` is the root joint. Legs hang from `Pelvis` (`BackThigh > BackKneeAnchor > BackCalf >
  BackAnkleAnchor > BackFoot`), `Torso` carries `BodyAnchor`, `NeckAnchor > HeadAnchor` (head, helmet), the
  shoulder anchors (`*ShoulderAnchor > *UpperArm > *ElbowAnchor > *Forearm > *Hand`), `Mantle` (cape),
  `TrinketAnchor`; `FrontHand > WeaponAnchor > WeaponGear`. Gear nodes are `BodyGear`, `HelmetGear`,
  `WeaponGear`, `TrinketGear`, `Front/Back` + `ShoulderGear`/`ArmGear`/`LegGear`.
- Glyph nodes (scripts in `game/presentation/characters/gear/rig_*_glyph.gd`) are `@tool`, so the art shows in
  the editor. Limb length/thickness and the armour `part` are exported properties.
- The `AnimationPlayer` holds the clips `idle` (loop), `run` (loop, one full stride), `attack` (Warrior) /
  `cast` (Mage), `hurt`, `death` and the preview-only `dash`. Each clip keys the 16 joint properties
  (pelvis position, torso/neck/leg/arm/weapon rotations and the two shoulder-root positions). Open the
  Animation panel, pick a clip and scrub or edit keys.
- Arm and weapon angles are baked as joint rotations; the weapon mount rotation is its own track.

## How the game uses it

`PlayerRig.configure()` instances the class scene and samples its clips (it does not play them):
idle by presentation clock, run by distance travelled (`phase * run.length`, so the stance foot does not slide),
attack/cast/hurt/death by elapsed event time. Blending, the cape/hair springs, facing and the 2x/4x/pause
clock stay in code. Your edits to the scenes therefore show up in the game. Keep the node names and the 16
track paths; a missing track falls back to the idle rest pose.

## Re-test

```sh
godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gdir=res://tests/unit/V01,res://tests/unit/V02,res://tests/unit/V03 -ginclude_subdirs -gexit
```

`tests/unit/V01/test_rig_scenes.gd` loads both scenes and checks node names, ownership and keyed animations.
Preview board: `godot --path . res://game/presentation/arena/stickman_rig_preview.tscn` (add `-- board=gear` or
`-- board=portrait`).

## Rebake (overwrites hand edits!)

The scenes are generated from code (`rig_builder.gd` for the tree, `rig_pose_solver.gd` + `rig_ik.gd` for
the animations). After changing the solver, `rig_spec.gd`, the glyph layout or node structure run:

```sh
godot --headless --path . --import
godot --headless --path . -s tools/visual/bake_rig_scene.gd
```

Hand edits made in the editor are lost on rebake, so either edit the scene (and stop rebaking) or change the
code and rebake. Menu portraits are separate: `tools/visual/bake_rig_textures.gd` (needs a graphical display).
