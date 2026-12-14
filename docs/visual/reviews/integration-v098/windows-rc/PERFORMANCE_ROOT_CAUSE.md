# V0.9.8 — Windows Farm performance root cause

**Finding:** Rendering the current enemy bodies is the clearest localized cost on the Windows software renderer. The test reproduces that cost with **zero simulation and frozen poses**. The three detached visual observer callbacks account for a much smaller net difference in the fixed-tick test. The live step pipeline is still substantial under load; this does not isolate all CPU costs or identify a hardware GPU bottleneck. **Keep ink and environment caching, do not convert the whole game to sprites. First propose a single-enemy asset experiment. V1.0 remains HOLD.**

## Provenance

- Exact tested Windows release-package inputs: `0c32a60295c02c640a72317fcd20315882290c39`, same production as `9eface988f2f76f03e344130ab045959dd6e5181`. Active handoff head read: `e6ac67bfa9f7b03fb0bb56363d7fb935c09968cd` (subsequent deltas were review docs). QA only: [harness and workflow](https://github.com/rua-den/void-rebirth/blob/c03b02c9c6931e4a30c2f0d54ad03d0216d376d9/.github/workflows/qa-windows-root-cause.yml); all four [Windows jobs](https://github.com/rua-den/void-rebirth/actions/runs/49345146301) completed. No new production code, renderer changes, main changes, merge or tag. A first harness attempt failed to parse because of a built-in name collision; only the QA harness identifier changed for the successful jobs.
- Each job builds the Win64 package with the existing pin and audits it, then verifies its own receipt and ZIP/EXE/PCK payload hashes. Executes the exact exported PCK with the pinned **Windows Godot 4.7.2** console binary and an external harness, not a full standalone or manual player test. Windows Server 2025, AMD/Intel cloud CPU allocation as recorded per artifact, ANGLE with Microsoft Basic Render Driver, GL Compatibility, Dummy audio, **1920×1080 client**, 1024×768 virtual screen. Same VM and package within each comparison; do not compare absolute numbers from different jobs as class differences.
- See [durable measured metrics and normalized trace hashes](root-cause-vm-profiler-metrics.json). Artifacts: [frozen and Warrior fixed ticks](https://github.com/rua-den/void-rebirth/actions/runs/49345146301/artifacts/16787171588), [Mage fixed ticks](https://github.com/rua-den/void-rebirth/actions/runs/49345146301/artifacts/16786172246), [Warrior live Farm](https://github.com/rua-den/void-rebirth/actions/runs/49345146301/artifacts/16788536712), [Mage live Farm](https://github.com/rua-den/void-rebirth/actions/runs/49345146301/artifacts/16787941963). They include full raw CSV intervals/timings, traces, logs, harness and exact-package receipts; Actions archive hashes are in the durable JSON. Artifacts expire 2026-12-28. Previous [60-second continuous Farm/ink test](WINDOWS_SOFTWARE_FARM_4X.md) remains the longer reference.

## 1. Frozen rendering: body cost survives with simulation removed

Subset of one Farm snapshot, same camera/background/character and unchanged recorded enemy poses. No authoritative steps and no animation processing. VSync disabled and FPS uncapped in this **diagnostic**, one second visual warm-up then a two-second sample per row; n is small (19–36 frames). This measures wall frame time and draw calls, not GPU time.

| Frozen vignette | Frames | Mean draw calls | Median ms | P95 ms |
|---|---:|---:|---:|---:|
| Cached backdrop + existing UI | 36 | 114 | 56.28 | 58.45 |
| + player | 34 | 263 | 59.37 | 62.34 |
| + 1 enemy, no bars | 32 | 449 | 62.87 | 72.78 |
| + 5 enemies, no bars | 27 | 1280 | 73.88 | 82.41 |
| + 10 enemies, no bars | 23 | 2242 | 87.27 | 89.89 |
| + bars | 23 | 2262 | 87.95 | 89.51 |
| + bars and 42 frozen FX | 23 | 2434 | 89.62 | 91.21 |
| 10 enemies + bars, direct uncached floor, no FX | 19 | 3755 | 105.46 | 107.56 |
| Repeat: 10 enemies + bars, cached | 23 | 2262 | 87.54 | 88.85 |
| Repeat: player, cached | 34 | 263 | 59.44 | 62.17 |
| Separate wave-30 Warden spawn + player | 35 | 655 | 57.96 | 75.36 |

Adding ten bodies contributed **1,979 draw calls and +27.90 ms (+47%) median frame time** versus player-only, without invoking tick observers. Bars contributed 20 draw calls for this sample; frozen FX another 172. This does not measure corpse churn: dying views were zero in the frozen lanes, and no Warden cost is inferred by comparing the separately framed boss scene to Farm. Cache disable cost 1,493 calls and +17.51 median ms versus the cached ten-enemy bars vignette. The baseline itself is slow on this software runner; even eliminating all enemy cost here would not make 1080p/60 on this VM.

## 2. Fixed simulation: the measured visual observer slice was small

Identical level-23 Farm fixture, seed 1, gear and 1,600 explicit ticks per lane. Game clock not running automatically; timing surrounds real `g.step()`, and callback timers use the original callbacks via wrappers. Detach only the scene subscribers to `simulation_advanced`, `combat_events_resolved` and `event_published`; retain state-change/HUD, application rules, stepped logic and value snapshot creation. A normalized trajectory and ordered sampled event type/actor trace matched byte-for-byte within each class (not a claim of all visual parity).

| Class | Hooked mean ms/tick | Detached | Hooked repeat | Timed render-view observer mean per hooked tick |
|---|---:|---:|---:|---:|
| Warrior | 1.238 | 1.197 | 1.236 | 55.7–56.7 µs |
| Mage | 2.107 | 2.101 | 2.125 | 107.7–110.8 µs |

Net deltas were about **0.040 ms/tick Warrior and 0.015 ms/tick Mage** versus hooked/repeat average, with Mage especially near run variability. Wrapped combat dispatch was 26–30 µs/tick Warrior and 49–59 µs/tick Mage. The net detach comparison is not the sum of individually timed callbacks. Snapshot construction and core/observer subphases not independently timed remain unresolved. This does not support weakening the every-tick presentation/event contract as the first fix.

## 3. Live cross-check: preserve cache, measure throughput, don't subtract CPU from wall timing

Same seeded Farm profile per class, deterministic 500-tick prewarm then five seconds running warm-up, real 20-second windows. Rendering unchanged except the existing cache toggle. 60 cap, no forced timestep. Real combat was not locked to identical ticks/enemy count after warm-up; compare within each class and use the repeated cached bound.

| Class | Mode | FPS | P95 ms | Draw calls mean | Step pipeline mean ms/frame | Steps/s | Enemy mean/peak | Contact queue peak / fallback delta |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| Warrior | Cached 1× | 10.50 | 289.48 | 1672 | 9.93 | 46.09 | 5.64 / 10 | 1 / 1 |
| Warrior | Cached 4× | 9.74 | 148.12 | 1921 | 32.04 | 186.93 | 6.24 / 10 | 4 / 26 |
| Warrior | Direct 4× | 8.07 | 160.46 | 3492 | 33.43 | 161.25 | 6.74 / 10 | 4 / 24 |
| Warrior | Cached 4× repeat | 9.97 | 132.18 | 1963 | 31.61 | 196.53 | 6.49 / 10 | 4 / 29 |
| Mage | Cached 1× | 6.71 | 488.44 | 2424 | 24.64 | 33.52 | 9.93 / 10 | 1 / 2 |
| Mage | Cached 4× | 6.78 | 225.22 | 1930 | 53.69 | 130.99 | 7.03 / 10 | 2 / 5 |
| Mage | Direct 4× | 5.75 | 240.22 | 3368 | 49.09 | 115.05 | 6.82 / 10 | 2 / 4 |
| Mage | Cached 4× repeat | 6.92 | 206.92 | 1962 | 53.62 | 138.46 | 7.21 / 10 | 2 / 7 |

Live cache-on advantage agrees in direction with the frozen result. Different phases and actor density mean 1× and 4× FPS by themselves do not isolate speed's CPU effect. The pipeline can cost ~32/54 ms per rendered 4× frame even with caching; under ~12 FPS the existing 20 steps/rendered-frame ceiling cannot deliver 240 steps/s. This explains some slow motion on these VMs without identifying which retained simulation subphase is expensive. Never label wall time minus pipeline time "GPU time". No hardware GPU timestamp results.

## Next fix proposal (not implemented) and acceptance tiers

1. **First:** A single existing Grunt, A/B locked vector reference vs **cached textured articulated parts**. Collapse expensive filled/outlined/semi-transparent per-part drawing while preserving rig, colors, shading, facing and event/contact anchors. If it does not reduce draw calls and frame time materially, compare a small original-rig baked flipbook for that same enemy and subset of moves, not a wholesale redesign. Keep player modular equipment and ink. Measure frozen 0/1/5/10; then matched live Farm and spawn/death events; compare image edges at 100%, hit/recovery timing, draw/frame, CPU timings, VRAM/atlas memory and test trace parity before adoption. Do not accept an art downgrade based on software-only FPS.
2. **Second:** If target traces still show a large step pipeline after that change, add QA-only timing boundaries around host phases, snapshots/anchor projection and save/dispatch; profile allocation and spawn/death initialization separately. Keep all authoritative steps and event anchors. Current evidence does not quantify spawn/corpse costs separately or justify rewriting the observer seam now.
3. **Owner decision, not an approved requirement:** Test a representative ordinary Windows laptop with **Intel/AMD integrated graphics and working hardware acceleration** at native 1080p and 1×/2×/4×, both classes; retain the RTX A1000 reference as a separate gate. Record OS, actual adapter/driver, CPU/RAM, power mode, real drawable, thermals, FPS/pacing and ~60/120/240 steps/s, plus audible output. Use these measurements to pick a supported minimum, not an assumption that discrete graphics is required. If a lower-power quality tier is desired, submit a design and independent test for approval; don't silently lower resolution, visual quality, enemy density or simulation fidelity. Treat CPU-only software rendering as a separate compatibility/fallback line with **no smooth-play claim**, unless the owner explicitly sets it as a supported performance target.

| Gate | Status |
|---|---|
| Exact 1080p Windows software diagnostic, frozen and live | PASS evidence collection; FAIL smooth-play target |
| Fixed-tick trace parity with test-only presentation detachment | PASS within this fixture |
| Physical Windows iGPU and RTX A1000 benchmarks, real audio | NOT_RUN: no such Windows device exposed |
| Native GPU profile, animated sprite comparison, minimum spec | NOT_RUN / not yet approved |
| Integration and V1.0 release | HOLD |
