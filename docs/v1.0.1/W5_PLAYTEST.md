# Wave 5 playtest

[Design and skill values](W3_WAVE5_PLAN.md) · [Godot effect samples](../visual/reviews/w5/skill-effects.png)

Reach level 30 and clear the Quarry Colossus in Area 03 to choose a profession. From level 31, open Skill Tree and assign up to two learned actives. A slot can be pressed manually. Auto-cast checks slots in order and then the weapon active. The save format, profession choice, rewards and progression gates are unchanged.

| Profession | Level 31 | Level 40 passives | Level 50 |
|---|---|---|---|
| Wizard | Arcane Barrage, Fireball, Glyph of Binding | Studious | Arcane Nova, Frost Nova, Tome Storm |
| Archer | Volley, Piercing Shot, Heavy Bolt | Quick Draw, Reload Drills | Trap, Rain of Arrows |
| Assassin | Crescent Flurry, Fan of Knives | Duelist's Pace | Death Lotus |

Higher rows require points in the same branch. Other locked skills and capstones remain unavailable. The samples show 14 class effects and five weapon effects rendered separately with synthetic events. They illustrate how the effects look, without measuring combat balance.

## Combat

- Live players have a deterministic 10% critical chance per direct hit or zone pulse. The 1.5 multiplier applies before defense. Enemy attacks, Burn pulses and secondary mastery hits cannot crit. Burn shows a damage number without replaying the weapon impact.
- The streak appears at five kills. Milestones are 10, 25, 50 and 100. The streak expires after more than 180 simulation ticks without a kill and resets on death or a new attempt. It grants no reward.
- Ranged class skills resolve on scheduled ticks. Their visual bolts do not add a second damage path. A moving target can leave a frozen area.
- Auto-cast can wait up to 40 ticks on a fixed line when a shot already in flight could finish that target. The estimate uses current defense and excludes potential crits and frontal protection. Other slots remain eligible. The ready indicator describes manual availability. A manual press bypasses the wait.

## Enemy art

The eight R01 skins remain optional via `-- --r01-actor-art`. The live EnemyView fixture passed 43 checks covering eight registrations, pivots, scale, shared atlas and fallback. A separate attack, hurt and death probe found flash feedback on all eight. The visible sprite kept the same frame and transform through attack and early death. Keep the articulated stock actors as the default until the trial has readable windup, strike and collapse poses. See the [eight bindings](../visual/reviews/r01-wave1/eight-runtime-views.png).

## Area 03 opening measurements

[All 60 observations](W5_OPENINGS.csv) use Godot 4.8, the real rewarded runtime and one isolated profile per case. The fixture promotes the character, equips the trial weapon and slots one rank-one active. It leaves attributes unspent. Seeds 11 and 23 run at levels 31 and 50 where eligible, up to 2,400 ticks or the end of the run. These short openings measure contact, not a full-area clear. A cast counts once if any of its impacts hit. Damage uses applied HP loss attributed to the action, excluding mastery splash, divided by nominal resource spend.

To repeat a row, set W5_JOB, W5_LEVEL, W5_SEED and W5_SKILL to its first four fields. Use a new isolated bootstrap project and run `tests/measure/V101_W5/measure_opening.gd` via GUT. The fixture rejects non-test user directories.

| Skill | Casts with hits / starts | Applied damage per resource |
|---|---:|---:|
| Archer Heavy Bolt | 5/5 | 2.76 |
| Archer Piercing Shot | 7/7 | 7.09 |
| Archer Rain Of Arrows | 2/3 | 7.89 |
| Archer Trap | 2/2 | 2.40 |
| Archer Volley | 9/10 | 7.93 |
| Assassin Crescent Flurry | 12/12 | 8.76 |
| Assassin Death Lotus | 6/6 | 10.28 |
| Assassin Fan Of Knives | 10/10 | 9.22 |
| Brawler Rend | 13/13 | 9.89 |
| Brawler Rising Dragon | 13/13 | 7.18 |
| Warrior Earthsplitter | 11/12 | 5.94 |
| Warrior Rending Slash | 14/14 | 7.60 |
| Wizard Arcane Barrage | 12/12 | 8.75 |
| Wizard Arcane Nova | 3/4 | 7.98 |
| Wizard Fireball | 13/13 | 7.95 |
| Wizard Frost Nova | 3/5 | 10.16 |
| Wizard Glyph Of Binding | 12/12 | 10.84 |
| Wizard Tome Storm | 4/4 | 9.07 |

### Tuning decision

A cast on tick 224 of seed 23 lost its target to a normal shot on tick 229. Increasing line width alone left Heavy Bolt at 4/7 contacts and Piercing Shot at 3/7. A general wait also cut Fireball from 13 to 9 casts, so the final rule covers fixed lines and potentially lethal first-contact flights only. Heavy Bolt now reaches 5/5 and Piercing Shot 7/7. At level 50 on seed 11 the Heavy Bolt run ended at 1,429 ticks instead of reaching 2,400. Successful contact does not guarantee greater survival.

The release uses widths 96 for Heavy Bolt and 84 for Piercing Shot. Trap radius 78 raised contacts from 1/2 to 2/2. Rain radius 108 raised contacts from 1/2 to 2/3. Wider trials did not improve contact further. Frost Nova reached 3/5 even with radius 145, so it retains 120. Rain and Frost need larger samples before changing the targeting rule or coefficients. No damage coefficient was tuned from these small samples.
