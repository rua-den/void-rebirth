# W3 wave 5 advisor record, 2026-12-24

Static reading at `37f3487a`. The Advisor ran no Godot, tests or renders. Authority: the owner delegated design decisions to the Orchestrator and an Advisor. Release, tags, art promotion, branch deletion and monetization stay with the owner. Every decision is open to owner correction. "Document" means `continuous-loop/SKILLS_AND_WEAPONS.md`.

**Goal:** Archer, Wizard and Assassin get 18 live skills (14 active, 4 passive), each with its own effect and sound. Critical hits, weapon-active effects and a kill streak make the first 30 minutes better for everyone.

## 1. Facts read in the code

| Fact | Where |
|---|---|
| Three of five professions have no live skill: their points are banked and both slots stay empty. | `v101_skill_combat_catalog.gd` |
| An area centred on the target already works in `ActionDef`, the scheduler and the auto-caster. Only the compiler refuses it. The same holds for ground zones. | `action_def.gd`, `action_scheduler.gd` (`frozen_area_shape`), `class_skill_compiler.gd` (`_is_area_row`) |
| An area picks its targets nearest to its centre first. A line from the caster with a cap of 1 therefore hits the first body in the lane. | `impact_shape.gd`, `select_targets` |
| A caster-centred class area with several impacts can follow the caster and aim again at each later impact (D79). | `action_scheduler.gd`, `_followed_shape` |
| Guided projectiles cannot have several impacts, no projectile pierces, and one release makes one projectile. | `action_def.gd`, `_validate_impact_plan` |
| There is no critical hit in the damage rules, stats, events or views. | `damage_formula.gd`, `damage_request.gd`, `sim_event.gd` |
| The Dagger and Slingshot rigs refuse any action that is not a trial weapon action. Wand takes the generic path. | `dagger_contact_cue.gd` (`observe`), `live_player_rig.gd` (`_apply_slingshot_facing_event`) |
| Skill effects are placed at the hero, even when the area is elsewhere. | `fx_layer.gd` (`_spawn_skill_cast`), `skill_fx_layer.gd` (`begin`) |
| The "skills are not available yet" texts follow the catalog, so they change by themselves with a profession's first skill. The skill screen's effect text knows no zones, cast range or fixed passive value. | `v101_rank_profession_confirmation.gd`, `skill_build_model.gd` |
| A test fails when a live active has no look. No test does the same for sound: a missing cue is silent. | `test_skill_fx.gd`, `audio_director.gd` (`apply_action`) |
| All class skills need Level 31. The recorded bot runs reach Level 30 after 136 to 152 minutes at 1x. | Handoff, pacing at `44dae8ea` |

**Consequence:** no class skill can improve the first 30 minutes. Those minutes are Base play, so D82, D83 and D84 exist for them.

## 2. Order

| # | Work | Why here |
|---|---|---|
| 1 | Wizard, then Archer, then Assassin | Largest gap, and nearly all of it is data. Wizard needs no rig work, so it ships first. |
| 2 | Critical hits, weapon-active looks, kill streak | Seen from the first minute, by every profession. Runs in parallel with 1. |
| 3 | Missing Warrior and Brawler skills | Later. Each needs a new rule (N4, N8, N9, N10, stacking) for one skill. N8 should come first: it unlocks Bloodlust, Predator, Eagle Eye, Attunement and Reaper's Edge. |
| 4 | Area 04 | Next wave. Rank I needs a new place more than new weapons, but it needs new enemies, a boss, Tier 2 items and saves. |
| 5 | Saber, Hammer, Claws | After Area 04, whose drops are the reason to own them. |
| 6 | Capstones | Last. They need save version 5 and Skill Books. |

## 3. Decisions

All numbers are temporary balance values.

### V101-D80 Wave 5 scope
- **Rule:** 18 skills for three professions (section 4), plus D82 to D84. No save change, no new weapon family, no new area.
- **Not in this wave:** Scatter Bolts, Eagle Eye, Mana Flow, Attunement, Shadowstep, Blade Dance, Backstab, Reaper's Edge, Mark for Death, all capstones. Mark for Death cannot be reached, because its branch has no other live skill.
- **Reversible:** yes. Removing a row locks the skill (D61).

### V101-D81 Ranged class skills are areas, not projectiles
- **Rule:** no new combat primitive. A shot is an instant area whose effect draws the flight:

