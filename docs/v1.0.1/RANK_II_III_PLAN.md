# Rank II and Rank III plan

Written 2027-01-01 against `main` `69aa495f`. Static reading only: no Godot run, no test run, no measurement.

Authority: the owner's goal of 2027-01-01 (playable through Rank II and III, every weapon has skills), with open details delegated. It supersedes [V101-D33](DECISIONS.md) for Rank II/III gameplay only. Release, art promotion, new areas, new classes and monetization stay out. All numbers below that no locked decision gives are **temporary tuning**, marked (T).

## Ascension S0 reconciliation (2027-01-02 ICT)

The original progression work described below was implemented before `cc09a813888c99a503cc60e45c40e0d169b4d2bd`; section 1 and the original waves are historical, not the current implementation plan. That base already supports Rank II/III, tiers IV/V, 3/4 class slots and mastery evolution. The missing 30 rank-specific class actives, six-row tree, derived skill-point advance and v10 migration are the separately approved **Ascension & Skill Identity** phase, not yet implemented. Follow the [approved design](../superpowers/specs/2027-01-01-ascension-skill-identity-design.md), [S0–S7 plan](../superpowers/plans/2027-01-01-ascension-skill-identity.md) and [reviewed numeric freeze](../superpowers/plans/2027-01-01-ascension-numeric-review.md) for current execution. S0 verdict: **OK_TO_PILOT**, not balance qualification or a release.

Keep the existing EXP curve, AP entitlement, D91/D92 gates and D99 weapon mastery evolution. The four XP bands are 12,470 / 181,475 / 482,160 / 344,400; AP at their caps 145 / 495 / 1,195 / 1,695. G2=172, G3=275, durable Herald clear counts 3/10 and Rift floor 20 stay unchanged; eligibility does not guarantee viability at minimum Bronze. D90's earlier retune suggestion is not authorized in this phase. The historical Wave 5 short fixtures below support a computed ~19.5-hour Rank II farm-only estimate; actual Rank III pacing and earned-gear availability are unmeasured. Owner review windows are +18–22h II and +12–15h III, not guarantees. Tier IV/V Area 08 and Rift Silver rank-aware supply remains unchanged; first-clear chest and merchant stay Tier III. Any gear, gate or economy retune needs a separate decision.

D96 and D98's original wording below remains the v9/history contract. D123–D133 as reconciled by S0 supersede only the identified parts: the half-rate SP band extends to 200 and the next scheduled SP is advanced at each promotion, derived from rank and level; precisely 30 new IDs add rows 5 and 6. The old 65 nodes and existing weapon facts remain intact.

## 1. What `main` did at the original planning baseline

Short paths: `runtime` = `game/application/composition/v101_profile_runtime.gd`, `item_template` = `game/content/items/v101_item_template.gd`.

| Topic | Rank Base | Rank I | Rank II and III |
|---|---|---|---|
| How it is reached | New character | Menu choice on a Base character: Lv.30 and the Area 03 boss (`runtime:1096-1150`, `mvp_main.gd:2505-2540`; route bound at `mvp_main.gd:306`) | **No way.** Only `base` and `rank_1` exist in the rules (`attribute_allocation.gd:12-18`, `v101_profile_save_codec.gd:488`) |
| Level cap | 30 (`exp_fixture_data.gd:8`) | 80 (`exp_fixture_data.gd:10-11`) | None. Extra XP at cap is only banked in `exp_reserve` (`v101_conquest_rewards.gd:253`) |
| Classes | `base` | Warrior, Archer, Wizard, Brawler, Assassin (`item_template:25`, `v101_class_catalog.gd:22-66`) | None |
| Weapon families | Five trial: sword, slingshot, wand, gloves, dagger (`item_template:23`) | Three per class, 15 in total (`item_template:16-24,62-63`) | None |
| Areas | 01-03 | 01-08 (`area_catalog.gd:5-20,242-246`) | A `rank_2` row would be locked out of 04-08 (`area_definition.gd:52-53`) |
| Gear | Tier 1 | Tier 1-3; Tier III needs Lv.55 (`item_template:112-116`) | A `rank_2` row could equip nothing (`item_template:168`) |
| Class slots | 0 | 2 (`skill_loadout_rules.gd:7`, `class_action_state.gd:8,33`) | None (D22 wants 3 and 4) |
| Skill data | Normal, weapon active, weapon passive per family | 45 live nodes (30 actives, 15 passives) and 15 live capstones (`v101_skill_combat_catalog.gd:27-54,56-393`) | None |

