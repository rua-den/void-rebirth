# F02 — HP, stats, damage and death

Status: VERIFIED at e7d4f31 under owner delegation 2026-12-13 (decisions DELEGATED, pending owner review). Evidence: [F02-F03 verification](../verification/F02-F03-first-combat-core.md).

## Goal and non-goals
Goal: Authoritative HP/damage/death rules, baseline stats and one final stat-calculation entry point for later equipment/level inputs.

Non-goals: No targeting, animation, equipment implementation or reward delivery.

## Dependencies and decisions
- Direct dependencies: [F01](F01-content-contracts.md).
- Decision gates / open questions: D11 (numeric/order slice), applicable D15 combat/stat semantics; temporary fixture stats recorded under D08. D09/D10/D15 must settle modifier/level contribution and current-HP rules before F11/F12 integration. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Actor state; damage request/result; death event identity and one-time transition; authoritative final-stat calculation from approved base/contribution inputs. F11/F12 contribute inputs and cannot create competing final-stat or HP authorities.
- Proposed owned paths: game/domain/combat/health/; game/domain/stats/base/
- Feature-local tests: tests/unit/F02/, tests/integration/F02/, tests/scenarios/F02/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F02-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F02-T02 — Implement validated base-stat and HP state with the accepted units/clamps and explicit rejection behavior.
- F02-T03 — After T02/T04, independently verify acceptance, commands and reproducible evidence.
- F02-T04 — Resolve approved damage requests and one-time death transitions; expose the final-stat calculation entry point and test lifecycle/order boundaries. Defer unapproved equipment/level formulas; later integrations extend this authority through reviewed contracts.

## Acceptance criteria
- F02-AC01: Exact lethal and overkill damage produce HP zero and one death transition for that actor generation; later damage cannot emit death again.
- F02-AC02: HP stays within the approved range; invalid/non-finite inputs are rejected without partially mutating actor state. Enemy count alone never kills a living player.
- F02-AC03: The accepted damage and numeric-order fixtures produce exact expected results; any simultaneous-death outcome outside this actor-local rule remains governed by F07/D03.
- F02-AC04: There is one final-stat/HP authority. Before equipment/level integration, approved same-step ordering and max-HP-change fixtures prove those contributions are applied once and current HP follows D15; this future gate is not permission to invent those rules now.

## Test plan (not executed)
Zero/exact/overkill damage; repeated hit after death; invalid/non-finite stats or damage; zero/max HP boundaries; actor-generation reuse against the frozen direct-rule fixture; exact numeric fixture regression. The actual application-boundary stale-damage check belongs to F03/F15 after the host exists, not a backward prerequisite for F02. Initial F02 acceptance verifies the base-only stat authority; F11/F12 consumer integration later adds equip/unequip, multi-level change and same-step damage/stat-change cases with expected values from approved D09/D10/D15.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Document rounding, clamp and ordering; simultaneous death integration with F07/D03.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
