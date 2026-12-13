# V05 — Layered arena and environment

Status: **DRAFT — no implementation authorization.** Wave: W1. Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
Current tiled SVG with gold rectangular outline, flat dark repeated pattern; no layered stone, props, ambient lighting or foreground. R1 shows slightly angled scene with open center and framed scenery. Existing game area is The Hollow Reach, not Ashen Forest.

## Dependencies and boundaries
- Direct prerequisites: V00; frozen projection and safe viewport bounds.
- Existing feature/decision references: F04; D15-d; project.godot; ArenaView._draw
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `game/presentation/environment/`
- `assets/tiles/`
- `tests/unit/V05/`
- `tests/scenarios/V05/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Use existing authoritative models and events; no new gameplay mechanics.

## Actionable tasks
- V05-T01 — Compose original ground tiles, broken masonry decals, center motif, edge dressing, crystals, red foliage, lantern props, shadow and lighting layers. Keep traversal flat and central combat floor readable; no baked characters/HUD or walls/collision.
- V05-T02 — Define visual-only projection and foot-based depth sort; keep authoritative world coords unchanged. Mark spawn edges and safe camera framing at both resolutions; props outside playfield or occlusion-safe (fade/low opacity). No misleading impassable path.
- V05-T03 — Test empty, sparse, full and boss/add workload; renderer-compatible effects with low-cost variants, texture memory budget proposal, stable resize and no HUD obscuring actors.

## Acceptance criteria (not run)
- **V05-AC01:** Real-time scene matches R1 composition principles (dark stone, red foliage, violet/amber contrast, open center); owner approves deviations/name; no concept screenshot used as background.
- **V05-AC02:** Every spawn edge and valid actor foot remains visible in accepted framing; depth order based on foot y; no collision/AI/position modification or visual fake paths.
- **V05-AC03:** At 1080p/720p with approved representative and boss workload, contrast supports actors and performance measured under V15; no unsupported renderer feature silently required.

## Required evidence
Empty arena and live 1x/full-wave/boss screenshots at both sizes; pan/resize and full spawn video; annotated layer isolation and original asset provenance.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
