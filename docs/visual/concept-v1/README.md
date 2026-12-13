# Visual concept reference pack V1

Status: DRAFT / OWNER REVIEW. Art-only branch; no gameplay implementation or mechanics approvals. Base at branch creation: b6f416f5e9aa31d82505ac6656f99f7299fb5b84.

## Scope and source hierarchy

Read [agent instructions](../../../AGENTS.md), [game design](../../GAME_DESIGN.md), [visual overhaul](../../VISUAL_UX_OVERHAUL.md), [delegated fixtures](../../decisions/DELEGATED-2026-12-13.md), [characters](../../wiki/characters.md), [enemies](../../wiki/enemies.md), and F01/F04/F05/F06/F07/F08/F10/F11/F14 before implementing. Owner-supplied original images remain the higher-priority visual source; generated art is an original proposal, not owner approval or runtime evidence. Verify actual repository content IDs before mapping. Do not introduce new mechanics from text or imagery.

The original PNG pack is generated in the conversation but its binary transfer to GitHub is pending. The expected destination is `docs/visual/concept-v1/images/`. Do not claim files exist or approve art before importing and verifying the originals. The accompanying ZIP is the source of exact PNGs. No generated image is an executable rig or animation.

## Player references

| Reference filename | Subject | Scope |
|---|---|---|
| 00-main-stickman.png | Common articulated body, proportions, anchors and poses | Base proposal |
| 01-class-evolution-overview.png | Six visual lanes | Future proposals, not canonical roster |
| 02-warrior.png | Warrior → Vanguard → Void Warden | Warrior MVP; evolutions exploratory |
| 03-mage.png | Mage → Arcanist → Void Oracle | Mage MVP; evolutions exploratory |
| 04-rogue.png | Rogue → Shadowblade → Rift Reaper | Future exploration; reconcile with Assassin |
| 05-ranger.png | Ranger → Hunter → Star Strider | Future exploration; reconcile with Marksman |
| 06-cleric.png | Cleric → Templar → Dawn Saint | Unapproved future exploration |
| 07-mechanist.png | Mechanist → Artificer → Rift Engineer | Unapproved future exploration |

Existing design explicitly proposes Brawler, Marksman and Assassin later; the six generated lanes are not a replacement for that roster. Brawler is not covered by this pack; evolution count and names are unapproved. The Warrior final form name must not be confused with the Hollow Warden boss. Keep dark round head, thick segmented limbs, visible eyes, bent-knee pose, stable feet origin, consistent shoulder/elbow/wrist/hip/knee/foot anchors. Neutral visible height target 90–105 px at 1920×1080. Warrior reads through wide stance and gold sword; Mage through narrow stance, pointed hood, blue staff orb. Reuse existing rig and class-aware animation. Do not apply the art's illustrative scale, attachments, or equipment as gameplay stats.

## Enemy, item and area references

Three alternative composite boards are illustrative, not three separate game systems. Inspect the images individually. The principal design is the four existing enemies, all nine fixture items and one playable arena; alternate visual variants are not approved replacements.

| Reference filename | Subject |
|---|---|
| 08-mvp-enemy-item-map-a.png | Primary composite, enemy poses, item tiers, Ashen Forest, props, world selection |
| 09-mvp-enemy-item-map-b.png | Alternate composite, comparative poses and equipment |
| 10-mvp-enemy-item-map-c.png | Alternate composite, broader visual composition |

See [MVP art specification](MVP_ART_SPEC.md) for authoritative interpretation of the visual concepts. In particular, Hollow Warden summons four Swarmers at 50% HP once, not at initial spawn; no new area damage. The drawn rim ruins are scenery, not arena walls/collision. Area_02 remains unplayable. No class restrictions are added to the equipment catalog.

## Acceptance gate

1. Import originals into images/; verify SHA-256 manifest from the ZIP. Owner reviews originals and selects variants.
2. Reconcile all concept labels against approved design and runtime IDs. Preserve existing domain, save, wave, loot, item tiers, balance, target, movement, timing and hitbox contracts.
3. Build actual modular 2D runtime assets, not screenshots as characters/background-with-HUD. Separate visual layer and resolved combat events.
4. Capture normal game launch, both classes, enemy locomotion/attack/hit/death, boss enrage, equipment changes, area select and arena at 1920×1080 and 1280×720. Record continuous gameplay, test real controls, replay/regression and target-device frame measurements.
5. Record actual commit, commands, exit codes and owner visual sign-off before marking any V feature VERIFIED. No implementation or tests are claimed by this branch.

No changes to main. No approval to implement additional classes, evolution mechanics, new maps or rarity systems. Generated concepts remain review-only until owner accepts them.
