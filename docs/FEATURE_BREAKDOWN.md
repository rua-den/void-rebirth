# Feature breakdown seed — review required
This is an epic/feature inventory, not an approved implementation backlog.
| ID | Feature | Dependencies | Acceptance direction |
|---|---|---|---|
| F00 | Project bootstrap, test runner, CI | none | pinned engine, reproducible headless run |
| F01 | Content IDs and data contracts | F00 | validated definitions, separate runtime state |
| F02 | HP, stats, damage, death | F01 | deterministic damage and death tests |
| F03 | Targeting, movement, attack timing | F02 | target lifecycle, range and cooldown tests |
| F04 | Arena and enemy spawn | F01 | edge spawn, approach, no walls |
| F05 | Warrior idle controller | F03,F04 | bounded patrol and chained targets |
| F06 | Mage idle controller | F03,F04 | center-based ranged casting |
| F07 | Wave and boss state machine | F02,F04 | 30 waves, boss gate, no duplicate rewards |
| F08 | World selection and unlock | F07 | unlock once, stay by default |
| F09 | Endless farm | F07,F08 | stable difficulty, no forced transition |
| F10 | Loot and inventory | F01,F02 | seeded drops, valid inventory transactions |
| F11 | Equipment and stat modifiers | F02,F10 | equip/unequip recalculates stats |
| F12 | EXP and leveling | F02,F01 | threshold and overflow tests |
| F13 | Save/load | F08,F10,F11,F12 | versioned roundtrip, corrupt save handling |
| F14 | HUD, selection, feedback | F05,F06,F07,F10 | readable status and controls |
| F15 | Vertical slice integration | F05–F14 | complete conquest and farm, regression |
| F16 | Balance and performance | F15 | evidence against approved targets |
Later: additional classes/maps, evolution, wings, upgrades, rebirth, offline rewards and action mode; split only after scope review.
Parallel candidates after contracts freeze: F04 and F02; F05 and F06; F10 and F07 if ownership does not overlap. Dependencies are provisional; reviewer must expand ranges and check cycles.
