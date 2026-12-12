# F08 — World selection and unlock

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: World selection domain/application and unlock next area once.

Non-goals: No second playable area, traversable world or final UI.

## Dependencies and decisions
- Direct dependencies: [F07](F07-conquest-waves.md).
- Decision gates / open questions: D03, D05. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: ConquestCompleted; unlocked set; selection/start validation; AreaUnlocked identity.
- Proposed owned paths: game/domain/progression/world/; game/application/world/; game/content/world/
- Feature-local tests: tests/unit/F08/, tests/integration/F08/, tests/scenarios/F08/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F08-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F08-T02 — Define area order and playable flag; idempotent unlock; safe-boundary selection; placeholder state.
- F08-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
Victory unlocks next area exactly once; locked/unplayable area cannot start; active area does not change automatically.

## Test plan (not executed)
Duplicate completion; locked selection; unlocked placeholder; selection during active run; restore unlocked state.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Avoid implying second map content; keep area IDs stable.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
