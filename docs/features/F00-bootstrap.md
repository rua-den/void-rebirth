# F00 — Project bootstrap, test runner and CI

Status: REVIEW — owner authorized Phase 00 on 2026-12-13. Bootstrap implementation is prepared; required target-Windows rendered evidence remains outstanding. This is not VERIFIED or INTEGRATED. See [owner record](../DECISIONS.md#owner-approval--2026-12-13) and [execution handoff](../PHASE00_EXECUTION.md).

Executed evidence: [independent verification](../verification/F00-bootstrap.md) records AC01–AC03 PASS at the published candidate and successful GitHub CI. AC04 remains NOT_RUN; feature-wide acceptance is BLOCKED.

## Goal and non-goals
Goal: Pin a compatible engine and renderer, minimal project, reproducible headless import/test and scene smoke.

Non-goals: No gameplay, asset pipeline or engine framework.

## Dependencies and decisions
- Direct dependencies: none.
- Decision gate: D11 engine/tooling slice APPROVED — Godot 4.7.2 Standard, typed GDScript, Compatibility and GUT 9.7.1. [Execution details](../PHASE00_EXECUTION.md) record commands, ownership, deadlines and CI. Fixture values are not final balance.

## Interfaces and ownership
- Contracts: Engine version, renderer, executable discovery and test exit contract.
- Assigned owned paths: project.godot; tools/bootstrap/; .github/workflows/bootstrap.yml; tests/runner/; tests/scenarios/F00/; tests/unit/F00/. Root also owns README, repository ignore/attribute policy and the affected approval/status documentation for this increment.
- Feature-local tests: tests/unit/F00/, tests/integration/F00/, tests/scenarios/F00/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F00-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F00-T02 — Record the approved engine/renderer/runner pins and executable discovery; create only the minimal approved project.
- F00-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.
- F00-T04 — Document clean import and runner commands, expected discovery count and failure/timeout handling. Keep the intentional-failure fixture separate from the normal passing suite.
- F00-T05 — Document separate headless scene smoke and rendered Windows smoke commands, including bounded exit and log capture.

T01 precedes implementation; T02 precedes T04/T05; T03 verifies their combined head. A single simple runner is sufficient; this split does not require another framework.

## Acceptance criteria
These are required acceptance checks, not automatic PASS claims. The D11 tooling pins and F00 scope are approved; [execution handoff](../PHASE00_EXECUTION.md) gives the exact commands and deadlines. Each candidate still needs evidence from actual execution at its identified SHA.

| ID | Check | Required observation |
|---|---|---|
| F00-AC01 | Clean checkout/import with the pinned engine | Import succeeds without relying on a previous generated cache; the command, version and exit status are recorded. |
| F00-AC02 | Normal runner and isolated intentional failure | Expected tests are discovered; the normal fixture passes and the intentional failure returns nonzero. Zero tests discovered, missing/wrong engine version, skipped execution or timeout are never PASS. |
| F00-AC03 | Headless scene smoke | Minimal scene starts and exits within the approved timeout with no unresolved error diagnostics; this verifies startup, not rendered output. |
| F00-AC04 | Rendered Windows smoke | On the target Windows machine, the approved renderer displays the minimal scene and exits cleanly. Record driver/display details and any warnings; headless success cannot substitute for this observation. |

Do not report a feature-wide PASS while a required check is NOT_RUN or BLOCKED. No frame-rate or gameplay claim follows from these bootstrap checks.

## Test plan and evidence contract
Runner pass/fail exit; zero-test discovery; wrong/missing engine; runner timeout; clean-cache import; headless startup/exit; rendered Windows startup/exit. A deliberate negative fixture must not make ordinary CI permanently red or be excluded in a way that hides discovery failures.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Record hardware/OS and baseline startup time; no false pass when tests are skipped.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
