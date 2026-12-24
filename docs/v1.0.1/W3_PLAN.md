# W3 (P2, Rank I core) advisor record, 2026-12-23

Repo read at `1cb06e37`. Static read only: the Advisor ran no tests, renders or measurements.
Authority: the owner's message of 2026-12-23 ("start W3 with the information that exists, if possible"). Every decision below is delegated and open to owner correction. Release, push, art promotion, branch deletion and monetization are excluded.

## 1. Status

| Item | State | Source |
|---|---|---|
| P0 | Closed, GO at `50d728b` | EXECUTION 13 |
| P1 code: Areas 01-03, bosses, Director, elites, bounties, milestones, save v4, next-goal HUD | In `main`. Last recorded full gate `ca220e2c`: 89 suites, 2,023 tests, headless Linux | Handoff, "Cloud pickup" |
| EXT-05, Foundation Boss in Area 03 (V101-D44) | Code and tests in `main`. No review or gate recorded; checks are running now | `23aebad1`, `e987235f` |
| Floor loot and in-run salvage | Same | `1915b3d1`, `619099c4` |
| P1-WP13 pacing | A bot exists. No result is recorded. It counts simulated 1x time plus a fixed charge per menu visit, so it is not the foreground stopwatch run WP13 asks for | `tests/measure/V101_LOOP_PACING` |
| P1 stage gate (EXECUTION 10.2) | No GO found | Handoff, FINAL_STATUS |
| Rank I play | **Not playable.** Promotion commits, then the character is read-only: `can_start_conquest()`, `_context()`, `select_area()` and `playtest_binding()` all require Base | `v101_profile_runtime.gd`, `mvp_game.gd` |

### P2 entry criteria (EXECUTION 4.2)

| Criterion | Met? | Blocks |
|---|---|---|
| P1 integrated and GO; WP13 PASS or an accepted retune | No: review, gate and pacing are open | Not the start of wave 1. Blocks wave 2 and any W3 merge to `main` |
| SKILLS_AND_WEAPONS frozen | Usable. The contradictions that affect waves 1-2 are settled in section 4 | Nothing in wave 1 |
| Owner opens W3 | Yes, 2026-12-23 | Nothing |

**Verdict: start wave 1 now.** Its three slices add new modules or small hooks and change no live behavior. If the W2 checks need fixes, make them on `main`, then merge `main` into `integration/w3-rank1` before wave 2.

Carried from W2 into W3, not blocking wave 1: reward step (p99 near 48 ms, target 16.7 ms) and Tier 2/3 VFX proof by render. Rendered, Windows and iGPU qualification remain NOT_RUN for the newest commits.

## 2. EXECUTION section 4 against the real code

| EXECUTION says | Reality | Use instead |
|---|---|---|
| WP01 adds a cost field to `action_def.gd` | `resource_id`, `resource_cost` and `CLASS_ACTIVE` exist, with validation | Do not edit `action_def.gd` in wave 1 |
| WP01 creates the resource primitive | `actions/class_action_state.gd` already has the pool, regen, 2 slots and debit. `ActionScheduler` and `SimulationHost` expose `register_class_actions`. Tests: `V101_W1_ACTIONS/test_class_action_resource.gd` | Extend it. Never add a second pool. Missing: combat generation and per-class data |
| WP02 owns `game/content/classes/{warrior,archer,...}/` | `warrior/` and `mage/` hold V1 controller content | One data file, `game/content/classes/v101_class_catalog.gd`. Leave both folders alone |
| WP02 defines classes and families | `V101ItemTemplate.CLASSES` and `FAMILY_CLASSES` already do | Read them; do not copy |
| WP03 creates `game/domain/skills/` | Does not exist | Correct as new. Authored data goes in new `game/content/skills/` |
| WP04 Warrior needs N2, N4, N8 | No Warrior skill uses N4 | N2, N8, N9, plus N1/N6 made usable by the player (D52) |
| WP11 adds skill and tactics fields in v5 | v4 rows already hold `skill_points`, `learned_skills`, `skill_loadout`, `tactical_rules`. The codec validates skills against a catalog that is empty today | No schema bump in waves 1-2 (D51) |
| P0-WP02 `controllers/idle/auto_skill_policy.gd` | It is `game/application/simulation/auto_skill_policy.gd` | Use the real path for later class auto-cast |
| Tactics in `controllers/idle/tactics/`; LOOP_SYSTEMS says `controllers/idle/tactics_evaluator.gd` | Neither exists | Decide when tactics starts |

