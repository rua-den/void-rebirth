# F16 — Balance and performance

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Tune authored values and profile against approved budgets, with repeatable baseline/candidate evidence.

Non-goals: No new mechanics, redesign or fabricated measurements.

## Dependencies and decisions
- Direct dependencies: [F15](F15-vertical-slice.md).
- Decision gates / open questions: D08 (numeric targets and workload). See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Scenario fixtures; telemetry summary; benchmark environment and comparison schema.
- Proposed owned paths: game/content/balance/; tools/benchmarks/; docs/evidence/F16/
- Feature-local tests: tests/unit/F16/, tests/integration/F16/, tests/scenarios/F16/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F16-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F16-T02 — Agree workloads/budgets; measure baseline and candidates; tune data within approved boundaries; rerun regressions.
- F16-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
Approved performance and balance thresholds met or explicit FAIL/BLOCKED; both classes compared with multiple seeds; raw evidence retained.

## Test plan (not executed)
FPS/frame time at 1080p and documented enemy counts; long farm memory; class reward/clear/death rates; full regression.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Target laptop measurement must be actual, not inferred; record hardware, engine, renderer, seed, build, workload and known limitations.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
