# A05 — Drowned Abbey ground material R01

Review-only original. Owner approved dark-fantasy ground style and self-review at 16:50 ICT; all eight map material sources, quota-conscious no reroll. This is the original output of exactly one ImageGen generation call, with no edits, resize, re-encoding or runtime integration.

- Original: `source.png`, 1536×1024, 8-bit PNG RGB (color type 2), 1968921 bytes.
- Original SHA-256: `f9b3a5d9f0ea7ec7c4f9e35d39347c93c94df63aa1235154623dbfe53b06cac1`
- Git blob: `3ca44d465724d0777cbfb01d45215256a565c6a3`
- Source scope: **art candidate only**; not an atlas, approved runtime texture, native Godot render, or measured performance proof.
- Product baseline: `5e67177c1b58232b9446be2e445285ce2522a6de`
- Theme reference: `game/presentation/environment/abbey_dressing.gd` on baseline; Hybrid 2.5D design `docs/superpowers/specs/2026-12-30-void-hybrid-art-pilot-design.md` at `8c533f7`.
- Reference 1: actual historical Godot framebuffer, CI run [52559254552](https://github.com/rua-den/void-rebirth/actions/runs/52559254552), artifact 18162155028, member `capture-clarity/00111.png`, historical candidate `c5ef03ea2a093cff6312ea57f02e0b29d4afc3b5`, SHA-256 `57bfa1a5ef75b86c7f123410604ae9cd9b363270698fd3f6700ba42a02b68a12`. Used for area layout/theming, not proof of current runtime.
- Reference 2: approved A03 material `docs/visual/art_candidates/environment/area_03/bone_quarry_ground/r01/source.png` at `1217cf468805155340459c747fa6ce07bccc6e1f`, SHA-256 `cdf0ee7a6f39c4b53931d1c7195afe14205e31e250b55b8e6857de7809e3a0b7`, used as paint/style anchor (not area identity).

## Visual review

Distinct uniform cool marine blue-gray aged flagstone with pale mineral abrasion, sharp narrow joints, clean broad planes. No channels, reflections, bells, lighting or props baked. The plate has four to five flags per width, so repeat scale and later play-area tile relationship need native review. Slightly similar slab geometry to A02/A03 is intentional common masonry heritage; palette and separate existing dressing retain region identity.

GO to preserve original candidate. **Runtime HOLD**: tile seams, crop/scale, gameplay readability on real Godot viewport, filter/mipmap behavior and performance NOT_RUN. Preserve all existing geometry, dressing, cues and actors; source does not authorize changing these.

## Exact generation prompt

```text
Create ONE original premium dark-fantasy hand-painted 2.5D GROUND MATERIAL plate for VOID REBIRTH exact Area 05 DROWNED ABBEY. Ref1 actual native Godot frame sets existing floor geometry and cool marine blue-gray palette; ref2 approved A03 source establishes premium hand-painted sharpness only, not its quarry identity. Ancient flooded abbey formerly paved with carefully cut elongated horizontal blue-gray slate rectangular flags in staggered courses, approximately 7–9 flags across a landscape 3:2 patch. Narrow dark marine joints, subtle eroded bevels/chips, faded pale silty mineral specks along select edges. Keep distinctly cool desaturated marine blue (not marsh green), subdued even diffuse paint, slight worn damp patina but no gloss or theatrical highlights. Flat overhead orthographic ground to all four edges, broad quiet plane, readable value range behind near-black player and enemies; selective small sharp edge details and very restrained age wear, no bold texture or outlines. Reusable surface only. DO NOT draw abbey architecture, bells, aisles as distinct channels, water/reflections/pools, fog, separate vertical dark strips, grates, obstacles, props, actors, characters, UI/HUD, cracks that are hazards, VFX, painted lighting, vignette, rings/runes/text. Existing channel/reflection/dressing/cues belong to separate runtime layers; preserve their exact geometry by not including them. Texture material only, no full-scene redraw.
```
