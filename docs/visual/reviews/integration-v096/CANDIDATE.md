# V0.9.6 — native performance follow-up and automatic development logs

**Owner Windows performance gate FAIL on V0.9.5. V0.9.6 author runtime NOT_RUN.**
Exact owner log commit `ee48b66ec4f1d00c74de7b92995fde24daca157d`, [raw log](../integration-v095/windows/godot.log).
Godot 4.7 editor, NVIDIA RTX A1000 Laptop, OpenGL Compatibility 596.72.
No polygon triangulation error in this submitted log (not an exhaustive pass).
Warrior attempt 9, waves 24–28, warden_edge/ironbound_mail/ember_sigil.

| Speed / end wave | Drawable reported | Mean FPS | P95 / P99 ms | End draw calls | End enemies | Fallbacks cumulative |
|---|---|---:|---:|---:|---:|---:|
| 1x / 24 (2.08s) | 1920x1080 | 39.95 | 32.87 / 37.75 | 3098 | 7 | 0 |
| 4x / 24 | 1920x1080 | 12.27 | 154.51 / 174.71 | 1995 | 0 | 11 |
| 4x / 25 | 1920x1080 | 15.62 | 148.98 / 201.53 | 2358 | 3 | 26 |
| 4x / 26 | 1920x1080 | 14.49 | 134.65 / 172.45 | 2134 | 2 | 41 |
| 4x / 28 (8.85s) | 1860x1046 | 16.26 | 113.16 / 122.57 | 2330 | 3 | 56 |

Four 4x windows total 569 frame intervals over 38.92s (~14.62 FPS),
364 intervals above 33ms, maximum 264.60ms. Counts in original log are
last-frame samples, not means. The drawable changed in the last window.
High draw calls even with zero living enemies make static art and render
submission a plausible high-impact target. They do not prove GPU versus CPU
cause. The 4x clock also processes more steps. Further profiling is required.

## Candidate

1. Editor-only command-line arguments: `--log-file docs/playtests/latest.log`.
   Stable relative path, engine log includes errors, stdout, PERF and avoids
   manual copy. Docs directory already .gdignore, and only latest.log is
   admitted by its scoped log ignore. No change to exported/ordinary CLI log
   defaults or save locations. Godot documents editor/run/main_run_args and
   --log-file (relative project path and rotation disabled).
2. Normal launch opts into two reusable one-shot SubViewport targets of the
   same procedural art (ground + back props, separate front blades), at one
   pixel per logical world unit. Same painters, colors, seed, props and
   transforms; no design changes. Composite with premultiplied alpha, preserve
   dynamic additive glows, vignette and enrage tint outside the cached textures.
   Direct layers hidden only with an active cache, no continuous target
   updates; recreate only when needed, re-render on layout/seed/quality
   invalidation. Pixel-aligned conservative extents cover overhangs, bound
   each dimension to 4096 and combined target area to 12M pixels (~48 MB
   color storage maximum; actual driver allocation may differ). Oversized,
   headless or opt-out use original direct rendering. CLI user arg
   `-- --no-static-cache` provides a same-source A/B baseline. No pre-baked
   concept image, resolution downgrade, or removal of original art.
3. Do not build hidden combat inventory controls; create on explicit open,
   free on close, retain authoritative data and live equip projection.
4. Measure clock adapter wall time for the existing per-frame step pipeline
   including synchronous callbacks; expose last steps and microseconds, with
   no changes to fixed-step policy, cap or pause semantics. Add PERF_WORK
   summaries (mean/peak pipeline time, steps per second, mean/peak draw calls,
   HUD rebuild count, cache state/revision and direct estimate, total texture-memory
   monitor). Flush when the window/viewport changes to avoid mixing display
   sizes in one sample. Existing PERF stays compatible. Measurements are not GPU timings.
   Do not call the last-frame draw-call count an average.
5. Preserve V0.9.5 contact behavior and FX fixes as candidate, not a PASS.
   No domain rules, actor counts, animation keys, floor style or resolution
   changes. Performance root cause remains an open measured question; do not
   infer 60 FPS from static command reduction.

## Independent acceptance

- Verify exact editor F5 writes/truncates the repository-relative log,
  including a safe diagnostic marker and engine header, no rotations or
  user-profile/save changes. CLI and exported defaults still use user://.
  Verify logs and docs never enter pack.
- Native GL A/B at same 1920x1080, same saved fixture/seed/wave/tick/gear,
  1x/4x, empty and dense arena, both classes, boss/enrage/farm. Compare
  cached/direct same-source screenshots for art placement, edge clipping,
  alpha, seams and layering. Confirm cache updates once, invalidates for
  genuine bounds/seed/quality changes, retains texture during normal run,
  no perpetual viewport redraw, leaks, flicker or black first frame.
  Verify original layout signature. Record draw calls average/peak and
  texture memory, CPU profile, real frame intervals. No claimed native FPS
  based on source estimates. Compare 4x step pipeline time to frame budget,
  step throughput near 240/s when capable, and separate render and CPU
  bottlenecks before further optimization.
- Fresh pinned Godot 4.7.2 / GUT 9.7.1 import, canonical suite expected 720
  (four added tests after 716 expected; actual discovery authoritative).
  Verify hidden inventory never allocates rows until opened and correctly
  displays committed data, then frees; retain focus, pause, retry, equip,
  save and HUD behavior. Re-run V0.9.5 polygon/contact gates and all eight
  parity traces, F00/F14 and relevant labs. Existing V0.9.5 tests were not
  executed by author. Target-device 1080p60, Windows EXE and audible audio
  remain pending. Main must not change.
