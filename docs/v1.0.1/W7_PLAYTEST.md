# Drowned Abbey · Area 05

W7 starts at verified W6 main commit `475ae51ed802cd90670fbc2bd0de73c6dfa002a1`. W6 PR #14 closed on independently verified candidate `a907fa80cc614bad7908e493f73ccf4d68dc82e8`; [W6 main CI](https://github.com/rua-den/void-rebirth/actions/runs/51800991911) passed all four shards. This W7 working document is **not** an Area 05 acceptance verdict.

## Destination and the player's decision

Reach level 40, clear Ember Khan and have a Rank I profession. The Abbey has 20 ordinary waves before the Abbess at 21. At wave 10, Drowned Prior replaces one scheduled large enemy; the Prior gives no boss clear or first-clear reward and never appears in the Farm loop. Area 06 remains unavailable. The two featured Tier II targets are **Tideward Helm** and **Drowned Rosary**, with actual magic-defense stats and increased pool weights. They are not guaranteed from every kill.

A support Totem's sea-green ring means a friendly enemy-healing aura; it does not damage the player. Break a protected formation by eliminating its Totem. Yellow serrated warnings are hostile: leave their outlined geometry rather than following the decorative ripples on the flooded floor. The notes describe the approved design; see the current PR and exact recorded runs before assuming any feature is complete.

## Evidence gate

- Real selection and entry, both orderings of requirements, wrong rank, Lv39, missing Ember clear, earlier areas selectable; cold old saves, retry, farm and rematch.
- Totem 120-unit radius, autonomous target priority, 120-tick healing, clamped 4% allies / 2% boss, never revives or rewards scripted adds. Mixtures of stationary/moving units must not stall a conquest wave. Bell summons capped across live + pending; 55% threshold once, 50-tick Tidal Wave threat and clean teardown.
- Pinned native views at 720p and 1080p: selected picker, ordinary formation, W10 Prior, W21 Abbess phase I and phase II. Distinguish sea-green healing rings, warm hostile warnings and quiet silver crests. Exact stock art default; other branches are not assets here.
- Actual isolated 5 careers × Lv40/50 × seeds 11/23, natural clear or death, attempts, paid kills, EXP, gear, boss time and phase behavior; compare representative Lv45 Cinder vs Abbey gear. Document even legitimate defeats. Full path pacing reference for the boss is 100–140 s at representative band gear; a draft HP value is not evidence.
- Exact immutable candidate, independent Tester PASS, Reviewer GO/no unresolved must-fix, required CI then same-head merge. Verify main tree and green push checks before W8. No tag/release, earlier balance changes, new weapon families or human/hardware claims.

## Development measurements (not final acceptance)

The first full-path calibration used the live rewarded route, Warrior Lv45, mixed Cinder/Abbey Bronze Tier II, seed 11 and attempt 33 on integrated source `27b9f3eb93fa9770edefef96033ffc07ca218020`. All prior waves were played naturally. The provisional 90,000 HP / 100 MATK Abbess **killed the Warrior after 33.82 s**: they entered with 1,979/2,376 HP, and the boss still had 38,508 HP at defeat. The run paid 360 ordinary kills, 1,440.36 EXP and 13 items, with no duplicate receipts or loot errors. The living helpers emitted 26 pulses in the boss fight, but **none restored boss HP** in that run. A pulse is not proof of effective healing. This was a useful failing balance/formation baseline, not a passed encounter. The full GUT probe reached and asserted the endpoint (1/1, 65 assertions).

The short, current [campaign contract](W6_W8_PLAN.md) takes precedence over the historical third phase and book chance in the exploratory world tables. The implemented area uses the existing Rank I/skill-point and chest entitlements. No new book, quest, currency, or third phase is part of this delivery.

### Why the first apparent clear did not qualify

The 174,000 HP / 43 MATK pilot with the correct faster phase-II orb cleared in **112.63 s**, but the boss never received a single point of healing. All 212 one-second samples of boss-to-Totem distance lay between 222.015 and 222.291 units, well outside the actual 120-unit ring. The Warrior nearly died (1% floor); 104 boss-wave pulses were not evidence of 104 boss heals.

The repair changed movement, not healing: the Prior and Abbess physically guard a living support and resume normal movement when it dies, without widening the player's patrol or teleporting anyone. With the same HP, attack, 360-tick summon cycle and loadout, the guarded encounter produced **32 actual boss heals, 74,880 HP restored**. The representative Warrior died after **190.92 s**. The Abbess remained in phase I at 170,713/174,000 HP, with **181.15 s without a new HP low**. In 102 sampled moments inside a Totem's ring the player targeted a Totem on all 102, so the failure was not idle targeting. The product needed a longer damage window between replenishments, not a weaker or purely decorative heal.

