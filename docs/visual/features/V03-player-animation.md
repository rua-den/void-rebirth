# V03 — Player locomotion and action animation

Status: **DRAFT — no implementation authorization.** Wave: W2. Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
Current Pose enum IDLE/RUN/ATTACK/DASH/CAST; sine-based motion; action is triggered after ATTACK_HIT with only attacker ref, no hurt/death. The approved combat is instant, not animation-timed.

## Dependencies and boundaries
- Direct prerequisites: V01 and frozen resolved-event seam (G1); V02 not required for authoring; verify combined gear later.
- Existing feature/decision references: F03/F05/F06/F14; D15-a/c/d/e/f, D16
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `game/presentation/characters/animation/`
- `tests/unit/V03/`
- `tests/scenarios/V03/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Use existing authoritative models and events; no new gameplay mechanics.

## Actionable tasks
- V03-T01 — Define pose graph/AnimationPlayer or transform curves for idle, run, attack, cast, hit, death; class-distinct anticipatory silhouette and recovery without suggesting a delayed hit. Use snapshot displacement/target direction where authoritative; no root motion.
- V03-T02 — Consume G1 ordered resolved hit/death notifications. Define death > hit > attack/cast > locomotion priority and bounded coalescing at 2x/4x; death visual may outlive removed actor but is noninteractive and cleared on retry/profile boundary. Keep dash in preview only.
- V03-T03 — Define paused visual behavior (freeze combat motion; UI remains usable) and resume/reset on D16; do not control engine-wide time scale or trigger simulation from animations. Add duplicate and missing-target/terminal-step tests.

## Acceptance criteria (not run)
- **V03-AC01:** Both classes show continuous idle/run where applicable, melee attack vs center cast, hurt and death from actual events; Mage does not start pursuing because of animation.
- **V03-AC02:** No resolved hit is delayed by pose, rejected attack does not fabricate impact; verify events/tick parity and no old pose/effect after retry/stop/class switch.
- **V03-AC03:** At 1x/2x/4x and manual/focus pause/resume, pose policy is consistent; visual backlog bounded, no stuck pose or extra combat step.

## Required evidence
Normal-launch continuous clips for Warrior/Mage and death/retry; optional pose contact sheet clearly PREVIEW; annotated timeline with event tick and animation cue.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
