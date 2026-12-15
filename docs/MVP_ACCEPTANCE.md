# V1 Foundation — acceptance and release ledger

Updated 2026-12-15 against owner-approved merged source `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`. This is the current status ledger; older reports and specs retain their original evidence and criteria. See [PR #1](https://github.com/rua-den/void-rebirth/pull/1) and [branch/ref audit](https://github.com/rua-den/void-rebirth/pull/1#issuecomment-7723792259).

| Gate | Verdict |
|---|---|
| Architecture foundation | GO — bounded P1 issues resolved; no confirmed open P0/P1 from merge review |
| Development integration | GO — merged main, identical reviewed tree, post-merge CI success |
| Public V1.0 release | HOLD — device, package and acceptance evidence incomplete |

## Source and verified automated evidence
- Merged main: `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`; reviewed PR head `9db15bcda3f9fb00d18f476b4228f308c2ba70eb`. Identical Git tree `3c0322f365c223512e67a5ae145366c6a665de24`.
- Pre-hardening comparison baseline `40379bdf2a51bb21e9d7c88fd1d7bf83fb51710f`; final runtime-changing commit `a3d4bd11083b39981659344ec44c5169793d9475`. These are comparison pins, not current main.
- [Post-merge CI](https://github.com/rua-den/void-rebirth/actions/runs/49465088821) / [artifact](https://github.com/rua-den/void-rebirth/actions/runs/49465088821/artifacts/16844412011): ZIP SHA-256 `fd32673bc1410487292f915ca5ce5584765bfabb51c9caeb1a4fef9b7f0021cf`; checksum and CRC verified. Root result reports exact clean main, Linux, Godot 4.7.2, GUT 9.7.1. 731 canonical executions across 29 suites + 2 F00 = 733, zero failures/errors/skips in root JUnit. Static foundation guard (369 tracked executable/resource text files), 8 release-policy tests, clean import, headless bootstrap and normal-launch smoke PASS. Six expected-negative-control detectors PASS. Runner reports automation PASS and feature BLOCKED pending target Windows visual evidence and independent criterion-level verification.
- F15 same-candidate trace comparison for both classes, 1x/2x/4x and observer on/off: PASS, 121 ticks, seed 648371. Warrior SHA-256 `5a9308b64d7a5e8364e909dce1f16c3a774eccce654823559bc8e48d02b74fcf`; Mage `70f78f2d7d8301f9fee61feb6797e9bf3ec35735c0acb80d794aaf78bf2b361b`. Not cross-revision parity. Domain and persistence blobs unchanged by hardening relative to RC; static comparison is not executable parity.
- F07 canonical 30-wave/boss/farm fixture passes. Do not confuse this with ordinary progression matrix. Earlier [V0.9.1 review](visual/reviews/integration-v091/INDEPENDENT_REVIEW.md) contains earned progression/rendered evidence at its own SHA. Seed-1 retry failures in the [original acceptance ledger](https://github.com/rua-den/void-rebirth/blob/3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158/docs/MVP_ACCEPTANCE.md) are historical, not proven current blockers or proven closed by this CI.

## Implementation versus full acceptance

| Area | Integrated / exercised | Remaining criterion evidence |
|---|---|---|
| F00–F06 | Toolchain, contracts, combat, targeting, movement, session and both idle sources; tests pass | Target Windows rendered launch and observations |
| F07–F09 | Conquest, boss/enrage, retry, world placeholder and farm; canonical/boundary tests pass | Ordinary seed matrix, sustained native farm/reload |
| F10–F12 | Loot, 24-item pack, 3 equipment slots, EXP/level | Actual item/level feedback and approved balance matrix |
| F13 | Independent profiles, save recovery/checkpoints; regression passes | Full crash matrix, exact package reload and actual old-profile compatibility |
| F14 / V01–V11,V14 | Normal UI, live rig, gear, enemies, environment, audio and cues; tests pass | Owner criterion-level visual acceptance, native 1080p/720p, audio |
| F15 | Integrated facade, lifecycle/source and same-candidate trace tests pass | Cross-revision trace, ordinary conquest for both classes/seeds, remaining crash and first-session observations |
| F16 | Profiling, telemetry and prior tuning exist | Approved balance and target-device performance matrix |

See [feature index](features/INDEX.md) and [visual implementation status](VISUAL_UX_OVERHAUL.md).

## Native evidence and limitations
- [Owner editor log](https://github.com/rua-den/void-rebirth/blob/0474a7e39254deb5a967a3378d93f6e3f041c819/docs/playtests/latest.log): RTX A1000 laptop, Compatibility, 1920x1080, Warrior Farm 4x. Weighted 45.24 FPS, 238.94 steps/s over 472.70 s; hitches above 33 ms 10.06%. Owner reported playable, not explicit acceptance of a revised performance floor. Not exact final EXE or sustained both-class matrix.
- [Software VM report](visual/reviews/v1-foundation-vm-farm/REVIEW.md): llvmpipe, common-window stock vs opt-in Grunt FPS about 6.14 vs 6.37, draw calls 2059.83 vs 1135.68. Atlas-on exit warned of six ObjectDB instances leaked. Not physical iGPU evidence or stock gameplay leak proof.
- Keep stock default; `--grunt-part-atlas` and `--warrior-body-atlas` independent opt-ins. Preserve logical 1920x1080, speed/tick contract and matched workloads. No dedicated GPU minimum requirement.

## Smallest remaining release actions
1. Pin clean foundation revision unless explicitly reselected. Use [Win64 packager](../tools/release/build_windows.py); verify actual ZIP/PCK, resource audit, hashes, required atlas resources and exclusion of labs/docs/tools/tests. Final export/audit NOT RUN in merge review; old RC hashes are not the final package.
2. Execute matched pre-hardening vs selected final runtime traces with identical engine/fixtures/seeds, both classes, 1x/2x/4x, lifecycle, rewards/save. Document intentional duplicate-retirement fix separately. NOT RUN for this baseline pair.
3. Milo: physical Windows iGPU exact EXE stock first. Owner/QA: native RTX lane. Both classes 1x/2x/4x, 1080p reference and separate 720p readability lane; repeat steady farm lanes at least 120 s after warm-up. Record actual client size, GPU/driver, frame intervals/FPS/P95, simulation steps, live enemies, audio and save/relaunch. Exact final native device gate NOT RUN.
4. Complete remaining D08 ordinary progression/balance, representative/worst workload, crash/recovery and first-session observations. Owner explicitly accepts a revised performance floor or meet existing target.
5. Record exact release source/package hashes and independent criterion verdict. Owner approval for public release; development need not wait.

Requested foundation tag `v1.0-foundation` is not created as of this update; no public release. [Roadmap](ROADMAP.md) / [active QA handoff](visual/MILO_HANDOFF.md). This docs synchronization does not execute additional gameplay/native tests.
