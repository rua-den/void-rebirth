# Independent QA — corrected dormant hosted W24 preflight

Reviewed exact QA-only checkpoint `ae4a3ce930accdf7a97db8187786dc395b5110a4` (parent `1798e865441995f78e1e43c634b0e8fad89fc42b`). Existing actual final main `5e67177c1b58232b9446be2e445285ce2522a6de`, tree `e4a748d28aa8697b2d2bdc64665028cc769278ff`. Combined actual final33 visual, technical and canonical proof `41be4a67ff6499de4cbb517afea94c1b34f57174`.

**Scope: GO for explicit same-host non-timed preparation only.** No workflow launch, approval file, gameplay launch, actual timed run or result was created by this review. New actual same-host native prep must verify renderer and all16 legal fixed scout pairs, independently approve first gate, verify reviewed frozen plan, then separately authorize the exact single execution. No threshold relaxation, no rerun, no fabricated performance.

- 10 exact corrected remote blobs verified. Product `run.py` git blob101558ccf7f992e50ea379907c0ded3d25f527db and `validate.py` git blob5df73e282c2095bb4e5b51e612b7c013b8aa3e48 match actual final main; no runtime implementation changes.
- Upstream synthetic 56/56 (builder14 + hosted15 + core27) PASS, independent adversarial synthetic23/23 PASS. Actual planning host separate from campaign runner; revised hosted wrapper binds canonical host and reviewed preflight, rechecks actual host before dispatch and verifies every actual receipt afterward.
- Rehashed cases, weakened coverage, stale or denied approval, rewritten renderer/scout/intake seals, mutated artifact or prep lock, host/source/plan/receipt drift rejected before mock dispatch; actual foreign/missing/wrong-digest leg receipt invalidates even a mocked zero-exit run. Timeout path and exclusive once-only marker deny retries. Mock process group SIGTERM→SIGKILL and GITHUB_TOKEN removal checked. All external network/dispatch paths mocked in these independent tests.
- Godot 4.8.stable.official.6b1d9928d parsed disposable identity-only branch with `--check-only`; SHA256 `ac4f462bfdbc024d1c2be57aeb6f916926af83808a181351d324e93c3304c8d8`. Actual native X11 renderer identity and gameplay timing NOT_RUN.
- Timeout envelope reserves the hosted outer job budget dynamically; partial results retained and labeled. The estimate is an envelope, not evidence that a full campaign will finish. A08 W10 Lesson nine logical ticks can produce insufficient common samples at4×; retain INSUFFICIENT rather than change requirements.

## Reproduce synthetic checks only
Checkout exact QA checkpoint separately; copy `independent_hosted_controls.py` beside its helper modules into an isolated scratch directory. Run `python -m unittest discover -v` (56 published tests) and `python -m unittest -v independent_hosted_controls.ExtraQA` (23 independent synthetic controls). Logs here are actual Python unit outputs only, not gameplay or measured samples.

- build_plan.py SHA256 d10c107e99c632961c760c4a851df4fd0fd97e515812d39f0c30e812cc62a210
- hosted_campaign.py SHA256 c7ec2a32dd2b829e746a25dc91975e99e5a139edff24f7cc8003c238e4a419ea
- run.py SHA256 d0d1705af9b0845a2e95efbb5184468779fcf9de118022afefdf8d03b8fa3daa
- validate.py SHA256 b9a185867563e566f7ed946c5d19d93e928759f8b53287c3fa9d94c261b1e0a4
- dormant workflow SHA256 44d3b7ff654c20a04a4dab69535e972d3e843205839a1a78dfa5bc294e3e7298

Evidence-only branch; do not merge diagnostic files to product. Actual fresh preflight and frozen-plan acceptance still pending.
