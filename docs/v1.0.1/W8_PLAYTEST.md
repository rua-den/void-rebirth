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
