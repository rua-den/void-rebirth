# Enemy overhaul resume checkpoint

Owner scope in [DOT_ENEMY_OVERHAUL](DOT_ENEMY_OVERHAUL.md), [plan](ENEMY_OVERHAUL_PLAN.md) and [33 exact IDs](ENEMY_OVERHAUL_STATUS.md). Owner skips Windows. High-detail enemies now defaults on by owner request. Preserve the stock fallback, combat, camera and save contracts. No public release.

PR45 main 5de8ae82795c9afd341a437ce8c110d0b5b72bbf postmerge [Phase 00](https://github.com/rua-den/void-rebirth/actions/runs/52521996230) passed. The first PR46 native run showed an incomplete staged death. Its 45 frames allowed 1.5 s for 1.6–1.8 s clips. The corrected test records 60 frames after death and still requires zero opacity and no final pixel difference.

PR46 head c63af9cf6ef2bdac43a42ed0253e60e4a7f71277. Independent pinned Godot 4.8 V04 71/71 (3234 assertions), six runs across three encounters with 2486 matching ticks per mode and 1980 native staged samples. Technical review found no must-fix. The enlarged diagnostic Warden sword extends beyond the top edge at frame 88 in both modes. Gameplay-scale views show the full sword.

Earlier unpushed patches were unavailable on resume. Codex rig and presentation workers prepared fresh exact-ID paint and contour changes on dressed rigs for 25 profiles. This supersedes historical module counts. A04–08 have 13 checkpoint routes, including split children, both portals and all five final bosses. See compare_enemy_area.py RANK_ROUTES for ticks, targets and phases.

PR46 and PR47 are merged. All 33 exact profiles passed independent visual, functional and technical review on the heads in the [ledger](ENEMY_OVERHAUL_STATUS.md). The final game tree is 0c771ea0436b3ce6344b99ce2531bf76f37be2de on main 199b1c4bf49ed2937c8cef350557b268cc4bda22. No implementation batches remain. The owner requested no Windows testing. The owner subsequently approved enabling all 33 by default. Legacy enemy_clarity settings reset once. The menu still saves opt-outs under enemy_clarity_v2.

The enlarged Warden diagnostic can clip the sword tip. Crowds and effects occasionally occlude Riveter and Phaser in both modes. Both issues were reviewed at gameplay scale. CI archives expire, so retain the campaign and clip exports separately.

## Consolidated timing complete

[Main CI passed 4/4](https://github.com/rua-den/void-rebirth/actions/runs/52565040097). One 16-run campaign on this game tree used pinned Godot 4.8 at 1920×1080, Linux Xvfb and llvmpipe. Each set ran stock, enhanced, enhanced, stock. W29 ended at T1400 and Colossus at T1100. No captures during measurement. Both modes were slow on CPU rendering. At 4× enhanced p95 increased in both sets. Performance qualification remains **HOLD**. Windows NOT_RUN by owner request. The campaign predates the default change. No public release.

Pooled matched frames share a 120-tick window, wave and live/dying counts including Grunts across all four runs. The last column reports median texture MiB. Times are milliseconds. Hitch counts use thresholds of 16.7, 33.3 and 50 ms in order. Draw calls and nodes are medians. Deferred steps are summed across sampled frames.

| Set | Mode | Frames | p50 | p95 | p99 | Max | Hitches | Draws | Nodes | Deferred | MiB |
|---|---|---:|---:|---:|---:|---:|---|---:|---:|---:|---:|
| dense-1x | stock | 637 | 219.16 | 442.86 | 705.56 | 1575.37 | 637/637/637 | 285 | 1174 | 609 | 110.8 |
| dense-1x | enhanced | 615 | 222.32 | 427.03 | 613.56 | 1326.03 | 615/615/615 | 307 | 1192 | 506 | 116.8 |
| dense-4x | stock | 441 | 203.81 | 342.44 | 417.02 | 472.41 | 441/441/441 | 282 | 1164 | 6348 | 111.1 |
| dense-4x | enhanced | 459 | 218.91 | 365.24 | 488.7 | 811.01 | 459/459/459 | 302 | 1169 | 6719 | 117.0 |
| colossus-1x | stock | 440 | 189.41 | 330.47 | 433.34 | 721.32 | 440/440/440 | 254 | 841 | 61 | 96.4 |
| colossus-1x | enhanced | 434 | 167.98 | 321.62 | 454.76 | 949.02 | 434/434/434 | 255 | 841 | 30 | 96.4 |
| colossus-4x | stock | 149 | 170.89 | 307.56 | 464.83 | 917.64 | 149/149/149 | 260 | 907 | 933 | 96.4 |
| colossus-4x | enhanced | 157 | 192.79 | 366.44 | 508.19 | 759.72 | 157/157/157 | 259 | 907 | 1068 | 96.4 |

In table order the four sets shared 39, 38, 11 and 9 grouped cohorts. Requiring identical ticks reduced coverage to 33, 25, 12 and 0 respectively. Colossus 4× supports only a grouped comparison. Do not infer hardware performance or repeat the campaign on this revision. No pending roster work.
