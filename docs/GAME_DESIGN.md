# VOID REBIRTH — Game design baseline V2

Status (2026-12-15): V1 Foundation integrated at `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`. Existing behavior follows [delegated decisions](decisions/DELEGATED-2026-12-13.md) and current source. Fixture numbers are not final balance; public V1.0 release HOLD. New mechanics and numerical changes require separate approval. [DECISIONS](DECISIONS.md) · [ROADMAP](ROADMAP.md) · [feature index](features/INDEX.md) · [acceptance ledger](MVP_ACCEPTANCE.md).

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

Select class and area -> auto combat -> earn rewards -> equip gear / gain levels -> defeat boss -> unlock next area -> choose farm or advance. Death interrupts combat. Conquest and farm are distinct run states. The implemented death recovery, wave completion, boss retry, farming and reward delivery rules follow delegated D01–D06. The next area is currently a non-playable placeholder.

Player choices proposed for validation: choose gear, change between unlocked areas at a safe boundary, and weigh farm versus progression. No skill tree, randomized affix system or automation policy beyond the MVP decisions is implied.

The full loop above is the product direction. The one-playable-area MVP cannot validate a genuine farm-versus-next-area trade-off because the next area is an unplayable placeholder. Its evidence is limited to combat readability, useful gear/level feedback, understandable loss/retry, conquest-to-farm continuity and short-term willingness to replay. An additional playable challenge and longitudinal retention study require separate owner-approved scope; do not add a map to make a review claim pass.

## MVP scope

One playable area; Warrior and Mage; enemy spawning, targeting, movement, HP/damage/death; first conquest of 30 waves with boss; endless farm at stable difficulty; basic loot, inventory, equipment, EXP/leveling; minimal HUD and world map; versioned local save/load of progression. The next area is an unlocked placeholder. The two playable classes use an animated Godot Stickerman rig. Simple enemy and arena art is acceptable. Progression upgrades beyond equipment and level are later scope.

Warrior and Mage must behave observably differently under the same test arena conditions. Exact attack ranges, damage, crowd control, patrol radius, health, movement, casting and class power ratios are balance variables, not hard-coded design decisions. Warrior melee / Mage ranged are the starting identities; AoE, survival differences and later class identities are hypotheses.

The integrated recovery, inventory turnover, stat reconciliation, persistence and lifecycle rules follow delegated D02/D03/D06/D07/D09/D10/D14/D15/D16. Full acceptance and tuning remain separate. Current content has two independent characters, nine templates over three tiers, weapon/armor/trinket slots and a 24-item pack. Evolution, Smith, additional classes/maps and manual combat are not implemented gameplay.

## Experience and balance validation

A debug short-run scenario (proposed five waves or smaller) may speed iteration but must not replace the canonical 30-wave conquest test. Measure time to first meaningful reward, time to first equipment upgrade, wave and boss outcomes, death frequency, kills/minute, rewards/minute and class-specific time to clear. Define the first 30-minute experience and numerical balance targets in D08 before calling MVP balanced. Use fixed fixtures for regressions and multiple seeds for exploratory balance. Test whether a player can explain an equipment or farm/advance choice; headless tests alone do not establish fun.

Run small manual observation sessions when Warrior/Mage combat is available and again when equipment is available, using feature-local debug views. Ask whether the player can identify targets and damage, explain a death, describe how a gear/level change affected combat, and choose a different supported approach on retry. For this MVP, the farm/advance question is conceptual feedback only. Record participants, build, scenario, observed behavior and limitations; define pass/fail thresholds with the owner under D08. Do not report retention, class balance or fun as verified from a seeded completion test. The wave-30 boss needs an approved behavior/readability fixture; a stat-only boss remains an option, not an implicit default.

Art direction uses silhouette-first 2D, clear telegraphs, limited effects, high contrast, and a readable HUD. Validate the 1080p/60 FPS target on the Windows laptop (RTX A1000 Mobile 4 GB VRAM, 32 GB RAM). Scale effects during profiling within the approved combat fixture.

## Stickerman rig and framing

The shared articulated stickman direction was approved on 2026-12-13. The integrated live body now uses the later locked graphite rig and promoted runtime motion library (15 bones, 17 mounts, 39 clips + two drills). Warrior and Mage retain distinct sword and casting staff silhouettes. Gear appearance derives from committed template IDs. See [character lock](visual/CHARACTER_BASE_LOCK.md) and [presentation bridge](visual/PRESENTATION_BRIDGE.md); old sprite captures are historical.

The rig plays Idle and Run from the actor's live state, Warrior Attack on a resolved melee attack, and Mage Cast on a resolved cast. The rig preview also exposes Dash as a pose for animation review. Run and combat cues come from simulation snapshots and events. The rig anchors to the actor's world position at its feet. Presentation size leaves simulation radii, reach, timing, and movement rules under the existing gameplay contracts.

Aim for roughly 90–105 visible pixels from head to feet in a neutral pose at the default 1920 × 1080 arena view. Inspect both classes in the live arena and check that their silhouettes, weapons, health bars, and attack or cast poses read clearly during play. Record reference captures and the build in the [character wiki](wiki/characters.md) and [development log](wiki/development-log.md). [F14 acceptance](features/F14-hud-selection.md#acceptance-criteria)

## Later scope / non-goals

Brawler, Marksman, Assassin; class evolution, equipment upgrades, wings, rebirth/reset, additional maps, offline rewards, action mode. Exact evolution rules, offline progression, economy and monetization require owner approval. No 3D, open world traversal, multiplayer/networking, production monetization or action mode implementation in MVP. No auto-equip, auto-respawn or offline rewards until a corresponding policy is approved.
