# V02 — Modular gear and visible equipment

Status: **DRAFT — no implementation authorization.** Wave: W2. Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
Current WeaponGlyph/GearGlyph draw fixed class gear, not equipped template IDs. Nine item templates span weapon/armor/trinket; shared weapon IDs are not a reason to change class attacks (Mage must still cast).

## Dependencies and boundaries
- Direct prerequisites: V01; V00 asset tokens; frozen equipment display mapping.
- Existing feature/decision references: F10/F11/F14; ItemCatalog.fixture; MvpGame.get_read_model equipment
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `assets/characters/`
- `game/presentation/characters/gear/`
- `tests/unit/V02/`
- `tests/scenarios/V02/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Use existing authoritative models and events; no new gameplay mechanics.

## Actionable tasks
- V02-T01 — Create original component assets and ASSET.md per set: fallback/default class look, weapon and armor layers by tier/template, optional trinket accent. Map IDs rusted_blade/iron_falchion/warden_edge, patched_hide/ironbound_mail/hollow_plate, bone_charm/ember_sigil/void_shard to class-appropriate display variants; no item rename or stat change. Use distinct Mage staff rendering for shared weapon template, owner review.
- V02-T02 — Apply only committed equipment read-model changes by selected CharacterId and template ID, mount at V01 anchors, handle empty/unknown fallback, swap/unequip/reload; no class switch, no inventory write from rig.
- V02-T03 — Build asset contact sheet + harness using real catalog IDs; verify equip pending/rejected does not falsely update gear. Publish display mapping API for V10.

## Acceptance criteria (not run)
- **V02-AC01:** All nine current IDs plus empty slot map to original asset or documented deliberate fallback; class silhouette readable with no weapon/armor and tier changes recognizable at arena scale.
- **V02-AC02:** Equip/swap/unequip changes gear only after authoritative completion; full-pack failed unequip leaves same appearance; reload restores correct per-character gear.
- **V02-AC03:** Two facings and attack/cast/run poses retain mounts and do not alter radius, reach, cooldown, damage or stats beyond original equip command.

## Required evidence
Contact sheet with IDs and pivots; same-character before/after normal gameplay captures for weapon/armor, failed unequip and reload; continuous equip sequence, not image overlays.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
