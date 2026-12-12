# Worktrees and tool setup

All parallel work happens in separate git worktrees under `../void-rebirth-wt/` (sibling of the main checkout). Never share a mutable checkout, a `user://` save directory or a running editor cache between agents.

| Kind | Path | Git state | Writer |
|---|---|---|---|
| dev | `../void-rebirth-wt/dev-<task>` | branch `task/<task>` from base SHA | that Developer only |
| check | `../void-rebirth-wt/check-<task>-<sha7>` | detached at the SHA under test | Tester (only `artifacts/`); Reviewer reads |
| art | `../void-rebirth-wt/art-<task>` | branch `task/<task>` | that Artist only |
| integration | the main checkout on the phase branch | phase branch | Orchestrator |

`scripts/worktree.py` does the following, so agents do not repeat it:

1. `git worktree add` with the right branch/detached state.
2. Installs GUT into the worktree's ignored `addons/gut` from the main checkout's checksum-verified archive: `python tools/bootstrap/setup.py --gut-archive <main>/.tools/cache/gut-v9.7.1.zip`. Setup verifies SHA-256 and all 259 files; no download.
3. Prints the engine path. Worktrees have no `.tools/godot`; every command passes `--godot <main>/.tools/godot/Godot_v4.7.2-stable_win64_console.exe` (read-only shared binary; each run still gets isolated user data from `check.py`).

Run GUT directly for a feature-local suite (inside the worktree):

```bash
"<engine>" --headless --path . --import            # once per fresh worktree
"<engine>" --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= \
    -gdir=res://tests/unit/F01,res://tests/integration/F01 -ginclude_subdirs \
    -gexit -gdisable_colors -gjunit_xml_file=artifacts/<task>/junit.xml
```

A zero GUT exit is not enough (see `docs/PHASE00_EXECUTION.md`, failure contract): read the JUnit file and confirm discovery count, names, statuses and assertions. The supervised path is `python tools/bootstrap/check.py --godot <engine>`, which must stay green on every candidate.

Cleanup: `python .claude/skills/orchestrate/scripts/worktree.py remove <path>` then `git branch -d task/<task>` after it is merged. Do not delete worktrees or branches you did not create.
