# Architecture proposal V2

Status: REVIEW DRAFT. Godot 4 / typed GDScript. Pin exact engine version, renderer and test runner via D11 before bootstrap. This describes proposed boundaries, not implemented APIs.

## Dependency direction and responsibilities

- **Content:** authored Godot Resources, stable IDs, validation. Treat definitions as read-only during simulation. Runtime instances have distinct state; do not mutate shared Resource data.
- **Domain:** combat/HP/stats/death, targeting and movement rules, wave/farm state, reward eligibility, inventory, progression. Domain owns authoritative gameplay state; no scene tree, frame rendering, input, file I/O or global mutable singleton dependencies in pure rule tests.
- **Application:** composes systems, advances the simulation clock, routes commands and domain events, selects areas and orchestrates run lifecycle. Keep composition simple and explicit; no generic event bus or DI framework required.
- **Controllers:** idle Warrior/Mage produce intentions through the same application command boundary that a future manual controller could use. Do not implement manual mode now.
- **Presentation:** Godot scenes, animations, VFX, HUD, audio. Observe snapshots/events and send intents; never independently award loot, modify HP, unlock areas or decide wave success.
- **Persistence:** versioned local save DTO mapping and storage. Application owns checkpoint timing. Validate before replacing live state; no client clock dependence for any future competitive economy.

Dependencies point inward: presentation/controllers/persistence adapters -> application -> domain and content contracts. Domain must not import adapters. Content loading may occur in application; inject validated definition data. Avoid an ECS, network architecture, generic plugin system, or custom deterministic physics framework until a demonstrated need.

## Minimum contract surfaces (proposed; freeze in F01)

| Surface | Required responsibilities |
|---|---|
| Definition | ClassId, EnemyId, ItemId, AreaId; uniqueness, schema validation, missing-reference failures. |
| Runtime | Actor/target instance ID, HP/max HP, position, cooldown and run/attempt/wave identifiers. Runtime state never aliases definitions. |
| Command | Move/Attack/Cast intent, actor/target ID, simulation step; validate target/range/cooldown. |
| Simulation step | Explicit timestep, stable event processing order, bounded updates; input/AI decisions before resolution and presentation observes results afterward. Exact simultaneous-death ordering via D03. |
| Event | EnemyDied, PlayerDied, WaveCompleted, BossDefeated, RewardGranted, AreaUnlocked; stable entitlement/event identity and idempotent consumers. Names illustrative until contract freeze. |
| Progression | Inventory transaction result, equipment modifiers, EXP/level, unlocked area, safe checkpoint snapshot. |
| Randomness | Seeded, explicitly owned streams for test fixtures; isolate reward RNG from presentation. Capture seed and step/inputs in test evidence. |
| Save | Version, profile/class ownership, committed progression and checkpoint; malformed/unsupported data policy and atomic storage (D07). |

Damage/loot/unlock mutations have one authoritative owner. Event delivery can be repeated, but economic mutations must not duplicate. Use stable run/attempt/spawn identity and define legitimate retry entitlement separately. Death, final kill, rewards, checkpoint writes and area unlock must have explicit ordering and recovery tests. Fixed step and seeded RNG support reproducibility on pinned environment; do not promise bit-exact cross-platform physics or replay until proven.

## Proposed layout and ownership

    game/domain/{combat,stats,waves,rewards,inventory,progression}/
    game/application/
    game/controllers/idle/
    game/presentation/{arena,debug,hud,world_map}/
    game/persistence/
    game/content/
    assets/
    tests/{unit,integration,scenarios,fixtures}/
    tools/
    docs/{features,contracts,adr}/

Use only directories needed by actual work; this is not an instruction to create empty scaffolding. Individual feature specs own proposed file/subtree paths. Composition root, project.godot, shared contracts, fixtures and CI edits are serialized by Orchestrator; avoid overlapping broad directory ownership. Tests for each feature live under its feature ID. Shared contracts changes require explicit review and dependent retest.

## Gates and evidence

F00 must record reproducible headless import, test and scene-smoke commands for pinned engine. F01 must document contracts with fixtures and dependency rules. Every feature has relevant unit/integration/regression cases and an explicit no-render test where applicable; full conquest/farm and save roundtrip at F15. Capture base/head SHA, commands, exit status, environment, seed/fixture and logs. Establish performance observations during F04/F05/F06/F07, not only F16; F16 verifies approved budgets and balance against repeatable scenarios. Proposed target is 1080p/60 FPS on target Windows laptop; no benchmark exists yet. Save atomically with versioning, previous-valid-save recovery policy, and failure handling. No networking or anti-cheat infrastructure in MVP.
