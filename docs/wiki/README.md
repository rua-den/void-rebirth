# Void Rebirth Wiki

Void Rebirth is a 2D Stickerman idle-combat RPG. Pick a Warrior who pursues targets or a Mage who casts from the center. Watch them fight automatically, then use loot and equipment to prepare for harder waves. The flat arena and simple silhouettes keep the two classes and enemy types readable.

![Mage holding the arena center with regular enemies approaching from several directions](media/46b33bf/arena-enemies.png)

*In-game capture from wave 8 in the first conquest prototype.*

The first area is a 30-wave conquest that ends with the Hollow Warden. Clearing it unlocks the next-area placeholder and leads into endless farm in the same arena. Warrior and Mage each have their own levels, equipment, inventory, and conquest progress.

- [Characters](characters.md) describes the two playable classes and their visual designs.
- [Enemies](enemies.md) documents the first area's enemies and boss.
- [Development log](development-log.md) tracks changes by build and links to the implementation evidence.
- [MVP acceptance checklist](../decisions/DELEGATED-2026-12-13.md#mvp-playable-definition-morning-acceptance) defines the intended player flow.

## Updating the wiki

Add a dated entry to the development log for each build that changes how a class, enemy, or player flow looks or plays. Record its tag or commit, link the relevant spec or decision, and update the affected wiki page. Store fresh in-game PNGs under `media/<build-id>/`. Keep old captures linked from their original log entry so visual changes can be compared across builds.
