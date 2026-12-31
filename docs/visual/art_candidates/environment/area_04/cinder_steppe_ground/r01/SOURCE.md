# A04 — Cinder Steppe ground material R01

Review-only original. Owner approved dark-fantasy ground style and self-review at 16:50 ICT; all eight map material sources, quota-conscious no reroll. This is the original output of exactly one ImageGen generation call, with no edits, resize, re-encoding or runtime integration.

- Original: `source.png`, 1536×1024, 8-bit PNG RGB (color type 2), 1630232 bytes.
- Original SHA-256: `33aaa1e08f663335e27c7921248373e2babd73e506fd635d89e200468e411dc5`
- Git blob: `b99d6114e3a8916c7d0f49b4c2e7eca74e7ed33b`
- Source scope: **art candidate only**; not an atlas, approved runtime texture, native Godot render, or measured performance proof.
- Product baseline: `5e67177c1b58232b9446be2e445285ce2522a6de`
- Theme reference: `game/presentation/environment/area_theme.gd` on baseline; Hybrid 2.5D design `docs/superpowers/specs/2026-12-30-void-hybrid-art-pilot-design.md` at `8c533f7`.
- Reference 1: actual historical Godot framebuffer, CI run [52559254552](https://github.com/rua-den/void-rebirth/actions/runs/52559254552), artifact 18159499718, member `capture-clarity/00111.png`, historical candidate `c5ef03ea2a093cff6312ea57f02e0b29d4afc3b5`, SHA-256 `84eb0c7ec5e519a96d212cc58dca3e1d8b1060b76c60a9d8d17a022657d51fda`. Used for area layout/theming, not proof of current runtime.
- Reference 2: approved A03 material `docs/visual/art_candidates/environment/area_03/bone_quarry_ground/r01/source.png` at `1217cf468805155340459c747fa6ce07bccc6e1f`, SHA-256 `cdf0ee7a6f39c4b53931d1c7195afe14205e31e250b55b8e6857de7809e3a0b7`, used as paint/style anchor (not area identity).

## Visual review

Correct non-masonry continuous wind-laid ash/volcanic earth matches native Cinder Steppe, with quiet charcoal/umber-plum strokes and restrained dusty ochre. No baked lava, fissures, debris, actors or cues. Deliberately flatter than stone materials; preserves separate orange cue contrast. Later value-fit/repeat seams need true viewport review; do not treat softer ash texture as a failure of sharp rock style.

GO to preserve original candidate. **Runtime HOLD**: tile seams, crop/scale, gameplay readability on real Godot viewport, filter/mipmap behavior and performance NOT_RUN. Preserve all existing geometry, dressing, cues and actors; source does not authorize changing these.

## Exact generation prompt

```text
Create ONE original dark-fantasy hand-painted 2.5D reusable GROUND MATERIAL plate for VOID REBIRTH Area 04 CINDER STEPPE. Reference 1 is historical native Godot frame solely to establish area identity: a treeless wind-laid ash floor with broad low-contrast near-horizontal ash bands and muted charcoal/umber-plum soil. Reference 2 is only the owner-approved A03 paint/sharpness quality reference; DO NOT reproduce its rectangular stones. This area has NO paving or bricks. Paint a continuous completely flat overhead orthographic landscape 3:2 sheet of compact, walkable volcanic ash and weathered dark volcanic earth. Broad quiet muted medium-dark gray-charcoal and ashy umber/plum strata, faint near-horizontal thin windblown dust ripples, soft graphite mineral patina, only very subtle dusty muted red ochre variations. Selective fine hand-painted surface texture, crisp small subtle grains, not photoreal noisy, no foreground/backdrop, no perspective, no broad waves that seem raised obstacles, no dramatic shadows, no vignette. Low-to-medium subdued value contrast for the tiny near-black stick hero and bright runtime orange hazard cues later. Reusable continuous flat material to all edges. ABSOLUTELY no stone blocks, brick courses, grids, fissures/cracks, lava, fire, glowing lines, sparks, embers, particles, trees, rocks, props, plants, obstacles, pits, scenery, characters/monsters, HUD/UI, circles, letters or symbols. Existing bright lava lines, debris and trees come from separate gameplay renderer, must not appear. Ground surface only, not a full level or screenshot redrawing.
```
