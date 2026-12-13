# Feature index

`main` contains F00. Later work is collected on the MVP integration candidate. Existing feature evidence is linked below. Candidate-wide verification, open acceptance results, and required follow-up are tracked in the [MVP acceptance checklist](../MVP_ACCEPTANCE.md). [Delegated decisions](../decisions/DELEGATED-2026-12-13.md) · [Design](../GAME_DESIGN.md) · [Roadmap](../ROADMAP.md)

| ID | Feature | Direct dependencies | Status |
|---|---|---|---|
| F00 | [Project bootstrap, test runner and CI](F00-bootstrap.md) | — | INTEGRATED on `main`; baseline AC01–AC04 verified |
| F01 | [Content IDs and domain contracts](F01-content-contracts.md) | F00 | VERIFIED (AC01–AC04); not integrated into main |
| F02 | [HP, stats, damage and death](F02-combat-health.md) | F01 | VERIFIED (delegated decisions; [evidence](../verification/F02-F03-first-combat-core.md)) |
| F03 | [Targeting, movement and attack timing](F03-targeting-movement.md) | F02 | VERIFIED (delegated decisions; [evidence](../verification/F02-F03-first-combat-core.md)) |
| F04 | [Arena and enemy spawn](F04-arena-spawn.md) | F02, F03 | VERIFIED (delegated decisions; [evidence](../verification/F04-F06-arena-controllers.md)) |
| F05 | [Warrior idle controller](F05-warrior-idle.md) | F03, F04 | VERIFIED (delegated decisions; [evidence](../verification/F04-F06-arena-controllers.md)) |
| F06 | [Mage idle controller](F06-mage-idle.md) | F03, F04 | VERIFIED incl. T05 comparison (delegated decisions; [evidence](../verification/F04-F06-arena-controllers.md), [DEMO1](../verification/DEMO1-F12.md)) |
| F07 | [Wave and boss state machine](F07-conquest-waves.md) | F04, F02 | REVIEW on candidate. Dedicated wave regression passed. Normal progression evidence is tracked under F15. |
| F08 | [World selection and unlock](F08-world-selection.md) | F07 | REVIEW on candidate. Selection and unlock regressions exist. |
| F09 | [Endless farm](F09-endless-farm.md) | F07, F08 | REVIEW on candidate. Sustained farm and reload evidence pending. |
| F10 | [Loot and inventory](F10-loot-inventory.md) | F01, F02 | VERIFIED domain. Combat integration under F15 review. [Domain evidence](../verification/DEMO1-F12.md) |
| F11 | [Equipment and stat modifiers](F11-equipment.md) | F02, F10 | VERIFIED domain. UI integration under F14 and F15 review. [Domain evidence](../verification/DEMO1-F12.md) |
| F12 | [EXP and leveling](F12-exp-leveling.md) | F02, F01 | VERIFIED domain. Combat integration under F15 review. [Domain evidence](../verification/DEMO1-F12.md) |
| F13 | [Save and load](F13-persistence.md) | F07, F08, F09, F10, F11, F12 | REVIEW on candidate. Cross-system crash evidence pending. |
| F14 | [HUD, selection and feedback](F14-hud-selection.md) | F05, F06, F07, F08, F09, F10, F11, F12, F13 | REVIEW on candidate. Integrated rig and 1080p player observations pending. |
| F15 | [Vertical slice integration](F15-vertical-slice.md) | F00, F01, F02, F03, F04, F05, F06, F07, F08, F09, F10, F11, F12, F13, F14 | BLOCKED for acceptance. Seed 1 did not complete with either standard class. |
| F16 | [Balance and performance](F16-balance-performance.md) | F15 | Pending the full D08 matrix and target-device measurements. |

Dependencies are execution gates, not proof that an API exists. Owner approval and relevant decision/contract freeze are additional requirements. Proposed path ownership alone is not permission to create files; Phase 00 assignments are now recorded in [execution handoff](../PHASE00_EXECUTION.md). Shared files require Orchestrator serialization. Feature-owned test paths are tests/unit/<ID>/ and tests/integration/<ID>/ and tests/scenarios/<ID>/ when applicable. DRAFT -> READY -> IN_PROGRESS -> REVIEW -> VERIFIED -> INTEGRATED; BLOCKED is explicit. READY requires owner approval, dependencies and relevant decisions; VERIFIED requires independent evidence. Authorization and implementation do not imply verification.

See the [independent review](../INDEPENDENT_REVIEW.md) for the historical baseline. F06 uses the verified F05 comparison fixture. Contract and shared-composition work is serialized while feature-local work proceeds in parallel.
