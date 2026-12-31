# W24 final integrated performance plan builder (NO MEASUREMENT)

Owner: QA plan-preparation lane; base `f001cdea1475bcb74ca1d6dbea77044452a03dc0`. This branch is retired after review of the preparation and transfer into the final qualification checkout. This tool does not schedule a workflow, launch Godot gameplay, execute timing, change the existing runner/validator or change any threshold. Tests are explicitly synthetic only. The 16 routes are historical legal hypotheses; 33 actual registered atlases and genuine final-main evidence are mandatory.

## After all 33 are merged

1. Fetch origin/main and clean-checkout exact final main with this reviewed builder included, verified Godot 4.8 pinned engine and repository bootstrap GUT. Record actual commit/tree, probe SHA-256, executable SHA-256 and actual `--version`. Do not use evidence from old PR trees. Keep evidence and output outside the checkout. Obtain independent Advisor/QA review.
2. Capture genuine final-source stage evidence using the existing `r01-part-atlas-evidence.yml` workflow on that exact commit (every one of the 33 exact IDs). Preserve original artifact folders, source.txt, actual raw PNGs and all motion/region/digest logs. Download original successful GitHub workflow run JSON per run and preserve its SHA-256 and URL; check the run's workflow path, exact head SHA and success. Record independent visual/code review references per profile. The plan builder checks metadata and source bytes but cannot authenticate a copied provider receipt or human attestation: independently compare the workflow receipt to GitHub and artifact provenance.
3. On the very **same Linux X11 machine** that will run the campaign, obtain a non-timed native renderer/presentation receipt from the actual Godot application and its real arena cache state. Read `RenderingServer.get_video_adapter_name()`, `get_video_adapter_vendor()`, `get_video_adapter_api_version()`, `get_current_rendering_method()`, `DisplayServer.get_name()`, actual native window dimensions, cap/VSync and `arena.static_environment_cache_active()`. Do not substitute glxinfo, infer cache, or guess values. A later minimal native Godot probe (no combat clock, no measurement) or a reviewed fixed native stage capture may supply these witnesses. Use fresh isolated save/setting namespaces, same preference as intended campaign. Record exact final-source identity fields and actual host values via `build_plan.host_identity()`; record their canonical hash via `validate.digest_json(host)`. Store reviewed non-timed renderer receipt JSON and SHA-256. It must contain exactly real values for all five identity fields and host/host_sha256 plus `display, renderer, renderer_vendor, renderer_api_version, render_method, window` as [width,height], `fps_cap, vsync, cache`; require 1920×1080, 60, VSync off, GL Compatibility. Review the actual original log/capture that emitted these values. No benchmark arm is allowed to substitute for the receipt.
4. Before freezing, collect fresh genuine matched **headless fixed-only** legal scouts on this same machine: use the existing probe on genuine cold-reopened MvpMain fixtures, no damage/HP injection, wave and seed from `cases()`, and both art modes. Review each actual output and log; keep stock and r01 raw files separate, use fresh isolated user directories. Do not run any timed arms yet. For each row:
   ```sh
   # Set destination and unique XDG dirs for this individual scout.
   # Replace CASE_WAVE / CASE_AREA / CASE_LEVEL / CASE_STRENGTH with cases() values.
   GODOT --headless --path FINAL_MAIN --script tools/visual/grunt_modular_lab/live_game_probe.gd -- DEST fixed CASE_WAVE 16000 --stock-actor-art --area=CASE_AREA --level=CASE_LEVEL --strength-percent=CASE_STRENGTH
   # Repeat with fresh isolated user dirs and separate DEST for --enemy-clarity.
   ```
   Follow `run.py` isolation convention: `XDG_DATA_HOME`, `XDG_CONFIG_HOME`, `XDG_CACHE_HOME`, and `VOID_BOOTSTRAP_ISOLATED_USER=$XDG_DATA_HOME/void-rebirth-test-a03ca4e4a202`; use the same tracked source and pinned GUT. Capture stdout/stderr in `run.log` and original exit status. No `--fixed-fps` or `--r01-mounted` aliases. Retain exact required files plus boss-state.jsonl for final boss waves. Each receipt `scout.json` is written only after actual exit and independent evidence review, using five identity fields, actual host + canonical digest, `kind:"native_fixed_scout"`, observed exit_code, exact flags from `validate.flags(case, mode, "fixed")`, independent reviewer/reference/reviewed true, and `files` mapping every member name to actual SHA-256. Neither manually adjusted trace bytes nor review labels alone qualify; reviewer must verify the original logs and same-host provenance. These scouts are non-measured planning evidence. The existing guarded runner still redoes its legally required fixed pairs for each speed.
5. Write `intake.json` (keys below; no example values pretending to be genuine). The builder calculates target = actual terminal −30, allowing a margin larger than the 4× cap of 20 steps/frame, then requires each assigned profile >=3 distinct live logical ticks during [30,target]. Identical raw authority start/ticks/final/boss-state bytes and actual final rewards required. If the actual final-main evidence differs, stop and revise the legal route envelope before the campaign, not after timing. Lesson Rift's historical 9 ticks are sufficient for this **logical availability** preflight but may be too short for 3 exact common sampled ticks across all 4 timed arms. Report INSUFFICIENT if that occurs; never relax thresholds.

## Intake schema

- `kind`: `native_final_main_intake` (synthetic input is rejected).
- `stage_attestations`: object keyed by all 33 exact IDs. Each member: `directory` relative to evidence root; positive API `workflow_run_id`; `workflow_receipt` relative path to downloaded provider run JSON; `workflow_receipt_sha256` actual digest; `reviewed: true`, nonempty `reviewer`, nonempty `review_ref`. Multiple profiles may refer to the same successful workflow run, but each native artifact directory is unique.
- `renderer_attestation`: reviewed, reviewer, review_ref as above, `receipt` and `sha256` of genuine same-host renderer receipt described in step 3.
- `scout_directories`: exact 16 keys from `cases()` (e.g. a08-w10), each value relative to evidence root with `fixed_stock/` and `fixed_r01/` subfolders. Each contains original probe output and reviewed scout.json described above.
- The builder records complete artifact digest maps for stage validation, validates both paired scouts and full existing final-main stage reader, and emits `plan.json` plus `plan-receipt.json` with review references, immutable digest, same-host identity, route terminal/target and per-profile actual logical availability. No result file or measured values are created.

```sh
python tools/visual/w24_consolidated_perf/build_plan.py --repo FINAL_MAIN --engine ABS_GODOT_4_8 --evidence ABS_EVIDENCE --intake ABS_INTAKE_JSON --output NEW_EXTERNAL_PLAN_DIR
python tools/visual/w24_consolidated_perf/run.py --repo FINAL_MAIN --plan NEW_EXTERNAL_PLAN_DIR/plan.json --evidence ABS_EVIDENCE
```

Both commands are readiness/plan only. Independently review the frozen digest and all artifacts plus current main again. The actual native timing campaign remains separately owner-authorized, sequential same-host ABBA per case; no automation or execution invocation is part of this preparation.

## Synthetic regression

```sh
python -m unittest discover -s tools/visual/w24_consolidated_perf -p test_build_plan.py -v
python -m unittest discover -s tools/visual/w24_consolidated_perf -p test_validate.py -v
```

Historical plan-prep result: 10 diagnostic builder tests and 27 existing validator tests PASS. No actual final-main33 plan exists at this checkpoint; no native measurement, no deployment, no Windows hardware qualification. NOT_RUN for true complete campaign.
