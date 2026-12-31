# Independent W24 qualification-readiness QA (no performance measured)

This evidence-only branch is based on merged main `901c74587b7199bb5fb0c2e2ef30b4424a27b8f3`. Candidate [PR76](https://github.com/rua-den/void-rebirth/pull/76), initial exact head `6886e773a7193a6ef8a71bd930c14e80329d083b`, tree `00ada5adb0379a21b8365bc2dec3e14402b6f74a`. All five changed source blob IDs matched a clean independent checkout. **Initial verdict: HOLD, eight semantic validation gaps.** No new art, actual timing/benchmark, or physical-device claim; the actual source remains 24/33 R01. This QA evidence branch never merges into product main.

## Initial exact observations

- Developer synthetic suite 15/15 and independent [43/43 semantic mutation controls](initial-controls-6886e77.json) passed; clean headless import and Godot 4.8 `--check-only` parser passed.
- A deliberately false native plan listing all 33 IDs against actual merged base 901c7458 was rejected at the real registry gate with exit 2, `24/33`, in all three entrypoints: `validate.py readiness`, `run.py` default, and `run.py --execute` using a nonexistent engine and a reserved nonexistent results path. No engine launched, and no results directory created.
- Historical #74 [native artifact workflow](https://github.com/rua-den/void-rebirth/actions/runs/52898556953), profile artifact IDs 18301684689, 18302443153, 18302576069: three genuine previously reviewed staged ZIPs (96 native PNGs) accepted by the complete PNG decode and raw crop identity parser. A clearly synthetic header-only damaged copy with all affected receipts re-signed was rejected as truncated. This tests only the historical artifact reader, not current 33-profile readiness.
- Six real historical fixed route pairs from [QA #75](https://github.com/rua-den/void-rebirth/tree/8b0ad656a52f528b8b0e189e83cb5b3758d6c846/docs/visual/reviews/w24-hostname-qa) (A06 W14/W21, A07 W10/W21, A08 W10/W21; 11,668 ticks and 58 receipts per arm) accepted by fixed-pair parser. Raw historic data unchanged; fresh outer receipt wrappers were explicitly synthetic diagnostics, not new timings.
- [Headless observer fixture](observer-headless.gd), 69 checks: actual all 33 stock profiles, actual 24 integrated R01 profiles, typed death live→dying retention of exact atlas counts, cache pruning, procedural-only Charger rejected. It never calls `timed_pass`, never starts the game clock, and does not capture performance.

## Initial semantic RED controls

[Eight re-signed synthetic semantic attacks](initial-semantic-red-6886e77.json) all escaped the initial validator: zero steps while tick increases, step count beyond accumulator cap, wall interval greater than process duration, pipeline work greater than elapsed frame, all four arms wrong wave, fixed same-tick live profile mismatch, both empty and both truncated boss traces. Even though output remained uncertified, these incorrectly reported matched evidence/fixed authoritative parity. Independent QA withheld GO and asked Developer to correct those checks. Final candidate must run negative controls again and preserve actual prior proof compatibility.

## Reproduce against the exact original candidate checkout

```sh
python -B independent-controls-initial.py /path/to/exact-candidate/tools/visual/w24_consolidated_perf
python -B independent-semantic-controls.py /path/to/exact-candidate/tools/visual/w24_consolidated_perf
```

The second command intentionally returns 1 on the original SHA; final fixed version must reject every mutation and return 0. Synthetic fixture generator is from the candidate test module but mutations and expectations were written independently, updating affected file hashes so semantic checks are actually exercised. Never interpret any invented diagnostic timing value as a real measurement.

For actual non-timed rig observer test, copy `observer-headless.gd` into a disposable candidate checkout root as `independent_w24_observer.gd` after checksum-pinned Godot clean import. Run `godot --headless --path . --script independent_w24_observer.gd` using an isolated data home. This diagnostic specifically expects the 24/33 source checkpoint; it is not a future 33/33 atlas qualification.

## Corrected exact candidate (readiness only)

Final corrected candidate examined independently: `ff61a162736518ca8d5cfaeeafb5981298f012b1`, tree `3d663cec6b87ae77f9890a8392ce90edab269ae1`, based on `901c74587b7199bb5fb0c2e2ef30b4424a27b8f3`. The probe Git blob `aeb41bca3ee959b5bc7cebe0a8b0bb469c3a3d63` is unchanged from the original candidate. No product-code edits are present in this QA proof branch.

* **27/27** exact candidate's synthetic validator unit tests passed locally. Independent [43/43 controls](final-controls-ff61a162.json) passed. Updates to the independent mutation script preserve realistic receipt chronology and adjacent tick deltas; grouped-only and single-tick overlap are explicitly `INSUFFICIENT_MATCHED_NATIVE_COHORTS`, not a shape-error shortcut or a performance result.
* **10/10** [re-signed semantic attacks rejected](final-semantic-ff61a162.json), all eight original RED now GREEN: zero delivered steps against advancing ticks, impossible accumulator steps, wall intervals larger than entire receipt, pipeline larger than receipt, impossible pipeline in a later measured frame, wave mismatch, fixed sampled live identity and exact count mismatch, identical empty and truncated boss-state files. All files' changed hashes were re-signed by the independent script. No native timing was fabricated or collected. Narrow live equality is supported by `EnemyLayer.render` mirroring current snapshot IDs synchronously and `ArenaView.render` explicitly deferring only interpolation; dying can lag, so only whole-route known ID membership is required for dying actors. Aggregate synchronous pipeline is bounded by the receipt; subsequent measured frames are additionally bounded by same-frame wall interval. First sample uses receipt bound only.
* Exact Godot pinned [parser](final-parse-ff61a162.log) and actual non-timed [observer fixture](final-observer-ff61a162.log) re-ran; **69/69** checks, stock all33 and actual integrated24, with procedural-only Charger rejected. No measured dispatch occurred.
* The actual native graph remains **24/33** R01. All three [dispatch refusals](final-readiness-gate-ff61a162.json) return exit2 for asserted 33 profile plan, prior to opening an engine, including explicit execute with a nonexistent engine. No result directory was created. Remaining nine: Briar Hart, Caster, Charger, Encounter Rift, Herald of the Void, Lesson Rift, Phaser, Rift Keeper, Weeping Stag.
* **12 genuine historical fixed pairs** accepted by corrected [trace reader](final-historical-ff61a162.json): six baseline and six candidate route pairs of PR75, 23,336 paired logical ticks, 116 paired receipts; 24 actual historical fixed arms, no changed historical payload, only synthetic diagnostic wrappers around archived files. This is reader compatibility, not a fresh runtime campaign. The [three historical staged native artifacts](final-native-parser-ff61a162.json) (#74 actual 96 PNGs and crop receipts) likewise pass and the deliberately re-signed truncated PNG rejects. Historical source evidence is not final-main roster qualification.

Reproducible independent checks against the corrected candidate (synthetic diagnostic only):

```sh
python -B independent-controls-final.py /path/to/exact-candidate/tools/visual/w24_consolidated_perf
python -B independent-semantic-controls-final.py /path/to/exact-candidate/tools/visual/w24_consolidated_perf
python -B historical-fixed-reader.py /path/to/exact-candidate/tools/visual/w24_consolidated_perf /path/to/archived/pr75/fixed-pairs
```

**QA local readiness/tooling GO; canonical exact-head workflow [52922834340](https://github.com/rua-den/void-rebirth/actions/runs/52922834340) still IN_PROGRESS at receipt creation.** This is NOT a final merge recommendation until the full canonical gate passes and existing review is confirmed. Actual full-33 performance dispatch/measurement, physical Windows/GPU performance and runtime optimization verdict: **NOT_RUN / NOT QUALIFIED**, intentionally blocked until all33 merge and final-head actual staged evidence qualifies. No timing, FPS, regression speed, memory, GPU, or optimization claim is made here.

## Final canonical gate — independent QA GO (readiness only)

[Exact workflow 52922834340](https://github.com/rua-den/void-rebirth/actions/runs/52922834340) completed success, all four official jobs SUCCESS. Independent readback of all four actual raw artifact ZIPs verified checkout `f591579e01f132406c8459f71b2678e77444f5ec` (GitHub synthetic merge, candidate → merge diff empty), clean checkout, 131 distinct registered suites, 2,966/2,966 passed JUnit testcase identities, **209,547** actual assertion counters, **28/28** intended negative detector controls from child failure receipts, and no duplicate suites. [Complete raw artifact IDs, SHA256, per-suite XML digest, counts, acceptance and controls](final-canonical-ff61a162.json). Exact PR head `ff61a162736518ca8d5cfaeeafb5981298f012b1` and base `901c74587b7199bb5fb0c2e2ef30b4424a27b8f3` re-read after official success.

**Final independent QA verdict: GO to merge this readiness/tooling candidate only.** This supersedes the in-progress canonical line above. **Actual production performance NOT_RUN**; 24/33 gate rejects now. No performance, FPS, GPU, or physical Windows qualification claim. Canonical feature verdict remains BLOCKED for target Windows human visual evidence; that is not hidden by automation PASS. The QA evidence branch remains separate and is not a merge target.
