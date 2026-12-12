# Architecture proposal V2

Status: proposed gameplay boundaries with approved Phase 00 foundation scope. D11 tooling is pinned to Godot 4.7.2 Standard, typed GDScript, Compatibility and GUT 9.7.1. The [owner record](DECISIONS.md#owner-approval--2026-12-13) approves independent-character ownership; the [F01 core plan](contracts/F01-core-v0.md) prepares the initial data boundaries. Proposed gameplay APIs are not implemented by bootstrap.

Keep `CharacterId` separate from authored `ClassId`. Warrior and Mage have independent progression ownership in this base; class/content definitions may be shared read-only. Same-character class switching is a recorded future preference, not a Phase 00 operation or reason to build a migration framework.

## Dependency direction and responsibilities

- **Content:** authored Godot Resources, stable IDs, validation. Treat definitions as read-only during simulation. Runtime instances have distinct state; do not mutate shared Resource data.
- **Domain:** combat/HP/stats/death, targeting and movement rules, wave/farm state, reward eligibility, inventory, progression. Domain owns authoritative gameplay state; no scene tree, frame rendering, input, file I/O or global mutable singleton dependencies in pure rule tests.
- **Application:** composes systems, accepts explicit simulation steps, routes commands and domain events, selects areas and orchestrates run lifecycle. A small Godot clock adapter supplies steps in the game; pure tests supply steps directly. Keep composition simple and explicit; no generic event bus or DI framework required.
- **Controllers:** idle Warrior/Mage produce intentions through the same application command boundary that a future manual controller could use. Do not implement manual mode now.
- **Presentation:** Godot scenes, animations, VFX, HUD, audio. Observe snapshots/events and send intents; never independently award loot, modify HP, unlock areas or decide wave success.
- **Persistence:** versioned local save DTO mapping and storage. Application owns checkpoint timing. Validate before replacing live state; no client clock dependence for any future competitive economy.

Dependencies point inward: presentation/controllers/persistence adapters -> application -> domain and content contracts. Domain must not import adapters. Content loading may occur in application; inject validated definition data. Avoid an ECS, network architecture, generic plugin system, or custom deterministic physics framework until a demonstrated need.

## Contract slices (proposed; freeze before their consumers)

F01 initially delivers only contracts needed by F02–F06. It does not require complete economy, wave or save schemas before first combat. Record each slice's owner, version, approved decision references, consumers and fixture; later additions are reviewed changes to F01-owned shared files, not permission to guess unresolved mechanics.

| Slice | First consumers | Decision gate and minimum deliverable |
|---|---|---|
| First combat | F02–F06 | D11 domain/units/order and applicable D15 combat semantics: content/runtime separation, actor identity, stats, intents, snapshots and explicit step input. |
| Conquest/farm lifecycle | F07–F09 | D01–D05 and applicable D16: run/attempt/wave/cycle identity, active/pending counts, completion/stop and stale-event handling. |
| Rewards and progression | F10–F12 | D02/D06/D07/D09/D10/D14/D15 as applicable: entitlement, inventory results, stat contributions and mutation/commit boundaries. |
| Durable checkpoint | F13 | D07 plus approved reward/run rules: consistent snapshot, commit/recovery and identity retention. F01 requires only the minimum profile/class identity and ownership/data slice; complete save fields and serialization wait until needed. |

The following is an inventory of eventual surfaces, not a requirement to implement every surface in Phase 00. Names are illustrative until the relevant slice is approved.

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

## Runtime authority and lifecycle

- F02 owns the authoritative HP state and final stat calculation entry point. F11 equipment and F12 leveling contribute approved inputs; they do not maintain competing final-stat caches or recalculate HP independently. D09/D10/D15 must settle precedence, rounding, clamps, current-HP reconciliation and same-step mutation rules before those inputs are integrated.
- F03 delivers the minimal application simulation host and command boundary in `game/application/simulation/`, alongside pure targeting/movement/action rules. Controllers submit intents through this host; presentation cannot call damage or reward mutations directly. Unit tests call pure rules/explicit steps without a live scene tree. The clock adapter is the only normal game-loop step source; no controller, timer or animation independently advances combat.
- D11/D15 must identify one authority for positions, collision/range queries and attack delivery. If approved mechanics require Godot physics, isolate the engine-facing adapter and define how its results enter the authoritative step. Do not run a second independent movement simulation in a scene or invent a custom physics engine to satisfy pure tests.
- D16 must settle pause, loss of focus/minimize, suspend/resume and excessive elapsed-time behavior. Bound catch-up and queued work according to the approved policy; do not infer offline rewards or simulate an arbitrarily large backlog. Compare simulation step counts and outcomes as well as rendered FPS.
- Run/attempt identity scopes commands, actors, pending spawns, delayed attacks and event subscriptions. Stop/restart must dispose transient work and reject stale events from the prior generation. A reused scene or node is not sufficient proof that an event belongs to the current run.
- Application owns the consistency boundary between reward effects, consumed entitlements, unlocks and checkpoint snapshots. Atomic file replacement alone does not establish a consistent gameplay transaction. Before F10/F12/F13 integration, document which effects commit together and test interruption between each effect, entitlement update and checkpoint. Outcomes remain conditional on D02/D06/D07; neither item rejection nor a retry may silently invent an EXP rule.
- Endless farm requires bounded live actors, pending work, diagnostic history, dedupe history and save growth. Define entitlement retention/compaction only with an approved replay and checkpoint policy; do not prune records while they can still be validly replayed. No lifetime event journal is required by this proposal.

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

F03's simulation host is available before F04's arena integration. F04 delivers the first minimal composition increment in `game/application/composition/` through a single delegated writer, so Phase 01 has an executable debug arena. Orchestrator retains coordination of that shared path; F05/F06 use the accepted host/composition rather than introducing their own. F15 extends and verifies composition across the MVP; it is not the first feature to create it. Each later edit needs an exact owned-path assignment and affected regression plan, not concurrent subtree ownership.

## Gates and evidence

F00 must record reproducible headless import, test and scene-smoke commands for pinned engine. F01 must document the accepted contract slices with fixtures and dependency rules. Every feature has relevant unit/integration/regression cases and an explicit no-render test where applicable; full conquest/farm and save roundtrip at F15. Capture base/head SHA, commands, exit status, environment, seed/fixture and logs. Establish performance observations during F04/F05/F06/F07, not only F16; F16 verifies approved budgets and balance against repeatable scenarios. Proposed target is 1080p/60 FPS on target Windows laptop; no benchmark exists yet. Headless functional evidence cannot verify GPU/frame-time targets: rendered target-machine measurements must also record simulation progress, workload, CPU/GPU configuration, RAM/VRAM and long-run state/save growth. Save atomically with versioning, previous-valid-save recovery policy, and failure handling. No networking or anti-cheat infrastructure in MVP.
