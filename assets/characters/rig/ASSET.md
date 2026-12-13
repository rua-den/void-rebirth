# Warrior and Mage rig textures

Original VOID REBIRTH art drawn in Godot on 2026-12-13. The Warrior and Mage silhouettes use the repository battle captures for class color and weapon identity. The armor, cape, hood, weapon and crystal are original geometry in `game/presentation/characters/gear/stickman_parts.gd`.

`armor_atlas.png` and `armor_layout.tres` are the texture and cropped regions for the live articulated rig. `warrior.png` and `mage.png` are menu portraits rendered from that geometry. Rebuild the assets with Godot 4.7.2 under a graphical display.

```sh
.tools/godot/Godot_v4.7.2-stable_linux.x86_64 --path . --script tools/visual/bake_rig_textures.gd
```
