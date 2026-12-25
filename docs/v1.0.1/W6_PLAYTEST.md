# Cinder Steppe · Area 04

Clear Quarry Colossus, reach level 30 and choose a Rank I profession. Select Cinder Steppe in World. The third area's existing clear remains valid. Look for the Coal Warden at wave 10 and Ember Khan at 21. Cinderforged Plate and Ashguard Greaves are weighted drops, not guaranteed first-clear items.

[Godot cast lineup](../visual/reviews/w6/cinder-lineup.png) from left to right at 1.8 scale shows Splitter, its child, Cinder Bomber, Ash Caller, Coal Warden and Ember Khan. This is a posed Godot fixture on Linux llvmpipe. The game reuses articulated skeletons with new joint attachments. The R01 experiment remains optional.

[Opening measurements](W6_OPENINGS.csv) from the W6 integration worktree, before final review. Godot 4.8, 20 fresh rewarded profiles, unspent attributes and skill points, starter weapon. Each profession played seeds 11 and 23 at levels 30 and 40. Each reached the 2,400-tick cutoff with 13–17 kills credited to player attack events. A short opening cannot prove late-wave or boss balance. Reproduce using tests/measure/V101_RANK/measure_campaign.gd in isolated GUT with CAMPAIGN_AREA=4 and CAMPAIGN_JOB, CAMPAIGN_LEVEL and CAMPAIGN_SEED set from each row. The fixture checks the live run area after selection.

## Revalidation and repeatable checks

The [ten native runtime views](../visual/reviews/w6/runtime/README.md) show the real picker, ordinary fight, Coal Warden and both Ember Khan phases at 720p and 1080p. They are staged rendering checks, not measurements of standalone progression.

For a real route and a measurable endpoint, install the pinned tools as in the bootstrap guide and run:

```sh
python tools/bootstrap/measure_campaign.py artifacts/cinder-endpoints --area 4
```

The default is 20 independent GUT invocations: all five professions × entry/upper levels 30/40 × seeds 11/23. Each begins with a guarded, freshly prepared save and validates the actual selected area, rank, class and weapon, usable skill loadout, normal kill payouts and terminal outcome. No wave warp or damage injection occurs after entry. A death must retry the same wave under a fresh attempt; a clear must mark the live Area 04 world. Individual JSON/JUnit, command logs and summary CSV distinguish raw XP in hundredths, paid kills, *all* enemy deaths, equipment admitted and boss duration. Prepared lawful equipment and prior XP are **not** proof of how long it takes a new player to acquire them.

Additional contrasts: `--levels 35 --jobs warrior --seeds 11` exercises a mixed Tier I/II mid-band build; `--area 3 --jobs warrior --levels 30 --seeds 11` exercises the unpromoted Quarry comparator. Use a fresh output path each time. Windows iGPU, real controls and public release are not qualified by these checks. Final candidate, complete results and independent gate status are recorded on [PR #14](https://github.com/rua-den/void-rebirth/pull/14); an opening or a partial draft is not a balance or merge verdict.

### Why the original Ember stats needed a second pass

The short opening results above never reached the boss. Natural runs on the **pre-tuning product** at `b314b98bb4c74d3fc5b078061b6a81b76f395ea2` showed the following. Seconds are simulated time at 60 ticks/s, measured from activation of the boss driver through conquest. Historical baseline profiles had a fresh attempt counter; the repeatable probe now uses 32 standardized previous attempts and an already-consumed first ordinary offer. This changes RNG keys, so use the new final matrix for current numbers.

| Baseline prepared build | Seed | Observed result |
|---|---:|---|
| Area 03, Base Lv30, Tier I sword/armor | 11 | Cleared Quarry, 18.27 s boss. Existing Area 03 tuning was not changed. |
| Area 04, Rank I Lv30 Warrior, same equipment | 11 | Died on wave 12 after 150 paid kills, earning five Tier II drops. Same-wave retry opened a fresh attempt. |
| Area 04, Lv35 Warrior, mixed Tier I / II | 11 | Cleared, 22.98 s boss; minimum HP 49%. |
| Area 04, Lv40 Warrior / Archer / Assassin, Tier II Bronze | 11 | Cleared; boss times 21.57 / 21.73 / 26.25 s respectively. |
| Area 04, Lv40 Wizard / Brawler, Tier II Bronze | 23 | Cleared; boss times 11.32 / 21.17 s respectively. |

The mid-band fight was far below the 90–120 s reference, not merely a fast end-band character. The legal eight-slot fixtures are not recorded acquisition histories. An uncleared area does **not** offer Farm mode: ordinary conquest attempts can drop equipment before a first clear.

To test that recovery route directly, run `python tools/bootstrap/measure_campaign_refit.py artifacts/cinder-earned-refit --seed 11`. After an actual entry loss, it equips only eligible, newly earned Tier II drops, reopens the profile, checks the exact equipped instance IDs and starts from the saved failed wave. A better outcome is measured, not assumed; it reports an already-clear or no-legal-drop ending explicitly. Compare both attempts in `refit.json`.


[Seven Wave 21 tuning pilots](W6_BOSS_PILOTS.csv) staged the boss frontier, then stepped the real rewarded game without altering HP, applying damage, refilling health or skipping the fight. The 16,000 HP / 125 PATK control lasted 23.05 s, close to the 22.98 s organic mid-band result. A 64,000 HP boss with unchanged PATK killed the Warrior at 63.92 s; 64,000 / 100 resulted in a short 87.78 s clear. At **72,000 HP / 100 PATK** the same mixed Warrior cleared in 98.65 s and reached 18% HP, with 23 charges and 20 storms. Upper-band Wizard and Assassin with the same boss cleared in 46.90 s and 121.45 s respectively. These results justify changing Ember only rather than retuning all classes, earlier areas, loot or gear. They are **staged comparisons**, not full 21-wave outcomes or a guarantee that every loadout falls within 90–120 seconds. See the final PR evidence for independently measured, organic play on the accepted SHA.


The 72,000 / 100 candidate then **failed** an organic test the staged fights could not cover. The normalized Lv35 Warrior (seed 11, attempt 33) entered Wave 21 from Wave 20 rather than starting with full HP, reached phase II, and died 82.70 s into the boss. The route paid 436 kills, 1,425.30 XP and 15 equipment pieces without a duplicate; the retry check passed, but that is not a passing mid-band fight. The next boss-only check retains HP and phases and lowers P ATK to 90: against the prepared Warrior's 119 P DEF a direct charge falls from 61 to 43 damage. A normal attack, Storm and each burn already dealt the shared one-damage minimum against this particular defense.

With **72,000 HP / P ATK 90**, the [matched organic replay](W6_MIDBAND_COMPARISON.json) cleared Wave 21 in **5,869 boss ticks / 97.82 s** (30,300 total ticks). The Warrior entered the fight at **1,154 / 1,771 HP**, reached **9% minimum HP** during the run and finished at Lv36 after the earned reward. Direct charges dealt 22 × 43 and the burning wake 110 × 1; total charge/wake damage was 1,056. The run recorded 437 paid kills, +1,545.30 XP, 16 admitted items and zero duplicate receipts. This full-route comparison selected the final Area 04 boss row. It is a measured representative build, not all classes or all seeds; exact candidate matrix and gate evidence belong with PR #14.