**What casts in the live route (wired in code, not re-run here):**
- Weapon normal and weapon active for all 15 families (`v101_w2_playtest_policy.gd:251-291`); weapon active has manual cast (`mvp_game.gd:1090`) and auto-cast.
- Weapon passives are resolved on equip (`v101_w2_playtest_policy.gd:308`).
- Slotted class actives are compiled per character and auto-cast, slot 1, slot 2, then weapon (`mvp_game.gd:1799`, `auto_cast_phase.gd:68-94`). No manual class-skill press was found.

**What a player cannot do today:**
1. Become Rank II or III, or pass Lv.80. Banked XP can never be spent.
2. Use a third or fourth class slot, or learn more than 55 of the 90 SP tree (`skill_point_ledger.gd:41-50`).
3. See Gear Score or Class Fragments (D30): neither exists in `game/`.
4. Get gear above Tier III.
5. See a weapon active evolve with mastery (D19). Mastery gives only +10% ATK at 5 and normal-attack splash at 8 (`v101_weapon_mastery_rules.gd:14-17`).
6. Use the other two class families before they drop, which starts in Area 04 (`v101_w2_equipment_rewards.gd:276-278`). Accepted; not changed here.
7. Create further characters from empty slots. That is M2.1, not merged (`bddd3133`).

"Every weapon has skills" is **already true**. The missing work is Rank II/III.

## 2. Decisions

### V101-D88 Scope
Rank II and III are playable in the one rewarded route. No new area, boss, enemy, class, family or art. A new contract revision adds `rank_3` and the ranks below to `playable_ranks` in [LOCK_V1](contracts/LOCK_V1.json).

### V101-D89 One rank table
New pure file `game/domain/progression/rank_rules.gd` is the only source. Every check compares rank **order**, never equality with `rank_1`.

| rank_id | order | promote at | cap | points per level | class slots | top gear tier |
|---|---|---|---|---|---|---|
| `base` | 0 | - | 30 | 5 | 0 | 1 |
| `rank_1` | 1 | 30 | 80 | 7 | 2 | 3 |
| `rank_2` | 2 | 80 | 150 | 10 | 3 | 4 |
| `rank_3` | 3 | 150 | 200 (T) | 10 (T) | 4 | 5 |

Attribute points earned at the boundaries: Lv.80 = 495, Lv.150 = 1195, Lv.200 = 1695. Class growth (D48) continues unchanged. An item or area is allowed when its rank order is not above the character's.

### V101-D90 XP above 80 (T)
`exp_to_next(L)` keeps the current curve below 80 and is flat at 6888 (its value at 79) from 80 to 199. Lv.80 to 150 is 482,160 XP, about 2.7 times Lv.30 to 80. Kill XP is unchanged. XP source is farming Area 08. Retune only this one constant after a measurement.

### V101-D91 Rank II gate (D30, D31)
All four, on a clean saved character in the menu: Lv.80; Area 08 cleared (advancement boss: Herald of the Void); Class Fragments at least 3 (T); Gear Score at least `G2`. Profession is kept.

### V101-D92 Rank III gate
All of: Rank II and Lv.150; Void Rift `best_floor` at least 20 (T, the advancement boss); Class Fragments at least 10 (T); Gear Score at least `G3`.

### V101-D93 Class Fragments
Derived, not stored: `world.areas.area_08.boss_clears`, the existing durable counter of every accepted Herald clear including rematches (`runtime:1951-1952`). Never consumed. No drop table, wallet key or RNG. Replaces the drop proposal in WORLD_AND_LOOT 5.7.

### V101-D94 Gear Score
The formula of [LOOP_SYSTEMS 7.2](continuous-loop/LOOP_SYSTEMS.md), derived from the same contribution rows the stat calculator uses, never saved. `G2` = floor(0.9 x the lowest score among the five professions for eight Tier III Bronze items at minimum rolls) (T). `G3` is the same with Tier IV. A test computes each value and pins it as a constant.

### V101-D95 Advancement transaction
One function and one save for II and III, extending `v101_first_advancement.gd`. It refunds all allocated points (D15) and releases banked `exp_reserve` for **at most 5 levels** (T); the rest stays banked. Released XP gives levels, attribute points and SP only: no mastery, loot, bounty or gold. A failed save changes nothing. Rank I promotion stays as it is (D54, D56).

### V101-D96 Skill points (extends D50)
`earned = clamp(L-30, 0, 50) + floor(clamp(L-80, 0, 70) / 2) + cleared areas 04-08`. Unchanged up to Lv.80. At Lv.150 with all five areas it is 90, the full tree (T). No points above 150.

