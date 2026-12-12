# F05 — Warrior idle controller

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Bounded patrol, approach, attack and chain nearby targets; first playable debug prototype.

Non-goals: No Mage, full waves, loot, manual control or final visuals.

## Dependencies and decisions
- Direct dependencies: [F03](F03-targeting-movement.md), [F04](F04-arena-spawn.md).
- Decision gates / open questions: D02 (death stops decisions); D11 (commands); class fixture under D08. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Read actor/target snapshot; emit Move/Attack intents through F03; patrol radius and fallback.
- Proposed owned paths: game/controllers/idle/warrior/; game/content/classes/warrior/; game/presentation/debug/warrior/
- Feature-local tests: tests/unit/F05/, tests/integration/F05/, tests/scenarios/F05/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F05-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F05-T02 — Implement patrol/search/approach/attack/retarget; expose one-enemy and multi-enemy debug scene; add scenarios.
- F05-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
Patrol is bounded in no-target state; valid nearby chained target selected without forced center return; dead player stops intents.

## Test plan (not executed)
No targets; distant target/radius boundary; target dies; chained kills; death; repeat seeded smoke.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Measure responsiveness and kills/minute with fixture; clarify pursuit radius versus patrol radius before READY.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
