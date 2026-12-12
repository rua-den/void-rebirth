# VOID REBIRTH — Game design baseline
Status: DRAFT FOR REVIEW. No implementation authorized until owner approves feature breakdown.
## Product
Godot 4, GDScript, 2D dark fantasy stickman idle RPG, with a future action mode. Target sessions around 30 minutes. Prioritize readable combat, meaningful loot and progression over visual complexity. Inspirations: MU Online progression and Smith Legend-style arena; do not copy assets or proprietary content.
## Agreed gameplay
Top-down slightly angled flat arena without walls. Enemies spawn at edges and approach player; spawn directions may vary by map. Warrior patrols within a limited radius around center, approaches targets and chains nearby targets without returning after each kill. Mage stays near center and casts. Death occurs when HP reaches zero, not when enemy count reaches a threshold.
World map is a selection screen, not traversable terrain. First conquest of an area consists of 30 waves with boss at wave 30; victory unlocks next area. Player may remain farming indefinitely at stable difficulty or select next unlocked area. Default is stay when idle.
## MVP
One playable area, Warrior and Mage, enemy spawning, combat, 30-wave conquest, boss, endless farm, basic loot and equipment loop, minimal HUD and world map. Represent next area unlock without requiring a second playable area. Use placeholder art where needed.
## Later scope
Brawler, Marksman, Assassin; five evolution forms per class as a proposed direction, equipment upgrades, wings, rebirth/reset, additional maps, future action mode. Offline progression, automatic respawn policy, repeat boss behavior, economy, monetization and exact stat curves require owner approval; do not assume.
## Core loop
Select class and area -> auto combat -> earn rewards -> equip/upgrade -> defeat boss -> unlock next area -> choose farm or advance. Death interrupts combat; recovery rules TBD. Maintain clear distinction between first conquest and endless farm.
## Acceptance direction
A player can observe distinct Warrior/Mage behavior, take damage and die, complete 30 waves and boss, unlock next area once, and remain farming without automatic difficulty escalation. Loot and equipment changes must be observable and persist if save is included. Numerical balance targets are proposals until reviewed.
## Non-goals
No 3D, open world traversal, multiplayer, production monetization or action mode implementation in MVP. Do not start coding from this draft.