All three measurements used ordinary movement, skills, rewards and 60 simulation ticks/s, without injecting damage or skipping waves. They are calibration runs, not final candidate clear-rate claims. [Measured pilot rows](W7_BOSS_PILOTS.csv) distinguish the precise source and local variants.

With real guard movement, 120,000 HP / 40 MATK, the original 360-tick opening and a **900-tick repeat**, the Warrior could now make progress between summons. The Abbess entered phase II at 95.17 s, the longest time without a new low fell to 12.73 s and 26 real wounded-boss heals restored 62,400 HP. The player still died at 156.02 s, with 23,659 HP remaining on the boss. This controlled failure justified adjusting only the Abbey boss's HP; the same Totem pulse, positioning and targeting remained intact.

The matched 120,000 HP / 40 MATK control used **all Cinder** equipment instead. Only helmet/necklace template IDs changed; the rosary and Cinder necklace rolled the same base stats. With the Abbey helm, raw helmet PDEF −2 / MDEF +2 produced effective character PDEF 181→179 and MDEF 28→31. Other combat stats, learned skills, seed and attempt were unchanged. Both sets reached phase II on tick 28,373. The all-Cinder player died after 138.32 s, leaving 40,402 HP on the boss, versus 156.02 s and 23,659 HP remaining with the Abbey targets. The favored helm improved survival and progress in that matched case; it did not guarantee a win. The necklace improves the chance to farm that slot, not its per-roll magnitude.

### Selected fight and what it does not prove

On [the same mid-band build and seed](W7_BOSS_PILOTS.csv), **88,000 HP / 40 MATK, first Bell due at tick 360 and repeats 900 ticks apart** produced a natural **127.20 s** W21 victory (7,632 boss ticks, 30,295 total). Phase II started 74.00 s into the fight. The Warrior entered with 1,985/2,376 HP, reached a full-run minimum of 19%, and left with 1,180 HP after the clear. The player took 1,428 orb damage and 343 Tidal damage across the fight. The Abbess began 84 orbs, nine Bells and ten Tidal Waves; 20 actual heals restored 35,200 HP, and the longest interval without a new HP low was 11.73 s. The live Totem cap stayed at two. The rewarded route recorded 361 paid kills, 1,584.36 XP, 14 equipment items, exactly one paid kill in the boss window and zero duplicate receipts or loot errors. No prior map, class, player stat formula or global cooldown was changed. The same sampled measurement naturally includes periods spent targeting supports rather than the boss.

This representative route selected the boss data; it is **not** a universal clear guarantee, a human playthrough, or a substitute for the clean exact-head 20-endpoint matrix, matched pair, preceding-area control, and independent review recorded with the PR. The native [two-resolution gallery](../visual/reviews/w7/runtime/README.md) stages the encounters to inspect the visible cues, not balance.

## Change boundaries and reproduction

This wave adds no new save schema version, inventory, currency, class, or combat engine. Versus the W6 merge, `game/` changes from 757 to 763 tracked files and 363 to 366 GDScript sources. Three new scripts hold the shared Tier II catalog, Abbey's item definitions and the flooded-nave dressing. The existing simulation host grows from 1,314 to 1,389 nonblank lines; spawning 374→401; action definitions 294→310; area boss content 186→256; conquest director 389→393. HP mutation, allied healing, collision, sequencing, scoped flight retirement, payouts and persistence remain on their original authorities. The character/actor is still stock. Compare evidence on the PR against W6 main; no unrelated experimental animation branch was imported.

Run the pinned Godot 4.8 / GUT 9.7.1 bootstrap, or all four canonical CI shards. For a clean scratch profile and a representative natural endpoint, run:

```sh
python tools/bootstrap/measure_campaign.py /absolute/new/abbey-mid --engine /path/to/godot --area 5 --jobs warrior --levels 45 --seeds 11
python tools/bootstrap/measure_campaign.py /absolute/new/abbey-cinder --engine /path/to/godot --area 5 --jobs warrior --levels 45 --seeds 11 --gear cinder
python tools/bootstrap/measure_campaign.py /absolute/new/cinder-control --engine /path/to/godot --area 4 --jobs warrior --levels 45 --seeds 11
```

The default builds use deterministic legal attributes, career skills, previous attempt 32 with the first ordinary gear guarantee consumed, and eight Bronze midpoint items. They are legal synthetic starting builds, **not** a timed acquisition path. During a measured run the normal rewarded route decides every combat hit, item and terminal state; no injected healing, damage, or wave skips are used. Only opted-in real drop improvements count in the separate earned-refit case. Linux native captures stage encounters to inspect threat readability; they do not prove hardware performance, human acceptance or a natural clear.
