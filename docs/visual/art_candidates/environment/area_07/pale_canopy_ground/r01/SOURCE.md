# A07 — Pale Canopy ground material R01

Review-only original. Owner approved dark-fantasy ground style and self-review at 16:50 ICT; all eight map material sources, quota-conscious no reroll. This is the original output of exactly one ImageGen generation call, with no edits, resize, re-encoding or runtime integration.

- Original: `source.png`, 1536×1024, 8-bit PNG RGB (color type 2), 1970296 bytes.
- Original SHA-256: `fd2c7e6222ffbc8cd4a036ba893359f0f9c801ef5149da8cfc26bbd61577bb55`
- Git blob: `68d6e47130175653cd6190a5971edf8a19fac039`
- Source scope: **art candidate only**; not an atlas, approved runtime texture, native Godot render, or measured performance proof.
- Product baseline: `5e67177c1b58232b9446be2e445285ce2522a6de`
- Theme reference: `game/presentation/environment/frontier_dressing.gd` on baseline; Hybrid 2.5D design `docs/superpowers/specs/2026-12-30-void-hybrid-art-pilot-design.md` at `8c533f7`.
- Reference 1: actual historical Godot framebuffer, CI run [52559254552](https://github.com/rua-den/void-rebirth/actions/runs/52559254552), artifact 18162565694, member `capture-clarity/00112.png`, historical candidate `c5ef03ea2a093cff6312ea57f02e0b29d4afc3b5`, SHA-256 `1bdb50f654fa5f9417c5abbfd85be7c0ec1167144de53b01d88a437f9612f848`. Used for area layout/theming, not proof of current runtime.
- Reference 2: approved A03 material `docs/visual/art_candidates/environment/area_03/bone_quarry_ground/r01/source.png` at `1217cf468805155340459c747fa6ce07bccc6e1f`, SHA-256 `cdf0ee7a6f39c4b53931d1c7195afe14205e31e250b55b8e6857de7809e3a0b7`, used as paint/style anchor (not area identity).

## Visual review

Pale gray-mauve stone, subtle chalk/mineral wear and pale chipped edges; intentionally lighter than A03 and compatible with separate pale-tree canopy props. No foliage, mist, cues or actors baked. Strong quiet planar readability; four to five flags wide, later scale/camera and edge-seam fit unverified. Native canopy dressing should preserve contrast of pale trunks on this slightly lighter material, to be verified.

GO to preserve original candidate. **Runtime HOLD**: tile seams, crop/scale, gameplay readability on real Godot viewport, filter/mipmap behavior and performance NOT_RUN. Preserve all existing geometry, dressing, cues and actors; source does not authorize changing these.

## Exact generation prompt

```text
Create ONE original premium Dark Fantasy hand-painted 2.5D GROUND MATERIAL plate for VOID REBIRTH exact Area 07 PALE CANOPY. Ref1 actual historical Godot frame shows region's flat rectangular masonry under a pale haunted canopy with gray stone palette; use ONLY base ground layout/color. Ref2 A03 approved sharp hand-painted material quality, not identity. Paint distinct weathered desaturated medium charcoal-gray/slate flagstone with delicate gray-mauve undertones, very faint chalk/ivory mineral dust and restrained pale lichen-like age staining around a few edges, not moss-green. Existing native setting uses #43464a stone, #262a30 mortar and muted pale mauve accents. The horizontal staggered rectangular flags are broad, subtly eroded, about 7–9 across landscape 3:2. Flat overhead orthographic continuous material to edges, sharp carefully painted microchips, restrained thin joints, subdued even light with no broad shading/highlights, low-to-medium contrast and broad quiet planes that leave the tiny near-black stick hero readable. Paler and more achromatic than A03. No perspective and no vignette. DO NOT draw trees/roots, leaves, petals, mist, foliage silhouettes, branches, forest scenery, props, stones protruding from surface, hazards, cracks as obvious warnings, rings/markings, heroes/monsters, UI/HUD, letters, glow, particles, VFX, fake lights; these are separate runtime layers. Only a reusable surface concept not an entire level or screenshot redraw.
```
