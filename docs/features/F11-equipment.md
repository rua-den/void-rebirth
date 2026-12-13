# F11 — Equipment and stat modifiers

Status: VERIFIED at 66a33b5 (pure domain; not yet wired into UI) under owner delegation 2026-12-13 incl. the F11 addenda. Evidence: [verification](../verification/DEMO1-F12.md).

## Goal and non-goals
Goal: Manual equip/unequip with authoritative stat recalculation and valid inventory swaps.

Non-goals: No crafting, enhancement, wings or complex affix system.

## Dependencies and decisions
- Direct dependencies: [F02](F02-combat-health.md), [F10](F10-loot-inventory.md).
- Decision gates / open questions: D09, D06, D14 (inventory lifecycle interaction), D15 (derived/current HP behavior and mutation timing). See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance. The owner must decide whether equipment changes are allowed during combat and specify their ordering; no healing or revival effect is implied.

## Interfaces and ownership
- Contracts: Inventory transaction; slots; modifier precedence; derived stats and HP policy.
- Proposed owned paths: game/domain/inventory/equipment/; game/domain/stats/modifiers/; game/content/equipment/
- Feature-local tests: tests/unit/F11/, tests/integration/F11/, tests/scenarios/F11/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F11-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F11-T02 — Implement approved slot/ownership checks and atomic equip/unequip transactions using the frozen F10 inventory contract; include failed-swap fixtures.
- F11-T03 — Independent acceptance and affected-regression verification after modifier and HP-policy integration tasks; retain expected and observed before/after state.
- F11-T04 — Implement approved modifier precedence, clamps and rounding in the feature-owned modifier paths; verify against fixed arithmetic fixtures rather than presentation output.
- F11-T05 — Integrate stat recalculation and the approved current-HP/timing policy through shared combat contracts; test interaction with damage, death, leveling and the selected D14 lifecycle action.

T01 precedes implementation; T02/T04 may be separate assignments only with frozen inputs and disjoint files; T05 integrates their approved outputs; T03 is the acceptance gate. Shared stat contracts remain serialized and no task changes DRAFT status.

F02 remains the single final derived-stat/HP authority; F11 supplies approved modifier contributions. T05 uses the frozen level-contribution fixture if F12 is not yet verified; actual equip/level/damage and persistence integration is repeated at F15. A fixture is not evidence that the later feature works.

## Acceptance criteria
Valid equipment changes stats once; invalid slot/ownership rejected; failed swap leaves state unchanged; no duplicate items.

| Scenario | Required observable result after policy approval |
|---|---|
| Valid equip/unequip and repeated request | Item ownership and effective modifiers change according to one transaction; repeated delivery does not duplicate the item or stack the same modifier again. |
| Wrong slot/class/owner or full-inventory failed swap | Explicit rejection; inventory, equipment, derived stats and current HP remain unchanged. |
| Mixed modifiers and rounding/clamp boundaries | Exact fixture values match D09 precedence and numeric rules. |
| Max-HP increase/decrease while injured | Current HP follows the explicitly approved D15 rule; the tester must not choose between absolute HP, proportional HP or healing behavior. |
| Repeated equip/unequip roundtrip | The approved HP invariant holds; any healing from repeated swaps must be an explicit owner decision, not an arithmetic side effect. |
| Equipment command and damage/level-up/death in the same step | Outcome follows approved mutation order and combat eligibility. No implicit revival from a stat change. |
| Selected D14 replacement/disposal targets an equipped item | Outcome matches the approved ownership/lifecycle policy with no lost or duplicated item; unsupported operations are rejected. |

F11 cannot be VERIFIED with an unspecified current-HP or command-timing oracle. Numeric fixture correctness alone does not establish that an item offers a meaningful player choice.

## Test plan (not executed)
Equip/unequip roundtrip; full inventory; wrong slot; modifier order/clamps; max-HP change.

Include injured and dead actors, max-HP reduction below current HP, repeated swaps, incompatible-class items, no-op equip, two commands targeting the same item, and equip/damage/level-up ordering fixtures. At F15 verify equipment and current HP across save/reload and class selection using D07 ownership rules. Record a manual observation of the selected item's effect on combat; do not infer balance from a passing arithmetic test.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Show observable value and later trade-off potential; do not invent final item curves.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
