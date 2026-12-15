# Run V0.4 sprite proof — owner-corrected source

**REVIEW / no production lock.** Owner supplied corrected image `void_rebirth_stickman_run_cycle(1).png`, 1448×1086 RGBA, SHA-256 `00cdcb5fc8c10179a76fd115effc557247b2312ce9670b0d29f64cdbae75b7fd`. The original remains private. The candidate uses its 12 full-body poses in row-major order, not a new concept or a skeletal redraw.

## Required local asset
The full-resolution processed binary `run_atlas.png` (1536×1152 RGBA) is supplied separately in the owner's chat asset ZIP, at this exact repository-relative path. The manifest and runnable lab scripts are committed; the connector cannot directly transfer the container binary. Extract the ZIP at repository root, or reproduce from the exact corrected source with:
```sh
python -m pip install Pillow numpy scipy
python tools/art/prepare_run_v04.py "/path/to/void_rebirth_stickman_run_cycle(1).png" assets/characters/production_core/run_v04
```
The renderer checks the exact PNG SHA-256 `9c4ea0dd04a849c9587bd8e6cc55d4cd64ab0b591db6d4621919ab159bc9b6ff`. If PNG encoding differs between environments, use the supplied ZIP rather than silently changing the pin.

## Art and anchors
- Source cells are 362×362. Preserve original pixel scale, isolate largest alpha component with a two-pixel edge band, and translate by manually annotated hip-X and row ground baselines.
- Twelve 384×384 cells, common root (192,356), 60 ms holds, 0.72 s cycle. Source row-major order. No duplicate endpoint. Natural source airborne clearance is retained.
- `main_hand` is the manually estimated visible forward glove center per frame, not an inferred anatomical grip or final weapon contract. `grip_angle_deg` is 0 for this trial only.
- The optional demonstration sword is an original simple SVG proxy. It is drawn in front of the body with its grip/guard overlapping the glove and mirrors with the character. It is off by default. No hitbox or actual combat weapon; it proves only the layering concept.
- Future action clips require per-frame grip position, angle, foreground/background layer, optional hand occlusion mask or authored grip artwork, and state transition tests. Do not hide the whole arm by default or bake weapon identity into the base sprite.
