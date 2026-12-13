# V06 — Functional main menu and screen shell

Status: **DRAFT — no implementation authorization.** Wave: W1. Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
Current main menu is programmatically generated inside mvp_main.gd alongside game UI; quit/save retry, startup load failure and selection are already functional and must survive extraction.

## Dependencies and boundaries
- Direct prerequisites: V00; G1 UI interface; V15 normal launch integration.
- Existing feature/decision references: F13/F14/F15; MvpMain._ready/_build_shell/_attempt_checkpoint_and_quit
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `game/presentation/screens/menu/`
- `tests/unit/V06/`
- `tests/scenarios/V06/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Use existing authoritative models and events; no new gameplay mechanics.

## Actionable tasks
- V06-T01 — Implement reusable Control scene with title, Continue/Start routing, class/world/inventory access and Quit; theme states and keyboard focus. Compose original ambient background from separate layers, not a full screenshot.
- V06-T02 — Expose navigation intents only; V15 binds existing facade. Show profile unavailable and startup load failure without enabling commands, preserve close-window checkpoint/Retry Save & Quit and clear error states.
- V06-T03 — Test focus order, mouse/keyboard, back navigation, repeat click, disabled/failed loads and quit checkpoint outcomes; document navigation route and modal ownership.

## Acceptance criteria (not run)
- **V06-AC01:** Normal launch reaches menu; valid controls navigate, start and exit via existing application paths; no inactive decoration appears clickable.
- **V06-AC02:** Startup load error cannot overwrite save or launch; quit only on acknowledged save or existing explicit no-save startup failure policy; retry shows actual diagnostic.
- **V06-AC03:** Menu is usable at both sizes with no clipped label, lost focus or orphan modal; no gameplay simulation while browsing menu.

## Required evidence
Normal-launch full menu screenshot plus keyboard/mouse navigation recording; load failure and retry save screen capture with isolated save fixture.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
