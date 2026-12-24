# W3 wave 3 advisor record, 2026-12-24

Static reading at `ac62cf34`. The Advisor ran no tests or renders. Authority: the owner delegated design decisions to the Orchestrator and an Advisor on 2026-12-24, and authorized pushes as work completes and merges into `main`. Release, tags, art promotion, branch deletion and monetization stay with the owner. Every decision is open to owner correction.

## 1. Decisions

All numbers are temporary fixture values.

### V101-D55 Stun drops owed impacts (A: confirmed)
- **Rule:** a Stun that lands while an action still owes impacts cancels the action. Every owed impact is dropped. Resource and cooldown are not refunded. Released flights, zones and landed hits stay.
- **Rationale:** this matches the code and D47 (no refund after an accepted start). It is one rule for heroes and enemies.
- **Oracle:** Whirl (impacts at 10, 20, 30) stunned after tick 10 and before tick 20 lands exactly 1 impact. Rage is debited once (4000) and the 600-tick cooldown is kept.
- **Files:** none in production; one test in W3-08. **Reversible:** yes.

### V101-D56 Overflow EXP at Lv.80 (B: keep the code, amend D54)
- **Rule:** promotion releases nothing from `exp_reserve`. After that, EXP discarded at the Rank I cap (Lv.80) is added to the reserve, as D32 describes. The D54 sentence "stays banked and unchanged" now means "promotion does not change it".
- **Rationale:** `V101W2MasteryRewardCredit` checks the exact reserve change. Removing the addition would break mastery credit at Lv.80.
- **Oracle:** at Lv.80, an award of N x100 that is fully discarded raises the reserve by exactly N, and mastery still advances from the original battle EXP. Below Lv.80 the reserve does not change.
- **Files:** `docs/v1.0.1/DECISIONS.md`, `W3_PLAN.md`. **Reversible:** yes. No release happens until the owner sets the amount.

### V101-D57 Rank I label (C: show the profession)
- **Rule:** wherever the menu shows a class name for a Rank I character, show the profession and rank, for example `WARRIOR · RANK I`. A Base character still shows `BASE`. `class_id` stays `base` in the menu projection, because body and motion depend on it.
- **Trap:** `ClassPicker.class_name_of()` returns `MAGE` for everything except `base` and `warrior`, so passing it a profession would label an Archer as MAGE. Use the existing `profession_label` in `v101_rank_progression_menu.gd`.
- **Oracle:** the five professions give five distinct labels, none is MAGE, and existing Base labels are unchanged.
- **Files:** `game/presentation/screens/menu/menu_screen.gd`, `game/presentation/screens/classes/class_picker.gd`. **Reversible:** yes, display only.

### V101-D58 XP bounty targets (D: follow the XP multiplier)
- **Rule:** the fallback target of the `experience` bounty scales with the area's `xp_mult_bps`, not with the currency multiplier. Rewards and `prospector` do not change. Cards already drawn keep their target. This amends D43.
- **Rationale:** the retune lowered area XP to 10000/12000/18000, while the target still uses 10000/18000/30000. That mismatch is the 1.5 to 1.67 times extra kills.
- **Oracle:** base 5000 gives 5000 / 6000 / 9000 x100 in Areas 01 / 02 / 03 (now 5000 / 9000 / 15000).
- **Files:** `game/domain/bounties/bounty_catalog.gd` and its tests. Read the value from the area row; do not copy the table. **Reversible:** yes.

### V101-D59 Cards a Rank I character cannot finish (E: free redraw)
- **Rule:** for a Rank I character, `BountyService.refill` also redraws, for free, any card in state `active` that is:
  - an `armory_trial`, or
  - a `mastery_drill` whose family is not the career family.

  Cards in state `complete` stay claimable. `splash_master` stays, because career mastery keeps rising.
