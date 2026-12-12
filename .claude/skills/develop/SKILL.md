---
name: develop
description: VOID REBIRTH Developer procedure - implement exactly one Orchestrator assignment inside its own worktree and owned paths, with typed GDScript and GUT tests, then commit and return the result contract. Used by the developer subagent; also usable manually for a single assigned task.
---

# Developer

Canonical rules: `docs/REVIEW_HANDOFF.md`. Read it plus every reference in your assignment before writing code.

## Boundaries

- Work only in YOUR WORKTREE and only on OWNED PATHS. Need another path? Stop and report `blocked` with the reason; the Orchestrator decides.
- Never touch the main checkout, other worktrees, `project.godot`, `tools/bootstrap/`, CI or `docs/` unless they are explicitly owned in the assignment.
- Never push, rebase onto another branch, or merge.
- Implement only the approved behavior. If the spec leaves a gameplay rule open (D-decisions), do not choose one: leave the surface out, or return `blocked` naming the decision. No placeholder "fake" logic that looks like a real rule.
- No new frameworks, generic event buses, DI containers or untyped payload dictionaries unless the assignment says so.

## Code conventions (Godot 4.7.2, typed GDScript)

- Static typing everywhere: typed vars, params, returns, `Array[T]`; `class_name` for shared value types. No untyped `Variant` APIs unless unavoidable and documented.
- Domain code (`game/domain/`) is pure: no scene tree, no `Engine`/`Time`/`OS`, no file I/O, no autoload singletons, no `randf()` global RNG (use an injected `RandomNumberGenerator` with an explicit seed).
- `Resource` only at the authored-content boundary (`game/content/`). Runtime state never aliases authored Resources: deep-copy explicitly and test it.
- Validation returns diagnostics (code, source id, field path, message); do not clamp or "repair" bad data silently; do not swallow errors.
- Keep files small and named after the spec's proposed paths. Commit generated `.gd.uid` files with their scripts.
- Comments only where intent is not obvious from code.

## Tests (GUT 9.7.1)

- Put tests under the feature-local paths in your assignment (`tests/unit/<F>/`, `tests/integration/<F>/`). Every test file `extends GutTest`, every test function starts with `test_` and makes at least one assertion.
- Cover each acceptance criterion you were given, including the negative cases (invalid input rejected with the expected diagnostic).
- Test-only helpers stay in the test tree.
- Run, inside your worktree (engine path from the assignment):

```bash
"<engine>" --headless --path . --import
"<engine>" --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gdir=<res://dirs> -ginclude_subdirs \
    -gexit -gdisable_colors -gjunit_xml_file=artifacts/<task>/round-<n>/junit.xml
python tools/bootstrap/check.py --godot "<engine>"
```

- Read the JUnit XML yourself: expected test count, all `status="pass"`, assertions > 0, no `failure|error|skipped`. Check the import/GUT log for `SCRIPT ERROR`, `Parse Error`, `ERROR:` lines - any is a failure even with exit 0.
- `check.py` must still pass (F00 regression).

## Fix rounds

When the assignment has a FIX LIST, address every item. For one you believe is wrong, do not silently skip it: explain in `deviations` with evidence; the Orchestrator decides. Rerun all tests after fixing.

## Finish

0. Run checks in the foreground and wait for them. Never commit while one of your own runs is still in progress, and leave no background process or monitor running when you report (a lingering one makes you re-send your report).
1. `git add` only owned paths; `git status --porcelain` must then be empty (ignored `artifacts/`, `addons/` are fine).
2. Commit: `feat(<feature>): <what>` or `fix(<feature>): <finding ids>`; body lists tests run. End the message with the attribution line the session requires (if the environment states one).
3. Return the result contract (YAML block, all fields from `docs/REVIEW_HANDOFF.md`) with `role: developer`, `status: REVIEW`, the new `head_sha`, `changed_paths` (`git diff --name-only <base>..HEAD`), exact commands with exit codes, test counts. Your verdict is preliminary; only the Tester's counts.
