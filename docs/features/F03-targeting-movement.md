# F03 — Targeting, movement and attack timing

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Shared movement/target lifecycle and cooldown/range validation for both controllers.

Non-goals: No class-specific patrol logic, VFX or manual controller.

## Dependencies and decisions
- Direct dependencies: [F02](F02-combat-health.md).
- Decision gates / open questions: D11 (step/command slice). See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Intent validation; target acquisition query; movement/cooldown state; attack resolution via F02.
- Proposed owned paths: game/domain/combat/targeting/; game/domain/combat/movement/; game/domain/combat/actions/
- Feature-local tests: tests/unit/F03/, tests/integration/F03/, tests/scenarios/F03/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F03-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F03-T02 — Define deterministic tie break; implement target validation, bounded movement primitive and attack/cast timing; add lifecycle tests.
- F03-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
Invalid/dead targets cannot be hit; out-of-range and cooldown actions rejected; valid attack uses F02; step rate independent of rendering.

## Test plan (not executed)
Target disappears between selection/resolution; tie ordering; range edge; cooldown boundary; no duplicate damage.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Profile target lookup under growing actor counts; avoid per-frame all-pairs scanning without evidence.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
