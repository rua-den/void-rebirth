# Enemy overhaul status

Historical snapshot. Batch 1 checkpoint recorded 2026-12-29 19:24 ICT. Latest status update 19:37 ICT: main `5de8ae82795c9afd341a437ce8c110d0b5b72bbf`, PR45 merged exact reviewed head `b330ce7cb2d647fa03b360b783198e0eb7117ef6` tree `1e7b10fea6f6989f7d882b39d75d69d6797b2bb5`, no tree diff. Batch1 postmerge CI now 4/4 PASS. 5/33 reviewed/merged, all remaining source modules prepared; native/real encounters still required.

Historical batch1: Main `f48a1c506f63567ed2a3e449e3d15dd6989ec52b` (PR #44). Exact reviewed candidate `2bb93e398a1474041b1c335af4c58e5dafeae215` tree `d818001d2d5c7ff15ce62826aaa7c7976b0be1ba`; merge has no tree diff. Required premerge [Phase00 4/4](https://github.com/rua-den/void-rebirth/actions/runs/52517843982) and [native visual 5/5](https://github.com/rua-den/void-rebirth/actions/runs/52517834103) SUCCESS; [postmerge Phase00](https://github.com/rua-den/void-rebirth/actions/runs/52519587240) IN_PROGRESS. No dedicated benchmark run.

## Current checkpoint

PR46 merged at 25d9ed6ab7a3e6f559975322143d34fb59b1cf4f with the reviewed tree from c63af9cf6ef2bdac43a42ed0253e60e4a7f71277. [Native 15/15](https://github.com/rua-den/void-rebirth/actions/runs/52556798491), [bootstrap 4/4](https://github.com/rua-den/void-rebirth/actions/runs/52556811203), [postmerge](https://github.com/rua-den/void-rebirth/actions/runs/52558652579). Independent QA, visual and code review passed. 8/33 merged. The 25 candidates on work/enemy-roster use one explicit profile table and reversible geometry on dressed rigs. The isolated runs checked 6030 part restorations each on headless and native Godot 4.8. V04 development run passed 71 tests and 4150 assertions. Awaiting exact-head QA and review.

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
| splitter | INTEGRATION_WIP | Area-wave 4-14, 4-21 |
| splitter_child | INTEGRATION_WIP | Area-wave 4-14, 4-21 |
| totem | INTEGRATION_WIP | Area-wave 5-14, 5-21 |
| charger | INTEGRATION_WIP | Area-wave 6-14, 6-21 |
| caster | INTEGRATION_WIP | Area-wave 7-10, 7-21, 8-21 |
| phaser | INTEGRATION_WIP | Area-wave 8-10, 8-21 |
| cinder_bomber | INTEGRATION_WIP | Area-wave 4-14 |
| ash_caller | INTEGRATION_WIP | Area-wave 4-14 |
| coal_warden | INTEGRATION_WIP | Area-wave 4-10 |
| ember_khan | INTEGRATION_WIP | Area-wave 4-21 |
| bell_ringer | INTEGRATION_WIP | Area-wave 5-14 |
| undertow | INTEGRATION_WIP | Area-wave 5-14 |
| drowned_prior | INTEGRATION_WIP | Area-wave 5-10 |
| abbess_of_tides | INTEGRATION_WIP | Area-wave 5-21 |
| riveter | INTEGRATION_WIP | Area-wave 6-14 |
| vent_keeper | INTEGRATION_WIP | Area-wave 6-14 |
| turret | INTEGRATION_WIP | Area-wave 6-14, 6-21 |
| iron_bailiff | INTEGRATION_WIP | Area-wave 6-10 |
| gearwright | INTEGRATION_WIP | Area-wave 6-21 |
| briar_hart | INTEGRATION_WIP | Area-wave 7-10 |
| weeping_stag | INTEGRATION_WIP | Area-wave 7-21 |
| rift_keeper | INTEGRATION_WIP | Area-wave 8-10 |
| lesson_rift | INTEGRATION_WIP | Area-wave 8-10 |
| herald_of_the_void | INTEGRATION_WIP | Area-wave 8-21 |
| encounter_rift | INTEGRATION_WIP | Area-wave 8-21 |

## Batch 1 completed – Brute

[PR44](https://github.com/rua-den/void-rebirth/pull/44) reviewed head and CI above. Independent QA 225/225, 32,837 assertions; actual W29 T1871/35 receipts, all start/ticks/final match prior main. 1,351 independent preferences/CLI/lifecycle tests on byte-identical product tree. Corrected native 5/5: 282 verified raw 1080p images; stock 1800/1800 ROI and existing Grunt/Swarmer enhanced 1200/1200 exact before/after; 548/600 Brute regions change as intended, unrelated rank/splitter_child controls exact; sampled both facings at actual scale .664601743. Native actual 81 frame contact/death-onset T610–690 60/15 fps, 690 presentation steps one per sim tick, 6,389 actor steps per mode. Previous stale V04 oracle and contact frame-clock flaw repaired without product change. Corrected full V04 69/69, 2,829 assertions. Independent visual/technical review GO; no open must-fix. User received authentic T650 juxtaposition and .25x clip. Source art, player, all combat/reward/save/export/default unchanged. Physical GPU NOT_RUN.

## Batch 2 completed – Spitter and Shieldbearer

Branch `work/enemy-overhaul-spitter-shieldbearer` from verified merge `f48a1c50`. Isolated module+UID patches, exact previous rig tests above. Presentation developer sole integration writer; rebase tested WIP from review head on new main. Real legal Area02 Lv18 W3 seed11 ends T640/5 receipts, Spitter natural start422/release452/hit470/death513; clip T403–572. Area03 Lv29 W6 ends T871/10 receipts, Shieldbearer start803/release-hit823/death840; clip T784–870. Local full stock/enhanced wave cmp exact in both routes, current combined V04 70/70, 3,009 assertions. Published candidate verified and merged (see latest batch 2 acceptance below). W29 previous target/control exact proof retained. Explicit ability to select these profiles, unaffected sibling paint restoration, distinct legal encounters.

## Future batch prep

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
