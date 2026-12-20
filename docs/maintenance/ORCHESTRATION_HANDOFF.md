# Orchestration handoff · W2 close-out → continuous loop P0

This file is the resume point when an orchestration session stops on a usage limit. It is rewritten after each integration. Commit only; the owner pushes.

## Current integration state

- **P0 CLOSED (GO) at `50d728b`** — gate 63 suites / 1,428 tests PASS, stage-gate Reviewer GO, captures in `docs/wiki/media/50d728b/`. Final Win64 build from `20f2ea7`: `D:/stu/void-rebirth-final/20f2ea7/VOID-REBIRTH.exe` (zip sha256 `1f5218ea8d61c602b8e6ee6994ea598848826e89b5ecddcf2e1600ea3d3649e5`, pck sha256 `385c6818…0a012f7`; normal launch reaches the W2 Base menu, smoke only, not iGPU-qualified). Next: P1 per EXECUTION.md (backlog incl. WP13 and stage-gate S-1..S-5) after owner go-ahead.
- `develop/v1.0.1` at `50d728b` contains:
  - the review fixes `50a3a42`;
  - the merged plan;
  - the skill-tree preview `12af17b`;
  - P0-WP06 `d2f3f9b`;
  - auto-cast `3b94dd1`;
  - P0-WP01 `79df554`;
  - P0-WP05 `23c77d7`;
  - P0-WP03, partial, `b9da2ed`;
  - P0-WP02 smart auto-skill `b599724` (Sword/Gloves/Dagger cast when ready; Slingshot waits at most 30 ticks for a target that survives one normal hit; Wand prefers the boss). Three fix rounds; rounds 2–3 were orchestrator decisions after rendered Dagger casts fell to 0.6/1000 vs 2.8;
  - P0-WP04 async wave-boundary checkpoint `75dfbb3` (worker-thread write, same bytes as sync; quit/focus/menu stay sync and drain; failed write shows "Save failed" and retries). Two fix rounds. Tester: 11 hard-kills at boundaries all clean, graceful quit drains, menu-then-salvage safe, failed-write notice recovers. On this NVIDIA 60 Hz machine the base had no measurable boundary hitch, so the gain shows only in the main-thread cost (developer: 45–75 ms → ~0.2 ms). Open nit WP04-06;
  - P0-WP11 presentation spikes `46d2a00` (trace prints batched once per frame; audio pre-warm). Rendered first-reward frame 43–45 → 22–34 ms; startup +0.3–0.6 s. Nits WP11-N1..N4 open;
  - UI-C enemy visuals `f910181` (crowd LOD with hysteresis, batched HP ticks: bench 100 enemies 29–30 → 16–18 ms, draw calls 207 → 4);
  - UI-A menu/screens `ed970f2` (loadout grid, attributes, mastery, gold START with reason, hero details, matched Pack/Skill Tree plates);
  - UI-B combat HUD `1c17cdb` (top HUD ~100 px at 1080p, labelled ATK/MAG/DEF/RES chips, in-combat PACK button, floating toasts, change-only updates; 3 fix rounds);
  - UI-D follow-up `836480f` (subtle footer caption, HUD spacing, literal CHOOSE RANK I CLASS, Rank I picker blocks START/PACK/SKILL TREE, opaque Pack popup, token cleanup);
  - UI-E menu fit `be54312` (only the character column scrolls; START/PACK/SKILL TREE/CHOOSE RANK I CLASS and footer always on screen; Tester PASS 1424 tests, 20 rendered runs).
  - P0-WP12 catch-up hitch `aa9da4b` (24 ms per-frame sim budget on the engine `_process` path only, bounded backlog, O(1) intent check, single item-graph decode per reward step). Rendered 4× wave 15: p99 39.5 ms, max 136 ms; sim work max 36 ms vs base 77–176 ms. Under overload 4× may run slower than 4× (nit N1).
- Every merged slice has an exact-SHA Tester PASS and a Reviewer report with no open must-fix.
- The integrated regression on `86268b0` passed in one uninterrupted run: 63 suites, 1,427 GUT tests, 0 failures. Evidence `D:/stu/void-rebirth-recovery/p0/integ-86268b086ef4316ce7755a1c8e046ef29bf77327/`.
- Disk: drive D: filled up on 2026-12-20 because every `check.py` output keeps ~1 GB of `project` copies. They were pruned from finished evidence dirs (result.json, XML and logs kept). Delete `<output>/**/project` after reading `result.json`.
- WP02 rendered cadence at `b599724` (4×, no input, 45 s): casts/1000 at 82–98% of the earlier always-cast reference for all five families; kills/1000 within −5% to −10%. Wand boss-first is covered only by the fixture test (no boss in 45 s).
- What WP03 delivered:
  - equivalence and idempotence tests;
  - one fewer decode per step.
- The frame spike is mostly in presentation: about 21 ms on the first `enemy_reward` FX warm-up and about 48 ms after `_on_stepped`. It is queued as a new WP.

## In flight (local branches and worktrees, not pushed)

| Branch | Worktree | State | Next step |
|---|---|---|---|

## Queue

1. P0-WP08 PASS at export `b7cde26` (see EXECUTION.md §13 table).
2. P0-WP11 and P0-WP12 INTEGRATED. P0-WP13 (reward transaction ~50–70 ms per kill at waves 11–14) is an orchestrator-added item; deferred until after the P0 stage gate unless the owner asks. WP07 (schema v3) is not needed for auto-skill, see §13.
3. P0-WP09 PASS: Lv.30 at 218.3 min at 1× (see EXECUTION.md §13). UI-A tester nits: Pack popup see-through, "Lv.30 · Base · Base" duplicate token, START active while Rank I picker open.
4. After UI and WP12 merges: one `mvp_main.gd` follow-up (debug caption subtle, top HUD separation 56→28 px, literal "CHOOSE RANK I CLASS" to drop the UIA-02 hook, tooltip caching) and P0-WP13 reward-transaction cost (incremental validation / cached detached catalog).
5. P0-WP10 stage-gate review and captures.
6. Optional nits: UIA-03..06, UIB-01..04, WP12-N1..N4, WP11-N1..N4, WP04-06, WP06-01..03, WP01-N1..N3, WP05-01..03, WP03-N1..N5, AC-10, AC-12, ST-04, F1-01..04.

## Rules for resuming

- Owner asked to speed up (2026-12-20): up to 4 developers in parallel with disjoint paths; full gates staggered (wait ≤20 min for a running gate).
- Before starting a full `check.py`, wait until no other Godot process is running. A deadline timeout is not a pass.
- Run at most 2 Godot-heavy agents at the same time.
- A new SHA makes the earlier Tester and Reviewer reports invalid.
- A slice can be merged only with an exact-SHA Tester PASS and a Reviewer report with no open must-fix.
- The 98% weekly usage rule: commit this file, then stop all agents.
