# Enemy overhaul resume checkpoint

Owner scope in [DOT_ENEMY_OVERHAUL](DOT_ENEMY_OVERHAUL.md), [plan](ENEMY_OVERHAUL_PLAN.md) and [33 exact IDs](ENEMY_OVERHAUL_STATUS.md). Owner skips Windows. Keep High-detail enemies opt-in and preserve the stock fallback, combat, camera and save contracts. No public release.

PR45 main 5de8ae82795c9afd341a437ce8c110d0b5b72bbf postmerge [Phase 00](https://github.com/rua-den/void-rebirth/actions/runs/52521996230) passed. The first PR46 native run showed an incomplete staged death. Its 45 frames allowed 1.5 s for 1.6–1.8 s clips. The corrected test records 60 frames after death and still requires zero opacity and no final pixel difference.

PR46 head c63af9cf6ef2bdac43a42ed0253e60e4a7f71277. Independent pinned Godot 4.8 V04 71/71 (3234 assertions), six runs across three encounters with 2486 matching ticks per mode and 1980 native staged samples. Technical review found no must-fix. The enlarged diagnostic Warden sword extends beyond the top edge at frame 88 in both modes. Gameplay-scale views show the full sword.

Earlier unpushed patches were unavailable on resume. Codex rig and presentation workers prepared fresh exact-ID paint and contour changes on dressed rigs for 25 profiles. This supersedes historical module counts. A04–08 have 13 checkpoint routes, including split children, both portals and all five final bosses. See compare_enemy_area.py RANK_ROUTES for ticks, targets and phases.

Check main, open PR, head and Actions before resuming. Require independent review, QA and native visual evidence on the final candidate, then merge and verify postmerge CI. Only after all 33 are on verified main, run one consolidated 1080p stock/enhanced ABBA campaign, dense wave and boss at 1× and 4×. Report software separately. Windows NOT_RUN by owner request.

PR46 merged to 25d9ed6ab7a3e6f559975322143d34fb59b1cf4f with identical tree. Native 15/15, bootstrap 4/4, independent technical and art GO. Postmerge run 52558652579. Next branch work/enemy-roster, owned by Codex until reviewed integration. No other active writer. Recheck the head and logs before any retry.
