# Execution roadmap — proposed

Status: Phase 00 was owner-authorized on 2026-12-13. MVP execution follows the [owner's delegated decisions](decisions/DELEGATED-2026-12-13.md). Implementation and verification state are tracked in the [feature index](features/INDEX.md).

Use the [MVP acceptance and integration checklist](MVP_ACCEPTANCE.md) for the current evidence, remaining checks, and merge handoff.

| Phase | Features | Visible output / gate |
|---|---|---|
| 00 Foundation | F00 -> F01 | Minimal Godot project and runner, pinned tools, validated first-combat contracts and ownership/data slice. Later contracts are registered as pending, not frozen speculatively. |
| 01 First combat | F02 -> F03 -> F04 -> F05 | F03 delivers the minimal simulation host; F04 wires the shared composition increment. Launch Warrior debug combat, chase/attack/kill/death; record smoke, early profile and readability observations. |
| 02 Arena and classes | F06, F07 | Mage behavior visibly distinct; short debug wave fixture and canonical 30-wave/boss state machine. |
| 03 RPG progression | F10/F12 -> F11 (F11 depends on F10) | Observe loot, EXP/level and manual equipment through developer harnesses. Final HUD deferred to F14. |
| 04 Complete MVP | F08 -> F09 -> F13 -> F14 -> F15 | World selection, stable farm, versioned save, minimal HUD, a shared Godot Stickerman rig with live class animation and readable 1080p framing, full 30-wave integration, and manual playtest. |
| 05 Validation | F16 | Approved numeric balance and performance evidence; fix regressions, not scope creep. |
| Later / separate approval | No MVP IDs | Character evolution, visual polish beyond MVP, builds, rebirth, more classes/maps, offline/action mode. |

F08 could be developed after F07 in parallel with Phase 03 only if owner approves its decisions and paths are disjoint. Milestone ordering above is conservative and topologically valid. Debug harnesses are feature-local rather than a second gameplay system. A shortened wave fixture is not proof the canonical 30-wave flow works.

Phase 03 can use separate loot/EXP work packages after their contracts and approval slices are ready. F05/F06 may implement independently after F04, but F06's comparative acceptance requires the verified F05 fixture. F15 extends the already running composition and tests the complete loop; it is not the first time modules are wired together. Gather manual feedback as soon as the relevant prototype exists, while final HUD remains F14.

## Phase 00 entry and exit

Current verdict: **AUTHORIZED FOR PHASE 00; NOT COMPLETE**. The owner explicitly approved F00, the initial F01 slice, the tooling package and independent-character ownership. F00 is VERIFIED on the feature branch (AC01–AC04); F01 implementation awaits Orchestrator dispatch. See [owner record](DECISIONS.md#owner-approval--2026-12-13) and [execution handoff](PHASE00_EXECUTION.md). No repeat approval is required for this already authorized scope.

| Gate | Minimum condition | Current state |
|---|---|---|
| Start F00 only | Explicit owner approval of F00 scope; D11 engine/tooling slice with exact version/renderer/runner and Windows/CI execution plan; assigned base SHA, owned paths and verifier. | SATISFIED: owner answers 1A/2A; assignments and pins recorded. Minimal bootstrap implemented on the feature branch. |
| Start F01 | F00 verified at an identified SHA; owner-approved F01 scope; D11 first-combat contract slice and D07 profile/class ownership/data slice. | Scope and ownership APPROVED; [core plan](contracts/F01-core-v0.md) prepared. F00 prerequisite SATISFIED: [verified](verification/F00-bootstrap.md) including rendered Windows AC04. Full loot/save behavior need not be approved yet. |
| Exit Phase 00 | F00 import, runner positive/negative controls and minimal scene checks have real evidence; F01 core contract/validation fixtures pass; subsequent pending slices and owners are recorded. | SATISFIED: F00 and F01 VERIFIED ([F01 record](verification/F01-content-contracts.md)). Documentation cannot satisfy these checks. |

D01–D06, D08–D10 and D14–D16 block their applicable gameplay consumers. They do not all block an empty-project F00 bootstrap. The current approval covers F00 and the initial F01 slice; it does not authorize Phase 01, combat/progression implementation, class switching, monetization or a performance claim. No phase duration or numerical tuning is inferred from this table.

## Ready/exit criteria

Before any implementation: approve scope, phase and relevant decision IDs; review proposed dependencies/ownership; assign base SHA. F00 establishes exact commands and environment; no invented test results. Before each milestone exit: independent Tester verifies feature acceptance, Orchestrator reruns affected regressions, demo is reproducible, blockers and deviations are recorded. F15 verifies functional MVP; F16 verifies balance and performance against D08; neither implies market success or fun without playtesting.

No schedule, budget or production readiness claim is made. Owner reviews results before later scope.