- **New finding:** the handoff missed the `mastery_drill` case. Only the career bank advances at Rank I, so a drill for another family can never finish.
- **Oracle:** a promoted Sword character with an active `armory_trial`, an active Dagger drill, a Sword drill at 40% and a complete `armory_trial` has exactly the first two redrawn. The Sword drill keeps its progress and the reroll price is unchanged.
- **Files:** `game/application/bounties/bounty_service.gd` and its tests. **Reversible:** yes, but redrawn cards do not come back.

### V101-D60 Merge into main (F: now)
- **Rule:** merge `integration/w3-rank1` into `main` now with `--no-ff`. Merge wave 3 only when W3-14 passes a full gate and has a review with no open must-fix.
- **Rationale:**
  - `main` leaves a promoted character read-only. This merge removes that dead end.
  - The D45 conditions hold: W2 is closed, and a pacing result is recorded (simulated only).
  - The save stays at version 4. On the old `main`, a Rank I row stays at Lv.30 and live milestones pay 0 SP, so its `skill_points` is 0 and the stricter codec accepts it. The W3-06 Tester also loaded 20 older Rank I saves unchanged.
  - Skills cannot be learned from any screen yet, so a player cannot spend points on something with no effect.
- **Before the merge:** fetch; confirm the remote `main` is an ancestor; confirm nothing but documents changed since `0f393cd4`. If code changed, run the full gate again.
- **State in the merge message:** rendered, Windows, physical iGPU and human playthrough are NOT_RUN.
- **Warning for the owner:** back up the save first. After a character passes Lv.30 at Rank I, an older build may reject the save and move it aside.
- **Reversible:** the code is (revert the merge). Progress made past Lv.30 is not usable in the older build.

### V101-D61 Only skills with a live effect can be learned
- **Rule:** `menu_skill` refuses `learn` and rank up with `skill_not_available` unless the skill has a combat definition. Wave 3 allows six Warrior skills: War Cry, Iron Skin, Whirl, Rending Slash, Earthsplitter, Seismic Ring. Other skills are visible but locked, and other professions keep their points.
- **UI text:** "Points cannot be refunded yet", because respec needs save v5.
- **Order:** availability is checked after character and revision, and before point costs. A refusal changes nothing.
- **Existing saves:** the codec still accepts a learned skill that has no combat definition. It has no effect and does not block a run.
- **Files:** `v101_profile_runtime.gd`, `skill_loadout_transaction.gd`. **Reversible:** yes; each later slice widens the list.

### V101-D62 Self-cast actions
- **Rule:** new delivery kind `self`, for `CLASS_ACTIVE` only. The target is the source, the coefficient is 0, and `statuses` is required (Haste only for now). Area, projectile and multi-impact fields are refused. It changes no HP, creates no hit event and gives no resource. The status applies at the release tick and acts from the next tick.
- **Oracle:** War Cry R1 starting at tick T applies at T+4, acts from T+5, debits 3000 Rage once, and leaves HP and mastery unchanged. Every other delivery kind still rejects source == target and coefficient 0.
- **Files:** `action_def.gd`, `action_scheduler.gd`, `simulation_host.gd`. **Reversible:** yes.

### V101-D63 Auto-cast of class actives
- **Rule:** in the current auto-cast phase, under the same WAVE gate, try slot 1, then slot 2, then the weapon active. Submit at most one action per tick. Skip a slot that cannot cast; do not save Rage for it.
- **A slot can cast when:** its cooldown is ready, the resource covers the cost, the hero is not stunned, and the controller has a target.
- **Area skills:** at least 1 living hostile must be inside the shape as it would freeze this tick. The submitted target is the controller target if it is inside, otherwise the nearest one inside, then the lowest actor id.
- **Seismic Ring:** enemies closer than 40 units do not count.
- **Oracles:**
  - With 3000 Rage, Rending Slash in slot 1 and one enemy at 60 units in front, it casts. At 80 units it does not, and the weapon active may cast.
  - Seismic Ring with its only enemy at 30 units does not cast. At 41 units it does.
  - With no class action registered, every existing trace is identical.
