# Enemy overhaul status

Updated 2026-12-29 19:24 ICT. Main `f48a1c506f63567ed2a3e449e3d15dd6989ec52b` (PR #44). Exact reviewed candidate `2bb93e398a1474041b1c335af4c58e5dafeae215` tree `d818001d2d5c7ff15ce62826aaa7c7976b0be1ba`; merge has no tree diff. Required premerge [Phase00 4/4](https://github.com/rua-den/void-rebirth/actions/runs/52517843982) and [native visual 5/5](https://github.com/rua-den/void-rebirth/actions/runs/52517834103) SUCCESS; [postmerge Phase00](https://github.com/rua-den/void-rebirth/actions/runs/52519587240) IN_PROGRESS. No dedicated benchmark run.

## Authoritative 33-profile checklist

State definitions: MERGED means exact reviewed visual/functional native evidence, not physical performance or default promotion. MODULE_READY means isolated actual Godot tests only; no product integration or visual approval. INTEGRATION_WIP means combined local test, not remote candidate. PLANNED means no completed module.

| Exact profile | State | Evidence / next |
|---|---|---|
| grunt | MERGED / rechecked | PR43; #44 exact native stock/enh unchanged |
| swarmer | MERGED / rechecked | PR43; #44 exact native stock/enh unchanged |
| brute | MERGED | #44 f48a1c50 |
| spitter | INTEGRATION_WIP | 6,246 module checks; actual A02 W3 golden |
| shieldbearer | INTEGRATION_WIP | 5,966 module checks; actual A03 W6 golden |
| hollow_warden | MODULE_READY | 32,250 isolated checks incl enrage |
| mire_matron | MODULE_READY | 29,388 isolated checks incl 100/60/25 phase source |
| quarry_colossus | MODULE_READY | 16,908 isolated checks incl wall/exposed |
| splitter | MODULE_READY | 2,652 checks; natural child source proof pending |
| splitter_child | MODULE_READY | 2,640 checks; exact independent profile |
| totem | MODULE_READY | 3,204 checks; stationary shrine |
| charger | MODULE_READY | 2,928 checks |
| caster | MODULE_READY | 2,478 checks |
| phaser | MODULE_READY | 2,376 checks |
| cinder_bomber | PLANNED | Explicit rank/frontier profile |
| ash_caller | PLANNED | Explicit rank/frontier profile |
| coal_warden | PLANNED | Exact miniboss |
| ember_khan | PLANNED | All source-defined phases/attachments |
| bell_ringer | PLANNED | Explicit rank/frontier profile |
| undertow | PLANNED | Explicit rank/frontier profile |
| drowned_prior | PLANNED | Exact miniboss |
| abbess_of_tides | PLANNED | All source-defined phases/attachments |
| riveter | PLANNED | Explicit rank/frontier profile |
| vent_keeper | PLANNED | Explicit rank/frontier profile |
| turret | PLANNED | Stationary barrel/tripod |
| iron_bailiff | PLANNED | Exact miniboss |
| gearwright | PLANNED | All source-defined phases/attachments |
| briar_hart | PLANNED | Exact miniboss |
| weeping_stag | PLANNED | All source-defined phases/attachments |
| rift_keeper | PLANNED | Natural lesson_rift threshold |
| lesson_rift | PLANNED | Exact stationary portal |
| herald_of_the_void | PLANNED | Natural encounter_rift phase |
| encounter_rift | PLANNED | Exact stationary portal |

## Batch 1 completed – Brute

[PR44](https://github.com/rua-den/void-rebirth/pull/44) reviewed head and CI above. Independent QA 225/225, 32,837 assertions; actual W29 T1871/35 receipts, all start/ticks/final match prior main. 1,351 independent preferences/CLI/lifecycle tests on byte-identical product tree. Corrected native 5/5: 282 verified raw 1080p images; stock 1800/1800 ROI and existing Grunt/Swarmer enhanced 1200/1200 exact before/after; 548/600 Brute regions change as intended, unrelated rank/splitter_child controls exact; sampled both facings at actual scale .664601743. Native actual 81 frame contact/death-onset T610–690 60/15 fps, 690 presentation steps one per sim tick, 6,389 actor steps per mode. Previous stale V04 oracle and contact frame-clock flaw repaired without product change. Corrected full V04 69/69, 2,829 assertions. Independent visual/technical review GO; no open must-fix. User received authentic T650 juxtaposition and .25x clip. Source art, player, all combat/reward/save/export/default unchanged. Physical GPU NOT_RUN.

## Batch 2 – Spitter and Shieldbearer

Branch `work/enemy-overhaul-spitter-shieldbearer` from verified merge `f48a1c50`. Isolated module+UID patches, exact previous rig tests above. Presentation developer sole integration writer; rebase tested WIP from review head on new main. Real legal Area02 Lv18 W3 seed11 ends T640/5 receipts, Spitter natural start422/release452/hit470/death513; clip T403–572. Area03 Lv29 W6 ends T871/10 receipts, Shieldbearer start803/release-hit823/death840; clip T784–870. Local full stock/enhanced wave cmp exact in both routes, current combined V04 70/70, 3,009 assertions. Native/independent exact published candidate NOT_RUN. No new branch push before OC confirms tested candidate; no merge before required CI review. W29 previous target/control exact proof remains required. Explicit ability to select these profiles, unaffected sibling paint restoration, distinct legal encounters.

## Future batch prep

Rig developer owns immutable isolated patches for Warden/Matron/Colossus and remaining base profiles. Exact 19-profile rank/frontier module plan is explicit ID→registered art signature/palette/phase, not family alias; no shared writer. Each profile still needs real native/encounter exact-head independent review. Complete all 33 before single consolidated performance ABBA. Avoid per-batch timings.

## UI / wearable backlog (not blocking)

Independent Max UI advisor reviewed actual PR43 Settings and Pack 1080p. EN/VI High-detail copy fixed to supported enemies in PR44; remains independent of New animations and default OFF. Tier I boots are tiny toe marks, cuffs barely visible: refine socket/atlas art only, not global scale (v101_w2_wearable_visuals.gd). Try-on already leaves equipped slot unmodified; improve preview slot mark/localized stat copy (pack_popup.gd). Confirm Gloves/Slingshot clipping in movement, NOT_RUN: keep intentional far-cuff masking, verify both facing/720p/1080p menu→Pack→arena, equip/swap/remove/reload. Rings/necklaces icon-only by contract. No wearable implementation under enemy scope.
