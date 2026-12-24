# W3 wave 4 advisor record, 2026-12-24

Static reading at `3dd94e98`. The Advisor ran no tests or renders. Authority: the owner delegated design decisions to the Orchestrator and an Advisor on 2026-12-24. Release, tags, art promotion, branch deletion and monetization stay with the owner. Every decision is open to owner correction.

W4-01 (text and test cleanup) and W4-02 (auto-cast phase move) were already in progress and are not planned here.

## 1. Facts read in the code

These are read, not run.

| Fact | Where |
|---|---|
| A skill is live exactly when it has a row in `DEFINITIONS`. The pool, slots, learn command and build screen do not depend on the profession. | `v101_skill_combat_catalog.gd`, `skill_loadout_transaction.gd`, `v101_profile_runtime.gd`, `v101_w2_playtest_policy.gd` |
| The compiler accepts caster-centred areas (circle, cone, line, ring), self-casts and passives. Anything else is `unsupported_delivery`. | `class_skill_compiler.gd` |
| The Brawler core passive and the Chi pool are live data. The Assassin core passive is pending. | `v101_class_catalog.gd:46-62` |
| Gloves reach 30 units, centre to centre, and the hero walks up to that distance. Areas of 35, 40 and 50 units therefore cover the target it is fighting, bosses included. | `v101_w2_base_weapon_content.gd`, `combatant.gd:52`, `movement_phase.gd` |
| Haste has one entry per actor. A second Haste keeps the larger magnitude **and** the later expiry. | `actor_statuses.gd`, `merge` |
| Skill points are derived: earned minus spent. No version 4 save can hold a learned capstone. | `skill_point_ledger.gd`, `skill_loadout_transaction.gd` |
| The gloves rig refuses every action except the two trial actions with melee delivery. A class cast with Gloves would not animate, and its hits would draw a sword slash. | `live_player_rig.gd:273-286`, `fx_layer.gd:810` |
| A pending request that cannot start is dropped with a diagnostic only. The HUD is not told. | `action_scheduler.gd:244-252`, `mvp_main.gd:1822` |

**Corrections to earlier assumptions**

| Assumption | Finding |
|---|---|
| Handoff: "None of these is data only" | Wrong for the Brawler. Rend, Rising Dragon and Hundred Fists fit the live area path as data. They still need visuals. |
| D51, D61 and D67: respec needs save v5 | Only capstones need v5. A respec without capstones fits version 4 (D74). |
| The next step is to finish Warrior | It costs more for less: two new primitives and two new weapon families (D70). |
| Three developers are free | W4-01 and W4-02 use two of the three places. Only one slice can start now. |

## 2. Decisions

All numbers are temporary fixture values. "Document" means `docs/v1.0.1/continuous-loop/SKILLS_AND_WEAPONS.md`.

### V101-D70 Wave 4 scope (A)
- **Rule:** wave 4 delivers a playable Brawler with four skills, Warrior's Rampage, and a paid respec.

| Option | Player gets | Needs | Verdict |
|---|---|---|---|
| Finish Warrior | 3 more skills and 2 weapon families for one profession | N8, N9, Rampage rule, cross-family swap, items, drops, weapon visuals | Later |
| Brawler | A second profession: 2 skills at Lv.31, 2 at Lv.50 | 3 data rows, 1 shared rule, gloves visuals | **Chosen** |
| Assassin | 1 skill in reach (Crescent Flurry) | Pending core passive, dagger visuals, N4 for most others | Next candidate |
| Archer or Wizard | Nothing at Lv.31 without new delivery work | Projectile or target-centred class actives | Later |

- **Reason:** four of five professions can bank points but learn nothing. Brawler removes that for one of them at the lowest combat risk. Rampage comes almost free, because it uses the same new rule as Feral Frenzy.
- **Points are not idle early:** Rising Dragon and Rend take 18 SP to max, which covers Lv.31 to Lv.48. Hundred Fists and Feral Frenzy open at Lv.50 through 6 SP in their branch, without the row 2 passives.
- **Still locked:** Momentum, Second Wind, Predator, Iron Rush, Meteor Fist, Bloodlust, Tremor, every capstone, and all Archer, Wizard and Assassin skills. Meteor Fist cannot be reached without Iron Rush.
- **Reversible:** yes. Removing a row locks the skill, and a learned one then has no effect (D61).

