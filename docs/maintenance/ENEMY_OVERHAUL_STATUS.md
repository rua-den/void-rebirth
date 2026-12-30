# Enemy overhaul status

## Current checkpoint

All **33/33** exact profiles have shipped to the game on main at `199b1c4bf49ed2937c8cef350557b268cc4bda22`. High-detail enemies now defaults on. The old settings writer stored false even for unrelated edits, so the upgrade resets this option once. Subsequent opt-outs persist in enemy_clarity_v2. FPS qualification is deferred by owner request. The underlying rigs, spawn identities, clocks and combat remain unchanged. Read the [handoff](ENEMY_OVERHAUL_HANDOFF.md) for performance and limitations. Earlier batch notes below the table are historical.

- [PR46](https://github.com/rua-den/void-rebirth/pull/46) merged at 25d9ed6ab7a3e6f559975322143d34fb59b1cf4f with the reviewed tree from c63af9cf6ef2bdac43a42ed0253e60e4a7f71277. [Native 15/15](https://github.com/rua-den/void-rebirth/actions/runs/52556798491), [bootstrap 4/4](https://github.com/rua-den/void-rebirth/actions/runs/52556811203), [postmerge 4/4](https://github.com/rua-den/void-rebirth/actions/runs/52558652579).
- [PR47](https://github.com/rua-den/void-rebirth/pull/47) merged the reviewed tree from c5ef03ea2a093cff6312ea57f02e0b29d4afc3b5. [Native 41/41](https://github.com/rua-den/void-rebirth/actions/runs/52559254552) after one dependency timeout retry, [bootstrap 4/4](https://github.com/rua-den/void-rebirth/actions/runs/52559264664), [postmerge](https://github.com/rua-den/void-rebirth/actions/runs/52565040097). Codex QA passed V04, V10 and V14 (165 tests, 5602 assertions) plus 28 paired-mode runs. Technical and visual reviewers found no must-fix issues.
- 15 staged pages covered all 25 additions with 16500 matching samples across two directions and two scales. The 13 rank routes matched through 24383 ticks and 167 reward receipts per mode. W29 separately matched T1871 and 35 receipts. A05 W14 verifies Totem healing T280, death T296 and Bell Ringer attack start T897. Portals are checked on appearance. Rank route oracles are in `tools/visual/compare_enemy_area.py`.

## Authoritative 33-profile checklist

State definitions: MERGED means exact reviewed visual/functional native evidence, not physical performance or default promotion. MODULE_READY means isolated actual Godot tests only; no product integration or visual approval. INTEGRATION_WIP means combined local test, not remote candidate. PLANNED means no completed module.

| Exact profile | State | Evidence / next |
|---|---|---|
| grunt | MERGED / rechecked | PR43; #44 exact native stock/enh unchanged |
| swarmer | MERGED / rechecked | PR43; #44 exact native stock/enh unchanged |
| brute | MERGED | #44 f48a1c50 |
| spitter | MERGED | PR45; actual A02 W3 golden |
| shieldbearer | MERGED | PR45; actual A03 W6 golden |
| hollow_warden | MERGED | PR46, phase and paired native encounter verified |
| mire_matron | MERGED | PR46, phase and paired native encounter verified |
| quarry_colossus | MERGED | PR46, phase and paired native encounter verified |
| splitter | MERGED | PR47, Area-wave 4-14, 4-21 |
| splitter_child | MERGED | PR47, Area-wave 4-14, 4-21 |
| totem | MERGED | PR47, Area-wave 5-14, 5-21 |
| charger | MERGED | PR47, Area-wave 6-14, 6-21 |
| caster | MERGED | PR47, Area-wave 7-10, 7-21, 8-21 |
| phaser | MERGED | PR47, Area-wave 8-10, 8-21 |
| cinder_bomber | MERGED | PR47, Area-wave 4-14 |
| ash_caller | MERGED | PR47, Area-wave 4-14 |
| coal_warden | MERGED | PR47, Area-wave 4-10 |
| ember_khan | MERGED | PR47, Area-wave 4-21 |
| bell_ringer | MERGED | PR47, Area-wave 5-14 |
| undertow | MERGED | PR47, Area-wave 5-14 |
| drowned_prior | MERGED | PR47, Area-wave 5-10 |
| abbess_of_tides | MERGED | PR47, Area-wave 5-21 |
| riveter | MERGED | PR47, Area-wave 6-14 |
| vent_keeper | MERGED | PR47, Area-wave 6-14 |
| turret | MERGED | PR47, Area-wave 6-14, 6-21 |
| iron_bailiff | MERGED | PR47, Area-wave 6-10 |
| gearwright | MERGED | PR47, Area-wave 6-21 |
| briar_hart | MERGED | PR47, Area-wave 7-10 |
| weeping_stag | MERGED | PR47, Area-wave 7-21 |
| rift_keeper | MERGED | PR47, Area-wave 8-10 |
| lesson_rift | MERGED | PR47, Area-wave 8-10 |
| herald_of_the_void | MERGED | PR47, Area-wave 8-21 |
| encounter_rift | MERGED | PR47, Area-wave 8-21 |

## Batch 1 completed – Brute

[PR44](https://github.com/rua-den/void-rebirth/pull/44) reviewed head and CI above. Independent QA 225/225, 32,837 assertions; actual W29 T1871/35 receipts, all start/ticks/final match prior main. 1,351 independent preferences/CLI/lifecycle tests on byte-identical product tree. Corrected native 5/5: 282 verified raw 1080p images; stock 1800/1800 ROI and existing Grunt/Swarmer enhanced 1200/1200 exact before/after; 548/600 Brute regions change as intended, unrelated rank/splitter_child controls exact; sampled both facings at actual scale .664601743. Native actual 81 frame contact/death-onset T610–690 60/15 fps, 690 presentation steps one per sim tick, 6,389 actor steps per mode. Previous stale V04 oracle and contact frame-clock flaw repaired without product change. Corrected full V04 69/69, 2,829 assertions. Independent visual/technical review GO; no open must-fix. User received authentic T650 juxtaposition and .25x clip. Source art, player, all combat/reward/save/export/default unchanged. Physical GPU NOT_RUN.

## Batch 2 completed – Spitter and Shieldbearer

Branch `work/enemy-overhaul-spitter-shieldbearer` from verified merge `f48a1c50`. Isolated module+UID patches, exact previous rig tests above. Presentation developer sole integration writer; rebase tested WIP from review head on new main. Real legal Area02 Lv18 W3 seed11 ends T640/5 receipts, Spitter natural start422/release452/hit470/death513; clip T403–572. Area03 Lv29 W6 ends T871/10 receipts, Shieldbearer start803/release-hit823/death840; clip T784–870. Local full stock/enhanced wave cmp exact in both routes, current combined V04 70/70, 3,009 assertions. Published candidate verified and merged (see latest batch 2 acceptance below). W29 previous target/control exact proof retained. Explicit ability to select these profiles, unaffected sibling paint restoration, distinct legal encounters.

## Historical batch preparation

Rig developer owns immutable isolated patches for Warden/Matron/Colossus and remaining base profiles. Exact 19-profile rank/frontier module prepared and tested as an explicit ID→registered art signature/palette/phase (not family alias): 19 IDs, 93 actual source attachment signatures, 136,713/136,713 module checks, SHA256 ba2ab8ff791867f1bb1ec50a761cba417a98f46307b37e6fd76ea30fe33159f4. All 13 module patches backed up and no unreviewed product integration. Each profile still needs real native/encounter exact-head independent review. Complete all 33 before single consolidated performance ABBA. Avoid per-batch timings.

## UI / wearable backlog (not blocking)

Independent Max UI advisor reviewed actual PR43 Settings and Pack 1080p. EN/VI High-detail copy fixed to supported enemies in PR44; remains independent of New animations and default OFF. Tier I boots are tiny toe marks, cuffs barely visible: refine socket/atlas art only, not global scale (v101_w2_wearable_visuals.gd). Try-on already leaves equipped slot unmodified; improve preview slot mark/localized stat copy (pack_popup.gd). Confirm Gloves/Slingshot clipping in movement, NOT_RUN: keep intentional far-cuff masking, verify both facing/720p/1080p menu→Pack→arena, equip/swap/remove/reload. Rings/necklaces icon-only by contract. No wearable implementation under enemy scope.

## Batch 2 acceptance, 19:37 ICT

[PR45](https://github.com/rua-den/void-rebirth/pull/45) merged 5de8ae82; [native](https://github.com/rua-den/void-rebirth/actions/runs/52520201765) 8/8 PASS, [bootstrap](https://github.com/rua-den/void-rebirth/actions/runs/52520228926) 4/4 PASS exact synthetic same tree. Independent QA 234/234, 8,932 assertions; 2,183 preference/lifecycle, exact previous W29 and A02/A03 traces and authored events. Independent host raw A02 340 frames, A03 174 raw PNGs; synchronized actual motion 170 and 87 frames at 60/15fps with 572 and 870 clock steps. Prior three profiles and unrelated rank controls unchanged. Optional supplementary A03 local repro in progress at acceptance; independent hosted actual route proof PASS. Art/QA/Reviewer GO, no must-fix. User received actual staged comparison and two native .25x clips. Postmerge bootstrap pending confirmation.

## Batch 3 – Warden / Matron / Colossus

New branch `work/enemy-overhaul-base-bosses` from 5de8ae82. Presentation developer owns exact shared selector and proof paths; inactive rig module owner provided immutable separate modules; no other remote writers. Local V04 71/71, 3,234 assertions. Source-based legitimate typed saves and actual normal gameplay, no damage/HP injection:
- A01 W30 Lv10 Base Sword 50% STR clear T404, Warden natural enrage T284, four summoned Swarmers and six scheduled Grunts.
- A02 W21 Lv18 Base Sword 0% STR/full earned VIT clear T953, Matron phase2 T473/2736HP (+4 Spitters), phase3 T713/1095HP, actual triple lob warnings301/601, five-lob warning841 impact886 five offsets.
- A03 W21 Lv29 Base Sword 50% STR clear T1129, Colossus phase2 T589/4591HP (+2 shields), phase3 T889/1829HP; normal slam warnings362/722 impacts422/782 radius110, late warning1021 impact1081 radius140, 289 real exposed frames.
PR46 paired and synchronized proofs passed. The current checkpoint supersedes this historical batch plan.

Batch 4 scope: splitter + child, totem, charger, caster, phaser; 19 exact rank/frontier group with individually validated legitimate encounters and boss phase/summon transitions. Must account for each row before final single consolidated benchmark.
