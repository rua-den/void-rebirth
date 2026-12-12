# F01 content IDs and domain contracts — verification (2026-12-13)

**Verdict: F01-AC01–AC04 PASS. F01 is VERIFIED** on `feature/phase00-foundation` (integrated head `7fc86e0`, tree identical to the final tested SHA `4df99b2`). Not merged into `main`.

Workflow: Orchestrator run `20261213-phase01` (Claude Code skills, see [REVIEW_HANDOFF](../REVIEW_HANDOFF.md#task-lifecycle-owner-rule-2026-12-13)). Every task passed develop → independent Tester → independent Reviewer at the same SHA; each fix produced a new SHA and a full re-test and re-review. Role agents ran as separate Claude Code subagents with fresh context.

| Task | Final SHA | Rounds | Tester | Reviewer | Notes |
|---|---|---|---|---|---|
| F01-T04 value contracts | `879aebd` | 1 | PASS (26 tests) | PASS, 5 nits | Added `ActorRef` shared value type (accepted by Reviewer). |
| F01-runner suite discovery (`tools/bootstrap/check.py`, `suites.json`) | `8e795e7` | 3 | PASS (R-AC1–R-AC8) | PASS | Fixed: case-colliding suite evidence, control could pass without GUT, duplicate JSON keys, missing `.gd.uid`, loose inner-class rule. Adds a sixth negative control. |
| F01-T02 content boundary (= F01-T03 feature verification) | `4df99b2` | 2 | PASS (45 tests, SUITE-F01) | PASS, 2 nits | Fixed: nested Resource isolation now `duplicate_deep(DEEP_DUPLICATE_ALL)` with tests for Resource in Array/Dictionary and external sub-resource; Tester mutation probe confirmed shallow copy is detected. |

Environment: Windows 11 10.0.26300, Python 3.14.3, Godot `4.7.2.stable.official.ed1daf0bf`, GUT 9.7.1.

Commands at `4df99b2` (exit codes): `--import` 0; GUT `-gdir=res://tests/unit/F01,res://tests/integration/F01` 0 (4 scripts, 45/45, 221 asserts); `python tools/bootstrap/check.py --godot <engine>` 0 — `automation_verdict PASS`, F00-AC01–AC03 PASS, `SUITE-F01` PASS (declared 45 = executed 45), six negative controls detector PASS. Evidence stayed in the git-ignored check worktrees (removed after integration); results are summarised here.

| Criterion | Result | Evidence |
|---|---|---|
| F01-AC01 diagnostics / atomic catalog | PASS | Tests + Tester probe of four failing candidates preserving the accepted set exactly. |
| F01-AC02 runtime isolation | PASS | Snapshot copies, catalog copies, nested Array/Dictionary/Resource and external `.tres` both directions. |
| F01-AC03 deterministic replay | PASS | Seeded envelope fixture and catalog/snapshot replay. |
| F01-AC04 contract register | PASS | [Register](../contracts/F01-core-v0.md#implemented-contract-register-core-v1) written by the Orchestrator. |

F00 regression: the runner change touched `tools/bootstrap/`; headless F00-AC01–AC03 and all controls re-ran green at every candidate. The rendered smoke code path is unchanged (`--rendered` NOT_RUN for this change; no startup/rendering code changed).

Open nits (non-blocking): long lines in tests; the empty-id diagnostic has an empty `source_id` (field path still locates it); the cached `.tres` restore in one test is not failure-proof (use `after_each`).
