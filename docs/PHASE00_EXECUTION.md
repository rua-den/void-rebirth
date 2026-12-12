# Phase 00 execution and handoff

## Scope and assignment

Owner approval: **2026-12-13, answers 1A / 2A / 3A**, recorded in [DECISIONS](DECISIONS.md#owner-approval--2026-12-13). Base: `fe9cad95de462d2fc35de6abb48a24d3a98bbeb7`. Working branch: `feature/phase00-foundation`. The owner approved foundation work; no merge to `main` is implied by this branch.

F00 covers the minimal project, startup scene, reproducible runner, dependency pins and CI. F01 scope is authorized; its verified-F00 prerequisite is now satisfied. The [core plan](contracts/F01-core-v0.md) is documentation preparation. F02–F16 remain DRAFT.

The [F00 verification record](verification/F00-bootstrap.md) contains actual independent, CI and target-Windows evidence with exact tested SHAs; F00 is VERIFIED. The instructions below remain the reproducible execution contract.

| Assignment | Writer / exact owned surface | Result and verifier |
|---|---|---|
| F00-T01/T02/T04/T05 integration | Root Orchestrator: approval/current-status docs, README, `.gitignore`, `.gitattributes`, `tools/bootstrap/`, `.github/workflows/bootstrap.yml` | Independent QA verifies the combined candidate, not only a developer report. |
| F00 startup and fixture slice | Scene developer in isolated worktree: `project.godot`, `tests/scenarios/F00/`, `tests/unit/F00/`, the three control fixture directories beneath `tests/runner/` | Developer observations are preliminary; integration evidence uses the final candidate SHA. |
| F00-T03 | Independent QA: read-only implementation; isolated verification checkout, saves and evidence | Report AC01–04 separately; no implementation edits to force a pass. |
| F01-T01 preparation | Architecture reviewer in isolated worktree: `docs/contracts/F01-core-v0.md` only | No executable F01 files; dispatch after verified F00. |

## Approved tools and technical execution choices

- Engine: **Godot 4.7.2 Standard**, official build `4.7.2.stable.official.ed1daf0bf`; typed GDScript, Compatibility (`gl_compatibility`).
- Godot test framework: **GUT 9.7.1**, tag `v9.7.1`, commit `aeb5d4f3f7f0a6c9b5e178876d6c99b791fda605`.
- Supervisor: Python 3.12 standard library; no second Godot testing framework. CI pins Python 3.12.16 and Ubuntu 24.04; local commands support Python 3.12 on Windows x64 and Linux x86_64.
- Windows shell: PowerShell; Linux shell: Bash. The same Python entry points and exit semantics apply to both coding agents.
- Deadlines: version 10 s, clean import 120 s, GUT 60 s, smoke 20 s; armed timeout control 3 s. The CI job has a 10-minute cap. These are bootstrap process deadlines, not gameplay or performance budgets.
- Normal suite: exactly two named tests, `test_main_scene_loads_bootstrap_title` and `test_compatibility_renderer_is_selected`, in `tests/unit/F00/test_bootstrap.gd`. Seven assertions are present in this candidate. The supervisor requires each expected test to run and assert; a future suite change must update its discovery contract.

The authoritative machine-readable pins are in [toolchain.json](../tools/bootstrap/toolchain.json). Setup verifies SHA-256 before extracting archives. The downloaded GUT add-on was checked against all **259 upstream blob identities** from the tagged tree; its original MIT and bundled font license files remain in the installed add-on. The upstream archive is stored locally for subsequent exact-file verification. A version string alone does not validate GUT contents.

Sources for pins/interfaces: [Godot release](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable), [official archive](https://godotengine.org/download/archive/4.7.2-stable/), [GUT release](https://github.com/bitwes/Gut/releases/tag/v9.7.1), [tagged CLI](https://github.com/bitwes/Gut/blob/v9.7.1/addons/gut/cli/gut_cli.gd), [tagged JUnit exporter](https://github.com/bitwes/Gut/blob/v9.7.1/addons/gut/junit_xml_export.gd). Sources establish the tool contract; actual results belong in evidence.

## Commands and executable discovery

From the repository root, install both tools or only GUT when the exact engine already exists:

```text
python tools/bootstrap/setup.py --engine
python tools/bootstrap/check.py
```

```text
python tools/bootstrap/setup.py
python tools/bootstrap/check.py --godot /absolute/path/to/godot
```

PowerShell accepts an explicit path containing spaces as one quoted argument:

```powershell
python tools/bootstrap/check.py --godot 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
```

Discovery precedence: explicit `--godot`, then `GODOT_BIN`, then the checksum-installed `.tools/godot/` binary, then `godot` / `godot4` on PATH. An invalid explicit choice fails; it never silently falls through to another engine. The exact version output is validated before import or test execution.

For approved offline archives, use `setup.py --gut-archive <zip>` and optionally `--engine --engine-archive <zip>`. Checksums must match the same pins; there is no skip-verification switch. Modified installed dependency files fail validation rather than being silently overwritten.

The default check creates a unique `artifacts/bootstrap/<run>/` directory, copies source plus the verified add-on into an isolated project without `.godot`, and imports that project. Each process has separate user-data/config/cache locations; it never loads a player's progression save or deletes the developer's editor cache. Parallel tasks still need separate worktrees, as specified in [REVIEW_HANDOFF](REVIEW_HANDOFF.md).

### Feature suites manifest

After the F00 normal suite, the default headless check runs every suite listed in [suites.json](../tools/bootstrap/suites.json) (override with `--suites <path>`; not combinable with `--probe` or `--rendered`). The shipped list is empty; a later feature task appends its suite. Format:

```json
{"schema_version": 1, "suites": [{"id": "F01", "scripts": ["tests/unit/F01/test_x.gd"]}]}
```

The manifest is validated strictly before import: exactly the keys `schema_version` (integer 1) and `suites`; each suite exactly `id` (`[A-Za-z0-9][A-Za-z0-9_-]*`, unique when compared case-insensitively, because evidence files are named from it and Windows is case-insensitive) and a non-empty `scripts` list of unique relative `tests/**/*.gd` paths with no `..`. Duplicate JSON object keys are rejected. Anything else fails with `invalid_manifest`. A run also refuses to start a suite whose log/JUnit file already exists (`evidence_collision`). Each suite runs through GUT (`-gtest=` with the comma-separated `res://` scripts) in the same isolated project copy, with its own `suite-<id>.log` and `suite-<id>.xml`. Scripts reach the copy because it contains the whole source tree, so a script must be committed (or present in the working tree) to be run. Runner demonstration fixtures live under `tests/runner/suites/` (`pass.json`, `fail.json`, `mismatch.json`, `inner.json`); the shipped manifest does not list them and the F00 suite names its single script, so they are never picked up implicitly.

A suite passes only if it did not time out; its JUnit is fresh and parses; declared count equals executed testcases and is above zero; every listed script produced at least one testcase and no testcase came from an unlisted script (GUT inner test classes report as `<script>.<InnerClass>` and count as the listed script; `tests/runner/suites/inner.json` demonstrates this); every testcase has status `pass` and at least one assertion; there is no `failure`/`error`/`skipped` element; and the process exited 0 with no diagnostic error lines. Failure kinds: `invalid_manifest`, `suite_missing_script` (file absent, or listed script produced no tests), `zero_tests`, `discovery_mismatch`, `invalid_report`, `test_failure`, `timeout`, `command_failed`. `result.json` gains `suites_manifest`, `suites[]` (id, scripts, log, junit, exit code, declared/executed counts, testcase identities, statuses; recorded before verdict checks so failed suites keep evidence) and one `SUITE-<id>` acceptance entry per passing suite.

Each result records the checked commit, dirty state, executable/version, platform, exact argv/cwd, duration, raw exit codes, timeout flags, GUT JUnit identities and criterion observations. Logs are retained. CI uploads logs, XML and results, including on failure. Local evidence remains generated output, not production data.

## Failure contract

The wrapper returns nonzero for a missing/wrong engine, dependency mismatch, import error, timeout, test failure, missing/malformed/stale report, zero discovery, missing/unexpected tests, skipped/no-assertion test or incomplete startup markers. A fresh evidence directory is required, so a previous JUnit report cannot satisfy a new run. Import uses the engine's completed import mode; smoke exits from its own bounded scene timer rather than an external early quit that could hide startup failure.

The normal GUT suite excludes the negative fixtures. The full headless check invokes each control through the same wrapper and requires its expected nonzero raw result:

| Control | Required detector outcome |
|---|---|
| One intentional assertion failure | Exactly the named failing testcase is reported; raw probe is nonzero. |
| Valid script containing zero tests | Zero discovery is rejected even if GUT exits zero. |
| Missing explicit executable | Preflight rejects it without fallback. |
| Wrong executable/version | Python's own `--version` output is rejected as a Godot pin mismatch. |
| Cooperative fixture that never quits | Fixture prints `F00_TIMEOUT_ARMED`; supervisor times out, kills and reaps it. |
| Manifest suite listing a script that discovers zero tests (or does not exist) | Rejected as `suite_missing_script` even if GUT exits zero (`tests/runner/suites/mismatch.json`). The aggregate also requires the child result to show the suite really ran under GUT (1 executed test, exit 0), so a missing fixture file cannot satisfy it. |

The aggregate detector check may pass while its deliberate-failure children remain recorded as failures. It never relabels their raw execution as successful tests. Diagnostic probes are available with `--probe intentional-failure`, `--probe zero-tests`, `--probe timeout`, `--probe suite-mismatch` and `--probe preflight`; a deliberate fault is expected to return nonzero.

GUT 9.7.1's [command entry point](https://github.com/bitwes/Gut/blob/v9.7.1/addons/gut/gut_cmdln.gd) contains early error paths that exit zero. Requiring valid discovery/results is essential; process status alone is insufficient.

## Target Windows rendered check

Run on the RTX A1000 Mobile laptop from the exact candidate checkout:

```text
python tools/bootstrap/check.py --rendered
```

If using an existing engine, add the same `--godot` argument. The command imports an isolated project, opens a real window using Compatibility, records the actual renderer/display/adapter details and lets the scene close itself after about five seconds. It refuses to count a Linux or headless display as the target check.

Record:

1. Exact Git commit and whether the checkout is clean.
2. Windows version, RTX A1000 Mobile device, driver version, display resolution/scaling and plugged-in power mode.
3. Whether the VOID REBIRTH title, startup details and colored panels appeared legibly, and whether the window closed normally.
4. The generated `result.json` and `rendered-smoke.log`; attach a screenshot if useful. Record any warning rather than suppressing it.

Automated startup success is labeled separately from the required visual observation. The script leaves feature-wide acceptance BLOCKED until actual target evidence and independent verification are attached. This is a startup test, not an FPS, VRAM, gameplay or retention benchmark.

## Metadata and later handoff

Commit authored `.gd`, `.tscn`, `.godot` project configuration and generated `.gd.uid` identities. Do not commit `.godot/`, downloaded engines, the installed GUT copy or per-run artifacts. Preserve existing scene/resource identities when editing; serialize changes to the project, runner and CI. GUT remains a development dependency, and any future export must explicitly select its export scope.

Codex and Claude Code use these same commands, [AGENTS.md](../AGENTS.md), [CLAUDE.md](../CLAUDE.md) and the canonical result contract. This implementation does not claim both external CLIs have been exercised. Record CLI/version/instruction loading when each tool is actually used.

F00 is not VERIFIED until AC01–04 have real evidence at the candidate SHA. F01 then starts under the already approved scope and identity/ownership policy; no repeat owner approval is needed for that approved phase. A new gameplay mechanic, unresolved D15/D16 rule, tool-pin substitution or later phase remains a separate decision.
