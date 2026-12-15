# V1.0.1 — Skill, item and weapon art plan

Status: recommendation, not production asset authorization. The goal is functional, sharp, readable 2D gameplay on Godot Compatibility renderer, with the locked stickman body and gear-driven silhouette progression. Do not create static artwork as a substitute for working gameplay. See [character lock](../visual/CHARACTER_BASE_LOCK.md) and [presentation bridge](../visual/PRESENTATION_BRIDGE.md).

The [W0 asset and animation lock](ASSET_ANIMATION_LOCK.md) now owns PNG, registration, manifest, mount, motion/timing and pilot acceptance contracts. This earlier plan remains the production sequence; exact new cell registrations still need Godot validation.

## Distinct deliverables
| Asset type | Depends on | Runtime use |
|---|---|---|
| Item/weapon icon | stable template visual key, family, quality/tier policy | inventory, loot, equip, stash; consistent silhouette at UI size |
| Equip sprite/atlas piece | slot, mount, grip, pose, layer, mirror and quality presentation contract | weapon/armor visible on actual stickman rig; ring/necklace may be icon-first where too small |
| Weapon motion | family/action profile, wind-up/impact/recovery/cancel, locked rig | action animation driven by authoritative cue; no damage from animation |
| Skill icon | stable skill and evolution IDs, actual effect role | skills/loadout/hotbar |
| Skill VFX / projectile atlas | authoritative targeting, area, release/impact/travel, cue timing | real cast, travel, contact, buff telegraph; not hit detection |
| UI/menu art | separate later visual scope | no menu redesign required for core validation |

## Order
1. Now: draft visual-key manifest/mount sheet and one small fit prototype, not mass image generation. Map all eight slots to existing reviewed rig anchors; document missing anchors as proposed extension, never silently change locked body/motion. Agree hand armor vs Brawler glove weapon layering and paired item attachments. 
2. W1/W2: use placeholders and existing stock art for normal combat; pilot a Tier 1 Sword and Wand plus one seven-slot non-weapon kit, test icon and sprite overlay in real Godot at normal camera. Then complete 5 Base trial families (Slingshot, Gloves, Dagger also). Bronze/Silver can share base geometry and controlled material/accent variants where readable; distinct silhouettes by family, not merely palette swaps.
3. W3: once weapon/action/skill IDs and behavior freeze, author remaining ten weapon families and class skills. Generate icons and actual runtime atlases as separate assets; skill icons should reflect mechanic, VFX should match authoritative area/timing. Do not paint a different character per item roll. No final asset count until catalog and skills frozen.
4. W4: promote reviewed atlases and fit-tested overlays, then visual polish. No generated images or visual-only playback treated as combat evidence.

## Manifest draft (proposal)
```text
visual_key -> icon_asset, sprite/atlas_asset + cell/frame metadata,
              mount(s), pivot, local scale, layer, mirror_policy,
              family_pose_key, motion_cue_map, fallback_key
skill_visual_key -> icon_asset, cast/release/travel/impact/buff cue assets,
                    lifetime policy, size/anchor from projection
```
Atlas format/size and pivot coordinates chosen from measured runtime scale, not from concept-art canvas. Transparent PNG source, clean alpha, consistent canvas/padding, edge extrusion where needed, stable UV/regions and deterministic import settings. Do not add huge textures, per-frame node allocation, unbounded particles or production-lab dependencies to exported runtime. Batch/pool presentation; keep opt-in atlas flags independent until qualification. Avoid unnecessary per-item runtime texture duplication from random stat rolls.

## Acceptance
- Test equipment toggles in all slots on locked body; neutral/move/attack/cast poses, both directions, no detached grip, clipping, eye occlusion or foot drift. Gloves armor and weapon fit together. Same item family/quality key in inventory and world.
- Test actual sprite/animation/VFX cues from authoritative combat traces: no hit or death before impact, projectile travel and impact match domain, cancel/interrupt clears only correct action cues, speed variants don't desync.
- Evidence from real normal-launch Godot screenshots/video, matched combat event trace, 1080p/720p readability, exact build and native performance where required. A concept sheet alone is insufficient.
- Asset licensing/source/provenance, manifest validation and export allowlist; no dependency on lab/tool assets at runtime. Keep a small approved pilot before batching production assets.
