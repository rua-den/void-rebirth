# Orchestration handoff · W2 close and W3 start

Resume at the first section. Older sections are history.

## Paused at the usage limit (2027-01-01 21:57, resume after 00:00). Start here

**Owner instructions in force:** continue without asking; commit; verify, then merge into local `main`; never push; reply in Vietnamese. Do not run several heavy Godot jobs at once.

**Owner requests (2027-01-01 evening):** Rank II/III and the skills are not finished (there are no new skills); the design board is hard to read; item and weapon detail text is far too small (research how others show it); Main Character R01 is rejected (closed).

**Done and in `main`:**
- Board bug fixes, verified by Tester and Reviewer at `f031d38b`, merged as `1fd6f170` (V101-D121).
- R01 rejection recorded (`6c767956`).
- UI review and mockup: `docs/visual/reviews/ui-ux-2027-01-01-r2/` (`ceca3c47`).
- Skill design, 30 Rank II/III skills: `docs/v1.0.1/RANK_II_III_SKILLS.md`, V101-D123 to D133 (`897212be`). Design only.

**First job on resume (owner, 2027-01-01 22:00): review the Rank II/III plan and detail it, before any skill code.** Advisor checks `docs/v1.0.1/RANK_II_III_PLAN.md` together with `RANK_II_III_SKILLS.md` with actual calculations: XP and hours per level band, attribute points and skill points against the 144 SP tree, class slots and resource income against the ultimates and `auto_reserve`, damage of the 30 new skills against today's actives, enemy and gate numbers (Rank III floor 20, Gear Score G2/G3, Class Fragments), and gear supply for Tier IV/V. Each claim is marked computed, read from code, or not measured. Then write one detailed plan (verdict, changed numbers, waves, acceptance) and fix the design doc to match. Start S1 only when the verdict is OK.

**Not done (all agents stopped, no test process of ours left running):**

| Job | Worktree under `void-rebirth-wt/`, branch | State | Next step |
|---|---|---|---|
| Item/weapon detail cards, G1-G5 of the review, record as V101-D122 | `ui-item-detail`, `task/ui-item-detail` at `ceca3c47` | Nothing written | Give it to a Developer again, Slice tier |
| Board page, B1-B4 of the review | `ui-board-page`, `task/ui-board-page` at `995206a9` | **WIP, unverified, do not merge** | Check the rebuilt page in a headless browser (1920x1080, 1280x720), finish, review |
| Skills S1-S7 (waves in the design doc) | `rank23-skills`, `task/rank23-skills` at `897212be` | Not started | S1 to S4, then S5 and S6 after the item-card job is merged (shared `vietnamese.gd`); Full gate once before `main` |

**After those:** Rank II/III balance (Rift floors 15-18 for Warrior and Assassin against the floor 20 gate, fresh Lv.80 dying in 5-8 s, 19.5 h from 80 to 150, Area 08 chest and merchant giving Tier III), then the remaining UI items of V101-D120.

## Rank II/III goal complete in `main` (2027-01-01 09:50)

A new session starts from `docs/maintenance/ORCHESTRATION_HANDOFF_2027-01-01.md` (current state, owner rules, how to run).

All five waves of `docs/v1.0.1/RANK_II_III_PLAN.md` are merged, plus a polish pass: a warning for unspent points next to START and x1/x10/x50 point placement (V101-D104, D105).

| Check | SHA | Result |
|---|---|---|
| Full gate (140 suite runs, `V101_LOOP_DIRECTOR_LIVE` split per script), smoke, negative controls | `18473d90` | PASS |
| After the one review must-fix (shorter rank-up notice): `V101_RANK23_PLAY` 23/23, `V14` 57/57 | `1a092923` | PASS |

NOT_RUN: rendered gate (F00-AC04), owner playtest, iGPU, 1920x1080 for the polish screens.

**Known and left for the owner**

- With gear that only just meets G3, Warrior and Assassin die before Rift floor 20 (wave 5 results in the plan).
- The Area 08 first-clear chest and merchant still give Tier III at Rank II and III.
- Loot, XP and damage text overlap in busy combat.
- Each new character's starters and first-salvage milestone give 25 Gold and 5 Cogs without combat.
- Unpromoted work waiting for a decision: `task/r01-compact-preflight`, `task/vfx-t3-crossbow-review`.

**Not in this goal, still open on the roadmap:** idle M2.2, M3, M4; W18 qualification and the W24 performance measurement.


## Wave 4 merged: Tier IV and V gear (2027-01-01 08:20)

In `main`: Rank II earns and equips Tier IV, Rank III Tier V (V101-D100). Full gate at `ba6b1a02` (the merged tree): 140 suite runs, smoke and negative controls PASS; Reviewer at `f6b0c70f` no must-fix. NOT_RUN: rendered gate, rendered art check of Tier IV/V, owner playtest, iGPU.

Kept as the plan says, for the owner to change if wanted: the Area 08 first-clear chest and merchant stock still give Tier III at Rank II and III.

**Next step:** wave 5 (Rank III proof and pacing) on `task/rank23-wave5`.


## Waves 2 and 3 merged (2027-01-01 07:40)

In `main`: Rank II and III use 3 and 4 class slots, the next-goal chip names the rank-up (Rank I now gets the chip too), and every weapon active evolves at mastery 40 and 80 (V101-D99, D103: from the next spawn or family swap).

| Check | SHA | Result |
|---|---|---|
| Full gate, first 103 suites | `98455309` | PASS up to `V101_LOOP_WARRIOR`, one outdated oracle |
| Remaining suites, smoke, negative controls | `7f5e9afa` (one test line later) | PASS |
| Reviewer | `98455309` | No must-fix |

NOT_RUN: rendered gate (F00-AC04), owner playtest, iGPU.

**Next step:** wave 4 (Tier IV and V gear) is on `task/rank23-wave4`, reviewed, waiting for its full gate. Then wave 5 (Rank III proof and pacing).


## Rank II promotion is playable in `main` (2027-01-01 06:15)

Slice 1D is merged: a Lv.80 character sees each missing requirement, promotes to Rank II, gets attribute points refunded and levels past 80; Rank III uses the same path. The three M1 playtest defects are fixed. Owner direction and wave 1 details are in the next section.

| Check | SHA | Result |
|---|---|---|
| Full gate, first 103 suites (`V101_LOOP_DIRECTOR_LIVE` run per script) | `b79d7c26` | PASS up to `V101_LOOP_WARRIOR`, which had one outdated oracle |
| Remaining suites, smoke, negative controls | `d261878d` (one test line later) | PASS |
| Reviewer | `d261878d` | No must-fix |

NOT_RUN: rendered gate (F00-AC04), 1920x1080 captures, owner playtest, iGPU.

