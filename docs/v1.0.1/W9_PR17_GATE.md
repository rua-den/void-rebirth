# W9 PR #17 — fresh-profile qualification recovery

Owner-authorized W9 integration continues from main `2da1a24b4d859ab909286e6f5a1072b812838985`, candidate `dfcc208b33cc7c568cee20a92e54fd794bca8bdd`, and the already-published W9 plan. This is a narrow gate recovery, not an additional gameplay wave or release.

## Observed failure and hypothesis

PR run [51882310638](https://github.com/rua-den/void-rebirth/actions/runs/51882310638), shard 3, failed with `W2 product entry did not persist its Base: unexpected first-boot Base profile`; the other three headless shards succeeded. `tools/bootstrap/check.py` asserts exactly save version 4 on first boot. W9's approved plan/codec require writing version 5 while reading v2/v4. This suggests stale acceptance expectations, but does not prove the saved profile is valid.

## Bounded recovery work

1. Developer (Sol): inspect actual configured project entry with fresh, isolated save storage; capture all initial profile facts, distinguish obsolete schema expectation from runtime error. Validate migration and capstone persistence. If only the oracle is stale, update the exact first-boot assertion to the approved version and assert empty initial capstone knowledge. Preserve Base class, rank, level, eligibility, counters, inventory of five canonical +20 Bronze starters, clean and agreeing file copies, duplicate-key rejection, and retired-profile isolation checks. Do not weaken conditions, bypass the actual entry, change gameplay, or silently discard earlier saves. If runtime differs, stop and scope the defect first. Assigned write path: `tools/bootstrap/check.py` only if the hypothesis is confirmed.
2. Tester: independently execute the configured entry, migration/read-write and malformed save rejection tests, W9 capstone/reward/combat tests and affected bootstrap checks on the final SHA. Verify exact save schema and provenance; report exit codes, test counts, evidence and NOT_RUN.
3. Reviewer: independently review the entire PR's scope against W9_PLAN and locked decisions, including the gate fix, save compatibility, class lockouts, reward and capstone eligibility, balance claims and missing evidence. Required verdict: GO with no outstanding must-fix issues.
4. OC: require all four PR shards green and independent Tester PASS and Reviewer GO on the same candidate SHA. Verify head/base have not advanced unexpectedly, merge the approved head, then verify main CI. Do not force push, promote unrelated branches or claim device/release qualification.

Any fix invalidates prior exact-head reports. Physical Windows/mobile/GPU performance and public release remain out of scope/NOT_RUN unless independently evidenced.