### V101-D71 Brawler area skills (B)
- **Rule:** all three are Physical, use attack speed, and are caster-centred cones aimed at the target.

| Skill | Cone | Max targets | Impacts / end | Coefficient per impact, rank 1 to 5 (bps) | Status |
|---|---|---|---|---|---|
| Rising Dragon | 90°, 40 u | 1 | 10, 20 / 34 | 11000 / 12000 / 13000 / 14000 / 15000 | Stun 18 ticks |
| Hundred Fists | 90°, 35 u | 1 | 6, 12 ... 72 (12) / 84 | 2600 / 2860 / 3120 / 3380 / 3640 | none |
| Rend | 90°, 50 u | 4 | 8, 14, 20 / 32 | 7000 / 7666 / 8333 / 9000 / 9666 | Armor Break 1500 bps, 240 ticks |

- **From the document (lines 356, 358, 364):** ranges, impact ticks, statuses, Rend's shape and cap, and the damage totals. Cost and cooldown stay in `V101SkillCatalog`.
- **Proposed here:**
  - Rising Dragon and Hundred Fists are a one-target cone, where the document says melee contact. The compiler needs no new delivery, and later impacts can hit another enemy if the first one dies.
  - "Total" is divided by the number of impacts and floored. Rend loses at most 2 bps in total.
  - Statuses apply on every impact, as in the current host.
- **Synergy (D65), Gloves equipped:** Rising Dragon 12650 / 13800 / 14950 / 16100 / 17250. Hundred Fists 2990 / 3289 / 3588 / 3887 / 4186. Rend gets none, because its family is Claws.
- **Oracles** (growth only, no gear or attributes; the test must first confirm PATK 131 at Lv.31 and 169 at Lv.50):

| Case | Result |
|---|---|
| Rising Dragon R1, Gloves, PDEF 2 | 165 - 2 = 163, twice |
| Rend R1, PDEF 20 | 91 - 20 = 71, then 91 - 17 = 74 twice (Armor Break acts from the next tick) |
| Hundred Fists R1, Gloves, Lv.50, PDEF 2 | 50 - 2 = 48, twelve times = 576 |
| Rising Dragon on a boss | full damage, no Stun |

- **Chi:** at neutral speed the first Gloves hit gives nothing and each later one gives 800. From an empty pool, 3000 is reached on the fifth hit (4 x 800 plus regeneration). A class cast usually breaks the 60-tick combo, so the next hit gives nothing. Keep this; it is the D47 rule.
- **Files:** `v101_skill_combat_catalog.gd`. **Reversible:** yes, data only.

### V101-D72 Two Hastes on one hero (C)
- **Problem:** War Cry (480 ticks) cast during Rampage (360 ticks) would keep Rampage's larger speed for War Cry's longer time. Rampage cast during War Cry has the same fault.
- **Rule:** amends D53 for Haste only.
  1. Haste keeps one entry per source action. The same source still merges by D53.
  2. The effective Haste is the largest active entry. Entries never add up, and each expires on its own.
  3. Auto-cast skips a self-cast while a Haste at least as strong is active, so no resource is wasted.
- **Oracles** (Rampage 2500 for 360 ticks, War Cry 2300 for 480 ticks):

| Applied | Effective Haste |
|---|---|
| Rampage at 100, War Cry at 200 (direct test, bypassing rule 3) | 2500 on ticks 201-460, 2300 on 461-680, none from 681 |
| War Cry at 100, Rampage at 200 | 2500 on ticks 201-560, 2300 on 561-580, none from 581 |

- **Files:** `actor_statuses.gd`, `simulation_host.gd`, `auto_cast_phase.gd` (from W4-02), `class_auto_cast_policy.gd`. **Reversible:** yes; nothing is saved.

### V101-D73 Rampage and Feral Frenzy (B)
- **Rule:** a Haste status may carry `normal_gain_x100`. While that entry is active, each impact of a NORMAL action that already counts as a hit under D47 gives this extra amount, once per impact.

