# What is actually on main

Snapshot taken 2026-12-26 before publishing the plan, against [755fddb4](https://github.com/rua-den/void-rebirth/commit/755fddb4e3dd56ba3a8cf812d7513ebcc034bb83). The plan branch and its PR are excluded from this count. Refresh this audit at the start of W12.

## Three separate questions

- **Did the accepted PRs land?** Yes. GitHub returned 22 PRs, all merged, none open. Each returned merge SHA passed the Git ancestry check. [#12](https://github.com/rua-den/void-rebirth/pull/12) added the optional R01 stills. [#13](https://github.com/rua-den/void-rebirth/pull/13) covers W5. PRs #14–16 added Cinder, Abbey and Rust. #17 delivered W9, #18 the field sign, #19–20 W10 and icons, #21–22 W11 and the single speed control. [W11](https://github.com/rua-den/void-rebirth/pull/21) and [the HUD follow-up](https://github.com/rua-den/void-rebirth/pull/22) are both ancestors of this baseline.
- **Is every branch tip reachable?** No. Of 55 remote branch heads including main, 49 are reachable and six are outside main. Count actual heads from the server, excluding the local symbolic origin/HEAD. A different commit can carry equivalent content.
- **Is the intended campaign complete?** No. See the [delivery plan](../W12_W18_PLAN.md). The 65 glyphs include reserved nodes. Six area definitions have playable rosters. Reserving eight IDs does not make eight maps playable.

## Six branch tips to reconcile

| Branch and audited tip | Finding | Action |
|---|---|---|
| [experiment/wave1-r01-runtime](https://github.com/rua-den/void-rebirth/tree/de7954792a08de4f803d617584b7fcfa695ca820) | 18 commits outside main. Includes eight moving enemies, independently mounted props, review scenes, candidate Kane work and a one-off Web workflow. Main's still atlas is older. | W12 priority. Reconcile only the enemy runtime, required dependencies, tests, export resource inclusion and provenance. Keep old CI, experimental defaults and Kane replacements out. |
| [experiment/void-asset-studio-r01](https://github.com/rua-den/void-rebirth/tree/066786cc26df5bd5c211bb24a0294e0c2930ad5d) | Seven commits outside main. Studio tooling, source previews and isolated appearance experiments. The original enemy pixels already reached the still preview by a different route. | Keep as a source reference. Cross-check manifests before reusing anything. |
| [task/w2-lootui](https://github.com/rua-den/void-rebirth/tree/c9e46fd1e25e1c14f9646e772890acdd10fc7ace) | Three commits outside main including a merge. Main already has a HUD floor layer and single and bulk pickup routes in MVP Main. The historical branch also touches arena and FX paths. | Compare refusal wording, floor expiry, full Pack and run salvage behavior in W12. Port only demonstrated gaps. |
| [work/android-fullscreen-v101](https://github.com/rua-den/void-rebirth/tree/7d883052ad55ea488d2d040252f0bd91d65f44b3) | Two outside commits are patch-equivalent under git cherry. Main includes the Android Playtest preset and normalizer. | No re-merge. Device testing remains separate. |
| [work/web-playtest](https://github.com/rua-den/void-rebirth/tree/ef57a5fe16c5249083a37c8bc9a1080224a29fde) | One historical export commit. Main has a Web Playtest preset. | Compare packaging only if a Web build is requested. |
| [work/web-playtest-v101](https://github.com/rua-den/void-rebirth/tree/1ae17328cc5fb974b1fcf96bf1451bf74e7e074d) | Two outside commits, one patch-equivalent. Main already has a Web-specific save lease in ProfileSaveStore. | Recheck single-tab lease, boot errors and cold reload before web distribution. Avoid replacing the current persistence path. |

The [motion branch's own report](https://github.com/rua-den/void-rebirth/blob/de7954792a08de4f803d617584b7fcfa695ca820/docs/visual/reviews/r01-wave1-motion/README.md) records a natural Grunt opening and separate eight-actor fixtures on older code. Its 285 targeted test cases and 45 clips are historical evidence. They do not establish parity on today's game. Source rights, weapon grip and target-device checks remain open. No branch deletion, art promotion or platform deployment is part of this audit.

## Reproduce

Use a complete clone with the same remote, fetch all branch heads and record the time and SHA. If the clone is shallow, unshallow it first. Refresh the GitHub PR list across all pages, including closed PRs. Check every merged PR's merge_commit_sha with the last command below. Reconcile individual files and runtime behavior before deciding a branch can be retired.

```sh
git fetch origin '+refs/heads/*:refs/remotes/origin/*'
git ls-remote --heads origin
git branch -r --no-merged origin/main
git cherry -v origin/main origin/experiment/wave1-r01-runtime
git merge-base --is-ancestor "$merge_commit_sha" origin/main
```
