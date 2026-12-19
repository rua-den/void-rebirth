# Orchestration handoff · W2 close-out → continuous loop P0

This file is the resume point when an orchestration session stops on a usage limit. It is rewritten after each integration. Commit only; the owner pushes.

## Current integration state

- `develop/v1.0.1` at `fe01975` contains:
  - the review fixes `50a3a42`;
  - the merged plan;
  - the skill-tree preview `12af17b`;
  - P0-WP06 `d2f3f9b`;
  - weapon-active auto-cast `3b94dd1`;
  - P0-WP01 `79df554`;
  - P0-WP05 `23c77d7`.
- Every merged slice has an exact-SHA Tester PASS and a Reviewer report with no open must-fix.
- The integrated regression on `fe01975` (`check.py`) exited 0 with automation PASS: 60 suites and 1,377 GUT tests. Evidence is in `D:/stu/void-rebirth-recovery/p0/integ-fe01975/`. The WP05 merge had a `suites.json` conflict, resolved by keeping both suites.
- The plan delta is in [EXECUTION.md §13](../v1.0.1/continuous-loop/EXECUTION.md#13-progress-delta--2026-12-19).

## In flight (local branches and worktrees, not pushed)

| Branch | Worktree | Base | State | Next step |
|---|---|---|---|---|
| `task/p0-wp03-reward-batch` | `D:/stu/repo/void-rebirth-wt/dev-p0-wp03` | `1442fe6` | Round 2: rebasing onto develop and cutting the fixed per-step staging cost of about 20 ms. Lease on the reward path of `v101_profile_runtime.gd`. | Run Tester and Reviewer at its head |
| `task/p0-wp02-smart-autoskill` | `D:/stu/repo/void-rebirth-wt/dev-p0-wp02` | `fe01975` | Developer is building the smart per-family policy on the host auto-cast | Run Tester and Reviewer at its head |

## Queue

1. New WP for presentation step cost. WP03 measured about 21 ms in the first `enemy_reward` FX warm-up and about 48 ms after `_on_stepped`.
2. P0-WP04 async save, after WP03 merges.
3. WP08, WP09 and WP10, according to the plan.
4. Optional nits: WP06-01..03, WP01-N1..N3, AC-10, AC-12, ST-04, F1-01..04.

## Rules for resuming

- Before starting a full `check.py`, wait until no other Godot process is running. A deadline timeout is not a pass.
- Run at most 2 Godot-heavy agents at the same time.
- A new SHA makes the earlier Tester and Reviewer reports invalid.
- A slice can be merged only with an exact-SHA Tester PASS and a Reviewer report with no open must-fix.
- The 98% weekly usage rule: commit this file, then stop all agents.