| Skill (document line) | Haste, rank 1 to 5 (bps) | Duration | Extra per normal hit | Impact / end |
|---|---|---|---|---|
| Rampage (251) | 2500 / 3000 / 3500 / 4000 / 4500 | 360 | 300 (3 Rage) | 6 / 18 |
| Feral Frenzy (366) | 3000 / 3500 / 4000 / 4500 / 5000 | 300 | 400 (4 Chi) | 6 / 18 |

- **Details:**
  - Weapon actives, class actives, splash and zone pulses give no bonus.
  - The bonus does not need a combo. Synergy never raises it.
  - The bonus of the largest active entry that has one applies. It ends with its own entry, even if another Haste is stronger.
  - No synergy applies to either skill today, because Saber and Claws cannot be equipped.
- **Oracles:**

| Case | Result |
|---|---|
| Rampage R1, Sword normal | 12 / 30 becomes 10 / 25 (windup and recovery round up separately); a hit gives 600 + 300 = 900 Rage x100 |
| Rampage, sword weapon active | 600 |
| Feral Frenzy R1, Gloves normal | 10 / 33 becomes 8 / 26 |
| Feral Frenzy, combo hit / first hit | 1200 / 400 Chi x100 |

- **Trap:** `StatusDef.copy_list` rebuilds each status field by field. The new field must be added there, or it is lost silently.
- **Files:** `status_def.gd`, `actor_statuses.gd`, `class_action_state.gd`, `action_scheduler.gd`, `simulation_host.gd`, `class_skill_compiler.gd`, `v101_skill_combat_catalog.gd`. **Reversible:** yes.

### V101-D74 Respec now, without save v5 (D)
- **Rule:** in the menu, a Rank I character can refund all class skills for `50 x character level` gold (document line 213, EXT-27).
  - Result in one save: `learned_skills` is empty, `skill_points` equals the points earned, both slots are empty, and gold drops by the price.
  - Attribute points, mastery and items do not change.
  - Refusals change nothing: `nothing_learned` first, then `not_enough_gold`. The existing character, revision and menu checks come before both.
  - No `respec_count` is stored. The document lists it (line 467), but nothing uses it and it would need a new save field.
- **Reason:** wave 4 changes which skills are worth points, and Warriors have already spent theirs. Version 4 can hold the result, so no migration is needed. This replaces "respec waits for v5" in D51, D61 and D67. Capstones still wait for v5.
- **Must a respec come before more skills?** Not technically. It should be in the same merge, so that no player sees new skills without a way to change.
- **Oracles:**

| Case | Result |
|---|---|
| Lv.31, one skill at rank 1, 1550 gold | 0 gold, 1 point, nothing learned, empty slots |
| Same with 1549 gold | `not_enough_gold`, row unchanged |
| Lv.60 / Lv.80 price | 3000 / 4000 gold |
| Nothing learned | `nothing_learned`, gold unchanged |
| Failed save | the previous profile stays, as for other menu commands |

- **Price check (judgement):** by the drop table, 1550 gold is roughly 970 small-enemy kills in Area 03, before bosses, bounties and salvage. That is noticeable but reachable. The amount is the easiest thing for the owner to change.
- **Files:** `skill_loadout_transaction.gd`, `v101_profile_runtime.gd`, later the build screen. **Reversible:** the feature is; a respec that a player has paid for is not.

### V101-D75 "Skill queued" (C)
- **Rule:** fix it now, as display only. The weapon active read model gains `queued`: true while a weapon active that the player pressed is pending. An automatic request does not count. "Skill queued" is shown only while that is true. When it becomes false:
  - the cooldown is running: the cast started, so the text is cleared;
  - otherwise: the request was dropped, so the text becomes "Skill not cast".
- **Reason:** the current text is a 4-second timer that claims something no longer true. Combat, cost and cooldown do not change.
- **Not done:** the request is not moved to another target. That would change D68.
- **Oracle:** press, then the target dies before the start: no cooldown, no `ACTION_STARTED`, and the text changes on the next HUD refresh. A normal press clears the text at the start.
- **Files:** `simulation_host.gd` (one key), `action_scheduler.gd` (`pending_category` exists but does not separate manual from automatic requests), then `mvp_main.gd`. **Reversible:** yes.