- **Files:** `simulation_host.gd`, new `game/application/simulation/class_auto_cast_policy.gd`. **Reversible:** yes. Tactics rules replace the fixed order later.

### V101-D64 Kills and weapon swaps with class actives
- **Rule 1:** a kill by a class active credits mastery to the equipped family (D18). Set `origin_family_id` when the action is compiled, and let the lethal capture accept `CLASS_ACTIVE`. `skill_finisher` still counts weapon actives only. Class actives give no hit-dealt Rage (D47).
- **Rule 2:** the weapon rebind checks count only the `NORMAL` and `WEAPON_ACTIVE` lanes. Class actives stay bound through a swap, keep their cooldowns, and are recompiled for the new family.
- **Rationale:** the current code accepts only NORMAL and WEAPON_ACTIVE in `_capture_w2_lethal_impact`, and requires exactly two actions in `_weapon_rebind_lanes` and `mvp_game._prepare_live_playtest_binding`. Without this rule, class kills give no mastery, and in-run weapon swaps fail or drop the skills.
- **Files:** `simulation_host.gd`, `mvp_game.gd`. **Reversible:** yes.

### V101-D65 Branch synergy (EXT-26 made exact)
- **Rule:** while the branch family is equipped, use `floor(value * 11500 / 10000)` on the damage coefficient of an active and on the Haste magnitude of a self-cast. It does not apply to passives, or to the statuses of damage skills.
- **Wave 3 effect:** a Rank I Warrior holds a Sword, so only Vanguard skills get it.
- **Oracle:** Whirl per hit 7000/7700/8400/9100/9800 becomes 8050/8855/9660/10465/11270. War Cry 1200/1400/1600/1800/2000 becomes 1380/1610/1840/2070/2300.
- **Reversible:** yes.

### V101-D66 Burn presentation and enemy Haste (wait, with the rule fixed now)
- **Burn:** no wave 3 skill uses it. When it is bound, a hit row with `delivery_kind` `burn` shows only the damage number and the HP change. It draws no slash or claw and never releases an enemy windup.
- **Enemy Haste:** no live content applies the typed Haste status to an enemy; the elite "Hasted" affix is a separate system. When it is bound, an authored windup that meets the minimum is clamped up to 30 ticks (45 for bosses) after scaling, instead of rejected. An authored windup below the minimum is still rejected.
- **Oracles:** an authored 45-tick boss windup at 12000 bps scales to 38 and is clamped to 45. An authored 20-tick enemy area windup is still rejected.
- **Trigger:** the first slice that authors either status must implement its rule first. **Reversible:** yes.

### V101-D67 Older questions of W3_PLAN section 5 (G)

| Question | Status |
|---|---|
| 1. EXP reserve release amount | **Open.** Economy choice; D56 keeps the EXP safe. |
| 2. Slingshot Lv.60 signature | **Open.** Not a Warrior weapon. |
| 3. Stay in Areas 01-03, or wait for Area 04 | **Answered by D60:** merge now; Rank I plays Areas 01-03. |
| 4. Respec price and book rates | **Open.** Both need save v5. D61 tells the player. |
| 5. Lower drop rate in later areas | **Open.** No effect on skills. |
| 6. Should Slow slow attacks | **Answered: no.** Slow stays movement only (D53). Seismic Ring is its first user. |
| 7. Look and wording of skill UI | **Partly answered:** plain functional layout with existing components. The final look stays with the owner. |

