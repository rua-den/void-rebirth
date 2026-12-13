# Feature index

Status: Phase 00 OWNER-AUTHORIZED on 2026-12-13. F00 and F01 are VERIFIED (not yet merged into main); Phase 00 is complete. MVP decisions were delegated by the owner on 2026-12-13 ([record](../decisions/DELEGATED-2026-12-13.md)); Phase 01+ proceeds under that delegation. F02–F16 remain DRAFT. See [design](../GAME_DESIGN.md), [owner decisions](../DECISIONS.md#owner-approval--2026-12-13), [architecture](../ARCHITECTURE.md) and [roadmap](../ROADMAP.md). IDs F00–F16 are retained from the original inventory.

| ID | Feature | Direct dependencies | Status |
|---|---|---|---|
| F00 | [Project bootstrap, test runner and CI](F00-bootstrap.md) | — | VERIFIED (AC01–AC04); not integrated |
| F01 | [Content IDs and domain contracts](F01-content-contracts.md) | F00 | VERIFIED (AC01–AC04); not integrated into main |
| F02 | [HP, stats, damage and death](F02-combat-health.md) | F01 | VERIFIED (delegated decisions; [evidence](../verification/F02-F03-first-combat-core.md)) |
| F03 | [Targeting, movement and attack timing](F03-targeting-movement.md) | F02 | VERIFIED (delegated decisions; [evidence](../verification/F02-F03-first-combat-core.md)) |
| F04 | [Arena and enemy spawn](F04-arena-spawn.md) | F02, F03 | VERIFIED (delegated decisions; [evidence](../verification/F04-F06-arena-controllers.md)) |
| F05 | [Warrior idle controller](F05-warrior-idle.md) | F03, F04 | VERIFIED (delegated decisions; [evidence](../verification/F04-F06-arena-controllers.md)) |
| F06 | [Mage idle controller](F06-mage-idle.md) | F03, F04 | VERIFIED incl. T05 comparison (delegated decisions; [evidence](../verification/F04-F06-arena-controllers.md), [DEMO1](../verification/DEMO1-F12.md)) |
| F07 | [Wave and boss state machine](F07-conquest-waves.md) | F04, F02 | VERIFIED with open gaps (30% wave heal, enraged speed/interval, shuffle RNG stream, enemies left on failure; [evidence](../verification/DEMO1-F12.md)) |
| F08 | [World selection and unlock](F08-world-selection.md) | F07 | DRAFT |
| F09 | [Endless farm](F09-endless-farm.md) | F07, F08 | DRAFT |
| F10 | [Loot and inventory](F10-loot-inventory.md) | F01, F02 | VERIFIED domain only, not yet wired into combat (delegated decisions; [evidence](../verification/DEMO1-F12.md)) |
| F11 | [Equipment and stat modifiers](F11-equipment.md) | F02, F10 | VERIFIED domain only, not yet wired into UI (delegated decisions + addenda; [evidence](../verification/DEMO1-F12.md)) |
| F12 | [EXP and leveling](F12-exp-leveling.md) | F02, F01 | VERIFIED domain only, not yet wired into combat (delegated decisions; [evidence](../verification/DEMO1-F12.md)) |
| F13 | [Save and load](F13-persistence.md) | F07, F08, F09, F10, F11, F12 | DRAFT |
| F14 | [HUD, selection and feedback](F14-hud-selection.md) | F05, F06, F07, F08, F09, F10, F11, F12, F13 | DRAFT |
| F15 | [Vertical slice integration](F15-vertical-slice.md) | F00, F01, F02, F03, F04, F05, F06, F07, F08, F09, F10, F11, F12, F13, F14 | DRAFT |
| F16 | [Balance and performance](F16-balance-performance.md) | F15 | DRAFT |

Dependencies are execution gates, not proof that an API exists. Owner approval and relevant decision/contract freeze are additional requirements. Proposed path ownership alone is not permission to create files; Phase 00 assignments are now recorded in [execution handoff](../PHASE00_EXECUTION.md). Shared files require Orchestrator serialization. Feature-owned test paths are tests/unit/<ID>/ and tests/integration/<ID>/ and tests/scenarios/<ID>/ when applicable. DRAFT -> READY -> IN_PROGRESS -> REVIEW -> VERIFIED -> INTEGRATED; BLOCKED is explicit. READY requires owner approval, dependencies and relevant decisions; VERIFIED requires independent evidence. Authorization and implementation do not imply verification.

See the [independent review](../INDEPENDENT_REVIEW.md) for the historical baseline and the [Phase 00 gates](../ROADMAP.md#phase-00-entry-and-exit) for current authorization. F06 has an additional verification prerequisite: the verified F05 comparison fixture. The implementation DAG remains unchanged. Contract and shared-composition work is serialized even when feature-local work proceeds in parallel. D14–D16 remain unresolved; the Phase 00 approval does not promote their gameplay consumers.