### V101-D76 Gloves presentation of class actives (C)
- **Rule:** use the existing punch poses and effects. No new or promoted art.
  - The gloves rig accepts any `CLASS_ACTIVE` start by category, never by skill id.
  - Each impact index that lands shows a punch contact, so Hundred Fists reads as many punches. The victim may differ from the start target.
  - If the first impact hits nothing, the pose recovers at the release tick and does not freeze.
  - A self-cast plays one punch and does not turn the hero.
  - A hit whose origin family is Gloves or Dagger never draws the sword arc, whatever its delivery kind.
- **Resource bar:** W4-01 already gives each resource its own colour. Nothing to add.
- **Files:** `live_player_rig.gd`, `fx_layer.gd`, `active_skill_art.gd`, `arena_view.gd`. **Reversible:** yes, display only.

### V101-D77 Questions this scope does not hit (C)

| Question | Status |
|---|---|
| Auto-cast hold timer restarting after a class cast | **Open, no effect now.** Only the Slingshot rule ever holds. Settle it with the Archer. |
| Rings with an inner radius | **No change.** No wave 4 skill uses one. |
| Burn presentation and enemy Haste | **D66 stands.** Neither is used. |
| Cross-family weapon swap | **Open.** A Rank I Brawler can hold only Gloves. Test it with the first extra family. |
| Target-centred areas | **Open.** First needed by Meteor Fist, after Iron Rush (N4). |

## 3. Wave 4 plan

**Shared primitives:** one new field on Haste (D73) and one entry per Haste source (D72). N4, N8, N9 and N10 all wait.

**Reuse check (R01 to R08):** no class or skill id may appear in a branch in combat, compiler, rig or effects code. W4-06 must include one data-only variant test: a Haste with a different bonus needs a row and no code.

**Order**

| Slice | Can start | Depends on | Load | Size guess |
|---|---|---|---|---|
| W4-03 Brawler area skills | **now, first** | none | heavy | small |
| W4-04 Respec transaction | now, when a place is free | none | heavy | small to medium |
| W4-05 Gloves visuals | now, when a place is free | none | light | medium |
| W4-06 Haste and resource bonus | after W4-02 and W4-03 | both integrated | heavy | medium to large |
| W4-07 UI wiring | after W4-01, W4-04 and W4-06 | all integrated | light | medium |
| W4-08 End-to-end proof | last | all | heavy | medium |

W4-03, W4-04 and W4-05 do not touch `simulation_host.gd`, the new auto-cast file, or any file changed in the W4-01 worktree when this was written. Base for these three: `3dd94e98`, or the integration head if it has moved. At most 3 developers and 2 with heavy Godot work, counting W4-01 and W4-02. Developers report new test scripts; only the Integrator edits `tools/bootstrap/suites.json`.

### Batch 1

**W4-03 Brawler area skills**
- **Goal:** a promoted Brawler can learn, slot and auto-cast Rising Dragon, Rend and Hundred Fists.
- **Owns:**
  - `game/content/skills/v101_skill_combat_catalog.gd`
  - `tests/unit/V101_LOOP_BRAWLER/`, `tests/integration/V101_LOOP_BRAWLER/` (new)
  - `tests/integration/V101_LOOP_SKILLS/test_skill_transaction.gd` (it asserts that only Warrior has a live first skill)
- **Decision:** D71. If the compiler refuses a row, stop and report; do not widen it.
- **Acceptance:**
  - All D71 oracles and all five ranks as integers.
  - One live run: 3000 Chi debited once, 480-tick cooldown, damage on an enemy; learn, save and reopen keep rank, slot and points.
  - Hundred Fists: 12 hits on a still target. When the target dies early, the remaining impacts hit another enemy in the cone or nothing, without an error.
  - **Measure and report:** the average number of Hundred Fists impacts that land in a normal Area 01 run. Below 8 of 12, bring it back to the Advisor before the merge.
- **Suites:** `V101_LOOP_WARRIOR`, `V101_LOOP_SKILLS`, `V101_LOOP_SKILLS_TX`, `V101_LOOP_RESOURCE`, `V101_LOOP_AUTOSKILL`, `V101_LOOP_RANK1`, `V101_LOOP_SKILL_UI`.
- **Non-goals:** Feral Frenzy, visuals, Claws and Knuckle dusters.

