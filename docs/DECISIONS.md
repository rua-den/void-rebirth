# Decision register

Status (2026-12-15): V1 Foundation integrated and approved for development. The [2026-12-13 approval](#owner-approval--2026-12-13) and [delegated decision record](decisions/DELEGATED-2026-12-13.md) are historical authorization sources; delegated MVP rules are binding for the integrated baseline until explicitly revised. The candidate table preserves original questions, not a claim that every MVP rule is still unresolved. Release acceptance, final balance and post-MVP decisions remain separate. See [roadmap](ROADMAP.md) and [acceptance ledger](MVP_ACCEPTANCE.md).

## Preserved baseline

B01: 2D Godot/GDScript dark fantasy stickman idle RPG; flat arena, edge spawns, HP death.
B02: Warrior bounded patrol/chained nearby targets; Mage center-based casts.
B03: 30-wave first conquest, boss at wave 30, unlock next area once, stable endless farm, default stay.
B04: one playable area and two classes; next area unlock placeholder; no networking/3D/action mode in MVP.
B05: explicit owner approval for new scope. V1 Foundation is integrated; no agent can promote a future draft by inference. Earlier Phase 00-only approval is superseded by the later delegation and integration approval below.

## Decision candidates

| ID | Priority | Question / proposed rule | Alternative / risk | Blocks |
|---|---|---|---|---|
| D01 | P0 | Wave completion: clear all scheduled enemies; no wave advance while any live enemy or pending spawn remains. Boss wave completes only after boss and any required enemies die. | Timed waves change pacing and can leave survivors; agree spawn schedule and boss adds. | F07 |
| D02 | P0 | Death: stop combat; preserve already committed rewards, require explicit retry, restart current failed wave (no new rewards for already killed spawn IDs if reusing attempt). Clear transient entities. | Full conquest reset is harsher; auto respawn changes idle loop. Decide whether an attempt reset gets fresh rewards and how retries avoid abuse. | F05, F06, F07, F09, F13, F14 |
| D03 | P0 | Boss retry: retry wave 30 rather than all 29, using a new attempt identity; simultaneous player/boss death resolves as failed conquest (already committed valid rewards governed by D02/D06). | Full reset or victory-first rules; must settle before state machine tests. | F07, F08, F13 |
| D04 | P0 | Endless farm: repeat a fixed authored normal-enemy spawn schedule at the conquered area's stable difficulty; no automatic boss replay, escalation or map advance. Explicit stop/exit and death handling. | Continuous spawn or repeat bosses; set reward cadence and max live count. | F09, F13 |
| D05 | P0 | Area selection only at safe run boundaries (before run / after end); unlocked placeholder displays status but cannot start. No auto-advance. | Mid-wave travel requires interruption and reward rules. | F08, F09, F14 |
| D06 | P0 | Loot: automatic delivery on valid kill, manual equip; no auto-equip, explicit overflow policy. Candidate: bounded inventory, full inventory rejects new item and reports it, with no retry duplication. | Ground drops or overflow mailbox; choose capacity, item identity, reward entitlement/retry policy and duplicate behavior. | F10, F11, F13, F14 |
| D07 | P0 | Identity/ownership slice APPROVED below: independent characters. Remaining persistence candidate: local versioned saves at safe checkpoints, not mid-wave resume. Decide what "committed" means in memory/on disk, checkpoint timing/loss window, retry/RNG/receipt state, save failure and recovery. | Per-kill durability versus checkpoint rollback changes recovery. Atomic file replacement alone does not make loot, EXP, unlock and consumed receipts a consistent snapshot. | F01 approved ownership slice; F10/F12 transaction boundary; F13, F14, F15 |
| D08 | P1 | Balance: approve target session milestones, EXP curve, reward cadence, class scenarios, boss difficulty, enemy cap and performance budget. | No invented tuning numbers; exploratory profiling first. | F16; initial fixture values needed by F02/F04/F10/F12 |
| D09 | P1 | Equipment: propose fixed slots and additive flat then percentage modifiers, with explicit clamps and rounding. Define stacking, equip conflicts, full-inventory swaps and class restrictions; coordinate current-HP and mutation timing with D15. | More complex affixes/sets deferred; no auto-equip. | F11, F13, F14 |
| D10 | P1 | EXP: propose per-kill EXP, overflow retained across levels, data-defined thresholds and explicit max-level behavior. Decide the observable benefit of leveling, stat contribution and current-HP effect with D15. | Wave rewards or XP loss on death; choose how D02/D06 apply to EXP, including item rejection when inventory is full. | F12, F13, F14 |
| D11 | P0 | Tooling slice APPROVED below; bootstrap pins/commands are implemented. Remaining technical contracts include simulation timestep policy, resolution ordering, event identity, seed streams and gameplay-relevant numeric conventions. F01's narrow identity/validation/units plan does not decide combat resolution. | Avoid framework before prototype; deterministic across supported test environment, not guaranteed cross-platform lockstep. | F00 verification, F01; freeze relevant contract slices before dependents |
| D12 | P1 | Class/evolution: keep two class behaviors distinct; evolution changes appearance and potentially behavior after MVP. No fixed form names/count/power multipliers approved. | Pure stat increases are cheaper but weaker identity. | Post-MVP identity milestone; class-specific tuning in F05/F06 |
| D13 | P2 | Rebirth, wings, offline progression, action controls, additional classes/maps, monetization. | Separate scope decisions and economic balance required. | Post-MVP only |
| D14 | P1 | Item lifecycle: if D06 selects a bounded inventory, decide how a player can make room for later upgrades. Candidates include explicit discard or atomic replacement; define equipped-item restrictions, confirmation/cancellation and transaction failure. | Rejecting every later drop with no disposal path can permanently saturate progression. This question does not authorize selling, crafting, currencies or any particular disposal mechanic. | F10, F11, F13, F14, F15 |
| D15 | P1 | Combat/progression semantics, approved in slices: attack/cast delivery and timing, collision/overlap and position authority; Warrior pursuit versus patrol bounds; Mage center tolerance/recovery; stat contributions from level/equipment, current-HP reconciliation and same-step mutation order. Specify a minimal boss behavior/readability fixture with D08. | Instant versus travelling attacks, damage at start versus impact, body collision versus overlap, and HP preservation versus healing change gameplay. No choice is approved by this review; use the smallest approved fixture. | F02/F03 core slice; F04–F07 relevant behavior; F11/F12 stat slice; F13/F14/F15 integration |
| D16 | P1 | Session time/lifecycle: decide pause/menu/focus/minimize behavior, OS suspend/resume and long-frame backlog handling; how time, cooldowns, pending spawns, rewards and checkpoints advance or stop. | Continuing in background, pausing, slowing simulation and bounded catch-up are different policies. Do not infer offline rewards, unlimited catch-up or automatic respawn. | F03/F04 host lifecycle slice; F05/F06/F07/F09; F13/F14/F15/F16 |

### Closure rules

Resolve the minimum applicable decisions before a feature enters READY. D11 can be accepted in slices (engine/test tooling for F00, domain contracts for F01; record exact approved slice). D07's save ownership/data requirements can be agreed for F01 before exact save serialization in F13. Do not require unrelated later mechanics before prototype. Proposed numerical fixtures are explicitly temporary and are not production balance. Resolve D02/D06 retry reward policy together: a single reward entitlement model must distinguish a duplicate event from a legitimate new attempt.

Priority is the risk of leaving a decision unresolved for its listed consumers, not a requirement to close every P0 candidate before F00. The independent review uses its own P0–P3 finding scale. See [Phase 00 gates](ROADMAP.md#phase-00-entry-and-exit) and [independent review](INDEPENDENT_REVIEW.md).

Minimum approval slices and unresolved acceptance oracles:

| Slice | Required record before its consumer proceeds |
|---|---|
| D11 tooling / F00 | APPROVED pins in the owner record below. Executable discovery, Windows/CI commands, timeouts and failure handling are concretized in [Phase 00 execution](PHASE00_EXECUTION.md); execution evidence is still required. |
| D11 core + D07 ownership / F01 | IDs/units and first-combat contracts; which data belongs to a profile or class. Later reward and save schemas remain pending until needed; F01 completion does not silently freeze every future interface. |
| D01–D06 retry/reward/run slices | Spawn completion/cancellation, terminal outcome and retry HP/checkpoint; new-attempt versus duplicate-event entitlement; farm-cycle identity and pruning; loot and EXP behavior when an item is rejected. Prove a player can recover from a failed first conquest under the chosen policy. |
| D07 durable slice | Snapshot consistency across inventory, EXP/level, equipment, unlocks, checkpoint and consumed entitlement identity; retained versus rolled-back rewards at each crash point; supported/unsupported version handling. No full historical migration framework required for a first schema. |
| D09/D10/D14/D15 progression slices | Slot ownership, item removal/replacement, level benefit, one derived-stat authority, current/max HP and combat mutation timing. Include selection between independent characters under the approved ownership policy and same-step damage/equip/level outcomes. Same-character class switching is deferred. |
| D08 validation | First meaningful reward/equip/level milestones, useful choice within the one-area scope, boss fixture and failure feedback; normal/boss/stress/farm workloads, numeric budgets, sample duration and target-laptop configuration. Retention is unproven. |

Each approved slice records decision ID, exact selected behavior, owner, date, affected features, contract/fixture version and evidence link. Missing expected outcomes are BLOCKED for that acceptance criterion, not discretion for an agent to pick a rule. This can be a small table or linked ADR; no extra approval system is required.

### Owner approval — 2026-12-13

Source: the owner's explicit selections **1A, 2A and 3A** in the active conversation. Reference head: `fe9cad95de462d2fc35de6abb48a24d3a98bbeb7`. The owner wants to build the base before later commercial development.

| Approval slice | Selected scope / behavior | Remaining boundary |
|---|---|---|
| Phase 00 / 1A | APPROVED: F00 bootstrap and the initial F01 core-contract slice. The Orchestrator may implement and test these on a feature branch. | F01 follows verified F00. Approval does not mark either feature VERIFIED, waive acceptance, authorize Phase 01 or approve merging implementation into main. |
| D11 tooling / 2A | APPROVED: Godot 4.7.2 Standard, typed GDScript, Compatibility renderer and GUT 9.7.1; Windows x64 target, Linux headless CI. | Commands, executable discovery, deadlines and narrow tasks are technical execution details within this scope; see [execution plan](PHASE00_EXECUTION.md). These pins are not a performance claim. Other D11 gameplay-affecting timing/order slices remain pending. |
| D07 identity and ownership / 3A | APPROVED for this base: independent Warrior and Mage characters, each owning level/EXP, inventory, equipped items, area unlock progress and checkpoint identity. Authored definitions may be shared read-only. Keep `CharacterId` distinct from `ClassId`. | This approves ownership boundaries, not implementation of leveling, inventory, save storage, class selection UI or other gameplay systems. D07 durability, checkpoint timing, loss window, retry/receipt consistency and recovery remain unresolved. |
| Future class-switch preference | RECORDED ONLY: the owner prefers the possibility of one character changing class later (option C). | No class-switch mechanic, shared progression, item transfer, migration framework or schedule is approved in Phase 00. |

F01's [core plan](contracts/F01-core-v0.md) selects small technical identity/validation/units/caller-order conventions within the authorized foundation scope. It is not a combat-resolution policy or a frozen implemented interface. Fixture values do not approve D08 balance, D15 mechanics or D16 lifecycle behavior.

All remaining gameplay decisions stay pending for their actual consumers. D13 monetization and other post-MVP systems remain deferred. The independent review's earlier no-approval verdict remains historical evidence; this dated owner action is the source of the new authorization.

## Owner delegation — 2026-12-13

The owner instructed the Orchestrator to build toward a playable MVP overnight and to "decide yourself and continue". Open MVP decisions (D01–D12, D14–D16 slices) may therefore be decided by the Orchestrator's **Advisor** role and are recorded in [delegated decisions](decisions/DELEGATED-2026-12-13.md) as `DELEGATED` (owner-review pending). They are binding for implementation until the owner revises them; a revision is a normal contract change with dependent retest. Out of delegated scope: D13 (monetization, rebirth, wings, offline progression, action mode), class switching, additional classes/maps and anything post-MVP. Budget/time limits for the run: pause when the 5-hour usage window reaches 100% (resume 07:10), stop at 98% of the 7-day window, hard stop 08:57 local.

## Owner decision — 2026-12-15: V1 Foundation development freeze

The owner approved direct merge of [PR #1](https://github.com/rua-den/void-rebirth/pull/1) at `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`, preserving reviewed architecture, stock default and atlas opt-in. Architecture/development GO, public V1.0 HOLD; stop broad foundation refactoring. [Post-merge CI](https://github.com/rua-den/void-rebirth/actions/runs/49465088821) passed. Requested checkpoint tag and branch cleanup were not executed by the connector. New feature development starts from main with separate scope approval; no new classes, action combat, Smith/evolution rules, balance changes or public release implied. Milo owns physical Windows iGPU qualification. The delegated-run usage/time limits above apply to that historical run, not the current schedule. See [acceptance ledger](MVP_ACCEPTANCE.md).
