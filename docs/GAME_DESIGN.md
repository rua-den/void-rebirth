# VOID REBIRTH — Game design baseline V2

Status: gameplay design remains under review; Phase 00 foundation scope and independent-character ownership were explicitly approved on 2026-12-13. Other proposed mechanics and numerical targets remain unapproved. See [DECISIONS](DECISIONS.md), [ROADMAP](ROADMAP.md) and [feature index](features/INDEX.md).

For the current base, Warrior and Mage are separate characters with independent level/EXP, inventory, equipment, map unlock progress and checkpoint ownership. The owner prefers the possibility of one character changing class later; that preference is deferred and does not authorize a class-switch mechanic or shared progression now. The commercial goal does not add monetization systems to Phase 00.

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

The full loop above is the product direction. The one-playable-area MVP cannot validate a genuine farm-versus-next-area trade-off because the next area is an unplayable placeholder. Its evidence is limited to combat readability, useful gear/level feedback, understandable loss/retry, conquest-to-farm continuity and short-term willingness to replay. An additional playable challenge and longitudinal retention study require separate owner-approved scope; do not add a map to make a review claim pass.

## MVP scope

One playable area; Warrior and Mage; enemy spawning, targeting, movement, HP/damage/death; first conquest of 30 waves with boss; endless farm at stable difficulty; basic loot, inventory, equipment, EXP/leveling; minimal HUD and world map; versioned local save/load of progression. The next area is an unlocked placeholder. The two playable classes use an animated Godot Stickerman rig. Simple enemy and arena art is acceptable. Progression upgrades beyond equipment and level are later scope.

Warrior and Mage must behave observably differently under the same test arena conditions. Exact attack ranges, damage, crowd control, patrol radius, health, movement, casting and class power ratios are balance variables, not hard-coded design decisions. Warrior melee / Mage ranged are the starting identities; AoE, survival differences and later class identities are hypotheses.

Before the affected features are READY, resolve the following existing-loop gaps through the decision register: a legal recovery path when first conquest fails (D02/D03/D06); inventory turnover after capacity is reached (D14); level/equipment benefits, current-HP changes and combat semantics (D09/D10/D15); D07 durability/checkpoint rules beyond the approved independent-character ownership slice; and background/pause/suspend behavior without unapproved offline rewards (D16). These remaining mechanics are pending decisions.

## Experience and balance validation

A debug short-run scenario (proposed five waves or smaller) may speed iteration but must not replace the canonical 30-wave conquest test. Measure time to first meaningful reward, time to first equipment upgrade, wave and boss outcomes, death frequency, kills/minute, rewards/minute and class-specific time to clear. Define the first 30-minute experience and numerical balance targets in D08 before calling MVP balanced. Use fixed fixtures for regressions and multiple seeds for exploratory balance. Test whether a player can explain an equipment or farm/advance choice; headless tests alone do not establish fun.

Run small manual observation sessions when Warrior/Mage combat is available and again when equipment is available, using feature-local debug views. Ask whether the player can identify targets and damage, explain a death, describe how a gear/level change affected combat, and choose a different supported approach on retry. For this MVP, the farm/advance question is conceptual feedback only. Record participants, build, scenario, observed behavior and limitations; define pass/fail thresholds with the owner under D08. Do not report retention, class balance or fun as verified from a seeded completion test. The wave-30 boss needs an approved behavior/readability fixture; a stat-only boss remains an option, not an implicit default.

Art direction uses silhouette-first 2D, clear telegraphs, limited effects, high contrast, and a readable HUD. Validate the 1080p/60 FPS target on the Windows laptop (RTX A1000 Mobile 4 GB VRAM, 32 GB RAM). Scale effects during profiling within the approved combat fixture.

## Stickerman rig and framing

The owner approved a larger on-screen Stickerman silhouette and a shared articulated 2D rig drawn in Godot on 2026-12-13. Warrior and Mage share the body hierarchy through the head, hips, shoulders, elbows, wrists, knees, and feet. Class gear mounts at stable points on the rig. Warrior has a sword and helmet with gold accents. Mage has a hood and crystal staff with blue accents.

The rig plays Idle and Run from the actor's live state, Warrior Attack on a resolved melee attack, and Mage Cast on a resolved cast. The rig preview also exposes Dash as a pose for animation review. Run and combat cues come from simulation snapshots and events. The rig anchors to the actor's world position at its feet. Presentation size leaves simulation radii, reach, timing, and movement rules under the existing gameplay contracts.

Aim for roughly 90–105 visible pixels from head to feet in a neutral pose at the default 1920 × 1080 arena view. Inspect both classes in the live arena and check that their silhouettes, weapons, health bars, and attack or cast poses read clearly during play. Record reference captures and the build in the [character wiki](wiki/characters.md) and [development log](wiki/development-log.md). [F14 acceptance](features/F14-hud-selection.md#acceptance-criteria)

## Later scope / non-goals

Brawler, Marksman, Assassin; class evolution, equipment upgrades, wings, rebirth/reset, additional maps, offline rewards, action mode. Exact evolution rules, offline progression, economy and monetization require owner approval. No 3D, open world traversal, multiplayer/networking, production monetization or action mode implementation in MVP. No auto-equip, auto-respawn or offline rewards until a corresponding policy is approved.
