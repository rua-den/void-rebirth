# V11 — World and area selection

Status: **DRAFT — no implementation authorization.** Wave: W1. Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
Current list area buttons use selectable/playable flags. R1 area label and fantasy setting can inspire a navigation card, not additional maps. area_01 The Hollow Reach only; area_02 Coming soon.

## Dependencies and boundaries
- Direct prerequisites: V00; G1 UI contract; V06 navigation interface.
- Existing feature/decision references: F08/F09/F14; D04,D05; MvpGame.select_area/start_run
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `game/presentation/screens/world/`
- `tests/unit/V11/`
- `tests/scenarios/V11/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Use existing authoritative models and events; no new gameplay mechanics.

## Actionable tasks
- V11-T01 — Create original world selection Control with real area ID/name, progression state and locked/playable/unlocked-but-coming-soon cards; no traversable world, no fake map nodes.
- V11-T02 — Use areas/unlocked/selectable/playable read model, selected character, MENU-only select_area and validated start_run; show conquest vs farm without duplicating unlock logic.
- V11-T03 — Test locked, playable, unlocked placeholder, repeated selection, mid-run rejection, stop-to-menu, saved unlock and per-character isolation; use labelled debug unlock fixture if needed.

## Acceptance criteria (not run)
- **V11-AC01:** area_01 launch works in valid state; area_02 remains nonplayable even after legitimate unlock; no automatic travel or additional map.
- **V11-AC02:** Unlock and farm status match facade and survive reload; switching character updates area state; no UI mutation of progression.
- **V11-AC03:** Clear selected/locked/coming-soon text+icon, keyboard/mouse navigation and responsive layout at both sizes.

## Required evidence
World screen before/after actual unlock or clearly labelled fixture; video menu→area→start, stop, reload and disabled placeholder interaction.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
