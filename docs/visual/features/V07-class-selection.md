# V07 — Class selection with live previews

Status: **DRAFT — no implementation authorization.** Wave: W2. Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
Current class panel uses static idle SVG portraits, while live arena uses shared rig. This is a consistency gap, not permission to add classes.

## Dependencies and boundaries
- Direct prerequisites: V00,V01; use V06 navigation contract; V02/V03 combined verification in V15.
- Existing feature/decision references: F05/F06/F13/F14; independent CharacterId; current _class_portrait
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `game/presentation/screens/classes/`
- `tests/unit/V07/`
- `tests/scenarios/V07/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Use existing authoritative models and events; no new gameplay mechanics.

## Actionable tasks
- V07-T01 — Create Warrior and Mage cards with live instanced V01 rig preview, idle animation and class identity copy derived from approved behavior; show actual level and selected profile.
- V07-T02 — Bind available_characters/selected_character_id; send select_character(class_id) only in MENU; handle accepted/rejected result and restore focus; preview uses no host or persistence mutations.
- V07-T03 — Test profile separation, repeat selection, unavailable profile, stale response and return from run; integrate V02 gear and V03 preview if available without dependency cycle.

## Acceptance criteria (not run)
- **V07-AC01:** Both class cards show visibly distinct live rig poses, no static full-character concept substituted; preview cannot advance combat.
- **V07-AC02:** Select Warrior then Mage then Warrior; correct level/gear/unlocks and character identity preserved; no selection mid-run.
- **V07-AC03:** Mouse/keyboard focus, selected/disabled state and 1080p/720p text readability pass; only two playable classes.

## Required evidence
Continuous selection/preview animation and normal launch into each class; before/after profile evidence with actual read-model values.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
