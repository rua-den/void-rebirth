# VOID REBIRTH / Tier 1 atlas visual lock candidate

**Status:** Godot lab candidate for owner approval. Do not treat this pack as a main-game change or use it to change gameplay timing, stats, hitboxes, rig proportions or slot IDs.

- **Artwork reference:** `templates/` contains the exact four transparent cells (R/L gauntlets, brighter-edge sword, bow without string). The annotated `Atlas-Lock-Guide.png` is a prompt reference, never a game texture. `gear_lock.json` is the registration contract; its grip, rotation, scale, atlas rectangles and bow endpoints match the tested runtime manifest. The +1-texel outer silhouette rim uses #6B6078; the body fills are #17171C near and #29292F far, with no pale strokes over joint overlaps.
- **Generation:** use image-to-image editing on **one transparent cell at a time** with the same viewpoint, broad outline, grip, pixel dimensions and margins. Do not ask the model to generate a full sprite sheet with a grid. It may not follow exact positioning or dimensions; treat the returned file as art source, not as a drop-in asset. Do not paint hands, props, glow, drop shadows, guide crosses, backgrounds or bowstrings into the equipment.
- **Registration:** a small translation or uniform scale can be corrected offline against the reference; never move the actual rig socket to make a skin fit. Check that the pictured grip (not just the file's anchor metadata) is centered at the existing contact point. Wrong perspective, distorted profile or a hollow/occluded grip should be regenerated/redrawn, not stretched to fit. Same mesh/rig, poses and motion.
- **Acceptance:** run the geometry validator and then inspect the exact hand contact, equipment overlap and edge legibility in the same Godot scene at normal zoom and both facings. The alpha comparison doesn't prove the semantic grip or visual quality. The initial suite covers sword, both gauntlets and the bow; there is no staff candidate in this pack.

### Copy-ready prompt for GPT image editing

> Edit the attached single transparent VOID REBIRTH equipment sprite into a Tier 1 variation. The first reference is the exact transparent base sprite; if a second annotated guide is provided, its gold cross marks the attachment point but must not be drawn. Keep the exact camera/viewpoint, direction, grip center, axis, scale, margin, and overall outer shape of the base. Change only the within-shape material, bevel, engraving, or Tier 1 purple accent. Use matte graphite and muted violet with clean shape separation at about 98 px character height. Return only the isolated gear on true transparent background, no grid, text, hands, shadows or glow. For the bow leave the string area transparent; runtime supplies the string.

### Pack and check

From this directory with Python/Pillow:
```sh
python validate_and_pack.py ./candidate-cells --out ./repacked.png
```
The four filenames must match `templates/`. The tool checks RGBA, exact size, margin, bounded silhouette offset, overlap, grip coverage and the bow's blank string corridor. It does not guess the grip from a new picture. Do not overwrite the locked master after a failed test. To reproduce sword A/B in the repository, run the visual capture documented in the parent directory with `capture_gear.gd -- /absolute/output --edge-ab`.
