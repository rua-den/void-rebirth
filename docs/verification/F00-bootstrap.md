# F00 bootstrap verification — 2026-12-13

**Verdict: AC01–AC04 PASS. F00 is VERIFIED** for executable tree content identical to `e15ed4d` (see [target Windows rendered check](#target-windows-rendered-check-ac04)). F01's prerequisite is satisfied; its implementation still awaits Orchestrator dispatch under the already approved scope.

_History: the first version of this record (at `63c6204`/`5a68f47`) reported AC04 NOT_RUN and the feature BLOCKED._

## Candidate and independence

- Repository base: `fe9cad95de462d2fc35de6abb48a24d3a98bbeb7`.
- Published implementation tested: **`e15ed4d833d67db1ddac3713ed76b16db69bf1ef`** on `feature/phase00-foundation`.
- Tested tree: `6602667c3d7c4381213e2ba675316321eed732e8`.
- Verifier: the separate QA agent `/root/qa_workflow_review`, in a detached isolated checkout. It did not write or patch the implementation. Tracked source was clean before and after its runs.
- The QA agent first checked local integration SHA `6911bf3e78f108b41f434d1a196b66a0b701a5b3`, then checked out the published SHA and reran the complete suite. The published result is a separate execution, despite the identical source trees.
- This record is a documentation follow-up to the tested implementation. Its evidence is explicitly tied to that SHA; it does not transfer a PASS to later changed executable code or contracts.

## Executed commands and environment

Environment: Linux x86_64, Python **3.12.16**, Godot **`4.7.2.stable.official.ed1daf0bf`**, GUT **9.7.1**. Offline setup used the same checksum-pinned upstream archive that normal setup downloads.

```text
python3 tools/bootstrap/setup.py --gut-archive <verified-local-gut-v9.7.1.zip>
python3 tools/bootstrap/check.py --godot /usr/local/bin/godot
```

Both commands exited **0**. The [F00 evidence](F00-evidence.json) captures the checker's exact subprocess arguments/exit values, normal JUnit, startup log/environment and control results. The setup archive path above is a reproduction placeholder; setup success is the separate QA observation, not an invocation recorded by the checker JSON. Each test process used isolated user data; no player save was loaded.

| Acceptance | Observation | Result |
|---|---|---|
| F00-AC01 | Source copied into a new project without `.godot`; import completed with exit 0 and no error diagnostics. | PASS |
| F00-AC02 | Exactly the two required named tests ran; 7 assertions, no failed/error/skipped testcase. All five detector controls rejected their faults. | PASS |
| F00-AC03 | READY and self-exit COMPLETE markers; active method `gl_compatibility`; actual display `headless`; exit 0. | PASS |
| F00-AC04 | Not part of this Linux run: headless adapter fields were empty and are not GPU evidence. Closed separately on the target laptop; see [below](#target-windows-rendered-check-ac04). | PASS (separate run) |

## Negative-control evidence

| Control | Raw process exit | Wrapper exit | Recorded reason | Detector verdict |
|---|---:|---:|---|---|
| Intentional GUT assertion failure | 1 | 1 | `test_failure` | PASS |
| Zero tests discovered | 0 | 1 | `zero_tests` | PASS |
| Armed cooperative timeout | -9 on Linux | 1 | `timeout` | PASS |
| Missing engine | Not launched | 1 | `missing_engine` | PASS |
| Wrong executable/version | 0 | 1 | `wrong_version` | PASS |

The zero-discovery case proves that a zero GUT exit cannot create a false PASS. The timeout case printed `F00_TIMEOUT_ARMED` before termination. Negative child failures remain failures in the captured reports; detector PASS only means the supervisor recognized the expected fault.

QA reviewed the runner, dependency setup, pins, workflow, startup scene and fixtures. No blocking false-green or command/path defect was found in the exercised scope. That is a bounded code review and execution result, not proof of every possible environment.

## GitHub CI

The root Orchestrator independently inspected [Actions run 49015311143](https://github.com/rua-den/void-rebirth/actions/runs/49015311143), job `150763921261`, for the same published SHA. The headless job completed **successfully** on Ubuntu 24.04 / Python 3.12.16. Checkout, pinned tool download/setup, full check and evidence upload all succeeded. The check reported `automation_verdict: PASS` while retaining `feature_verdict: BLOCKED`.

The [uploaded artifact](https://github.com/rua-den/void-rebirth/actions/runs/49015311143/artifacts/16634656219) contains 33 logs/XML/result files, 23,683 compressed bytes; SHA-256: `2e89da58ce8f6da9182ab51a8ba410d4a0de8dae2ec57ab590bff98dd7024c18`. GitHub retention is 14 days. The committed JSON retains the independent local results, normal JUnit, smoke log and negative-probe summaries after that artifact expires.

The root also exercised `python3 tools/bootstrap/setup.py --engine` locally: it downloaded and verified the approved Linux archive and produced the expected exact engine version. This is setup evidence, not target-Windows execution.

## Target Windows rendered check (AC04)

- Tested commit: **`5a68f47947b758decc32ef066b6502fa66d009c8`** on `feature/phase00-foundation`, checkout clean (`dirty: false`). `git diff e15ed4d 5a68f47` touches only `docs/`, so the executable tree (project, scenes, tests, `tools/bootstrap/`, CI) is identical to the AC01–AC03 candidate.
- Run: 2026-12-12T19:29:23Z by the owner on the target laptop, using the [rendered Windows command](../PHASE00_EXECUTION.md#target-windows-rendered-check) (`check.py --rendered` with the setup-installed engine). `result.json` records `mode: rendered`; it does not record the shell command line itself.
- Environment: Windows 11 (`Windows-11-10.0.26300-SP0`, AMD64), Python 3.14.3, Godot `4.7.2.stable.official.ed1daf0bf` (`Godot_v4.7.2-stable_win64_console.exe` from `.tools/`), GUT 9.7.1 (259 files checksum-verified).
- GPU/driver (engine-reported): NVIDIA RTX A1000 Laptop GPU, OpenGL 3.3.0 NVIDIA **596.72**, active method `gl_compatibility`, driver `opengl3`, display server `Windows`.
- Display and power (owner-reported): 1920×1080 at 100% scaling; on AC power, Windows power mode *Best performance*.

| Step | Exit | Duration | Diagnostics |
|---|---:|---:|---|
| `--version` | 0 | 3.342 s | none; prints the exact pinned version |
| Clean import (isolated copy, no `.godot`) | 0 | 4.727 s | none; import log contains no warning or error lines |
| Rendered smoke (`--smoke-seconds=5`, 20 s timeout) | 0 | 6.962 s | none; `F00_SMOKE_READY`, then `F00_SMOKE_COMPLETE elapsed_seconds=4.980` |

Checker summary: `automation_verdict: PASS`, wrapper `exit_code: 0`. By design the checker leaves `F00-AC04: BLOCKED` / `feature_verdict: BLOCKED` until the human observation is attached.

Owner visual observation: the window showed the VOID REBIRTH title, startup details and coloured panels, all legible; after about five seconds the window closed by itself; no error dialog or warning appeared. No screenshot was attached.

Verification: the Claude Code reviewing agent, which did not write the implementation, read the produced `result.json`, logs and import log from the owner's run. It checked the commit/clean state, pinned versions, renderer/display/adapter fields, exit codes, smoke markers and absence of diagnostics against AC04. It did not re-run the engine itself; the rendered execution is the owner's run on the target device.

Captured files (exact bytes; SHA-256 of the originals):

| File | SHA-256 |
|---|---|
| [result.json](F00-windows/result.json) | `1b6843905f5bd93fe4a3e3045e515ebef3a37adb4eca75132ebcd4b6f5a618bf` |
| [rendered-smoke.log](F00-windows/rendered-smoke.log) | `6433655ef35ff94e72518a0b00a808a2542781b583b73495d0bdafa6d29ed578` |
| [engine-version.log](F00-windows/engine-version.log) | `bf8803022b574250bb04dea65053a46b7c58570725316c1f7fe2aa6735706498` |

The 12,970-byte `clean-import.log` (SHA-256 `bbb1b778304fd95a750543b97368484346cc96d5acd247f632767063de38fc9d`) stays in the local, git-ignored `artifacts/bootstrap/20261212T192923Z-cb7b69ed/` directory; it only shows import progress.

**AC04: PASS.**

## Scope of the verified claim

F00 is VERIFIED for any candidate whose executable tree matches `e15ed4d`. A later change to project config, scenes, tests, `tools/bootstrap/`, pins or CI needs new evidence. No FPS/VRAM benchmark, gameplay, retention, Windows process-termination verification or external Codex/Claude Code CLI parity is claimed. The startup durations above are single observations, not a baseline benchmark. Integrating into `main` remains a separate owner decision. F01's [prepared core plan](../contracts/F01-core-v0.md) can now be dispatched by the Orchestrator; the owner has already approved that phase scope.