**W4-04 Respec transaction**
- **Goal:** D74 as a tested command, without UI.
- **Owns:** `skill_loadout_transaction.gd`, `v101_profile_runtime.gd`, `tests/integration/V101_LOOP_SKILLS/test_skill_respec.gd` (new).
- **Work:** add the operation `respec` to `stage` (skill id empty, slot -1). `MvpGame.skill_command` already passes the operation through. Use the same empty slot value that clearing both slots gives. Spend gold through the wallet's exact string format.
- **Read model, frozen now:** `skill_build` gains `respec_cost` (int) and `gold` (int).
- **Acceptance:** D74 oracles; stale revision, other character and active run refused; a respec followed by learning again works after reopen; a stored row with a learned but undefined skill is refunded too.
- **Suites:** `V101_LOOP_SKILLS`, `V101_LOOP_SKILLS_TX`, `V101_LOOP_SAVE`, `V101_LOOP_WARRIOR`, `V101_LOOP_RANK1`, `V101_LOOP_SKILL_UI`, `V101_W2_WALLET`.
- **Non-goals:** screen changes, capstones, attribute points.

**W4-05 Gloves visuals**
- **Goal:** D76.
- **Owns:** `live_player_rig.gd`, `fx_layer.gd`, `active_skill_art.gd`, `arena_view.gd`, `tests/scenarios/V101_LOOP_BRAWLER_VIEW/` (new).
- **Work:** use a test-local class action, so the slice does not wait for W4-03.
- **Acceptance:** one cast cue per start; no sword arc from Gloves; 12 impacts stay inside the effect pool; a cast that hits nothing recovers; cancel and death leave no stuck pose; Gloves trial actions look the same as before.
- **Suites:** `V101_LOOP_WARRIOR_VIEW`, `V101_W2_TIER_ART`, `V101_LOOP_AREA_VIEW`, `V101_LOOP_PRESENT_PERF`, `V101_W2_WEARABLE_VIEW`, `V101_W2_SKILL_PANEL`.
- **Non-goals:** new art, sound, Dagger animation.

### Batch 2

**W4-06 Haste sources, resource bonus, Rampage and Feral Frenzy**
- **Goal:** D72, D73 and the `queued` key of D75.
- **Owns:**
  - `status_def.gd`, `actor_statuses.gd`, `class_action_state.gd`, `action_scheduler.gd`
  - `simulation_host.gd`, `auto_cast_phase.gd`, `class_auto_cast_policy.gd`
  - `class_skill_compiler.gd`, `v101_skill_combat_catalog.gd`
  - tests under `V101_LOOP_STATUS`, `V101_LOOP_RESOURCE`, `V101_LOOP_AUTOSKILL`, `V101_LOOP_WARRIOR`, `V101_LOOP_BRAWLER`
  - `tests/unit/V101_LOOP_SKILL_UI/test_skill_build_model.gd`, only for the list of locked skills
- **Note:** four test files use Rampage as the example of a skill without a definition: `test_skill_command.gd`, `test_skill_availability.gd`, `test_class_skill_compiler.gd` and `test_skill_build_model.gd`. Replace it with Bloodlust or Tremor; do not delete the check.
- **Acceptance:** D72, D73 and D75 oracles; identical traces at 1x to 4x; no change in traces for a hero without Haste; the speed cap of 20000 bps still holds; the data-only variant test.
- **Suites:** the five above, `V101_W1_ACTIONS`, `V101_LOOP_PRIMITIVES`, `V101_W2_ACTIVE_AUTOCAST`, `V101_W2_CADENCE_MATRIX`, `V101_LOOP_BOSSES`, `V101_LOOP_PERF`.
- **If review finds it too large:** land D72 and `queued` first, then D73.
- **Non-goals:** N8, N9, enemy Haste, Burn.

### Batch 3

