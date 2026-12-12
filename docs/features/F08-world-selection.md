# F08 — World selection and unlock

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: World selection domain/application and unlock next area once.

Non-goals: No second playable area, traversable world or final UI.

## Dependencies and decisions
- Direct dependencies: [F07](F07-conquest-waves.md).
- Decision gates / open questions: D03, D05 and applicable D16 safe-boundary/lifecycle semantics. D07 ownership/data applies when defining the persistent unlocked-area snapshot, without pulling file I/O into this feature. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Validated ConquestCompleted from F07; stable area order/playable flag; unlocked set; application selection/start validation; AreaUnlocked identity; validated snapshot handoff to F13. UI cannot write unlocked state or bypass start validation.
- Proposed owned paths: game/domain/progression/world/; game/application/world/; game/content/world/
- Feature-local tests: tests/unit/F08/, tests/integration/F08/, tests/scenarios/F08/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F08-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F08-T02 — Define authored area order/playable flags and approved selection/start validation, including locked and unlocked-but-unplayable placeholder cases.
- F08-T03 — After T02/T04, independently verify acceptance, commands and reproducible evidence.
- F08-T04 — Consume accepted terminal outcomes idempotently; publish unlock identity and a validated state snapshot. Test stale/duplicate completion, invalid restored references and safe-boundary transitions; coordinate durable restore tests with F13 later.

## Acceptance criteria
- F08-AC01: An accepted successful conquest unlocks the next configured area once. Failed, duplicate, stale-generation or unrelated-area completion cannot grant a new unlock.
- F08-AC02: Locked, unknown or unplayable areas cannot start. The MVP next-area placeholder may display unlocked status but remains unplayable; this does not demonstrate a real farm-versus-next-map gameplay choice.
- F08-AC03: Selection and start obey approved D05/D16 safe-boundary rules and leave state unchanged on rejection; victory never changes active area automatically.
- F08-AC04: Invalid area order/references or restored snapshots fail validation without partially replacing the current valid unlocked set. Durable save/load behavior is verified with F13, not claimed from an in-memory snapshot test.

## Test plan (not executed)
First/duplicate/reordered completion; failed and stale-run completion; wrong source area; missing/last next-area reference; locked/unknown/unlocked-placeholder start; selection before/during/after a run; rejected selection preserving active area; valid and invalid restored unlocked snapshots. Coordinate stop-then-select races with F09 and reload/unlock idempotency with F13/F15; expected boundaries must cite the approved decisions.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Avoid implying second map content; keep area IDs stable.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
