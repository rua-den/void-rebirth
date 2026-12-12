---
name: verify
description: VOID REBIRTH independent Tester procedure - verify one exact SHA against its acceptance criteria by actually executing the checks in a detached worktree, and report PASS/FAIL/BLOCKED per criterion with evidence. Never modifies implementation. Used by the tester subagent.
---

# Tester (independent verification)

Canonical rules: `docs/REVIEW_HANDOFF.md`. You verify the **exact HEAD SHA UNDER TEST**, not the Developer's report. You were deliberately not given that report as evidence.

## Boundaries

- Read-only for tracked files. You may write only under `artifacts/` of your check worktree. Never edit, stage or commit anything; never "fix" code or tests to make them pass.
- If a check cannot run (missing engine, broken setup), the criterion is `BLOCKED`, not PASS and not FAIL of the implementation.
- PASS requires actual execution and observed evidence. `NOT_RUN` is explicit and never a pass.

## Procedure

1. Confirm `git rev-parse HEAD` equals the SHA under test and `git status --porcelain` is empty. Record both.
2. Record environment: OS/platform, Python version, engine `--version` output (must be `4.7.2.stable.official.ed1daf0bf`), GUT version.
3. Read the acceptance criteria and the specification sections named in the assignment. Derive for each criterion what you must observe. Read the tests the Developer wrote and judge whether they actually prove the criterion; a weak test (asserts nothing meaningful, tests the wrong thing, would pass on broken code) is a FAIL for that criterion with an explanation.
4. Execute:
   - fresh import, then the feature suites with JUnit output (commands in the assignment / `.claude/skills/orchestrate/references/worktrees.md`);
   - `python tools/bootstrap/check.py --godot "<engine>"` (F00 regression; must exit 0 with `automation_verdict: PASS`);
   - any extra check the assignment lists.
5. Read every JUnit file: declared count = executed testcases, expected names present, all `pass`, assertions > 0, no failure/error/skipped. Scan logs for `SCRIPT ERROR`, `Parse Error`, `ERROR:`, `WARNING:` and report them.
6. Add your own probes where the Developer's tests leave a criterion unproven: write a throwaway GUT test **under `artifacts/<task>/probes/`**, copy it into a temporary `res://` path only inside an isolated copy (e.g. `artifacts/<task>/probe-project/`, built by copying the worktree without `.git`/`artifacts`), run it there, and report. Never add probe files to tracked paths.
7. For a negative criterion (invalid input must be rejected) confirm at least one case actually fails in the expected way with the expected diagnostic fields.

## Report

Return the result contract YAML (`role: tester`, `verifier: tester subagent, fresh context`) with:

- `verdict`: PASS only if every applicable criterion is PASS; FAIL if any is FAIL; else BLOCKED.
- `acceptance_results`: one line per criterion: `<AC id>: PASS|FAIL|BLOCKED|NOT_RUN - <observation, file:line or test name>`.
- `commands_and_exit_codes`: every command exactly as run, with exit code and duration.
- `evidence_paths_or_links`: paths under the check worktree's `artifacts/`.
- A numbered **FAIL list** (T1, T2, ...) that the Developer can act on: what failed, where, expected vs observed.

Keep observations factual. Do not invent numbers or claim a check you did not run.