### V101-D68 A manual press goes before an automatic request
- **Rule:** a valid manual weapon-active press replaces an unstarted request that the auto-caster queued (`CLASS_ACTIVE` or `WEAPON_ACTIVE`). It never replaces a manual or controller request.
- **Atomic:** a refused press (stunned, cooldown, no target, cancel denied) leaves the automatic request queued.
- **Oracles:** the press returns `&""`, a second press returns `action_queue_full`, and the weapon active starts next. The class slot loses no Rage or cooldown and casts later. Without a press every trace is identical.
- **Files:** `action_scheduler.gd` (`submit_over_auto`), `simulation_host.gd`. **Reversible:** yes.
- **Recorded, not changed:**
  - A held weapon active that a class slot replaces starts its hold again from zero. Only Slingshot and Wand hold; settle it before the Archer or Wizard slice.
  - A ring with an inner radius must be caster-centred to auto-cast, because its own target is always inside the hole. Settle it when content needs one.
  - An accepted press is still dropped, unpaid, when its target dies before the start. The HUD has already said "Skill queued". This is older than wave 3.

### V101-D69 One press, one rank
- **Rule:** after an accepted Learn or Rank up, the skill screen ignores further upgrade presses for 400 ms of real time, whatever the input and also after a change of selection. A refused command starts no wait. Slot and Clear are not affected.
- **Why:** Learn turns into Rank up in place, and points cannot be refunded yet, so a double click bought two ranks.
- **Oracles:** a double press buys one rank; a press after 400 ms buys the next; a retry after a failed save works at once.
- **Files:** `skill_build_screen.gd` (`UPGRADE_WAIT_MSEC`). It relies on the owner answering inside the press; an asynchronous owner needs an in-flight flag. **Reversible:** yes.

## 2. Wave 3 plan

**Goal:** a promoted Warrior reaches Lv.31, learns a skill, slots it, starts a run and sees it cast, with Rage and two skill tiles on the HUD.

**Rules:** as in section 3 of W3_PLAN. At most 3 developers, 2 with heavy Godot work. Developers do not edit `tools/bootstrap/suites.json`; the Integrator registers `V101_LOOP_WARRIOR`.

### What is needed and what waits

| Item | Wave 3 | Reason |
|---|---|---|
| Self-cast (D62) | **Needed** | War Cry opens Vanguard. Iron Skin and Whirl cannot be reached without it. |
| Class auto-cast (D63) | **Needed** | The game is idle; a slotted skill must fire by itself. |
| Rebind and mastery fix (D64) | **Needed** | Binding a third action breaks both today. |
| N8 conditional modifier | Waits | Only Bloodlust needs it. |
| N9 action counter | Waits | Only Tremor needs it. |
| Rampage | Waits | Its Rage bonus on normals needs a new rule. |
| Saber, Hammer | Wait | All three branches are castable with a Sword; only the synergy is lost. |
| Capstones, respec, Tactics | Wait | Need save v5 or the rules engine. |

The two waiting passives do not block their branches in wave 3. Earthsplitter at rank 4 spends 1+1+2+2 = 6 SP, which opens Seismic Ring at Lv.50.

### Contradictions resolved

| Document says | Code or fact | Resolution |
|---|---|---|
| EXECUTION P2-WP04 puts Warrior content in `game/content/definitions/` | The skill catalog is in `game/content/skills/` | Use `game/content/skills/`. |
| P2-WP04 includes Saber and Hammer, and needs N8 | Neither is needed for the first visible result | Deferred to a later slice. |
| LOOP_SYSTEMS puts auto-skill under `controllers/idle/` | It is `game/application/simulation/auto_skill_policy.gd` | The new policy goes beside it. |
| Handoff: Burn and enemy Haste must be bound before content uses a status | Wave 3 uses only Haste on self, Armor Break, Stun and Slow | D66: fixed rule, no work now. |
| Only the Burn risk is recorded for drawing area skills | `telegraph_layer.gd` already skips the player's actor id | No fix needed; add a regression test. |
| `v101_rank_profession_confirmation.gd` says "Class skills are not available yet" | Becomes false for Warrior | W3-14 changes the text per profession. |

### Batch 1 (parallel)