**W4-07 UI wiring**
- **Goal:** the player can respec and reads correct texts.
- **Owns:** `mvp_main.gd`, `skill_build_model.gd`, `skill_build_screen.gd`, `v101_rank_profession_confirmation.gd`, `tests/unit/V101_LOOP_SKILL_UI/`, `tests/scenarios/V101_LOOP_WARRIOR/test_skill_screen_wiring.gd`, `tests/integration/V101_W2_BASE/test_w2_reward_rank1_f5.gd` (pinned text only).
- **Work:**
  - A "Refund all" button with the price, and a second press to confirm. It is disabled with a reason when gold is short or nothing is learned. The 400 ms wait of D69 applies.
  - Replace both "cannot be refunded" texts with "Skill points can be refunded for gold in the menu".
  - Describe the resource bonus, for example "+3 Rage per normal hit".
  - The D75 message.
- **Acceptance:** one confirmed respec spends the price once, also on a double press; keyboard focus reaches both presses; no overflow at 1280x720 and 1920x1080; D75 oracle through the real main scene.
- **Suites:** `V101_LOOP_SKILL_UI`, `V101_LOOP_WARRIOR_PLAY`, `V101_W2_SKILL_PANEL`, `V101_W2_MENU_POLISH`, `V101_W2_RANK1_ACCEPTANCE`, `V101_LOOP_HUD`.

### Batch 4

**W4-08 End-to-end proof**
- **Goal:** the player-visible result on the real main scene.
- **Owns:** `tests/scenarios/V101_LOOP_BRAWLER/` (new). Fixes go back to the owning slice.
- **Test:** promote a Brawler, reach Lv.31, learn and slot Rising Dragon, start a run, see one auto-cast that debits 3000 Chi and damages an enemy, save, reopen, respec, learn Rend. Repeat one Rampage cast on a Lv.50 Warrior. Assassin still banks points and shows no Learn button.
- **Render check:** software-rendered Linux captures at 1280x720 and 1920x1080. They say nothing about Windows or a real GPU.
- **Exit:** full gate PASS, review with no must-fix including R01 to R08, then `integration/w3-rank1`, then `handoff/main-local` as in D60.

**After wave 4:** Assassin's Crescent Flurry with the pending core passive, or N8 with Bloodlust and Predator, which one primitive serves in two professions.

## 4. Risks

1. **Hundred Fists may miss.** Its cone is fixed at the start for 72 ticks, and I did not verify whether the hero moves during a cast. W4-03 measures it.
2. **Hundred Fists is weak against high defense,** because defense is subtracted 12 times. At Lv.50 against PDEF 12 it still deals 38 per impact at rank 1, before frontal reduction.
3. **W4-06 carries the technical risk.** It changes shared status and resource code used by every profession.
4. **Late skills are slow to reach.** Hundred Fists, Feral Frenzy and Rampage need Lv.50, and there is no human pacing data for Lv.31 to Lv.50. The first visible results are Rising Dragon and Rend.
5. **An older build still rejects a save with learned skills** and moves it aside. Wave 4 does not change that.
6. **One Tester run in wave 3** saw a weapon active click start no cast, cause not found. The `queued` key may help to diagnose it; it is not a fix.

## 5. For the owner

Nothing here blocks the work. Open to correction: the respec price, the choice of Brawler, and the look of punches for class skills. Only the owner can fast-forward `main`, play on Windows and approve new art.

## 6. Addition, 2026-12-24: V101-D78 and D79

Where this section differs from the plan above, it wins.

### Facts

**Read in the code**

| Fact | Where |
|---|---|
| The hero is meant to move while it acts. The movement phase never checks for a running action, and the controller sends a move whenever its target is out of reach. | `simulation_host.gd` `step`, `movement_phase.gd`, `warrior_controller.gd` `produce` |
| Later impacts reuse the start position on purpose (V101-D52), and a test pins it. | `action_scheduler.gd:435`, `telegraphed_impact.gd` `repeat_at`, `test_player_area.gd` `test_a_moving_caster_leaves_the_area_where_the_cast_started` |
| Whirl has the same fault. Its circle stays where the cast began although the document says "on caster". It is the only multi-impact Warrior skill. Its 90-unit radius hides the fault; nobody measured it. | `v101_skill_combat_catalog.gd` |
| No enemy, boss or weapon action combines a repeated impact plan with a caster-centred area. | `area_boss_content.gd`, `elite_affixes.gd`, `v101_w2_base_weapon_content.gd` |
| The area cue is drawn at the start position and pulses there on every later hit. | `active_skill_art.gd` `AreaCues` |

