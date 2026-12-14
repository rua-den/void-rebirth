# V0.9.6 — owner playtest follow-up and final review scope

**Owner feedback:** Both classes were played locally and now feel acceptable; the owner wants UI/UX polish deferred and one final Milo review before the version decision. This is provisional experiential acceptance, not a new independently verified release PASS.

## Exact evidence

- Owner commit `42bec974cdaa207b1cd1ece8159e87608cf3ed48`, [immutable submitted F5 log](https://github.com/rua-den/void-rebirth/blob/42bec974cdaa207b1cd1ece8159e87608cf3ed48/docs/playtests/latest.log).
- V0.9.6 implementation `f7cbd4fbae12c056701aa1c8e7d2326a89a94409`; previous handoff `65eb59f0777a7f7b3fd0ee17fb4c4080fea48b07`.
- Owner commit adds the latest log and reserializes project.godot (comments and key ordering only, configuration values identical). No game code changed.
- Godot 4.7.stable.official.5b4e0cb0f, RTX A1000 Laptop GPU, NVIDIA 596.72, OpenGL Compatibility. Editor launch; static cache active and revision 1 throughout samples. Reported window 1860x1046, logical viewport 1920x1080. Not a native 1920x1080 executable benchmark.
- The submitted log contains Mage combat (attempt 1, waves 1–23), equipment changes and return to menu. Warrior equipment/profile and class switches are logged, but there are no Warrior combat PERF samples in this commit. The owner's account of playing both classes is separate from the recorded Mage measurements. The fixed latest.log is replaced on a new F5 run; an earlier uncommitted run may have been overwritten. Do not infer Warrior 60 FPS from Mage results. Capture each run separately or play both in one F5 session before pushing.

## Quantified results

All aggregates below use submitted log counters, summing frame intervals and reported elapsed seconds. Per-window percentiles are not combined into an overall percentile. Durations are rounded in the source log.

| Metric | V0.9.5 owner log (Warrior 4x) | V0.9.6 owner log (Mage 4x) |
|---|---:|---:|
| Sampled windows | 4 | 15 |
| Elapsed sampled time | 38.92 s | 144.22 s |
| Frame intervals | 569 | 8397 |
| Weighted mean FPS | 14.62 | 58.22 |
| Per-window mean FPS range | 12.27–16.26 | 53.96–59.96 |
| P95 range (ms) | 113.16–154.51 | 17.00–24.91 |
| P99 range (ms) | 122.57–201.53 | 17.37–49.08 |
| Longest observed interval (ms) | 264.60 | 106.58 |
| Intervals above 33.333 ms | 364 (63.97%) | 34 (0.40%) |
| Highest observed cumulative contact fallbacks | 56 | 6 |

The V0.9.5 log is [historical evidence](../integration-v095/windows/godot.log), not a controlled comparison: different classes, waves, equipment, durations and window sizes. Improvement is encouraging and consistent with the owner's experience; it does not isolate the cache's causal contribution.

Mage 1x: 112 frame intervals in 1.82 s, logged mean 61.46 FPS, p95 17.41 ms, p99 17.57 ms, no >33ms hitches. This is a short warmup-like sample, not a sustained 1x benchmark.

Mage 4x: 34,601 executed steps, ~239.92 steps/s; weighted mean step pipeline 4.51 ms/frame, highest sampled pipeline time 57.36 ms. Draw-call monitor weighted mean 1581.7, highest observed 3173; 34 UI rebuilds across sampled windows. Texture memory monitor generally about 103.5 MB (total reported texture memory, not whole-system VRAM or a leak test). The highest per-window p99 and occasional hitches cluster in some windows containing equipment changes and/or UI rebuilds; association only, no proven attribution. The late-wave 54–58 FPS range and occasional timing fallback remain real residuals. The six cumulative fallbacks reset on returning to menu; use the maximum, not the final zero. No ERROR/SCRIPT ERROR/WARNING or triangulation failure lines in this submitted log. Audio quality, terminal save/relaunch, Warden/Farm, exact native Full HD and long-duration soak are not established by it.

## Decision and remaining gate

- Mark the earlier catastrophic slowdown as substantially improved in the owner playtest. Full HD 60 FPS target remains; no claim of a sustained native-1080p all-workload PASS.
- Freeze gameplay/art scope. UI/UX improvements (inventory layout, interaction polish, card readability, visual redesign) go to a later phase. Do not expand this iteration for cosmetic nits or speculate about new optimization without a measured blocker. Preserve the existing character, map and combat rules. Performance-related UI correctness/regressions remain reviewable.
- Final independent review of the exact candidate: pinned Godot/GUT import and suite (expected 720; actual discovery authoritative), prior parity and contact/FX gates, actual native cache behavior and Windows evidence boundaries. Review both classes, normal and dense 4x, Warden/Farm, equipment and state transitions. No new changes unless an actual correctness/performance/release blocker is demonstrated.
- Before V1.0, report technical, visual/contact, packaging and device gates separately, including any outstanding target-device benchmark or rare hitch/fallback. The owner decides whether any residual is accepted or requires a fix. Rebuild/verify release package for the final approved integration SHA; prior packages do not cover V0.9.6. Main `029915647a2eb513ce675f76816e5087f088eeca` stays unchanged. No merge/tag/release declaration without explicit approval.