| Document | Rule in this wave |
|---|---|
| First contact (Volley, Heavy Bolt) | Line from the caster, cap 1 |
| Pierce 3 (Piercing Shot) | Line from the caster, cap 3 |
| Several guided shots (Arcane Barrage, Tome Storm) | Circle on the caster, cap 1 per impact, following: each shot takes the nearest enemy |
| Guided shot with a blast (Fireball), Rain of Arrows | Circle on the target, frozen at cast start |
| Eight radial knives (Fan of Knives) | Circle on the caster, cap 8, each enemy hit once |
| Zone (Trap, Glyph) | Zone on the target. The release hits with the pulse damage and status, then the pulses follow |

- **Differences from the document:** Volley has no ±20° fan and aims again per arrow. Barrage does not seek distinct targets. Damage lands on the impact tick, without travel time.
- **Compiler change:** accept `center_source: false` with a `cast_range`; accept `zone` as `{duration, interval, coefficient_bps, statuses}`; accept an optional third entry in a passive's stat row as a fixed value for every rank. Synergy (D65) also raises the zone coefficient. A target-centred row with `follow_caster` is refused.
- **Reason:** real multi-shot and pierce rules are strict shared combat work in the flight code. This gives the same picture for one compiler slice.
- **Reversible:** yes, per row, when N5 exists.

### V101-D82 Critical hits (strict)
- **Rule:** the player has a 1000 bps chance to deal 15000 bps damage, at every level and with every weapon. No stat, item or skill changes it yet. Enemies never crit.
- **Applies to:** every direct hit and zone pulse of the player, rolled per victim and impact. **Not to:** Burn pulses and mastery splash.
- **Roll:** no random generator and no shared stream. With `a` attempt id, `s` action sequence, `i` impact index (at least 0) and `v` victim actor id:
  `x = ((a*73856093) ^ (s*19349663) ^ (i*83492791) ^ (v*50331653)) & 0x7fffffff`, then three times `x = (x*48271 + 11) % 2147483647`. It is a crit when `x % 10000 < 1000`.
- **Damage:** multiply before DEF, in the same place and way as `damage_taken_bps`, and after it.
- **Fact:** `critical` on the hit event and in the projected row. The view reads it and never rolls.
- **Default:** `ActorSpawn` has a chance of 0. Only the live player composition (`BoundLoadout.player_spawn`) sets 1000, so hosts built by hand in tests do not change.
- **Oracles (a, s, i, v → x % 10000):** (1,1,0,2) → 6619; (1,2,0,2) → 2273; (7,5,1,3) → 2038; (1,4,0,2) → 124, a crit; (1,12,0,2) → 102, a crit; (1,49,0,2) → 81, a crit. ATK 132, coefficient 10000, DEF 2: 130 normal, 196 critical.
- **Effect on pace:** about 5% more damage for all five families, so their relative balance stays.
- **Checked:** the formula was run in Python: 10.0% over 701,000 rolls. The Godot version is not written.

### V101-D83 Weapon actives use the skill effect table
- **Rule:** a weapon active with a row in `LOOKS` is drawn by the skill effect layer, on top of its existing art. Without a row nothing changes. Five rows: Sword, Wand, Slingshot, Gloves, Dagger.
- **Reason:** these are the only skills a player has for the first 30 levels.
- **Oracle:** each of the five actives starts its look once per cast. Normal attacks start none.

### V101-D84 Kill streak display
- **Rule:** the HUD counts the player's kills. Each kill keeps the streak alive for 180 simulation ticks. It shows from 5, with a stronger pulse and sound at 10, 25, 50 and 100. It resets on timeout, death and a new attempt.
- **Limits:** display only. No reward, no save, no combat effect, and pause does not run it down.
- **Oracles:** kills at ticks 0, 100, 279: streak 3. Next kill at 459: streak 4. Next at 640: streak 1.

### V101-D85 Burn and Slow in this wave
- **Rule:** D66 comes into force. A Burn row shows only the number and the HP change: no weapon hit, sound, kick or heavy flare. Fireball is the first user.
- **Status lengths the document does not give:** Trap Slow 75 ticks (pulse 60), Glyph Slow 45 ticks (pulse 30), so the Slow does not drop between pulses.
- **Not used:** Haste on enemies. That part of D66 stays unbuilt.

### V101-D86 Effect and sound are part of the skill
- **Rule:** a skill row merges only when its look and its own cast sound exist. The look test stays. A new test in `test_audio_catalog.gd` requires a `SKILL_CUES` entry for every live active.
- **Two skills may share a sound file** only when the table in section 6 says so.

