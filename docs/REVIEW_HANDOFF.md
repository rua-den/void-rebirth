# Independent review and multi-agent handoff V2

Start from local `main` and record the full starting SHA. Use `main` for integration and owner play; only the owner pushes it. Keep the [foundation checkpoint](MVP_ACCEPTANCE.md) for release qualification. Public release remains on hold. Owner approval for new scope and same-SHA independent evidence remain required.

Reuse local worktrees or the existing task branch through development, review and retries. Link artifacts to their tested SHA. After verification, integrate promptly within scope and assess temporary refs against the [recovery guide](maintenance/RECOVERY_GUIDE.md). Never discard unique work or a branch with an active dependency.

For a full design review, read [GAME_DESIGN](GAME_DESIGN.md), [ARCHITECTURE](ARCHITECTURE.md), [DECISIONS](DECISIONS.md), [FEATURE_BREAKDOWN](FEATURE_BREAKDOWN.md), [ROADMAP](ROADMAP.md), the historical [REVIEW_REPORT](REVIEW_REPORT.md), [INDEPENDENT_REVIEW](INDEPENDENT_REVIEW.md) and every specification in the [feature index](features/INDEX.md). For a narrow task, read its applicable sources and dependencies. Review contradictions, edge cases, scope, testability, and proposed assumptions. Current feature states are authoritative in the index; a review alone cannot approve mechanics.

## Canonical workflow (Codex and Claude Code)

Owner approves feature/phase scope and decisions. Orchestrator validates dependencies, freezes relevant contracts, sets READY, selects base SHA and assigns disjoint worktrees/branches with narrow owned paths. Developer implements only assigned tasks and runs checks. Independent Tester verifies against acceptance criteria and actual reproducible evidence, not just Developer's report; Tester must not alter implementation to make tests pass. Orchestrator handles shared files, integrations in dependency order, conflict resolution, full affected regression, balance evidence and owner-approved merges. Do not force push or merge unapproved implementation.

If native subagents are unavailable, use sequential role handoff with separate verification context and report the limitation. No claim of independent testing if the same agent merely repeats its own assertion. Report the affected task/criterion BLOCKED when required decisions, access, fixtures, engine or dependencies are missing; continue other authorized independent work. Do not silently skip tests or pass a failure by weakening acceptance criteria. Canonical docs are tool-neutral. The root [AGENTS.md](../AGENTS.md) and [CLAUDE.md](../CLAUDE.md) are thin entry points, not separate role skills or independent sources of approval. The Python bootstrap has executed evidence in [F00 verification](verification/F00-bootstrap.md); actual Codex CLI / Claude Code CLI operational parity remains NOT_RUN.

## Standard task and result contract

Task assignment: feature/task ID, goal/non-goals, approved decision/contract refs and versions, exact owned paths, base SHA, prerequisite verified SHAs, acceptance checks/oracles, environment, test/save/evidence directory and integration owner. One owner for each shared path; serialize contract and composition changes. Avoid parallel writes to project config, CI, shared fixtures and docs/contracts. A missing gameplay oracle blocks its criterion until the owner selects a rule; an agent must not turn its preferred answer into expected test output.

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
    contract_versions:
    prerequisite_verified_shas:
    tool_and_version:
    verifier:
    commands_and_exit_codes:
    environment_and_seed:
    acceptance_results:
    evidence_paths_or_links:
    regressions:
    blockers:
    deviations:
    next_steps:

PASS requires actual execution and evidence; NOT_RUN is explicit, not a pass. Tester reports PASS/FAIL/BLOCKED per criterion and confirms exact tested SHA. Orchestrator alone updates integration state after verified dependencies and owner authorization. No manufactured logs or performance numbers. Documentation checks are not gameplay tests.

## Parallel work and integration

Use the smallest reviewable work package, with one deliverable and a bounded path allowlist. The original broad T02 scope is now decomposed by each feature-local task list; use those slices before dispatch. No new feature IDs or generic orchestration framework are required.

| Shared surface | Scheduling rule |
|---|---|
| `project.godot`, runner, CI and engine settings | F00's assigned owner writes them; later changes use a new serialized assignment. |
| Domain contracts and shared fixtures | F01's contract custodian reviews version changes and identifies affected consumers before parallel use. Pending interfaces are not assumed frozen. |
| Application simulation host and composition | F03 supplies the minimal host, F04 the first shared composition increment, and F15 completes integration. Orchestrator assigns only one writer to the exact shared paths at a time. |
| Authored balance definitions | The existing definition remains authoritative. F16 receives a narrow temporary ownership transfer for approved tuning; do not copy values into a competing override layer. |
| Tests, saves and evidence | Each worktree/process has isolated writable test data, save directory and evidence paths. No test may load or overwrite a player's real save. Shared seed fixtures are read-only. |

Independent worktrees protect working files, not semantics. Never share a mutable checkout, process save location or running editor cache between concurrent tasks. Record engine-generated metadata policy under the pinned F00 setup; coordinate scene/resource identity changes. Use fixture contracts when a runtime dependency is unavailable and explicitly wait for verification-only prerequisites such as F06's F05 comparison.

Before integration, inspect changed paths against the assignment, update to the approved target base, and rerun relevant boundary tests at the tier defined under Test tiers. A rebase, conflict resolution or change to a dependency/contract invalidates earlier evidence for the changed result: record the new SHA and obtain verification of the actual candidate. Integrate in dependency order, rerun affected cross-system regressions on the integrated tree, and record its SHA. Do not carry a feature-branch PASS onto untested integration changes. Preserve unrelated commits; no force push or automatic main merge is implied.