**Owner playtest:** `godot --headless --path . -s tests/support/make_rank_fixture.gd -- lv80_ready` (also `lv79`, `lv149`, `lv150_ready`; it refuses to overwrite a save). After promotion the attribute points are unspent; a level-80 character with none placed may die early in Area 08 (developer's unconfirmed reading of one test failure).

**Next step:** wave 2 (class slots 3 and 4, next-goal entry for Rank II/III) and wave 3 (weapon active evolution), then waves 4 and 5.

**Open nits from 1D review:** no test confirms the same promotion twice or earns XP with more than five levels banked; every promotion refusal shows the "Could not save" message (`mvp_main.gd:2524`).


## Rank II/III goal, wave 1A to 1C and M2.1 merged (2027-01-01)

**Owner direction (2027-01-01):** make the game playable through Rank II and Rank III, with skills for every weapon; the Orchestrator and Advisor decide open details. Merge verified work into local `main` and commit; never push (the owner pushes `main` only). Pause at 98% of the 5-hour limit and resume after the reset; stop for good at 80% of the 7-day limit.

Plan and decisions V101-D88 to D102: `docs/v1.0.1/RANK_II_III_PLAN.md`. All 15 weapon families already have a normal attack, active, passive and class branch; the missing work is Rank II/III.

**Merged:** IDLE-M2.1 (five roster slots) and RANK23-1A to 1C (rank table, gates, Gear Score, save version 9, rank-aware services). Players cannot promote to Rank II yet: that is slice 1D.

**Evidence**

| Check | SHA | Result |
|---|---|---|
| Full gate (`V101_LOOP_DIRECTOR_LIVE` run per script) | `f51441d3` | 135 suites, 3,012 tests pass; FAIL at the launch smoke only (`check.py` expected save version 8) |
| `check.py` with W1 entry and save suites, smoke, negative controls | `d918a83b` | PASS. The other suites were not rerun after the small fix |
| Reviewer: M2.1 `191feff3`, rank wave `a017c3b6`, fix `d918a83b` | | No must-fix |

NOT_RUN: rendered gate (F00-AC04), owner F5 playtest, iGPU.

**Next step:** slice 1D (promote and play), then waves 2 to 5 of the plan.

**Carry into later slices**

- 1D: `v101_profile_runtime.gd` Rank I assumptions (skill point sync, `_is_rank1` roster filter, level tables), `v101_w2_playtest_policy.gd:91` and `:301`, `skill_build_model.gd` (`_ledger`), require the current revision in `stage_rank_up`.
- Wave 4: `v101_item_instance.gd` `price()` returns zero for Tier 4 and 5; check `G3 = 275` against compiled Tier IV.
- Economy, unchanged and for the owner: each new character's starters and first-salvage milestone give 25 Gold and 5 Cogs without combat (at most 100 and 20 across four slots). Matters before M2.2 shares currency.
- M1 playtest defects still open: VI dashboard button caption, `char_1` shown as character name, kill streak hidden behind the Auto farm panel.
- A first version 9 write keeps the version 8 save as `profile.v8.json`.


## Idle M2.1 session paused on a usage limit (2027-01-01 01:10)

Run `git ls-remote` first: a later commit on a branch wins over this table. These branches were **not pushed** by this session (the owner's latest written instruction is commit only). A cloud session can continue only after the owner pushes them.

| Branch | Head | State |
|---|---|---|
| `task/idle-m21-roster` | `bddd31330cfb8d80ce353d8c2a072f2ed9071916` | WIP commit of M2.1. Not reviewed, no Tester, no full gate on this tree |
| `task/r01-compact-preflight` | `b1db1cf4` | Owner decision open (compact armor) |
| `task/vfx-t3-crossbow-review` | `ab3c1513` | Owner decision open (Bolt Burst r01 vs r02). Sits on `art/tier3-skill-reserve-2026-12-31` (`99b3e16b`) |
| `handoff/session-2027-01-01` | this commit | Handoff docs only. Details: `docs/maintenance/ORCHESTRATION_HANDOFF_2027-01-01.md` |
| `origin/main` | `ad9e1855` | Equals local `main`. Nothing from this session is integrated |

**Done since the dated handoff:** only the WIP commit above. No tests ran.

**Open findings**

- M2.1: `V101_IDLE_M21` passed 15/15. `V101_W2_ORDINARY_REWARD_PIPELINE` failed twice (Tab focus did not reach `StartRun` with the new slot buttons), then passed 11/11 on a later run. `V101_LOOP_DIRECTOR_LIVE` exceeds the 120 s suite timeout on the base too; split into five parts its 54 tests passed. About 40 of 132 suites never ran. M2.1 checkbox coverage is not confirmed against `docs/superpowers/plans/2026-12-30-idle-production-plan.md`. No native UI check.
- M1 playtest (scripted, injected input) on `ad9e1855`: VI dashboard button caption key mismatch (`simulation_dashboard.gd:127`, `vietnamese.gd:185`), dashboard "Character" shows `char_1` (`simulation_dashboard.gd:249`), kill streak label hidden behind the Auto farm panel.

**Next step**

1. Update `docs/REVIEW_HANDOFF.md` and `.claude/skills/{develop,verify}/SKILL.md` to the test tiers in section 2 of the dated handoff (owner direction: no full gate for small changes).
2. Finish M2.1 at those tiers: check plan coverage, run affected suites, Reviewer, one full `check.py` before integration.
3. Fix the three M1 defects, then M2.2, M3, M4.

**Cloud pickup:** start from `task/idle-m21-roster`, and read the handoff files from `handoff/session-2027-01-01`. Narrow runs use `addons/gut/gut_cmdln.gd` with the arguments in `tools/bootstrap/check.py` on an imported project. Full gate: `python3 tools/bootstrap/check.py --output <new-dir>`. Evidence from 2026-12-31 stayed on the owner's machine; the summary above is all a cloud session has.


## W3 wave 3 integrated (2026-12-24)

Run `git ls-remote` first: a later commit on a branch wins over this table.

**Result:** a promoted Warrior reaches Lv.31, learns a skill in SKILL TREE, slots it, starts a run and sees it cast, with Rage and two skill tiles on the HUD. Rank, slots and points survive a restart. Six of the twelve Warrior skills are live. The other four professions can play and bank points, but have no live skill.

**Owner rules in force (2026-12-24):** the Orchestrator and an Opus Advisor decide design questions themselves, push finished work as it lands, and may merge into `main`. No release, tag, art promotion, branch or worktree deletion. At most 3 Sonnet subagents, 2 with heavy Godot work, one full gate at a time. Answer the owner in Vietnamese; write repository docs in English.

| Branch | Head | State |
|---|---|---|
| `integration/w3-rank1` | this commit; code equals `213cd95d` | Waves 1, 2 and 3 (W3-04 to W3-16) |
| `handoff/main-local` | a merge of `integration/w3-rank1` | What `main` should become (V101-D60). The cloud image's `pre-push` hook blocks a direct push to `main`, so the owner fast-forwards `main` to it or merges a pull request. |
| `origin/main` | `359ed032` when this was written | Before W3 |

**Evidence (Linux, 4 cores; the raw files were in the cloud container and are gone)**

| Check | SHA | Result |
|---|---|---|
| Full gate | `213cd95d` | PASS, 100 suites, 299 scripts, 2,370 tests, clean tree, three parallel shards |
| Full gate, batch 2 | `cabc69b7` | PASS, 99 suites, 297 scripts, 2,348 tests |
| W3-11 review and Tester | `8fce09a3` | No must-fix. PASS |
| W3-12 review and Tester | `14bd76da` | No must-fix. PASS |
| W3-13 review and Tester | `6d7b2ee4` | No must-fix. PASS after two fixes (overflow at 1280x720, invalid rank) |
| W3-14 review, R01 to R08, and Tester | `213cd95d` | No must-fix. PASS on the real main scene after two fixes (V101-D69, stale tooltips). Some layout, long-run and save-downgrade checks ran at `aaf1a182`; the diff between the two does not touch that code. |

NOT_RUN: Windows, a real GPU, a gamepad, a human playthrough. Rendered checks used software rendering on Linux only.

**Save warning, tell the owner before `main` moves:** a build from before W3 (tested with `359ed032`) rejects a save with a learned skill. It renames `profile.json` to `profile.corrupt.json` and `profile.json.bak` to `profile.corrupt.1.json`, and locks the menu. The new build then stays locked too ("Archived v2 candidates require recovery"). The bytes are intact: renaming both files back restores the save. Back up the save folder and do not go back to an older build.

**Next, in order**

1. The owner moves `main` to `handoff/main-local`, then plays a Warrior on Windows.
2. Small cleanup slice:
   - `skill_tree_model.gd:95,98`: "Not every class skill works yet" suggests that every profession has some. Use the wording of the chip in `skill_tree_screen.gd:192`.
   - `test_skill_screen_wiring.gd`, the double-click test: drive `clock_msec` instead of the wall clock.
   - `menu_screen.gd`: the tooltip "Learn and slot class skills" also shows for professions that cannot learn yet.
   - Add a test for a skill command refused as busy.
   - `class_skill_strip.gd`: the bar is red for every resource.
   - Check whether the arena shifts on `FAILED` for Rank I, when the taller footer goes away (inferred in review, not observed).
3. Before the next profession, move the auto-cast phase out of `simulation_host.gd` (about 120 lines) beside `ClassAutoCastPolicy`.
4. Wave 4 is planned in `docs/v1.0.1/W3_WAVE4_PLAN.md` (V101-D70 to D79): a playable Brawler, Warrior's Rampage and a paid respec. Steps 2 and 3 are its slices W4-01 and W4-02; W4-03 to W4-09 follow in the order of its section 6: W4-03 and W4-05, W4-09, W4-06, W4-07, W4-08; W4-04 is independent. Do not move wave 4 on to `handoff/main-local` before W4-09 is in. Task branches are named `task/w4-NN-*`.
5. Before content uses a status: Burn must not draw a weapon hit, and a hasted enemy windup must keep the warning minimum (V101-D66).

**Open findings, none blocking**

- "Skill queued" stays on the HUD although the request is dropped, unpaid, when its target dies first. Older than wave 3.
- A fault between the backup rotation and the promotion of a save leaves `profile.json.bak` and `profile.json.tmp` while the notice says "Nothing changed". The next try in the same session repairs it. A restart in that state was not tried.
- One Tester run saw a click on the weapon active start no cast in its time window; the unchanged rerun passed. Cause not found.
- The reward step was about 1.3 ms slower at the median with a full build, within the noise between runs. It was already over the 16.7 ms target.
- War Cry plays the sword swing. Show it to the owner at the playtest.

**Checks:** `python tools/bootstrap/setup.py --engine` in every new worktree, then `python tools/bootstrap/check.py --output <dir outside the repo>`. If a suite hits the 120 s deadline on a loaded machine, re-run it alone; never raise the deadline. A `commit-msg` hook in the cloud image strips the Bifrost and session trailers; it was not bypassed.

## W3 wave 3, batch 1 integrated (2026-12-24, 02:00 UTC). History

Written by a cloud session while batch 2 is in progress. Run `git ls-remote` first: a later commit on a branch wins over this table.

**Start from `integration/w3-rank1`.** Waves 1 and 2 and batch 1 of wave 3 are integrated there. The plan and decisions V101-D55 to D68 are in `docs/v1.0.1/W3_WAVE3_PLAN.md`.

**Owner rules in force (2026-12-24):** the Orchestrator and an Opus Advisor decide design questions themselves, push finished work as it lands, and may merge into `main`. No release, tag, art promotion, branch or worktree deletion. At most 3 Sonnet subagents, 2 with heavy Godot work, one full gate at a time; Answer the owner in Vietnamese; write repository docs in English.

| Branch | Head | State |
|---|---|---|
| `main` | see `handoff/main-local` | V101-D60 merges waves 1 and 2. The cloud image's `pre-push` hook blocks a direct push to `main`, so the merge commit is on `handoff/main-local`; `origin/main` stays at `359ed032` until the owner fast-forwards it or merges a pull request. |
| `integration/w3-rank1` | this commit; code equals `7cd71b0f` | Waves 1 and 2, plus W3-07 to W3-10, W3-15 and W3-16. Full gate PASS at `7cd71b0f`. |
| `task/w3-11-live-binding` | not pushed yet | In progress: learned skills in a real run, `skill_command`. |
| `task/w3-12-class-cast-view` | `14bd76da` | Review PASS. Tester pending. |
| `task/w3-13-skill-screen` | `0adf30ea` | Review PASS (round 2). Tester pending. |
| `task/w3-04-area-actions` | `a6600fe0` | Merged. |
| `task/w3-05-rank1-play` | `e2b1f05a` | Merged. |
| `task/w3-04b-typed-status` | `0aaeec46` | Merged. |
| `task/w3-06-skill-transaction` | `e9ac1ee4` | Merged. |

**Evidence (headless Linux, 4 cores; the raw files were in the cloud container and are gone)**

| Check | SHA | Result |
|---|---|---|
| Full gate, wave 1 plus `main` | `7b3ce8b5` | PASS, 93 suites, 271 scripts, 2,140 tests |
| Full gate, W3-04A and W3-05 merged | `556638dc` | PASS, 94 suites, 273 scripts, 2,165 tests |
| Full gate, W3-04B and W3-06 merged | `0f393cd4` | PASS, 96 suites, 277 scripts, 2,206 tests |
| Full gate, wave 3 batch 1 | `455e1bcd` | PASS, 97 suites, 288 scripts, 2,280 tests |
| Full gate, plus W3-16 (run by its Tester) | `7cd71b0f` | PASS, 97 suites, 288 scripts, 2,287 tests |
| W3-07 to W3-10, W3-15, W3-16 | their merged heads | Review without must-fix and Tester PASS for each |
| W3-05 Tester | `e2b1f05a` | PASS on 8 criteria, 94 suites, 2,148 tests, own probes to Lv.80 for all five careers |
| W3-04B review and Tester | `0aaeec46` | No must-fix. PASS on 11 criteria, 95 suites, 2,196 tests; no-status traces equal the base on five scenarios |
| W3-06 review and Tester | `e9ac1ee4` | No must-fix. PASS, 95 suites, 2,175 tests; 20 Rank I saves written by the base code load unchanged |

- Every full gate ran as three parallel `check.py --suites <subset>` shards that together cover the whole manifest. All seven controls passed in every shard, the trees were clean and the deadlines were the defaults.
- W3-06 reward step, Rank I Lv.80, headless: median 10.0-11.3 ms and p99 40-41 ms at the base; median 11.0-12.1 ms and p99 39-42 ms at the head. Validation adds 0.1 to 0.2 ms. The step is still over the 16.7 ms target, as before.
- NOT_RUN: rendered checks, Windows, physical iGPU, human playthrough.

**What wave 2 added**

- Player area actions (D52), and a playable Rank I in Areas 01-03 (D54).
- Typed status: Slow, Burn, Stun, Armor Break, Haste (D53), in `game/domain/combat/status/`. An action authors them in `ActionDef.statuses` or `area_zone_statuses`. No live content uses them yet.
- `V101ProfileRuntime.menu_skill`: learn, rank up, set and clear a slot. It has no UI caller yet. The save codec now checks learned skills, slots and skill points, which closes W3-05 R2.

**What batch 1 of wave 3 added**

- The host can bind up to two class actives, auto-cast them before the weapon active, keep them through a weapon swap and credit mastery (D55, D62 to D64). A manual press goes first (D68). No live character uses this until W3-11.
- Combat data and compiler for six Warrior skills (D61, D65).
- Rank I names in the menu, reachable XP bounties, and a free redraw of cards a Rank I character cannot finish (D57 to D59).

**Decision made in this run (orchestrator, reversible):** Stun also drops the impacts that a multi-impact action still owes. Released flights, zones and landed hits stay. Written into D53.

**Next, in order**

1. Finish batch 2 of `W3_WAVE3_PLAN.md`. W3-12 and W3-13 have a review PASS and need a Tester PASS at the heads in the table. W3-11 is being built.
2. Merge the three into `integration/w3-rank1`, register the suites `V101_LOOP_WARRIOR_VIEW` and `V101_LOOP_SKILL_UI` and the new `V101_LOOP_WARRIOR` scripts, and run the full gate.
3. W3-14 wires everything together. Hand it these points:
   - Never open or rebuild the Pack while the skill screen is up: both pull focus back, which could loop forever.
   - On a refusal call `show_build` first, then `show_notice`.
   - `show_state` owns the visibility of the HUD strip; hide a parent node instead.
   - `closed` is emitted after the layer is gone; restore focus by the entry button's name.
4. Bind before content uses a status:
   - Burn: `enemy_layer.gd` and `fx_layer.gd` treat each pulse as a weapon hit (false slash, early windup release). Branch on `delivery_kind` `burn`.
   - Haste on an enemy: a hasted area windup can fall below the 30-tick warning (45 for bosses) and every cast is then rejected. Settle it first.

**Checks:** `python tools/bootstrap/setup.py --engine` in every new worktree (it needs its own `.tools` cache and `addons/gut`), then `python tools/bootstrap/check.py --output <dir outside the repo>`. `V101_LOOP_DIRECTOR_LIVE` and `V101_W1_ACTIONS` can hit the 120 s deadline on a loaded machine: re-run them alone, never raise the deadline. A `commit-msg` hook in the cloud image strips the Bifrost and session trailers; it was not bypassed.

**Open findings, none blocking**

- `menu_skill` trusts the caller's `safe_boundary`, like the other menu commands, so the UI must pass the real one. A tampered Base row with skill points still loads, as before.
- W3-04B: repeated Stun can exceed 30 ticks in total; a Burn whose floor is 0 still deals the minimum 1 damage; a stronger Haste without cast speed drops the cast bonus of a weaker one.
- `telegraph_layer.gd` drops an enemy warning after the first impact; fix before any enemy gets a multi-impact area. Offsets 1 tick apart collide under a speed bonus and the cast is rejected, so space Hundred/Thousand Fists for the 20000 bps cap.
- A failed save during the redraw on opening the bounty board shows no notice in the overlay; the next open retries.

**Open owner questions:** the questions of wave 2 are answered by D55 to D59. D67 lists what stays open: EXP reserve release amount, respec price, skill-book and later-area drop rates, the Slingshot Lv.60 signature, and the final look of the skill screen.

## Previous state: W2 closed, W3 wave 2 in progress (2026-12-24, 02:55)

Stopped at the owner's 98% limit on 7-day usage (resets 2026-12-25 00:00). No agent or test of this session is running. A cloud session continues from this file and needs nothing from the owner's Windows machine. Run `git ls-remote` first: a later commit on a branch wins over this table.

**Start from `integration/w3-rank1`.** It contains everything in local `main`.

**Owner request (2026-12-23, still in force):** finish W2, merge it into local `main` after a full gate PASS and a review with no must-fix (**done**), merge `main` into `integration/w3-rank1` (**done**), run its full gate, then do W3 wave 2 from `docs/v1.0.1/W3_PLAN.md` on the W3 branch. Do not merge W3 into `main`. No release, no branch or worktree deletion. At most 3 Sonnet subagents, 2 with heavy Godot work, one full gate at a time; an Opus Advisor for design decisions. Pushing related branches is authorized for a handoff only, never `main`. Answer the owner in Vietnamese; write repository docs in English.

| Branch | Head | State |
|---|---|---|
| `main` (local only) | `359ed032` | W2 closed. On the remote as `handoff/main-local`; `origin/main` is still `1cb06e37`. The owner decides about pushing `main`. |
| `integration/w2-close` | `359ed032` | Same commit as local `main`. |
| `task/w2-pacing` | `1dab31d9` | Merged. |
| `integration/w3-rank1` | this commit; code equals `6d78f839` | Wave 1 plus `main`. **Full gate NOT_RUN to the end**: it was stopped after about a minute for the usage limit, with no verdict. |
| `task/w3-04-area-actions` | `a6600fe0` | W3-04 part A (V101-D52). **Verified** at this SHA. Not integrated. Base `457fe845`. |
| `task/w3-05-rank1-play` | `e2b1f05a` | W3-05 (V101-D54). Review PASS with no must-fix at this SHA. **Independent Tester NOT_RUN.** Not integrated. Base `457fe845` merged with `5d6f17d9`. |

**Evidence (summarized; the raw files are on the owner's machine)**

- W2 full gate at `359ed032`: PASS, 90 suites, 259 scripts, 2,059 tests, all controls, clean tree, default deadlines, headless Windows, 541 s. Pacing review: one docs must-fix, closed at `1dab31d9`.
- Pacing at `44dae8ea` (bot, seed 11, simulated 1x time plus 20 s per menu visit): Level 30 at 135.7 slingshot, 136.8 wand, 147.2 sword, 147.6 gloves and 152.3 dagger minutes; target 130-160. Dagger died 3 times in Area 03 (0 at the old multipliers); sword and gloves died twice in Area 01. Table in WORLD_AND_LOOT 7.1. This is not a human-playthrough PASS of WP13 or D39.
- W3-04A: Tester PASS (17 new tests; 10 suites, 344 tests; own probes for a moving caster and for speed above 10000 bps); review with no must-fix.
- W3-05, developer runs only: at `e2b1f05a` 24 suites (704 tests) and the new script (8 tests) passed. A 55-suite run at `96314063` had 2 failures, fixed in `b3724963`; the suites outside those 24 were not re-run after the fix.
- NOT_RUN: rendered checks, including the fit of the three new Rank I texts; physical iGPU; human playthrough.

**Decisions made in this run (orchestrator, reversible)**

- Wave 2 code started on task branches before the W2 gate. V101-D45 is now met for W2.
- D52 is literal: `MAX_IMPACTS` 18 also covers contact and split plans, because Hundred/Thousand Fists are contact (12 and 18 impacts) and Flurry splits a total over 6 hits. Two old assertions moved to the new bound.
- W3-05 also owns `v101_conquest_rewards.gd`, `bounty_service.gd`, `loop_delivery.gd`, `bounty_catalog.gd`, and text in `v101_rank_profession_confirmation.gd` and `mvp_main.gd`. Rank I is not offered `armory_trial`; `splash_master` comes from the career family only; the next-goal chip stays Base only.

**Next, in order**

1. Full gate on `integration/w3-rank1`.
2. Independent Tester for W3-05 at `e2b1f05a`: promotion to Level 31, save and reopen for all careers; retry, farm, unlock, bounties; menu equals live stats (Warrior Lv.30 Max HP 474); tampered rows refused; Base unchanged.
3. Merge `task/w3-04-area-actions` and `task/w3-05-rank1-play` into `integration/w3-rank1`. Register `tests/integration/V101_LOOP_PRIMITIVES/test_player_area.gd` and `tests/integration/V101_LOOP_RANK1/test_rank1_play.gd` in `tools/bootstrap/suites.json`; the gate skips them silently until then. Full gate on the result.
4. W3-06 (skill learn and slots; W3_PLAN sections 3 and 7) and W3-04 part B (typed status, D53). Neither is started.

**Checks:** `python tools/bootstrap/setup.py --engine`, then `python tools/bootstrap/check.py --output <dir outside the repo>`. `V101_LOOP_DIRECTOR_LIVE` and `V101_W1_ACTIONS` can hit the 120 s deadline on a loaded machine: re-run them alone, never raise the deadline.

**Open findings, none blocking**

- W3-05 R1: an unfinished `armory_trial` card from Base survives promotion and a one-family Rank I character cannot complete it; only a paid reroll clears it. Suggested fix: redraw unreachable cards in `bounty_service.gd` `refill` for Rank I. Check `splash_master` too.
- W3-05 R2: a row with a wrong `skill_points` value is still accepted by the codec; W3-06 adds that check and its test.
- W3-04A: part B adds tests for a moving caster and for multi-impact areas above 10000 bps speed. Offsets 1 tick apart collide under a speed bonus and the cast is rejected, so space Hundred/Thousand Fists for the 20000 bps cap. `telegraph_layer.gd` drops an enemy warning after the first impact; fix before any enemy gets a multi-impact area.
- The "VIEW ONLY" Rank I layout in `menu_screen.gd` (about lines 452-461) looks unreachable now; remove it in a later slice.
- XP-counting bounties in Areas 02 and 03 now need about 1.5 to 1.7 times as many kills.

**New open owner questions:** should a Rank I menu card show the profession instead of "BASE"? Should XP bounty targets drop with the retune? Older questions are in the next section.

## W3 start session (2026-12-23, late evening)

Stopped on the owner's request. No agent of this session is still running. Everything is local; nothing was pushed.

**Owner request for this run:** check status and continue as orchestrator, Sonnet subagents write code, one Opus Advisor checks, start W3 from the existing planning documents if possible. This replaces the older "finish W2, then stop and ask before any W3 code".

**Branches**

| Branch | Head | Worktree under `D:/stu/repo/void-rebirth-wt/` | State |
|---|---|---|---|
| `main` | this handoff commit on top of `1cb06e37` | main checkout | W2 fixes below are **not** merged yet. Its full gate fails on one stale test name. |
| `integration/w2-close` | `5d6f17d9` | `integ-w2-close` | Floor loot UI plus the gate fix. No full gate on this exact SHA. |
| `task/w2-pacing` | `5d6f17d9` plus **uncommitted** changes | `dev-w2-pacing` | XP retune, stopped before it finished. |
| `integration/w3-rank1` | `457fe845` | `integ-w3` | W3 wave 1 integrated. No full gate on this exact SHA. |

**W2**

- `1cb06e37` on Windows: full gate FAIL only on `V101_W2_RANK1_ACCEPTANCE` `suite_missing_case` (the manifest kept the old Warden test name). Fixed in `5d6f17d9`; the suite passed in a later focused run on the pacing worktree.
- Static review of `b369cde7..1cb06e37` found that floor loot and in-run salvage had no player UI. Fixed in `a94b31b8`: independent review PASS; independent Tester PASS on the four behaviour criteria with real driving at 1280x720 and 1920x1080. That gate run failed on the stale name and two deadline timeouts that passed alone.
- Pacing at `1cb06e37` (bot, seed 11): Level 30 in 90 to 100 minutes, target 2 to 3 hours, no dead end. Evidence `D:/stu/void-rebirth-recovery/w3/w2-close/pacing.md`.
- Retune in progress: area XP multipliers `[10000, 18000, 30000]` to `[10000, 12000, 18000]` in `area_catalog.gd`, with 5 docs and 5 tests (11 files, uncommitted). Focused area, boss, elite, milestone and bounty suites passed on that tree. The sword seed 11 bot run was cut off at Level 28, 126.6 minutes (Area 03 boss clear at 75.7 minutes, Level 21, 2 deaths in Area 01). The other four families, a second seed and an independent review are NOT_RUN. Evidence `D:/stu/void-rebirth-recovery/w3/pacing-retune/`.

**W3**

- Plan, slice ownership and follow-ups: `docs/v1.0.1/W3_PLAN.md` on `integration/w3-rank1`; decisions V101-D45 to D54 in `DECISIONS.md` there (delegated, owner may correct).
- Wave 1 (W3-01 class resource, W3-02 class catalog and growth, W3-03 skill tree and point ledger): each slice has an exact-SHA Tester PASS and a review with no must-fix. Integrated candidate gate at `95f23b9b`: 93 suites, FAIL only on the stale name plus deadline timeouts that passed alone.
- Wave 2 (W3-04 player area actions and status, W3-05 Rank I playable in Areas 01-03, W3-06 skill learn and slot) is **not started**. D45: it waits for a W2 review with no must-fix and a full gate PASS. Read W3_PLAN sections 6 and 7 first: W3-05 must also own the skill-point wiring, core passives and the mastery level cap.

**Next, in order**

1. Finish the pacing retune in `dev-w2-pacing`: all five families (target 130 to 160 bot minutes to Level 30, report deaths per area), commit, independent review.
2. Merge it into `integration/w2-close`; full gate on that exact SHA.
3. Merge W2 into `main` (ask the owner unless already authorized), then `main` into `integration/w3-rank1` and run its full gate.
4. Start W3 wave 2.

**Working notes**

- At most 3 Sonnet subagents, at most 2 doing heavy Godot work, one full gate at a time: `python D:/stu/void-rebirth-recovery/tools/gate_sharded.py ROOT OUTPUT` (about 18 minutes).
- `V101_LOOP_DIRECTOR_LIVE`, `DIRECTOR_SOAK`, `F07_CANONICAL`, `DEMO1` and `V101_W1_ACTIONS` run close to the 120 s deadline on a loaded machine. Another project's Godot runs share this machine; do not stop them.
- Testers may only write under their worktree `artifacts/`, so their evidence is in `check-*/artifacts/`.
- During testing the Python install manager updated itself and installed 3.15.3 on the owner's machine; some gate lanes used it (the toolchain pins 3.12).
- The global `commit-msg` hook strips `Co-Authored-By` lines, so the required Bifrost trailer is missing from these commits. Not bypassed.
- `git fetch` and push over SSH fail (`Permission denied (publickey)`); HTTPS read works; `gh` is not installed.
- No branch or worktree was deleted.

**Open owner questions (none blocks the steps above)**

- Auto-advance clears floor loot seconds after a boss kill. Keep?
- One-click Bronze salvage now also applies in the menu. Keep?
- W3: EXP reserve release amount; Slingshot Lv.60 signature at 85% or 95%; may W3 reach `main` before Area 04 exists; respec price and skill-book drop rates; lower later-area drop rate (EXT-54); whether Slow also slows attacks; look of the skill tree, resource bar and tactics screen.

## Cloud pickup (2026-12-23, night). Start here

Everything is in `main`. No other branch is needed; the four branches below are merged. Commit after each step. Push as the owner authorized: `origin/main` after a gated merge (the local Windows session had no SSH access and could not push).

**What `main` holds**

The unfinished batch below was reviewed, completed and merged from `task/w2-finish` on 2026-12-23. Decisions: V101-D40 to D43 in [DECISIONS](../v1.0.1/DECISIONS.md).

| Part | State |
|---|---|
| Menu and HUD polish, elites, Bounty Board, milestones, first-clear item (`5652589c`) | **Verified** earlier. |
| VFX pass | Reviewed. The Volatile death no longer covers its warning circle, and reduced effects dim flashes and lights through `FxBurst.REDUCED_LIGHT`. Tier scaling is still open. |
| Far armor cuff draw order, `eae89307` | Reviewed, kept. Attack poses not checked in a render. |
| Reward decode speed-up, `e2d27f33` | Kept. 1,500 kills on 3 seeds give the same profile, items, events and RNG hash as `5652589c`. The p99 target is **not met** (table below). |
| Slingshot and bounty balance | Slingshot normal is 95%. Dagger is unchanged: it already clears Area 03 at level 25 in 3 of 3 seeds. |
| Next-goal HUD and toasts (P1-WP12) | Finished and registered in `V101_LOOP_HUD`. Not built: click-to-open on the chip, an "infinite" mark for a zero rate, a chip for Rank I (W3). |

Simulation CPU per 4x frame (4 ticks), Area 01 waves 27 to 30, level 5 Sword, full Pack, two headless Linux runs each, no rendering:

| | `5652589c` | `task/w2-finish` |
|---|---|---|
| p99 frame | 21.7 and 23.6 ms | 17.1 and 18.7 ms |
| Median kill step | 17.8 and 18.0 ms | 12.1 and 13.4 ms |

Full gate at `ca220e2c`: `check.py` exit 0, 89 suites, 2,023 tests, all seven controls PASS (headless Linux). Later commits up to the merge change documentation only. Independent static reviews of the HUD, balance and VFX changes have no open must-fix. NOT_RUN: Windows, physical iGPU, rendered frame time, organic playthrough.

**Remaining work, in order (plan approved by the owner: finish W2, then stop)**

1. EXT-05 (P1-WP06): Foundation Boss moves to Area 03. A save that already beat the Warden keeps its credit. Owner confirmed.
2. Floor loot and in-run salvage (decisions below).
3. P1-WP13: organic 1x run from Lv.1 to Lv.30, 2 to 3 hours, no dead end. Off target: change only area XP multipliers.
4. List old worktrees and branches; delete only after the owner approves (those worktrees are on the owner's Windows machine).

**Moved to W3 by the owner (2026-12-23)**

- Reward step: about 12 to 13 ms per kill step remains, with p99 near 48 ms. Target: p99 frame at most 16.7 ms at 4x in Area 01 wave 29.
- VFX by weapon tier: higher tiers hit harder and look better. Live drops are Tier 1 only, so prove Tier 2 and 3 with renders.

Open nits from the 2026-12-23 reviews: the enrage wave, player bolt and arcane rings are not dimmed in reduced effects; painter-side dimming has no test; opening the Pack restarts the front toast's 4 s hold; the toast trace is empty while a toast is held; the planned Lv.60 Slingshot signature (SKILLS_AND_WEAPONS 4) still says 85% per arrow, to be confirmed by the owner before it is built. Slingshot and Dagger are still weak in Area 03 at levels 20 and 22.

Then stop and plan W3 with the owner, asking about each part before any code.

**Owner decisions (2026-12-23)**

- Full Pack: the drop stays on the arena floor. At most 20 items lie there; the oldest goes first. The player clicks to pick up (with a pick-up-all button). Floor items last only for the run. This replaces the W2 rule that a full Pack loses the drop.
- Salvage (delete with the usual payout) works during a run too, not only in the menu. Bronze goes on one click; Silver and Gold ask for confirmation. This replaces the W2 lock "menu-only, with confirmation" (LOOP_SYSTEMS 9). Equipping stays locked in combat.
- Orchestrator reading, open to correction: floor items survive retry and Farm cycles in the same area and are cleared on return to menu, area change and quit.
- Area 01 is named Ashen Outskirts and the live game always uses reduced effects, unless the owner says otherwise.
- Release stays out of scope.

**Working rules the owner set**

- At most 3 Sonnet subagents. A slice needs an exact-SHA Tester PASS and a review with no open must-fix.
- While executing, decide and proceed. While planning, ask about the details that are the owner's to decide.
- Reply to the owner in Vietnamese; write repository docs in English.
- At about 98% of the weekly usage limit, commit a status update and stop.

**Running checks in the cloud**

- `python tools/bootstrap/setup.py --engine` installs the pinned Godot 4.8 (Linux is listed in `toolchain.json`), then `python tools/bootstrap/check.py --output <dir outside the repo>`.
- The sharded runner `gate_sharded.py`, the evidence folders (`D:/stu/void-rebirth-recovery/`), the VFX renders and the playtest driver stay on the owner's Windows machine.
- A headless Linux pass does not qualify Windows rendering or the iGPU.

**Follow-ups**

- A Rank I character has no Bounty Board entry, so unopened chests stay saved but unreachable (W3 planning).
- The chest roll ignores the area item boost of WORLD_AND_LOOT 3.2.
- `elite_hunter` is not added to the bounty catalog.
- No regression test for a Hasted Spitter or a Vampiric same-batch death.
- `HudStatusRow` has its own `NextGoalSlot` without the show-on-child behaviour of the menu slot.
- `test_present_scene_waves` fails its node count when run alone, also on the old base.
- The global `commit-msg` hook on the Windows machine strips `Co-Authored-By` lines.

## Previous state (2026-12-23, afternoon)

Local `main` contains Areas 02 and 03 live with both bosses, all art from `art/production-assets` (owner-approved), the Loop and HUD polish, and the Web and Android playtest presets. Nothing is pushed; the owner pushes. This section replaces the "Next" lists further down.

**Evidence for the merged head `34ef3602`** (external folder `D:/stu/void-rebirth-recovery/w2-wearable/`)

- Full gate at `e4ee0ca4`: 86 suites, 1,850 tests. Verdict FAIL because `V101_LOOP_DIRECTOR_SOAK` hit its deadline on a loaded machine; every other suite and all controls passed (`integ-full-a/`). That suite passed alone twice at `34ef3602` (88 s; 91 s on the old `fcc32761`), which differs from `e4ee0ca4` only in documentation. There is no single full PASS run on this head.
- Independent reviews: areas runtime, loop polish, Web and Android presets, and tier art PASS. The live area switch failed only on documentation about the Silver first-clear item, corrected in `34ef3602`.
- Rendered playtest by the orchestrator, not an independent tester (`play-34ef3602/`): older v4 saves, Area 02 from wave 1 through its boss into Area 03 and its boss, unlocks, first-clear currency, relaunch, and the 3 s retry countdown at 4x (3.07 s real). No script errors. NOT_RUN: Areas from a fresh level 1 character, Android export, a phone, physical iGPU.

**Stopped on the owner's request (token budget), 2026-12-23. Three lanes, base `e4ee0ca4`, none merged into `main`**

All three developers were stopped before their final report. Their last commits are unreviewed. Worktrees are under `D:/stu/repo/void-rebirth-wt/`.

| Branch and worktree | Head | State |
|---|---|---|
| `task/p1-hub-hud`, `dev-p1-hub-hud` | `d9fbdec9` | Menu and HUD polish. Full gate PASS on this head (86 suites, 1,873 tests, `p1/hub-hud/fix1-full/`). Re-review FAIL on one point, N1: the notice strip text is too dim (about 2.7:1) while the player stands behind it. Fix round 2 (N1, dead player rect, slot visibility) is **uncommitted** in the worktree: 4 files, about 134 added lines, not verified. |
| `task/p1-wp08`, `dev-p1-wp08` | `cdad159a` | Elites. Static review PASS at `2a8c536f`. Later commits, unreviewed: `657ce616` nits and tests, `bb03ebe1` Vampiric and Volatile, `cdad159a` moves the eligible archetype list into content data. The full gate at `bb03ebe1` was FAIL on `V101_LOOP_ARCHETYPES` (`test_shared_code_has_no_archetype_branch`); `cdad159a` appears to answer it, but no finished gate on that head is recorded. |
| `task/p1-wp09-10`, `dev-p1-wp09-10` | `76a792e0` | Bounties, milestones, chests. Review FAIL at `6190f9e2`: double activation of CLAIM spends 25 gold on REROLL. Later commits, unreviewed: `71fcc1b6` review fixes, `76a792e0` Silver first-clear item. Focused runs PASS on a dirty tree (28 tests in `run17-silververify`, 6 in `run16-live`); an earlier run failed in `test_live_area_rules.gd`. No full gate. |

Evidence for the lanes: `D:/stu/void-rebirth-recovery/w2-wearable/p1/{hub-hud,wp08,wp09-10}/`.

**Next, in order**

1. HUD: finish and verify the uncommitted round 2, commit, full gate, re-review.
2. Elites and bounties: full gate on each clean head, then independent review of the new commits (lifesteal and death impact; claim double activation; Silver item exactly once).
3. Integrate all three on a branch from `main`. `menu_screen.gd` and `mvp_main.gd` are changed by both the HUD and the bounty lanes: pass `BountiesSlot` to `BountyScreen.add_entry`.
4. Register `V101_LOOP_ELITES` (unit and integration), `V101_LOOP_MILESTONES` and `V101_LOOP_BOUNTY` (unit and integration), plus any suite added later, in `tools/bootstrap/suites.json`.
5. Full gate, then a rendered playtest with the driver in `play-34ef3602/drivers/`, then merge into `main`.
6. WP12 (next-goal HUD, including toasts for milestones and claims) and WP13 (organic Start to Lv.30 run). WP06 stays skipped until EXT-05 is confirmed.

Working rules: run suites with `D:/stu/void-rebirth-recovery/tools/gate_sharded.py` and read `summary.json`. Every direct Godot launch needs a throwaway APPDATA and LOCALAPPDATA.

**Owner decisions**

- Slingshot never clears Area 03 (0 of 9 runs); Dagger needs about level 25.
- Bounty targets of 50 XP and 30 gold are trivial from Area 02 on.
- Area 01 is now named Ashen Outskirts.
- Opening Rank I (W3), which would make Tier 2 and 3 gear usable.
- The live game always uses reduced effects, for Full HD performance.

## Wearable slice and P1 continuation (2026-12-22)

Work is on the local branch `integration/void-w2-wearable-drops-dec22` (worktree `D:/stu/repo/void-rebirth-wt/integ-wearable`). It is not pushed and `main` is unchanged. Owner rules for this run: at most 3 Sonnet subagents, independent review and test before integration, no push, and continue to the next phase without asking. A local hook pauses work at 97% of the 5-hour usage limit. A one-time resume is scheduled for 2026-12-23 01:42.

| Slice | Head | State |
|---|---|---|
| Wearable drops, equip, persistence | `3651999572af182bb742bd8320e7d9f91b34ac8e` | Merged. Independent static review found no domain logic defect. Its two must-fix items (suite registration, armor glove icon) are resolved in the integration. |
| Wearable art, Pack cue, toast | `36bef9b62b33b26e1ec4b6d4e5e1b88a94add988` | Merged. The first review failed on the missing upgrade cue. The orchestrator read the fix diff; no separate Reviewer re-reviewed this head. |
| P1-WP04 Spitter and Shieldbearer | `26572b2f2f6de420f38b4648b83d7a900e3dd9b5` | Merged. Independent static re-review has no open must-fix. Not used by the live route yet. |
| P1-WP11 save schema v4 | `e62a2de3aca05f3588e003c90f95712e074bfbe2` on `task/p1-wp11` | Merged. Fix round 1 answers the first review (FAIL at `026abafe`): `check.py` first-boot version, one-time `profile.v2.json` copy, milestones listed as claimed without reward, end-to-end v2 journey test. Developer runs: 41 suites, 820 tests PASS at this head; the five `V101_LOOP_SAVE` scripts passed 25/25 before the commit. The independent static re-review passed with no open must-fix. The suite is registered as `V101_LOOP_SAVE`. Do not run older builds on a user folder that holds a v4 save: they move it aside. |
| Menu polish | `9e7d470f972b311d1e65c77ef89a5a07db9f3624` | Merged after the orchestrator read the diff and renders. Developer regression 869 tests PASS; no separate Reviewer or Tester. |
| Playtest fixes D1, D2, O1, O2 and Pack open time | `6cb7bbaac629d608363545fca4ce617c589b12a3` | Merged after the orchestrator read the diff and one render; no separate Reviewer or Tester. The full gate passed on the resulting head. |

**Tests.** The sharded runner is `D:/stu/void-rebirth-recovery/tools/gate_sharded.py ROOT OUTPUT`. The trial merge `5e6cd176` passed the full gate (68 suites, 1,614 tests, all controls). At `86f1540096a0e316be3364b0519b9d6a15706ddc` the full gate was FAIL because `test_v101_base_entry.gd` hit its 120-second deadline after its 54 tests had passed; the save-isolation smoke failed as a consequence. The rerun of that script alone passed 54/54 at the normal deadline. This is not a full gate PASS for that head. At `33c35e2d` (with WP04) the full gate was FAIL again: F07_CANONICAL, `test_v101_base_entry.gd` and the MVP launch smoke hit deadlines, with no failed test case in the XML. Other Godot work was running. Rerun the final head when no lane of this run is testing. **Full gate PASS at `0328c99eb75fc8809b9c73e2ef8285ff4b97d63d`** (wearables, WP04, menu polish and save v4): 71 suites, 1,682 tests, all controls, normal deadlines, `w2-wearable/integ-0328c99e/summary.json`. Look for later results under `D:/stu/void-rebirth-recovery/w2-wearable/integ-<short-sha>/summary.json`. The independent rendered playtest of `86f15400` is in `w2-wearable/play-86f15400/`: real drops, equip, stats, combat lock, unequip and reload passed for all seven slots, and the owner's saves were unchanged. Its verdict is FAIL for two compare-view defects (D1 arrow over affix text, D2 sword glyph for an empty armor slot).

**Full gate PASS at `2770513af1ee21b8e61c2b34ebf587fe32e40728`**, which adds the Pack fixes: 71 suites, 1,688 tests, all controls, normal deadlines, `w2-wearable/integ-2770513a/summary.json`. The rendered playtest predates the menu, Pack and save v4 changes and must be repeated on this head with a throwaway profile, including an upgrade from a v2 save.

**Status 2026-12-23, merged into local `main` on the owner's request (not pushed)**

Merged and fully gated code: `fcc32761`. Full gate PASS at normal deadlines: 77 suites, 214 scripts, 1,755 tests, all controls (evidence `w2-wearable/integ-fcc32761-full2/`). An earlier full run timed out only in `V101_LOOP_DIRECTOR_SOAK` while a rendered playtest shared the machine; alone it takes 43 s. Independent review PASS. Rendered retest PASS (`w2-wearable/play-fcc32761/`), no script errors.

Merged since `b360a894`:

- UI round 3 (`c46a5b14`): item names, Pack arrow keys, plain rejection texts, item card, hidden debug labels (`-- --debug-hud` shows them). Read by the orchestrator only.
- P1-WP07b Loop Director (`25db1ba8`, independent review PASS): automatic retry, farm fallback, advance banner, settings.
- Loop persistence and polish (`9aa19ca7`, review: no product must-fix): an untouched v2 save is not rewritten on quit, clearer defeat and area-cleared screens, W1 entry suite split into three scripts with all 54 cases.
- `babe975d`: the gate requires all three W1 entry parts; plain text for a refused area. Read by the orchestrator only.
- `fcc32761`: truthful defeat lines, clear ON and OFF in the AUTO RUN settings, one full-Pack announcement with a count, guards on the three tests that deleted real saves.

Finished lanes, not merged:

- `task/p1-areas` `6dbed6b1`: Areas 02 and 03 runtime with both bosses, live catalog, area ids on the conquest facade. Developer tests PASS (50 suites, 1,079 tests, plus 36 new). **Not reviewed.** Merges into `b707d097` without conflicts.
- `task/p1-area-view` `03ef0204`: enemy, boss, telegraph and area visuals. Independent review PASS. It contains `746fd2a1` of the areas lane, so merge it only after that lane passes review.

**Next, in order**

1. Small display leftovers: an old "Found" card can flash for about 0.2 s after the full-Pack card (`toast_chips.gd` `_card`); with a save notice on screen the first lost item is counted but not named; "Wallet max" stays hidden on a full Pack.
2. Independent review of `b360a894..6dbed6b1`; fix; merge it, then the area visuals. Register `V101_LOOP_AREA_RUNTIME`, `V101_LOOP_BOSSES` and `V101_LOOP_AREA_VIEW`.
3. Composition switch in `mvp_game.gd`: `AreaCatalog.live()`, `WorldSelectionService.state_from_block`, `run_content`, `launch` and `record`, and the area's leveling table for rewards. Show only populated areas in the menu.
4. `v101_profile_runtime`, one publish per clear: `next_wave`, `cleared`, a counted `boss_clears` (the present code caps it), and `area_unlocks`. Known hazard: a cleared Area 02 wave writes progress without the unlock, which validation rejects, so the checkpoint would fail. First-clear currency can be granted exactly once from `boss_clears`. The guaranteed Silver item has no place to wait when the Pack is full; that needs a new save field.
5. Boss names from `AreaCatalog.boss_display_name` in the HUD; bright wall strips at the left and right edge of the Bone Quarry arena; a stricter zone eviction test.
6. Full gate, then a rendered playtest of Areas 02 and 03.
7. WP08, WP09, WP10, WP12 and WP13. WP06 stays skipped until the owner confirms EXT-05.

**Owner decisions**

- Area 03 difficulty. Measured with a Bronze weapon, all seven wearables and three seeds, one attempt without retries. Area 02 at level 10 is fine: 14 of 15 runs clear. Area 03 at level 20: only Wand clears; at level 25 Sword and Gloves clear 2 of 3, Slingshot and Dagger never. Smallest measured data-only option: attack multiplier 2.8 to 2.0 and HP 4.0 to 3.0, which lets Sword, Wand and Gloves clear at level 20 (one seed). Slingshot and Dagger need something else. Nothing was tuned.
- Retry countdown at 4x: LOOP_SYSTEMS 1.6 runs it at game speed, so "3 s" lasts about 0.8 s and CANCEL is hard to hit. Option: count real seconds.
- Spitter `engage_radius` 240: a developer value that is not in the spec. Without it a wave can hang.

**Open items**

- WP09 and WP10 must extend the reward-delta allowlist `_W2_REWARD_ROW_WRITES`, which rejects changes to `loop` and `collection`. WP10 grants level milestones only on the level-up that crosses a threshold.
- Director wiring: a Warden-cleared upgrade has `last_area = area_02`, which is not playable yet. Persist ADVANCE_BANNER as FARM.
- Before WP08 adds elites or slows: `enemy_chase_source.gd` infers the Spitter shot release from the unscaled interval and windup, which is wrong under cooldown reduction or attack slow.
- The far armor cuff draws above the body when the far arm passes behind the torso.
- `menu_screen.gd` changes the private `_crop` of `area_art.gd`. Replace this with a public crop setting.
- Physical iGPU, export and organic pacing remain NOT_RUN.

## P1 integration of WP07a and WP03 (2026-12-21)

The owner asked for one more fix round on each held branch, then integration into `dev` and `main`. Both fixes were verified at exact SHAs by an independent Tester and Reviewer (no open must-fix). Reports are under `D:/stu/void-rebirth-recovery/p1/build-<head>/`.

- **WP07a** `9a0932233e57796172a52c11de115b23d56c6fde`: T6 fixed. A death clears the banner target only while the banner is active, so the Farm goal-chip target survives the retry and GO advances at the next boundary. A gate reached during a Farm retry is parked and shown at the next boundary. Tester: Director 48/48, plus F07 37, F08 5, F09 4, areas 39 and cadence 1. Merged as `18a1a24`. Open nits: N1 death while auto-advance is on and the banner has expired but awaits the boundary clears the target (spec ambiguity, owner decision); N2 a pending manual GO survives a Farm death; N3 parking covers only the retry window; N5 persistence (WP11) must not infer ADVANCE_BANNER from `banner_to`. `loop_director.gd` has 622 nonblank lines, so keep delivery, live state and persistence out of it.
- **WP03** `83018d1cf8d7a5a6cf539281536932ea95d91ab5`: N12 fixed by validating the command destination separately from the real tick movement. Tester: 160/160 across six suites, reproducer lands in band, corners 51/51, 16,500-case sweep with no new nulls and identical plans at normal speeds. Nits: `hold_range.gd` has 323 nonblank lines (simplify rather than add candidate families), leash branch of `_extend_command` untested, two undocumented behavior refinements. Merged into `dev`.
- **Registration:** `99c1d5d` adds `V101_LOOP_DIRECTOR` and the three new primitive scripts to `tools/bootstrap/suites.json`.
- **Gate at `99c1d5d9579c41b473d0486e9c7bf231b1acdcb5`:** `check.py` exit 0, 66 suites, 1,574/1,574 tests, 7/7 negative controls. The launch smokes leaked 6 (MVP) and 2 (W2) ObjectDB instances at exit; the MVP count was 9 at the previous gate and the baseline comparison was not done. Rendered qualification, physical iGPU, export and organic pacing remain NOT_RUN. The feature verdict stays BLOCKED.
- **Commit trailer:** the global `commit-msg` hook strips `Co-Authored-By` lines, so these commits carry none.

## P1 follow-up on local `dev`

An internal candidate starts from `dev` at `1349d9579c5e77edea600fdf5b13403c9b0fc7a9`, which includes WP03b and WP05. The owner handles the push and any merge to `main`. P1 remains open.

**WP07a** at `6fe0da43fcee1a147217c1f30934c815fc25f366` remains separate after independent review. The independent Tester passed 125/125 across six suites, including 39 Director tests. Round 3 still has a T6 blocker. With auto-advance off, let the banner expire, die in Farm and retry. The Director clears the target on death and then rejects Go even though the successor remains unlocked. Recheck eligibility first reached on a non-cycle event too. Keep `codex/p1-wp07a` separate per [EXECUTION §10.1](../v1.0.1/continuous-loop/EXECUTION.md). The live game and suite manifest are unchanged. WP07b owns delivery and WP11 owns persistence.

Match each report to the full revision. Under `D:/stu/void-rebirth-recovery/p1/build-<head>/`, use `tester/result.json` for the focused run and `review.md` for independent review. At the integration revision also check `gate/result.json`, `packaged-start/result.json` and the Win64 export receipt. A successful headless launch does not qualify device performance, art, release or the remaining P1 work.

**WP05 is integrated.** The owner authorized additional fixes for level-bearing starts, legacy validation, wave completion and Farm cadence. The final task revision `836835ff046125ebb6f17fab5b459673bbdd6300` passed independent review, 113/113 focused tests and 2/2 separate F07 scenario checks. The serialized WP05 assignment included `ConquestRun` and `ConquestEvent` so that the existing wave scheduler owns the transitions and events identify their area, character, attempt and session.

With `AreaCatalog`, a boss clear and the next area's level threshold (10 or 20) are both required. After an Area 01 clear at level 9, starting Conquest or Farm at level 10 now unlocks Area 02. A rejected start leaves the level and unlocks unchanged. The service supports return to a cleared area, boss replay, targeted Farm and detached progression snapshots. WP11 still owns profile persistence.

| Path | Boss wave | Farm wave | Boss to Farm | Between Farm cycles |
|---|---:|---:|---:|---:|
| W2 plain `WorldCatalog` | 30 | 20 | 180 ticks | 120 ticks |
| Opt-in `AreaCatalog` Area 01 | 30 | 20 | 180 ticks | 180 ticks |
| Opt-in `AreaCatalog` Areas 02–03 | 21 | 15 | 180 ticks | 180 ticks |

Legacy runs bind an empty area ID. The W2 service keeps the stock terminal and Farm waves even for injected metadata. The W2 tests cover both sides of each transition at ticks 119/120 and 179/180. The opt-in post-boss Farm test covers ticks 179/180. A direct opt-in Farm assertion at that same boundary remains a nonblocking review suggestion. The orchestrator also repeated the previously failing Godot probes for a populated placeholder, an injected final wave of 31 and the two Farm entry paths. See `D:/stu/void-rebirth-recovery/p1/build-836835ff046125ebb6f17fab5b459673bbdd6300/orchestrator-probe/` for the three logs.

Merge `45415cf5c116d1c6048fb24ff9ca33d0a6185cf7` combined `685dfa9d1dd4c7294cdf9247ae20263a55b5bf8c` with WP05. Revision `d94abbf685fe570b9f4301cfdaecea782fc99181` registered all three integration scripts in `V101_LOOP_AREAS`. The independent integration review passed. All six area scripts ran without overrides, including 27 new cases. The six-suite retest passed 113/113 across F07, F08, F09, W2 cadence, areas and combat primitives. For each reviewed revision, see `tester/result.json` and `review.md` in `D:/stu/void-rebirth-recovery/p1/build-<head>/`.

The clean Windows headless run at `d94abbf685fe570b9f4301cfdaecea782fc99181` passed 65 suites and 1,502/1,502 tests. `python tools/bootstrap/check.py --output D:/stu/void-rebirth-recovery/p1/build-d94abbf685fe570b9f4301cfdaecea782fc99181/gate` exited 0 with Godot 4.8 Standard and GUT 9.7.1. All seven negative controls detected their intended failures. Compared with the WP03b gate, only the area suite count changed (12 to 39). The MVP and W2 launch smokes reported the same 9 and 2 ObjectDB instances at exit. The PERF1 polygon warning also recurred.

The automation result is PASS. The feature verdict remains BLOCKED pending target Windows visual evidence and independent criterion-level verification. Rendered qualification, physical iGPU, export and P1 organic pacing were NOT_RUN. This integration retains the single W2 launch route and v2 save format. Areas 02–03 still need live content and Director integration.

**WP03b is integrated.** The primitive revision `ee2bc62bb671efc88e2ffd922f5ec44077691747` passed 16/16 focused tests. The final delivery revision `fe67b2e748beffa3fce3b3eaf1805f28ea5cc2d6` passed independent review with no open must-fix. The independent Tester passed 218/218 on a clean checkout across `V101_LOOP_PRIMITIVES`, `V101_W1_ACTIONS`, `V101_W2_PRE_DEFENSE_MATH`, `V101_W2_CADENCE_MATRIX` and `V101_W2_MASTERY`. The clean report in `tester-clean/result.json` supersedes the earlier run with an untracked test helper. See `review.md` in the same build directory for the growth and dependency check.

WP03b adds four area shapes (circle, cone, line and ring), a warning at accepted start and optional damaging ground zones. The scheduler freezes the center and aim, checks the speed-adjusted warning before spending resources (30 ticks, 45 for bosses) and publishes the geometry on `ACTION_STARTED`. Delivery selects living hostiles by distance then actor ID, applies the cap and uses the existing damage path. An admitted zone retains the source team after caster removal, reevaluates targets per pulse and ends with its duration or the attempt. W2 mastery splash remains limited to eligible ordinary attacks.

The opt-in contract is one area per typed `INSTANT` action. Circle and cone variants use the same code. This batch adds no boss definitions, warning graphics, UI, schema or new playable areas.

The reviewer left a nonblocking hardening item in `ActionDelivery._valid_release`. A direct caller can replace an entire telegraph on a detached release with different geometry before admission. The host passes trusted scheduler output directly. Bind the telegraph to the accepted warning before exposing that boundary to untrusted callers.

The Windows headless gate at `fe67b2e748beffa3fce3b3eaf1805f28ea5cc2d6` passed 65 suites and 1,475/1,475 tests on Godot 4.8 Standard and GUT 9.7.1. `python tools/bootstrap/check.py --output D:/stu/void-rebirth-recovery/p1/build-fe67b2e748beffa3fce3b3eaf1805f28ea5cc2d6/gate` exited 0 on a clean checkout. All seven negative controls exited 1 as expected and passed detection. See `gate/result.json`, suite XML and logs under that build. The 24 additional cases cover primitives (+20), action delivery (+3) and mastery (+1).

The MVP and W2 launch smokes still reported 9 and 2 ObjectDB instances at exit. PERF1 repeated the polygon triangulation warning. The earlier gate has the same warning counts. The report keeps `feature_verdict` at `BLOCKED` pending target Windows visual evidence and independent criterion-level verification. Rendered qualification, physical iGPU, export and organic pacing were NOT_RUN. The P1 phase remains open.

**WP03 is held separately.** The owner authorized further N12 fixes after the original three rounds. `task/p1-wp03` at `7658f356f4600459dddd3cc692261e9475de467f` passed 158/158 focused tests and all 51 corner probes. The earlier constrained corner and narrow-band cases now work. Independent review still found a low-speed movement defect, reproduced in Godot. Keep WP03 out of this candidate. N11 has no open finding. Preserve the distinction between pre-defense preparation in `ActionDamageMath` and defense with the minimum-one floor in `DamageFormula.compute`.

To reproduce the remaining N12 defect, put the actor at `(10, 0)` and the target at `(9, 1)`. Use arena half-extents `(10, 10)`, a leash centered on the origin with radius 100, speed 0.048 and band 1.41445–1.41450. The planner returns no intent. A command toward `(9.997, -0.006)` travels about 0.0008 in one tick and reaches separation 1.414467. The requested movement is below the 0.001 threshold. See `D:/stu/void-rebirth-recovery/p1/build-7658f356f4600459dddd3cc692261e9475de467f/review.md`. The authorized round is spent. Apply [EXECUTION §10.1](../v1.0.1/continuous-loop/EXECUTION.md) before resuming.

## P1 opening batch on local `dev`

After the owner merged the W2 line, `dev` and `develop/v1.0.1` both resolved over HTTPS to `1f4c14c654807aee5324ff5e52bb42fb2381f8ca`. Use `dev` for this batch. The previous packaged build remains on the W2 snapshot.

The Tester and Reviewer independently cleared each head below. Merge `20db4d19c2773a20f4c7cbbefed2fde58129df6b` combined them. Commit `051afb493bcc58660ee23c6629d5dede49aecff7` registered both new suites, kept the populated rank gate at Base and installed the Godot-generated N7 UID. The reviewed integration head `d35b67c79bfa65983d5888dabbb14cd8652e6026` also rejects non-Base rank gates on populated areas. Its independent five-suite retest passed 54/54, including the two new rank validation cases.

| Work | Verified head | Focused GUT results |
|---|---|---|
| P1-WP01 | `5f5dc7fb26d79a606783798eb22d3e40f9bbceaf` | Area catalog 10/10 and W2 cadence 1/1 |
| P1-WP02 | `5e83fd632584c84f5d9fed1aed8c25567b21cfac` | Actor facing 7/7, W2 cadence 1/1 and F03 69/69 |
| S-1, S-2, S-3 | `8e98a0b4ccda339a4d5b295323d24378dee2e850` | Checkpoint and reward 19/19, skill tree 15/15 |

Area 01 retains its live W2 schedule. The catalog defines Hollow Marsh and Bone Quarry for later integration, with 20 ordinary waves and one boss each. The level thresholds are 10 and 20. IDs 04–08 remain reserved. These rows do not unlock new play routes. Facing records accepted movement or attack headings in simulation. Consumers such as Shieldbearer are still pending. The two progression callbacks now settle a pending checkpoint before using its receipt state. The profile remains v2. No rendered UI or equipment art changed.

The full Windows headless run at `d35b67c79bfa65983d5888dabbb14cd8652e6026` passed all 65 suites (1,451/1,451 tests). Godot 4.8 Standard and GUT 9.7.1 ran with isolated saves. The command `python tools/bootstrap/check.py --output D:/stu/void-rebirth-recovery/p1/build-d35b67c79bfa65983d5888dabbb14cd8652e6026/gate` exited 0. All seven negative controls detected their expected faults. Each focused report is under `D:/stu/void-rebirth-recovery/p1/build-<head>/tester/`. The gate directory contains `result.json`, XML and logs.

The MVP and W2 launch smokes reported 9 and 2 ObjectDB instances at exit, respectively. PERF1 logged a polygon triangulation warning. The same warnings appear in the P0 run at `86268b0`. Rendered qualification, physical iGPU, a new export and P1 organic pacing were NOT_RUN. The bootstrap report leaves `feature_verdict` at `BLOCKED` pending target Windows visual evidence. The P1 phase gate is still open.

## Next work

1. WP04 depends on the held WP03. Before using the new area primitives for bosses, supply the boss definitions and handle Mire Matron's three simultaneous circles. Short player telegraphs and standalone zones need separate P2 coverage.
2. Keep the W2 saved Area 02 unlock and durable Warden proof intact. Coordinate area fields with WP07a and WP11. The live save is v2 because P0-WP07 was skipped. `V101ProfileSaveCodec._validate_world` only accepts 01 and 02, and `V101FirstAdvancement.from_durable_world` ties the Warden proof to exactly those two IDs. Reconcile v2 with the planned v3 input before any migration. New areas still need the Director, playable content and presentation.
3. Skip P1-WP06 unless the owner confirms EXT-05. Hollow Warden remains the Foundation Boss. Keep W3, public release and physical iGPU qualification separate.
4. Keep the P0-WP13 reward cost waiver, S-4 (getters with side effects), WP12-N1, Pack capacity and loot findings, early Rank I picker and stale equipment hint open. See [EXECUTION §13](../v1.0.1/continuous-loop/EXECUTION.md) for the P0 baseline. The earlier handoff mentioned S-5 without a definition. Do not infer a new task from that label.

All three shared-file leases from the opening batch are released. The local task branches and verification worktrees are retained. No branch cleanup was performed.

## Rules for resuming

- Owner asked to speed up (2026-12-20): up to 4 developers in parallel with disjoint paths; full gates staggered (wait ≤20 min for a running gate).
- Before starting a full `check.py`, wait until no other Godot process is running. A deadline timeout is not a pass.
- Run at most 2 Godot-heavy agents at the same time.
- A new SHA makes the earlier Tester and Reviewer reports invalid.
- A slice can be merged only with an exact-SHA Tester PASS and a Reviewer report with no open must-fix.
- The 98% weekly usage rule: commit this file, then stop all agents.

## P0 history

- **P0 CLOSED (GO) at `50d728b`** — gate 63 suites / 1,428 tests PASS, stage-gate Reviewer GO, captures in `docs/wiki/media/50d728b/`. Final Win64 build from `20f2ea7`: `D:/stu/void-rebirth-final/20f2ea7/VOID-REBIRTH.exe` (zip sha256 `1f5218ea8d61c602b8e6ee6994ea598848826e89b5ecddcf2e1600ea3d3649e5`, pck sha256 `385c6818…0a012f7`; normal launch reaches the W2 Base menu, smoke only, not iGPU-qualified).
- `develop/v1.0.1` at `50d728b` contains:
  - the review fixes `50a3a42`;
  - the merged plan;
  - the skill-tree preview `12af17b`;
  - P0-WP06 `d2f3f9b`;
  - auto-cast `3b94dd1`;
  - P0-WP01 `79df554`;
  - P0-WP05 `23c77d7`;
  - P0-WP03, partial, `b9da2ed`;
  - P0-WP02 smart auto-skill `b599724` (Sword/Gloves/Dagger cast when ready; Slingshot waits at most 30 ticks for a target that survives one normal hit; Wand prefers the boss). Three fix rounds; rounds 2–3 were orchestrator decisions after rendered Dagger casts fell to 0.6/1000 vs 2.8;
  - P0-WP04 async wave-boundary checkpoint `75dfbb3` (worker-thread write, same bytes as sync; quit/focus/menu stay sync and drain; failed write shows "Save failed" and retries). Two fix rounds. Tester: 11 hard-kills at boundaries all clean, graceful quit drains, menu-then-salvage safe, failed-write notice recovers. On this NVIDIA 60 Hz machine the base had no measurable boundary hitch, so the gain shows only in the main-thread cost (developer: 45–75 ms → ~0.2 ms). Open nit WP04-06;
  - P0-WP11 presentation spikes `46d2a00` (trace prints batched once per frame; audio pre-warm). Rendered first-reward frame 43–45 → 22–34 ms; startup +0.3–0.6 s. Nits WP11-N1..N4 open;
  - UI-C enemy visuals `f910181` (crowd LOD with hysteresis, batched HP ticks: bench 100 enemies 29–30 → 16–18 ms, draw calls 207 → 4);
  - UI-A menu/screens `ed970f2` (loadout grid, attributes, mastery, gold START with reason, hero details, matched Pack/Skill Tree plates);
  - UI-B combat HUD `1c17cdb` (top HUD ~100 px at 1080p, labelled ATK/MAG/DEF/RES chips, in-combat PACK button, floating toasts, change-only updates; 3 fix rounds);
  - UI-D follow-up `836480f` (subtle footer caption, HUD spacing, literal CHOOSE RANK I CLASS, Rank I picker blocks START/PACK/SKILL TREE, opaque Pack popup, token cleanup);
  - UI-E menu fit `be54312` (only the character column scrolls; START/PACK/SKILL TREE/CHOOSE RANK I CLASS and footer always on screen; Tester PASS 1424 tests, 20 rendered runs).
  - P0-WP12 catch-up hitch `aa9da4b` (24 ms per-frame sim budget on the engine `_process` path only, bounded backlog, O(1) intent check, single item-graph decode per reward step). Rendered 4× wave 15: p99 39.5 ms, max 136 ms; sim work max 36 ms vs base 77–176 ms. Under overload 4× may run slower than 4× (nit N1).
- Every merged slice has an exact-SHA Tester PASS and a Reviewer report with no open must-fix.
- The integrated regression on `86268b0` passed in one uninterrupted run: 63 suites, 1,427 GUT tests, 0 failures. Evidence `D:/stu/void-rebirth-recovery/p0/integ-86268b086ef4316ce7755a1c8e046ef29bf77327/`.
- Disk: drive D: filled up on 2026-12-20 because every `check.py` output keeps ~1 GB of `project` copies. They were pruned from finished evidence dirs (result.json, XML and logs kept). After checking the result, prune only disposable project copies from finished runs and retain the logs, XML and result files.
- WP02 rendered cadence at `b599724` (4×, no input, 45 s): casts/1000 at 82–98% of the earlier always-cast reference for all five families; kills/1000 within −5% to −10%. Wand boss-first is covered only by the fixture test (no boss in 45 s).
- What WP03 delivered:
  - equivalence and idempotence tests;
  - one fewer decode per step.
- The initial profile attributed about 21 ms to the first `enemy_reward` FX warm-up and about 48 ms to work after `_on_stepped`. WP11 and WP12 addressed those spikes. The remaining transaction cost is tracked as P0-WP13.
