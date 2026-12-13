# V00 — Art direction, UI design system and reference lock

Status: **DRAFT — no implementation authorization.** Wave: W0. Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
Reference R1 has a dark stone floor, layered red foliage, pillars, violet crystals, amber lanterns, gold accents and dark HUD; R2/R3 emphasize articulated black limbs and modular gear. Existing flat panel colors and placeholder art guide do not deliver that target. Do not silently replace the approved 90–105 px neutral player height or gold/blue class accents.

## Dependencies and boundaries
- Direct prerequisites: None; owner approval to begin; reference copies must be reconciled.
- Existing feature/decision references: F14; GAME_DESIGN rig/framing; placeholder style guide
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `docs/visual/art-bible/`
- `assets/ui/theme/`
- `tests/unit/V00/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Use existing authoritative models and events; no new gameplay mechanics.

## Actionable tasks
- V00-T01 — Inventory original references, obtain owner-confirmed exact bytes and SHA-256, and record review-only provenance. Draft annotated composition wireframes at 1920×1080 and 1280×720 (menu, classes, battle, inventory, world), with marked combat-safe area and HUD states.
- V00-T02 — Propose original palette, fonts/licensing, semantic color + icon rules, spacing, typography, contrast, art proportions, lighting priorities, minimum readable labels and focus/disabled/hover states. Resolve placeholder style-guide conflict; owner signs off revised token sheet before assets are made.
- V00-T03 — Once authorized, create a single reusable Theme resource and token documentation; create a sample Control state gallery, not a game screen substitute. Freeze asset naming, pivot/scale conventions and UI/actor/event interface register with Orchestrator.

## Acceptance criteria (not run)
- **V00-AC01:** R1/R2/R3 attached and individually traceable to owner source and exact hashes; owner explicitly signs visual board and deviations. If missing, BLOCKED.
- **V00-AC02:** Wireframes retain clear battle center and all legal existing actions; unsupported reference currency, skills, joystick and rebirth are absent or explicitly labelled future non-interactive concepts.
- **V00-AC03:** Theme state gallery demonstrates text contrast (proposed ≥4.5:1 for normal UI text), keyboard focus, disabled and selected states; no clipping at both target sizes. Owner confirms art/scale and tokens before W1.

## Required evidence
Annotated reference board and wireframes; state gallery screenshots after implementation; license register. Mockups labelled DESIGN, never runtime evidence.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
