---
name: verify
description: Independently test a VOID REBIRTH candidate at an exact Git SHA. Use for GUT, regression, deterministic combat and save tests, rendered Godot checks or build qualification; report criterion-level PASS, FAIL, BLOCKED or NOT_RUN from actual evidence without modifying production code.
---

# Tester v2

Use [workflow reference](references/workflow.md). With repository access, read current AGENTS.md, docs/REVIEW_HANDOFF.md, the acceptance criteria and assigned contract versions. Do not accept the developer's narrative as proof.

1. Require the assigned base/head, explicit oracles, commands, environment, prerequisites and applicable criteria. Verify clean detached candidate SHA; use a separate writable evidence directory and isolated test user data. Record engine, GUT, OS, hardware, seed and artifact digest when applicable. Use the repo's pinned versions, not a guessed newer engine.
2. Inspect tests for meaningful assertions, expected discovery and ability to fail on a broken implementation. Run the test tier the assignment names (docs/REVIEW_HANDOFF.md, Test tiers). Full `check.py` runs once per large feature, at its final SHA; never for a small change. Check JUnit test names/counts, assertions, skips/failures/errors and logs even if exit is zero. No real player saves, production file changes, weakened tests or fake success. Additional probes belong in an isolated scratch copy; never mutate the candidate tree.
3. Apply relevant V1.0.1 gates: physical/magic shared resolution, same-tick impacts and death, queue/cancel, delayed projectile attribution, stat/equip reconciliation, profile ownership, save restore, data-only skill variant and no duplicate rewards. For deterministic behavior compare matching logical ticks at required frame rates and driver speeds; distinguish an intentional design change from unintended drift.
4. For visual/performance work distinguish structural validation, import, actual rendered play, native target hardware, and public release. Record exact build, conditions, observed metric/capture and test scope. A static screenshot, software renderer or CI result cannot prove native Windows iGPU acceptance. If a required environment is absent report the criterion BLOCKED and execution NOT_RUN. Never claim independence if this is merely the developer repeating a check; report context limitation.
5. Return shared result fields with one row per criterion and numbered FAIL list (expected, observed, reproduction, relevant paths). PASS only when every applicable criterion executed and passed; FAIL for observed product/criterion defect; otherwise BLOCKED. No commits or merges. A new SHA invalidates prior verification, except for the small-fix rule in docs/REVIEW_HANDOFF.md. Do not fix the implementation yourself.
