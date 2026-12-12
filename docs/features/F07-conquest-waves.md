# F07 — Wave and boss state machine

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: First conquest of 30 waves, boss at 30, explicit victory/failure and event identity.

Non-goals: No world unlock mutation, farm or loot inventory.

## Dependencies and decisions
- Direct dependencies: [F04](F04-arena-spawn.md), [F02](F02-combat-health.md).
- Decision gates / open questions: D01, D02, D03; D11 ordering. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Pending/live counts from F04; death events from F02; run/attempt/wave IDs; ConquestCompleted event.
- Proposed owned paths: game/domain/waves/conquest/; game/application/conquest/; game/content/waves/
- Feature-local tests: tests/unit/F07/, tests/integration/F07/, tests/scenarios/F07/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F07-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F07-T02 — Define state transitions; drive spawn schedules; resolve clear/death/boss; create short debug and canonical 30-wave fixtures.
- F07-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
Exactly 30 first-conquest waves; no premature clear; boss at wave 30; terminal outcome once; retry follows approved rule.

## Test plan (not executed)
Pending spawn; wave 29/30; boss plus player death; duplicate death/completion; retry; abort cleanup.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Measure wave duration and live count; stable short fixtures cannot substitute for canonical integration.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
