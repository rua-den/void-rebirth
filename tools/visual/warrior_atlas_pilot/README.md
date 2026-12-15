# Warrior part atlas / silhouette pilot

Lab only, based on VOID REBIRTH tree `55d68a5e282bb5ef18254add7f26c7e59fa9a97f` (upstream code `8c4d3c3f1732cfb6e2883575ffe39ec866ed17dd`). Both lanes inherit the production live rig and override only body drawing with the owner's 13-part PNG and pivots. A retains the original atlas rim; B increases the baked outer coverage radius by one atlas pixel per side. Body-fill bytes are identical. It does not use the eight baked Run frames. Front/far body colors and muted rim come from the live rig. Fill and rim masks are separated once; all rim masks draw underneath every fill so there is no pale outline across overlapping parts. The original atlas is included unchanged.

The scripted A/B runs the existing locked Warrior drill (Run → combo → Run) at 30 samples/s in both facing directions. It displays Rusted Blade then Iron Falchion via the existing loadout/mount API, and renders both enlarged and at 0.32× gameplay scale. On every frame it compares all weapon/equipment mounts and the weapon tip between rigs with a 0.02 logical px tolerance (separate screen origins introduce floating-point differences). This is visual presentation QA, not a whole-game benchmark, an equipment swap during combat, or a change to gameplay code. Grunt atlas code and default runtime paths are untouched.

Reproduce from repository root with Godot 4.7.2 and a non-headless GL Compatibility display. Optional: rerun `python tools/visual/warrior_atlas_pilot/bake_masks.py` with Pillow to reproduce the derived coverage texture from the supplied PNG. The rendered sample is silent.

```sh
godot --headless --path . --editor --import
godot --path . --rendering-method gl_compatibility --audio-driver Dummy --resolution 1920x1080 --fixed-fps 30 --script tools/visual/warrior_atlas_pilot/capture.gd -- /absolute/output
ffmpeg -framerate 30 -i /absolute/output/%05d.png -c:v libx264 -crf 20 -pix_fmt yuv420p -movflags +faststart Warrior-Atlas-AB.mp4
```

This does not validate native target hardware speed; no change to `main`, no shipping toggle, and no visual approval inferred.

## Gear atlas swap

`capture_gear.gd` compares the existing equipment visuals (left) and the newly cropped gear atlas (right) on the same thicker-rim body and pose clock. It uses the existing Warrior drill for the sword, `fist_punch` for gauntlets, and `bow_shot` in both facing directions. Bowstring pixels are removed from the packed sprite; the existing line follows the draw hand. Its preview anchors are separate from the bow silhouette. No staff was present in the supplied sheet. This is an art audition, not integration into combat, equipment tables or arrow/projectile behavior.

`new_gear.png` contains four regions; `new_gear.json` supplies each region's pixel rect, grip, scale and rotation, and the bowstring endpoints. To reskin via generated art, keep the tangent/orientation and silhouette budget, move the grip mark to the correct point on the new sprite, and validate both facings at gameplay scale; changing a PNG does not change any motion or gear statistics. Only the packed asset is versioned; the original owner's sheet is not included. `bake_gear.py /path/to/owner-sheet.png` regenerates the pack from the original 1254×1254 image when available.

Capture using the same non-headless command above with `capture_gear.gd` in place of `capture.gd`. Existing main scene, character and item systems are untouched.
