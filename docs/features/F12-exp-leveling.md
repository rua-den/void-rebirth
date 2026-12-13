# F12 — EXP and leveling

Status: VERIFIED at a258635 (pure domain; not yet wired into combat) under owner delegation 2026-12-13. Evidence: [DEMO1 and F12 verification](../verification/DEMO1-F12.md).

## Goal and non-goals
Goal: Authoritative EXP rewards and data-defined level thresholds.

Non-goals: No evolution, rebirth or skill tree.

## Dependencies and decisions
- Direct dependencies: [F02](F02-combat-health.md), [F01](F01-content-contracts.md).
- Decision gates / open questions: D02, D06 (shared reward eligibility/identity), D07 (ownership and reward-commit boundary), D10, D08 (fixture thresholds), D15 (level stat payoff, current-HP effects and mutation timing). See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance. A level increment does not itself authorize a stat increase, heal or revival.

## Interfaces and ownership
- Contracts: Enemy death/reward entitlement; threshold definition; level-change event and stat recalculation interface. F12 and F10 use the same approved F01/D02/D06 eligibility and identity model, with separate loot/EXP outcomes. Define who owns processed-entitlement retention and how F13 persists it; do not create a second incompatible retry policy.
- Proposed owned paths: game/domain/progression/leveling/; game/content/progression/
- Feature-local tests: tests/unit/F12/, tests/integration/F12/, tests/scenarios/F12/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F12-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F12-T02 — Implement approved EXP entitlement and threshold/overflow/cap rules using fixed fixtures; expose the feature-owned read model.
- F12-T03 — Independent acceptance and affected-regression verification after stat/timing and reward-integration tasks; report each expected progression outcome.
- F12-T04 — Integrate the approved level payoff and current-HP/mutation ordering through shared stat contracts; include same-step damage/death fixtures.
- F12-T05 — Verify F10/F12 consumer-order, duplicate/new-attempt and inventory-full scenarios against the frozen common reward contract; identify save/reload and long-run receipt checks deferred to F13/F15 integration.

T01 precedes implementation; T02 precedes T04/T05; T03 is the acceptance gate. Exact files and approved contract versions must be assigned before work starts. These tasks remain DRAFT and do not approve reward or growth rules.

F02 remains the final derived-stat/HP authority; F12 supplies level contributions. To preserve F10/F12 parallel work, T05 uses a frozen inventory/reward-consumer fixture when F10 is unavailable; same-step equipment cases use a frozen modifier fixture if F11 is unavailable. The actual combined behavior is an F15 verification gate. Record fixture coverage separately from live integration.

## Acceptance criteria
Threshold reached -> level advances once; multi-level overflow retained per policy; duplicate reward does not increase EXP.

| Scenario | Required observable result after policy approval |
|---|---|
| Just below/at/above one or several thresholds | Level and remaining EXP exactly match D10's approved threshold interpretation and overflow rule. |
| At maximum level; invalid/zero/nonmonotonic threshold data | Cap and validation behavior are explicit; no unbounded advancement loop or silent malformed-data acceptance. |
| Repeated committed entitlement versus legitimate new retry/cycle | No duplicate EXP; legitimate eligibility follows the same D02/D06 model as loot. |
| Inventory full or loot rejected for the same kill | EXP follows its approved rule, independent of an accidental inventory error path. |
| Level changes derived stats while injured | The selected D15 payoff and current-HP policy are visible in the authoritative state, or no stat change occurs if that is the owner's choice. |
| Level-up, equipment change and lethal damage share a step | Exact approved ordering determines the outcome; no implicit heal/revival or order-dependent double reward. |

A threshold counter alone is insufficient to validate progression value. Record the approved player-visible payoff, including an explicit choice of no stat payoff if applicable; leave unknown choices BLOCKED.

## Test plan (not executed)
Below/exact/above threshold; multi-level overflow; max cap; invalid thresholds; duplicate kill.

Include very large permitted reward values and invalid numeric inputs, both F10/F12 consumer orders, inventory rejection, a repeated old-attempt event, legitimate new farm-cycle identity, level-up while injured/dead, and equipment/level/damage ordering. At F13/F15 verify class/profile ownership, persisted level/EXP and entitlement receipts, then replay a previously committed event. Long-farm integration checks retained receipt growth; F12-only results must state when storage was a fixture.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Measure time to first level and progression pace; coordinate reward identity with F10 via F01 contract.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
