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
