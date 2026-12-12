# F06 — Mage idle controller

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Center-based ranged casting with observable behavior distinct from Warrior.

Non-goals: No advanced spells/skill tree, final AoE or final VFX.

## Dependencies and decisions
- Direct dependencies: [F03](F03-targeting-movement.md), [F04](F04-arena-spawn.md).
- Decision gates / open questions: D02 (death stops decisions); D11 (commands); class fixture under D08. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Read actor/target snapshot; emit Cast intent; use range and cooldown contract.
- Proposed owned paths: game/controllers/idle/mage/; game/content/classes/mage/; game/presentation/debug/mage/
- Feature-local tests: tests/unit/F06/, tests/integration/F06/, tests/scenarios/F06/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F06-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F06-T02 — Implement center hold/recovery policy; select valid targets and cast; compare controller behavior to Warrior fixture.
- F06-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
Mage stays near center according to approved tolerance, attacks valid targets in range, does not copy Warrior patrol, stops on death.

## Test plan (not executed)
No targets; target leaves range; casting cooldown; displacement; death; class behavior comparison.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Measure casts/minute, kills/minute and survival versus Warrior; no forced parity claim.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
