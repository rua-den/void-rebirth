# V15 — Normal-launch integration and independent verification

Status: **DRAFT — no implementation authorization.** Wave: W5. Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
Normal launch currently wires MvpGame and one ArenaView through monolithic UI. Existing F15 seed 1 fails for both classes and rendered current-rig proof is missing. Integration must preserve the old entry points and functional run, not optimize for screenshots.

## Dependencies and boundaries
- Direct prerequisites: V01–V11,V14 verified; V00/G1 approved. V12/V13 excluded.
- Existing feature/decision references: F00–F16 especially F14/F15/F16; current mvp and arena composition
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `game/presentation/mvp/`
- `game/presentation/arena/`
- `tests/integration/V15/`
- `tests/scenarios/V15/`
- `docs/visual/evidence/V15/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Use existing authoritative models and events; no new gameplay mechanics.

## Actionable tasks
- V15-T01 — Orchestrator-only integrate feature scenes in dependency order into mvp_main and ArenaView, keep normal main scene and old debug/preview compatibility; connect one facade/clock, one UI action router, one presentation projection and one event bridge. Retire legacy drawing only after parity; no duplicate combat loop or static concept overlay.
- V15-T02 — Run baseline/candidate exact-seed scripted comparison on pinned engine/OS: trace tick, full actor refs/positions/HP/cooldowns/targets, event order/type/amount, reward/EXP/inventory/equipment/area/attempt/save fields; compare canonicalized state at same ticks and commands, not wall-clock FPS; classify mismatches. Execute F00 bootstrap, affected F01–F16 suites and F14 smoke; isolate saves.
- V15-T03 — Record actual normal launch menu→class→conquest→inventory→death/retry→stop/reload; both classes, 1x/2x/4x, focus/minimize/manual pause, boss/enrage/farm/placeholder. Fixture-only boss/farm clearly labelled and never replaces normal seed matrix. Capture baseline/candidate same framing and owner reference comparison at both sizes.
- V15-T04 — Independent Tester profiles rendered Windows RTX A1000, 4 GB VRAM, 32 GB RAM: representative/worst approved enemy/add load at 1080p and 720p, 1x/4x, proposed 60s warm-up + 120s sample and 30min sustained farm; record mean FPS, p95/p99 ms, hitches, sim tick rate, CPU/GPU, RAM/VRAM, instance/queue counts, save latency. Freeze thresholds with owner (60 FPS target, not measured). Reviewer checks same exact SHA, paths and evidence; owner signs visual direction separately.

## Acceptance criteria (not run)
- **V15-AC01:** Normal launch uses functional scenes and all existing controls, no static concept masquerading as runtime; no source changes outside approved allowlist, no combat/persistence rule drift; all parity comparisons equal at matched steps.
- **V15-AC02:** Existing regression suites and scene smoke executed on exact integrated SHA; record all FAIL/BLOCKED/NOT_RUN including baseline failures. No newly introduced failure; F15 canonical progression still independently BLOCKED until fixed by separate approved balance work.
- **V15-AC03:** Required screenshots/video demonstrate live data, actual animation, commands, reward and save/reload, boss/farm where possible. Owner approves reference comparison and deviations; missing original/reference attachment or current evidence blocks art approval.
- **V15-AC04:** Target-device measured performance and sustained bounds meet agreed budgets; no fabricated benchmark or headless substitute. Independent Tester PASS and Reviewer no open must-fix at same SHA; no main merge under this task.

## Required evidence
Exact-SHA evidence index, before/after screenshots, full uncut normal launch clips for both classes, labelled fixture clips, baseline/candidate deterministic traces, test logs, perf raw data and owner decision record.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
