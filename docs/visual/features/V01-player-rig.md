# V01 — Modular shared player rig

Status: **DRAFT — no implementation authorization.** Wave: W1. Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
Existing StickmanRig already has hierarchical joints, facing, actor identity and pose APIs; migrate incrementally, do not discard. Its rendered glyphs are primitive and class_id-driven. ArenaView uses feet ground point, scale 2.0 under 0.72 parent in normal shell.

## Dependencies and boundaries
- Direct prerequisites: V00; frozen actor/pivot API.
- Existing feature/decision references: F04/F14; existing arena/stickman_rig.gd and rig preview
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `game/presentation/characters/rig/`
- `tests/unit/V01/`
- `tests/scenarios/V01/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Use existing authoritative models and events; no new gameplay mechanics.

## Actionable tasks
- V01-T01 — Extract the existing joint hierarchy into reusable Node2D scene/script; preserve configure, observe_snapshot, play_combat_action, preview_pose, body_height and visual_height behavior through a compatibility wrapper assigned to V15. Stable named head, body, hip, front/back hand, ankle, knee, elbow and shoulder mount lookup; document local axes and z-order.
- V01-T02 — Define ground pivot, mirrored facing, stable mount transforms, outline thickness and class-independent proportions; support snapshot-only positioning, reset on full actor identity/generation changes. No collision nodes or authoritative root motion.
- V01-T03 — Add feature-local pose/anchor harness and tests for both classes, both facings, reconfigure/dispose and neutral height; V15 migrates live and legacy debug/preview consumers without two competing rigs.

## Acceptance criteria (not run)
- **V01-AC01:** Same rig scene for Warrior/Mage; all documented anchors exist and retain gear attachment during turning/pose changes; no transform drift after 100 pose switches.
- **V01-AC02:** In default normal view measure neutral head-to-feet 90–105 visible px (weapon excluded); feet stay at projected snapshot position, proposed tolerance ≤2 logical px in settled frames; show health bars clear.
- **V01-AC03:** Same seed/commands produce identical actor positions, ranges, HP, cooldowns and event sequence; stale ActorRef cannot animate new actor; dash pose preview only.

## Required evidence
Both facings, anchor overlay and size measurement; live normal game 10s per class with feet overlay off/on; compare R1 framing and R2/R3 body hierarchy.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
