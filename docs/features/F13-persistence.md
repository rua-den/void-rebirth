# F13 — Save and load

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Versioned local progression storage and approved checkpoint/recovery behavior.

Non-goals: No cloud save, offline time calculation or mid-wave resume unless D07 explicitly changes.

## Dependencies and decisions
- Direct dependencies: [F07](F07-conquest-waves.md), [F08](F08-world-selection.md), [F09](F09-endless-farm.md), [F10](F10-loot-inventory.md), [F11](F11-equipment.md), [F12](F12-exp-leveling.md).
- Decision gates / open questions: D07 plus D02/D03/D04/D06/D09/D10. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Validated save DTO; storage adapter; profile/class, progression and checkpoint contracts.
- Proposed owned paths: game/persistence/; game/application/checkpoints/
- Feature-local tests: tests/unit/F13/, tests/integration/F13/, tests/scenarios/F13/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F13-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F13-T02 — Define schema/migration policy; write safely using temp/replace; load/validate before apply; test recovery and checkpoint consistency.
- F13-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
Committed progression roundtrips; malformed/unsupported data never silently wipes valid save; duplicate reward/unlock not re-applied after reload.

## Test plan (not executed)
Roundtrip; truncated/corrupt file; unsupported version; interrupted write; retry checkpoint; load in farm/conquest.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Measure save latency; no dependence on local wall clock; document any platform atomicity limits.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
