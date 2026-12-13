# Warrior and Mage rig art

Original VOID REBIRTH art drawn in Godot on 2026-12-13. The rig is vector drawn by the glyph scripts in
`game/presentation/characters/gear/rig_*_glyph.gd` and saved as editable scenes
(`game/presentation/characters/rig/warrior_rig.tscn`, `mage_rig.tscn`; see the README there). Nothing is traced
or taken from third-party art.

`warrior.png` and `mage.png` are menu portraits rendered from the live rig. Rebuild them with Godot 4.7.2 under
a graphical display:

```sh
godot --path . --script tools/visual/bake_rig_textures.gd
```

The old armour atlas (`armor_atlas.png`, `armor_layout.tres`) was removed: gear is drawn from vectors and
mapped from template ids by `GearDisplay`.