**Measured by the W4-03 probe** (rank 1, one skill, average impacts per cast)

| Skill | Area 01 | Area 01, all STR | Area 03 | Area 03, all STR |
|---|---|---|---|---|
| Hundred Fists, Lv.50 (of 12) | 2.05 | 1.10 | 8.48 | 2.00 |
| Rising Dragon, Lv.31 (of 2) | 1.12 | 1.02 | 1.80 | 1.21 |
| Rend, Lv.31 (of 3) | 1.15 | 1.02 | 2.58 | 1.26 |

Every missed impact had its start target dead and nobody else in the frozen cone. No boss cast was recorded.

**The Orchestrator's reading**
- **Right:** "8 of 12 in Area 01" was a poor threshold, and it was mine. It mostly measures overkill.
- **Incomplete:** overkill explains why the first target is gone. It does not explain why the flurry ignores the enemy the hero is already punching next. That part is a rule fault, and Area 03 with STR shows it too.
- **Correction:** Hundred Fists costs 5000 Chi and has a 720-tick cooldown. 3000 and 480 belong to Rising Dragon and Rend.

### V101-D78 Enemy flash limit (already decided and built in W4-05)
- **Rule:** an enemy's white body flash restarts at most once per 0.33 s of real time, at any game speed. The fade stays on the presentation clock, so a single hit looks the same. Flinch, effects, numbers and health bar do not change.
- **Reason:** 12 impacts in 72 ticks would otherwise flash the body 10 times per second, and more at higher game speed.
- **Limit of the claim:** the cap is per enemy. It is not proof of meeting a photosensitivity standard.
- **Files:** `enemy_view.gd`, `test_enemy_flash_cap.gd`. **Reversible:** yes, display only.

### V101-D79 Later impacts follow the caster
- **Rule:** an area action may carry `area_follows_caster`. Then each impact after the first is placed again on its own tick, after movement:
  1. The centre is the caster's current position.
  2. A cone or line aims at the original target if it is alive and within the action's reach. Otherwise it aims at the nearest living hostile within reach, then the lowest actor id.
  3. With nobody in reach, the last aim is kept and the impact hits nothing. The cast goes on.
- **Unchanged:** the first impact, all single-impact actions, impact ticks, damage, target caps, cost, cooldown, and the Stun rule of D55. Without the flag, D52 applies as before, so enemy warnings stay truthful.
- **Values:** the catalog key `follow_caster` is true for Hundred Fists, Rising Dragon, Rend and Whirl. It is optional and false by default.
- **Validation:** the flag needs a class active, a caster-centred area and at least two impacts.
- **Reason:** the hero is built to walk while acting. A flurry or a spin belongs to the body, not to a spot on the floor.

| Option | Verdict |
|---|---|
| (a) Keep as is, add a boss oracle | No. A boss oracle would pass and hide the fault. |
| (b) Follow and re-aim | **Chosen.** Small, and it fixes the shipped Whirl too. |
| (c) Hold for targets that survive, or prefer bosses | No. The recorded intent is that a skill fires when ready, and about one enemy is in the cone, so a preference has nothing to choose from. |
| (d) End the cast early | No. While nobody is in reach, a normal attack could not start either. It would add a new way to cancel, with little gain. |

- **Is the spent Chi a problem?** Judgement: not now. In steady fighting, 720 ticks leave room for roughly 19 normal hits, far more Chi than the 5000 spent. A cast on a weak enemy still looks like overkill, and that is accepted.
- **Oracles** (neutral attack speed, Gloves, rank 1; the test must first confirm that the hero walks 2 units per tick):

| Case | Now | With D79 |
|---|---|---|
| Hundred Fists, still target that survives | 12 of 12 | 12 of 12, same ticks and damage |
| Hundred Fists: target at 30 dies on impact 1 (tick 6). The next enemy stands still at 100 on the same line, and the hero walks to it from tick 7. | 1 | 7: ticks 6, 42, 48, 54, 60, 66, 72 |
| Whirl: target at 30 is removed after tick 10. Another enemy is at 120, and the hero walks to it from tick 11. | the second enemy is never hit | it is hit once, at tick 30 |
| Original target alive in reach, another enemy nearer on the other side | aims at the original | aims at the original |
| Original target dead, two enemies equally near | depends on the frozen cone | the lower actor id |
| Same action without the flag | frozen | frozen |

