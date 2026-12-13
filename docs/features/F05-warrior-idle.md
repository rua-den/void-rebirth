# F05 — Warrior idle controller

Status: VERIFIED at 7f927e1 under owner delegation 2026-12-13 (decisions DELEGATED, pending owner review). Evidence: [F04-F06 verification](../verification/F04-F06-arena-controllers.md).

## Goal and non-goals
Goal: Bounded patrol, approach, attack and chain nearby targets; first playable debug prototype.

Non-goals: No Mage, full waves, loot, manual control or final visuals.

## Dependencies and decisions
- Direct dependencies: [F03](F03-targeting-movement.md), [F04](F04-arena-spawn.md).
- Decision gates / open questions: D02 (death stops decisions); D11 (commands); D15 (patrol versus pursuit, target/range/attack semantics); D16 where session-time behavior affects controller updates; class fixture under D08. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance. These references do not approve a radius, pursuit policy or time policy.

## Interfaces and ownership
- Contracts: Read actor/target snapshot; submit Move/Attack intents to the application simulation host introduced by F03, which dispatches to F03 domain rules; patrol radius and fallback. The controller does not advance combat itself.
- Proposed owned paths: game/controllers/idle/warrior/; game/content/classes/warrior/; game/presentation/debug/warrior/
- Feature-local tests: tests/unit/F05/, tests/integration/F05/, tests/scenarios/F05/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F05-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F05-T02 — Implement the approved patrol/search/approach/attack/retarget transitions in feature-owned controller paths, using the frozen F03 contract; include transition-level fixtures.
- F05-T03 — Independent acceptance and affected-regression verification after the implementation and debug-fixture tasks; report reproducible evidence for each criterion.
- F05-T04 — Create feature-local one-enemy and multi-enemy debug fixtures through the shared application boundary; expose the inputs and observable state needed for F06 comparison. Do not create a separate combat implementation.
- F05-T05 — Exercise target loss, pursuit boundaries and death/session interruption against F03/F04; record the fixture version and verification evidence for downstream comparison.

T01 precedes implementation; T02 precedes T04/T05; T03 is the acceptance gate. A subtask assignment must name exact files inside the proposed paths and the relevant approved contract version. The task list is still DRAFT.

## Acceptance criteria
Patrol is bounded in no-target state; valid nearby chained target selected without forced center return; dead player stops intents.

The following oracles must be completed from approved D02/D15/D16 rules before READY; a missing expected result is BLOCKED, not a passing test:

| Scenario | Required observable result |
|---|---|
| No target; target exactly at or outside approved acquisition/pursuit boundary | Position and selected target follow the separately documented patrol and pursuit rules; no implicit conflation of the two radii. |
| Target dies, disappears or becomes invalid between intent and resolution | F03 rejects invalid resolution; the controller transitions to its approved search/retarget state without an extra hit. |
| Several equally eligible targets; chained kills | Stable selection follows the approved tie-break; eligible nearby chaining does not force a center return after every kill. |
| Player dies with a queued attack or movement intent | No new controller intents after death; already queued work resolves or is canceled according to the approved shared ordering contract. |
| Pause/background/suspend boundary | Controller and cooldown behavior matches the application time policy; the controller does not invent elapsed-time rewards or catch-up. |

Capture a small visual observation of target choice, pursuit and attack feedback. This supports a readability review, not a claim of balance or retention.

## Test plan (not executed)
No targets; distant target/radius boundary; target dies; chained kills; death; repeat seeded smoke.

Add fixtures just below/at/above each approved boundary, deterministic equal-distance selection, target loss during approach, death during a queued action, and pause/resume using the shared clock harness. Record the exact approved expected transition for each fixture. An F05 local smoke does not prove the F06 comparative criterion or the full conquest loop.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Measure responsiveness and kills/minute with fixture; clarify pursuit radius versus patrol radius before READY.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
