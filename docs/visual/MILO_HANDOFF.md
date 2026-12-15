# VOID REBIRTH V0.9.8 — Release QA handoff

## ACTIVE — V1 Foundation native release qualification (2026-12-15)

Foundation main `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158` is merged; [CI](https://github.com/rua-den/void-rebirth/actions/runs/49465088821) PASS. Architecture/development GO; public V1.0 HOLD. Milo owns physical Windows iGPU qualification. Use the [current acceptance ledger](../MVP_ACCEPTANCE.md), not older V0.9 assignments below.

- Pin exact clean foundation export (or separately approved replacement SHA); audit Win64 ZIP/PCK resources and record hashes. Stock default, atlas flags independently opt-in. Previous package hashes are not final release evidence.
- Physical Windows iGPU exact EXE: Warrior and Mage at 1x/2x/4x, 1080p reference and separate 720p readability; steady Farm repeats at least 120 s after warm-up. Record GPU/driver, client size, raw frame intervals, FPS/P95, steps/s, live enemy workload, native audio and save/relaunch. Owner/QA runs RTX lane separately. Software VM is not iGPU.
- Report PASS/FAIL/NOT_RUN per criterion against existing performance target; owner explicitly accepts any revised floor. If optional atlas fails, keep stock and investigate separately. Cross-revision traces and remaining F15/F16 acceptance stay in ledger.

The following older assignments/measurements are historical evidence at their exact source/package; not current release or implementation authorization.

**ACTIVE ASSIGNMENT | 2026-12-14:** Independently review the Windows functional and software-rendered Farm evidence. Recommend the next release gate. This is a review handoff, not permission to change production, merge, tag, or approve release. Older assignments below are retained only as historical protocols.

## Opt-in Grunt atlas pilot — results are in

Owner authorized only one Grunt prototype. Code `8c4d3c3f1732cfb6e2883575ffe39ec866ed17dd` and [review, raw data, Godot video](reviews/grunt-atlas-pilot/REVIEW.md) are on this branch. Baseline remains the default; launch with `-- --grunt-part-atlas` to enable only Grunt, using the original rig and original hit-flash fallback. Frozen ten-Grunt test: 1,861 → 41 draw calls on both software renderers. A single matched mixed 1080p Windows VM Warrior Farm 4× window: 9.92 → 11.94 FPS and 186.78 → 213.40 steps/s; still below nominal 240. Both targeted modes passed 84/84 and the 150-frame pose/anchor traces matched. This is a lab PASS, not a release or physical iGPU performance PASS. No other enemy conversions or default-on changes approved. On actual iGPU next, repeat the same A/B and check visual parity at normal zoom, then decide whether to extend the experiment.

## Art pipeline proposal for owner review

[Scalable 2D art pipeline](SCALABLE_2D_ART_PIPELINE.md) combines the measured VOID tests with Godot 4.7 rendering guidance. Keep the current rig for authoring, test atlas-backed articulated parts on one existing Grunt first, and consider baked full-body frames for that one asset only if the measured bottleneck remains. The plan lists art and combat invariants, same-host A/B and cold-load/peak-wave gates, and separate iGPU/dGPU/software-only evidence. This is a proposal; do not start production conversion or invent a minimum spec.

## Latest independent finding — Windows software profiler complete

See [PERFORMANCE_ROOT_CAUSE](reviews/integration-v098/windows-rc/PERFORMANCE_ROOT_CAUSE.md) and [durable measurements](reviews/integration-v098/windows-rc/root-cause-vm-profiler-metrics.json), CI run `49345146301` at exact package source `0c32a60295c02c640a72317fcd20315882290c39`. Adding ten frozen enemy bodies without bars/FX or simulation raised mean draw calls **263 → 2242** and median frame interval **59.37 → 87.27 ms** at a 1920×1080 client in Windows ANGLE software rendering. Repeat agreed. Exported runtime is unchanged. Detaching the designated scene presentation callbacks in matched 1,600-tick runs preserved the normalized traces and changed mean step time by only ~0.040 ms/tick Warrior and ~0.015 ms/tick Mage; this did not isolate every CPU cost. Cache disabling hurt both frozen and live runs, so keep the cache and ink.

**Next decision for owner review:** Start with a narrowly scoped comparison for one existing Grunt (cached textured articulated parts first, optionally baked frames from the same original rig). Do not implement a general sprite conversion or alter combat cadence, hitboxes or gameplay. Define visual/motion/trace parity and measured timing/draw-call gates before implementation. Physical integrated graphics and RTX A1000 remain separate NOT_RUN gates; software VM failure does not establish an iGPU minimum. Keep V1.0 on HOLD. No implementation, merge or tag was authorized or performed.

## Latest scope correction — ordinary laptops without discrete graphics

The owner challenged treating a GPU-equipped developer laptop as the entire product audience. RTX A1000 is the existing reference performance device, **not an approved minimum hardware specification**. Do not interpret hardware acceleration as requiring a dedicated GPU. A Windows laptop with Intel/AMD integrated graphics and a working graphics driver is a separate target from a CPU-only software renderer such as Microsoft Basic Render Driver. The previous [evidence recheck](reviews/integration-v098/windows-rc/HANDOFF_EVIDENCE_RECHECK.md) remains valid for the measurements, but its exclusion of further low-end investigation is superseded by this clarification.

**Next investigation (read-only QA/profiling; no implementation authorization):**
- Keep the original 1080p RTX A1000 gate. In addition, seek a representative Windows laptop with integrated graphics and no discrete GPU; record actual adapter, CPU, RAM, driver and renderer. Benchmark the same stock Win64 release and representative 1x/2x/4x Farm fixtures, with both classes. If no actual iGPU device is available, report NOT_RUN; do not substitute a software VM and call it iGPU evidence.
- Keep the existing software-rendered FAIL visible. On the available software VM, run a small controlled diagnostic matrix to separate presentation/render cost from simulation/observer cost: same pinned source/PCK, same starting profile, matched 1080p runs, real elapsed time and raw intervals; compare 1x/4x and existing diagnostic switches, including static cache A/B where useful. Optional headless control or diagnostic resolution sweep must be labeled separately, never a replacement for native 1080p qualification. Measure pipeline, draw counts, step throughput, queue/fallbacks, and identify whether hotspots are CPU-side work, rendering or both before proposing a fix. Do not equate software VM performance with physical laptop performance.
- Propose a practical minimum-spec/quality matrix for owner approval, distinguishing integrated GPU, dedicated GPU and true software fallback. No minimum GPU model, FPS floor, alternative quality tier, or requirement for fully CPU-only rendering has yet been approved. No unsupported compatibility claim.
- Preserve combat rules, authoritative simulation cadence, enemy density, character art and the existing 1080p gate. No new quality setting, reduced resolution or cap as a shipping workaround without explicit owner approval. Report measured narrow optimization opportunities only.

Return a short report with raw measurements, limitations, recommended minimum-spec criteria and prioritized fixes if supported by evidence. V0.9.8 remains the candidate; release HOLD. No source changes, main merge or tag.

## Active performance investigation — establish root cause before changing renderer

The owner specifically requested root-cause isolation before deciding whether sprites should replace any procedural rendering. Do not start sprite conversion or a broad refactor. The following source inspection and raw-data reanalysis at `e26c63ff94b6e6ec6c864628e4bc0373e4d8504c` establish priorities, not measured subsystem attribution.

### Evidence already established

From the existing Windows software Farm CSV files, ink ON only, grouped by sampled live enemy count (not controlled matched poses; dying actors, effects, wave and timing may covary):

| Class | Live enemies | Frames | Mean draw calls | Mean nodes | Mean frame ms | Mean step-pipeline ms |
|---|---|---:|---:|---:|---:|---:|
| Warrior | 0–2 | 76 | 773 | 470 | 106.54 | 13.38 |
| Warrior | 3–6 | 69 | 1467 | 589 | 124.52 | 35.61 |
| Warrior | 7–10 | 246 | 2553 | 775 | 176.71 | 75.71 |
| Mage | 0–2 | 131 | 788 | 468 | 78.26 | 6.75 |
| Mage | 3–6 | 122 | 1477 | 587 | 89.74 | 18.97 |
| Mage | 7–10 | 350 | 2445 | 753 | 110.89 | 40.45 |

Draw-call/live-enemy Pearson r = 0.959 Warrior, 0.981 Mage. Correlation is descriptive, not isolated per-enemy cost. Source scenes Grunt/Swarmer/Brute contain 31/31/41 nodes respectively and 20/24/18 authored idle animation tracks. Their EnemyPart painter submits polygons, antialiased outlines, multiple circles and highlights; a limb can issue seven drawing operations and an eye five. EnemyAnimator samples/mixes animation tracks per rendered frame, refreshes lighting every third pose and avoids unchanged transform writes; EnemyRig queues part redraws only on look changes, and limb lighting redraws on side changes. Do not claim every part is rebuilt every tick. Spawn constructs a new rig/overlay, binds clips, samples pose and calculates bounds; death/free churn is another candidate.

The simulation adapter measures synchronous host steps including stepped callbacks, not pure combat math. MvpGame._on_stepped creates a full value snapshot, visual anchor map and emits simulation_advanced on every step. MvpMain._on_simulation_advanced calls ArenaView.render(snapshot, true); that performs EnemyLayer.render, FX identity scanning and player rig observation before every step's combat event delivery. EnemyLayer builds a seen dictionary and mirrors each actor. This is nominally up to 240 observer passes/s at 4x, not 60. Final interpolation is separately once per rendered frame. The per-tick contract preserves identity, gait, reversals and contact-event anchors; blindly dropping intermediate snapshots risks regressions. The VM pipeline mean for dense groups is 75.71/40.45 ms per rendered frame; on the earlier RTX Warrior 4x log, per-window means are 5.68–8.97 ms. Both rendering and step/observer work deserve profiling. Do not subtract pipeline from wall interval and label the remainder GPU time.

V0.9.6 already demonstrated a matched Linux static-cache improvement of 1909→416 and 2116→623 draw calls; live VM/owner logs report cache_active=true. direct_environment_ops_est is an estimate of the original painter, not measured uncached draw calls. Ink ON/OFF has only small opposite FPS deltas. FX/corpse budgets and closed inventory lazy construction already exist. UI rebuild counts in the latest old Warrior run are low. No evidence to prioritize ink rollback or another broad UI/floor rewrite.

### Narrow diagnostic matrix (QA-only, no product edits)

Use exact reviewed source/PCK, an isolated seeded fixture, same gear/pose/seed, native 1920x1080 and both speed 1x/4x. Where possible run on actual integrated graphics, RTX and existing software VM separately. Use matched 0/1/5/10 enemy fixtures (and Warden separately), then representative Farm. Artificial counts are profiling fixtures, not a shipping cap or performance acceptance. Keep independent raw evidence and record exact device/adapter, counts, focus and frame intervals.

1. Render-only matched frozen pose fixtures: full scene, backdrop/environment, player only, add enemies, add health bars, add FX/corpses. Isolate visibility by harness; measure incremental draw calls, CPU process/render submission and actual GPU timing only if supported. Frozen fixtures must not be presented as gameplay FPS. Compare existing static-cache and player-ink switches on the same fixture; warm caches first.
2. Same simulation scenario with real presentation, then headless/domain-only or carefully disconnected presentation observers as diagnostic controls. Use identical fixed tick/event traces for comparison; headless also changes the render environment and cannot alone isolate GPU cost. Split host phase, synchronous stepped callbacks, snapshot/projection, EnemyLayer/render observation, event dispatch, animation, painter redraw, spawn/free, FX, UI/read-model/save cost with bounded counters/timers or profiler. Do not modify production to skip events or reduce cadence. Report time per step as well as per frame, throughput, counts and actual trace parity.
3. Prioritize the largest reproducible costs. If enemy vector rendering dominates, propose a small A/B prototype for one existing enemy: bake original locked rig into a texture atlas/sprite animation or cache articulated part textures, preserving pose/timing, colors/facing/anchors/hit semantics and existing visual design. If observer work dominates, propose an event-safe per-frame visual projection seam that retains all authoritative ticks and event anchors. Keep player equipment modular; do not commit to a sprite redesign before comparing native quality, frame time, draw calls, CPU, memory and asset complexity.
4. Return a ranked root-cause report with measurements, profiler method, raw evidence, limits and smallest proposed fix. No new production code, global quality downgrade, main merge or tag. Existing performance and release gates remain OPEN.

## Pin these before reviewing

| Ref | Verified value before this documentation update |
|---|---|
| Repository | `rua-den/void-rebirth` |
| Active branch | `feature/production-character-lab` |
| V0.9.8 implementation | `9eface988f2f76f03e344130ab045959dd6e5181` |
| Exact source built on Windows | `0c32a60295c02c640a72317fcd20315882290c39` (docs-only descendant of the implementation) |
| Evidence head before this handoff | `200ff675c51995cbce4cba7d6e6b35c9d2a1364f` |
| Main | `029915647a2eb513ce675f76816e5087f088eeca` (ancestor, 110 ahead / 0 behind before this handoff) |

Fetch refs again and inspect any intervening changes. Keep a tested build SHA separate from the evidence commit. If code, assets, packaging, or runtime settings changed, requalify the affected checks.

## Evidence and status

- **Windows functional PASS, bounded scope.** The actual exported EXE booted and quit cleanly in headless mode and opened its normal graphical menu on Windows Server 2025. The VM used ANGLE/Microsoft Basic Render Driver and Dummy audio for the clean graphical diagnostic. A separate scripted run loaded the exact exported PCK using the pinned Windows Godot binary: Warrior Slash I, Mage Cast, equip, quit, relaunch and both class saves passed at fixed 1× pose sampling. The earlier Mage pose failure used a 4× presentation multiplier during sampling; it did not reproduce at controlled 1×. This is not a human playthrough or real-audio test. Full canonical Windows wrapper also passed, including the 30-wave boss-to-Farm fixture. Read the [Windows arena evidence and exact scope](reviews/integration-v098/windows-rc/WINDOWS_ARENA_QA.md).
- **Software-only Farm performance FAIL against 60 FPS / 240 steps/s on these VMs.** Four ~60 s windows after warmup, actual 1920×1080 render/client and images, virtual monitor 1024×768, 60 FPS cap, seeded level-23 Farm fixture, tier-2 gear. Measured from verified Windows export PCK in pinned Godot with external benchmark script, not a stock-EXE benchmark. ON/OFF were paired on the same VM for each class, but Warrior and Mage used different VM hosts. Peak rendered live count was 10; this was not the worst-case swarm.
  
  | Class | Ink ON FPS | Ink OFF FPS | ON P95 / P99 frame time | ON sim steps/s (goal 240) |
  |---|---:|---:|---:|---:|
  | Warrior | 6.50 | 6.63 | 227.85 / 415.37 ms | 128.67 |
  | Mage | 10.05 | 9.91 | 136.10 / 177.33 ms | 194.81 |

- **No case for removing ink.** Single paired runs show small, opposite FPS deltas. Both classes missed 4× throughput on software rendering. The clock permits up to 20 steps per frame at 4×, so 240 steps/s needs at least 12 FPS; neither ON sample met that. This explains the throughput ceiling here, not the complete cause of slow frames. Do not raise catch-up limits, cap enemy populations, change timing, downgrade resolution silently, or strip ink to manufacture a pass.
- **Native target performance and real audio NOT_RUN.** The owner requested using the available VM while his laptop was off. The VM result is not an RTX A1000 forecast. Integration CI for the final main SHA, final integrated build verification and owner release approval are OPEN. **GO for bounded Windows functionality; HOLD an unconditional V1.0 release.**

Start with the [Farm report, receipt and artifact links](reviews/integration-v098/windows-rc/WINDOWS_SOFTWARE_FARM_4X.md), [raw telemetry and hashes](reviews/integration-v098/windows-rc/software-farm-summary-full.json), [Warrior raw frame CSV](reviews/integration-v098/windows-rc/software-farm-warrior-frames.csv) and [Mage raw frame CSV](reviews/integration-v098/windows-rc/software-farm-mage-frames.csv). Earlier Linux regressions, visual A/Bs and evidence remain in the [V0.9.8 independent review](reviews/integration-v098/INDEPENDENT_REVIEW.md).

## What the next reviewer should do

1. Recompute weighted FPS, P95/P99, >33.333 ms counts and steps/s from each raw window and its start/end ticks. Check client sizes, duration, active Farm cycles, enemy density, focus, the fresh receipt/ZIP/EXE/PCK linkage and whether ON/OFF are comparable within each class. Rank findings as **PASS / FAIL / NOT_RUN** and keep function, visuals, audio, performance and release separate.
2. Follow the latest scope correction above: include integrated-GPU laptops as a distinct test tier, retain the original native RTX gate, and use software-rendered VM results only as a low-end diagnostic. Propose minimum-spec and software-fallback requirements for owner approval; do not assume them. Keep gameplay and ink untouched pending evidence.
3. Put conclusions, remaining blockers, and the exact tested SHA in the existing review directory and push **docs/evidence only** to the lab branch. Do not open/merge a PR, touch main, tag V1.0 or begin a redesign on this handoff. Rebuild and rerun affected checks from the final integrated SHA only after explicit approval.

---

# Historical handoff: native Win64 qualification protocol

The following text is retained for traceability. Its dated status and assignment are superseded by the section above.

**Original assignment (2026-12-14): independent Windows device qualification only. Retain V0.9.8; freeze production source and art. V1.0 release HOLD until evidence and owner approval.** This section supersedes all historical assignments below. Do not start another refactor, visual iteration or feature.

## Exact source and prerequisite evidence

- Repository `rua-den/void-rebirth`, branch `feature/production-character-lab`. V0.9.8 implementation `9eface988f2f76f03e344130ab045959dd6e5181`; independent review head `c5972a9578d3b15f19444beb17c9a983710e9e7a`; main baseline `029915647a2eb513ce675f76816e5087f088eeca`. At handoff, main is an ancestor (ahead 97, behind 0). Re-fetch remote refs before testing; do not test a moving ref. This handoff is a documentation-only descendant. Verify any newer commits and pin the exact clean checkout used to build; if runtime inputs differ from the reviewed candidate, requalify affected gates.
- [Independent review](reviews/integration-v098/INDEPENDENT_REVIEW.md), [execution summary](reviews/integration-v098/EXECUTION_SUMMARY.json), [native A/B metrics](reviews/integration-v098/native-ab-metrics.json), [ordinary screenshots](reviews/integration-v098/godot-1080p-native-ab.png), [Warden screenshots](reviews/integration-v098/godot-1080p-warden-ab.png), [motion samples](reviews/integration-v098/godot-1080p-motion-ab.mp4). Existing evidence: 721/721 canonical tests (29 suites), six negative controls, eight byte-identical V0.9.4 combat trace pairs, V03 17/17, sampled native Linux visual PASS, Win64 export/audit PASS, actual packaged PCK equip/save/quit/relaunch on Linux PASS. Historical package SHA-256 `2ac73d95b8a1ef29b3164b3aacd0c205b02eecfbb629f97d5ba9e8c160a06b57` belongs to that exact reviewed build only. It does not authenticate a new build.
- V0.9.8 Line2D gear ink improves sampled readability; Polygon2D AA alone changed zero pixels in matched samples. Heavy/action draw calls 542 to 562, Warden 748 to 768 in Linux fixtures, not Windows GPU timings. Minor diagonal stepping is deferred unless it is a genuine owner acceptance issue.
- [Latest tracked F5 log](../playtests/latest.log) is from pre-AA V0.9.6 commit `037ed3ab9d3c710bee3b2eb789eee935a1216b61`, Godot 4.7 editor, RTX A1000/596.72. Warrior 1x 59.88 FPS across two sizes; 4x Farm 51.48 FPS over 46.50s at 1860x1046 (239.91 steps/s; 32 hitches >33ms; interval P95 24.05–33.74ms, P99 27.13–43.51ms; peak 81.39ms; four cumulative contact fallbacks). Earlier Mage 4x 58.22 FPS at 1860x1046. Neither is an exact V0.9.8 standalone native Full HD PASS.
- No open integration PR or check run was found at the handoff HEAD. CI and final integration remain separate release gates.

## 1. Environment and exact package

Use the owner's actual Windows x64 laptop, NVIDIA RTX A1000 Laptop GPU (4 GB VRAM), 32 GB RAM, physical 1920x1080 output, GL Compatibility. Record Windows version, GPU driver, power/AC state, monitor native resolution, display scaling/refresh rate, VSync/FPS cap, actual drawable size and renderer. Pinned Godot 4.7.2 Standard and GUT 9.7.1; do not substitute an editor build or software renderer for device evidence. If Milo cannot access this hardware, mark native checks NOT_RUN/BLOCKED, ask the owner or a local Windows runner to execute this protocol, and independently analyze the returned evidence. Linux, VM, remote rendering and F5 may be supplemental but do not close this gate.

Read [the existing Windows RC build/device checklist](reviews/integration-v094/WINDOWS_RC.md), [playtest logging](../playtests/README.md) and [review workflow](../REVIEW_HANDOFF.md). Build from a clean exact committed checkout using the existing pinned release scripts. Record commands, exit codes and source SHA; preserve the original receipt and audit logs. No new packager or allowlist changes.

```powershell
git fetch origin
git switch feature/production-character-lab
git pull --ff-only
git rev-parse HEAD
git status --porcelain
python tools/release/test_build_windows.py
python tools/release/build_windows.py --check-only
python tools/release/build_windows.py
```

Use Python 3.12. Stop if source is dirty, the branch advanced unexpectedly, the engine/template check fails, or the export/audit fails. For a separate test checkout, use a detached worktree at the verified SHA if preferred. The output is `artifacts/release/<exact-source-sha>/VOID-REBIRTH-win64.zip` plus `receipt.json` and audit logs. If the output already exists, preserve/move it before rebuilding. Verify ZIP, EXE and adjacent PCK SHA-256 against the new receipt using `Get-FileHash -Algorithm SHA256`. Extract the entire distributable into a fresh directory outside the repo. Use a dedicated Windows test account or back up the existing profile and use isolated test saves; never delete or overwrite owner data. Do not commit saves or release binaries.

## 2. Native Windows execution and matched performance matrix

Launch the actual exported `VOID-REBIRTH.exe` with its PCK/DLLs alongside it, not Godot editor. Use a fresh absolute evidence directory outside the game package. Example from extracted package directory (create the evidence directory first):

```powershell
$evidence = 'C:\VoidRebirth-QA\v098'
New-Item -ItemType Directory -Force $evidence
& .\VOID-REBIRTH.exe --fullscreen --resolution 1920x1080 --log-file "$evidence\warrior-ink-on.log"
# Quit normally; restore the identical isolated starting state before A/B.
& .\VOID-REBIRTH.exe --fullscreen --resolution 1920x1080 --log-file "$evidence\warrior-ink-off.log" -- --no-player-ink
```

Use unique log filenames for every class/variant/repetition; verify logs really exist and include actual `[PERF]` / `[PERF_WORK]` telemetry. If the GUI executable detaches, wait for normal exit before the next launch. If arguments are not honored, document actual settings and use the normal user data logs (`user://logs/godot.log`), copying them before the next run. Do not overwrite `docs/playtests/latest.log` with RC evidence or mistake logical viewport size for the physical drawable. Capture display settings and native screenshots; a resized 1860x1046 window is not Full HD.

| Scenario | Required observations |
|---|---|
| Warrior and Mage, ink ON (shipping default) | Normal menu, real arena, 1x/2x/4x ordinary and dense Farm, late waves 24–30 and Warden including enrage; record whether each was earned or checkpoint-based. |
| Warrior and Mage, ink OFF (diagnostic) | Matched 1x and dense 4x Farm against default; same seed, class, gear, starting save/checkpoint, wave, camera, display, power conditions and observation window. No gameplay changes. |
| Functional and lifecycle | Class distinction, Run/Slash/Cast, hit/contact/death timing, equip/unequip and inventory, pause/resume, death/retry, leave, normal quit, relaunch, independent class saves, audible SFX/music, alt-tab/minimize/restore. |
| Sustained use | Representative dense farm on each class; observe prolonged pacing, node/queue growth, memory trends, errors and persistence. Clearly identify any unexercised cases. |

Proposed measurement protocol (not a new acceptance threshold): after warmup, capture at least 120 seconds of steady dense 4x Farm per class and variant, repeat matched runs if feasible, and collect stable 1x/2x segments plus late-wave/boss samples. Log actual durations and coverage; separate transition/loading/focus-lost intervals rather than silently discarding hitches. Run matched variants from the same starting state, preferably alternate run order. The project targets approximately 60 FPS with stable pacing at native Full HD; do not invent an allowable FPS regression or numeric percentile cutoff. If performance misses the target or a meaningful regression is observed, mark FAIL/OPEN and provide measurements for owner decision. No resolution, enemy population, simulation accuracy or speed downgrade is authorized.

For each segment report actual drawable resolution, class, speed, wave/state, gear, seed/fixture, frames, elapsed seconds, weighted FPS (total frames / elapsed seconds), per-window P95/P99, max interval, count and rate of >33ms hitches, average/peak draw calls, sampled node/enemy/dying/FX counts, step pipeline mean/peak time, measured simulation throughput (nominal 60/120/240 steps/s), UI rebuilds, contact queue and cumulative fallback delta, render/runtime errors and cache status. Do not average percentiles into a fake aggregate; use raw frame intervals if available, otherwise show per-window ranges. Distinguish sampled counters from peaks and CPU work from GPU timing. Confirm 4x remains authoritative and contact queues remain bounded. Record visible hit/death synchronization and real audio with human observation; log silence is not proof of correct audio or visuals.

## 3. Evidence, disposition and release boundary

Write English evidence under `docs/visual/reviews/integration-v098/windows-rc/`: `INDEPENDENT_WINDOWS_REVIEW.md`, `EXECUTION_SUMMARY.json`, sanitized raw per-run logs, package receipt/audit evidence, and a small number of native screenshots or linked video evidence as needed. Include exact tested build SHA, review/handoff SHA, main SHA, receipt/EXE/PCK/ZIP hashes, commands and exit codes, device details, raw log paths, per-class matched table, criterion-level PASS/FAIL/NOT_RUN/BLOCKED, reproducible findings and owner observations. Preserve previous review evidence; do not commit personal saves, editor caches, generated metadata or distributable binaries. Do not claim unavailable tests ran. If there is a real defect, report it with severity, repro, smallest proposed fix and required retest; implementation agent owns fixes.

- Default decision: retain V0.9.8 if device results and owner visual/performance acceptance support it. Do not disable ink simply to inflate FPS. If matched testing demonstrates a significant ink regression, recommend the narrow reversible rollback, not another redesign. Any runtime source change invalidates affected verification and needs a new exact-SHA handoff.
- Independently check integration PR/CI if available; otherwise report OPEN (do not substitute the bootstrap workflow for the canonical 721-test suite). Do not open or merge PRs, change main, tag, delete branches, or expand V2 scope under this Windows-only assignment.
- Return a concise GO/HOLD recommendation with remaining must-fix versus deferred items. No V1.0 declaration until owner approval, integration into main, and final exact integrated-main build and verification. Device qualification of the lab candidate is necessary, not sufficient.

**Current status:** Windows EXE, native 1080p device performance, audible playback, Windows save/relaunch, owner release approval and integration verification are OPEN/NOT_RUN. This handoff author did not execute Windows or build a new package.

---

# Historical handoffs (retained for traceability; superseded by the active section above)

## Milo — V0.9.6 performance and development log gate

**Active assignment: owner 1080p performance FAIL on V0.9.5. No V1 merge.**
- Exact implementation `f7cbd4fbae12c056701aa1c8e7d2326a89a94409`; documentation-only descendant acceptable if actual SHA recorded.
- Baseline `ee48b66ec4f1d00c74de7b92995fde24daca157d`; [owner log](reviews/integration-v095/windows/godot.log). Warrior F5, Godot 4.7, RTX A1000 Laptop/driver 596.72. 39.95 FPS over 2.08s at 1x, ~14.62 weighted FPS across 38.92s at 4x, P95 113–155ms, peak 264.6ms, 56 contact fallbacks. Last 4x window resized to 1860x1046. No polygon errors in this log, but no exhaustive closure.
- Main remains `029915647a2eb513ce675f76816e5087f088eeca`. [Candidate report](reviews/integration-v096/CANDIDATE.md); [developer log instructions](../playtests/README.md). Prior V0.9.5 handoff preserved at [previous SHA](https://github.com/rua-den/void-rebirth/blob/ee48b66ec4f1d00c74de7b92995fde24daca157d/docs/visual/MILO_HANDOFF.md).
- Author code and static diff inspection only; no Godot runtime or measured improvement. Four additional tests (720 expected if prior candidate has 716, discovery authoritative).

## Required gates

1. Verify native F5 launches with `--log-file docs/playtests/latest.log`, full stdout/error log in that fixed path, replacement on next run, no rotated files. Verify ordinary command-line and exported game defaults still write user data logs. Preserve the original owner log and do not commit saves. No new docs resources in pack.
2. Verify static cache actual native behavior: same existing painters, layout signature, positions, color/alpha, one pixel per world unit, order relative to glows/actors/front, ordinary and boss fit. Test cold start, initial visible frame, hide/show menu, retry, seed/quality/bounds invalidation, repeated same bounds no-op, oversized/headless direct fallback, and disabled update mode after each one-shot bake. Render direct vs cached with identical save/seed/gear/wave/speed/tick/resolution and `-- --no-static-cache` for direct comparison. No generated concept asset or art redesign. Compare full native frame screenshots and boundary crops, count actual draw calls, memory, and cache revision. Report any visible regression or cache failing to update rather than declaring success.
3. Main-thread pipeline profiling: new PERF_WORK includes mean/peak step pipeline wall time (includes stepped callbacks), measured steps/sec, draw-call mean/peak and HUD rebuild counts. Cache size/texture memory are separate from GPU timing. Use 1080p native 1x and 4x (both classes, empty and crowded, wave 24–30 and Farm); exclude warmup, compare real frame intervals and hitches; record exact drawable size, GPU/CPU conditions, VSync/cap. If step pipeline remains expensive, profile specific host/controller/observer work and recommend evidence-driven fixes. Do not slow simulation, cap live enemies or downscale. Owner Windows 60 FPS gate remains FAIL/PENDING rerun; Linux cannot establish target hardware PASS.
4. Pinned clean import and GUT canonical suite, F00/F14, eight combat parity traces vs reviewed V0.9.4, actual native V0.9.5 contact/FX checks (not closed merely because prior logs lacked errors), all prior queue/death/pause/gear invariants. Check closed pack node absence and open/close, focus, updates and equip correctness. Confirm no domain/controller/combat, locked character, resolution or map painter changes; clock adapter instrumentation only. Review exact source before requalifying Win64. No merge/tag.

## Final review request — owner playtest received (2026-12-14)

The owner reports playing both classes and finding the current experience acceptable. UI/UX polish is deferred; scope is frozen pending one final independent review and owner version decision. [Owner playtest analysis](reviews/integration-v096/OWNER_PLAYTEST.md) contains the exact committed evidence and aggregates; the old V0.9.5 catastrophic FPS report remains historical, not the current experience.

Review base now includes owner log commit `42bec974cdaa207b1cd1ece8159e87608cf3ed48` (only the log and semantically identical project.godot serialization) and this documentation-only descendant. Keep implementation SHA above unchanged. The submitted Mage F5 log reports 58.22 weighted FPS across 144.22s at 4x, ~239.92 steps/s, zero logged render errors, six cumulative contact fallbacks, 34 >33ms intervals out of 8397. Reported window is 1860x1046, logical viewport 1920x1080; no V0.9.6 Warrior combat samples in the submitted file despite the owner's report of playing both. The latest log is replaced each new F5 run. Preserve exact evidence; no need to re-run exploratory cosmetic reviews.

**Final gate:** execute the outstanding pinned technical/parity, native cache/contact/FX, run/lifecycle and release-package checks in the main assignment above. Prioritize actual late-wave Warrior and Mage at 1x/4x, Warden/Farm, and any measured regression rather than visual-polish requests. Report the remaining Windows device scope honestly: true 1920x1080 sustained performance, exact Win64 executable, audible playback and long soak are not established by this owner log. Distinguish must-fix blockers from acceptable deferred UI/UX and measured residual hitches/fallbacks. No source edits to chase cosmetic nits. If all required review gates pass or the owner explicitly accepts documented nonblocking residuals, present the exact candidate and main ancestry for owner approval; rebuild and verify final integration SHA before a V1.0 tag. Do not merge, tag or declare release approval proactively.

## Final-gate blocker follow-up

Read [independent final gate](reviews/integration-v096/INDEPENDENT_FINAL_GATE.md) and [V08 fix scope](reviews/integration-v096/V08_FIX.md). Prior independent result is HOLD: 719/720 (canonical V08 failure + supplemental suites), eight matching traces, scripted contact and Linux cache fixtures PASS, old-source Win64 export and PCK audit PASS; target Windows executable gate open. Exact test-only fix `eb41d1242a1b1c70d2ca933af30d073d868ee45a` preserves production source; expected 721 tests. Run targeted V08 then the complete canonical wrapper on the exact updated checkout, not a filtered aggregate. Verify real committed loot/count/focus, first-open item, queued/committed equip and pack close. Requalify final Win64 package and obtain explicit device/owner acceptance. No UI redesign, gameplay changes, merge or tag. Author runtime NOT_RUN.

## V08 final recheck — active panel identity correction

[Independent recheck](reviews/integration-v096/V08_INDEPENDENT_RECHECK.md) at `06899120676fe8611f2c72cad7c6c46e05477f72`: original closed-pack assertion, count/focus, first-open item, queued and committed equip passed. Exact V08 17/18; canonical fail-fast 633/634 reached. One remaining assertion used a stale node name after same-frame replacement while the old sibling awaited deferred deletion. Diagnostic active-reference lookup passed all five layout tests; this was diagnostic evidence, not a candidate PASS. Eight combat parity traces, earned headless 30-wave boss/Farm scenario, and prior exact-head export/PCK isolated write/read passed. Native Win64/1080p device gate remains open.

Exact new test-only correction `4415b885792d79a9f2d57cbb07928b344bfaf42f`: retain all earlier functional assertions, check the replaced panel is freed, use the actual composition-root active panel after equip and verify it is mounted under the current content, visible and not queued for deletion. Verify close clears the active reference, immediately hides the captured panel and frees it after deferred frames. No product scripts/assets/settings modified. Expected 721 tests unchanged. Author inspected source/diff; Godot execution NOT_RUN.

Run the exact updated checkout's V08 tests and complete unfiltered canonical wrapper, and record exact integration CI and final package qualification. If green, provide a concise final verdict with the remaining native-device acceptance explicitly separated; no further UI/art polish. Main remains `029915647a2eb513ce675f76816e5087f088eeca`; do not merge/tag before explicit owner decision. Do not claim a Windows runtime pass or silently waive the Full HD requirement from previous Linux package evidence.

## V0.9.7 — owner-authorized reversible AA

[V0.9.6 final verification](reviews/integration-v096/V08_FINAL_VERIFICATION.md) closed the canonical blocker (721/721 and eight parity traces). Owner's new Warrior Farm F5 log at `037ed3ab9d3c710bee3b2eb789eee935a1216b61` shows 59.88 FPS at 1x, 51.48 at 4x, no errors, four fallbacks; 4x window 1860x1046. Owner approves narrow equipment AA with rollback. [Candidate and acceptance](reviews/integration-v097/CANDIDATE.md). Existing live Polygon2D flags only, diagnostic `-- --no-player-polygon-aa` opt-out. Recheck actual native visual improvement, matched performance and exact 721-test/parity gate; author runtime NOT_RUN. No gameplay/renderer/resolution change. Revert single commit if regressed. Main unchanged, Windows EXE gate open; no merge/tag. UI/UX deferred.

## Active V0.9.8 — owner requests enemy-like player clarity

Owner supplied a native gameplay crop showing the equipped Warrior visibly less crisp than enemy parts, and explicitly asked to fix it and hand off to Milo. [V0.9.8 candidate and acceptance](reviews/integration-v098/CANDIDATE.md). Pre-change head `50cc60ff649fa88b2b0811a969304a51081cab86`; V0.9.6 historical 721/721 PASS is not a V0.9.8 result. Only live renderer and its existing V03 regression are changed: stronger muted body rim, enemy-color gear ink, limited inset armor bevel, unchanged fill/geometry/animation. `-- --no-player-ink` restores V0.9.7 visual policy, combine with `--no-player-polygon-aa` for V0.9.6 comparison; real baseline commit needed for node/cost comparison. Perform pinned complete test/parity, actual same-pose native image A/B with enemies, equip/unequip/visibility/anchor and matched performance, exact final export qualification. Author runtime NOT_RUN. No new art scope, no gameplay/renderer/resolution change. Revert if visual clarity or pacing regresses. Main unchanged, no merge or tag; owner Windows device gate remains open.
