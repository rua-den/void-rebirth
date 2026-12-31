# A01 — Ashen Outskirts ground material R01

Review-only original. Owner approved dark-fantasy ground style and self-review at 16:50 ICT; all eight map material sources, quota-conscious no reroll. This is the original output of exactly one ImageGen generation call, with no edits, resize, re-encoding or runtime integration.

- Original: `source.png`, 1536×1024, 8-bit PNG RGB (color type 2), 1827364 bytes.
- Original SHA-256: `169e9ae6d4d850c1f8b54bf638bdabb74dce8561e5d72753a5f82633f1e24a52`
- Git blob: `28303ea945db1be3c076b72d5406a2cdb8651c0f`
- Source scope: **art candidate only**; not an atlas, approved runtime texture, native Godot render, or measured performance proof.
- Product baseline: `5e67177c1b58232b9446be2e445285ce2522a6de`
- Theme reference: `game/presentation/environment/environment_layout.gd` on baseline; Hybrid 2.5D design `docs/superpowers/specs/2026-12-30-void-hybrid-art-pilot-design.md` at `8c533f7`.
- Reference 1: actual historical Godot framebuffer, CI run [52559254552](https://github.com/rua-den/void-rebirth/actions/runs/52559254552), artifact 18161805955, member `capture-clarity/00001.png`, historical candidate `c5ef03ea2a093cff6312ea57f02e0b29d4afc3b5`, SHA-256 `cff6c0996ce6f078f487bd9ca734b88d1f5db56dfd3e7b16e7edbff9d04e845c`. Used for area layout/theming, not proof of current runtime.
- Reference 2: approved A03 material `docs/visual/art_candidates/environment/area_03/bone_quarry_ground/r01/source.png` at `1217cf468805155340459c747fa6ce07bccc6e1f`, SHA-256 `cdf0ee7a6f39c4b53931d1c7195afe14205e31e250b55b8e6857de7809e3a0b7`, used as paint/style anchor (not area identity).

## Visual review

Dark slate-violet masonry with warmer aged chipped edges is consistent with the historical A01 environment and references. Quiet broad paint planes, clean edges/no extraneous objects. Four to five flags per width rather than ideal seven to nine: retain as material source, choose native texture repeat scale in later fit. No demonstrated seamless wrapping.

GO to preserve original candidate. **Runtime HOLD**: tile seams, crop/scale, gameplay readability on real Godot viewport, filter/mipmap behavior and performance NOT_RUN. Preserve all existing geometry, dressing, cues and actors; source does not authorize changing these.

## Exact generation prompt

```text
Create ONE original premium dark-fantasy hand-painted 2.5D raster GROUND SURFACE material plate for VOID REBIRTH Area 01 ASHEN OUTSKIRTS. Reference 1 is an actual native Godot screenshot ONLY to establish the flat overhead rectangular ground layout and existing muted charcoal/violet-gray palette. Reference 2 is the approved A03 Quarry floor material and is the paint/sharpness/value reference ONLY: do not copy its quarry identity. Render a completely flat overhead orthographic landscape 3:2 ground material patch, without camera perspective or vignette. Distinct ancient worn ruin masonry: broad medium-dark charcoal/slate-violet gray flagstone rectangles in staggered horizontal courses, about 7–9 flags across, with subtly warmer weathered stone, restrained muted ochre/beige edge abrasion and hairline age wear. Irregular but narrow joints. Carefully painted broad quiet planes and crisp selectively chipped edges, restrained texture detail that reads cleanly at tiny native gameplay scale; leave clear value separation for a near-black stick hero and bright VFX later. Keep lighting evenly distributed and contrast low-to-medium, no painted torch glow. Reusable repeatable character-free material, not a full scene, not a screenshot redraw. No characters, bosses, weapons, HUD/UI, circles/runes/inscription, architecture or columns, plants, props, lights, crystals, particles, hazards, pits, borders, or text. No modern vector outline, no photographic noise, no chunky 3D extruded bricks. Only the continuous square-edged stone ground to the image edges.
```
