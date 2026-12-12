# F01 — Content IDs and domain contracts

Status: AWAITING DISPATCH — Phase 00 scope and D07 independent-character ownership are owner-approved (2026-12-13); the F00 prerequisite is [VERIFIED](../verification/F00-bootstrap.md), including target-Windows rendered smoke. The Orchestrator assigns base SHA and the single contract writer before implementation. The [core contract plan](../contracts/F01-core-v0.md) is prepared. No executable F01 contracts or verified tests exist yet.

## Goal and non-goals
Goal: Define the minimum first-combat content/runtime/command contracts, and a controlled process for later contract slices before their consumers.

Non-goals: No concrete combat algorithm, complete future economy/save schema, final balance or generalized framework.

## Dependencies and decisions
- Direct dependencies: [F00](F00-bootstrap.md).
- Decision gates: D07 identity/ownership slice APPROVED for independent Warrior/Mage characters; durable-save policies remain pending. D11 technical core conventions are concretized in the [core plan](../contracts/F01-core-v0.md) within the authorized scope and must be versioned with their implementation. D15 is required only where a current interface depends on gameplay; the initial validation/copy/order fixture does not resolve combat. Later run/reward/save slices require their applicable owner decisions. See [decision register](../DECISIONS.md). Fixture values are not final balance.

## Interfaces and ownership
- Contracts: First-combat IDs, authored Resource adapters, distinct runtime actors, stat inputs/results, intents, snapshots, step/order, fixture RNG and numeric units. Later slices follow [architecture](../ARCHITECTURE.md#contract-slices-proposed-freeze-before-their-consumers).
- Proposed owned paths: game/content/definitions/; game/domain/contracts/; docs/contracts/
- Feature-local tests: tests/unit/F01/, tests/integration/F01/, tests/scenarios/F01/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F01-T01 — Identify the first-combat slice, its approved decisions, named consumers and owned files; mark deferred run/economy/save surfaces explicitly unresolved.
- F01-T02 — Define only the accepted first-combat schemas; validate IDs, references and numeric ranges with small valid/invalid fixtures.
- F01-T03 — After T02/T04, independently verify acceptance and report exact commands, tested SHA and fixture evidence.
- F01-T04 — Document owner/version, command and snapshot units, runtime isolation, stat-calculation boundary and explicit-step/event-order fixture. Record the change/retest process for later shared interfaces.

Later slice work receives a separately approved task assignment before the relevant feature starts. Completing the first-combat slice does not approve a reward, retry, inventory or save policy.

## Acceptance criteria
- F01-AC01: Invalid IDs, references and approved numeric ranges fail with a diagnostic identifying the definition and field; no partially accepted catalog replaces valid data.
- F01-AC02: Two runtime actors created from one definition have independent mutable state; nested collections/Resources do not leak runtime mutations back into authored definitions or another actor.
- F01-AC03: The same accepted fixture, seed, explicit steps and ordered inputs reproduce the expected pure-rule outputs on the pinned environment. This is not a cross-platform physics/replay claim.
- F01-AC04: Every implemented shared surface has an owner, version, approved decision reference, fixture and consumer list. Deferred surfaces have no invented production behavior and do not block unrelated first-combat work.

## Test plan (not executed)
Duplicate/missing IDs; broken references; empty catalogs where disallowed; negative/non-finite/out-of-range numbers per accepted schema; top-level and nested Resource mutation isolation; fixture replay; definition validation failure preserving the prior valid catalog. Before later slices are accepted, add their own run-generation, entitlement, stat-composition and checkpoint-consistency cases rather than declaring them covered by a generic seeded test.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Avoid premature abstraction; distinguish authored tuning from runtime; freeze changes through Orchestrator.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
