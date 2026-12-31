# A08 — Void Threshold ground material R01

Review-only original. Owner approved dark-fantasy ground style and self-review at 16:50 ICT; all eight map material sources, quota-conscious no reroll. This is the original output of exactly one ImageGen generation call, with no edits, resize, re-encoding or runtime integration.

- Original: `source.png`, 1536×1024, 8-bit PNG RGB (color type 2), 1847827 bytes.
- Original SHA-256: `b4e4c27ac82fb7318d4e1c2759e0c99500fd4c68ddbd7fdd1a73bd6af747d1b7`
- Git blob: `5bd472bbe4b684efde12d9f1f5840e6a96dc8882`
- Source scope: **art candidate only**; not an atlas, approved runtime texture, native Godot render, or measured performance proof.
- Product baseline: `5e67177c1b58232b9446be2e445285ce2522a6de`
- Theme reference: `game/presentation/environment/frontier_dressing.gd` on baseline; Hybrid 2.5D design `docs/superpowers/specs/2026-12-30-void-hybrid-art-pilot-design.md` at `8c533f7`.
- Reference 1: actual historical Godot framebuffer, CI run [52559254552](https://github.com/rua-den/void-rebirth/actions/runs/52559254552), artifact 18160862685, member `capture-clarity/00186.png`, historical candidate `c5ef03ea2a093cff6312ea57f02e0b29d4afc3b5`, SHA-256 `5c6aaee2904d74702dcef2acecb5e4306232a4ba07a8e1d4f7f4b116b0fbc735`. Used for area layout/theming, not proof of current runtime.
- Reference 2: approved A03 material `docs/visual/art_candidates/environment/area_03/bone_quarry_ground/r01/source.png` at `1217cf468805155340459c747fa6ce07bccc6e1f`, SHA-256 `cdf0ee7a6f39c4b53931d1c7195afe14205e31e250b55b8e6857de7809e3a0b7`, used as paint/style anchor (not area identity).

## Visual review

Distinct indigo/violet-gray broad masonry planes, subtle purple mineral discoloration with crisp restrained edges. No portals, floating shards, bright fissures, actors or cues baked. Palette close to native Void Threshold; existing violet enemies/cues require actual native contrast check, and four to five slabs per width need repeat-scale fit. Good preservation candidate without another generation; tile seam quality NOT_RUN.

GO to preserve original candidate. **Runtime HOLD**: tile seams, crop/scale, gameplay readability on real Godot viewport, filter/mipmap behavior and performance NOT_RUN. Preserve all existing geometry, dressing, cues and actors; source does not authorize changing these.

## Exact generation prompt

```text
Create ONE original premium dark-fantasy hand-painted 2.5D reusable GROUND MATERIAL plate for VOID REBIRTH exact Area 08 VOID THRESHOLD. Ref1 actual native Godot frame determines region flat horizontal paving and muted indigo-violet palette only; ref2 owner-approved A03 painting sharpness/value, not quarry identity. This threshold ground is ancient dark muted indigo/slate-violet crystalline stone flagstone slabs in broad horizontal staggered rectangular courses, approximately 7–9 flags across a landscape 3:2 patch. Muted charcoal purple-gray stone around #332d43, narrow shadow-mauve joints around #171726, subtle weathered edges and extremely faint non-emissive purple mineral discoloration buried in occasional stone faces. Quiet broad planes, crisp selective chips, slight irregular aging, subdued low-to-medium contrasts; leave clear silhouette readability for small near-black hero and existing violet enemy and rift VFX later. Do not make the base saturated, glowing, or so dark it becomes black. Fully flat overhead orthographic material to all edges, evenly distributed diffuse paint, no vignette. Do NOT draw portals/rifts, dimensional cracks, glowing fissures, crystals protruding, floating shard shapes, rings/symbols, hazards, architecture, props, silhouettes, actors/monsters, HUD/UI, particles, emissive lines, baked highlights, or text. Real rift motifs and cues remain separate layers. Material plate only, not screenshot redraw, not noisy photograph or outlined vector art.
```
