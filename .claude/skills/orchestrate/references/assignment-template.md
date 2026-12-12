# Assignment template

Paste one filled copy into each subagent prompt. Every field is required; write `none` rather than leaving one out. Field names follow the task assignment in `docs/REVIEW_HANDOFF.md`.

```text
ROLE: developer | tester | reviewer | artist
TASK: <feature>-<task id(s)>, round <n>
GOAL: <one or two sentences>
NON-GOALS: <explicitly excluded behavior, e.g. "no damage math, no simulation host">

MAIN CHECKOUT (read-only for you): D:\stu\repo\void-rebirth
YOUR WORKTREE: <absolute path>          (developer: branch task/<id>; tester/reviewer: detached at SHA)
BASE SHA: <sha>
HEAD SHA UNDER TEST: <sha>              (tester/reviewer only)
PREREQUISITE VERIFIED SHAS: <feature: sha, ...>

OWNED PATHS (developer may create/modify only these):
  - <path or directory/>
READ-ONLY REFERENCES (must read):
  - docs/REVIEW_HANDOFF.md
  - <spec>, <contract plan>, <decision record anchors>

APPROVED DECISIONS / CONTRACT VERSIONS: <ids + what they allow>
OPEN DECISIONS THAT MUST NOT BE GUESSED: <ids + topic>

ACCEPTANCE CHECKS (criterion -> required observation):
  - <AC id>: <observation>
ORACLES / FIXTURES: <exact expected values or "synthetic, author-defined, not balance">

COMMANDS:
  setup:  python tools/bootstrap/setup.py --gut-archive "<main>\.tools\cache\gut-v9.7.1.zip"   (already done by Orchestrator)
  engine: --godot "<main>\.tools\godot\Godot_v4.7.2-stable_win64_console.exe"
  tests:  <exact command(s)>
  full:   python tools/bootstrap/check.py --godot "<engine>"
EVIDENCE DIR: <worktree>\artifacts\<task>\round-<n>\   (git-ignored)

FIX LIST (developer rounds > 1 only): <verbatim Tester FAIL items and Reviewer must-fix items, with IDs>

RETURN: the result contract from docs/REVIEW_HANDOFF.md as a fenced YAML block, plus a 3-line summary.
```

## Notes

- Developers get the FIX LIST verbatim; do not paraphrase findings away.
- Testers and Reviewers do not get the Developer's self-report as evidence, only its SHA and changed-path list, so their judgement is independent.
- Keep each assignment to one deliverable. Split rather than widen.
