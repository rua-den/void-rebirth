# Independent review and multi-agent handoff V2

Status: review draft, documentation-only. Do not initialize engine, implement gameplay, create task branches for implementation or promote feature status without explicit owner approval.

Read [GAME_DESIGN](GAME_DESIGN.md), [ARCHITECTURE](ARCHITECTURE.md), [DECISIONS](DECISIONS.md), [FEATURE_BREAKDOWN](FEATURE_BREAKDOWN.md), [ROADMAP](ROADMAP.md), [REVIEW_REPORT](REVIEW_REPORT.md) and [feature index](features/INDEX.md). Review contradictions, edge cases, dependencies, scope, testability, and proposed assumptions. All 17 feature specs exist as drafts. Review can amend them; never silently invent mechanics.

## Canonical workflow (Codex and Claude Code)

Owner approves feature/phase scope and decisions. Orchestrator validates dependencies, freezes relevant contracts, sets READY, selects base SHA and assigns disjoint worktrees/branches with narrow owned paths. Developer implements only assigned tasks and runs checks. Independent Tester verifies against acceptance criteria and actual reproducible evidence, not just Developer's report; Tester must not alter implementation to make tests pass. Orchestrator handles shared files, integrations in dependency order, conflict resolution, full affected regression, balance evidence and owner-approved merges. Do not force push or merge unapproved implementation.

If native subagents unavailable, use sequential role handoff with separate verification context and report limitation. No claim of independent testing if the same agent merely repeats its own assertion. Stop and report BLOCKED if decisions, access, fixtures, tests, engine, or dependencies are missing. Do not silently skip tests or pass a failure by weakening acceptance criteria. Canonical docs are tool-neutral; tool-specific adapters can differ. Three actual skills/adapters remain a later deliverable, not created in this documentation-only revision.

## Standard task and result contract

Task assignment: feature/task ID, goal/non-goals, approved decision/contract refs, owned paths, base SHA, prerequisite verified SHAs, acceptance checks and environment. One owner for each shared path; serialize contract and composition changes. Avoid parallel writes to project config, CI, shared fixtures and docs/contracts.

Result (same fields across agents):

    role:
    feature_id:
    task_ids:
    status: DRAFT | READY | IN_PROGRESS | REVIEW | VERIFIED | INTEGRATED | BLOCKED
    verdict: PASS | FAIL | BLOCKED | NOT_RUN
    base_sha:
    head_sha:
    changed_paths:
    approved_decision_refs:
    commands_and_exit_codes:
    environment_and_seed:
    acceptance_results:
    evidence_paths_or_links:
    regressions:
    blockers:
    deviations:
    next_steps:

PASS requires actual execution and evidence; NOT_RUN is explicit, not a pass. Tester reports PASS/FAIL/BLOCKED per criterion and confirms exact tested SHA. Orchestrator alone updates integration state after verified dependencies and owner authorization. No manufactured logs or performance numbers. Documentation checks are not gameplay tests.
