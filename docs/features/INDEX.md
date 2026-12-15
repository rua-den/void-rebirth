# Feature index — V1 Foundation integrated

Updated 2026-12-15. Merged base `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`; [post-merge CI](https://github.com/rua-den/void-rebirth/actions/runs/49465088821) PASS. Current integration status supersedes dated pre-integration status headers in individual specs; retain their original criteria, decisions and evidence. INTEGRATED means code in main, not complete criterion-level VERIFIED or public release acceptance. [Current acceptance ledger](../MVP_ACCEPTANCE.md) · [delegated rules](../decisions/DELEGATED-2026-12-13.md) · [roadmap](../ROADMAP.md).

| ID | Feature | Dependencies | Status / evidence |
|---|---|---|---|
| F00 | [Project bootstrap / runner](F00-bootstrap.md) | — | INTEGRATED — 2 CI tests — Pinned import, controls, smoke |
| F01 | [Content contracts](F01-content-contracts.md) | F00 | INTEGRATED — 45 CI tests — Validated definitions, identity and step envelope |
| F02 | [HP, stats, damage, death](F02-combat-health.md) | F01 | INTEGRATED — 32 CI tests — Authoritative combat rules |
| F03 | [Targeting and movement](F03-targeting-movement.md) | F02 | INTEGRATED — 66 CI tests — Fixed-step host and phase-scoped query |
| F04 | [Arena and spawning](F04-arena-spawn.md) | F02, F03 | INTEGRATED — 29 CI tests — Session and scoped spawn lifecycle |
| F05 | [Warrior idle](F05-warrior-idle.md) | F03, F04 | INTEGRATED — 22 CI tests — Melee intent source |
| F06 | [Mage idle](F06-mage-idle.md) | F03, F04 | INTEGRATED — 21 CI tests — Center-cast source |
| F07 | [Conquest waves / boss](F07-conquest-waves.md) | F04, F02 | INTEGRATED — 35 CI tests — Plus 2 F07_CANONICAL tests; fixture not ordinary seed matrix |
| F08 | [World selection](F08-world-selection.md) | F07 | INTEGRATED — 5 CI tests — Playable area and non-playable placeholder |
| F09 | [Endless farm](F09-endless-farm.md) | F07, F08 | INTEGRATED — 4 CI tests — Sustained native reload separate |
| F10 | [Loot and inventory](F10-loot-inventory.md) | F01, F02 | INTEGRATED — 48 CI tests — Delivery, pack, entitlements |
| F11 | [Equipment](F11-equipment.md) | F02, F10 | INTEGRATED — 36 CI tests — Three slots, modifiers and committed gear mapping |
| F12 | [EXP and leveling](F12-exp-leveling.md) | F02, F01 | INTEGRATED — 22 CI tests — Progression rules |
| F13 | [Persistence](F13-persistence.md) | F07, F08, F09, F10, F11, F12 | INTEGRATED — 25 CI tests — Recovery and independent saves; crash/device matrix open |
| F14 | [HUD and selection](F14-hud-selection.md) | F05, F06, F07, F08, F09, F10, F11, F12, F13 | INTEGRATED — 20 CI tests — Normal UI, lifecycle and feedback |
| F15 | [Vertical slice](F15-vertical-slice.md) | F00–F14 | INTEGRATED — 20 CI tests — Facade/lifecycle and within-candidate traces; ordinary progression/native acceptance open |
| F16 | [Balance and performance](F16-balance-performance.md) | F15 | QUALIFICATION OPEN — Profiling and prior tuning exist; D08 balance/device gate open |

29 canonical suites include DEMO1 and visual coverage plus F00 normal; 733 root JUnit executions passed. Counts are not a count of fully accepted criteria. See [visual implementation status](../VISUAL_UX_OVERHAUL.md) for V00–V15.

Dependencies gate new/changed scope, not a request to reimplement the original plan. New tasks require explicit owner approval, main-derived base, exact owned paths and applicable decisions, same-SHA independent review/test and integrated regression. Preserve historic specs and report residual FAIL/NOT_RUN in the current ledger.
