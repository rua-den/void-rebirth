# Production art and integration roadmap — V0.9 owner revision

**Current status — 2026-12-15:** V0.9 reverse merge is superseded by owner-approved V1 Foundation on main `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`, [CI](https://github.com/rua-den/void-rebirth/actions/runs/49465088821) PASS. Architecture/development GO, public release HOLD. Live player adoption and existing gear/enemy/UI base integrated. Do not restart lab merge or V0.9 cosmetic cycle. [Current roadmap](../ROADMAP.md) and [acceptance ledger](../MVP_ACCEPTANCE.md) separate release qualification from next features. Gear/UI polish, enemy/boss/environment art and design-only evolution/Smith remain candidates for separately approved slices on main. Version names/order beyond Foundation are proposals. Sections below retain historical decisions/evidence, not active assignments.

**Current target V0.9: synchronize main into the lab, fix verified integration/combat defects, then qualify a reverse merge. Do not start or declare V1.0 on the lab branch.** Owner explicitly revised the previous V2 staging plan on 2026-12-14. Historical roadmap and reviews remain in Git history.

## Current checkpoint

- Branch `feature/production-character-lab`, pre-sync player/weapon review `5208ce9aa7bf1e8c896a52ee3efdd2e16edb1b02`. V0.8.1 technical PASS and 41 audition entries: 26 PASS, 15 nits, no blocking visual FAIL. This is a technical/art baseline, not owner-approved production release.
- Main baseline `029915647a2eb513ce675f76816e5087f088eeca`; two-parent merge `e676bc1761a4658e7403b4f67c4d64c401c08c3b`. All main changes and all lab additions retained without file-level conflict. Main not modified.
- V0.9 preserves the live main player rig, combat/session, enemy scenes, environment, UI, audio, FX and saves. The locked player and custom weapons remain audition modules until an explicit, tested live adapter migration; merging their source does not equip them in gameplay. Do not confuse visual prototypes with new playable classes.
- Source-review fixes and regression tests: [candidate report](reviews/integration-v09/CANDIDATE.md). [Milo handoff](MILO_HANDOFF.md) is the active assignment.

## Release sequence (supersedes previous version order)

| Version / gate | Work | Exit |
|---|---|---|
| V0.9 synchronization and stabilization (lab branch) | Merge main; preserve existing rules and working presentation; check normal combat for Warrior/Mage, 1x/2x/4x, pause/retry/leave, rewards/equip/save, wave 30/enrage/farm. Fix reproducible bugs, no speculative balance or new mechanics. | Exact-SHA independent tests/review, baseline comparison, no open must-fix. Confirm final main HEAD is included; repeat affected checks if it advances. |
| V0.9 reverse merge | Owner approves verified candidate and reverse merge. Reconcile any newer main work; normal launch/regression on final integration SHA. | Candidate lands on main without losing any commits. No force push. |
| V1.0 baseline | Only after successful reverse merge and verification. Record the release baseline on main; no premature version tag. | Owner release acceptance. Windows/performance and other unrun criteria remain explicit. |
| V1.x onward (main) | Develop approved slices directly on main as owner requests. Weapon art registry/polish, player adapter adoption, normal enemy art/motion, Hollow Warden art/motion. Keep combat and presentation separate. | Small reviewable steps, repeatable regression and owner art decisions. |
| V2 target | Integrated first-area presentation kit, reusable player/gear/enemy/boss assets and live combat visuals. | Normal-launch and matched-tick combat parity, complete owner approvals and native target-device tests. |

## Preserved foundation and deferred art work

V0.8.1 [character design](CHARACTER_BASE_LOCK.md) and [motion rate seam](MOTION_SPEED_CONTRACT.md): original 15 bones / 17 mounts / 39 clips + 2 drills, near-black palette and bare rounded feet. Keep these stable unless a reproducible criterion fails. New equipment fits existing mounts; item speed gameplay and five class mechanics are not implemented by the audition library. Three existing [merged weapon findings](reviews/equipment-v081/merged-weapons/INDEPENDENT_REVIEW.md) (bow string, scythe carry, gauntlet overlap) remain item-art work, not a combat rebalance.

Main supplies four existing enemy scenes and source definitions (Grunt, Swarmer, Brute, Hollow Warden), with five basic actions and Warden enrage. Use those, not duplicate rigs. Preserve actual encounter mechanics and existing 30-wave/farm rules; art work must not grant new attacks, spawns, stats, damage or timing. V2 remains a first-area presentation goal, not a promise of all content or five playable classes.

Follow [canonical review workflow](../REVIEW_HANDOFF.md), [V15 integration spec](features/V15-integration.md), and [F00 verification](../verification/F00-bootstrap.md). Any gameplay change requires actual defect evidence and a matching acceptance rule. Owner controls reverse merge and release naming. Do not treat previous PASS or a static merge as current engine proof.

## V0.9 follow-up — live player adoption

The owner authorized live character adoption after Milo's exercised Linux combat PASS on e23571e. The new adapter candidate uses the locked body in normal ArenaView and rendered ClassPreview while preserving the authoritative combat. See [live integration candidate](reviews/integration-v09-character/CANDIDATE.md). This supersedes the earlier statement that the new body is audition-only for this candidate; custom weapons and additional classes remain preview-only. Same-SHA runtime, parity, owner acceptance and any final reverse merge are still pending. V1.0 remains after main merge only.

## V0.9.2 — bounded polish before owner merge decision

V0.9.1 live player integration and presentation fixes passed Milo's exercised Linux review (709/709 tests and eight byte-identical combat traces). See [V0.9.1 review](reviews/integration-v091/INDEPENDENT_REVIEW.md). Remaining P2 dark-floor readability and P3 no-op HUD processing are the only V0.9.2 code scope, per owner request. See [V0.9.2 candidate](reviews/integration-v092/CANDIDATE.md) and [active handoff](MILO_HANDOFF.md). New runtime review pending; no main merge or V1.0 declaration. New playable classes, weapon/enemy/boss redesign and map overhaul remain outside this slice.

## V0.9.3 — isolated arena readability experiment

V0.9.2 [independent review](reviews/integration-v092/INDEPENDENT_REVIEW.md) confirms 709/709 candidate tests, eight identical traces, HUD P3 closed and continuous earned Warden/Farm coverage. P2 remains partial, especially the 720p Warden fit. Follow Milo's proposed ground-only A/B: [V0.9.3 candidate](reviews/integration-v093/CANDIDATE.md). Menu card changes are separate and deferred; character lock, combat and boss fit remain unchanged. New independent verification, Windows/performance and owner acceptance pending; no main merge.

## V0.9.4 — owner direction: character only; environment at V2

The V0.9.3 floor wash passed sampled silhouette readability and 711/711 tests but altered stone depth. The owner explicitly defers all environment/map art work to V2. Preserve the [floor A/B evidence](reviews/integration-v093/INDEPENDENT_REVIEW.md); revert the experimental floor/test files to the verified V0.9.2 originals for V1.0. Do not tune the wash to 0.45 on this branch.

The owner authorizes 5–10% thicker character strokes and rim, not a redesign. [V0.9.4 candidate](reviews/integration-v094/CANDIDATE.md): +7.5% shared body strokes and +10% live outline, same head/hand radius, colors, rounded bare contact envelope, animation, bones, mounts, gear, camera and combat. The updated [character lock](CHARACTER_BASE_LOCK.md) is a candidate pending native review/owner acceptance. Test in actual gameplay, menu, HUD and current equipment/weapon labs. No further cosmetic scope without owner direction. V2 includes environment overhaul with floor materials/contrast, enemies, boss and gear art; prior wash experiment is research, not a locked map design. No merge or V1.0 declaration before owner decision.

## V1 source release candidate — freeze art, qualify package

[V0.9.4 independent review](reviews/integration-v094/INDEPENDENT_REVIEW.md) passed 709/709 Linux tests, eight exact traces, lean silhouette, foot/mount and sampled live/lab visual gates. Keep the V0.9.4 body and V0.9.2 original floor as the release-candidate baseline; stop additional cosmetic changes. Warden 720p and unselected-card contrast are documented V2 work. Owner art acceptance still pending.

The next narrow step is the [Windows x64 export and target-device gate](reviews/integration-v094/WINDOWS_RC.md). Packaging implementation is separate from game source. The reproducible local build uses a pinned template and staged runtime allowlist; actual export, Windows executable, target FPS/audio remain NOT_RUN until verified. A source candidate is not a shipping V1 release. Main remains unchanged; owner approval required before merge and final-SHA build/test/tag.

## V0.9.5 — owner-reported runtime defects

Owner's Windows playtest overrides the previous candidate's release readiness: severe load-dependent slowdown, six logged FX polygon errors, and visible enemy deaths preceding player strike animation. [V0.9.5 candidate](reviews/integration-v095/CANDIDATE.md) adds a bounded presentation contact seam, reduced live cosmetic budget, HUD/animation work reduction and periodic frame-time telemetry. Full HD and authoritative combat, character body and floor remain unchanged. No FPS claim without native measurements; independent engine/visual/parity checks and owner hardware acceptance are pending. Previous Win64 RC must be rebuilt after verification. [Active handoff](MILO_HANDOFF.md). No merge/tag before owner approval.

## V0.9.6 — owner native performance remains blocking

Owner Windows [V0.9.5 log](reviews/integration-v095/windows/godot.log) establishes a severe Full HD throughput problem (approximately 14.62 FPS at 4x, last sample resized; no device PASS). [V0.9.6 candidate](reviews/integration-v096/CANDIDATE.md) caches existing static environment painter output without changing its art, removes closed inventory allocation, instruments step pipeline/render monitor costs, and adds F5 logging to [docs/playtests/latest.log](../playtests/README.md). Author has not run Godot. Native cache A/B, source parity, actual combat animation, owner performance retest and release-package qualification remain mandatory. V1 blocked; no merge/tag. Environment redesign stays V2.

## V0.9.6 — owner experience improved; freeze scope for final review

[Owner playtest](reviews/integration-v096/OWNER_PLAYTEST.md) records Mage 4x 58.22 weighted FPS over 144.22s at a reported 1860x1046 window, ~239.92 steps/s and no logged renderer errors. Owner reports both classes feel acceptable; the latest log only establishes Mage combat. Native 1080p sustained/late-wave, Warrior, release-package and independent technical acceptance remain separate. The owner explicitly defers UI/UX polish. Freeze source/art scope and seek one final Milo verdict, not another cosmetic iteration. Keep performance and correctness blockers reviewable, document residuals and owner decision, no main merge or tag before approval.

## V0.9.7 — reversible equipment AA

Owner approved a bounded live-equipment AA trial after V0.9.6 canonical PASS. [Candidate](reviews/integration-v097/CANDIDATE.md), baseline `037ed3ab9d3c710bee3b2eb789eee935a1216b61`. No redesign or global renderer change. Native visual/pacing and exact-source review pending. Revert the single commit if needed; retain V2 art/UI scope and the device acceptance gate.

## V0.9.8 — bounded live player ink

Owner authorizes correcting player outline clarity relative to enemies after V0.9.7. [Candidate](reviews/integration-v098/CANDIDATE.md): live-only rim, gear ink and short bevels; locked body fill and polygons untouched. Native visual and pacing acceptance pending; reversible without history rewrite. No UI/map/enemy redesign or release declaration. See active handoff.