### V101-D87 Class casts on the Dagger and Slingshot rigs
- **Rule:** as D76 for Gloves. A class active is admitted by its category, faces its target, reuses the existing stab or draw-and-recoil pose, and recovers by ticks. No skill id in the rig.
- **Unchanged:** the exact gates for normal and weapon-active rows.

## 4. Skill data

Ranks 1 to 5. Coefficients are per impact. Cost and cooldown already sit in `v101_skill_catalog.gd`. "Follow" is `follow_caster: true`. Values marked * are my proposals where the document has no number for this shape.

**Wizard** (magic, cast speed)

| Skill | Level | Shape and cap | Coefficient bps | Impacts / end | Status |
|---|---|---|---|---|---|
| Arcane Barrage | 31 | circle 300* on caster, cap 1, follow | 6000, 6600, 7200, 7800, 8400 | 10,16,22,28,34 / 46 | |
| Fireball | 31 | circle 60 on target, cast range 320, cap 6 | 18000, 19800, 21600, 23400, 25200 | 18 / 38 | Burn 1500 bps, 180 |
| Glyph of Binding | 31 | zone 70 on target, cast range 300*, cap 8*, 240 ticks, pulse 30 | 2500, 2750, 3000, 3250, 3500 | 16 / 34 | Slow 3000 bps, 45* |
| Studious | 40 | passive: Cast Speed 400 to 800 bps | | | |
| Arcane Nova | 50 | circle 100 on caster, cap 10 | 24000, 26000, 28000, 30000, 32000 | 24 / 44 | |
| Frost Nova | 50 | circle 120 on caster, cap 10 | 14000, 15400, 16800, 18200, 19600 | 20 / 40 | Slow 4000 bps, 180 |
| Tome Storm | 50 | circle 300* on caster, cap 1, follow | 5000, 5500, 6000, 6500, 7000 | 12,18,24,30,36,42,48,54 / 66 | |

**Archer** (physical, attack speed)

| Skill | Level | Shape and cap | Coefficient bps | Impacts / end | Status |
|---|---|---|---|---|---|
| Volley | 31 | line 280 x 48*, cap 1, follow | 7000, 7600, 8200, 8800, 9400 | 10,16,22,28,34 / 46 | |
| Piercing Shot | 31 | line 400 x 48*, cap 3 | 20000, 22000, 24000, 26000, 28000 | 20 / 44 | |
| Heavy Bolt | 31 | line 360 x 56*, cap 1 | 28000, 30500, 33000, 35500, 38000 | 28 / 52 | Armor Break 2000 bps, 300 |
| Quick Draw | 40 | passive: Attack Speed 400 to 800 bps | | | |
| Reload Drills | 40 | passive: Cooldown Reduction 400 to 800 bps | | | |
| Trap | 50 | zone 50 on target, cast range 280*, cap 8*, 300 ticks, pulse 60 | 2500 at every rank | 12 / 28 | Slow 3500, 4000, 4500, 5000, 5500 bps, 75* |
| Rain of Arrows | 50 | circle 80 on target, cast range 360, cap 8 | 6000, 6600, 7200, 7800, 8400 | 16,40,64,88,112 / 124 | |

**Assassin** (physical, attack speed)

