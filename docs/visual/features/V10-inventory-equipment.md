# V10 — Inventory, equipment and stats screen

Status: **DRAFT — no implementation authorization.** Wave: W3. Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
Current list panel uses template IDs, three slots, scroll and two-step discard. It is functional but visually low hierarchy and can crowd arena. No shop, currency or enhancement.

## Dependencies and boundaries
- Direct prerequisites: V00,V02; G1 command/read-model contract; V06/V08 navigation.
- Existing feature/decision references: F10/F11/F12/F13/F14; D06,D14,D15-h; _build_inventory_panel
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `game/presentation/screens/inventory/`
- `tests/unit/V10/`
- `tests/scenarios/V10/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Use existing authoritative models and events; no new gameplay mechanics.

## Actionable tasks
- V10-T01 — Build original inventory grid/list and equipment slots weapon/armor/trinket; map icons from V02, show real capacity, template labels and authoritative current HP/ATK/DEF, no invented quality/stats. Read catalog metadata only when exposed; stat comparison only if actual authoritative calculation available, otherwise omit.
- V10-T02 — Bind equip/unequip/discard/confirm/cancel to facade and item_instance_id/action_id; explicit queued/rejected/committed states, keep confirmation scoped to selected character/run. Preserve scroll/focus, close on failed state/boundary as existing policy.
- V10-T03 — Test starter drop, swap full pack, failed full-pack unequip, cancel/confirm discard, unknown/duplicate/stale action, equip while paused and reload. Verify committed gear appearance through V02.

## Acceptance criteria (not run)
- **V10-AC01:** Capacity and equipped entries match real model (24 current fixture, not a new mechanic); no auto-equip, duplicate items or unapproved currency/upgrade; equip/unequip results correct.
- **V10-AC02:** Queued commands remain pending until phase 0 completion; failed actions leave model unchanged; discard confirmation is cancellable, single-use and invalidated across boundaries.
- **V10-AC03:** Both resolutions support all actions without clipping/arena obstruction in default closed state; save reload matches independent character gear/stat model.

## Required evidence
Normal launch footage of actual loot, equip/swap, unequip rejection/full pack, cancel/confirm, paused action and reload; screenshots before/after with event/result trace.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
