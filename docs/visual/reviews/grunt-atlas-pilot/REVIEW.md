# Grunt part atlas — A/B results

**Decision:** technical prototype PASS; keep opt-in on the lab branch and take it to a real integrated-GPU device before considering default-on. No main merge, release approval, enemy expansion or gameplay change.

- Code and atlas commit: `8c4d3c3f1732cfb6e2883575ffe39ec866ed17dd` on `feature/production-character-lab`; local measured tree `55d68a5e282bb5ef18254add7f26c7e59fa9a97f` is identical to the uploaded Git tree. Default vector; flag `-- --grunt-part-atlas`. Scope and reproduce commands in [README](README.md).
- 544 offline rasterized regions on one 2048×1312 sheet, shared by all Grunts. The regions retain authored palette variants, part pivots and both lit sides where applicable. Raw base-level RGBA8 size is ~10.25 MiB if expanded (not aggregate measured residency). PNG is 605,512 bytes. Triggered hurt flash intentionally uses the original painter instead of baking a color approximation. Other enemy types are untouched.
- [Godot side-by-side clip](Grunt-Vector-vs-Atlas-Godot.mp4) and [pose comparison sheet](Grunt-Vector-vs-Atlas-Contact.png): left vector, right atlas. Both were captured through Godot from the same deterministic 150-frame, 30 Hz visual sequence: idle, mirrored walk, attack, flash and complete death. Linux Compatibility / Mesa llvmpipe, actual 1280×720 before compositing, enlarged 2.2× for inspection. Byte-identical transform/feet/HP anchor/action trace SHA `14c679177b8f7874f59b637743fe8f8266a23e6a1ea98515840b4dd6703fcccf`. No obvious pivot drift, seam separation, lost eye or tint in these samples; slightly softer edges under enlarged/rotated views. **Not pixel-identical, not owner-approved visual acceptance.** The trace proves parity of sampled presentation commands, not exhaustive gameplay proof.
- Clean source import, full MP4 decode, and pinned GUT 9.7.1 targeted V04/V09: **84/84** with atlas off and **84/84** with atlas on. For B only, the untracked local CLI getopt forwarded all arguments except the atlas flag to GUT, since GUT rejects unknown user flags. Godot still received and enabled the flag; the pinned addon was restored afterward. The prior V0.9.8 721-test certificate should not be relabeled a new all-suite pilot run.

## Frozen fixture: repeatable savings, not game FPS

The measured scene is the same bare label/stage with ordinary Grunt EnemyView nodes paused in their original poses; no arena, gameplay, hurt burst or live animation processing in the timing window. Draw counts are total means including the label. Linux order A/B, B/A, A/B (three paired short windows, ~2.35 s each), uncapped, 1280×720 client; report median of trial statistics, not averaged percentiles.

| Grunts | Vector calls | Atlas calls | Linux median trial median ms, vector → atlas | Windows job median trial median ms, vector → atlas |
|---|---:|---:|---:|---:|
| 1 | 187 | 5 | 17.57 → 13.10 | See raw |
| 5 | 931 | 21 | 31.20 → 12.07 | See raw |
| 10 | 1861 | 41 | 52.81 → 23.74 | 46.45 → 4.20 |
| 20 | 3721 | 81 | 88.97 → 17.18 | 97.83 → 5.53 |

At ten Grunts, **97.8% fewer draw calls in this fixture**, consistent across three Linux and two Windows pairs. Windows used a same-host, exact package PCK with pinned 4.7.2 Windows Godot, ANGLE / Microsoft Basic Render Driver. The 1280×720 request became an actual **1028×720 client** on the Windows VM, same A/B; don't compare absolute timings across Linux and Windows. The raw Linux timings vary: wall-time results are directional rather than a promised speedup for hardware laptops. The atlas preserves existing animation/joints, so the draw improvement does not eliminate the CPU cost of sampling them.

## Real mixed Farm: encouraging, smaller gain

One within-host paired real-time Warrior Farm 4× test, exact audited Windows PCK, actual **1920×1080 client**, ANGLE software, same isolated level/gear/seed, existing floor cache and player ink both ON. Twenty seconds each after five-second real warm-up plus the minimum seed tick. Other mobs still use vector; Grunt flashes still fall back to vector. No frame-by-frame identical live workload: both peak at ten enemies, but mean live enemies were 6.53 vector / 6.13 atlas. Only the Grunt renderer was switched. Do not project a frozen result onto the full scene.

| Metric | Vector | Grunt atlas |
|---|---:|---:|
| Weighted FPS | 9.92 | 11.94 |
| Mean draw calls | 2005 | 1087 |
| P95 frame time | 146.18 ms | 117.58 ms |
| Simulation steps/s, nominal 240 | 186.78 | 213.40 |
| Contact fallback delta | 30 | 31 |

That is about **46% fewer draw calls**, **20% higher FPS** in this one paired software-VM window. Still not smooth or full-speed 4×. No physical iGPU or RTX device evidence, no shipping hardware minimum and no audio proof. There is not enough evidence to convert all enemies or turn this on by default.

Evidence: [durable intervals and selected metrics](bench-intervals.json), [Windows Actions run 49349529970](https://github.com/rua-den/void-rebirth/actions/runs/49349529970), [frozen raw artifact](https://github.com/rua-den/void-rebirth/actions/runs/49349529970/artifacts/16788399616), [live Farm raw artifact](https://github.com/rua-den/void-rebirth/actions/runs/49349529970/artifacts/16790780647). The Win64 package and payload hashes were independently verified by the Windows jobs against their newly generated receipts. Build from the pinned code or reviewed tree, not from a moving ref.

**Next:** compare the opt-in pilot against vector on a physical Windows iGPU laptop at the same client size. Check gameplay scale and near-zoom art, live FX and hurt bursts, and true 4× throughput with at least 120 seconds steady per lane. Use that plus owner visual approval to decide the pilot gate. Only then select another common enemy if additional optimization is needed. No wholesale sprite conversion.
