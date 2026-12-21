# W2 validation record

## Scope and reproduction

Owner archive root `D:/stu/void-rebirth-recovery/20261218-1555`. The Windows engine was Godot 4.7.2 stable official ed1daf0bf with GUT 9.7.1. All game runs below use disposable user directories. Never run a historical test driver against the owner's profile.

Run the repository checks from an exact clean checkout. The workflow uses Ubuntu 24.04 with Python 3.12.16. The original bootstrap workflow is the only permanent workflow. Its push and PR targets are `main` and `develop/v1.0.1`. The development gate uses the original deadlines, JUnit validation, smoke and detector controls.

```sh
git rev-parse HEAD
git status --porcelain
python tools/bootstrap/setup.py --engine
python tools/bootstrap/check.py
```

## Baseline on Windows

At `9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1`, the canonical command exited 1 at F07_CANONICAL after the first 16 suites. The 30-wave test exceeded the 120-second deadline. A separate rerun with a diagnostic 420-second budget passed in 163.671 seconds. This leaves the original timeout recorded as a failure. See `baseline-qa/canonical/result.json` and `baseline-qa/f07-diagnostic/`. Separate continuation covered F08, F09 and V01–V03. A partial exploratory run in the regression worktree also ended early in DEMO1. Neither partial run establishes full Windows parity.

- `baseline-qa/priority.log` records 78 passing tests across owner playtest (14), skills (28), earned mastery (12) and Rank I (24). `polish-exits.log` records six passing motion and equipment scripts.
- `baseline-qa/render-1280x720-flow-v2/` and `render-1920x1080-fullscreen/` hold five PNGs each. The probe used mouse events through menu, Pack, Equip, Start, 1×, 4× and Return. Windows Compatibility on an NVIDIA RTX A1000 Laptop GPU advanced from ticks 83 to 424 and 86 to 386 respectively. Both exited 0. The first probe compared the wrong equipment field. Its failed logs remain alongside the corrected read-model checks.
- `group2-retry/` holds eight passing cases with 684 assertions from the historical `6426ba3` overlay. Restoring the harness's missing `MAIN_SCRIPT` constant in a disposable copy resolved the first parse failure. These cover five families, Wand sidestep, Slingshot interception and target loss, and Dagger interruption and range.
- The baseline Win64 ZIP passed the existing export audit, two headless launches and a rendered startup in isolated directories. The first engine-version probe timed out. The pinned engine in the recovery worktree passed.

## Controlled comparisons

Candidate `8e8aaa9bf9e5621552831da9f778f47465200d00` passed clean import, viewer self-test, 28 skill-panel tests, a first cadence check and 54 W1 isolation prerequisites. The W2 launch smoke created five starters for char_1 with six legacy file hashes unchanged. See `test-8e8aaa9/round/result.json`. The initial cadence test could have passed identical misses. Review required a direct positive damage witness and clearer branch guidance. See the later checks below.

| Check | Evidence and result |
|---|---|
| Old writer to new reader | `45ceac24eb0f52824f28c028fc5f343b936c0f39` produced a real isolated primary and backup, 95 assertions. The historical bridge from `0a4c1f6` cold-read the pair on the candidate with no launch flag, exit 0. Reserve 225, Wand 28000 and Sword 17 survived in stored units. Primary, backup and legacy bytes stayed unchanged. See `predecessor/evidence/producer.xml` and `predecessor/read-8e8aaa9*/bridge.log`. |
| Live cadence | The unmodified test and runner from `ec74a2ad` ran over the candidate's imported project in a disposable overlay using the literal reward alias. All 16 combinations of 1×–4× and 30/60/120 Hz or jitter reached 480 ticks with matching event traces, two swaps, three reward receipts, decoded saves and cold reopen. GUT exit 0, 1,408 assertions in `live-matrix/matrix.xml`. Cross-run byte parity **failed** with five raw JSON variants. The historical proof attributes variation to object key ordering. Decoded graph equality and unchanged bytes on each reopen are separate checks. |
| Atlas viewer | `viewer-8e8aaa9/` contains actual Compatibility output at 1280×720, 150 frames and a passing self-test. OS-level Explorer drag/drop remains NOT_RUN. The viewer is an editor tool and remains outside the game export. |
| Earlier G6 and pacing | Controlled Linux evidence for `9bbb8a4` survives in artifacts 17202773029 and 17205111884. Organic Wave 10 attempts 17205783099 and 17207496765 stopped before gameplay with launcher validation and window/profile failures. No organic pacing or D39 result follows. |

