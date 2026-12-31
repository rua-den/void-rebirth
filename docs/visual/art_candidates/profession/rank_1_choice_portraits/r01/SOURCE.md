# Rank-I class-choice portrait R01

Source-only candidate. User authorized self-review of dark-fantasy artwork, quota-conscious; OC approved this exact one-call follow-on after all eight floor sources. Original ImageGen output unmodified (no edits, crop, resize, re-encoding or runtime wiring).

- Original `source.png`: 1536×1024, 8-bit/color PNG color type 6, 1672620 bytes.
- SHA-256 `0dc28844f512b63200ba18da97d68ad8d01540ee0deaebeff112fdf1a957f31c`
- Git blob `09a864e36fca14c91a01ccafad320537cfae648f`
- Baseline product commit `5e67177c1b58232b9446be2e445285ce2522a6de`

## Reference evidence and scope

Existing menu is text-only: `game/presentation/mvp/rank_progression/v101_rank_progression_menu.gd::_build_choices` and `_refresh`, valid choices Warrior, Archer, Wizard, Brawler and Assassin. Decoration ONLY. Existing `game/presentation/screens/preview/class_preview.gd` owns live rig preview and must stay untouched.

Actual seven repository reference files on baseline, verified local native file bytes/Git blob before generating:
- `assets/characters/rig/warrior.png` blob `8fa232ec3eeeb9574c8f042ae5d49634d60c0974`, SHA256 `0b5bbeeef9d24dc9fbdf46a5d3e3ac2511c529c8de136f4a528b113a38e51e2d`.
- `assets/characters/rig/mage.png` blob `9722681c3bb41030dcc927fe94585f331ce8617d`, SHA256 `fe279e21878656ad4c8bed0342d9144bf5daa233c52ef134fd84a92b7c8cca1e`.
- `assets/characters/equipment/w2_tier/weapon_warrior_t2_sword_r02_icon.png` blob `4ed0655dbcc43ecfeb059d8373963bd36a83da4d`, SHA256 `658c42058cf888b1e8245b1975a0edba986504d60aa4d4958ac25c43c9258eae`.
- `assets/characters/equipment/w2_tier/weapon_archer_t2_bow_r02_icon.png` blob `e52195d96fc14c156775ed1182fdbfadd8617fd3`, SHA256 `fd23047d1bc776408995b7c3b438e34aa23bd00767c5d9c2ddd2cb7a91d5cf03`.
- `assets/characters/equipment/w2_tier/weapon_wizard_t2_wand_r02_icon.png` blob `d92c92d742cd4eab09f9630ad3bf3d0dd17e19a0`, SHA256 `1acb3a8765967391535d1c82c7c238e5c05cca27cbff5bad088051357bfd2d86`.
- `assets/characters/equipment/w2_tier/weapon_brawler_t2_gloves_r02_icon.png` blob `2d4a6a9f7f86bc3483c62ee4177218169f88570b`, SHA256 `2a2547f6b98165ae161bedea5fd163b6dd4d151dc101cd08b2dcf5c248bc71ef`.
- `assets/characters/equipment/w2_tier/weapon_assassin_t2_dagger_r03_icon.png` blob `d4d3c3ce851b92091d57beb108e7d7c1e7061243`, SHA256 `d95549d6d6704d1b61cb6ca9d676b5c73b15f633e6ac2fbf62a52e721b287183`.

Single composite reference board assembled from actual unscaled PNGs on neutral background, SHA256 `581b1a5141d0036d93203bc30c99bb837d7ff614ace20384bcb4a462059a6f4f`. First request with seven separate paths was rejected by preflight five-path schema validation before any generation. Corrected one-board request returned the one original.

## Visual self-review

Five distinct decorative faceless portraits in requested 3×2 order (Warrior, Archer, Wizard; Brawler, Assassin, blank sixth). Existing reference item silhouettes are recognizable; selective paint/edge quality and class palettes work as concept. Broader body/cloth and dark diffuse halos visible in returned preview; this is not a new gameplay skin and the sixth cell/gutters must be measured for true alpha emptiness/cut suitability. Preserve and independently inspect, do not call it clean transparent production atlas or 42px UI proven.

GO to preserve original candidate. Runtime integration/visual fit/cut/alpha-gutter proof/actual gameplay-scale quality not verified. Existing character rig, legal equipment, progression/skill/action systems and geometry unchanged; no new behavior or product authorization implied. No reroll.

## Exact generation prompt

```text
Create exactly ONE original premium Dark Fantasy 2D painted modular CLASS-CHOICE PORTRAIT SOURCE SHEET for VOID REBIRTH. Transparent PNG, strictly 3 equal columns × 2 equal rows of square cells (overall 3:2 if possible) with very wide transparent gutters and margin around each isolated art motif, not a menu/card mockup. Exactly FIVE separate medium-small waist-up/three-quarter bust motifs; bottom-right cell entirely blank pure alpha. Correct order left-to-right/top-to-bottom: TOP LEFT Warrior, TOP MIDDLE Archer, TOP RIGHT Wizard; BOTTOM LEFT Brawler, BOTTOM MIDDLE Assassin, BOTTOM RIGHT EMPTY. The single attached contact board contains the game's actual Warrior and Mage static slim stick-character silhouettes in its top row (faceless simple dark charcoal head/body, stylized gear; preserve same graphic identity, NO human anatomy, anime faces, detailed muscles, realistic facial features, bulky full armor or redesign of the head). The contact board's lower row contains exact existing Rank-I T2-equipment icon silhouettes in this order: Warrior sword, Archer bow, Wizard wand, Brawler glove/gauntlet, Assassin dagger. Ignore all reference-board labels and board background in the output. Match these specific existing shapes/material/color/readable silhouettes, not generic new weapons. Warrior: helmet/white plume and subdued deep crimson cloth, golden trim, short metallic purple-silver broad sword with gold hilt. Archer: slim faceless hood or simple dark small head, subdued forest green accent, one curved warm wooden bow silhouette. Wizard: faceless dark head with blue hood/cloth and restrained violet/cool indigo, one short dark rod/wand with circular purple crystal cap and metal ring per exact icon. Brawler: same body/head proportions, unobtrusive dark plum/gray clothing accent; one prominent angular segmented purple/dark steel gauntlet with pale knuckle plates per reference, not huge muscular body. Assassin: slim faceless dark charcoal head/body, quiet black/gray-plum hood or collar, one exact broad angular silver/dark-purple dagger with dark grip and muted burgundy/gold accents. Treat all five as decorative profession identities for the current text-only Rank-I class-choice buttons, not new skins/armor, UI buttons, gameplay model or character cards. Cohesive premium dark-fantasy hand-painted sharp selective edges and restrained rim accents, smooth broad paint planes, clear readable icon-size silhouettes, strong value against dark UI. Each character motif occupies about 65–75% of its own cell; all weapons and clothing fully kept inside its designated cell, no overlaps or shared framing, leave sufficient empty transparent padding on every side. No backgrounds, no floor, no props beyond the exact one representative held item each, no scenery, no text, no letters/numbers, no labels, no class symbols or UI, no shields/extra weapons, no effects halo or outer frame, no gridlines. Real transparent alpha, not baked checkerboard. Five distinct portrait motifs and one blank cell only.
```
