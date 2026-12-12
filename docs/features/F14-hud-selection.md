# F14 — HUD, selection and feedback

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Minimal readable class/area selection, combat status, wave/farm, loot/equipment/EXP and save feedback.

Non-goals: No final art, store or advanced menu systems.

## Dependencies and decisions
- Direct dependencies: [F05](F05-warrior-idle.md), [F06](F06-mage-idle.md), [F07](F07-conquest-waves.md), [F08](F08-world-selection.md), [F09](F09-endless-farm.md), [F10](F10-loot-inventory.md), [F11](F11-equipment.md), [F12](F12-exp-leveling.md), [F13](F13-persistence.md).
- Decision gates / open questions: D02, D05, D06, D07, D09, D10. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Read models and intents; application validates selection/equip/retry; save result.
- Proposed owned paths: game/presentation/hud/; game/presentation/world_map/; game/presentation/class_selection/; game/presentation/inventory/
- Feature-local tests: tests/unit/F14/, tests/integration/F14/, tests/scenarios/F14/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F14-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F14-T02 — Implement minimal screens; show HP, wave/mode, rewards, stats and unlock; show errors/retry/death and save outcome.
- F14-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.

## Acceptance criteria
User can select class, observe states, equip, retry and choose unlocked area without HUD directly mutating domain; placeholder cannot launch.

## Test plan (not executed)
Scene smoke; dead state; locked/unplayable selection; full inventory; equip rejection; save failure; mode change.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Readable at target resolution; avoid particle/UI update overload; manual usability test needed.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
