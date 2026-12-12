# VOID REBIRTH — Game design baseline V2

Status: REVIEW DRAFT. This revision updates documentation only. The agreed baseline is preserved; proposed decisions and numerical targets are not approved. Owner approval of the relevant feature and decision IDs is required before implementation. See [DECISIONS](DECISIONS.md), [ROADMAP](ROADMAP.md) and [feature index](features/INDEX.md).

## Product and identity

Godot 4, GDScript, 2D dark fantasy stickman idle RPG, with a possible future action mode. Target play sessions around 30 minutes (design target, not a measured duration). Prioritize readable combat, meaningful loot and progression over visual complexity. MU Online progression and Smith Legend-style arena are inspirations, not sources of assets, proprietary content or rules to copy.

Three proposed design pillars:
1. **Watchable combat:** class identity comes from decisions and attack behavior, not merely stat multipliers.
2. **Meaningful progression:** rewards make a visible difference; equipment should eventually offer trade-offs rather than a single strictly larger number.
3. **Player-directed advancement:** conquer an area, then choose safe farming or the next challenge. Do not force transition or secretly escalate farm difficulty.

Long-term identity hypothesis: character evolution changes silhouette, animation, effects and eventually combat behavior. Five evolution forms per class are a proposal, not a locked count, and none are required in MVP. Validate the core loop first.

## Agreed gameplay baseline

- Top-down, slightly angled, flat arena without walls. Enemies spawn at the edges and approach the player; spawn directions may vary by map.
- Warrior patrols within a limited radius around center, approaches targets and chains nearby targets without returning after every kill. Mage stays near center and casts. Death is HP reaching zero, never enemy count.
- World map is a selection screen, not traversable terrain. First conquest of an area has 30 waves, boss at wave 30. Victory unlocks next area once. Player may remain farming indefinitely at stable difficulty or select an unlocked area; stay by default.
- Idle decisions drive combat; future action input should use the same combat and progression rules.

## Core loop

Select class and area -> auto combat -> earn rewards -> equip gear / gain levels -> defeat boss -> unlock next area -> choose farm or advance. Death interrupts combat. Conquest and farm are distinct run states. The rules for death recovery, wave completion, boss retry, farming and reward delivery are unresolved; see D01–D06.

Player choices proposed for validation: choose gear, change between unlocked areas at a safe boundary, and weigh farm versus progression. No skill tree, randomized affix system or automation policy beyond the MVP decisions is implied.

## MVP scope

One playable area; Warrior and Mage; enemy spawning, targeting, movement, HP/damage/death; first conquest of 30 waves with boss; endless farm at stable difficulty; basic loot, inventory, equipment, EXP/leveling; minimal HUD and world map; versioned local save/load of progression. Next area is an unlocked placeholder, not playable content. Placeholder art is acceptable. Upgrade systems beyond equip/level are later scope. Persistence scope is a proposed clarification (D07) to reconcile the original optional wording with F13.

Warrior and Mage must behave observably differently under the same test arena conditions. Exact attack ranges, damage, crowd control, patrol radius, health, movement, casting and class power ratios are balance variables, not hard-coded design decisions. Warrior melee / Mage ranged are the starting identities; AoE, survival differences and later class identities are hypotheses.

## Experience and balance validation

A debug short-run scenario (proposed five waves or smaller) may speed iteration but must not replace the canonical 30-wave conquest test. Measure time to first meaningful reward, time to first equipment upgrade, wave and boss outcomes, death frequency, kills/minute, rewards/minute and class-specific time to clear. Define the first 30-minute experience and numerical balance targets in D08 before calling MVP balanced. Use fixed fixtures for regressions and multiple seeds for exploratory balance. Test whether a player can explain an equipment or farm/advance choice; headless tests alone do not establish fun.

Art direction proposal: silhouette-first 2D, clear telegraphs, limited effects, high contrast, readable HUD. Validate 1080p/60 FPS on the target Windows laptop (RTX A1000 Mobile 4 GB VRAM, 32 GB RAM); this is a proposed target, not measured capability. Scale enemy counts and effects during profiling; no paid tools or complex 3D pipeline required for MVP.

## Later scope / non-goals

Brawler, Marksman, Assassin; class evolution, equipment upgrades, wings, rebirth/reset, additional maps, offline rewards, action mode. Exact evolution rules, offline progression, economy and monetization require owner approval. No 3D, open world traversal, multiplayer/networking, production monetization or action mode implementation in MVP. No auto-equip, auto-respawn or offline rewards until a corresponding policy is approved.
