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