## Codex and Claude Code compatibility

The compatibility target is the same approved behavior, task/result fields and reproducible checks, not identical prose, code layout, model output or native subagent API. Root `AGENTS.md` holds shared guidance; `CLAUDE.md` imports it using `@AGENTS.md` so the workflow does not depend on a local Claude version's direct AGENTS discovery support. Keep all imports in the repository. Do not duplicate the full workflow into tool-specific files or introduce paid services as prerequisites.

At the first authorized setup on each tool, record CLI/version, working directory, loaded instruction files, OS/shell, command entry point and permissions. Check that the current decisions and feature status are understood before executing an implementation task. If platform access is missing, report it; headless Linux success does not prove a Windows rendered check passed. Tool-specific wrappers must preserve failure exit codes and the same evidence fields.

Operational parity remains **NOT_RUN**. After relevant authorization, verify both workflows with the same base and fixtures: a passing check, intentional test failure, zero tests, missing/wrong engine, timeout, unresolved decision and an exact-SHA handoff. Each must report the same criterion outcome rather than inventing a fallback success. A manual role handoff is acceptable when native subagents differ, with its independence limitation stated.

## Task lifecycle (owner rule, 2026-12-13)

A task is **done (VERIFIED)** only after the full loop: **develop → test → review → fix (if anything failed) → pass**.

1. Developer implements the assignment in its own worktree and reports a clean head SHA.
2. Tester and Reviewer run independently, with fresh context, against that **same head SHA**. Tester executes the acceptance checks; Reviewer reads the diff against the assignment, specifications and these rules and classifies each finding as `must-fix` or `nit`.
3. Any Tester FAIL or Reviewer `must-fix` returns the task to the Developer. Any fix produces a new SHA. After a small fix the Tester or Developer reruns the failed checks and their affected suites, and the Reviewer reads only the fix diff. After a large fix both earlier reports are invalid and test and review run again (see Test tiers).
4. The task is VERIFIED only when the Tester reports PASS for every applicable criterion and the Reviewer reports no open `must-fix`, both at the identical SHA, or, after a small fix, at the previous SHA plus the fix-diff review and reruns at the new SHA. Record both SHAs. Either report missing means not done.
5. After three fix rounds without passing, the task becomes BLOCKED and the Orchestrator reports the cause to the owner instead of looping.
6. The Orchestrator integrates VERIFIED tasks in dependency order into the phase branch, reruns the affected regression on the integrated tree and records that SHA (INTEGRATED). Owner authorization (2027-01-01): the Orchestrator merges VERIFIED work into local `main` and commits it. Agents do not push; the owner pushes `main` only. The approved PR #1 integration is recorded in the current ledger.

Concurrency: at most **five** role agents (Developer, Tester, Reviewer, Artist) run at the same time. A task blocked on an unapproved decision is skipped; the Orchestrator continues other authorized tasks and reports collected questions to the owner once. Rendered Windows checks may be executed by a Tester on the target laptop, but the visual observation still comes from the owner.

### Test tiers (owner direction, 2027-01-01)

A small change must not cost what a large feature costs. Every assignment names its tier.

| Tier | When | Run |
|---|---|---|
| Edit | every edit | Only the affected GUT suite, through `addons/gut/gut_cmdln.gd` with the arguments `tools/bootstrap/check.py` uses, on an already imported project. No `check.py`, negative controls or smoke. |
| Slice | before committing a slice | Affected suites and their neighbours, once. |
| Full | once per large feature, at the final SHA, before integration into `main` | Full `check.py` including smoke. The Tester runs it; the Developer does not repeat it. |

- A large feature is a milestone item, or any change to the save format or persistence, the composition root, combat or domain rules, or the runner, CI or engine. Anything else is small and stops at the Slice tier.
- Negative controls are required only when the runner, CI or toolchain changes. `check.py` has no flag to skip them yet, so a Full run still includes them.
- Do not run several heavy Godot jobs at once.
- Report every suite that did not run as NOT_RUN.

## Shared role skills for Claude Code and Codex

Claude Code packages these procedures as project skills and subagents; they apply this document and add no rule of their own: `/orchestrate` (`.claude/skills/orchestrate/`), `develop`, `verify` (Tester), `review` and `draw-asset`, with matching subagents in `.claude/agents/`. If a skill and this document disagree, this document wins and the skill must be corrected. The V2 role procedures are canonical under `.claude/skills/`; `.agents/skills/` provides thin Codex entry points for `develop`, `verify`, `review`, `orchestrate`, and production art. The worktree helper creates exact-SHA isolated worktrees only; use separately verified bootstrap and test commands, and never force-delete worktrees. Standalone web packages may contain a dated portable workflow snapshot; current repository contracts win. Actual CLI skill discovery, independent execution and cross-tool parity remain NOT_RUN until verified.

Official instruction-loading references, consulted 2026-12-13: [OpenAI AGENTS.md guide](https://developers.openai.com/codex/guides/agents-md/) and [Claude Code memory/instruction guide](https://code.claude.com/docs/en/memory). These explain discovery/imports; they are not evidence that this repository has been exercised in both tools.

## Review evidence boundaries

A documentation review may verify source coverage, links, status, task IDs, dependency order and declared path ownership. Runtime behavior, rendering, balance and performance remain NOT_RUN until executable evidence exists. Independent reviewers can find specification defects without pretending to have independently tested a game. Keep historical findings tied to their source SHA and distinguish: verified document fact, inferred risk, proposed remedy, owner approval, and runtime closure.
