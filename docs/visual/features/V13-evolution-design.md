# V13 — Evolution silhouette design only

Status: **DRAFT — no implementation authorization.** Wave: W2-D (optional). Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
R2/R3 show increasing armor/weapon silhouette and accent complexity with persistent black limbs. Their classes, art, names and exact shapes are not Void Rebirth scope.

## Dependencies and boundaries
- Direct prerequisites: V00,V02 display mapping; separate owner authorization; no runtime progression.
- Existing feature/decision references: GAME_DESIGN future evolution; R2/R3 third-party progression examples
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `docs/visual/evolution/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Design documents only. No runtime implementation.

## Actionable tasks
- V13-T01 — Sketch original Warrior/Mage silhouette progression possibilities on shared rig (number of forms TBD); preserve readable base body, class weapon language and original gear shapes.
- V13-T02 — Annotate attachment/motion reuse and progression readability; distinguish visual tiers of current items from hypothetical class evolution, no copy of third-party art/names.
- V13-T03 — Record decisions needed for unlock triggers, stat/animation changes, save ownership and future classes; no new scene, class or progression logic.

## Acceptance criteria (not run)
- **V13-AC01:** Original silhouette boards cite R2/R3 as review references, not shipping art; no exact third-party reproduction.
- **V13-AC02:** Existing Warrior/Mage baseline unchanged; possible evolution forms visibly distinguished without declaring an approved tier count or mechanics.
- **V13-AC03:** Design-only docs, no runtime Evolution button or V15 blocker.

## Required evidence
Static comparison silhouettes permitted only as DESIGN; owner sign-off on direction distinct from approving progression rules.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