**Ascension amendment (D128; active design, v10 not yet live):** Base earns 0; promoted entitlement is `clamp(L-30,0,50)+floor(clamp(L-80,0,120)/2)+B+A`, B = distinct durable first clears Areas 04–08, A = 1 only at Rank II Lv.80/81 or Rank III Lv.150/151, otherwise 0. Catch-up at 82/152; promotion releases banked levels through the same derivation, no extra persisted token or double-credit. With B=5, I80=55, II80/81/82=56, II150=90, III150/151/152=91, III175=102, III200=115. Validate v9 against its own old entitlement and IDs before v10 conversion. Preserve the exact prior v9 bytes once on the first successful v10 write. See the numeric freeze.

### V101-D97 Slots 3 and 4
The saved loadout is an ordered list up to the rank's slot count. Auto-cast tries slots in order, then the weapon active, one action per tick (extends D63). Tactics slots add `class_3` and `class_4` (`tactics_rules.gd:6`); presets are unchanged.

### V101-D98 Skill list per weapon
No new skill ids. Each family already has a normal attack, a weapon active, a weapon passive and this branch (usable with any weapon of the class; D65 synergy when the family matches):

| Family | Active | Passive | Active | Capstone |
|---|---|---|---|---|
| sword | war_cry | iron_skin | whirl | maelstrom |
| saber | rending_slash | bloodlust | rampage | endless_rampage |
| hammer | earthsplitter | tremor | seismic_ring | fault_line |
| slingshot | volley | quick_draw | trap | barbed_trap |
| bow | piercing_shot | eagle_eye | rain_of_arrows | storm_of_arrows |
| crossbow | heavy_bolt | reload_drills | scatter_bolts | explosive_bolt |
| wand | arcane_barrage | mana_flow | arcane_nova | overcharge |
| rod | fireball | attunement | frost_nova | meteor |
| spellbook | glyph_of_binding | studious | tome_storm | grand_grimoire |
| gloves | rising_dragon | momentum | hundred_fists | thousand_fists |
| knuckle_dusters | iron_rush | second_wind | meteor_fist | iron_avalanche |
| claws | rend | predator | feral_frenzy | apex_frenzy |
| dagger | shadowstep | backstab | mark_for_death | death_mark |
| curved_sword | crescent_flurry | duelists_pace | blade_dance | endless_dance |
| dual_blades | fan_of_knives | reapers_edge | death_lotus | lotus_bloom |

