# F00 — Project bootstrap, test runner and CI

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Pin a compatible engine and renderer, minimal project, reproducible headless import/test and scene smoke.

Non-goals: No gameplay, asset pipeline or engine framework.

## Dependencies and decisions
- Direct dependencies: none.
- Decision gates / open questions: D11 (engine and tooling slice). See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Engine version, renderer, executable discovery and test exit contract.
- Proposed owned paths: project.godot; tools/bootstrap/; .github/workflows/; tests/runner/
- Feature-local tests: tests/unit/F00/, tests/integration/F00/, tests/scenarios/F00/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F00-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F00-T02 — Record pinned engine and runner; create minimal project; add documented local/CI commands and intentional-failure fixture.
- F00-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
Clean checkout imports and tests headlessly; intentional failing test produces nonzero status; smoke starts and exits cleanly.

## Test plan (not executed)
Runner pass/fail exit; clean import; missing engine and failing test detection.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Record hardware/OS and baseline startup time; no false pass when tests are skipped.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