Repeated short quits sometimes report 2–4 ObjectDB instances at exit. These warnings remain visible in the logs. Physical Windows iGPU qualification, sustained performance, the full public release/audio matrix and final G10 approval remain open. A test of shot direction does not authorize held Slingshot art, icon or recoil animation.

## Reviewed integration

The independent QA report for `5f84eef79ad5f5d38ddd7f9dca89c5bc1d7badc0` covers **69 of 69 tests and 9,432 assertions**. The registered Skill Panel (29), shared SimulationHost cadence (1), earned mastery (14) and Rank I (25) suites all exited 0. Each cadence cell now checks the chosen player's accepted action, positive damage to its specified target and zero rejected intents. No user arguments were passed to GUT. The Slingshot active test moves the target from just left of the player to the right before arrows 2 and 3, checking the frozen flight direction and rig through the action. This exercises the projected rig in a controlled host. The viewer passed its normal self-test and rejected a missing `--record-dir` value with the required error and exit 1. See `test-5f84eef/round/result.json`.

Review identified that copying a death with no origin failed to test the private step identity. The only subsequent code change moved this rejection check beside an authentic positive airborne Wand kill and counted the environmental victim separately. Independent static review of `9fb66ec..c22ca69` and retest of the exact corrected revision passed. The environmental test retains its earlier combined name. See `test-c22ca69/round/result.json` for clean import and all 14 earned mastery cases, 537 assertions, exit 0.

The development integration at `c22ca69b81e6ef7af81f325b8e9867ca9704decb` passed the cold bridge again. The same historical F5 overlay passed all 1,408 assertions again in `live-matrix-c22ca69/`. All 16 cells had trace SHA-256 `342c2979673e1dd0872643621e5413190f70c6328cb2a08b766e19ed90a8c4c5`. Five byte variants remained. Both rendered menu → Pack → Sword → Conquest → 4× → Return flows exited 0 on Windows (720p ticks 81 to 407 and fullscreen 1080p ticks 84 to 421). See `test-c22ca69/render-*/`. Production game, assets, project and export preset match the audited W2 base byte for byte.

Win64 export command, using the pinned engine and templates outside tracked source, was as follows.

```powershell
$archive = 'D:/stu/void-rebirth-recovery/20261218-1555'
python tools/release/build_windows.py --godot .tools/godot/Godot_v4.7.2-stable_win64_console.exe --templates-archive "$archive/Godot_v4.7.2-stable_export_templates.tpz"
```

The integrated ZIP under `build-c22ca69b81e6ef7af81f325b8e9867ca9704decb/` passed the same-preset archive audit with SHA-256 `3a81d2ba947605d2e9fe4f5c2ae2986d21549483eb3f3fef15163e8cda3a9bb7`. The export receipt ends at packaging. Separate `launch-1.log`, `launch-2.log` and `game.log` record two headless starts on the same disposable profile and a rendered 720p startup. All three reached profile_ready and exited 0.

## Canonical CI and closeout

[Run 50267586079](https://github.com/rua-den/void-rebirth/actions/runs/50267586079) completed successfully at the exact integration SHA on a clean checkout. The downloaded [artifact 17214600082](https://github.com/rua-den/void-rebirth/actions/runs/50267586079/artifacts/17214600082) matched GitHub's SHA-256 `502c403b7d797c446fef28c9bc1d0ff34d3918e8d984e7f885d857f5dea034fe`. The owner copy is `verified/17214600082.zip`.

| Check | Result |
|---|---|
| Static foundation and release checks, clean Godot import | PASS, exits 0 |
| Normal fixture and manifest | Two normal fixture tests plus 1,225 passing cases in 55 registered suites, including 262 cases in 22 W2 suites. No failing or skipped registered cases. F07_CANONICAL took 37.652 seconds on the Linux runner. |
| Headless scene, MVP and W2 product launch | All three exits 0 |
| Detector controls | PASS for all six. The intentional assertion failure, zero tests, timeout, missing and wrong engines, and mismatched manifest each exited 1 as required. |
| Automation vs feature acceptance | Automation PASS, exit 0. The harness retains its separate feature verdict **BLOCKED** pending target Windows visual evidence and independent criterion-level verification. This record does not grant feature sign-off or a public release. |

The following documentation commit closes the branch inventory and records these results. Use its own Actions run and full-SHA package receipt for the exact closeout revision. The external `verified/` directory stores both run records and downloaded artifacts. An earlier run cannot certify a later commit.
