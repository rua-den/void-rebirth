# F02 — HP, stats, damage and death

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Authoritative HP/damage/death rules and baseline stats.

Non-goals: No targeting, animation, equipment implementation or reward delivery.

## Dependencies and decisions
- Direct dependencies: [F01](F01-content-contracts.md).
- Decision gates / open questions: D11 (numeric/order slice); temporary fixture stats recorded under D08. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Actor state; damage request/result; death event identity and one-time transition.
- Proposed owned paths: game/domain/combat/health/; game/domain/stats/base/
- Feature-local tests: tests/unit/F02/, tests/integration/F02/, tests/scenarios/F02/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F02-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F02-T02 — Implement stat validation and HP clamps; resolve damage; emit one death transition; test invalid values and repeated damage.
- F02-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
HP reaches zero -> death once; HP never negative; living player does not die due to enemy count.

## Test plan (not executed)
Zero/exact/overkill damage; repeat hit after death; invalid inputs; same-seed regression.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Document rounding, clamp and ordering; simultaneous death integration with F07/D03.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
