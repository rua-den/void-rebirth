# Orchestration handoff · W2 close-out → continuous loop P0

This file is the resume point when an orchestration session stops on a usage limit. It is rewritten after each integration. Commit only; the owner pushes.

## Current integration state

- `develop/v1.0.1` at `0b00673` contains:
  - the review fixes `50a3a42`;
  - the merged plan;
  - the skill-tree preview `12af17b`;
  - P0-WP06 `d2f3f9b`;
  - auto-cast `3b94dd1`;
  - P0-WP01 `79df554`;
  - P0-WP05 `23c77d7`;
  - P0-WP03, partial, `b9da2ed`;
  - P0-WP02 smart auto-skill `b599724` (Sword/Gloves/Dagger cast when ready; Slingshot waits at most 30 ticks for a target that survives one normal hit; Wand prefers the boss). Three fix rounds; rounds 2–3 were orchestrator decisions after rendered Dagger casts fell to 0.6/1000 vs 2.8;
  - P0-WP04 async wave-boundary checkpoint `75dfbb3` (worker-thread write, same bytes as sync; quit/focus/menu stay sync and drain; failed write shows "Save failed" and retries). Two fix rounds. Tester: 11 hard-kills at boundaries all clean, graceful quit drains, menu-then-salvage safe, failed-write notice recovers. On this NVIDIA 60 Hz machine the base had no measurable boundary hitch, so the gain shows only in the main-thread cost (developer: 45–75 ms → ~0.2 ms). Open nit WP04-06.
- Every merged slice has an exact-SHA Tester PASS and a Reviewer report with no open must-fix.
- The integrated regression on `0b00673` passed: 62 suites, 1,409 GUT tests, 0 failures. Evidence is in `D:/stu/void-rebirth-recovery/p0/integ-0b0067325b6458e80015f1bf76034f8d2c547290/`.
- Disk: drive D: filled up on 2026-12-20 because every `check.py` output keeps ~1 GB of `project` copies. They were pruned from finished evidence dirs (result.json, XML and logs kept). Delete `<output>/**/project` after reading `result.json`.
- WP02 rendered cadence at `b599724` (4×, no input, 45 s): casts/1000 at 82–98% of the earlier always-cast reference for all five families; kills/1000 within −5% to −10%. Wand boss-first is covered only by the fixture test (no boss in 45 s).
- What WP03 delivered:
  - equivalence and idempotence tests;
  - one fewer decode per step.
- The frame spike is mostly in presentation: about 21 ms on the first `enemy_reward` FX warm-up and about 48 ms after `_on_stepped`. It is queued as a new WP.

## In flight (local branches and worktrees, not pushed)

| Branch | Worktree | State | Next step |
|---|---|---|---|
| `task/p0-wp11-present-spike` | `D:/stu/repo/void-rebirth-wt/dev-p0-wp11` | Head `46d2a00` on base `0b00673`: trace prints batched once per frame, AudioSynth pre-warm; first reward step 27–50 ms → 1–3.5 ms (developer probe). Reviewer clear. | Tester PASS → merge, integrated gate |

## Queue

1. P0-WP08 PASS at export `b7cde26` (see EXECUTION.md §13 table).
2. P0-WP11 presentation spike `46d2a00`: Reviewer no must-fix (nits WP11-N1..N4); Tester running. Merge on PASS. WP07 (schema v3) is not needed for auto-skill, see §13.
3. P0-WP09 organic Lv.30 run (about 4 h at 1×): dispatched on the WP08 export.
4. P0-WP10 stage-gate review and captures.
5. Optional nits: WP11-N1..N4, WP04-06, WP06-01..03, WP01-N1..N3, WP05-01..03, WP03-N1..N5, AC-10, AC-12, ST-04, F1-01..04.

## Rules for resuming

- Before starting a full `check.py`, wait until no other Godot process is running. A deadline timeout is not a pass.
- Run at most 2 Godot-heavy agents at the same time.
- A new SHA makes the earlier Tester and Reviewer reports invalid.
- A slice can be merged only with an exact-SHA Tester PASS and a Reviewer report with no open must-fix.
- The 98% weekly usage rule: commit this file, then stop all agents.
