# Warrior Tier II equipped Stickman — dark fantasy armor source R01

Owner direction: retain dark fantasy volumetric Stickman, preserve shared 15-bone/17-mount animation and gameplay contract. Tier II equipment, not Rank II advancement. One source-only ImageGen call; no renderer, combat, equipment definition, or default body change.

Source: original PNG, 1448 × 1086 RGBA, 864075 bytes, SHA-256 `c5fa03cf32261b241679496d1434ea5b78de021903c1ab26eb2e3b47cdf2a8d6`. Generated against historical bare-rig capture, historical Brawler full wardrobe fit (not Warrior), current Tier II chest icon. All reference paths are available at runtime baseline `5e67177c1b58232b9446be2e445285ce2522a6de`:
- docs/visual/reviews/equipment-v081/sheets/idle-right-bare-0.000.png
- docs/visual/reviews/tier-art-20261222-baseline/boards/wardrobe-native.webp
- assets/characters/equipment/w2_tier/gear_shared_t2_chest_r05_icon.png

Concept review: GO for source archive; painted steel has readable shoulder, chest, waist and boots; overall retains simple round blank face and dark limbs. Twelve major alpha components are distinct at alpha >=32 and >=128. First component is assembled guide only, never a runtime sprite. Source grid is approximate, not exact; component extraction must use documented bounding boxes, not equal-cell cropping. Helmet appears to contain baked dark face insert; treat helmet cutout/pivot/underlay as HOLD pending selective fit. Shoulder/chest overlaps, alpha specks, near/far layering, scale, articulated grip/soles and partial gear removal require review. No native Godot capture at current Warrior full Tier II, runtime integration or performance test was performed in this art-only step.

Candidate next stage: preserve stock naked body, unchanged equipment slots and exact weapon transforms. Use real Warrior full T2 vs no-gear control, both facings, 720p/1080p and idle/run/contact/unequip; fit 11 pieces onto existing mounts (head, chest, waist, paired shoulders, forearms, thighs, boots). Shoulders belong to chest slot; jewelry stays icon only. Preserve game source and all current assets until a candidate meets the visual and native regression gate.
