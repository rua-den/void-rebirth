# Void Rebirth Wiki

**Development checkpoint — 2026-12-15:** V1 Foundation merged at `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`, [CI](https://github.com/rua-den/void-rebirth/actions/runs/49465088821) PASS. [Roadmap](../ROADMAP.md) · [architecture](../ARCHITECTURE.md) · [release status](../MVP_ACCEPTANCE.md). Early sprite captures below are historical, not the current live rig.

Void Rebirth is a 2D Stickerman idle-combat RPG. Pick a Warrior who pursues targets or a Mage who casts from the center. Watch them fight automatically, then use loot and equipment to prepare for harder waves. The flat arena and simple silhouettes keep the two classes and enemy types readable.

![Stickerman Warrior among Grunts, Swarmers, and a Brute in the wave-8 arena](media/e272450/arena-enemies.png)

*Godot viewport capture from wave 8, with the original Stickerman sprites.*

The first area is a 30-wave conquest that ends with the Hollow Warden. Clearing it unlocks the next-area placeholder and leads into endless farm in the same arena. Warrior and Mage each have their own levels, equipment, inventory, and conquest progress.

- [Characters](characters.md) describes the two playable classes and their visual designs.
- [Enemies](enemies.md) documents the first area's enemies and boss.
- [Development log](development-log.md) tracks changes by build and links to the implementation evidence.
- [MVP acceptance checklist](../decisions/DELEGATED-2026-12-13.md#mvp-playable-definition-morning-acceptance) defines the intended player flow.

## Updating the wiki

Add a dated entry to the development log for each build that changes how a class, enemy, or player flow looks or plays. Record its tag or commit, link the relevant spec or decision, and update the affected wiki page. Store fresh in-game PNGs under `media/<build-id>/`. Keep old captures linked from their original log entry so visual changes can be compared across builds.
