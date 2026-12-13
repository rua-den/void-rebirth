# F04 — Arena and enemy spawn

Status: VERIFIED at d1ab671 under owner delegation 2026-12-13 (decisions DELEGATED, pending owner review). Evidence: [F04-F06 verification](../verification/F04-F06-arena-controllers.md).

## Goal and non-goals
Goal: Create flat arena shell, edge spawning, enemy approach and baseline attacks through F03's application host; deliver the first executable combat composition increment.

Non-goals: No conquest state, endless farm or boss completion.

## Dependencies and decisions
- Direct dependencies: [F02](F02-combat-health.md), [F03](F03-targeting-movement.md).
- Decision gates / open questions: D11 (step/positions/spawn lifecycle), D15 (enemy attack/collision semantics), applicable D16 (stop/pause/clock behavior); D08 temporary enemy-count/cap fixture. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Spawn request/result scoped to run/attempt; instance and spawn identity; active/pending enemy queries; arena bounds; F03 application intent/step/snapshot interface; F02 damage/death. A spawn request has an explicit accepted/deferred/rejected/cancelled result according to the approved contract; pending work cannot disappear silently from wave accounting.
- Proposed owned paths: game/application/spawning/; game/controllers/enemies/; game/presentation/arena/; game/content/areas/; first minimal increment in game/application/composition/ via one Orchestrator-delegated writer.
- Feature-local tests: tests/unit/F04/, tests/integration/F04/, tests/scenarios/F04/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F04-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F04-T02 — Create authored arena/spawn fixtures, edge placement, unique generation-scoped IDs and active/pending lifecycle accounting; test capacity and accepted failure/backpressure behavior headlessly.
- F04-T03 — After T02/T04/T05, independently verify acceptance and report exact fixtures, commands, environment and tested SHA.
- F04-T04 — Implement enemy intentions through F03's accepted application host, reusing movement/range/cooldown/F02 damage rules. Test living-target approach, lethal attacks and cleanup.
- F04-T05 — Integrate minimal arena presentation and the first composition root with the accepted F03 host; add rendered smoke and an early workload observation. Orchestrator assigns the shared composition/config edits to one writer. F05/F06 reuse this composition; F15 later extends it rather than introducing the first run loop.

## Acceptance criteria
- F04-AC01: Approved spawn fixtures place enemies at the configured edges of a flat wall-free arena; duplicate/stale requests do not add a second actor or corrupt active/pending counts.
- F04-AC02: Enemies approach living targets and deliver valid attacks through the F03 host/F02 authority, including lethal damage. Enemy behavior does not duplicate movement, cooldown or damage resolution.
- F04-AC03: Active actors and pending requests obey approved caps and backpressure/cancellation rules. Failed/deferred spawns remain accounted for so F07 cannot clear early or wait forever on an unreported lost request.
- F04-AC04: Stop/restart cleans actors, pending spawns, delayed attacks and subscriptions; events from the prior run cannot affect the new one. Presentation observes the accepted authoritative position and never drives a parallel simulation.
- F04-AC05: Minimal combat composition is executable before Phase 01 exit, with headless functional and rendered smoke evidence separately identified. Early profiling records workload and observed limits; it is not a 1080p/60 qualification.

## Test plan (not executed)
Each edge/corner according to the approved placement policy; duplicate request; zero/maximum/exceeded capacity; pending request deferred/rejected/cancelled; accepted spawn failure; no target/death; exact enemy attack range/cooldown; lethal hit; restart while spawns or attacks are pending; stale prior-run callback; repeated start/stop without growing actors/subscriptions. Verify pending/live accounting with F04's frozen spawn-accounting contract fixture; actual F07 integration is checked later and cannot be a backward prerequisite for F04. Record rendered frame time plus simulation progress at increasing approved fixture counts.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Capture performance at increasing enemy counts and renderer configuration; cap/backpressure is a tuning decision.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
