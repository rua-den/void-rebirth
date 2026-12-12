# F01 core v0 — implementation plan

Status: **IMPLEMENTED AND VERIFIED as `core-v1`** at `4df99b2` (integrated `7fc86e0`); see [F01 verification](../verification/F01-content-contracts.md) and the register below. The planning text that follows is kept as the design record.

Prepared against `fe9cad95de462d2fc35de6abb48a24d3a98bbeb7`. The `v0` name identifies this plan; it is **not a frozen or verified executable contract version**. No executable contracts or runtime evidence are delivered by this document.

## Authorization and entry gate

The owner authorized the entire Phase 00 scope (answer 1A), selected Godot **4.7.2 Standard**, typed GDScript, **Compatibility**, and **GUT 9.7.1** (2A), and selected independent Warrior and Mage characters for this base (3A). Class switching is a long-term wish, not an authorized mechanic. The Orchestrator records those approval slices in [DECISIONS](../DECISIONS.md); this plan does not approve D15 combat rules, D16 session behavior or later systems.

Under the current [F00 acceptance criteria](../features/F00-bootstrap.md#acceptance-criteria) and [Phase 00 gates](../ROADMAP.md#phase-00-entry-and-exit), F01 implementation starts only after F00 is **VERIFIED at an identified SHA**, including **F00-AC04 rendered smoke on the target Windows machine**. AC01–03 or Linux headless evidence cannot replace AC04. Phase 00 scope approval does not waive that prerequisite. Contract planning and this task manifest may be prepared while the gate is pending; no F01 implementation, feature-wide PASS or freeze is implied.

## Scope and ownership

Implement only the minimum data boundaries used by F02–F06: stable identities, validated authored data, separate runtime snapshots and explicit-step input metadata. F02 owns future HP/final-stat mutations; F03 owns the future simulation host. F01 implements neither authority.

`CharacterId` and `ClassId` have different meanings. The two initial character records reference `warrior` or `mage`; the character ID is not derived from, or replaced by, the class ID. For this base, level/EXP, inventory, equipment, area unlocks and checkpoint ownership are character-local. The ownership mapping is documented now; those systems and their schemas are not implemented in F01. A future profile container must not introduce shared progression implicitly. Character selection does not transfer progression between the two records.

The following is the proposed future file allowlist, subject to a concrete dispatch after F00 verification. These files do not exist merely because they are listed. Keep DTO validation local and catalog validation in the content adapter; avoid a generic schema/event framework.

| Proposed file | Minimum responsibility and fields | First consumers |
|---|---|---|
| `game/domain/contracts/character_identity.gd` | Typed `character_id: StringName`, `class_id: StringName`; identity validation and independent ownership mapping. No class-switch operation. | F02–F06 actor fixtures; ownership reference for later F13 |
| `game/content/definitions/actor_definition.gd` | Authored Resource: `definition_id: StringName`, optional class reference, fixture `max_hp: float` and `move_speed_units_per_second: float`. No current HP, cooldown or runtime owner stored in the shared Resource. | F02/F04–F06 fixture loading |
| `game/content/definitions/definition_catalog.gd` | Validate duplicate IDs, known references and finite fixture fields; expose validated data and construct independent snapshots. Reject a candidate catalog without replacing the previous valid catalog. | F02/F04 fixture setup |
| `game/domain/contracts/actor_snapshot.gd` | Typed value snapshot: generation, actor instance ID, definition ID, optional character ID, `Vector2` position and explicit fixture HP/max-HP/move-speed values. Snapshot construction/copy only; no damage, healing, movement or stat calculation. | F02 rules; F03–F06 read/input boundaries |
| `game/domain/contracts/step_envelope.gd` | Step index, generation, `delta_seconds`, and a typed list of small intent headers. Header fields: caller sequence, actor ID, kind, optional target ID. Validate/preserve metadata; do not execute intentions. | F03 adapter/rules boundary |
| `game/domain/contracts/validation_result.gd` | Small typed result/issue values containing code, source ID, field path and diagnostic. No exception swallowing or automatic gameplay-value repair. | DTO and catalog validators; tests |

Use simple typed GDScript value objects for domain contracts and Resource only at the authored-content boundary. The domain does not load files or import the content-loading adapter. Optional references use an explicit documented empty/sentinel representation; they must not accidentally reference a valid actor or character.

Move/Attack/Cast are reserved intent kinds. Header validation is not an executable combat command contract: destination/direction payloads, attack delivery, range, cooldown and resolution outcomes remain deferred until their D15 consumers. Do not add an untyped generic payload or a fake resolver to conceal that boundary.

## Technical conventions within the authorized scope

- Authored and character IDs are nonempty, stable, case-sensitive `StringName` values. Class references for player fixtures resolve to the approved Warrior/Mage identities. A non-player fixture may have no class or character reference.
- Runtime actor IDs are positive integers scoped to a nonnegative generation. Comparing references includes both fields; a reused actor number in another generation is not the same actor. The generation is a technical scope token, not an approved run/attempt/retry economy.
- Positions use Godot 2D logical coordinates, with positive X right and positive Y down. Presentation may transform those coordinates; one world unit is not guaranteed to equal one physical display pixel. Time fields use seconds; step indices and caller sequences are nonnegative integers.
- Numeric fixture data must be finite. Authored fixture max HP is positive and speed is nonnegative; explicit snapshot HP is within its declared fixture bounds. Reject invalid data rather than silently clamp it. Float storage does not decide damage rounding, fractional gameplay effects, initial healing or stat formulas.
- A step envelope has a positive finite duration. A test duration such as `1.0 / 60.0` is a fixture value, not a selected live tick rate or catch-up policy. F01 creates no clock, physics callback, timer or game-loop host.
- Caller sequences must be strictly increasing within a valid envelope. Preserve their given order; reject duplicate/out-of-order metadata rather than choosing actor priority or silently sorting. No attack, death or reward outcome is inferred from this validation order.
- Seeded fixtures use isolated RNG instances and explicit seeds. Require reproducible fixture outputs on the pinned environment; do not claim cross-platform physics replay or implement reward RNG streams before they are needed.
- Authored definitions and published snapshots are read-only by contract. Runtime construction and snapshot copying must not alias mutable source state. A consumer cannot mutate an authoritative actor through a snapshot reference.

These are technical implementation conventions. D15 still governs collision/overlap, movement constraints, attack delivery/timing, target ties, range equality, damage/stat math, current-HP reconciliation and simultaneous combat/progression outcomes. D16 governs live pause/focus/suspend and backlog behavior. A future consumer cannot treat a fixture or metadata order as approval of those mechanics.

## Fixture and acceptance manifest

Test fixtures are synthetic validation examples, not Warrior/Mage balance tuning or approved D08 targets. Keep them feature-local; do not add unused production fields just to manufacture a test case.

| Proposed test file | Cases and expected observations | F01 acceptance |
|---|---|---|
| `tests/unit/F01/test_identity_and_ownership.gd` | Independent Warrior/Mage identities; class ID differs in purpose from character ID; duplicate/empty IDs rejected; cross-character test-owned state remains separate; same actor number in different generations compares unequal. | AC01, AC02 |
| `tests/unit/F01/test_actor_snapshot.gd` | Explicit finite fixture values; invalid bounds rejected; two snapshots from one definition have independent state; modifying a copy does not modify source or another snapshot. No damage/heal expectation. | AC01, AC02 |
| `tests/unit/F01/test_step_envelope.gd` | Valid explicit duration/order accepted; NaN/Infinity/nonpositive duration and duplicate/out-of-order sequence rejected; same seed and input labels produce the same fixture output. No combat effects executed. | AC01, AC03 |
| `tests/integration/F01/test_content_boundary.gd` | Duplicate definition/missing reference/invalid field diagnostics; failed candidate preserves valid catalog; authored Resource to runtime isolation. Exercise nested Array/Dictionary/Resource isolation with a test-only nested Resource if v0 production definitions do not need nested fields. | AC01, AC02 |
| This document plus the delivered contract register | Each implemented surface records owner, approved scope references, implementation revision, consumers and fixture paths. Deferred surfaces are explicit and have no fabricated behavior. | AC04 |

Use a small `tests/integration/F01/fixtures/` subtree only if file-backed Resource fixtures are necessary. Keep class/ownership examples and nested Resource fixtures there or in test-local helper classes; do not create shared global fixtures without a serialized assignment.

Pure fixture output means validation, value copying, identity comparison and preservation of explicit input order. It does not require a combat simulation to satisfy AC03. Report Resource-loading checks separately from pure value tests.

## Task dispatch and evidence

| Existing task | Concrete work package | Gate and result |
|---|---|---|
| F01-T01 | Record the authorized identity/ownership slice, this technical plan, consumer boundaries and future exact write allowlist. | Documentation preparation may proceed now. No feature status or contract freeze follows from this document. |
| F01-T02 | Implement the narrow definition/catalog and validation slice with accepted/rejected synthetic fixtures. | F00 VERIFIED including target-Windows AC04 (2026-12-13). Orchestrator assigns one contract writer and an exact base SHA. |
| F01-T04 | Implement identity/snapshot/envelope value contracts and isolation/order fixtures; record implemented surfaces and deferred ones. | Same entry gate. Coordinate shared result types with T02; use sequential work unless the exact shared files have a single writer. |
| F01-T03 | Independent verification of T02/T04 on the actual candidate, including affected F00 checks and each F01 criterion. | Requires executed evidence, not this plan. Record commands, discovery counts, exit codes, environment, seeds, base/head and prerequisite verified SHA. |

After verification, the Orchestrator may record the actual accepted core contract revision under the approved Phase 00 scope. Until then, `core-v0` remains a plan label. Later contract additions require a new narrow assignment and affected-consumer verification; F01 core acceptance does not make F02–F16 READY.

## Explicitly deferred

Damage/healing/stat algorithms; concrete Move/Attack/Cast payloads and execution; simulation host/composition; targeting/collision/patrol/casting; wave/boss/farm state; loot/items/equipment/EXP; reward receipts and retention; checkpoint/save DTOs, serialization and recovery; class switching; offline progression; rendering/performance claims. The relevant decision and feature gates remain in [F01](../features/F01-content-contracts.md), [ARCHITECTURE](../ARCHITECTURE.md) and [DECISIONS](../DECISIONS.md).

Current executable validation status: **NOT_RUN**. No Godot initialization, gameplay implementation or runtime contract freeze is part of this documentation task.

## Implemented contract register (core-v1)

Owner of all surfaces: F01 contract custodian (Orchestrator-assigned). Version `core-v1`, implemented at `879aebd` (domain) and `4df99b2` (content). Approved references: Phase 00 1A/2A/3A, D07 identity slice, D11 tooling + this plan's technical conventions. Changes require a serialized assignment and consumer retest.

| Surface (class_name, file) | Fixtures / tests | First consumers |
|---|---|---|
| `ValidationIssue`, `ValidationResult` (`game/domain/contracts/validation_*.gd`) | all F01 tests | every validator |
| `ActorRef` (`actor_ref.gd`) — generation + positive actor id; `none()` sentinel (0,0) | `test_identity_and_ownership.gd` | F02–F07 |
| `CharacterIdentity` (`character_identity.gd`) — `warrior`/`mage`, roster validation, no class switch | same | F05/F06/F13 |
| `ActorSnapshot` (`actor_snapshot.gd`) — value copy, validate | `test_actor_snapshot.gd` | F02–F06 |
| `IntentHeader`, `StepEnvelope` (`intent_header.gd`, `step_envelope.gd`) — metadata only, strict sequence order | `test_step_envelope.gd` | F03 host |
| `ActorDefinition` Resource, `DefinitionCatalog` (`game/content/definitions/`) — atomic `try_replace`, deep copies, `create_snapshot` | `tests/integration/F01/` | F02/F04–F06 |

Deferred (no invented behavior): damage/heal/stats, Move/Attack/Cast payloads and execution, host/clock, waves, rewards, inventory, save DTOs. [Delegated decision D11-e](../decisions/DELEGATED-2026-12-13.md) retypes HP fields to `int` under the F02 assignment; that is a reviewed `core-v2` change with F01 retest.

