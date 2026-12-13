# F07 — Wave and boss state machine

Status: VERIFIED at 772fe70 with open gaps (see verification) under owner delegation 2026-12-13. Evidence: [verification](../verification/DEMO1-F12.md).

## Goal and non-goals
Goal: First conquest of 30 waves, boss at 30, explicit victory/failure and event identity.

Non-goals: No world unlock mutation, farm or loot inventory.

## Dependencies and decisions
- Direct dependencies: [F04](F04-arena-spawn.md), [F02](F02-combat-health.md).
- Decision gates / open questions: D01, D02, D03; D11 ordering/identity, applicable D15 boss/attack fixture and D16 lifecycle. D02/D06 reward-entitlement rules must be reconciled before reward consumers integrate with retry. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Pending/live counts and spawn outcomes from F04; death events from F02; run/attempt/wave IDs; ConquestCompleted event with validated terminal outcome. Application drives this state machine through the accepted simulation host; it does not introduce another clock.
- Proposed owned paths: game/domain/waves/conquest/; game/application/conquest/; game/content/waves/
- Feature-local tests: tests/unit/F07/, tests/integration/F07/, tests/scenarios/F07/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F07-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F07-T02 — Define approved state transitions and pure fixtures for pending/live accounting, ordinary waves, wave 30, boss outcome and retry identity; include canonical 30-wave data separately from the short debug scenario.
- F07-T03 — After T02/T04, independently verify acceptance with exact fixtures, commands and tested SHA.
- F07-T04 — Integrate spawn schedule/outcome and death events through the accepted application host; implement terminal publication, stop/retry cleanup and stale-generation rejection. Record the event sequence that later reward/unlock/checkpoint consumers must follow.

## Acceptance criteria
- F07-AC01: The canonical first-conquest fixture executes exactly 30 waves with the approved boss fixture at wave 30; a short debug run cannot substitute for this result.
- F07-AC02: Completion occurs only when D01's required scheduled/live/pending obligations are satisfied. Deferred/failed/cancelled spawns follow the accepted F04 outcome policy and cannot silently trigger victory or an unexplained permanent wait.
- F07-AC03: A run publishes one terminal outcome and at most one logical ConquestCompleted event identity according to D02/D03; repeated delivery preserves that identity. Same-step player/boss death, boss adds and the last ordinary enemy resolve to the exact owner-approved ordering; no victory-first or failure-first rule is assumed here.
- F07-AC04: Retry follows approved wave/attempt identity and cleanup rules. Prior-run death/completion events, old scheduled spawns and duplicate terminal requests cannot alter the new attempt.
- F07-AC05: The approved terminal/retry sequence exposes sufficient identity to distinguish a duplicate delivery from a legitimate new entitlement before F10/F12/F13 integrate; this feature does not award rewards or mutate world unlocks.

## Test plan (not executed)
Last live enemy with pending spawn; zero-live interval between scheduled spawns; accepted failed/cancelled spawn behavior; wave 1/29/30 boundaries; boss with required adds; same-step player/boss and player/last-enemy death; duplicate/reordered death/completion; abort before/after terminal resolution; retry while old callbacks remain; stale generation after restart. Assert the approved event order and one terminal outcome, not merely the final wave counter. Integrate durable interruption/reload cases with F13/F15 when available.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Measure wave duration and live count; stable short fixtures cannot substitute for canonical integration.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
