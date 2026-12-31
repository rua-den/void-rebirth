# Dormant hosted W24 qualification, two independent gates

This is a QA-only continuation of `b08665999c477d8323dc826aa6da88667b52458a`. Existing final-main `run.py` and `validate.py` are unchanged. NO launch request or approval files were created, no workflow dispatched, no actual renderer/scout/timed runs made. Synthetic hosted safety tests 11/11, builder10/10 and validator27/27; YAML syntax and branch/path trigger confirmed. Actual hosted flow/Godot identity script compatibility are NOT_RUN until reviewed and authorized.

## Before launch

1. OC/Advisor/QA must approve this precise QA branch checkpoint and verify genuine final-main 33-part registry and complete fresh stage evidence from the actual main push of the approved art integration. Do not manually duplicate the main stage workflow. Run API metadata must have final main SHA and successful `r01-part-atlas-evidence.yml` path. All 33 exact profile artifacts are required, with provider archive digest, original source.txt final commit/tree, 660 motion rows and all raw native PNGs. Historical PR evidence cannot substitute. Review each original stage witness independently; record reviewer/review_ref. Final main must have exact 33 registry and stock+R01 compatibility before manually authorizing the single hosted campaign.
2. Verify repo state and the parent SHA of the proposed launch commit. On branch `qa/w24-final-plan-prep`, the **only** next change must be addition of `docs/qa/w24/HOSTED_CAMPAIGN_LAUNCH.json`. Do not create it while these instructions are being reviewed. Its future fields are:
   - kind = w24-hosted-explicit-launch-v1
   - source_commit, source_tree = actual final main exact Git IDs
   - stage_workflow_run_id = actual completed successful main stage workflow numeric ID
   - stage_reviews = mapping of all exact33 profile IDs to objects containing reviewed true, reviewer, and original independent review_ref. No placeholders.
3. The dormant workflow uses exactly that branch + path push trigger; there is no workflow_dispatch and no PR or generic push trigger. Requires first run attempt, added-only single file diff from parent, one Ubuntu 24.04 job, 330 minute limit, noncancelling concurrency, read-only contents/actions token. Do not reuse the launch file or rerun failed jobs. QA source branch and final main are frozen throughout the run; any advancement is a hard stop. Independent review must recheck that pinned actions and source branch do not change. No scope to merge QA-only workflow into game main.
4. Same native Xvfb job throughout. Bootstrap pinned Godot/GUT from final main. Host is the actual hosted Linux software-rendered configuration (LIBGL_ALWAYS_SOFTWARE=1); physical GPU/Windows remain NOT_RUN. The job archives only disposable test witnesses, not user data directory or caches. Verify current source against actual remote ref, 33 registry, Git tree, engine/probe SHA, and identical final-main validator/runner bytes. All GitHub API calls are restricted to this repo; signed artifact redirects do not receive Authorization or permit further redirects.

## First step: actual prep, no performance timing

- Download paginated original stage archive ZIPs via exact run artifacts API; check provider digest against original ZIP bytes and retain both. Extraction fails closed on aliases, duplicates, path traversal, non-regular entries, oversized archives; parse exact stage source.txt and profile from genuine motion rows. Validate original raw artifact content with the existing full native stage reader.
- Disposable tracked final-main copy, patched identity probe only within that disposable project. Both art modes across all16 route fixtures: establish actual authored arena through existing setup, disable clocks, wait one native rendered frame, require zero logical ticks before/after; report actual Godot display, adapter/vendor/API, GL Compatibility, 1080p viewport/window, cache state, 60 max cap, VSync disabled. Require identical identity settings across all areas and both modes. No timed frame sampling. The original tracked probe remains unmodified for actual scouts/benchmark.
- Run each 16 paired ordinary fixed headless stock/R01 scouts using actual reviewed original probe, separate isolated test namespaces and recorded exit code/log. Never run timed arms in prep. Preserve fixture files and unreviewed receipt (reviewed false), source and same-host digest. No automatic retry. Source/probe/host/raw stage/scout/identity evidence digest map locked in prep-lock.json.
- The prep artifact is published before approval wait. Independent QA and Advisor inspect actual renderer and fixed evidence, including real stock/R01 authority bytes and required IDs before guarded target; source identity, provenance and original stage screenshots, fixture legal completion, reward/boss traces. Lesson Rift9 historical logical ticks may be enough to preflight but not enough for 3 matched exact native cohorts at4×; no tuning/retry to force result.

## Same-run approval files (future, explicit)

Only OC may publish after real Advisor + QA reviews. Use **separate** branch `qa/w24-final-approvals`; approval file names follow `docs/qa/w24/approvals/<actual run ID>-prep.json` and subsequently `<actual run ID>-plan.json`. A native preparation review is not performance approval. No approvals are included in the prep branch; wrong or stale JSON fails closed immediately. No gate content may be interpreted as code or shell. Polling is bounded 25m first and15m second with exact repo ref and commit-anchored JSON read.

Both gate objects have exactly:
- kind = w24-hosted-gate-v1
- phase = prep or plan
- run_id = current hosted workflow numeric ID, attempt=1
- source_commit and source_tree = exact final main identities from locked evidence
- host_sha256 = same job's actual host digest
- prep_lock_sha256 = SHA-256 of prep-lock.json raw bytes from artifact
- advisor_review_ref and qa_review_ref = the actual independent reviewed evidence references (nonempty strings)
- for phase plan only: plan_sha256 = frozen canonical JSON digest from plan-receipt.json, not SHA of pretty-print file.

Retain original gate blob and commit. First gate seals genuine per-scout/renderer review refs from the approved evidence only, builds plan externally from QA helper against clean final main, and uploads exact frozen plan and receipt. Second gate approves the exact immutable plan digest, prep, source and host. Both gates recheck locks after waiting. Source/engine/main/QA refs and plan digest rechecked immediately before an exclusive once-only dispatch marker and a **single** invocation of final main's existing guarded runner. No retry or threshold adjustment; runner gates all actual final main source/stage/fixed arms. Timing and coverage verdicts are produced by unchanged validator; all matched results still need independent review.

## Failure and evidence

If preparation or either gate fails, the campaign does not dispatch and status is NOT_RUN. Partial original logs are retained. If existing runner fails, preserve partial artifacts; no replacement runs. Final artifact always attempts to record NOT_RUN/partial/result-present, not a fabricated performance pass. Infrastructure cancellation or timeout can prevent final artifact upload; previously uploaded prep/frozen-plan artifacts remain evidence, and absent final result is not a pass. No physical device performance claims.

Run before launch (syntax/synthetic only): `python -m unittest discover -s tools/visual/w24_consolidated_perf -p 'test_*.py' -v`. Read the stricter unchanged runner README and PLAN_PREP.md. The exact workflow remains dormant unless the owner-approved launch file is later added.