**W3-08 Host rules for class actives** (heavy)
- **Goal:** the simulation can run, auto-cast and account for class actives, proven with test actions only.
- **Owns:**
  - `game/domain/combat/actions/action_def.gd`, `action_scheduler.gd`, `action_delivery.gd`
  - `game/application/simulation/simulation_host.gd`, `class_auto_cast_policy.gd` (new)
  - new test files in `tests/unit/` and `tests/integration/` under `V101_LOOP_PRIMITIVES`, `V101_LOOP_AUTOSKILL` and `V101_LOOP_STATUS`
- **Decisions:** D55, D62, D63, D64 (host part).
- **Also:**
  - A read accessor for each class action: id, cost, cooldown remaining and total, ready.
  - The three W3-04B test follow-ups: a queued request rejected by Stun, the weapon active's `ready` flag while stunned, and a real miss in `test_a_miss_applies_nothing`.
- **Tests:** `test_self_cast.gd`, `test_class_auto_cast_policy.gd`, `test_class_auto_cast_host.gd`, `test_class_active_rebind.gd`, `test_class_active_mastery.gd`. Include identical traces at 1x to 4x.
- **Regression:** `V101_W1_ACTIONS`, `V101_LOOP_PRIMITIVES`, `V101_LOOP_STATUS`, `V101_LOOP_RESOURCE`, `V101_LOOP_AUTOSKILL`, `V101_W2_ACTIVE_AUTOCAST`, `V101_W2_CADENCE_MATRIX`, `V101_W2_MASTERY`, `V101_W2_MASTERY_EARNED_RUNTIME`, `V101_LOOP_BOSSES`.
- **Non-goals:** skill content, UI, N8, N9, enemy Haste.

**W3-09 Warrior combat data and compiler**
- **Goal:** turn `{skill id, rank, equipped family}` into an `ActionDef` or into stat rows, from data.
- **Owns:** `game/content/skills/v101_skill_combat_catalog.gd` (new), `game/application/skills/class_skill_compiler.gd` (new), `tests/unit/V101_LOOP_WARRIOR/` (new).
- **Values:** SKILLS_AND_WEAPONS 5.2 and D65. Cost and cooldown come from `V101SkillCatalog`; do not copy them.

| Skill | Shape | Impact / end | Target cap | Status |
|---|---|---|---|---|
| Whirl | circle 90 on caster | 10, 20, 30 / 42 | 8 | none |
| Rending Slash | cone 90 degrees, 70 | 14 / 34 | 6 | Armor Break 1500 bps, 300 ticks |
| Earthsplitter | line 160 x 30 | 18 / 40 | 6 | Stun 30 |
| Seismic Ring | ring 40 to 110 on caster | 24 / 48 | 10 | Slow 3000 bps, 120 ticks |
| Iron Skin | passive | none | none | +400/500/600/700/800 bps PDEF and MDEF |

- War Cry is stored here as data (Haste, 480 ticks, 4 / 16). Its compile step moves to W3-11, because the `self` kind does not exist in this slice's base.
- **Oracles** (Warrior Lv.31, PATK 132, no gear; the test must first confirm 132):
  - Rending Slash R1 against PDEF 2: 211 - 2 = 209.
  - Whirl R1 with a Sword: 106 per hit before defense.
  - Armor Break 1500 bps on PDEF 20 gives 17.
  - Iron Skin R5 at Lv.80, growth only: PDEF 52 to 56, MDEF 26 to 28.
- **Tests:** `test_warrior_skill_data.gd`, `test_class_skill_compiler.gd`, `test_skill_data_variant.gd` (a data-only variant needs no code). The compiler may not branch on a class or skill id.
- **Regression:** `V101_LOOP_SKILLS`, `V101_LOOP_CLASSES`.
- **Non-goals:** Bloodlust, Tremor, Rampage, capstones, live wiring.

