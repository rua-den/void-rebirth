# F12 — EXP and leveling

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Authoritative EXP rewards and data-defined level thresholds.

Non-goals: No evolution, rebirth or skill tree.

## Dependencies and decisions
- Direct dependencies: [F02](F02-combat-health.md), [F01](F01-content-contracts.md).
- Decision gates / open questions: D02, D10, D08 (fixture thresholds). See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Enemy death/reward entitlement; threshold definition; level-change event and stat recalculation interface.
- Proposed owned paths: game/domain/progression/leveling/; game/content/progression/
- Feature-local tests: tests/unit/F12/, tests/integration/F12/, tests/scenarios/F12/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F12-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F12-T02 — Define approved EXP policy; level threshold handling with overflow and cap; expose read model.
- F12-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
Threshold reached -> level advances once; multi-level overflow retained per policy; duplicate reward does not increase EXP.

## Test plan (not executed)
Below/exact/above threshold; multi-level overflow; max cap; invalid thresholds; duplicate kill.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Measure time to first level and progression pace; coordinate reward identity with F10 via F01 contract.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
