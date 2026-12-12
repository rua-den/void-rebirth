# Integration checklist

Run in the main checkout on the phase branch. Every item is required.

1. Working tree clean; phase branch head equals the base SHA recorded in the plan (or the last integration you did). If someone else moved it, re-plan: earlier evidence may not apply.
2. Every task to merge is VERIFIED: Tester PASS + Reviewer report without open must-fix, both at the task's final SHA. Keep both reports.
3. Merge in dependency order: `git merge --no-ff task/<id> -m "merge(<feature>): <task> verified at <sha7>"` (plus the session's required attribution line).
4. Conflict or any edit beyond a clean merge -> stop. The resolved tree is a new candidate: it gets its own Tester + Reviewer round at the new SHA. Do not carry the task PASS onto it.
5. After the last merge, run one Tester on the integrated head with the full affected regression:
   - `python tools/bootstrap/check.py --godot <engine>` (F00 bootstrap, controls, all suites the runner knows);
   - every feature-local suite touched in this run;
   - `--rendered` only when the change affects startup/rendering, then ask the owner for the visual observation.
6. If the integrated regression fails, revert nothing silently: identify the task, open a fix round on it, re-integrate.
7. Update status documents (only these are Orchestrator-written):
   - feature spec `Status:` line and `docs/features/INDEX.md` row (`VERIFIED` per task / feature; `INTEGRATED` only after the owner merges into `main`);
   - `docs/verification/<feature>.md`: base/head/integrated SHAs, per-task SHAs, commands + exit codes, discovery counts, criterion table, Reviewer findings summary (including nits left open), environment, deviations, blockers;
   - `docs/ROADMAP.md` current-state cells when a gate changes;
   - contract register in `docs/contracts/` when a contract surface is delivered.
8. Commit the documentation update. Do not push.
9. Remove the worktrees and merged `task/*` branches you created.