**W3-10 Rank I labels and bounties** (light)
- **Goal:** D57, D58, D59.
- **Owns:** `bounty_catalog.gd`, `bounty_service.gd`, `menu_screen.gd`, `class_picker.gd`, `tests/unit/V101_LOOP_BOUNTY/`, `tests/integration/V101_LOOP_BOUNTY/`, one new label test in `tests/integration/V101_LOOP_RANK1/`.
- **Also:** remove the "VIEW ONLY" Rank I layout in `menu_screen.gd` only if a search proves it unreachable.
- **Regression:** `V101_LOOP_BOUNTY`, `V101_LOOP_RANK1`, `V101_W2_MENU_POLISH`, `V101_W2_RANK1_ACCEPTANCE`, `V101_W1_ACTIONS`.
- **Non-goals:** reward changes, skill UI, player names.

### Batch 2 (parallel, after batch 1 is integrated)

**W3-11 Live binding and skill command** (heavy)
- **Goal:** learned skills work in a real run.
- **Depends on:** W3-08, W3-09.
- **Owns:** `v101_profile_runtime.gd`, `v101_loadout_context.gd`, `v101_loadout_transaction.gd`, `v101_w2_playtest_policy.gd`, `mvp_game.gd`, `skill_loadout_transaction.gd`, `class_skill_compiler.gd` (War Cry only), `tests/integration/V101_LOOP_WARRIOR/` (new).
- **Work:**
  - Add learned passives in both `resolve` and `resolve_playtest_binding`. The live run compares `final_stats()` with the recomputed pair, so a passive in only one of them is rejected.
  - Register the Rage pool and the slotted actives in `_start_attempt`, after `session.register_player` and before the first tick. A Rank I Warrior with no slotted skill still gets the pool.
  - Recompile class actives on an in-run weapon swap (D64).
  - Apply D61. Build the class tree once in `_sync_skill_points`.
  - Add `MvpGame.skill_command(operation, skill_id, slot, scope)`, modelled on `bounty_command` and `_allocate_base_attribute`. MENU only, with the real safe boundary and expected revision.
- **Read model, frozen before batch 2 starts:**
  - `class_resource`: `{id, amount_x100, capacity_x100}`
  - `class_slots`: list of `{skill_id, cost_x100, cooldown_remaining, cooldown_total, ready}`
  - `skill_build`: `{profession, level, points, learned, loadout, available, revision}`
- **Oracles:**
  - War Cry R1 with a Sword at neutral speed: 11380 bps, so Sword 12/30 becomes 11/27. R5: 12300 bps, 10/25.
  - Rage starts at 0. One Sword hit per 30 ticks gives 700 (600 for the hit, 100 regen), so 3000 needs about 5 hits.
  - Learn, save and reopen keeps rank, slot and points.
- **Tests:** `test_skill_live_binding.gd`, `test_skill_command.gd`, `test_iron_skin_binding.gd`, `test_skill_weapon_swap.gd`, `test_skill_availability.gd`.
- **Regression:** `V101_LOOP_RANK1`, `V101_LOOP_SKILLS_TX`, `V101_LOOP_SAVE`, `V101_W2_OWNER_PLAYTEST`, `V101_W1_LIVE_WEAPON`, `V101_LOOP_AREA_LIVE`, `V101_LOOP_PERF`, `V101_W2_MASTERY_EARNED_RUNTIME`.
- **Non-goals:** save v5, other professions, UI.

**W3-12 Presentation of class actives** (light)
- **Goal:** a class cast is readable, using existing art and motion only.
- **Depends on:** W3-08.
- **Owns:** `fx_layer.gd`, `active_skill_art.gd`, `arena_view.gd`, `live_player_rig.gd`, `tests/scenarios/V101_LOOP_WARRIOR_VIEW/` (new).
- **Known gap:** `ActiveSkillArt.is_active_start` accepts only the weapon active's own id, so a class cast shows no cast cue today. Accept `CLASS_ACTIVE` starts by category. If the event row has no category, ask the Integrator for that one field instead of listing skill ids.
- **Check:** the sword rig already plays any start with a matching `origin_family_id`. A self-cast must not flip its facing, because the target is the hero.
- **Oracles:** one cast cue per accepted start; no telegraph slot for a player area; an 8-target Whirl impact stays inside the effect pool; War Cry shows a cue but no slash or damage number.
- **Regression:** `V101_W2_TIER_ART`, `V101_LOOP_AREA_VIEW`, `V101_LOOP_PRESENT_PERF`, `V101_W2_SKILL_PANEL`.
- **Non-goals:** new or promoted art, Burn, sound.