Limits that waves 2-3 will meet: `ActionDef.MAX_IMPACTS` is 3; area actions must be `INSTANT` and cannot have several impacts; every non-boss area needs a 30-tick warning (Saber's normal has 14); class actives need a hostile target and a positive coefficient (War Cry has neither); mastery stamp and splash accept trial families only; percent rows are refused for speed stats.

## 3. Start plan

Rules for every slice: base is the head of `integration/w3-rank1`; one worktree and one `task/w3-*` branch per slice; the developer does not edit `tools/bootstrap/suites.json` (the Integrator registers suites); Tester PASS and a review with no open must-fix at the same SHA before integration.

### Wave 1: three developers in parallel, no dependencies between them

**W3-01 Class resource (P2-WP01)**
- Goal: combat generation and per-class rules on the existing pool. No live character registers a pool yet.
- Owns: `game/domain/combat/resources/class_resource_rule.gd` (new), `game/domain/combat/actions/class_action_state.gd`, `action_scheduler.gd`, `game/application/simulation/simulation_host.gd` (lease: one hook between impacts and deaths, one read accessor), `tests/unit/V101_LOOP_RESOURCE/` (new).
- Values: SKILLS_AND_WEAPONS 5.1; D46, D47.
- Tests: `test_resource_regen.gd`, `test_resource_generation.gd`, `test_resource_cost_reject.gd`, `test_resource_cancel.gd`. Cover each class row at its boundary, cap and zero, a rejected start with no debit, a cancel after start with no refund, two targets in one impact, and identical results at 1x-4x.
- Regression: `V101_W1_ACTIONS`, `V101_LOOP_PRIMITIVES`, `V101_W2_PRE_DEFENSE_MATH`, `V101_W2_CADENCE_MATRIX`, unchanged. The current `register_class_actions` calls must still work; add the rule as an optional last argument.

**W3-02 Class catalog, growth and Rank I level table (P2-WP02)**
- Owns: `game/content/classes/v101_class_catalog.gd` (new), `game/domain/stats/base/class_stat_profile.gd`, `stat_calculator.gd`, `game/content/progression/exp_fixture_data.gd`, `tests/unit/V101_LOOP_CLASSES/` (new).
- Values: SKILLS_AND_WEAPONS 5.1, 6 and the core passive lines of 5.2-5.6; CONTINUOUS_LOOP_PLAN 4.4; D46, D48, D49.
- Tests: `test_class_catalog.gd` (5 classes, 3 families each, resource row keys), `test_rank1_growth.gd` (oracles in D48), `test_rank1_level_table.gd` (D49).
- Regression: `V101_W1_STATS`, `V101_LOOP_STATS`, `V101_LOOP_AREA_RUNTIME`, F02, F12, unchanged.

**W3-03 Skill tree data and point ledger (P2-WP03a)**
- Pure data and rules: no combat, no save write, no UI.
- Owns: `game/content/skills/v101_skill_catalog.gd` (new), `game/domain/skills/` (new: node definition, ledger, loadout rules), `tests/unit/V101_LOOP_SKILLS/` (new).
- Values: SKILLS_AND_WEAPONS 5 and 5.2-5.6 (rows, costs, cooldowns, gates), 7 (EXT-33, EXT-34, validation rules); D50, D51.
- Tests: `test_skill_catalog.gd`, `test_skill_point_ledger.gd`, `test_skill_learn_costs.gd`, `test_skill_book_gate.gd`, `test_skill_loadout_rules.gd`. The 15 example builds of 5.2-5.6 are the oracle: each must be reachable at Lv.80 with all five Rank I bosses cleared, and total 55 SP including any banked point.

The three path sets do not overlap. W3-01 and W3-02 meet only through the key names in D46; neither imports the other in wave 1.

### Wave 2: after wave 1 is integrated and the W2 checks are closed

| Slice | Owns | Depends on |
|---|---|---|
| **W3-04 Player area actions, then N2 typed status** (two commits, two reviews) | `action_def.gd`, `telegraphed_impact.gd`, `action_scheduler.gd`, `action_delivery.gd`, `simulation_host.gd`, `game/domain/combat/status/` (new), `V101_LOOP_PRIMITIVES` tests | W3-01 (same files); D52, D53 |
| **W3-05 Rank I can play** Areas 01-03 with its career trial weapon | `v101_profile_runtime.gd`, `mvp_game.gd`, `v101_loadout_context.gd`, `v101_loadout_transaction.gd`, `v101_w2_playtest_policy.gd`, `game/content/areas/area_run_content.gd`, `tests/integration/V101_LOOP_RANK1/` (new), and the oracles that assert a read-only Rank I | W3-02, W2 checks; D54 |
| **W3-06 Skill learn and slot transaction** | `game/application/skills/skill_loadout_transaction.gd` (new), `v101_profile_save_codec.gd` (exclusive lease), `tests/integration/V101_LOOP_SKILLS/` (new) | W3-02, W3-03; D51. The call from `v101_profile_runtime.gd` waits until W3-05 releases that file |

W3-05 is the most useful slice for the owner: it removes the dead end after promotion.

Wave 3, not decided here: N8, N9, self-cast buffs, Saber and Hammer, Warrior skills with auto-cast, then the review gate before the other four professions.

## 4. Decisions

Proposed IDs continue DECISIONS.md. All numbers are temporary fixture values.

### V101-D45 W3 start and integration gate
- **Decision:** W3 code starts on `integration/w3-rank1`. Wave 1 may integrate there after its own Tester PASS and review. Wave 2 starts only when `1cb06e37` or its fixed successor has a recorded review with no open must-fix and a full gate PASS. W3 does not merge into `main` until that holds and a pacing result is recorded.
- **Pacing:** the bot result is accepted as the planning measurement for the W3 start and must be labelled simulated. It does not turn WP13 or D39 into PASS. Off target: change area XP multipliers only.
- **Consumers:** all W3 slices. **Reversible:** yes, the branch is isolated.

### V101-D46 Resource units and class rows
- **Decision:** pools, gains and costs use hundredths of a point as integers. Capacity is 10000. An authored cost of 30 is stored as `resource_cost = 3000`. UI divides by 100.
- Row keys, identical in W3-01 and W3-02: `resource_id, capacity_x100, initial_x100, regen_x100, regen_interval_ticks, gain_hit_dealt_x100, gain_hit_taken_x100, gain_kill_x100, gain_combo_x100, combo_window_ticks, gain_behind_x100, loss_hit_taken_bps, gain_delivery_kind`.

| Class | id | initial | regen per 30 ticks | Other non-zero keys |
|---|---|---|---|---|
| Warrior | `rage` | 0 | 100 | hit dealt 600, hit taken 400 |
| Archer | `focus` | 10000 | 300 | hit dealt 200, delivery `projectile`, loss 5000 bps |
| Wizard | `mana` | 10000 | 400 | kill 1000 |
| Brawler | `chi` | 0 | 100 | combo 800, window 60, delivery `melee` |
| Assassin | `energy` | 10000 | 500 | behind 1500 |

- **Rationale:** exact per-second rates of SKILLS 5.1 without fractions; percentage regen passives stay integer. **Consumers:** W3-01, W3-02, class content, HUD.

### V101-D47 When a resource is generated
- Generation runs once per tick, after all impacts and before deaths, only if the player is alive. The new amount is usable from the next tick.
- Order: the hit-taken loss (`floor`, at most once per tick), then the sum of gains, then the clamp to 0..capacity.
- **Hit dealt, combo, behind:** count once per action impact, not per target. Only `NORMAL` and `WEAPON_ACTIVE` actions count, with at least one accepted primary hit that applied damage. Mastery splash, ground-zone pulses and class actives give none.
- **Combo:** the hit counts if the previous counted hit was at most 60 ticks earlier. The first hit gives nothing.
- **Behind:** at the impact tick, `dot(victim_facing, attacker_position - victim_position) < 0`. Exactly 90 degrees is not behind.
- **Hit taken:** once per accepted impact that applied damage to the player.
- **Kill:** once per enemy killed by any damage of the player, including splash and class actives.
- Cost is debited on accepted start. A later cancel refunds neither resource nor cooldown.
- **Rationale:** per-target gains would let one area hit refill the bar. **Owner note:** letting class actives generate is a one-line rule change.

### V101-D48 Class growth
- **Decision:** Base growth applies through Lv.30 and class growth from Lv.31, inside the one `StatCalculator`. `ClassStatProfile` gains optional `promoted_growth_x2` (integers, twice the per-level value) and `promoted_from_level`. For level L above 30, the added stat is `floor(x2 * (L - 30) / 2)`, so half points land on even levels. A profile without these fields computes exactly as today. `duplicate_profile` and `with_growth` keep them.
- **x2 rows (HP, PATK, MATK, PDEF, MDEF):** Warrior 28,6,0,2,1; Archer 20,6,2,1,1; Wizard 18,2,8,1,2; Brawler 32,4,0,2,2; Assassin 20,6,2,1,1.
- **Oracles, growth only:** Warrior Lv.30 = 452,129,109,2,1; Lv.31 = 466,132,109,3,1; Lv.32 = 480,135,109,4,2. All five classes at Lv.80 equal the totals in SKILLS 6.
- Catalog core passives are typed rows: Warrior +500 bps Max HP; Archer +300 flat Projectile Speed and +300 bps PATK; Wizard +500 bps MATK; Brawler +600 bps Max HP. Assassin (+5% effective AGI) is data marked pending; no live code reads it until its class slice.
- **Consumers:** W3-02, W3-05.

### V101-D49 Rank I level table
- **Decision:** `ExpFixtureData.for_rank(table, rank_id)` returns a detached copy with `max_level` 30 for Base and 80 for Rank I. Curve, awards and label stay the same, so the area-label check in `v101_conquest_rewards.gd` still holds. Unknown ranks return null.
- **Oracles:** Rank I `exp_to_next(30)` = 115500 and `exp_to_next(79)` = 688800 in x100 units; level 80 returns -1; the Base table is unchanged; `area_table(&"area_04")` stays null.
- **Consumers:** W3-02, W3-05.

### V101-D50 Skill ids, costs and points
- **IDs:** `<class>_<skill name>` in snake_case, without the bracketed target and without apostrophes: `warrior_war_cry`, `assassin_duelists_pace`, `archer_storm_of_arrows`. Branch ids are the branch name in snake_case (`vanguard`, `iron_fist`). Frozen once integrated.
- **Count:** per class 6 actives, 3 passives, 3 capstones, 1 core. The core is always on at Rank I, costs nothing and is never stored as learned.
- **Costs:** learn 1, then 1/2/2/3 (9 in total). A capstone costs 3 SP and one book and has one rank. A branch is 30 and a tree is 90. The "99 SP" in CONTINUOUS_LOOP_PLAN 4.6 is wrong.
- **Points:** earned = `max(0, level - 30)` + the number of cleared areas among `area_04`-`area_08`. It is derived, never granted, so the SP shown on a milestone is not paid a second time. Maximum 55.
- **Gates** apply when learning, not when ranking up: Lv.31/40/50/65 and 0/3/6/10 SP already spent in that branch. A capstone also needs its target active learned.
- **Books:** the caller passes the available count; the rule returns 0 or 1 to consume. A capstone already known needs no book.
- Combat values stay in the class slices. W3-03 stores structure, gates, costs, resource cost and cooldown only.

### V101-D51 Slots and saving
- **Slots:** the loadout is an ordered list of 0-2 learned, distinct actives of the character's class. There are no empty placeholders; clearing the first moves the second up. Changes are menu-only.
- **Save:** waves 1-2 keep `save_version` 4. `learned_skills` is `{skill_id: rank}`; `skill_points` holds unspent points and must equal earned minus spent. Rank I rows saved so far are Lv.30 with 0 points, so they stay valid.
- **Until v5:** learning capstones and respec are not offered in the game, because known capstones have no field yet.
- **Caution:** an older build rejects a save with learned skills and moves it aside. Test with throwaway user data.
- **Consumers:** W3-03, W3-06.

### V101-D52 Player area actions (wave 2)
- The 30-tick warning minimum (45 for bosses) protects the player, so it applies to enemy sources only. A player area action needs at least 1 tick after speed scaling. The choice uses the source team, not a class or skill id.
- `NORMAL`, `WEAPON_ACTIVE` and `CLASS_ACTIVE` may all use `INSTANT` with an area shape. Shapes centred on the caster use the shape's reach as `range_units`.
- Area actions may have `impact_offsets`. Center and aim freeze at the accepted start; targets are chosen again at each impact, up to the cap. Combining several impacts with a ground zone is rejected.
- `ActionDef.MAX_IMPACTS` rises from 3 to 18, the largest authored plan (Thousand Fists).
- **Regression:** every enemy and boss trace unchanged.

### V101-D53 Typed status (wave 2)
- One entry per actor and status id. Reapplying keeps the larger magnitude and the later expiry; nothing stacks. A status applied at tick T acts from T+1 and is removed on death or attempt end.
- **Slow** scales move speed only. **Haste** adds flat attack speed (cast speed only when the skill says so) under the existing 20,000 bps cap. **Armor Break** is a negative percent Physical DEF row. **Burn** deals `floor(caster MATK at start * magnitude / 10000)` as Magic damage every 30 ticks through the normal damage path.
- **Stun**, at most 30 ticks, blocks movement and new actions, and cancels an action that has not released yet, without refund. An action that still owes impacts counts as not released: the owed impacts are dropped, while released flights, zones and landed hits stay. Bosses ignore Stun and take half Slow, rounded down.
- Status rows must survive an enemy stat change, as `_persistent_rows` does today.
- **Rationale for Slow:** `enemy_chase_source.gd` infers the Spitter shot from unscaled timing, so an attack slow would break it.

### V101-D54 Rank I play, first version (wave 2)
- A Rank I character can use the menu, equip, allocate points, start, farm, retry and use the Bounty Board in Areas 01-03, under the same unlock rules as Base.
- It uses D48 growth and the D49 table, and fights with its career trial family and that family's weapon active. No class active exists in this slice.
- Equipment eligibility is the existing class, rank and level check. Mastery advances for the career trial family only, as now.
- The banked EXP reserve from promotion stays banked and unchanged. It is not lost.
- **Acceptance:** promote, start, gain Lv.31 with 7 attribute points, save, reopen, continue. Base behavior is unchanged.

## 5. Owner questions for later (not needed for waves 1-2)

1. How much EXP reserve is released at promotion (D32 requires a bounded release; no bound is written).
2. Slingshot Lv.60 signature: 85% per arrow, or 95% to follow V101-D40.
3. Whether Rank I players should stay in Areas 01-03 until Area 04 exists, or whether W3 merges to `main` only with Area 04.
4. Respec price (50 x level gold) and skill-book drop rates, before capstones ship.
5. Lower drop rate in later areas (EXT-54), still marked owner-confirm.
6. Whether Slow should also slow attacks.
7. Look and wording of the skill tree, class resource bar and tactics screen, before UI work.

## 6. Follow-ups from the W3-02 review (binding for W3-05)

- `profile()` excludes core passives; the consumer must apply `core_contributions()`. Require menu and live-run oracles that fail when it is missing (Warrior Lv.30 Max HP with the core passive is 474, without it 452).
- Apply class profile and core rows in `v101_loadout_transaction.gd`, `v101_w2_playtest_policy.gd` and `v101_profile_runtime.gd`.
- `game/application/composition/v101_w2_mastery_reward_credit.gd` rejects a level cap other than 30. Add it to W3-05 owned paths, or D54 mastery cannot advance.
- Nit: add a `promoted_from_level = 1` rejection case to `test_rank1_growth.gd`.

## 7. Follow-ups from the W3-03 review

- **W3-05 owns the skill-point wiring:** level-up never writes `skill_points`, so a Rank I row above Lv.30 would be rejected by `SkillPointLedger`. Commit `earned_for(...) - spent`, remove the Rank I SP add in `game/domain/milestones/milestone_rules.gd` (conflicts with D50) and update `test_milestones.gd`. Both files join its owned paths.
- Any W3-06 codec equality check on skill points lands after that fix.
- Nits: `skill_point_ledger.gd` rejects a non-capstone when `books_available` is negative; the bonus-area rule is duplicated with the milestone catalog.

## 8. Open test nits from the wave 1 reviews

- Two hero action impacts in one tick (hit gain and combo counted as specified); two hits taken by a Warrior in one tick (gain per D47).
- `ClassResourceRule.from_row(V101ClassCatalog.resource_row(id))` for all five classes; the row keys are duplicated in two files.