| Skill | Level | Shape and cap | Coefficient bps | Impacts / end | Status |
|---|---|---|---|---|---|
| Crescent Flurry | 31 | cone 55, 120°, cap 5, follow | 10000, 10900, 11800, 12700, 13600 (half of the document's total) | 12,24 / 36 | |
| Fan of Knives | 31 | circle 200 on caster, cap 8 | 7000, 7700, 8400, 9100, 9800 | 10 / 26 | |
| Duelist's Pace | 40 | passive: Attack Speed 300 to 700 bps, Move Speed +5 fixed | | | |
| Death Lotus | 50 | circle 90 on caster, cap 8, follow | 8000, 8800, 9600, 10400, 11200 | 10,20,30,40 / 52 | Slow 3000 bps, 120 |

- **Reach:** a Level 50 skill needs 6 SP in its branch, which is rank 4 of its Level 31 skill (1+1+2+2). A Level 40 passive needs 3 SP.
- **Integer oracles, rank 1, before DEF, no crit.** Level 31 growth only, without core passives (MATK 113, PATK 132), with the first weapon (Wand, Slingshot, Dagger; synergy 11500 where it applies):
  - Barrage 77, Nova 311, Fireball 203, Burn 16 per pulse for 6 pulses, Glyph 28 per hit for up to 9 hits, Frost Nova 158, Tome Storm 56.
  - Volley 106, Piercing Shot 264, Heavy Bolt 369, Trap 37 per hit for up to 6 hits, Rain 79.
  - Crescent Flurry 132, Fan 92, Death Lotus 105.

## 5. Slices

About one session each. Developer A owns skill data and the compiler. Developer B owns the rigs, the crit rule and the HUD. The VFX and audio developers own their tables alone. Only the Integrator edits `tools/bootstrap/suites.json` and `DECISIONS.md`.

| ID | Who | Goal | Owns | Needs | Testing |
|---|---|---|---|---|---|
| W5-01 | A | Compiler takes target-centred areas, zones and fixed passive values; the skill screen describes them (D81) | `game/application/skills/class_skill_compiler.gd`; the effect text in `skill_build_model.gd`; `test_class_skill_compiler.gd`, `test_skill_data_variant.gd`, `test_skill_build_model.gd`; new `tests/unit/V101_LOOP_SKILLS/test_target_area_compile.gd` and a host test that casts one test zone and one target circle | none | focused |
| W5-02 | B | Class casts on Dagger and Slingshot (D87) | `live_player_rig.gd`, `dagger_contact_cue.gd`; new `tests/scenarios/V101_LOOP_RANGED_VIEW/` | none | focused |
| W5-03 | VFX | Effects at the area's centre, a hero-to-victim shot, zones that stay, Burn row (D85), Wizard looks | `game/presentation/fx/**`, `tests/unit/V101_VFX/**` | current VFX work merged | focused |
| W5-04 | Audio | 14 skill cues, crit and streak cues, cue test (D86) | `assets/audio/**`, `game/presentation/audio/**`, `tests/unit/V14/test_audio_catalog.gd` | none | focused |
| W5-05 | A | **Wizard**, 7 skills | `v101_skill_combat_catalog.gd`; new `tests/*/V101_LOOP_WIZARD/`; `test_skill_availability.gd` | 01, 03, 04 | focused, plus a live run at Level 31 and 50 |
| **W5-06** | B | **Crit rule and fact** (D82) | `action_delivery.gd`, `actor_spawn.gd`, `simulation_host.gd`, `sim_event.gd`, `combat_visual_projection.gd`, `v101_w2_playtest_policy.gd`; new `tests/unit/V101_LOOP_CRIT/` | 02 | **strict**: full gate and independent review |
| W5-07 | VFX | Archer looks, Assassin looks, crit number and flare | as W5-03 | 03; the crit part reads the `critical` row field of 06 | focused |
| W5-08 | A | **Archer**, 7 skills | catalog; new `tests/*/V101_LOOP_ARCHER/`; the Archer cases in `test_skill_live_binding.gd` and `test_warrior_play.gd` | 02, 05, 07 | focused, plus a live run |
| W5-09 | B | Kill streak (D84) | new `game/presentation/hud/kill_streak_model.gd` and `kill_streak_view.gd`; the mount in `mvp_main.gd` | 04 | focused |
| W5-10 | A | **Assassin**, 4 skills | catalog; new `tests/*/V101_LOOP_ASSASSIN/` | 02, 07, 08 | focused, plus a live run |
| W5-11 | VFX | Weapon-active looks (D83) | as W5-03 | 07 | focused |
| W5-12 | B | Balance check: five professions, Level 31 and 50, Area 03, fixed seeds. Report first, then change coefficients only | `tests/measure/**`; coefficients in the catalog after A is done | 06, 10 | measurement |

- **Parallel use:** A and B never own the same file at the same time. The catalog passes 05 → 08 → 10 → 12.
- **Strict:** only W5-06. Nothing in this wave touches saves, gold or skill points. If W5-01 turns out to need a change in `game/domain/combat/`, stop and make that part strict too.
- **Ship points:** merge to `main` after W5-05, W5-06, W5-08 and W5-10. Each is a visible gain alone.
- **If time is short:** cut W5-12, then W5-09, then W5-11. Do not cut W5-06.

**Known test changes, not regressions**
- `test_skill_availability.gd` learns `wizard_arcane_barrage` and expects a refusal. Use `wizard_attunement` and keep `wizard_mana_flow`.
- `test_skill_live_binding.gd` expects no available skill for Archer. `test_warrior_play.gd` expects the "Archer skills are not available yet" text and no class cast. After W5-08 no profession is empty except Assassin, and after W5-10 none is: test that text on the model with made-up data.
- W5-06 may change exact damage or run length in tests that play the live game. Fix each expected value only after checking that a crit explains it.

## 6. Effects and sounds

Looks go in `LOOKS` of `skill_fx_table.gd`, cues in `SFX` and `SKILL_CUES` of `audio_catalog.gd`. Every look needs at least one `lite` part. Directions are suggestions; the slot is not.

| Id | Look | Sound cue | Heavy hit |
|---|---|---|---|
| `wizard_arcane_barrage` | five violet bolts, hero to victim | `arcane_barrage` | |
| `wizard_fireball` | bolt, blast ring at the target centre, embers, short flame on each victim | `fireball` | yes |
| `wizard_glyph_of_binding` | rune circle on the floor, stays 240 ticks, pulses every 30 | `glyph` | |
| `wizard_arcane_nova` | inward pull, then a large violet ring | `arcane_nova` | yes |
| `wizard_frost_nova` | ice ring and cracks, pale blue | `frost_nova` | |
| `wizard_tome_storm` | eight pages, hero to victim, small flares | `tome_storm` | |
| `archer_volley` | five quick arrows with trails | `volley` | |
| `archer_piercing_shot` | one long thin beam through the lane | `piercing_shot` | yes |
| `archer_heavy_bolt` | thick bolt, flare and rocks at the victim | `heavy_bolt` | yes |
| `archer_trap` | jaws on the floor, stays 300 ticks, snaps every 60 | `trap` | |
| `archer_rain_of_arrows` | falling streaks and dust in the target circle, per impact | `arrow_rain` | |
| `assassin_crescent_flurry` | two crossing crescent sweeps | `crescent` | |
| `assassin_fan_of_knives` | eight blades flying outward to 200 units | `knife_fan` | |
| `assassin_death_lotus` | petals of blades that open with each of four impacts | `death_lotus` | |
| Critical hit | larger number in its own colour, short flare, small kick within the existing flash limit | `crit`, at most one per 0.1 s | |
| Kill streak | HUD pulse at 10, 25, 50 and 100 | `streak`, pitch up per step | |
| Five weapon actives | one look each (D83) | keep the present sounds | |

New sounds must be CC0 with a line in `ASSET.md`, as now.

## 7. Risks

1. **Shots that miss.** Every first impact freezes its place at cast start. Heavy Bolt waits 28 ticks and Rain of Arrows lasts 112, so a walking enemy can leave the area. Measure hits per cast in the live run. Below 70%, widen the line or circle; do not add tracking.
2. **The VFX developer is the bottleneck.** Every profession waits for its looks, and D83 and crits use the same files. Order the work by profession and merge looks early: a look without a skill row is harmless.
3. **Crits move live results everywhere.** Loot does not share the roll, but fights end at other ticks. Only the full gate shows which tests notice.
4. **Most play time is before Level 31.** A player at 1x needs over two hours to see any class skill.
5. **Two slots, up to six actives.** Barrage and Tome Storm fight for the same purpose. W5-12 should report damage per resource point.

## 8. Not verified

- No line here was run in Godot. Zones and target-centred areas have never been cast by a live player.
- How the draw and recoil poses of the Slingshot look with a cast that makes no projectile.
- Whether an enemy shows that it is Slowed, Burning or Armor Broken. I found no such display. If there is none, the skill's own effect is the only sign in this wave.
- The current branch of the VFX developer, which may already change the files of W5-03.
- Whether auto-cast chooses well when two ranged skills are ready; the rule is still slot order.

## 9. Only the owner can decide

- Whether Rank I should come earlier than Level 30, or whether a separate preview hero should let people try class skills at once. Level 30 is the owner's own decision (D04, D31), so this plan does not touch it.

## 10. Rows for DECISIONS.md

| ID | Decision |
|---|---|
| V101-D80 | Wave 5 gives Archer, Wizard and Assassin 18 live skills. Area 04 comes next, then new weapon families, then capstones. |
| V101-D81 | Ranged class skills are instant areas and zones whose effects draw the flight; no new projectile rule. |
| V101-D82 | The player crits at 10% for 1.5x damage, by a fixed integer roll; the hit event carries the fact. |
| V101-D83 | Weapon actives may have a look in the skill effect table. |
| V101-D84 | The HUD shows a kill streak; display only, no reward. |
| V101-D85 | Burn shows only its number; Trap Slow lasts 75 ticks and Glyph Slow 45. |
| V101-D86 | A class skill merges only with its own look and sound. |
| V101-D87 | Dagger and Slingshot class casts reuse the existing poses, by category. |
