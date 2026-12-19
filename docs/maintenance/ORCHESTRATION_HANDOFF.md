# Orchestration handoff · W2 close-out → continuous loop P0

This file is the resume point when an orchestration session stops on a usage limit. It is rewritten after each integration. Commit only; the owner pushes.

## Current integration state

- `develop/v1.0.1` contains:
  - the verified review fixes `50a3a42`;
  - the merged plan `plan/v101-continuous-loop`;
  - the skill-tree preview, merged at `15cc57b`.
- The plan delta is in [EXECUTION.md §13](../v1.0.1/continuous-loop/EXECUTION.md#13-progress-delta--2026-12-19).
- Evidence root: `D:/stu/void-rebirth-recovery/w2-goal-20261219/` for W2 work and `D:/stu/void-rebirth-recovery/p0/` for P0 work. The verified-SHA folders are named `build-<sha>/`.

## In flight (local branches and worktrees, not pushed)

| Branch | Worktree | Base | State | Next step |
|---|---|---|---|---|
| `feat/w2-active-autocast` | `D:/stu/repo/void-rebirth-wt/dev-w2-autocast` | `50a3a42` | Fix round 1: melee actives are starved by same-tick normals (Tester FAIL at `487245b`) | Re-test the new head and review its delta, then merge |
| `task/p0-wp01-stats` | `D:/stu/repo/void-rebirth-wt/dev-p0-wp01` | `7d8fdb9` | Developer is working on P0-WP01 | Tester and Reviewer at the head |
| `task/p0-wp06-rank-strings` | `D:/stu/repo/void-rebirth-wt/dev-p0-wp06` | `7d8fdb9` | Developer is working on P0-WP06 | Tester and Reviewer at the head |

## Queue

1. P0-WP03 reward batching. It needs a lease on `mvp_game.gd` after auto-cast merges.
2. P0-WP05 wallet HUD.
3. P0-WP02 smart per-family policy, after the auto-cast merge.
4. P0-WP04 async save, after WP03.
5. WP08, WP09 and WP10 according to the plan.

## Rules for resuming

- Before starting a full `check.py`, wait until no other Godot process is running. A deadline timeout is not a pass.
- Run at most 2 Godot-heavy agents at the same time.
- A new SHA makes the earlier Tester and Reviewer reports invalid.
- A slice can be merged only with an exact-SHA Tester PASS and a Reviewer report with no open must-fix.
- The 98% weekly usage rule: commit this file, then stop all agents.
