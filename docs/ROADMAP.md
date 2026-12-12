# Execution roadmap — proposed

Status: REVIEW DRAFT. A milestone is a testable increment, not a date estimate or authorization. All F00–F16 remain DRAFT until explicitly approved.

| Phase | Features | Visible output / gate |
|---|---|---|
| 00 Foundation | F00 -> F01 | Minimal Godot project, headless runner, pinned tools, validated contracts. Owner reviews decisions relevant to next phase. |
| 01 First combat | F02 -> F03 -> F04 -> F05 | Launch a debug arena with Warrior and enemies; chase/attack/kill/death; record smoke and early profile. |
| 02 Arena and classes | F06, F07 | Mage behavior visibly distinct; short debug wave fixture and canonical 30-wave/boss state machine. |
| 03 RPG progression | F10/F12 -> F11 (F11 depends on F10) | Observe loot, EXP/level and manual equipment through developer harnesses. Final HUD deferred to F14. |
| 04 Complete MVP | F08 -> F09 -> F13 -> F14 -> F15 | World selection, stable farm, versioned save, minimal HUD, both classes, full 30-wave integration and manual playtest. |
| 05 Validation | F16 | Approved numeric balance and performance evidence; fix regressions, not scope creep. |
| Later / separate approval | No MVP IDs | Character evolution, visual polish beyond MVP, builds, rebirth, more classes/maps, offline/action mode. |

F08 could be developed after F07 in parallel with Phase 03 only if owner approves its decisions and paths are disjoint. Milestone ordering above is conservative and topologically valid. Debug harnesses are feature-local rather than a second gameplay system. A shortened wave fixture is not proof the canonical 30-wave flow works.

## Ready/exit criteria

Before any implementation: approve scope, phase and relevant decision IDs; review proposed dependencies/ownership; assign base SHA. F00 establishes exact commands and environment; no invented test results. Before each milestone exit: independent Tester verifies feature acceptance, Orchestrator reruns affected regressions, demo is reproducible, blockers and deviations are recorded. F15 verifies functional MVP; F16 verifies balance and performance against D08; neither implies market success or fun without playtesting.

No schedule, budget or production readiness claim is made. Owner reviews results before later scope.
