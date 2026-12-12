# F11 — Equipment and stat modifiers

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Manual equip/unequip with authoritative stat recalculation and valid inventory swaps.

Non-goals: No crafting, enhancement, wings or complex affix system.

## Dependencies and decisions
- Direct dependencies: [F02](F02-combat-health.md), [F10](F10-loot-inventory.md).
- Decision gates / open questions: D09, D06. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Inventory transaction; slots; modifier precedence; derived stats and HP policy.
- Proposed owned paths: game/domain/inventory/equipment/; game/domain/stats/modifiers/; game/content/equipment/
- Feature-local tests: tests/unit/F11/, tests/integration/F11/, tests/scenarios/F11/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F11-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F11-T02 — Define approved slot/modifier rules; atomic equip/unequip; recalculate stats; cover invalid equipment.
- F11-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
Valid equipment changes stats once; invalid slot/ownership rejected; failed swap leaves state unchanged; no duplicate items.

## Test plan (not executed)
Equip/unequip roundtrip; full inventory; wrong slot; modifier order/clamps; max-HP change.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Show observable value and later trade-off potential; do not invent final item curves.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
