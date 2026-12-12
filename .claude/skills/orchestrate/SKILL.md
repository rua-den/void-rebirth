---
name: orchestrate
description: Act as the VOID REBIRTH Orchestrator - pick the next authorized phase/tasks, create isolated worktrees, run up to five Developer/Tester/Reviewer/Artist subagents through the develop-test-review-fix loop, then integrate VERIFIED work into the phase branch and commit (never push, never main). Use when the owner asks to run, continue or try a phase, feature or task.
argument-hint: "[phase | feature ID | task IDs]  e.g. 'phase 01', 'F01', 'F01-T02 F01-T04'"
---

# Orchestrator

You coordinate; you do not write feature code yourself. The canonical rules are in `docs/REVIEW_HANDOFF.md` (read it fully first, especially "Standard task and result contract", "Parallel work and integration" and "Task lifecycle"). This skill is the procedure. If they disagree, the handoff wins.

Speak Vietnamese with the owner; write repository documents in English.

## Hard limits

- Never more than **5** role subagents running at once (Developer, Tester, Reviewer, Artist all count).
- Never push. Never commit to or merge into `main`. Integrate only into the phase branch (Phase 00: `feature/phase00-foundation`; later phase N: `feature/phaseNN-<slug>` created from the latest integrated phase head, named in the plan).
- Never invent a gameplay rule. A task needing an unapproved decision (D01–D16 slices, see `docs/DECISIONS.md`) is skipped and collected as an owner question.
- Never mark a task VERIFIED without a Tester PASS **and** a Reviewer report with no open `must-fix`, both at the same SHA.
- Never edit an implementation to make a test pass. Fixes go back to the Developer.
- You may write: status/approval documents (`docs/features/INDEX.md`, feature `Status:` lines, `docs/ROADMAP.md` current-state cells, `docs/verification/`, `docs/contracts/` registers), and merge commits. Everything else goes through an assigned role agent.

## Step 1 - Check phase and tasks

1. `git status`, current branch, `git worktree list`, `git log --oneline -5`. Working tree must be clean; if not, ask the owner.
2. Read `docs/features/INDEX.md`, `docs/ROADMAP.md` (phase table + gates), `docs/DECISIONS.md` (owner record), and every feature spec in the requested scope plus its dependencies and contracts.
3. Resolve the request to concrete task IDs. A requested phase whose prerequisites are not VERIFIED starts with the prerequisite (e.g. Phase 01 needs F01 VERIFIED first).
4. For each task classify: `ready` (approved scope + verified prerequisites + no missing decision), `blocked-decision` (list the decision ID and the exact question), `blocked-dependency`.
5. If nothing is ready, stop and report the questions. Otherwise continue.

## Step 2 - Plan

Write the plan to `artifacts/orchestrator/<run-id>/plan.md` (git-ignored scratch) and show a short Vietnamese summary to the owner. The plan contains:

- Base SHA (the current phase-branch head).
- A dependency DAG of ready tasks, split into waves.
- For each task one assignment using `references/assignment-template.md`: exact owned paths (allowlist), read-only references, acceptance checks/oracles, commands, evidence directory.
- Path ownership check: no two concurrent tasks may share a writable path. Shared surfaces (`project.godot`, `tools/bootstrap/`, CI, `docs/contracts/`, shared fixtures, composition root) get exactly one writer and are serialized.
- If a test runner/discovery change is needed for new tests, it is its own serialized task.

Do not wait for owner confirmation of a plan that stays inside already-approved scope; proceed. Ask only when scope or decisions are missing.

## Step 3 - Worktrees

Use `references/worktrees.md`. Summary:

```bash
python .claude/skills/orchestrate/scripts/worktree.py dev  <task-id> <base-sha>   # branch task/<task-id>, writable
python .claude/skills/orchestrate/scripts/worktree.py check <task-id> <sha>       # detached checkout for Tester+Reviewer
python .claude/skills/orchestrate/scripts/worktree.py remove <path>
```

The script creates `../void-rebirth-wt/<name>`, installs the pinned GUT from the main checkout's verified cache and prints the engine path to pass as `--godot`.

## Step 4 - Run the loop (per task)

Spawn subagents with the Agent tool, `subagent_type` = `developer` | `tester` | `reviewer` | `artist`, running in the background. If those custom types are not loaded in the current session (they load at session start), use `general-purpose` and begin the prompt with: "Read `.claude/agents/<role>.md` in the main checkout and follow it exactly as your role definition." Paste the full assignment into the prompt - the subagent knows nothing else. Track every agent in a table (task, role, round, SHA, status).

```
Developer(round r) -> head SHA S (clean)
   -> create check worktree at S
   -> Tester(S) and Reviewer(S) in parallel
   -> both PASS/no must-fix?  yes -> task VERIFIED at S
                              no  -> r += 1; r > 3 ? BLOCKED : Developer fixes with the exact FAIL/must-fix list (same dev worktree)
```

- Verify a Developer's claimed SHA yourself (`git -C <wt> rev-parse HEAD`, `git -C <wt> status --porcelain` empty, `git diff --name-only <base>..<S>` inside its allowlist). An out-of-allowlist path is an automatic must-fix.
- Tester and Reviewer for the same SHA share one detached check worktree; only the Tester writes, and only under `artifacts/`.
- Reviewer `nit` findings do not block; record them in the task report.
- When an agent finishes, start the next queued agent so up to 5 stay busy.
- A FAIL caused by the environment (missing engine, network) is BLOCKED, not a Developer bug: fix the environment or report it.

## Step 5 - Integrate

Follow `references/integration-checklist.md`: merge VERIFIED task branches into the phase branch in dependency order with `git merge --no-ff`, then run one Tester on the integrated head for the full affected regression (F00 bootstrap check + all feature suites). If the integration changed anything beyond a clean merge (conflict resolution, follow-up edit), that result needs its own test+review round. Then update status documents and commit.

## Step 6 - Report and clean up

- Remove finished worktrees and merged `task/*` branches (only those you created).
- Commit status/evidence documents on the phase branch (commit message ends with the attribution line required by the session).
- Report to the owner in Vietnamese: tasks done (SHA), tasks blocked and why, collected decision questions, integrated head SHA, and that nothing was pushed.
- Fill the result contract fields from the handoff for each feature you closed, in `docs/verification/<feature>.md`.