- **Trace changes:** only runs in which one of the four skills is cast and the hero moves or the first target is lost. All other traces must be identical.
- **Files:** `action_def.gd` (field, `duplicate_def`, validation), `telegraphed_impact.gd`, `action_scheduler.gd`, `class_skill_compiler.gd`, `v101_skill_combat_catalog.gd`, and the area cue. **Reversible:** yes; remove the key from the rows. Nothing is saved.

**Acceptance number, replacing "8 of 12 in Area 01"**

| Check | Pass |
|---|---|
| **Main rule:** a later impact while a living hostile is within reach of the hero, measured after movement | lands at least one hit in 100% of cases, over every probe run |
| **Boss:** at least 10 Hundred Fists casts at a boss that survives the cast, without the hero being stunned or dying | 12 of 12 impacts in every cast |
| **Same-level sanity check:** Area 03, Lv.50, no attributes, same two seeds, at least 80 casts | average at least 8.5 of 12 (8.48 now) |
| Area 01, and all runs with STR | report only; overkill decides these |

If only the third check misses narrowly, bring the numbers back. Runs diverge after the change, so that average has some noise.

### Changes to the plan

**W4-03 may merge into `integration/w3-rank1` as it is,** once its normal review and Tester pass. Its data matches D71, and the fault is in the shared rule. The integration branch must not go to `main` or `handoff/main-local` before W4-09 is in.

**Replace the last acceptance point of W4-03 with:**
- Measured at `6d203aef`: see D79. The threshold "8 of 12 in Area 01" is withdrawn; W4-09 carries the new checks.

**New slice W4-09 Following impacts** (heavy, small)
- **Goal:** D79.
- **Depends on:** W4-03 and W4-05 integrated. **Runs before W4-06,** because both change the scheduler, compiler and catalog. If W4-06 has already started, W4-09 follows it instead; never run them in parallel.
- **Owns:**
  - `action_def.gd`, `telegraphed_impact.gd`, `action_scheduler.gd`
  - `class_skill_compiler.gd`, `v101_skill_combat_catalog.gd`
  - `sim_event.gd`, `simulation_host.gd` (event emission only), `combat_visual_projection.gd`, `active_skill_art.gd`, `fx_layer.gd`, `arena_view.gd`
  - `tests/integration/V101_LOOP_PRIMITIVES/test_following_area.gd` (new), `tests/unit/V101_LOOP_WARRIOR/`, `tests/unit/V101_LOOP_BRAWLER/`, `tests/scenarios/V101_LOOP_BRAWLER_VIEW/`
- **Area cue:** for a following action, draw it at the hero's displayed position and turn it only when a hit lands. If that grows beyond a small change, end the cue after the first impact instead. It must never pulse at the old position.
- **Keep:** the existing frozen-area tests stay unchanged and must pass. They now cover actions without the flag.
- **Acceptance:** all D79 oracles and the table above; identical traces at 1x to 4x; one data-only variant test (a row with the key and no code). Run the W4-03 probe again, plus a boss run. The probe stays outside the repository.
- **Suites:** `V101_LOOP_PRIMITIVES`, `V101_W1_ACTIONS`, `V101_LOOP_STATUS`, `V101_LOOP_AUTOSKILL`, `V101_LOOP_WARRIOR`, `V101_LOOP_WARRIOR_VIEW`, `V101_LOOP_BOSSES`, `V101_LOOP_ELITES`, `V101_LOOP_AREA_VIEW`, `V101_LOOP_PRESENT_PERF`, and the new Brawler suites.
- **Non-goals:** auto-cast target choice, early end, new shapes, enemy actions.

**W4-06:** its base is now the integration head after W4-09. Its scope does not change.

**W4-08:** it also depends on W4-09. Add one Hundred Fists cast at a boss to the end-to-end run.

**Order:** W4-03 and W4-05, then W4-09, W4-06, W4-07, W4-08. W4-04 stays independent.

**Risk 1 of the plan becomes:** "Hundred Fists missed because its area stayed behind. D79 fixes the rule. What remains is overkill on weak enemies."
