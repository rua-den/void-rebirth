# VOID REBIRTH — Warrior Farm 4× software VM measurement
## Scope and provenance
- Runtime source: `a3d4bd11083b39981659344ec44c5169793d9475`. Log-only follow-ups `d74b4c1` and `0474a7e39254deb5a967a3378d93f6e3f041c819` do not change the game.
- Measured the **actual PCK from the Win64 preview** using pinned Godot 4.7.2 Linux, Compatibility / Mesa llvmpipe, two software-renderer threads, 1920×1080 drawable/logical, 60 FPS cap and vsync off. It was neither a Win64 EXE run nor a hardware iGPU test.
- Both lanes were sequential, one repetition each, fresh profiles, seeded Warrior level 23 Farm wave 20, same seed and equipped iron falchion/ironbound mail/ember sigil; same motion and gameplay code. Only the opt-in Grunt part atlas differed. Warrior atlas was off in both. Audio Dummy; no capture during samples, screenshot at end. Shared cloud host; small differences are not reliably isolated from run-to-run noise.
- Owner log blob at `0474a7e`: SHA-256 `ba98423a1de9b5b86d18f2949aec48c4f19daca88eb9377b4777bec8a22b91ad`. Godot 4.7 editor at 1920×1080, RTX A1000, Warrior Farm 4×: 48 windows, 472.70 s, 21,383 frames, 45.236 FPS, 238.936 simulation steps/s, per-window P95 24.73–99.29 ms, max 201.48 ms, 2151 logged intervals over 33 ms, cumulative contact fallback 79. Not a like-for-like comparison with the VM, or an atlas A/B.
## VM results
| Lane | Seconds | FPS | P95 ms | Draw calls/frame | Steps/s | Mean enemies |
|---|---:|---:|---:|---:|---:|---:|
| Stock | 45.14 | 6.14 | 196.43 | 2062.15 | 122.72 | 7.16 |
| Grunt atlas only | 45.03 | 6.42 | 204.87 | 1115.92 | 128.37 | 6.92 |
On common authoritative ticks 619–6140 (dropping partial boundary frames), mean enemies were 7.152 / 7.156. Stock vs. atlas: 6.137 vs. 6.368 FPS (+3.75%); 2059.83 vs. 1135.68 draw calls/frame (-44.87%); P95 196.43 vs. 206.16 ms. Neither mode reaches 240 steps/s on llvmpipe. This confirms the draw-call benefit but does not show smoother frame pacing or establish an iGPU benefit. Native RTX 4× keeps cadence despite visibly poor frame pacing; do not reduce the simulation step target to hide that.
## Recommended next test
Keep Grunt atlas opt-in. Run an exact Win64 matched A/B on a hardware iGPU or on the RTX device with the same save (stock / Grunt-only), with a repeated reversed order and separate 1080p / 720p runs. Sample simulation work and the rendering bottleneck separately. Track fallback deltas alongside hitches without assuming causation. Do not merge, tag or change defaults based solely on this software benchmark.

## Evidence and independent reviewer handoff
- Win64 package SHA-256: `c0aab25c92cd7818c78f6f693a530962d92297a992546e8551696e6ce27c7f9a`.
- Measured PCK SHA-256: `7a370569952699eaf38570416e82a7e303d7604fd0d5ffa70e0dff873380e200`.
- Owner reference: [pinned RTX log at 0474a7e](https://github.com/rua-den/void-rebirth/blob/0474a7e39254deb5a967a3378d93f6e3f041c819/docs/playtests/latest.log).
- Each lane and the parser exited 0. There was no script/runtime error in either lane. Raw [stock](evidence/frames-off.csv) and [atlas](evidence/frames-on.csv) samples, metadata and session logs are included; no binaries, player saves or traces with personal profile contents are committed. Logs have workspace paths redacted when present.
- To verify, run `python3 evidence/summary.py evidence` from this directory (rewrites the derived JSON) and `python3 evidence/common_ticks.py evidence`. Audit equal seeds, equipment, renderer, switches and common authoritative ticks before drawing conclusions. The included [benchmark](evidence/farm.gd) is only a QA harness; it is not loaded by the game.
- Software-rendered benchmark: **PASS** (two complete samples). Both VM samples miss the nominal 240 steps/s. Physical iGPU/Windows EXE performance: **NOT_RUN**. Real audio and native window lifecycle: **NOT_RUN**. Stock-vs-atlas improvement in native smoothness: **NOT ESTABLISHED**. No merge or release sign-off.
