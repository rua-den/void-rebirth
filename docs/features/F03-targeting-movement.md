# F03 — Targeting, movement and attack timing

Status: VERIFIED at 10abccf under owner delegation 2026-12-13 (decisions DELEGATED, pending owner review). Evidence: [F02-F03 verification](../verification/F02-F03-first-combat-core.md).

## Goal and non-goals
Goal: Shared movement/target lifecycle and cooldown/range validation, plus the minimal application simulation host through which both controllers submit intents.

Non-goals: No class-specific patrol logic, VFX or manual controller.

## Dependencies and decisions
- Direct dependencies: [F02](F02-combat-health.md).
- Decision gates / open questions: D11 (step/command/units slice), D15 (target ties, range/collision/movement and attack-delivery semantics), applicable D16 (clock/pause/backlog slice before live adapter integration). See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Application intent entry point; explicit simulation step; target acquisition query; authoritative movement/cooldown state; attack resolution via F02; snapshot/event output scoped to actor/run generation. The application host calls pure rules; pure tests do not require a live scene tree.
- Proposed owned paths: game/domain/combat/targeting/; game/domain/combat/movement/; game/domain/combat/actions/; game/application/simulation/ (minimal host and clock adapter, with serialized shared integration).
- Feature-local tests: tests/unit/F03/, tests/integration/F03/, tests/scenarios/F03/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F03-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F03-T02 — Implement the approved pure targeting/movement rules, target lifecycle and explicit tie/range fixtures; do not invent body collision or avoidance behavior.
- F03-T03 — After T02/T04/T05, independently verify pure and adapter acceptance with exact fixtures, commands and tested SHA.
- F03-T04 — Implement approved attack/cast validation, delivery and cooldown boundaries through F02; test disappearance/death between intent and resolution.
- F03-T05 — Deliver one minimal application simulation host and Godot clock adapter; route controller intents, step ordering and snapshots through it. Test direct explicit-step driving, stop/restart generation and approved D16 clock behavior. Coordinate the adapter/composition interface with F04 through a serialized shared-file assignment.

## Acceptance criteria
- F03-AC01: Invalid/dead/stale-generation targets cannot be hit; invalid actor or run intents cannot mutate the current simulation. Valid damage goes through F02 using approved attack/hit identity so repeated delivery cannot duplicate a hit.
- F03-AC02: Target ties, range boundaries, movement bounds and attack delivery match approved D15 fixtures; out-of-range/cooldown actions follow the recorded rejection or interruption rule without hidden side effects.
- F03-AC03: Pure rules accept explicit steps and have no scene-tree dependency. The game adapter is the sole normal step source; controllers/presentation never run a second combat clock or position authority.
- F03-AC04: Given the same accepted step/input sequence, rendering cadence does not change rule outcomes. Pause/resume, slow frames and catch-up follow approved D16 with bounded work; do not claim unlimited wall-clock progress under overload.
- F03-AC05: Stop/restart invalidates old commands, delayed attacks, targets and subscriptions. The accepted host is available to F04/F05/F06; F15 is not required for first-combat composition.

## Test plan (not executed)
Target disappears/dies between selection and resolution; actor dies during an approved wind-up/delivery interval; equal-distance target ties; exact range and cooldown boundaries; large/invalid step input; duplicate intent; old-run event/command after restart; no duplicate damage. Exercise explicit-step tests separately from clock-adapter tests, including approved pause/focus/suspend behavior and bounded recovery after a slow frame. Test collision/overlap only against the selected D15 policy, not an inferred physics rule.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Profile target lookup under growing actor counts; avoid per-frame all-pairs scanning without evidence.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
