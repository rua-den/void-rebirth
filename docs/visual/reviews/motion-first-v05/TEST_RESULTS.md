# V0.5 exact-SHA test results

Candidate `f417f718f2a5add70829ddf6a989cccc40ede09b`, fresh detached checkout, Godot 4.7.2.stable.official.ed1daf0bf (Linux Compatibility; rendered with Mesa llvmpipe OpenGL). No implementation changes were applied.

| Criterion | Verdict | Executed check |
|---|---|---|
| Pinned clean import | PASS | Fresh no-atlas editor import exit 0; exact SHA lab and ordinary main boot exit 0. No engine errors/warnings in headless logs. |
| V0.5 no external character art | PASS | No optional atlas in clean checkout; both new rig scales and old committed V0.3 reference still render. |
| Optional V0.4 middle reference | PASS (V0.5 only) | Atlas SHA `9c4ea0dd04a849c9587bd8e6cc55d4cd64ab0b591db6d4621919ab159bc9b6ff`, 1536×1152, imported, all 12 correct atlas rects in both rows/facings. No historical V0.4 loader fix. |
| Provided smoke | PASS | 3,606 sampled poses, peak 10.8772802352905, zero failures. |
| Actual Bone2D/Marker2D transforms and mirror | PASS | 15 actual registered bones, eight named markers; all eight checked through 602 exact Godot action samples both faces, max residual 0.000036 px, mirror residual 0. Independent additional 8,886 dense rig samples + 200 derivative boundary probes; segment residual ≤0.0000531 px and finite leg reach ≤142.9235/152. |
| Foot contact, flight, Run wrap | PASS (preview) | Sole support error against belt ≤0.00000336 px; peak flight 10.87728; both mirrored; no gameplay movement inferred. |
| Pause, mirror, scrub, step and speed | PASS (lab) | Space freezes/resumes; synthetic native viewport mouse input activates timeline, ±1/60 s buttons, Mirror, Sword, Joints, Belt, Action. Actual selector signal plus deterministic delta verifies 0.25/0.5/1/2/4×. External test harness only, not source modification. |
| Handle origin, sword direction, mirror | PASS for geometry | Actual marker and pivot match wrist, zero positional residual; mirrored tip radius error ≤0.0000301 px. Foreground look under a separate visual gate. |
| Action entry/exit velocity / action quality | **FAIL** | C0 within 0.046 px internal and 0.092 wrap at ±0.1 ms, but derivative changes sharply. Visual analysis finds low weight transfer and sword/face overlap. See action report. |
| Canonical regression | PASS | Exact clean result, dirty=false; 17/17 suites, 47 scripts, 428/428 tests, 6,137 assertions, plus F00 2/2 and 7 assertions; six negative detectors behaved as expected. Headless and MVP startup passes. Feature-level BLOCKED is the canonical Windows visual / criterion policy, not an automation failure or permission to lock visuals. |
| Native Windows, target-GPU pacing, real gameplay action integration, equipment families, owner sign-off | NOT_RUN | Linux QA only; no false extrapolation from preview or no-art startup. |

Clean regression result SHA-256: `b07a55d176e6102b075d164419e9220f27671df02e42444a935277137236d019`. [Execution and capture recipe](execution.txt).
