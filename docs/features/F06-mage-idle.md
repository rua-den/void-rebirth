# F06 — Mage idle controller

Status: VERIFIED at 767e244 (local rows); T05 Warrior comparison PASS in DEMO1 at 5ad7af4 under owner delegation 2026-12-13. Evidence: [F04-F06 verification](../verification/F04-F06-arena-controllers.md).

## Goal and non-goals
Goal: Center-based ranged casting with observable behavior distinct from Warrior.

Non-goals: No advanced spells/skill tree, final AoE or final VFX.

## Dependencies and decisions
- Direct dependencies: [F03](F03-targeting-movement.md), [F04](F04-arena-spawn.md).
- Decision gates / open questions: D02 (death stops decisions); D11 (commands); D15 (center/recovery tolerance, targeting and cast delivery semantics); D16 where session-time behavior affects controller updates; class fixture under D08. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance. No projectile, AoE, displacement or recovery mechanic is approved by this specification.
- Verification prerequisite: the Warrior/Mage comparative acceptance uses a verified, versioned F05 fixture and compatible F03/F04 contracts. F06 implementation may proceed in parallel with F05 after its own prerequisites; F05 is a comparison-evidence prerequisite, not a new runtime or implementation dependency. Until that fixture exists, record the comparative criterion as BLOCKED and do not claim full F06 verification.

## Interfaces and ownership
- Contracts: Read actor/target snapshot; submit Cast intent to the shared application simulation host; use F03 range/cooldown/delivery contracts. The controller does not advance combat itself.
- Proposed owned paths: game/controllers/idle/mage/; game/content/classes/mage/; game/presentation/debug/mage/
- Feature-local tests: tests/unit/F06/, tests/integration/F06/, tests/scenarios/F06/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F06-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F06-T02 — Implement the approved center/target/cast transitions in feature-owned controller paths using F03; include single-controller fixtures.
- F06-T03 — Independent acceptance and affected-regression verification after all applicable implementation and comparative evidence tasks; report each criterion separately.
- F06-T04 — Create the feature-local Mage debug fixture with the same approved enemy layout, initial conditions and observation interval used for the F05 comparison.
- F06-T05 — Compare the two controllers using the verified F05 fixture; record differences in movement/position and attack behavior. Investigate unexplained differences in shared combat rules rather than introducing class-local damage logic.

T01 precedes implementation; T02 precedes the Mage debug fixture. T05 waits for T04 and the verified F05 comparison fixture; T03 is the acceptance gate. Assign exact files for each task; no task promotes this DRAFT specification.

## Acceptance criteria
Mage stays near center according to approved tolerance, attacks valid targets in range, does not copy Warrior patrol, stops on death.

| Scenario | Required observable result after the relevant decisions are approved |
|---|---|
| No valid target; target enters/leaves range | Center/target behavior follows D15; range and cooldown are validated by F03, with no class-local bypass. |
| Position at/outside center tolerance | The approved hold/recovery response is observed. Do not add knockback solely to create this fixture; an injected position is sufficient. |
| Cast target becomes invalid during the approved delivery sequence | Cancel, miss or other outcome matches the selected D15 policy; no damage is invented by presentation. |
| Player dies or application time is paused/interrupted | New intents stop on death; queued casts and time progression obey the shared approved ordering/time policy. |
| Warrior/Mage comparison | Both runs cite compatible contract versions and the verified F05 fixture; the documented class behaviors are observably distinct. Different damage totals alone are insufficient evidence of distinct behavior. |

Unset center tolerance, delivery policy or comparative fixture produces BLOCKED for the relevant criterion. Neither equal power nor an AoE advantage is implied.

## Test plan (not executed)
No targets; target leaves range; casting cooldown; displacement; death; class behavior comparison.

Include range/cooldown boundaries, invalid target at resolution, center boundary and injected displacement, queued cast during death, and the approved pause/resume behavior. Compare both classes under identical authored scenario conditions while recording their approved class-specific parameters. Local F06 tests may pass while comparative acceptance remains BLOCKED; report that distinction.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Measure casts/minute, kills/minute and survival versus Warrior; no forced parity claim.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
