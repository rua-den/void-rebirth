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

## Authoritative runtime roster (source inventory checked 2026-12-29)

Two read-only source reviews agree: 17 ordinary wave IDs, eight final bosses, five minibosses, plus three distinct spawned/passive IDs = 33. Each exact ID is an independent acceptance row, including variants sharing art rigs. All rows remain pending requalification until evidence is recorded, not implied by a base-family pass.

| Area | Exact profile IDs | Legal encounters / phase coverage |
|---|---|---|
| A01 | grunt, swarmer, brute, hollow_warden | W29 actual seed11 W29 Grunt/Swarmer/Brute; W30 Warden |
| A02 | spitter, mire_matron | Spitter wave; Matron 100/60/25%, spitter escorts/fan |
| A03 | shieldbearer, quarry_colossus | Shieldbearer wave; Colossus 100/50/20%, wall/exposed phase |
| A04 | splitter, splitter_child, cinder_bomber, ash_caller, coal_warden, ember_khan | Natural splitter death child, W8 bomber, W12 caller, W10 mini, W21 Khan 100/60% charge/storm/adds |
| A05 | totem, bell_ringer, undertow, drowned_prior, abbess_of_tides | W8 ringer, W12 undertow, W10 mini, Abbess 100/55%, Bell Toll/totems/wave |
| A06 | charger, riveter, vent_keeper, turret, iron_bailiff, gearwright | W8 riveter, W12 keeper, W14 turret, W10 mini, Gearwright 100/60% turret/charger/overheat |
| A07 | caster, briar_hart, weeping_stag | W10 mini, W21 Stag 100/60/30%, caster/fan/Lament/shelter |
| A08 | phaser, rift_keeper, lesson_rift, herald_of_the_void, encounter_rift | W10 Keeper below 50% HP creates lesson_rift and phaser; W21 Herald 100/65/30%, encounter_rift at 65% and summons phaser/caster |

Use tests/unit/V04, V101_LOOP_ARCHETYPES, V101_LOOP_AREAS; tests/integration/V101_LOOP_BOSSES, V101_LOOP_AREA_RUNTIME, V101_W6_COMBAT, W7/W8/W10/W13_W14_COMBAT; tests/scenarios/V101_LOOP_AREA_VIEW. Verify natural introductions/thresholds and source-defined phase triggers in the actual runtime. Stationary actors may mark locomotion N/A with source justification but require idle/telegraph/hurt/death and attachment checks. Isolated views are additional visual evidence, not legal encounter proof.

Additional reviewer gates: central exact selector must cover both EnemyView switching and EnemyLayer refresh (R01Motion.IDS and current grunt/swarmer-only toggle are not sufficient); keep exact old selection on OFF. Avoid appending/removing EnemyPart nodes after rig.parts() cache, verify HP anchor from actual silhouette bounds, zero stale painters/orphan delta across repeat toggle/free, no fallback to family aliases. Archive the old Brute region hashes/controls and use an untouched control explicitly.

## Art direction by profile (advisor; subject to native review)

- **A01:** Grunt E retains its mounted body; check grey value separation and visible feet at native scale. Swarmer keep magenta eye/leading wing clear; avoid further halo. Brute broad fists and chest plate, single selective highlight, preserve silhouette and arm-to-rib air. Warden tall cape/shoulder silhouette.
- **A02:** Spitter rear bile gland distinct from aimed snout; Matron low humped mound versus gland and eye-to-muzzle.
- **A03:** Shieldbearer visible forward shield and dark rear maul; Quarry chest-block crack, preserve hidden scaffold and exposed phase.
- **A04:** Splitter paired hot nodes and charcoal spurs, child tiny distinct spurs (not Swarmer); bomber back fuse/charge, caller hood/triple ember, Coal small crown/fins, Khan crown/vents.
- **A05:** Totem stationary fork/orb; Ringer held bell/clapper; Undertow crest/tail swirl; Prior mitre/side bell; Abbess longer coral/veil tips and small central bell.
- **A06:** Charger copper ram wedge, Riveter slug tool/visor, Vent Keeper pistons/mint vent, turret tripod/directional barrel, Bailiff hard hat/vent edge, Gearwright pistons/three chest slots.
- **A07:** Caster rune separate from eye, Hart narrow crown/low build, Stag broad antlers/tall cape.
- **A08:** Phaser three trailing shards, Keeper head arch above shield, Herald jagged shoulder fan/head rune, lesson_rift small quiet arch vs larger encounter_rift inner shard.

These are visual cues, not new mechanics or mandatory geometry changes. Preserve actual registered sockets, pixel scale and per-role color families. Do not add indiscriminate rims. Inspect first at actual gameplay scale; prior PR43 archived native frames were reviewed, not a new current-head visual pass.

## Integration batching update (2026-12-29)
Brute was isolated and merged after full gates. Subsequent logical slices may group independently prepared modules (Spitter + Shieldbearer next, bosses and their legitimate encounters, then source-related rank/frontier groups), as long as each exact ID receives its own coverage and final merge is on the exact reviewed tree. Pure module prep may occur in separate isolated worktrees while prior CI runs; no concurrent shared-path writers or remote branch races. Use reusable data-driven proof for authentic area/wave and per-profile checks. No performance until the entire roster is merged. Preserve old baseline ROI comparisons and file provenance, not just current-head controls.

## Batch 4

Codex rig and presentation workers prepared separate commits. The integration branch work/enemy-roster covers all remaining profiles together because they use a shared dressed-rig renderer. Verify individual IDs on 15 staged pages, 13 real area-wave routes and all legacy regressions. Retain unsupported-ID controls and independent review on the same SHA.
