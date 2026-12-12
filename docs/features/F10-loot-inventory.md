# F10 — Loot and inventory

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Seeded loot selection, authoritative valid-kill entitlement and transactional inventory delivery.

Non-goals: No equipment stats, upgrade system, trade or auto-equip.

## Dependencies and decisions
- Direct dependencies: [F01](F01-content-contracts.md), [F02](F02-combat-health.md).
- Decision gates / open questions: D02, D06, D11 (identity/RNG). See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: EnemyDied input; entitlement key; independent loot RNG; item instance ID; inventory result.
- Proposed owned paths: game/domain/rewards/loot/; game/domain/inventory/storage/; game/content/items/
- Feature-local tests: tests/unit/F10/, tests/integration/F10/, tests/scenarios/F10/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F10-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F10-T02 — Define drop fixture and identity; resolve entitlement once; implement capacity/overflow and inventory transactions.
- F10-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
Same seed/inputs yields same drops; duplicate event never duplicates item; overflow policy observable; legitimate attempts distinguished.

## Test plan (not executed)
Duplicate/reordered kill event; full inventory; invalid item ID; seeded drops; new attempt vs duplicate.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Track reward rate; avoid unintended retry farming or nondeterministic presentation RNG coupling.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