**W3-13 Skill build screen and HUD parts** (light)
- **Goal:** self-contained UI, driven by fixture dictionaries in the frozen shapes.
- **Depends on:** the frozen keys only.
- **Owns:** `game/presentation/screens/skill_build/` (new: model and screen), `game/presentation/hud/class_skill_strip.gd` (new: resource bar and two tiles), `tests/unit/V101_LOOP_SKILL_UI/` (new).
- **Screen:** three branches, points left, rank and cost, one text reason for each locked skill, Learn / Rank up / Slot 1 / Slot 2 / Clear, and "Points cannot be refunded yet".
- **HUD:** amount as `floor(x100 / 100)`; tiles show cooldown, "not enough Rage" and an empty state.
- **Oracles:** 3050 shows 30. A 3000 cost is ready at 3000 and not at 2999. A non-Warrior sees banked points and no active Learn button. Keyboard focus reaches every action.
- **Regression:** `V101_W2_SKILLTREE` unchanged; the old preview stays for Base.
- **Non-goals:** wiring, tactics, respec, final look.

### Batch 3 (alone)

**W3-14 Wire it together** (heavy)
- **Goal:** the player-visible result.
- **Depends on:** W3-10 to W3-13.
- **Owns:** `mvp_main.gd`, `menu_screen.gd`, `v101_rank_profession_confirmation.gd`, `tests/scenarios/V101_LOOP_WARRIOR/` (new).
- **Work:** the menu button opens the new screen for Rank I and the old preview for Base; connect `skill_command`; mount the strip next to the skill cluster; correct the promotion text.
- **End-to-end test:** promote a Warrior, reach Lv.31 through normal rewards, learn Rending Slash, put it in slot 1, start a run, see one auto-cast that debits 3000 Rage and damages an enemy, save, reopen, and find rank, slot and points unchanged. Repeat the start for one non-Warrior with no class action.
- **Render check:** captures at 1280x720 and 1920x1080 under Xvfb with software rendering. `/usr/bin/Xvfb` exists in this container, but nobody has tried it with Godot here. Report it as "software-rendered Linux capture" only; it says nothing about Windows, a real GPU or frame rate.
- **Regression:** `V101_LOOP_HUD`, `V101_W2_MENU_POLISH`, `V101_W2_SKILL_PANEL`, `V101_W2_SKILLTREE`, `V101_LOOP_RANK1`, then the full gate.
- **Exit:** full gate PASS, review with no must-fix that includes R01-R08, then merge into `main`.

**After wave 3:** N8 with Bloodlust, N9 with Tremor, Rampage, Saber and Hammer. The other four professions start only after the R01-R08 review of this slice.

## 3. Risks

1. **`simulation_host.gd` is the bottleneck.** W3-08 carries most of the technical risk. If review finds it too large, split it into self-cast plus rebind and mastery first, then auto-cast.
2. **Read-model drift.** W3-11 and W3-13 run in parallel. Paste the three frozen keys into both assignments unchanged.
3. **No refund.** Points spent now stay spent until save v5. D61 limits the damage but does not remove it.
4. **Downgrade.** A save with learned skills is rejected and moved aside by an older build. Test with throwaway data and tell the owner before the wave 3 merge.
5. **Late skills are slow to reach.** Whirl and Seismic Ring need Lv.50, and I found no human pacing data for Lv.31 to Lv.50 in Areas 01-03. Lv.31 skills are the first visible result.
6. **Reward step time.** It is already over the 16.7 ms target at p99 (39-42 ms, headless). W3-11 must not make it worse.