**Ascension amendment (D123–D125):** the original “no new skill ids” rule is superseded for exactly the 30 approved class-active IDs in [the skill proposal §4](RANK_II_III_SKILLS.md#4-skill-table-proposal-all-numbers-temporary-tuning), with typed provisional values in the [numeric freeze](../superpowers/plans/2027-01-01-ascension-numeric-review.md#frozen-typed-rows-t-not-live-data). Row 5: Rank II+, Lv.80+, 14 prior branch SP. Row 6: Rank III+, Lv.150+, 18 prior branch SP (row 5 need not be learned). Both have five ranks, costs 1/1/2/2/3 SP, no new book/capstone. Final catalog target = 95 nodes, 90 non-core, 144 SP/class. Retain all earlier IDs, family synergy and D99; no partial tree on main.

### V101-D99 Weapon active evolution (D19) (T)
By mastery of the equipped family, on all 15 actives through one typed upgrade row: at mastery 40, all damage coefficients x1.15; at mastery 80, x1.30 and cooldown x0.85 (integers, floored). It covers direct, supplemental, chain and zone coefficients, is fixed when the action is accepted, and adds no damage path. No rank gate; mastery cap stays 80.

### V101-D103 When evolution applies
A mastery threshold crossed during an attempt applies from the next spawn or weapon-family swap. No mid-attempt rebind of actions.

### V101-D100 Tier IV and V gear (T)
Tier IV: Lv.80, Rank II. Tier V: Lv.150, Rank III. Same tier compiler with flat rolls at 6.4x and 9.6x of Tier 1 (Tier III is 4.0x). Reuse Tier III visual and icon keys and salvage/enhance factors. Source: Area 08 drops and Rift Silver use the higher of the area tier and the character's rank tier. Lower tiers stay usable.

### V101-D101 Save version 9
Admits `rank_2`, `rank_3`, levels to 200 and tiers 4-5. No new character field. Version 8 loads without a rewrite until the next normal save; older builds reject version 9 and keep the file. The first version 9 write keeps the exact version 8 bytes once as `profile.v8.json`, which is never loaded or overwritten; if that copy fails, the write does not happen.

### V101-D102 Testing at high level
No in-game cheat or launch flag. A generator in `tests/` writes throwaway user-data saves (Lv.79, Lv.80 ready, Lv.149, Lv.150 ready) through the real codec, for tests and owner playtest.

### V101-D104 Unspent points warning (T)
Delegated decision (2027-01-01), from the wave 5 measurement: a Rank II or III character with unspent attribute points sees the count and a prompt to place them next to START, and the rank-up success notice says the same. It does not block START and places nothing by itself. Base and Rank I are unchanged.

### V101-D105 Bulk attribute placement (T)
Delegated decision (2027-01-01): a promoted character has hundreds of points to place again. The menu has a step selector x1 / x10 / x50 beside the attribute buttons, default x1, not saved. One press places min(step, unspent) points in one save through the same allocation command; a failed save changes nothing. Refunds, entitlements and caps are unchanged. To fit the second attribute row, the "N points to spend" chip is removed for every rank; the header count still shows it.

## 3. Waves

**M2.1 (`task/idle-m21-roster`, `bddd3133`)** changes `mvp_game.gd`, `v101_profile_bootstrap.gd`, `runtime`, `v101_w2_playtest_policy.gd`, `mvp_main.gd`, `class_picker.gd`, `menu_screen.gd`, `vietnamese.gd` and `suites.json`. Finish and merge it first. Slices marked **WAIT** must not start before that; **NOW** slices do not touch those files. The Integrator alone edits `suites.json`.

**Test tiers:** `T1` affected GUT suite after each edit; `T2` affected and neighbouring suites once before the slice commit; `T3` one full `check.py` with smoke before merging a wave into `main`. One heavy Godot job at a time.

### Wave 1: reach and play Rank II (smallest unblock for a Lv.80 player)

| Slice | Start | Owned paths | Acceptance | Tier |
|---|---|---|---|---|
| **1A** Rank table and pure rules | NOW | `rank_rules.gd`, `advancement_gate.gd`, `gear_score.gd` (new, under `game/domain/progression/`); `attribute_allocation.gd`, `v101_first_advancement.gd`, `v101_weapon_mastery_rules.gd`, `skill_point_ledger.gd`, `skill_loadout_rules.gd`, `class_action_state.gd`, `exp_fixture_data.gd`, `leveling_table.gd`; `tests/unit/V101_RANK23/` | Oracles of D89, D90, D96; each gate refuses when any one condition is one short; reserve release at 0, 1 and over 5 levels; `G2` pinned; Base and Rank I results unchanged | T2 |
| **1B** Rank-aware data and save v9 | NOW, after 1A | `item_template`, `area_definition.gd`, `world_progression_state.gd`, `v101_profile_save_codec.gd`; `tests/integration/V101_RANK23_SAVE/` | Rank II row round-trips, equips Tier III and keeps Areas 04-08; v8 fixtures load unchanged; invalid rank/level/loadout rejected | T2 |
| **1C** Rank-aware services | NOW, after 1B | `v101_conquest_rewards.gd`, `v101_w2_mastery_reward_credit.gd`, `v101_loadout_transaction.gd`, `v101_merchant.gd`, `v101_offline.gd`, `skill_loadout_transaction.gd`, `bounty_service.gd`, `bounty_catalog.gd`, `loop_delivery.gd`, `next_goal_facts.gd`, `milestone_rules.gd`, `v101_w2_equipment_rewards.gd` | Rank II earns XP, mastery, class loot, bounties, offline pay and can learn skills; no `== rank_1` left in these files; Rank I regressions unchanged | T2 |
| **1D** Promote and play | **WAIT**, after 1C | `runtime`, `mvp_game.gd`, `v101_w2_playtest_policy.gd`, `mvp_main.gd`, `mvp/rank_progression/*`, `class_picker.gd`, `menu_screen.gd`, `skill_tree_model.gd`, `vietnamese.gd`; fixture generator; `tests/integration/V101_RANK23_PLAY/` | From a Lv.80 fixture: each missing requirement is shown; promote; points refunded; reach Lv.81 with +10; class skills still cast; save, reopen; failed save changes nothing. Gates and level labels are correct in both languages | T3 |

The player-visible unblock is 1D. 1A to 1C can run while M2.1 is still open. Wave 1 keeps 2 slots on screen until wave 2.

### Wave 2: slots 3 and 4
**WAIT** (`vietnamese.gd`, `runtime`). Owns `skill_build_screen.gd`, `skill_build_model.gd`, `tactics_rules.gd`, `tactics_phase.gd`, `auto_cast_phase.gd`, tactics UI, `combat_hud.gd`. Accept: 3 and 4 distinct skills slotted, saved and cast in slot order with resource and cooldown rules unchanged; old two-slot rules still load; rendered at 1280x720 and 1920x1080. Tier T2, then T3.

### Wave 3: weapon evolution (independent of waves 1-2 once M2.1 is merged)
**WAIT** (`v101_w2_playtest_policy.gd`). Owns new `game/content/skills/v101_weapon_evolution.gd`, the hook in the policy, `v101_active_skill_facts.gd`. Accept: one parameterized test over all 15 families at mastery 39, 40, 79, 80; a swap mid-action keeps the accepted values; no family branch in code (R01-R05). Tier T2.

### Wave 4: Tier IV and V
NOW after wave 1 files are released. Owns `item_template`, `v101_tier_two_equipment_content.gd`, the area equipment content files, `v101_w2_equipment_rewards.gd`, `v101_rift.gd`. Accept: eligibility one level and one rank short; drops by rank in Area 08 and Rift; existing Tier III seeds unchanged for Rank I; missing art never appears. Tier T3.

### Wave 5: Rank III proof and pacing
Needs waves 1, 2 and 4. Owns the fixture generator and `tests/measure/`, plus fixes through the owner of each file. Accept: Lv.150 fixture promotes to Rank III, fills 4 slots, reaches Lv.151 and reloads; Rift floor 20 is winnable by all five professions with Tier IV; Area 08 XP per hour recorded and D90 retuned if Lv.80 to 150 is far from about 20 hours (T). Tier T3 and an owner playtest.

### Wave 5 results (2027-01-01, mockup fixtures, headless, fixed seeds)

**Method.** [`measure_rank23.gd`](../../tests/measure/V101_RANK23/measure_rank23.gd) plays the real rewarded game with no input after the start. The builder in [`v101_rank_fixture.gd`](../../tests/support/v101_rank_fixture.gd) gives eight pieces of one tier (the first affixes in pool order, minimum rolls for Bronze, maximum for Silver and Gold, no enhancement), half the attribute points in the weapon's attribute and half in VIT, every non-capstone skill the points allow, and mastery 0 unless stated. The `lv149`/`lv150_ready` fixtures now wear Tier IV.

**Route.** A Lv.150 fixture promotes to Rank III, fills four slots, earns Lv.151 in combat, saves and reloads (`test_rank23_play.gd`).

**Rift floor 20** (Lv.150 Rank II, Tier IV, start at floor 11; first family of each class unless stated):

| Gear | Result |
|---|---|
| Gold, mastery 0 | All five clear against each of the eight floor 20 bosses (40 of 40) |
| Silver, mastery 40, Herald | Warrior, Archer and Assassin clear (the other two already clear without mastery) |
| Silver, mastery 0, Herald | Wizard and Brawler clear; Warrior and Assassin die at floor 19, Archer at the floor 20 boss |
| Bronze minimum (the `G3` floor), mastery 0, Herald | Wizard, Archer and Brawler clear; all three Warrior and Assassin families die at floors 15-18 |

No tuning change: the floor is winnable with legal Tier IV gear. `G3` alone does not promise the win.

**Area 08 right after promotion** (Lv.80, Tier III Bronze minimum, 5 minutes, two seeds):

| Points | First death | Deaths | XP per hour |
|---|---|---|---|
| None placed | 5-8 s | 9-10, and the farm falls back to Area 05 | 9,800-14,100 |
| Placed | 47 s or later; some runs none | 0-5, stays in Area 08 | 19,000-26,200 |

**D90 pacing** (points placed, Tier IV above Lv.80, 10 minutes per point; mean of five classes): 21,700 XP/h at Lv.80, 23,700 at 90, 25,100 at 115, 26,100 at 149. Lv.80 to 150 (482,160 XP) is about 19.5 h, by class 17 h (Wizard) to 22 h (Brawler). This is farm time only: no bounties, offline pay, menu time, mastery or better gear. It is close to 20 h, so D90 is unchanged.

Not run: an owner playtest, a rendered check, and Rift runs for the other Archer, Wizard and Brawler families.

## 4. Unverified and risks
- No EXP award was seen in the Rift cash-out (`runtime:2495-2550` pays cogs and Silver). Confirm in 1C whether Rift kills give XP; D90 assumes only Area 08 does.
- Stat clamps at 1695 attribute points are untested: 1A needs a Lv.200 single-attribute oracle for every attribute.
- The rank-site list comes from a text search. 1A to 1C must search again for `RANK_1`, `rank_1` and `80`.
- D92, D94 thresholds and D99 to D100 numbers have no balance run behind them.
