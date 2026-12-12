# F09 — Endless farm

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Distinct conquered-area farming mode with stable authored difficulty and default stay.

Non-goals: No offline rewards, hidden scaling or unapproved repeat boss.

## Dependencies and decisions
- Direct dependencies: [F07](F07-conquest-waves.md), [F08](F08-world-selection.md).
- Decision gates / open questions: D02, D04, D05. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Run mode state; spawn schedule and counts; area eligibility; failure/stop events.
- Proposed owned paths: game/domain/waves/farm/; game/application/farm/; game/content/farm/
- Feature-local tests: tests/unit/F09/, tests/integration/F09/, tests/scenarios/F09/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F09-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F09-T02 — Define entry/exit and stable schedule; reuse spawn/combat; handle interruption and long-run bounds.
- F09-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
After conquest, default remains in area; farm does not escalate or auto-travel; death/exit follows approved rules; no unbounded entities.

## Test plan (not executed)
Entry before/after victory; repeated cycles; stop/death; long run entity count; no duplicate unlock.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Measure sustained rewards/minute and performance; repeated farm reward entitlement must align with F10.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
