# A06 — Rust Labyrinth ground material R01

Review-only original. Owner approved dark-fantasy ground style and self-review at 16:50 ICT; all eight map material sources, quota-conscious no reroll. This is the original output of exactly one ImageGen generation call, with no edits, resize, re-encoding or runtime integration.

- Original: `source.png`, 1536×1024, 8-bit PNG RGB (color type 2), 1892272 bytes.
- Original SHA-256: `a94d04a5161d597f4bebf7cf6dd90af8011d10e102986a912d3fb0592aefffda`
- Git blob: `6d1b99008f856235b0a3c881b5a2c5123f6d4756`
- Source scope: **art candidate only**; not an atlas, approved runtime texture, native Godot render, or measured performance proof.
- Product baseline: `5e67177c1b58232b9446be2e445285ce2522a6de`
- Theme reference: `game/presentation/environment/rust_dressing.gd` on baseline; Hybrid 2.5D design `docs/superpowers/specs/2026-12-30-void-hybrid-art-pilot-design.md` at `8c533f7`.
- Reference 1: actual historical Godot framebuffer, CI run [52559254552](https://github.com/rua-den/void-rebirth/actions/runs/52559254552), artifact 18161660510, member `capture-clarity/00111.png`, historical candidate `c5ef03ea2a093cff6312ea57f02e0b29d4afc3b5`, SHA-256 `373c2e9a4e357cc90e4f747a3a3391c111c60119d8ddd8e1cf62b2e096936228`. Used for area layout/theming, not proof of current runtime.
- Reference 2: approved A03 material `docs/visual/art_candidates/environment/area_03/bone_quarry_ground/r01/source.png` at `1217cf468805155340459c747fa6ce07bccc6e1f`, SHA-256 `cdf0ee7a6f39c4b53931d1c7195afe14205e31e250b55b8e6857de7809e3a0b7`, used as paint/style anchor (not area identity).

## Visual review

Subdued gunmetal-gray plates, thin controlled scratches and muted copper-rust corrosion at some edges. No rails/grates/gears, machinery or cues baked. Material reads somewhat close to aged stone due to subtle metallic finish, but fits current muted native iron-floor palette and existing separate industrial dressing; retain this candidate rather than consume quota on speculative reroll. Four to five plates wide; actual seam/scale and metal identity at native camera need review.

GO to preserve original candidate. **Runtime HOLD**: tile seams, crop/scale, gameplay readability on real Godot viewport, filter/mipmap behavior and performance NOT_RUN. Preserve all existing geometry, dressing, cues and actors; source does not authorize changing these.

## Exact generation prompt

```text
Create ONE original premium dark-fantasy 2.5D hand-painted modular GROUND MATERIAL plate for VOID REBIRTH Area 06 RUST LABYRINTH. Ref1 actual native Godot frame gives dark iron/gunmetal floor layout; ref2 A03 approved painting detail and value anchor, not quarry stone identity. This is a dense worn medieval forge labyrinth: visually distinct from other area stone, the flat ground is forged dark iron/gunmetal horizontal rectangular plates in staggered courses (approximately 7–9 across landscape 3:2), narrow low-saturation charcoal joints, thin selectively brushed worn metallic edges, subtle weathered dark brown oxide and subdued rust only at a few plate seams. Muted dark steel blue-gray palette around #263039 / #384247, subdued rust #76503f, no bright highlight or glossy mirror finish. Broad quiet low-contrast plate faces, hand-painted small controlled scratches, selective crisp workmanship. Absolutely flat overhead orthographic floor surface, continuous to edges; avoid fake depth or lighting and leave tiny near-black hero readable. No scene, no perspective or vignette. Do NOT include rails, grates, trenches, gears, drums, raised rivets or fasteners as separate objects, equipment, cogs, hazards, yellow stripes, warning chevrons, glow, sparks, VFX, actors/monsters, UI/HUD, symbols, writing, or archways. These are already separate runtime dressing. Only continuous low-detail metal floor material to edges, not quarry masonry recolor or noisy photograph.
```
