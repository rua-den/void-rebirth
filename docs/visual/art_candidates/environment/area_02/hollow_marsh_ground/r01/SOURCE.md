# A02 — Hollow Marsh ground material R01

Review-only original. Owner approved dark-fantasy ground style and self-review at 16:50 ICT; all eight map material sources, quota-conscious no reroll. This is the original output of exactly one ImageGen generation call, with no edits, resize, re-encoding or runtime integration.

- Original: `source.png`, 1536×1024, 8-bit PNG RGB (color type 2), 1953399 bytes.
- Original SHA-256: `6a295c8b5a197410e56635bcb0e495410add93d8754cf5025a3b482f5ed85f10`
- Git blob: `57e5d2461f0572df7a8e1641b636a5cdac0602a8`
- Source scope: **art candidate only**; not an atlas, approved runtime texture, native Godot render, or measured performance proof.
- Product baseline: `5e67177c1b58232b9446be2e445285ce2522a6de`
- Theme reference: `game/presentation/environment/area_theme.gd` on baseline; Hybrid 2.5D design `docs/superpowers/specs/2026-12-30-void-hybrid-art-pilot-design.md` at `8c533f7`.
- Reference 1: actual historical Godot framebuffer, CI run [52559254552](https://github.com/rua-den/void-rebirth/actions/runs/52559254552), artifact 18161851295, member `capture-clarity/00001.png`, historical candidate `c5ef03ea2a093cff6312ea57f02e0b29d4afc3b5`, SHA-256 `0a6f35470b56244c23f002eebbf63efb1efd9259fc87753bbb7f0a5a89b6253f`. Used for area layout/theming, not proof of current runtime.
- Reference 2: approved A03 material `docs/visual/art_candidates/environment/area_03/bone_quarry_ground/r01/source.png` at `1217cf468805155340459c747fa6ce07bccc6e1f`, SHA-256 `cdf0ee7a6f39c4b53931d1c7195afe14205e31e250b55b8e6857de7809e3a0b7`, used as paint/style anchor (not area identity).

## Visual review

Distinct dark wet teal-green flagstone with restrained moss-green chips/patina, sharp subtle stone contours and quiet broad surface. No pond/reeds/trees/cues baked. Four to five flags per width rather than requested seven to nine; later repeat-scale/tiling fit necessary, no seamless claim.

GO to preserve original candidate. **Runtime HOLD**: tile seams, crop/scale, gameplay readability on real Godot viewport, filter/mipmap behavior and performance NOT_RUN. Preserve all existing geometry, dressing, cues and actors; source does not authorize changing these.

## Exact generation prompt

```text
Create ONE original premium Dark Fantasy 2.5D hand-painted raster GROUND MATERIAL plate for VOID REBIRTH Area 02 HOLLOW MARSH. Reference 1 is the actual native Godot frame, used only for its flat horizontal paving and swamp-green palette. Reference 2 is the owner-approved A03 floor as a painting quality and edge-treatment reference only. Hollow Marsh must look distinctly wet, ancient and moss-aged: muted medium-dark forest green/teal-gray rectangular flagstones in staggered horizontal courses, with narrow dark green joints, very restrained moss discoloration along some seams and subdued damp stone patina (not glossy reflections). Approximately 7–9 stone flags across a landscape 3:2 material patch, broad low-detail planes and sharp hand-painted edge/chip detail, even diffuse lighting with no broad baked glow. Mahogany-gray or mineral green weathering subtly blended, not vibrant neon or lush growth. Completely flat overhead orthographic reusable ground surface, continuous to edges, low-to-medium contrast preserving readability of a tiny near-black stick hero. No visible actors/monsters, props, HUD, writing, circles/runes, ponds, lily pads, grass/reeds, tree trunks, roots, architecture, rocks, obstacles, holes, mist, particles, vignettes, or painted light. Those are separate runtime layers and must not be baked in. Not an environment scene or screenshot repaint; pure modular floor surface only, not a glossy photograph or black-outline vector.
```
