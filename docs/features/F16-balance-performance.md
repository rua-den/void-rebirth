# F16 — Balance and performance

Status: acceptance pending. The initial D08 seed-1 progression observation failed for both classes. The full seed matrix and rendered performance measurements remain pending. [MVP acceptance checklist](../MVP_ACCEPTANCE.md)

## Goal and non-goals
Goal: Tune authored values and profile against approved budgets, with repeatable baseline/candidate evidence.

Non-goals: No new mechanics, redesign or fabricated measurements.

## Dependencies and decisions
- Direct dependencies: [F15](F15-vertical-slice.md).
- Decision gates / open questions: D08 (numeric targets and workload); D04/D07/D16 for long-farm state, save and clock behavior. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Scenario fixtures; telemetry summary; benchmark environment and comparison schema.
- Proposed owned paths: game/content/balance/; tools/benchmarks/; docs/evidence/F16/
- Authored-value ownership: tune the existing canonical class/wave/item/equipment/progression definition through an explicit serialized path assignment from its owner. Do not duplicate those values into `game/content/balance/` or create an override layer merely because this proposed directory is listed. Create it only for an approved, nonduplicating data role.
- Feature-local tests: tests/unit/F16/, tests/integration/F16/, tests/scenarios/F16/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F16-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F16-T02 — Freeze approved workload/measurement protocol and capture baseline performance on the target machine.
- F16-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.
- F16-T04 — Run sustained farm/save and class balance scenarios across recorded seeds; inspect state and memory growth as well as pacing.
- F16-T05 — Tune only approved data, capture candidate comparisons, and rerun affected regressions; request a separate decision for any mechanic change.

T02 establishes comparable evidence; T04/T05 use that protocol; T03 independently verifies the final candidate. Earlier F04–F07 observations remain required; F16 is not the first profiling pass.

## Acceptance criteria
| ID | Scenario | Required evidence / gate |
|---|---|---|
| F16-AC01 | Rendered representative and worst approved workload | Mean FPS plus p95/p99 frame time, hitch observations and CPU/GPU timing where available; report unavailable counters explicitly. Compare with D08 budgets, never infer PASS from average FPS alone. |
| F16-AC02 | Sustained farm with loot, EXP, equipment and saves | Record RAM/VRAM, live/retained entities, pending spawns, event backlog, receipt/history retention, log growth and save size/latency. Bounded enemies alone is insufficient; state compaction/retention policy must preserve approved reward idempotency. |
| F16-AC03 | Slow frame, focus change or resume from suspend | Simulation progression versus real elapsed time follows D16 and the approved step/backlog policy; high rendered FPS cannot hide slower-than-required simulation or unintended catch-up rewards. |
| F16-AC04 | Both classes and multiple fixed/exploratory seeds | Record clear/death/reward rates, first useful reward and upgrade, and failure conditions against approved D08 targets. Do not manufacture parity or retention claims. |

Until workload, duration/warm-up/repetitions and numeric thresholds are approved, comparisons are exploratory and the acceptance verdict is BLOCKED or NOT_RUN. Preserve raw samples and exact baseline/candidate SHAs. A proposed 1080p/60 FPS target is not a measured result.

## Test plan (not executed)
Rendered release/exported build at 1080p with recorded enemy count, spawn rate, class, effects, UI and save workload; controlled warm-up and repeat runs; sustained farm state/memory/queue/receipt/save growth; frame-time tails and simulation progress; class reward/clear/death rates; affected regression. Keep headless logic throughput separate from rendered laptop performance.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Target laptop measurement must be actual, not inferred. Record the CPU model, RTX A1000 Mobile 4 GB VRAM, 32 GB RAM, OS, GPU driver, engine/renderer, display/VSync/frame cap, release build/export settings, power mode/AC status, relevant thermal conditions, background workload, seed, workload and known limitations. CPU model and power/thermal behavior are presently unverified; GPU/RAM labels alone do not establish feasibility. No hardware benchmark was executed in this documentation review.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
