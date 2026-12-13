# V08 — Live combat HUD and run controls

Status: **DRAFT — no implementation authorization.** Wave: W1. Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
Current side rails and text panels consume much space; layout signature includes inventory/stats/wave and rebuilds controls, risking focus/scroll churn. HUD lacks reference hierarchy. Real controls already exist for pause, speed, retry, leave, stop and inventory.

## Dependencies and boundaries
- Direct prerequisites: V00; frozen G1 UI read model; V15 composition.
- Existing feature/decision references: F07–F14; MvpMain._show_combat/_update_dynamic_hud/_dispatch; D16
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `game/presentation/hud/`
- `tests/unit/V08/`
- `tests/scenarios/V08/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Use existing authoritative models and events; no new gameplay mechanics.

## Actionable tasks
- V08-T01 — Build CanvasLayer/Control HUD: portrait/class+HP/EXP upper left, area/wave progress upper center, boss/enrage and feedback as needed, side navigation to supported panels and compact bottom run controls. Hide unapproved currencies/skills/quest/joystick; auto is informational (idle), not a new toggle. Use real area name.
- V08-T02 — Bind live model and run_progressed/snapshot; dynamic updates in-place, no full tree rebuild per HP/tick; separate conquest/farm/intermission/failed/paused states and legitimate command affordances. Derive time only from approved tick semantics; omit unsupported timer or power rating.
- V08-T03 — Reuse action IDs and completion/rejection handling; pending paused commands await next step, no optimistic success. Test manual pause, focus auto-pause, 1x/2x/4x, death/retry/leave/stop, save/reward feedback, duplicate click and stale model.

## Acceptance criteria (not run)
- **V08-AC01:** Visible HP/EXP/wave/boss/farm/cycle/level values match facade sample at recorded tick; no illustrative numbers, no fake skill buttons; combat center/spawn edges unobscured.
- **V08-AC02:** Controls perform exactly original legal actions; failure state offers Retry/Leave, manual pause remains manual; keyboard Escape, focus loss and speed policy unchanged.
- **V08-AC03:** Focus/scroll preserved through dynamic updates; no clipping at both sizes or duplicate submissions; rejected/queued/save-failed messages distinguish actual outcomes.

## Required evidence
HUD screenshots both classes, wave/intermission/farm/boss/enrage/paused/failed states; video with visible values and action completion trace; 720p/1080p.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
