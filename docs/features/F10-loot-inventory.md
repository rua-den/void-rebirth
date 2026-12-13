# F10 — Loot and inventory

Status: VERIFIED at 9a3b7b4 (pure domain; not yet wired into combat) under owner delegation 2026-12-13. Evidence: [DEMO1, F12 and F10 verification](../verification/DEMO1-F12.md).

## Goal and non-goals
Goal: Seeded loot selection, authoritative valid-kill entitlement and transactional inventory delivery.

Non-goals: No equipment stats, upgrade system, trade or auto-equip.

## Dependencies and decisions
- Direct dependencies: [F01](F01-content-contracts.md), [F02](F02-combat-health.md).
- Decision gates / open questions: D02, D06, D07 (ownership and reward-commit boundary), D08 (temporary drop fixture), D11 (identity/RNG), D14 (inventory disposal/replacement and saturation policy). See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance. D14 is an unresolved owner choice; this document does not authorize discard, sale, automatic replacement or another new mechanic.

## Interfaces and ownership
- Contracts: EnemyDied input; entitlement key; independent loot RNG; item instance ID; inventory result. F10 and F12 consume the same approved eligibility/identity contract from F01/D02/D06; loot capacity must not silently decide EXP eligibility. Distinguish duplicate delivery from a legitimate retry or farm cycle. Record the owner and retention rule for processed-entitlement state and its F13 persistence mapping.
- Proposed owned paths: game/domain/rewards/loot/; game/domain/inventory/storage/; game/content/items/
- Feature-local tests: tests/unit/F10/, tests/integration/F10/, tests/scenarios/F10/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F10-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F10-T02 — Implement seeded loot selection and entitlement handling from approved fixtures/contracts in feature-owned reward paths; include duplicate/new-attempt cases.
- F10-T03 — Independent acceptance and affected-regression verification after the storage/lifecycle tasks; report observed reward and inventory outcomes per criterion.
- F10-T04 — Implement inventory admission and approved capacity/overflow transactions in feature-owned storage paths; expose explicit results to consumers.
- F10-T05 — Implement only the owner-selected D14 item lifecycle behavior, then verify full-inventory recovery and interaction with F11 equipment ownership. If D14 is unresolved, this task and affected criteria remain BLOCKED.

T01 precedes implementation; T02 and T04 can be assigned separately only after their shared transaction/identity contract is frozen and exact files are disjoint. T05 follows the relevant storage/equipment contract approval; T03 is the acceptance gate. No task is implementation authorization.

F11 depends on F10, so F10 uses a frozen equipment-ownership fixture for T05, not the future F11 implementation. Likewise use an approved EXP-consumer fixture before F12 is available. Actual F10/F11/F12/F13 cross-system checks belong to F15; report stubbed coverage explicitly and do not create a dependency cycle or claim integration from a fixture.

## Acceptance criteria
Same seed/inputs yields same drops; duplicate event never duplicates item; overflow policy observable; legitimate attempts distinguished.

| Scenario | Required observable result after policy approval |
|---|---|
| Same seed and approved canonical input ordering | Same drop fixture result; presentation RNG use does not change reward outcomes. |
| Repeated committed entitlement, including after inventory state changes | No second item or reroll entitlement is granted. A failed/rejected delivery follows the separately approved retry/finality policy. |
| Legitimate new attempt/cycle versus repeated event from old attempt | Eligibility matches D02/D06; an event ID alone is not proof that the player earned a fresh reward. |
| Inventory below/at capacity | Admission or rejection follows D06 with an observable result; no partial transaction or duplicated item ownership. |
| All inventory/equipment capacity occupied | The selected D14 policy has a defined outcome and, if progression requires future drops, an approved usable recovery path. No disposal mechanism is invented to pass the test. |
| Invalid item/class ownership or failed replacement | Rejection leaves existing valid ownership unchanged; atomic replacement/disposal tests apply only if that operation was approved. |
| Loot rejection and EXP processing for the same eligible kill | Each follows its approved policy through the shared entitlement contract; no accidental coupling between inventory capacity and EXP. |

For D14, the owner must explicitly accept either a recovery mechanism or the consequence of permanent saturation under the selected policy. Record this design outcome instead of treating overflow feedback alone as a complete progression solution.

## Test plan (not executed)
Duplicate/reordered kill event; full inventory; invalid item ID; seeded drops; new attempt vs duplicate.

Add rejected-overflow replay, full inventory followed by the approved lifecycle action, canceled/failed replacement if supported, two legitimate farm cycles, old-attempt late event, and the same kill delivered to F10/F12 in both consumer orders. Reordered inputs must be evaluated against the approved canonical ordering policy; do not claim arbitrary order independence. F13/F15 integration additionally checks save/reload receipts and bounded retained entitlement history; F10 local fixtures do not prove persistence.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Track reward rate; avoid unintended retry farming or nondeterministic presentation RNG coupling.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
