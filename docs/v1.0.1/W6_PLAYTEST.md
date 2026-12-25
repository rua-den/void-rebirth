# Cinder Steppe · Area 04

Clear Quarry Colossus, reach level 30 and choose a Rank I profession. Select Cinder Steppe in World. The third area's existing clear remains valid. Look for the Coal Warden at wave 10 and Ember Khan at 21. Cinderforged Plate and Ashguard Greaves are weighted drops, not guaranteed first-clear items.

[Godot cast lineup](../visual/reviews/w6/cinder-lineup.png) from left to right at 1.8 scale shows Splitter, its child, Cinder Bomber, Ash Caller, Coal Warden and Ember Khan. This is a posed Godot fixture on Linux llvmpipe. The game reuses articulated skeletons with new joint attachments. The R01 experiment remains optional.

[Opening measurements](W6_OPENINGS.csv) from the W6 integration worktree, before final review. Godot 4.8, 20 fresh rewarded profiles, unspent attributes and skill points, starter weapon. Each profession played seeds 11 and 23 at levels 30 and 40. Each reached the 2,400-tick cutoff with 13–17 kills credited to player attack events. A short opening cannot prove late-wave or boss balance. Reproduce using tests/measure/V101_RANK/measure_campaign.gd in isolated GUT with CAMPAIGN_AREA=4 and CAMPAIGN_JOB, CAMPAIGN_LEVEL and CAMPAIGN_SEED set from each row. The fixture checks the live run area after selection.
