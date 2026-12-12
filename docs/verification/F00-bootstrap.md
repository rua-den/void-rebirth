# F00 bootstrap verification — 2026-12-13

**Verdict: AC01–AC03 PASS; AC04 NOT_RUN. Feature-wide acceptance remains BLOCKED.** F00 stays in REVIEW. F01 scope is approved, but executable work waits for verified F00 including the target-Windows observation.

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
| F00-AC04 | No observation from the target Windows RTX A1000 Mobile laptop. Headless adapter fields were empty and are not GPU evidence. | NOT_RUN |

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

## Remaining gate and next action

Run the [rendered Windows command](../PHASE00_EXECUTION.md#target-windows-rendered-check) on the target laptop. Attach the exact tested commit, clean/dirty state, result/log, visible outcome and Windows/GPU driver/display details. Record any warning. An automated successful exit still needs the visual observation before AC04 closes.

No FPS/VRAM benchmark, gameplay, retention, Windows process-termination verification or external Codex/Claude Code CLI parity is claimed. F01's [prepared core plan](../contracts/F01-core-v0.md) can be dispatched after the prerequisite is verified; the owner has already approved that phase scope.
