# F04 — Arena and enemy spawn

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Create flat arena shell, edge spawning, enemy approach and baseline enemy attacks using shared combat commands.

Non-goals: No conquest state, endless farm or boss completion.

## Dependencies and decisions
- Direct dependencies: [F02](F02-combat-health.md), [F03](F03-targeting-movement.md).
- Decision gates / open questions: D11 (step/positions); D08 temporary enemy-count fixture. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Spawn request/result; instance and spawn identity; active/pending enemy queries; arena bounds; F03 movement, targeting and attack intents; F02 damage/death.
- Proposed owned paths: game/application/spawning/; game/controllers/enemies/; game/presentation/arena/; game/content/areas/
- Feature-local tests: tests/unit/F04/, tests/integration/F04/, tests/scenarios/F04/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F04-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F04-T02 — Create authored arena/spawn fixture; edge placement, approach and attack via F03 (no duplicate damage/movement logic); expose lifecycle counts to F07; add debug smoke.
- F04-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
Enemies spawn at configured edges and approach living player and deal valid damage through F03/F02, including lethal damage; no walls; valid unique spawn IDs; cleanup on run stop.

## Test plan (not executed)
Each edge; duplicate spawn request; cap/pending queue; no target/death; enemy attack range/cooldown; lethal enemy hit; restart cleanup.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Capture performance at increasing enemy counts and renderer configuration; cap/backpressure is a tuning decision.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
