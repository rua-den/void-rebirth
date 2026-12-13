# F15 — Vertical slice integration

Status: BLOCKED for acceptance. The runtime is implemented on the integration candidate. Normal seed-1 progression did not finish for either class. See the [MVP acceptance checklist](../MVP_ACCEPTANCE.md) for evidence and pending coverage.

## Goal and non-goals
Goal: Compose approved features into complete canonical MVP; cross-system regression and manual playtest.

Non-goals: No scope expansion or post-MVP progression.

## Dependencies and decisions
- Direct dependencies: [F00](F00-bootstrap.md), [F01](F01-content-contracts.md), [F02](F02-combat-health.md), [F03](F03-targeting-movement.md), [F04](F04-arena-spawn.md), [F05](F05-warrior-idle.md), [F06](F06-mage-idle.md), [F07](F07-conquest-waves.md), [F08](F08-world-selection.md), [F09](F09-endless-farm.md), [F10](F10-loot-inventory.md), [F11](F11-equipment.md), [F12](F12-exp-leveling.md), [F13](F13-persistence.md), [F14](F14-hud-selection.md).
- Decision gates / open questions: All relevant approved MVP decisions. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Incrementally delivered composition root, command/event order, checkpoint/reward identity, full run scenario. F03/F04 already require minimal application composition for earlier debug runs; F15 completes integration rather than owning the first executable wiring.
- Proposed owned paths: game/application/composition/; tests/scenarios/F15/
- Composition is shared across milestone increments, not concurrently owned: F04 delivers the first increment; F15 receives the later explicit writer assignment. Other features consume the accepted composition or request a serialized change through Orchestrator.
- Feature-local tests: tests/unit/F15/, tests/integration/F15/, tests/scenarios/F15/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F15-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F15-T02 — Complete existing composition and canonical 30-wave scenarios for both classes, with approved boss outcomes and one-time unlock.
- F15-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.
- F15-T04 — Exercise progression and lifecycle scenarios across loot, EXP, equipment, full inventory, farm and death/retry.
- F15-T05 — Execute cross-system checkpoint/crash/reload cases and manual player-choice/usability sessions; collect exact-SHA evidence.

Shared composition changes are serialized. T03 verifies the combined T02/T04/T05 result and affected upstream regressions; integration must not silently choose unresolved rules.

## Acceptance criteria
| ID | Scenario | Oracle and gate |
|---|---|---|
| F15-AC01 | Both classes run canonical first conquest | Exactly the approved 30-wave flow and boss rule; no premature wave clear, duplicate terminal outcome or placeholder launch. A short debug fixture cannot substitute. |
| F15-AC02 | Same-step player/boss death, late event from an aborted attempt, retry and repeated completion | Match D01/D02/D03/D06 and frozen ordering/identity. No event from an obsolete run mutates the current run; approved legitimate retries remain distinguishable. |
| F15-AC03 | Full inventory plus kill EXP; equip/level changes during allowed run states | Match approved overflow, disposal/replacement and HP/stat timing rules (D06/D09/D10/D14/D15). BLOCKED where the expected result remains unresolved. |
| F15-AC04 | Fault between death, each reward effect, unlock, checkpoint acknowledgement, temp write and replacement; then reload | Follow F13's approved crash-point table. A recovered snapshot has matching progression, receipts and attempt identity; consumed effects never duplicate. Do not assume all reward effects have identical overflow outcomes. |
| F15-AC05 | Farm entry, stop/death, quit/focus/suspend and long session | Match D04/D05/D07/D16; preserve stable authored difficulty and default stay. Entity, queue, receipt/history and save growth must obey the approved bounded-state policy. |
| F15-AC06 | Manual first-session playtest | Record whether players understand class behavior, gear choice, death recovery and the one-area completion/placeholder limit. Functional PASS does not establish retention or a real farm-versus-next-area choice. |

Every policy-dependent row is BLOCKED until its approved oracle exists. Report results per row and for the exact integration SHA; no feature-wide PASS with missing required evidence.

## Test plan
Same-step boss/player death; repeated/reordered and obsolete-run events; full inventory plus EXP; equipment/level HP effects; each checkpoint crash point; reload and valid backup recovery; locked/placeholder selection; both classes; long farm; pause/suspend policy. Run affected regressions again on the integrated candidate after conflict resolution or rebase.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Collect session metrics and performance observations; no fun/balance claim from tests alone.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
