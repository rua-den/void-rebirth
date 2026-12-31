# Shared Stickman mannequin R01

Huy approved a volumetric dark-fantasy Stickman, then requested a common bare-body template so all gear fits the same rig. One ImageGen source sheet using the exact existing 13-part atlas and historical bare-body reference plus the new Warrior T2 armor sheet as material reference. Original 1254 × 1254 RGBA PNG (343609 bytes); SHA-256 `b66fed87d7484ae133f1e2f5770a547758f67e4918340cd101c4b5eba4e8832e`.

**Concept GO; native visual and runtime HOLD.** 13 major isolated alpha32 components in expected 4×4 cells; final three cells empty of major components, no substantial image border clipping. Round blank head, matte charcoal-violet shading, all pieces gear-free. The generated shape dimensions differ slightly from the target (e.g. head source 215×218; paired shins differ). Do not directly replace current atlas. Source pixels are material references, not geometry. `template.json` includes the actual current target rects, pivots, distal points, dimensions and mount names from immutable baseline, plus separately measured source bounds. Fit material into the original masks rather than fitting bones to new pixels.

References on main `5e67177c1b58232b9446be2e445285ce2522a6de`:
- `tools/visual/warrior_atlas_pilot/stickman_parts.png`
- `docs/visual/reviews/equipment-v081/sheets/idle-right-bare-0.000.png`
- `assets/characters/warrior_body_atlas/manifest.json`
- `docs/visual/CHARACTER_BASE_LOCK.md`
- Candidate Warrior T2 art at `fd2d864f184bbe82ad84839c1c2a07d4fc9e71f5`, path `docs/visual/art_candidates/profession/warrior_tier_2_wearable_pilot/r01/source.png`.

Use one consistent geometry and socket standard across future class/rank visuals, not a different skeleton per portrait. Shared body art is currently a source candidate: preserve existing stock body until native fit and comparison. To make a runtime candidate, use existing opt-in Warrior body atlas seam, keep exact 512×512 target manifest and original alpha/sole/grip contract, then validate actual Warrior naked/full T2/individual slots/unequip, both facing and idle/run/contact at 720p and 1080p. No alteration of combat, mechanics, save, item registry, equipment stats, stock character, or main. No performance claim.
