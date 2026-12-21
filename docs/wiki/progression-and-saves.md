# Progression and saves

[Wiki home](README.md) · [Weapons](characters.md) · [Loot and wallet](loot-and-equipment.md) · [Waves](enemies.md)

**W2 playtest [`9fb66ec`](https://github.com/rua-den/void-rebirth/commit/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1).** There are three different milestones: character levels, Mastery for a weapon family, and Foundation completion. Defeating the Warden does not automatically make a character Lv30, and Lv30 alone does not grant a profession.

## Character XP and attributes

Small enemies pay **1 XP**, Brutes **1.5 XP**, the Warden **4 XP**. These playtest awards do not scale with wave number. To leave character level *L* costs **15 + 8L + L² XP**: Lv1 → 2 costs 24; Lv2 → 3 costs 35. Reaching Lv30 from Lv1 takes **12,470 XP**. There is no verified playtime implied by that total. The [bounded Wave 10 attempts](https://github.com/rua-den/void-rebirth/blob/6400060847f23e35a117a94d826a378a16931465/docs/v1.0.1/W2_ORGANIC_XP_PACING.md#bounded-wave-10-hosting-attempts-hold-stopped) stopped before an accepted Start, so there is no measured Wave 10 duration or Lv30 pace. Kills, loadout, survival and speed all matter.

Base earns **5 attribute points per level gained**, starting with zero at Lv1. The four attributes are STR, AGI, VIT and INT; reaching Lv30 earns 145 points in total. While Base is capped at Lv30, additional character XP goes to **EXP reserve**, not Lv31. The progression model defines a Rank I ceiling of 80 and 7 points per Rank I level gained; **there is no playable Rank I leveling path here**. [XP data](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/content/progression/exp_fixture_data.gd) · [Threshold calculation](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/domain/progression/leveling/leveling_table.gd) · [Attribute ledger](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/domain/progression/attributes/attribute_allocation.gd).

## Weapon Mastery

Each Base character keeps **one XP bank per weapon family**. An accepted kill also credits 100% of its character XP to the family that produced the lethal action. Nothing is subtracted from character XP. Example: fire a Wand bolt, switch to Sword, and let that bolt kill a Brute. The character earns 1.5 XP and **Wand**, not Sword, earns 1.5 Mastery XP. A kill that sends character XP to reserve can still credit Mastery; replaying a reward or eventually releasing reserve cannot pay it twice.

| Effective Mastery | Cumulative family XP | What changes |
|---|---:|---|
| Lv0 | 0 | Untrained; ordinary equipped-family passive still works. |
| Lv1 | 100 | First trained level. |
| Lv5 | 280 | +10% Physical ATK **and** +10% Magic ATK while that trained family is equipped. Other weapons do not borrow it. |
| Lv8 | 520 | A damaging normal attack can splash one nearby enemy. No splash from weapon actives or from another splash. |

Threshold for Mastery level *M ≥ 1*: **100 + 25(M − 1) + 5(M − 1)²**. These are lifetime totals, not XP required since the previous level. Effective Mastery cannot exceed the character's current level; excess family XP stays banked. The Lv5 benefit affects the equipped attack stats, not all five family banks.

**Splash in practice:** the equipped family must still match the normal attack's origin at impact. The game picks at most one other hostile within 48 units of the struck enemy, nearest first, then lowest actor ID for a tie. It takes 80% of the primary's pre-defense value, rounded down, then applies the **secondary target's** defense. In the source example, 22 pre-defense damage gives floor(22 × 0.8) − 5 = **12** to the secondary, even when the primary had only 3 HP left. [Mastery awards and thresholds](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/domain/progression/mastery/v101_weapon_mastery_rules.gd) · [Delayed-action credit](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/tests/integration/V101_W2_BASE/test_w2_mastery_credit_gamepath.gd) · [Lv5 stats](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/tests/integration/V101_W2_BASE/test_v101_w2_mastery_lv5_loadout.gd) · [Lv8 splash examples](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/tests/integration/V101_W2_BASE/test_w2_mastery_lv8_splash.gd).

## First profession: read this before confirming

1. Reach **Base Lv30** and finish **Area 01 Foundation** on the **same character**. Defeat the Warden while still alive. Reaching wave 30 or trading a simultaneous knockout with the boss does not count; surviving escorts do not have to die. Return to Menu so the clear is checkpointed.
2. Open **Chọn nghề Hạng I** and pick Warrior, Archer, Wizard, Brawler or Assassin. The current equipped gear must be legal for that profession. For example, a Sword blocks Archer; change equipment while still Base instead of expecting the menu to move it for you.
3. **Tiếp tục xác nhận** shows a quote; **Hủy** cancels without changing the character. **Xác nhận chọn nghề** commits the choice. Attribute allocations are refunded; level, equipment, wallet, Mastery banks and XP reserve are kept. No reserve is released by this playtest.
4. **After confirmation, that character is read-only.** It cannot start a run or open the Pack. An existing playable Base character in the roster can still be selected and played; this is not an undo button. If this is your only playable Base and you want to keep farming with it, **cancel**.

The implemented first gate checks level, saved Foundation completion, equipment compatibility and a valid, current primary save. Gear Score, Class Fragments, higher tiers and later rank gates in design discussions are **not extra requirements to grind in this playtest**. A backup-only recovery does not authorize promotion. [Advancement gate](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/domain/progression/attributes/v101_first_advancement.gd) · [Runtime equipment and primary-save checks](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/application/composition/v101_profile_runtime.gd) · [Confirmation warning](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/presentation/mvp/rank_progression/v101_rank_profession_confirmation.gd) · [Rank I / second Base UI cases](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/tests/integration/V101_W2_BASE/test_w2_reward_rank1_f5.gd).

## What gets saved?

| Situation | What to expect |
|---|---|
| During combat | Accepted rewards update the current profile in memory. An eligible running attempt with unsaved changes is checked for a periodic save after about **10 seconds of real time**, not 10 seconds of simulated 4× time. A kill is not a promise that the disk write already finished. |
| **Return to menu** (icon button) | The game checkpoints the character, equipment and item locations, wallets, Mastery, XP/reserve and wave progress before exiting the fight. If a save fails, read the notice and retry rather than assuming it succeeded. |
| Quit / focus / minimize | The app requests checkpoints on quit and ordinary focus loss. Losing focus is not the same as minimizing: minimizing pauses the simulation; restoring does not replay missed time. Do not expect offline farming. |
| Reopen / retry | A saved wave frontier is not a live combat snapshot. Positions, enemy HP, projectiles, queued actions and in-flight attacks are not restored mid-fight. Use **RETRY** after defeat or return to the menu. |

W2 uses `user://saves_v101/w2_reward_playtest/` (Godot's per-user data location), with `profile.json` and a backup. Old V1, W1 and the older mechanics-only `w2_playtest/` profiles are separate; **do not copy or rename them into the W2 folder**. Keep an original if the game reports incompatible or recovery-only data. These are checkpoint rules, not a promise that every kill was written before an interruption. [Periodic and menu checkpoints](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/application/composition/mvp_game.gd) · [Focus/minimize behavior](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/application/simulation/simulation_clock_adapter.gd) · [Namespace and launch policy](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/application/composition/v101_w2_playtest_policy.gd) · [Save and backup handling](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/persistence/profile_save_store.gd).

**What was tested:** In [controlled Linux/X11 sessions](https://github.com/rua-den/void-rebirth/blob/b8faf3a8c413a9691c736843d94ed40445f78670/docs/visual/reviews/w2-g6-durable-salvage/CONTROLLED_WAVE1_9BBB_EVIDENCE.md), the earlier `9bbb8a4` build wrote a periodic save after earning loot and XP at both 1× and 4×. Each case then survived a hard stop and cold reopen with its earned progress intact. A separate check opened a copy of each recovered save and used the real Start button: both fresh attempts began at default 1× with no stale combat. These were disposable profiles and a controlled Wave 1, not organic pacing, a rerun on `9fb66ec`, or Windows recovery proof.
