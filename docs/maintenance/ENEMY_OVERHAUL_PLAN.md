# Enemy overhaul execution plan

Owner authorization: 2026-12-29 18:51 ICT, [DOT_ENEMY_OVERHAUL.md](DOT_ENEMY_OVERHAUL.md). Base main `3c9107a84c88956bf02f78deeb91f588c9878821` (handoff `d595d6066819d0513aae9180074c7068345cb58e` is an ancestor; PR #43 already merged). No public release, default promotion, or unrelated feature work.

## Workflow

- OC owns integration, exact SHA review gate and merge. Five concurrently active role workers maximum under REVIEW_HANDOFF; enemy art/animation advisor, rig developer, presentation developer, independent native QA, independent reviewer. Wearable/UI advisor is a separate queued read-only lane. No overlapping writes. Separate isolated checkouts and disposable saves. First branch `work/enemy-overhaul-brute` retires only after reviewed integration/recovery check. Future batches start from updated verified main.
- Inventory exact runtime IDs from registry, RankArt, FrontierArt, spawn data and boss phases. Initial advisor inventory: 33 exact IDs (8 base + 17 rank + 8 frontier), eight areas/final bosses, five minibosses. This is provisional until the actual ID/encounter matrix is recorded. Include summons, rifts, rank variants and `splitter_child` as a distinct target.
- Order: verify shipped Grunt E and Swarmer, implement Brute first, Spitter, Shieldbearer, Hollow Warden, Mire Matron, Quarry Colossus, then remaining discovered roster by rig and encounter. Reuse articulated stock rigs and existing visual assets; precise profile approval only, never infer rank/child equivalence. Maintain identity, readability, both facing directions, gait/plant, depth, overlap, winding up, strike, hurt, death, HP anchor, flash, fade, boss phase.
- Feature `High-detail enemies` remains off by default, exact profile selection, restore stock/selected style and fallback safely; EN/VI persisted preference remains. No change to camera, hitboxes, gameplay clock, spawn/rewards, player, saves, exports, or source image. Keep weapon/item UI findings in backlog; no wearable implementation under this scope.
- Brute module and UID owned by rig developer; presentation developer owns exact selector and the probe/compare changes, archive former Brute control and add explicit Brute target, substitute unaffected control including splitter_child checks. OC serializes branch integration and docs. QA/reviewer are read-only on product.

## Acceptance per batch

Pinned engine: `python tools/bootstrap/setup.py --engine`. Real 1920x1080 Godot raw stock/enhanced framebuffer at matching camera/ticks, normal and 0.25x motion clips, both facings and actual gameplay scale. Archive exact head evidence. W29 seed11 Base Sword Lv29 STR/VIT: T1217 camera 0.6646017, 1871 ticks, 35 earned receipts, exact actor/event/reward replay; add actual encounters for other profiles and phases. Rig regressions, exact-target/unrelated controls, live toggle/off restoration, save/prefs, no leaks on repeated toggle, native error logs. Independent tester PASS and independent reviewer no must-fix on same head, required CI green, then main merge and postmerge CI. Any fix invalidates prior evidence. Three failed fix rounds block that slice; proceed other independent work. No dedicated timing per enemy/PR.

## Final gate

After all inventory entries have reviewed/merged coverage, pin final main. Run one consolidated stock/enhanced ABBA qualification at real 1080p, 1x/4x, dense waves and bosses, capture outside timed loop; match tick/density/dying cohorts and report p50/p95/p99/max, hitch thresholds, draws/nodes/texture memory/deferred steps. Separate software renderer from real RTX A1000/Iris Xe; hardware unavailable = NOT_RUN. No fabricated benchmark or release approval. Keep opt-in. Report overall visual, technical and performance gates separately.
