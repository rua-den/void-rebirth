# F01 — Content IDs and domain contracts

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Define validated content IDs, immutable definitions, distinct runtime instances and shared event/command contracts.

Non-goals: No concrete combat algorithm, final economy or generalized framework.

## Dependencies and decisions
- Direct dependencies: [F00](F00-bootstrap.md).
- Decision gates / open questions: D11 (domain slice), D07 (ownership/data slice). See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Stable IDs, authored Resource adapters, step/order, events, RNG, snapshot units.
- Proposed owned paths: game/content/definitions/; game/domain/contracts/; docs/contracts/
- Feature-local tests: tests/unit/F01/, tests/integration/F01/, tests/scenarios/F01/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F01-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F01-T02 — Define schemas and contract fixtures; validate duplicates/references/ranges; document owner and version of each shared interface.
- F01-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
Invalid definition fails with useful diagnostic; distinct actors do not alias; seeded fixtures replay on pinned environment.

## Test plan (not executed)
Duplicate/missing IDs; invalid ranges; Resource mutation isolation; deterministic seed fixture.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Avoid premature abstraction; distinguish authored tuning from runtime; freeze changes through Orchestrator.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
