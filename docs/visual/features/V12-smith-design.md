# V12 — Smith design only

Status: **DRAFT — no implementation authorization.** Wave: W1-D (optional). Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
Reference R1 has Smith navigation but no approved enhancement/crafting economy in current game.

## Dependencies and boundaries
- Direct prerequisites: V00; separate owner authorization for design scope; no runtime dependencies.
- Existing feature/decision references: GAME_DESIGN later scope; D14 no crafting/selling; D13 deferred
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `docs/visual/smith/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Design documents only. No runtime implementation.

## Actionable tasks
- V12-T01 — Draft a clearly labelled future wireframe and user flow: entry, item preview, compare/confirm/error states as questions, not working UI.
- V12-T02 — Record decisions needed: resources/costs, success/failure, item identity, stat authority, persistence/recovery and abuse boundaries; no assumed prices or odds.
- V12-T03 — Owner reviews design separately; no scene/assets/runtime navigation or implementation task generated.

## Acceptance criteria (not run)
- **V12-AC01:** Design labelled CONCEPT/NOT IMPLEMENTED; no executable change, no costs/upgrade rules presented as accepted.
- **V12-AC02:** Every proposed mechanic recorded as unresolved owner decision and mapped to future domain boundaries.
- **V12-AC03:** Not a V15 runtime dependency; main menu/HUD has no active Smith button.

## Required evidence
Annotated static wireframe allowed only for this explicitly design-only scope, with provenance and decision list.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
