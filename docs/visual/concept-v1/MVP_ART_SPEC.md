# MVP visual specification — DRAFT

## Enemy art / V04

Use existing IDs and authoritative snapshots/events. The following pose vocabulary is a presentation requirement; no animation is allowed to drive damage or state transitions.

| Enemy | Wave | Visual silhouette | Pose and VFX language |
|---|---:|---|---|
| grunt | 1 | Upright narrow charcoal stickman, red eyes/scarf, simple blade | Biped run, compact swing, brief impact recoil, collapse |
| swarmer | 4 | Small low angular crawler, red eye, hunched body | Fast scuttle, short lunge pose, small impact, crumple |
| brute | 8 | Broad heavy silhouette, asymmetrical stone armor, red accent | Heavy stride, slower-looking windup/recovery, heavy recoil, fall |
| hollow_warden | 30 | Large angular void armor, purple crystal core, dark cape | Heavy chase and melee, clear boss HUD; red enrage tint and flash on event, fall on death |

Use the existing simulation radii and exact attack cadence; illustrated relative scales are not numeric authorities. Boss radius 40 in D04 fixture; enrage exactly once at <=50% HP, switches existing interval/speed and spawns four existing swarmers. Do not create AoE, extra attacks, spawn-at-entry adds, new collision, hitstop or status effects. Keep visual effects behind health bars and read damage only from resolved hits. Separate enemy body, gear, shadow, optional damage flash, and death effect. Bind animations to actor identity/generation; death cannot resurrect stale actors. Enemy asset scale is relative to player rig, verified at actual arena resolution. No reliance on a concept sheet as a sprite.

## Items / V02, V10

There are exactly three MVP slots, three authored tiers and nine existing fixture templates. Do not add rarity, currency, affixes, sockets, upgrades, class restrictions, crafting, or ground loot. Visual tiers suggested: 1 worn brown/steel, 2 refined iron plus ember, 3 blackened purple void crystal. Use tier numbers and material silhouettes, not color alone.

| Tier | Weapon | Armor | Trinket |
|---|---|---|---|
| 1 | rusted_blade — chipped iron blade, worn grip | patched_hide — stitched leather, rough silhouette | bone_charm — fang on cord |
| 2 | iron_falchion — broad refined iron blade | ironbound_mail — steel plates over leather | ember_sigil — warm orange rune pendant |
| 3 | warden_edge — jagged crystal blade, violet edges | hollow_plate — dark faceted plate, violet core | void_shard — luminous purple shard pendant |

For each template, author a readable icon (transparent background, consistent padding and perspective), and a modular equipped visual if applicable. Weapon appearance must be class-aware: both classes can equip any item in the MVP; do not replace the Mage's readable casting silhouette with an unintended melee behavior. A class-specific presentation mapping may keep the Mage staff silhouette and map item tier/material to staff decoration; this is proposed art direction only. Armor/gear mount to stable rig anchors; trinket may be represented in UI and small visible accessory. Item identity and stats always come from actual inventory/equipment state. No invented stats or rewards. Use D09/D08 and current fixture files for mechanics. Render all nine icons at actual inventory size and demonstrate equipment changes on Warrior and Mage without altering stats beyond existing equipment rules.

## Area / V05, V11

| Area ID | Availability | Visual direction |
|---|---|---|
| area_01 | Playable: 30-wave conquest, boss, stable endless farm | Ashen Forest visual proposal: open stone arena, faint void fissures, peripheral dark ruins, red foliage, purple crystals, warm lanterns, violet fog beyond combat |
| area_02 | Locked until first conquest; then unlocked Coming Soon, Start disabled | Greyed ruins/portal thumbnail; no playable encounter or promised name |

Arena is a top-down slightly angled flat playing surface. Preserve exact domain bounds, edge spawn locations, feet anchors and center. The concept's surrounding ruins/stone rim must be decorative outside the play space, not blocking spawn or traversal. Use layered background scenery, muted tileable floor, static decor, props at edges, separate shadows/lighting, and independent actors/VFX/HUD. Preserve strong luminance contrast with black characters; foliage and fog never hide attacks. No baked actors, menus, or labels. Verify edge readability, center clarity, both class play styles, wave 30 and farm. World selection uses actual lock/completion state and does not allow Start for area_02. No second playable arena.

## Animation lock and integration

Existing simulation events and snapshots are authoritative. Art keyframes are design intent, not exact timing. Reuse current rig hierarchy and feet origin. Lock facing, pose silhouettes, gear attachment transforms, layering and palette after owner review. Preview Idle, Run, Warrior Attack, Mage Cast, Hit, Death; Dash is preview-only unless separately approved. Enrage, death and hit visuals use actual state/resolved events. No visual-to-domain writes or new random draws in simulation. Do not use concept sheets as static substitutes for playable movement. Coordinate with V00–V05, V09–V11, V13 and V15; orchestrator owns shared composition. Record PNG provenance, original filenames and checksums on import. Run tests and capture actual game only during separately authorized implementation.
