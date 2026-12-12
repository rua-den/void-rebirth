# F15 — Vertical slice integration

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Compose approved features into complete canonical MVP; cross-system regression and manual playtest.

Non-goals: No scope expansion or post-MVP progression.

## Dependencies and decisions
- Direct dependencies: [F00](F00-bootstrap.md), [F01](F01-content-contracts.md), [F02](F02-combat-health.md), [F03](F03-targeting-movement.md), [F04](F04-arena-spawn.md), [F05](F05-warrior-idle.md), [F06](F06-mage-idle.md), [F07](F07-conquest-waves.md), [F08](F08-world-selection.md), [F09](F09-endless-farm.md), [F10](F10-loot-inventory.md), [F11](F11-equipment.md), [F12](F12-exp-leveling.md), [F13](F13-persistence.md), [F14](F14-hud-selection.md).
- Decision gates / open questions: All relevant approved MVP decisions. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Composition root, command/event order, checkpoint/reward identity, full run scenario.
- Proposed owned paths: game/application/composition/; tests/scenarios/F15/
- Feature-local tests: tests/unit/F15/, tests/integration/F15/, tests/scenarios/F15/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F15-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F15-T02 — Wire modules through contracts; run both classes; validate canonical 30-wave conquest, farm, unlock, equip, save/load and death/retry; collect evidence.
- F15-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
Both classes complete approved seeded scenario; boss unlocks once, remain farming, valid progression persists; regressions and manual smoke pass.

## Test plan (not executed)
Same-step boss/player death; repeated event; inventory full; interrupted save; reload; locked selection; both classes; long farm.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Collect session metrics and performance observations; no fun/balance claim from tests alone.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
