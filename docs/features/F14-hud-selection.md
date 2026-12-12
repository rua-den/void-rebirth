# F14 — HUD, selection and feedback

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Minimal readable class/area selection, combat status, wave/farm, loot/equipment/EXP and save feedback.

Non-goals: No final art, store or advanced menu systems.

## Dependencies and decisions
- Direct dependencies: [F05](F05-warrior-idle.md), [F06](F06-mage-idle.md), [F07](F07-conquest-waves.md), [F08](F08-world-selection.md), [F09](F09-endless-farm.md), [F10](F10-loot-inventory.md), [F11](F11-equipment.md), [F12](F12-exp-leveling.md), [F13](F13-persistence.md).
- Decision gates / open questions: D02, D05, D06, D07, D09, D10, D14/D15 (inventory/stat interaction), D16 (application lifecycle). See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Read models and intents; application validates selection/equip/retry; save result.
- Proposed owned paths: game/presentation/hud/; game/presentation/world_map/; game/presentation/class_selection/; game/presentation/inventory/
- Feature-local tests: tests/unit/F14/, tests/integration/F14/, tests/scenarios/F14/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F14-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F14-T02 — Bind read-only combat/progression HUD state: HP, wave/mode, rewards, stats, unlock and save outcome.
- F14-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.
- F14-T04 — Add class/area selection and retry/stop commands through application validation; cover locked and placeholder destinations.
- F14-T05 — Add approved inventory/equipment interaction and rejection/overflow feedback; perform target-resolution and supported-input usability checks.

Freeze shared read models first. Assign screens/files narrowly for T02/T04/T05 and serialize any shared UI composition changes; T03 verifies the integrated head.

## Acceptance criteria
| ID | Scenario | Required observation / gate |
|---|---|---|
| F14-AC01 | Select class/area, retry, stop or equip | UI sends intents; application validates legality. HUD never mutates domain directly; locked/unplayable placeholder cannot launch. |
| F14-AC02 | Repeated click or stale screen after death/mode/profile change | Commands cannot duplicate reward/unlock or apply to an obsolete actor/profile. Approved D02/D05/D07 lifecycle supplies the expected state. |
| F14-AC03 | Full inventory, rejected equip, storage failure | Show the actual domain/storage result. Do not display saved/received/equipped success for a rejected operation; follow D06/D07/D14 for available recovery actions. |
| F14-AC04 | Rendered play at target 1080p and declared supported inputs | HP, death/retry, farm state, inventory capacity and placeholder status remain understandable without overlap or unreadable text. Record manual observations; headless scene smoke alone cannot pass usability. |
| F14-AC05 | Pause/focus/minimize/suspend and resume | HUD and command availability match D16; no assumed background-time policy. BLOCKED until D16 defines the expected behavior. |

The approved input/window-size support matrix must be recorded before claiming F14 complete. Policy-dependent checks remain BLOCKED until their decisions are resolved.

## Test plan (not executed)
Scene smoke; dead state; locked/unplayable selection; full inventory; equip rejection; save failure; repeated clicks; stale actor/profile read model; mode change; focus/suspend policy; manual 1080p readability and supported-input checks.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Readable at target resolution; avoid particle/UI update overload; manual usability test needed.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
