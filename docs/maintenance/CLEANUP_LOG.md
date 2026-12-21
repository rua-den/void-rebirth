# W2 remote cleanup · 18 December 2026

Original snapshot **207**. Creating the single development branch brought the count to **208**. The owner authorized exact, verified retirement. We deleted **205** originals (86 SAFE_DELETE, 119 ARCHIVE_DELETE), leaving **3** remote heads. No protected branch, tag, local branch or owner worktree was removed.

The [inventory](BRANCH_INVENTORY.csv) lists each original name, SHA, disposition and recovery ref. [Integration decisions](INTEGRATION_MATRIX.md) preceded execution. The dry run accepted all 205 exact heads after [integration CI](https://github.com/rua-den/void-rebirth/actions/runs/50267586079) passed. The 81 original heads in B and F were verified ancestors. All 20 changed paths in A matched the audited base. At integration, the W1 scene-callers file gained 54 lines of test coverage with no removals. Its existing behavior was preserved.

Every row below represents an atomic push of explicit deletion refspecs with a separate expected-SHA lease for each. The guard refreshed the remote, checked protected refs, open PRs and active Actions, and verified the backup. After each push, it checked absence, remaining count, both fixed heads, the bundle and independent restore, then required a fresh isolated Win64 launch to reach profile_ready without an error.

| Batch | Reason | Removed | Remaining | Verified UTC | Post-check |
|---|---|---:|---:|---|---|
| A-1 | Identical at the audited W2 base | 5 | 203 | 09:42:01 | PASS |
| B-1 | Contained feature and foundation work | 15 | 188 | 09:42:39 | PASS |
| B-2 | Contained feature and foundation work | 15 | 173 | 09:43:03 | PASS |
| B-3 | Contained feature and foundation work | 15 | 158 | 09:43:28 | PASS |
| B-4 | Contained feature and foundation work | 15 | 143 | 09:43:52 | PASS |
| B-5 | Contained feature and foundation work | 12 | 131 | 09:44:14 | PASS |
| C-1 | Superseded game implementations | 11 | 120 | 09:44:43 | PASS |
| D-1 | Temporary QA or CI | 15 | 105 | 09:45:14 | PASS |
| D-2 | Temporary QA or CI | 15 | 90 | 09:45:36 | PASS |
| D-3 | Temporary QA or CI | 9 | 81 | 09:45:56 | PASS |
| E-1 | Archived documentation, proof and experiments | 15 | 66 | 09:46:30 | PASS |
| E-2 | Archived documentation, proof and experiments | 15 | 51 | 09:46:52 | PASS |
| E-3 | Archived documentation, proof and experiments | 15 | 36 | 09:47:14 | PASS |
| E-4 | Archived documentation, proof and experiments | 15 | 21 | 09:47:36 | PASS |
| E-5 | Archived documentation, proof and experiments | 9 | 12 | 09:47:57 | PASS |
| F-1 | Retired foundations, integration and playtest heads | 9 | 3 | 09:48:27 | PASS |

## Retained refs

| Branch | SHA after cleanup | Reason |
|---|---|---|
| main | `c3dc43ffde18727b6369dd94c065bf68a0f69021` | Stable branch, unchanged throughout |
| develop/v1.0.1 | `c22ca69b81e6ef7af81f325b8e9867ca9704decb` | W2 development and owner playtest, followed by this documentation update |
| art/production-assets | `5f14c9c81908d33f291793a51d6bd8bcea29336d` | Unapproved R01 art stays in intake |

No skipped or unresolved branch dispositions remain. Art approval stays open. The archive holds `verified/pre-cleanup-refs.tsv`, `verified/post-cleanup-refs.tsv`, the reviewed manifests, `cleanup/logs/cleanup-execute.jsonl` and `cleanup/smoke/<batch>/godot.log`. The [recovery guide](RECOVERY_GUIDE.md) explains how to restore any original tip locally.
