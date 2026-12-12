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
| D07 | P0 | Persistence: MVP includes local versioned progression saves; propose safe checkpoints only, not mid-wave resume. Document class/profile ownership, saved wave checkpoint, retry identity, save failure and recovery. | Mid-wave snapshots add complexity; removing save from MVP conflicts with F13. | F01, F13, F14, F15 |
| D08 | P1 | Balance: approve target session milestones, EXP curve, reward cadence, class scenarios, boss difficulty, enemy cap and performance budget. | No invented tuning numbers; exploratory profiling first. | F16; initial fixture values needed by F02/F04/F10/F12 |
| D09 | P1 | Equipment: propose fixed slots and additive flat then percentage modifiers, with explicit clamps and rounding. Define stacking, equip conflicts and full-inventory swaps. | More complex affixes/sets deferred; no auto-equip. | F11, F13 |
| D10 | P1 | EXP: propose per-kill EXP, overflow retained across levels, data-defined thresholds and explicit max-level behavior. | Wave rewards or XP loss on death; choose how D02/D06 apply to EXP. | F12, F13 |
| D11 | P0 | Technical contracts: pin exact Godot version/renderer, fixed simulation timestep policy, command ordering, event identity, seed streams, numeric units, test runner and CI budget. | Avoid framework before prototype; deterministic across supported test environment, not guaranteed cross-platform lockstep. | F00, F01; freeze relevant contract slices before dependents |
| D12 | P1 | Class/evolution: keep two class behaviors distinct; evolution changes appearance and potentially behavior after MVP. No fixed form names/count/power multipliers approved. | Pure stat increases are cheaper but weaker identity. | Post-MVP identity milestone; class-specific tuning in F05/F06 |
| D13 | P2 | Rebirth, wings, offline progression, action controls, additional classes/maps, monetization. | Separate scope decisions and economic balance required. | Post-MVP only |

### Closure rules

Resolve the minimum applicable decisions before a feature enters READY. D11 can be accepted in slices (engine/test tooling for F00, domain contracts for F01; record exact approved slice). D07's save ownership/data requirements can be agreed for F01 before exact save serialization in F13. Do not require unrelated later mechanics before prototype. Proposed numerical fixtures are explicitly temporary and are not production balance. Resolve D02/D06 retry reward policy together: a single reward entitlement model must distinguish a duplicate event from a legitimate new attempt.

### Owner record

No new candidate was marked approved by the reviewer. Record approval in this file or a linked ADR, with feature IDs and exact approved behavior.
