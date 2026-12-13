# V04 — Enemy silhouettes, motion and boss readability

Status: **DRAFT — no implementation authorization.** Wave: W1. Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
ArenaView loads only grunt/swarmer/brute/warden idle_00 textures; all normal actors drawn at snapshot positions, boss red tint only. Earlier captures show red geometric heads and large purple boss.

## Dependencies and boundaries
- Direct prerequisites: V00 and G1 event interface frozen; V15 wiring later.
- Existing feature/decision references: F04/F07; D15-g/j; ArenaView._TEX_PATHS
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `game/presentation/enemies/`
- `assets/enemies/`
- `tests/unit/V04/`
- `tests/scenarios/V04/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Use existing authoritative models and events; no new gameplay mechanics.

## Actionable tasks
- V04-T01 — Original readable silhouettes for Grunt, Swarmer, Brute and Hollow Warden, with grounded pivots, relative size, shadows and HP anchor. Shape distinguishability without relying on color; violet threat accent subject to V00.
- V04-T02 — Create per-actor presentation node/cache keyed by generation + ActorRef; locomotion from displacement, attack/hurt/death from G1, enrage from accepted boss event/read model. Despawn/terminal cleanup; no additional enemies or boss abilities.
- V04-T03 — Test actor reuse, overlap, enrage once, four existing adds, death and administrative removal without false death/reward animation. Bounded instances at actual cap and bypass adds.

## Acceptance criteria (not run)
- **V04-AC01:** All four types recognizable in actual scenes without labels; swarmer quick, brute heavy, Warden dominant, health indicators legible when overlapped.
- **V04-AC02:** Distinct walk/attack/hurt/death cues tied to actual events; enrage visibly changes Warden once and adds are real spawn snapshots; no warning for invented AoE.
- **V04-AC03:** Actor position and spawn counts unchanged; no stale nodes/effects after retry, boss clear, stop or profile switch; no fake deaths on cleanup.

## Required evidence
Live clips waves 1,4,8 and actual wave 30 fixture, before/enrage/after; normal-wave and boss screenshot with actor/event counts. Debug fixture explicitly labelled; not normal progression proof.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
