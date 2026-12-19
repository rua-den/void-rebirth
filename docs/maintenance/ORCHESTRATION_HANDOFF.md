# Orchestration handoff · W2 close-out → continuous loop P0

This file is the resume point when an orchestration session stops on a usage limit. It is rewritten after each integration. Commit only; the owner pushes.

## Current integration state

- `develop/v1.0.1` at `efbaa51` contains:
  - the review fixes `50a3a42`;
  - the merged plan;
  - the skill-tree preview `12af17b`;
  - P0-WP06 `d2f3f9b`;
  - auto-cast `3b94dd1`;
  - P0-WP01 `79df554`;
  - P0-WP05 `23c77d7`;
  - P0-WP03, partial, `b9da2ed`.
- Every merged slice has an exact-SHA Tester PASS and a Reviewer report with no open must-fix.
- The integrated regression on `efbaa51` passed: 61 suites and 1,379 GUT tests. Evidence is in `D:/stu/void-rebirth-recovery/p0/integ-efbaa51/`.
- What WP03 delivered:
  - equivalence and idempotence tests;
  - one fewer decode per step.
- The frame spike is mostly in presentation: about 21 ms on the first `enemy_reward` FX warm-up and about 48 ms after `_on_stepped`. It is queued as a new WP.

## In flight (local branches and worktrees, not pushed)

| Branch | Worktree | State | Next step |
|---|---|---|---|
| `task/p0-wp02-smart-autoskill` | `D:/stu/repo/void-rebirth-wt/dev-p0-wp02` | Fix round 1 for WP02-01: the hold cap resets when a submit is rejected. Also WP02-02: swap resets the hold. Rebasing onto `efbaa51`. | Tester and Reviewer at the new head |
| `task/p0-wp04-async-save` | `D:/stu/repo/void-rebirth-wt/dev-p0-wp04` | Developer is working on the async wave-boundary checkpoint | Tester and Reviewer at its head |

## Queue

1. New WP for the presentation step-cost spike: FX warm-up and the post-`_on_stepped` presentation work.
2. P0-WP08 cold reopen on a Win64 export, after WP04. WP07 (schema v3) is not needed for auto-skill, see §13.
3. P0-WP09 organic Lv.30 run (about 4 h at 1×), after WP02.
4. P0-WP10 stage-gate review and captures.
5. Optional nits: WP06-01..03, WP01-N1..N3, WP05-01..03, WP03-N1..N5, AC-10, AC-12, ST-04, F1-01..04.

## Rules for resuming

- Before starting a full `check.py`, wait until no other Godot process is running. A deadline timeout is not a pass.
- Run at most 2 Godot-heavy agents at the same time.
- A new SHA makes the earlier Tester and Reviewer reports invalid.
- A slice can be merged only with an exact-SHA Tester PASS and a Reviewer report with no open must-fix.
- The 98% weekly usage rule: commit this file, then stop all agents.
