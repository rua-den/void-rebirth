# VOID REBIRTH — V1 foundation independent merge handoff

**Completed development handoff (2026-12-15):** Reviewed head `9db15bcda3f9fb00d18f476b4228f308c2ba70eb` merged at `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158` with identical tree; [CI](https://github.com/rua-den/void-rebirth/actions/runs/49465088821) PASS. Architecture/development GO; public release HOLD. Original review procedure/pins below are historical. See [acceptance ledger](../MVP_ACCEPTANCE.md), [roadmap](../ROADMAP.md) and [Milo QA](../visual/MILO_HANDOFF.md) for remaining qualification. No new broad refactor requested.

## Assignment

Act as an independent senior Godot 4 engineer and release reviewer, not the implementation agent. Owner wants to finish V1 as a stable, extensible game foundation and move on to actual game features. Do not restart broad refactoring, visual redesign, atlas production or new gameplay work. Review PR #1 and decide **MERGE GO / HOLD** independently. Report **V1.0 public release GO / HOLD** separately. A merge into development main is not a release tag or an assertion that the device/performance gate passed. Owner approval is required for actual merge/tag/delete; this task authorizes review only.

Milo owns physical Windows iGPU qualification. Owner reports their RTX A1000 laptop is playable, but the latest objective log is below the original 60 FPS target at 4x. Do not interpret owner playability as explicit acceptance of a revised performance floor. Do not make dedicated GPU a minimum requirement or substitute a CPU-rendered VM for an iGPU.

## Pin exact revisions before reviewing

Repository: `rua-den/void-rebirth`
Branch: `refactor/v1-foundation-hardening`
PR: https://github.com/rua-den/void-rebirth/pull/1 (draft, mergeable=true, clean when this handoff was prepared; not merged).

| Role | Exact SHA |
|---|---|
| Current main / PR base | `029915647a2eb513ce675f76816e5087f088eeca` |
| Pre-hardening baseline / frozen atlas RC branch | `40379bdf2a51bb21e9d7c88fd1d7bf83fb51710f` |
| Earlier audited atlas runtime | `1299fb06839ee5fb5b07dafd175c8822ce04c40c` |
| Last source-changing foundation candidate | `a3d4bd11083b39981659344ec44c5169793d9475` |
| Owner log commit | `0474a7e39254deb5a967a3378d93f6e3f041c819` |
| Reviewed evidence HEAD before this handoff | `0021088553c51baf56047982f802475f5e5c0dd3` |
| CI synthetic merge for evidence HEAD | `7bdbba9450319f091fd823f6221d9012a3c5ab8e` |

Re-fetch main, branch, PR, checks and reviews. The handoff commit itself is docs-only. If newer runtime changes appear, stop relying on the above runtime pin and audit the new delta. Evidence-only follow-ups after `a3d4bd1` were checked: only docs/logs/QA evidence changed, no shipping code.

## Required reading and review scope

- [AGENTS.md](../../AGENTS.md), [architecture](../ARCHITECTURE.md), [foundation review and approved hardening plan](V1_FOUNDATION_REVIEW.md), [review procedure](../REVIEW_HANDOFF.md).
- [Original RC handoff](../visual/SOL_V1_HANDOFF.md), [atlas runtime review](../visual/reviews/atlas-runtime-rc/REVIEW.md), [Milo independent PR review](https://github.com/rua-den/void-rebirth/pull/1#pullrequestreview-6342800439), [implementation follow-up](https://github.com/rua-den/void-rebirth/pull/1#issuecomment-7721029759), [CI defect fix](https://github.com/rua-den/void-rebirth/pull/1#issuecomment-7721078996).
- [Owner playtest log](../playtests/latest.log), [latest software VM review and raw CSV evidence](../visual/reviews/v1-foundation-vm-farm/REVIEW.md).
- Use complete recursive Git tree comparison, not a truncated GitHub compare file list. Before this handoff, main -> evidence HEAD was 141 commits ahead, 0 behind; 846 changed blob paths (609 docs, 129 game, 55 tools, 26 tests, 17 assets, 10 other). Most inherited material is art-lab work/evidence, including MP4s and QA ZIPs. Pre-hardening -> runtime candidate is a bounded 8-commit, 75-file diff, with zero changes under game/domain/ or game/persistence/. Review both the bounded implementation and the full integration scope; do not approve the entire inherited history just because the PR merges cleanly.
- Check the actual runtime allowlist and export preset, promoted runtime rig/UIDs, moved motion JSON, absence of lab imports, asset/package size and accidental saves, build binaries, caches, generated artifacts or obsolete runtime files. Evidence files may remain on the development branch; distinguish repository hygiene from the distributable. Recommend direct merge vs a minimal clean integration if there is a material reason. Do not create another branch or rebuild history just for cosmetic neatness.

## Implemented hardening (not a promise of full future feature independence)

| Commit | Change |
|---|---|
| `fce0cea` | Narrow ControllerTargetQuery; attempt-scoped injectable player source |
| `61ef6d1` | CombatVisualProjection and scoped presentation bridge |
| `2349346` | Promote locked rig/motion out of production_lab; preserve JSON blobs and script UIDs; exclude lab in packager |
| `d839c3a` | Explicit V1 roster mapping; desktop input and lifecycle seam |
| `8928322` | Extract performance sampler and add static dependency guard |
| `c881dff` | Start/Retry abort cleanup, invalid source factory and recovery tests |
| `657460e` | Real scripted attack/query invalidation tests; default controller speed/observer parity; named-class guard |
| `a3d4bd1` | Fix double retirement of the exact already-closed spawn scope during terminal intermission; retain strict SpawnService validation; focused regression |

Milo's P1/P2 review follow-up is implemented. A first follow-up CI failed F15 because forced terminal death during intermission produced repeated scope retirement errors. The fix was not to ignore errors; it was to recognize the exact previously retired scope with no active successor. Keep this scenario in regression. Domain combat formulas, persistence schema, stock rendering default, locked motion data and intended simulation cadence were not changed. Manual WASD/touch, new skill rules, general renderer factory, new classes/maps/items and comprehensive mobile lifecycle remain future feature work. Tick observation is still retained; do not claim frame-only rendering or a solved performance bottleneck.

## Existing evidence to verify independently

### CI

- [Runtime candidate CI](https://github.com/rua-den/void-rebirth/actions/runs/49446370421): success on `a3d4bd1` synthetic merge `c281cb9930e0b52a6d38ca2921187909d3498e61`; no file delta from candidate.
- [Evidence HEAD CI](https://github.com/rua-den/void-rebirth/actions/runs/49457480928): success. Actual job 152246026084 reports `automation_verdict=PASS, exit_code=0, feature_verdict=BLOCKED`. Compared synthetic merge to exact HEAD: zero changed files. Artifact 16842225293, reported ZIP SHA-256 `271daf61ffff73509aac478ee9c89ee1efedc7ed419b3b073aa2c7c74bf898a3`. Latest raw artifact was not independently unpacked by the implementation reviewer; inspect result.json, JUnit and logs for exact test counts and failures/skips. Prior green CI must not cover a newer runtime tree.
- Existing runner: `python tools/bootstrap/setup.py --engine` then `python tools/bootstrap/check.py` (pinned Godot 4.7.2 / GUT 9.7.1). Check actual suite manifest, negative controls, import, smoke, architecture guard and release-policy tests. Use exact clean checkout. Preserve logs.
- New F15 parity exercises real Warrior/Mage attacks, rewards, terminal/save state with observer off/on and 1x/2x/4x. This is intra-candidate parity; **cross-revision deterministic trace equivalence against pre-hardening RC is not yet independently established**. Reuse existing fixtures to compare identical seed, starting profile, commands and authoritative ticks on baseline vs candidate. Do not treat forced-fault scenarios that intentionally fixed bugs as required byte-identical behavior. Compare normal path events, HP/position/cooldown/target, rejections, wave, loot, EXP, save; explicitly report any intentional or unexplained differences. Do not invent a new feature or redesign to obtain the comparison.

### Owner physical RTX log (independent arithmetic recheck)

Godot 4.7 editor (not pinned 4.7.2 EXE), GL Compatibility, RTX A1000 Laptop GPU, driver 596.72, 1920x1080. Warrior Farm wave 20, 4x, 48 windows: 472.70 s, 21,383 frames, 45.236 FPS, 112,945 reported steps / 238.936 steps/s, 2,151 intervals >33 ms (10.06%), per-window P95 24.73–99.29 ms, maximum 201.48 ms. 47 complete windows alone: 45.31 FPS. Pipeline frame-weighted mean 9.164 ms, peak 158.932 ms; draw calls mean 1,784, peak 3,406. HUD rebuilds zero, cumulative contact fallback 79; texture monitor stable near 107 MB after startup. No script errors in this log, focus/quit checkpoints OK; end tick 113044. No evidence of a monotonic leak from these samples alone. 1x only 1.43 seconds, no meaningful sustained 1x result. No Mage lane in this latest log. Log is committed alongside candidate evidence but does not stamp executable/source SHA or all renderer flags; do not describe it as independently verified exact Win64 stock EXE acceptance. No matched baseline/atlas A/B; cannot infer refactor caused the FPS loss from unmatched runs.

### Milo software VM

Actual exported PCK loaded by pinned Linux Godot 4.7.2, llvmpipe CPU renderer, 1920x1080, Warrior Farm 4x, one 45 s repetition each. Source reported `a3d4bd1`; Win64 preview ZIP reported SHA-256 `c0aab25c92cd7818c78f6f693a530962d92297a992546e8551696e6ce27c7f9a`, PCK `7a370569952699eaf38570416e82a7e303d7604fd0d5ffa70e0dff873380e200`. Those binary hashes are report evidence, not an independent re-hash of the actual binaries here. Both lanes audio Dummy; requested vsync off, logs warn changing VSync unsupported. Neither is a native Windows EXE nor an iGPU run.

Recomputed all 566 raw CSV samples. Full stock/Grunt atlas FPS 6.136/6.418; steps/s 122.72/128.365. Common ticks 619–6140, excluding partial boundary frames: 276/275 frames; FPS 6.1373/6.3676 (+3.75%); draw calls 2059.83/1135.68 (-44.87%); P95 196.429/206.158 ms; mean live enemies 7.152/7.156. Fallback deltas 42/43 (full samples). No runtime script errors. Strong draw-call reduction but small FPS change, worse P95, incomplete 240 steps/s. Keep both Grunt and Warrior atlas opt-in until hardware evidence supports a different choice. Do not silently lower resolution, combat accuracy, tick rate, enemy density or quality to manufacture a PASS. Do not assume CPU/GPU attribution from the composite step pipeline metric.

## Decision rules and requested deliverable

1. **Architecture/merge gate:** independently check P0/P1 correctness, successful regression, dependency boundaries, clean integration scope, preserved default behavior, save compatibility, and cross-revision parity. If no unresolved material defect, recommend GO for development main with explicitly listed remaining debt. Do not make future manual/mobile/art features or generalized cleanup new V1 merge requirements. If evidence is missing but not a blocker to development integration, say so and state the risk; if HOLD, identify the smallest actionable change or required proof. If mergeable but not suitable for direct PR merge because of inherited scope, propose the least disruptive alternative.
2. **Release gate:** exact chosen Win64 export/audit and hashes, physical Windows device tests (Milo owns iGPU), both classes and native pacing at 1x/2x/4x, real audio, save/relaunch, owner-approved minimum spec/performance criteria. Latest owner log proves long-run usability, not stable 60 FPS. Original performance target remains unmet. Any explicit owner decision to accept a different target must be documented; do not invent approval. Distinguish merge-to-main from tagging/publishing V1.0.
3. Return in Vietnamese, concise and actionable; English for any repository review document. Start with a table: **architecture GO/HOLD, direct merge GO/HOLD, release GO/HOLD, exact current SHA**. Then P0/P1/P2 findings with file/line and evidence, VERIFIED vs REPORTED vs NOT RUN, smallest remaining action, and the precise SHA/main/PR to merge if owner approves. Cite raw CI/artifact and source links. No percentage estimates or generic future refactor plan.
4. Read-only independent review. Do not change source, merge, tag, delete branches, approve PR on owner's behalf, or promise background execution. If environment cannot run a test, report NOT RUN and the narrowest reproducible command or delegate only the existing physical device gate to Milo.

Prior implementation review's recommendation: freeze architecture changes; stock default, atlas opt-in. The independent reviewer must make their own merge decision, not merely endorse this handoff.
