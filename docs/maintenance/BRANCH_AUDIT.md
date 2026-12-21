# W2 branch audit · 18 December 2026 ICT

The 15:55 snapshot of `rua-den/void-rebirth` had 207 heads, 207 distinct commits and no remote tags. GitHub returned zero open PRs, zero protected heads and no active runs among 177 Actions runs. `main` remains excluded from cleanup independently of protection settings. The source checkout was clean and full, with no partial-clone configuration, submodules or LFS payloads.

## Development base

`feature/v101-w2-bugfix-playtest` at `9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1` contains normal W2 launch, the earned trial, the Rank I transaction, equipped looks and the typed Slingshot start. We established `develop/v1.0.1` from this snapshot. Of the original tips, 81 were ancestors, 124 diverged, one was the base and one descended from it. The descendant `qa/w2-slingshot-own-turn-focused` added nine commits under CI and tests only. Its ternary array reversion would discard the explicit typed construction on the baseline.

| Compared tip | Commits behind the chosen base | Ahead |
|---|---:|---:|
| main at `c3dc43ffde18727b6369dd94c065bf68a0f69021` | 102 | 0 |
| feature/v101-w1-battle-equipment | 103 | 0 |
| feature/v101-w2-base-loop | 85 | 0 |
| feature/v101-w2-integration | 51 | 0 |
| feature/v101-w2-owner-playtest | 66 | 0 |
| feature/v101-w2-bugfix-playtest | 0 | 0 |

## How the inventory was checked

The external recovery folder holds the immutable `refs.tsv`, SHA-keyed cache, final `verified/audit.json` and `verified/dependency_graph.json`. The latter uses the 839-commit parent graph from the independent restore. Parent traversal validated both divergence counts for every tip and enumerated containing original branches. It supersedes a preliminary local-branch graph and overlapping draft manifests, which were rejected during review. Only `verified/A.csv` through `verified/F.csv` were selected for cleanup review.

For each tip, compare its merge base to its tree, classify changed paths and compare their blobs with the development base. Equal whole trees, stable patch IDs and changed-blob signatures form six, five and five duplicate groups respectively. A shared patch alone does not establish that the tip is safe to retire. The [inventory](BRANCH_INVENTORY.csv) provides recovery refs for all original branches. The [matrix](INTEGRATION_MATRIX.md) accounts for the 13 branches with extra game changes.

Four merge tips have two valid bases. For the dependency-only mastery merge, the comparison from `96aab6f` matches 4/4 files, while the comparison from `bf55460` matches 4/5. Its extra conquest adapter predates earned credit. The producer matches 4/7 on both bases. The Rank I menu and transaction match 10/22 and 3/12 respectively from `8ffa2d0`, or 12/20 and 5/9 from `e3f0454`. These four were reviewed as superseded implementations.

The starter source, Rank I view, stock-menu fixtures, W1 callers and boot smoke match 4/4, 7/7, 4/4, 3/3 and 2/2. The fixture-callers tip matches 10/11. Its remaining change guards the retired +20 checks behind `use_real_args`. The current fixture asserts those values unconditionally within isolation. The reward-content script proposed by the canonical-candidate branch is already registered.

## Art and evidence

Retain `art/production-assets` as intake for Wooden Slingshot R01. Its provenance explicitly limits it to review. Sunedge and Emberwood R02 match all four QA atlas/icon blobs under the production paths. The current Dagger track extends the earlier contact observer with scoped motion and cancellation. Emberguard uses the existing paired registration. Never substitute a Bow or load candidates from documentation at runtime.

The three original core reference images were restored under `docs/visual/core-reference-v1` and checked against their SHA-256 manifest. The earlier skill rebuild, proposed Dot workflow, capture rigs, one-off workflows and raw logs remain recoverable in the bundle. The maintained production-art skill and existing runtime remain authoritative. The [player guide](../wiki/README.md) incorporates the branch-hosted Wiki. No separate GitHub Wiki repository was available.

See the [recovery guide](RECOVERY_GUIDE.md), [validation report](VALIDATION_REPORT.md) and [cleanup log](CLEANUP_LOG.md).
