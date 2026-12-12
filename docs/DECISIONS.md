# Decision register

Status: REVIEW DRAFT. "Proposed" means a candidate for owner review, not permission to implement. The owner may approve, modify or reject each ID. Record date, owner, selected rule and linked feature/ADR when resolved; never silently change the agreed baseline.

## Preserved baseline

B01: 2D Godot/GDScript dark fantasy stickman idle RPG; flat arena, edge spawns, HP death.
B02: Warrior bounded patrol/chained nearby targets; Mage center-based casts.
B03: 30-wave first conquest, boss at wave 30, unlock next area once, stable endless farm, default stay.
B04: one playable area and two classes; next area unlock placeholder; no networking/3D/action mode in MVP.
B05: documentation-only until owner approval. No agent can promote a draft by inference.

## Decision candidates

| ID | Priority | Question / proposed rule | Alternative / risk | Blocks |
|---|---|---|---|---|
| D01 | P0 | Wave completion: clear all scheduled enemies; no wave advance while any live enemy or pending spawn remains. Boss wave completes only after boss and any required enemies die. | Timed waves change pacing and can leave survivors; agree spawn schedule and boss adds. | F07 |
| D02 | P0 | Death: stop combat; preserve already committed rewards, require explicit retry, restart current failed wave (no new rewards for already killed spawn IDs if reusing attempt). Clear transient entities. | Full conquest reset is harsher; auto respawn changes idle loop. Decide whether an attempt reset gets fresh rewards and how retries avoid abuse. | F05, F06, F07, F09, F13, F14 |
| D03 | P0 | Boss retry: retry wave 30 rather than all 29, using a new attempt identity; simultaneous player/boss death resolves as failed conquest (already committed valid rewards governed by D02/D06). | Full reset or victory-first rules; must settle before state machine tests. | F07, F08, F13 |
| D04 | P0 | Endless farm: repeat a fixed authored normal-enemy spawn schedule at the conquered area's stable difficulty; no automatic boss replay, escalation or map advance. Explicit stop/exit and death handling. | Continuous spawn or repeat bosses; set reward cadence and max live count. | F09, F13 |
| D05 | P0 | Area selection only at safe run boundaries (before run / after end); unlocked placeholder displays status but cannot start. No auto-advance. | Mid-wave travel requires interruption and reward rules. | F08, F09, F14 |
| D06 | P0 | Loot: automatic delivery on valid kill, manual equip; no auto-equip, explicit overflow policy. Candidate: bounded inventory, full inventory rejects new item and reports it, with no retry duplication. | Ground drops or overflow mailbox; choose capacity, item identity, reward entitlement/retry policy and duplicate behavior. | F10, F11, F13, F14 |
| D07 | P0 | Persistence candidate: local versioned progression saves at safe checkpoints, not mid-wave resume. Decide what "committed" means in memory and on disk; checkpoint timing and loss window; profile/class ownership of level, inventory, equipment, unlocks and checkpoint; retry/RNG/receipt state; save failure and recovery. | Per-kill durability versus checkpoint rollback changes recovery. Atomic file replacement alone does not make loot, EXP, unlock and consumed receipts a consistent snapshot. | F01 ownership/data slice; F10/F12 transaction boundary; F13, F14, F15 |
| D08 | P1 | Balance: approve target session milestones, EXP curve, reward cadence, class scenarios, boss difficulty, enemy cap and performance budget. | No invented tuning numbers; exploratory profiling first. | F16; initial fixture values needed by F02/F04/F10/F12 |
| D09 | P1 | Equipment: propose fixed slots and additive flat then percentage modifiers, with explicit clamps and rounding. Define stacking, equip conflicts, full-inventory swaps and class restrictions; coordinate current-HP and mutation timing with D15. | More complex affixes/sets deferred; no auto-equip. | F11, F13, F14 |
| D10 | P1 | EXP: propose per-kill EXP, overflow retained across levels, data-defined thresholds and explicit max-level behavior. Decide the observable benefit of leveling, stat contribution and current-HP effect with D15. | Wave rewards or XP loss on death; choose how D02/D06 apply to EXP, including item rejection when inventory is full. | F12, F13, F14 |
| D11 | P0 | Technical contracts: pin exact Godot version/renderer, fixed simulation timestep policy, command ordering, event identity, seed streams, numeric units, test runner and CI budget. | Avoid framework before prototype; deterministic across supported test environment, not guaranteed cross-platform lockstep. | F00, F01; freeze relevant contract slices before dependents |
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
| D11 tooling / F00 | Exact engine patch/distribution and runner version, renderer candidate to validate, supported OS/shell, executable discovery, local/CI entry points, timeout and zero-test failure behavior. No engine choice has been made here. |
| D11 core + D07 ownership / F01 | IDs/units and first-combat contracts; which data belongs to a profile or class. Later reward and save schemas remain pending until needed; F01 completion does not silently freeze every future interface. |
| D01–D06 retry/reward/run slices | Spawn completion/cancellation, terminal outcome and retry HP/checkpoint; new-attempt versus duplicate-event entitlement; farm-cycle identity and pruning; loot and EXP behavior when an item is rejected. Prove a player can recover from a failed first conquest under the chosen policy. |
| D07 durable slice | Snapshot consistency across inventory, EXP/level, equipment, unlocks, checkpoint and consumed entitlement identity; retained versus rolled-back rewards at each crash point; supported/unsupported version handling. No full historical migration framework required for a first schema. |
| D09/D10/D14/D15 progression slices | Slot ownership, item removal/replacement, level benefit, one derived-stat authority, current/max HP and combat mutation timing. Include class switch and same-step damage/equip/level outcomes. |
| D08 validation | First meaningful reward/equip/level milestones, useful choice within the one-area scope, boss fixture and failure feedback; normal/boss/stress/farm workloads, numeric budgets, sample duration and target-laptop configuration. Retention is unproven. |

Each approved slice records decision ID, exact selected behavior, owner, date, affected features, contract/fixture version and evidence link. Missing expected outcomes are BLOCKED for that acceptance criterion, not discretion for an agent to pick a rule. This can be a small table or linked ADR; no extra approval system is required.

### Owner record

No new candidate was marked approved by the reviewer. Record approval in this file or a linked ADR, with feature IDs and exact approved behavior.
