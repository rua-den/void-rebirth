# Rust Labyrinth · Area 06

W8 starts from W7 main `81352ef7c95cba88a0f01ebc65e33232263f7bf3`. The [W7 main workflow](https://github.com/rua-den/void-rebirth/actions/runs/51808753449) passed all four shards on the exact independently accepted W7 tree. This document records the W8 development and acceptance work; an integrated draft is not approval.

## Player route

Bring a Rank I character to level 50 and clear the Abbess of Tides. Rust has 20 ordinary waves; Iron Bailiff takes a large-enemy slot on wave 10. Only Gearwright at wave 21 grants the area clear, single first-clear chest and existing derived skill point. No new book or currency. Farm and rematch go through the same rewarded route; no Area 07 unlock or earlier-map replacements.

Chargers lock a lane before running; sidestep and punish a missed charge. Riveters fire a staggered burst, Vent Keepers mark a delayed blast, and anchored Turrets can be dismantled. Expect Iron Bailiff to chain a vent into a charge. Gearwright deploys bounded pairs of Turrets and calls two Chargers when crossing 60% HP. Leave the Overheat warning, then attack during the exposed window. The steel grates, drifting steam and floor gear shadows are decoration, never damage.

Rust drops Tier II on waves 1–9 and Tier III from wave 10, including the boss and Farm. Rank I characters below Lv55 can collect and stash Tier III but cannot equip it. The actual Rust pools favor all five existing weapon families and rings; examples include Gearforged Sword / Ironheart Ring at Tier II, Overforged Sword / Forgeheart Ring at Tier III. The picker shows the currently equipped family as its example. Existing class actions, affixes and economy remain the source of truth. This wave enables Tier III stat rolls, not the older proposed but unimplemented weapon-active tier coefficient.

## Verification plan

- Gate both prerequisite orderings; cold-load existing saves and append only missing locked suffixes. Exercise retry, return, previous areas, first clear, rematch, Farm and full inventory/chest queue.
- Verify first swept contact and actual miss recovery, scheduled ordinary and spawned stationary Turrets, scripted kill exclusions, independent phase threshold, no attacks and a 30% damage multiplier during the 150-tick Exposed window. Preserve the Cinder dash and Abbey/Wand flight contracts.
- All five professions × Lv50/60 × seeds 11/23 from real wave 1 to a genuine terminal. Measure rather than infer boss time; compare Lv55 mixed gear with the previous kit on Rust and Abbey. Natural defeats are recorded separately from test failures and clears. Test actual gear, cold-save and retry on a genuine loss.
- Native 1280×720 and 1920×1080 stock presentation: picker, ordinary encounter, named Iron Bailiff, boss phase I, Overheat warning and actual Exposed. These are staged visual checks, not natural pacing or hardware certification.
- Exact candidate independent Tester PASS + Reviewer GO, green PR and unchanged reviewed head, then same-tree merge and green push CI. Physical Windows/GPU/Android, human playtesting, release and further areas are outside this campaign.


## Development observations (not acceptance)

On the first integrated Rust build (runtime [draft checkpoint](https://github.com/rua-den/void-rebirth/commit/f560a05d34d57670948615113395950b14f94105)), the natural Lv55 mixed-kit Warrior, seed 11 / attempt 33, reached wave 21 from wave 1 and died 24,011 boss ticks later (400.18 s). Gearwright still had 38,729 of 130,000 HP. All 91,271 damage was from Whirl, with no ordinary sword contact on the boss. Whirl's observed noncritical application changed from 886 to 1,159 in Exposed; all 20 complete windows ran for 150 ticks without a new Gearwright attack. The character collected 4 Tier II and 8 Tier III items. This was a real failure, not evidence of acceptable pacing. A fresh wave-21-only diagnostic from the center *did* land normal/weapon hits on the same draft. Its much faster fight cannot substitute for the natural attempt.

The first native 720p capture recorded five of six views; the stationary Turret never launched the required phase-I bolt at the centered Archer. A targeted red test reproduced zero launches and zero hits at distance 210. The Rust-only 220-unit range restores both; projectile travel cap and earlier-area behavior are unchanged. The final capture requires an actual phase-I projectile release, not a later-phase turret or a staged visual effect.


A second trace replayed the original wave-1 start and stopped after 1,800 boss ticks. The hero entered near the center (radius 10), then reached the 220-unit patrol boundary; Gearwright stopped at radius 253.137. All 111 samples with Gearwright targeted were outside the Sword's real 30-unit reach, 108 at the patrol limit. This explained the Whirl-only damage without changing a class or attack range. A Gearwright-only, non-retreating 240-unit engagement disc uses the existing spacing controller and ordinary movement. The edge fixture now lands real normal attacks with Sword, Gloves, Dagger, Slingshot and Wand; all three short reaches failed before the correction.


## Selected Rust pacing

The [three full-path diagnostic rows](W8_BOSS_PILOTS.csv) keep seed, career, level, equipped slots and attempt fixed. The first row was blocked by spacing; the two subsequent clears are not interchangeable with it. The 130k reach-corrected boss fell in 60.35 s. At **250,000 HP / 160 physical attack**, the same player cleared in **113.03 s** (6,782 boss ticks), with a 79% HP floor. Only Gearwright's HP changes between those last two variants. Normal Sword damage, its equipped active and the two actual slotted class skills remain live. No shared attack stats or previous destinations were tuned.

The selected pilot entered phase II at 149,786 HP, 49.17 s after the boss appeared. Seven Overheats produced seven complete 150-tick Exposed windows; none had a new boss attack or a Gearwright hit during the window. Observed noncritical Sword normal hit 846 outside versus 1,107 inside; attack multipliers apply before flat defense, not to the rounded final result. Boss Turrets reached four live actors, and exactly two phase Chargers entered. Across the run there were 12 single-contact hits and 25 resolved charge misses. The player received one paid boss receipt, 332 paid kills total, 1,841.70 XP and 13 admitted items. A single measured clear establishes the representative midpoint, not universal difficulty or a win guarantee.

### Earlier Rust candidate: organic gate failure

The initial review candidate [61132de9](https://github.com/rua-den/void-rebirth/commit/61132de97f467ce142d76f6dd06172c7dc49b094) passed all 2,649 registered CI tests and its 14 native views. It was **not** accepted. The separate fixed-seed natural matrix caught a nonterminal wave: the Lv60 Brawler, seed 23, had only 29 of 30 paid kills in wave 20 at the 120,000-tick safety ceiling. The hero still had 3,560 of 3,561 HP, and the boss never appeared. No retry, victory or legitimate defeat was credited for this case. A Lv50 Brawler on seed 11 also spent 14,908 ticks at wave 12 before dying with 18 of 20 paid kills. Green technical CI and a successful boss-only fixture did not detect these ordinary-wave paths.

A read-only replay of the original Lv60 seed from wave 1 reproduced 29/30 kills. The last survivor was Riveter actor 310 (951/1,944 HP). It remained at radius 278.837; the hero was at the 220-unit patrol limit, ready to attack, 58.837 units from the Riveter with 30-unit Gloves. The two remaining authored Rust ranged roles had engagement discs of 190 and 175 units. Outside those discs their normal retreat behavior could leave them beyond a short melee character's reachable area. The targeted last-survivor test reproduced the problem for each role: no real Gloves kill or wave transition in 2,400 ticks. The independent center control still observed the authored ranged attacks and spacing.

The correction sets the existing engagement-disc radius to 240 for the **Rust Riveter and Vent Keeper only**. Neither movement speed, player patrol, normal reach, preferred ranged bands, attack timing, damage nor the safety ceiling changes. Actual Gloves now kill either last survivor and advance the wave; the center control still sees the original ranged behavior. The expanded Rust combat suite passed 17/17 with 1,560 assertions; its unchanged Cinder and Abbey combat regressions passed 26/26 with 6,341 assertions.

The corrected product was replayed organically under the same legal loadouts, seeds and attempt counter. These three diagnostic playthroughs are additional controls, not rows in the independently frozen matrix.

| Build and seed | Natural result after the ordinary reach repair |
|---|---|
| Brawler Lv60, seed 23 | Cleared all 30 wave-20 enemies and entered wave 21 after 1,766 wave-20 ticks (29.43 s), instead of remaining at 29/30 for more than 98,000 ticks. Cleared Gearwright in 108.43 s; 332 paid kills, 15 items, 93% HP floor. |
| Brawler Lv50, seed 11 | Completed all 20 wave-12 kills and reached wave 13 after 1,343 wave-12 ticks (22.38 s). Cleared Gearwright in 138.25 s; 332 paid kills, 13 items, 57% HP floor. |
| Warrior Lv55 mixed, seed 11 | With the same selected boss stats, the full-run boss window was 6,877 ticks (114.62 s), 79% minimum HP, 332 paid kills and 13 items. This supersedes 113.03 s as the representative **repaired** product's measured result. All seven completed Exposed windows remained 150 ticks. |

The three separate GUT runs passed 107, 105, and 103 assertions respectively; none duplicated receipts. See PR #16 for the replacement candidate's full CI, matrix and independent decisions.

### Reproduce the natural controls

Use Godot 4.8 Standard with pinned GUT 9.7.1; each output directory must be new. The default Rust matrix is five careers, levels 50 and 60, seeds 11 and 23. The matched midband comparison replaces only the equipped weapon and ring with actual qualifying Rust Tier III templates; the other six slots remain Abbey Tier II. Attribute allocation, learned ranks, two slotted actives where legal, attempt number and prior ordinary guarantee are deterministic. The earlier Abbey comparator banks one fewer earned area-clearing skill point without changing the actual learned or slotted skills.

```sh
python tools/bootstrap/measure_campaign.py /absolute/new/rust --engine /path/to/godot --area 6 --levels 50 60
python tools/bootstrap/measure_campaign.py /absolute/new/rust-mid --engine /path/to/godot --area 6 --jobs warrior --levels 55 --seeds 11
python tools/bootstrap/measure_campaign.py /absolute/new/rust-previous-kit --engine /path/to/godot --area 6 --jobs warrior --levels 55 --seeds 11 --gear abbey
python tools/bootstrap/measure_campaign.py /absolute/new/abbey-control --engine /path/to/godot --area 5 --jobs warrior --levels 55 --seeds 11
```

Starting loadouts are legal synthetic comparison points, not proof of their complete acquisition histories. A separate earned-refit harness uses only items actually admitted on a real defeat and reopens the saved profile before retrying. The exact frozen matrix, comparison, refit and CI verdicts belong to the integration PR; preliminary rows are never counted twice.

### Structure and verification limits

Relative to W7 main, tracked `game/` files go from 763 to 771 (366 to 370 GDScript sources). New files hold Rust equipment, Rust dressing and silhouettes, and a small shared attachment helper. The existing simulation host grows from 1,389 to 1,419 nonblank lines and the action scheduler from 595 to 691: the scoped cost is swept, first-body contact and attack recovery, not a second damage engine. The existing delivery advances from 637 to 659, boss driver 257 to 274 and conquest director 393 to 404. Archer/Wand flight and the earlier Cinder dash keep their old behavior. Stock actor rigs remain the default. No new save schema, currencies, release/tag or physical device qualification.

See the [native gallery](../visual/reviews/w8/runtime/README.md) for staged F5 imagery, distinct from the natural measurement. The Rust card shows two real tier pools; on a selected previously cleared area, **Challenge Boss** uses the existing boss-only attempt and never reissues its first-clear reward.
