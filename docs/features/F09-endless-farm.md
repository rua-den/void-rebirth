# F09 — Endless farm

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Distinct conquered-area farming mode with stable authored difficulty and default stay.

Non-goals: No offline rewards, hidden scaling or unapproved repeat boss.

## Dependencies and decisions
- Direct dependencies: [F07](F07-conquest-waves.md), [F08](F08-world-selection.md).
- Decision gates / open questions: D02, D04, D05; D06 for recurring reward entitlement; D07 for checkpoint ownership/data shared with F13; D16 for pause/background/suspend and backlog behavior. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance. The approval must distinguish default stay from automatic farm entry and define the actual entry/exit trigger.

## Interfaces and ownership
- Contracts: Run mode state; spawn schedule and counts; area eligibility; failure/stop events.
- Proposed owned paths: game/domain/waves/farm/; game/application/farm/; game/content/farm/
- Feature-local tests: tests/unit/F09/, tests/integration/F09/, tests/scenarios/F09/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F09-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F09-T02 — Implement the approved farm state transitions and stable authored schedule through existing spawn/combat contracts; include entry/exit fixtures.
- F09-T03 — Independent acceptance and affected-regression verification after the lifecycle and bounds tasks; retain the workload and observed limits.
- F09-T04 — Integrate stop/death/pause and safe-boundary selection using approved command/event ordering; prove stale work from an ended run cannot affect its successor.
- F09-T05 — Establish a repeatable long-farm fixture and inspect entity, pending-spawn, queued-event and retained-history bounds. Specify the F10/F12/F13 integration evidence still required at F15; do not implement their stores in F09.

T01 precedes implementation; T02 precedes T04/T05; T03 is the acceptance gate. Assign exact task-owned files; shared lifecycle/composition changes remain serialized. Every task remains subject to owner approval.

## Acceptance criteria
After conquest, default remains in area; farm does not escalate or auto-travel; death/exit follows approved rules; no unbounded entities.

| Scenario | Required observable result after policy approval |
|---|---|
| Entry before first conquest success; entry after success | Eligibility and the farm-start trigger match D04/D05. Do not infer that an unconquered area can be farmed to solve a first-conquest recovery problem. |
| Repeated farm cycles | Authored difficulty and spawn schedule remain stable; legitimate new spawn/cycle identities remain distinguishable from repeated delivery of an old event. |
| Stop/death/selection request with live enemies and pending spawns | The approved safe-boundary and reward policy is applied once; stale spawn/attack/reward work cannot mutate a later run. |
| Pause, background execution, suspend or large elapsed-time gap | Simulation advancement follows D16 and stays bounded; no offline entitlement is introduced by assumption. |
| Sustained farm | Approved workload bounds cover active entities, pending spawns, command/event queues, reward receipts/deduplication history, diagnostic logs and save size where retained. Each retained structure has an owner and retention policy. |

F09 owns its lifecycle and queue bounds. F10/F12 own reward/EXP state and F13 owns persisted representation; their combined memory/save behavior is verified in F15/F16 once those implementations exist. F09-only evidence must state which downstream stores were fixtures. Choose a retention/compaction policy that preserves the approved duplicate-event semantics; deleting receipts without such a policy is not a fix.

## Test plan (not executed)
Entry before/after victory; repeated cycles; stop/death; long run entity count; no duplicate unlock.

Add a bounded long-run fixture with recorded duration/cycle count and workload; repeated old event versus legitimate new cycle; interruption while spawns are pending; late callback from a stopped run; repeated stop request; queue saturation; and pause/resume. At F15 add reward/EXP receipt growth and save-size observations, then reload and repeat an old event to verify the approved entitlement policy. Numeric limits and duration require D08 approval; absent limits yield observations, not a performance PASS.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Measure sustained rewards/minute and performance; repeated farm reward entitlement must align with F10.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
