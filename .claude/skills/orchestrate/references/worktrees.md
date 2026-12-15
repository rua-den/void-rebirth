# Isolated worktrees

Use current authorized Git checkout and verify its clean status, exact branch and base. No shared mutable checkout, editor cache or user:// save. Do not operate on an unknown path or task branch. Never force remove. A web session without Git can prepare assignments or use authorized connector branches, but cannot claim local engine execution.

Create separate developer and detached check worktrees. Use the helper only from a local repository checkout:

```sh
python .claude/skills/orchestrate/scripts/worktree.py dev <task-id> <base-sha>
python .claude/skills/orchestrate/scripts/worktree.py check <task-id> <head-sha>
python .claude/skills/orchestrate/scripts/worktree.py review <task-id> <head-sha>
```

The helper creates Git worktrees only; it never installs an engine/GUT, changes main, pushes or deletes work. Use the repository's verified bootstrap cache and actual pinned commands in each test worktree. Ensure each process has its own test user data before executing. Record exact engine version, import/GUT logs, JUnit discovery and bootstrap verdict. No test runner changes without an owned assignment.

After explicit cleanup permission, verify worktree clean and owned and branch merged; use ordinary git worktree remove and git branch -d (no force). If not clean or merged, stop and report. Preserve evidence first.
