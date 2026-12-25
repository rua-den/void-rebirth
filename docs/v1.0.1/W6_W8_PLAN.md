# Rank I campaign · Waves 6–8

Planning baseline `main` at `1e181c175dfd118b5b434f0b22c4f352bff97e12` (W5, #13). This is the recovery and delivery plan. Its publication does not claim any wave has shipped.

The owner requested three sequential implementation, test, independent review and merge cycles. Deliver one complete destination at a time. [D80](DECISIONS.md) puts Area 04 first. The new campaign request continues through Areas 05 and 06 before adding weapon families or capstones. Preserve the single rewarded route, training isolation, prior characters, existing skill access, W1 timing and stock actor default. The optional R01 atlas stays optional. Public release, reset and branch deletion are outside this task.

## Where to verify each delivered wave

The approved sequence ends at Rust Labyrinth. The three older-area opt-in minibosses discussed under roster accounting are **not** included in this campaign.

| Wave | Reviewed head / integrated main | Independent natural endpoints | Reproduction and evidence |
|---|---|---|---|
| W6 · Cinder | `a907fa80` / `475ae51e` | 9 clears, 11 defeats; Lv35 mixed Warrior cleared the boss in 97.82 s. | [PR #14](https://github.com/rua-den/void-rebirth/pull/14), [reviewed CI](https://github.com/rua-den/void-rebirth/actions/runs/51798578472), [post-merge CI](https://github.com/rua-den/void-rebirth/actions/runs/51800991911), [playtest](W6_PLAYTEST.md), [native gallery](../visual/reviews/w6/runtime/README.md) |
| W7 · Abbey | `a51c6537` / `81352ef7` | 9 clears, 11 defeats; Lv45 mixed Warrior cleared the boss in 127.20 s. A Lv50 Assassin recovered with three actual earned items and a saved wave-21 retry. | [PR #15](https://github.com/rua-den/void-rebirth/pull/15), [reviewed CI](https://github.com/rua-den/void-rebirth/actions/runs/51805933770), [post-merge CI](https://github.com/rua-den/void-rebirth/actions/runs/51808753449), [playtest](W7_PLAYTEST.md), [native gallery](../visual/reviews/w7/runtime/README.md) |
| W8 · Rust | See the exact-head gate and post-merge evidence in the Rust integration PR. | Count only the frozen five careers × two levels × two seeds. Do not count preliminary diagnostics, restarts or comparators as campaign wins. | [Playtest, reproducible cases and verification limits](W8_PLAYTEST.md) |

Ordinary defeats are part of the test matrix. A passing script alone does not imply a cleared area, balanced class parity, human playtest, Windows/iGPU validation or release.

## Save progress first

1. Coordinator pushes this document before implementation and records its remote SHA. Use a coordinator-owned integration branch per wave, starting at the current verified main tip including this plan. Retain each branch through review, merge and recovery checks.
2. At every working slice and before a context handoff, push the allowlisted source, tests and corresponding documentation to the wave branch. A partial snapshot is a draft. In its commit body record wave, base, completed paths, unfinished work, known failures, test commands and evidence location. Exclude editor output, local saves, credentials and caches. Fetch back and compare the remote tree. Never force a ref or label a local commit as backed up.
3. Resume by fetching main and the active PR head. Inspect merged PRs and CI for each wave in order, then read the last checkpoint, compare the actual diff and resume the earliest unfinished gate. Reuse outstanding work. Recheck any changed base. Advance only after the previous main merge is verified.
4. Record exact candidate, review, test results, merge SHA and post-merge workflow run with the PR. A new candidate needs fresh independent checks. A failing main check stops the next wave for repair.

## Playable scope

Use the eight existing area IDs and populate only through the current wave. Each new destination requires Rank I, the preceding boss clear and the stated level. Previously cleared maps remain selectable. Each has 20 ordinary waves, one named miniboss at wave 10, boss at 21, cap 14 and the existing farm and boss challenge rules. A miniboss replaces one scheduled large enemy, has a distinct silhouette and attack tell, pays one large kill and grants no area clear, boss bounty or promotion. Never inject it into the farm loop.

| Wave and area | Entry | Main pressure | Wave 10 | Wave 21 | Equipment |
|---|---|---|---|---|---|
| W6 · Cinder Steppe · `area_04` | Lv.30 + Quarry Colossus | Control crowds and leave burning ground | Coal Warden · `coal_warden` | Ember Khan · `ember_khan` | T2, favor fire-resistant-looking heavy armor with existing defensive stats |
| W7 · Drowned Abbey · `area_05` | Lv.40 + Ember Khan | Break healing formations and dodge tide lines | Drowned Prior · `drowned_prior` | Abbess of Tides · `abbess_of_tides` | T2, favor magic defense |
| W8 · Rust Labyrinth · `area_06` | Lv.50 + Abbess of Tides | Evade charges and punish exposed machines | Iron Bailiff · `iron_bailiff` | Gearwright · `gearwright` | T2 waves 1–9, T3 from 10 including boss, favor physical offense |

The following are implementation proposals within the approved features. Use [World and loot](continuous-loop/WORLD_AND_LOOT.md) §§1–5 for baseline stats, XP, currency and timing. The two-phase request folds late abilities into phase II instead of a third HP gate. Introduce one threat at a time before combining them. Replace slots in existing group budgets for new variants. Keep previously approved Area 03 tuning. Measure the jump to Area 04 before adopting the draft multipliers.

### W6 · Cinder Steppe

- `splitter` chases and bites. After death wait 20 ticks, then create two `splitter_child` at ±16 units with area Swarmer stats and XP. No recursion or elite promotion. Honor the 60-tick cap grace. Pending children block premature completion and are cancelled on teardown.
- `cinder_bomber` commits to a warned point-blank blast that can be escaped. `ash_caller` stands back and calls a bounded reinforcement group. Give summons no repeatable loot or recursive summon rights. Coal Warden alternates a marked ash strike with a reinforcement call.
- Ember Khan opens with a warned line charge and a 150-tick burning wake. At 60% summon three Splitters once, accelerate charges and add the four marked Ember Storm impacts. Keep the boss-add reward exclusion through descendants.
- Render ash plains, charred ridges and ember rain. Separate decorative sparks from danger circles. Show the T2 defensive target in the picker and deliver it through the real drop pool.

### W7 · Drowned Abbey

- `totem` is stationary, ineligible for elites and visible through a 120-unit ring. Every 120 ticks heal living allies in range by 4% of maximum HP, bosses by 2%, clamped. Give it target priority within the ring. `bell_ringer` emits a delayed radial strike. `undertow` sends a slowing water line. Drowned Prior guards a Totem with alternating bells.
- Abbess starts with tide orbs and calls two Totems at Bell Toll. At 55% add the 50-tick warned Tidal Wave and faster orb cadence. Bound Totem count and test for healing stalemates.
- Render flooded tile lanes, bell reflections and water crests. Keep healing rings visually distinct from hostile lines. Verify the magic-defense target against the W6 pool.

### W8 · Rust Labyrinth

- `charger` locks a line for 45 ticks, stops at first contact and suffers 40 ticks of recovery on a miss. `riveter` fires a staggered physical burst. `vent_keeper` marks delayed steam vents. A stationary `turret` also appears in ordinary formations so players learn its pattern before the boss. Iron Bailiff chains a vent mark into a charge.
- Gearwright deploys bounded turret pairs. At 60% call two Chargers once and begin Overheat. A 60-tick vent warning precedes the strike and 150 ticks of Exposed with +30% incoming damage and no attacks. Clean up summons and pending hits at encounter end.
- Render iron lanes, steam vents and gear shadows. Route all damaging hazards through simulation. Verify tier transition, physical target weights and no accidental Area 07 unlock.

**Roster accounting.** Five prior ordinary roles plus ten new ordinary roles reach 15 if all ten appear independently and play differently. Count neither children nor skins. The three campaign waves bring six final bosses and three new minibosses. The earlier six-miniboss beta target still needs three counterparts for the old maps. Preserve frozen Area 01 and prior campaign seeds by offering these as separate opt-in wave-10 rematches in the existing route after W8, with no extra first-clear payout. Track them separately and do not claim six until verified.

## Delivery lanes

Freeze the exact file list before each dispatch. One writer per path. Give each Sol developer a separate worktree at the pinned wave base. Follow [reuse rules](REUSE_ARCHITECTURE_LOCK.md) and [handoff](../REVIEW_HANDOFF.md).

| Owner | Paths and responsibilities |
|---|---|
| Sol A · world and progression | `game/content/areas/`, `game/content/world/`, area unlocks, save validation, tier schedule and wave composition. Own the world tests. |
| Sol B · combat | `game/content/definitions/enemy_archetype_content.gd`, `area_boss_content.gd`, conquest boss driver, spawning and shared simulation primitives. Own deterministic encounter tests. |
| Sol C · loot | `game/content/items/`, `game/domain/rewards/`, item tiers, target farming, currency, first-clear receipts and reward tests. |
| Coordinator | Own `game/presentation/`, picker, themes, silhouettes, HUD, effects, Godot renders and view tests. Own shared contracts, integration wiring, suite manifest, documentation, git checkpoints and PRs. Resolve shared DTO or host ownership explicitly before edits. Assign independent tester and reviewer after development. |

AreaCatalog supplies IDs, tiers, gates, cap and rosters to AreaRunContent. EnemyArchetypeContent and AreaBossContent build the definitions consumed by the existing director and battle host. Simulation owns hit, healing, timing, summons, phase changes and death order. Views consume projected events only. Reuse the existing elite stream and random affixes, capped at two live elites. Exclude minibosses, boss adds, children and Totems. Preserve draw order in Areas 01–03.

Use existing equipment families, legal slots and stat whitelists for distinct named area drops. Show actual favored gear in the picker. Persist equip, inventory and stash round trips. First clear uses the existing idempotent entitlement path, including the guaranteed Silver tier item and proposed gold/cogs of 1500/300, 2000/400 and 3000/600. Verify existing skill point policy before extending it. Do not introduce a new wallet, book economy or reset. Validate old saves and reject impossible progress without destroying the original.

## Required evidence for each wave

- Validate catalog order, locked future rows, wrong rank, one level short, missing prior clear, both gate completion orders, selection, live entry, death, retry, save/reload, earlier-map return, boss challenge and farm. Ensure wave 10 spawns its miniboss exactly once and wave 21 alone clears.
- Assert seeded replay, elite caps and exclusions, warning geometry on start, hits inside only, phase threshold once even on a large hit, no post-death damage, no lost children, no duplicate payouts. Exercise full inventory, repeat kills, tier boundaries, target weights and old-save compatibility.
- W6 test ticks 19/20 and child cap grace, bomber escape, caller limits and burn expiry. W7 test healing boundaries, dead allies, targeting, capped summons and line dodge. W8 test first contact, miss recovery, turret caps, Overheat recovery and waves 9/10 drops.
- Run the real rewarded runtime in isolated profiles for all five professions at entry and upper band with seeds 11 and 23. Record wave reached, survival, kill rate, boss time, earned equipment and XP. Include full clears and failure paths. Verify progression is achievable before tuning by recorded comparisons. Short openings alone cannot establish balance.
- Capture Godot picker, ordinary encounter, miniboss and both boss phases at 1280×720 and 1920×1080. Inspect contrast, clipping, crowded warnings, nameplates, fallback and cleanup. Distinguish software-rendered evidence from physical Windows iGPU qualification.
- Register new GUT suites, run focused checks and full pinned Godot bootstrap via `python tools/bootstrap/check.py` or all four CI shards. Check `git diff --check`, dependency and growth rules. Keep prior regression coverage. Update superseded roster expectations with explicit new and reserved cases.
- Record actual exit codes, counts, evidence and unrun checks. Require independent tester PASS and reviewer with no unresolved must-fix on the same SHA, then green PR automation. Merge that exact head, compare the main tree and verify post-merge CI before opening the next wave. A failing check returns to its owner for correction and a new checkpoint.
