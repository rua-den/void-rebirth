# W2 Rank I skill-tree preview (teaser)

## Owner decision

2026-12-19, given directly to the orchestrator: add a read-only Rank I skill-tree preview so the player has something to look forward to. It is presentation only. It changes no combat, domain rule, reward, save, schema or balance, and it makes no Rank I combat skill usable (W3 stays out of scope).

## What it shows

- Five professions, using the class IDs the code already uses (`V101ItemTemplate.CLASSES`) and the trial family pairing in `V101ItemTemplate.FAMILY_CLASSES`: Warrior / Sword, Archer / Slingshot, Wizard / Wand, Brawler / Gloves, Assassin / Dagger. Directions are the research tracks in [SKILL_HANDOFF](SKILL_HANDOFF.md): close range and cleave, ranged precision, magic and casting, contact and combo, mobility and burst.
- Per profession: two locked class-active slots (SKILL_HANDOFF: Rank I has two equipped class-active slots), locked "?" passive silhouettes (learned class skill and passive counts are still design work, so the two silhouettes are placeholders, not a decision), and two weapon mastery milestones read from `V101WeaponMasteryRules`: Lv.5 `ATTACK_MILESTONE_BPS` Physical and Magic ATK, Lv.8 normal-attack splash (`SPLASH_PRE_DEF_BPS`).
- Locked nodes carry the label "Coming in Rank I", the actual gate text "Level 30 + Foundation Boss clear (Area 03)" (D03, `AttributeAllocation.BASE_CAP`) and no damage, cooldown or effect value.
- The player's equipped family and profession are highlighted. Level progress toward the gate comes from the read model.

## Data provenance and limits

Everything is a pure projection of the menu read model (`skill_tree_model.gd`, tests in `tests/unit/V101_W2_SKILLTREE`). The projection never mutates its input and takes one detached copy when the overlay opens. Two optional read-model keys drive the extra states and are read-only:

- `mastery_by_family` (points_x100 per family, the same bank the profile stores). When absent the mastery bar says progress is unknown. `V101WeaponMasteryRules.effective_level` derives the level.
- `foundation_state` (`durable_clear`, `pending_save`, `not_cleared`) and `rank1_gate_met` (bool). When absent the Foundation Boss part of the gate shows as unknown and the gate as not met.

`MvpGame.get_read_model()` publishes the keys as additive, detached, menu-only values. The mastery bank is a copy of the selected character's existing profile row. The gate facts come from the same authority real promotion uses, `V101ProfileRuntime.first_advancement_status()` (read-only), cached per profile revision and checkpoint state because it verifies the saved primary. The teaser therefore follows the durable gate: a boss clear that is not yet checkpointed shows "Boss cleared · saving" and the gate is not met, and a recovery-only or unverified profile never shows the gate as met. `rank1_gate_met` is true only for a verified durable clear at Level 30 or later. Pack eligibility for a profession is a separate concern and does not change it. No schema, save, domain or reward change. Outside the menu state the keys are absent and the overlay shows unknown states.

## Entry and behavior

A `SKILL TREE` button in the menu hero column opens a self-contained overlay (`skill_tree_screen.gd`) in the opener's viewport. It issues no command, closes with Escape or the Close button, and returns focus to the opener. Nodes are laid out when the overlay opens and when the canvas resizes; nothing is rebuilt per frame.
