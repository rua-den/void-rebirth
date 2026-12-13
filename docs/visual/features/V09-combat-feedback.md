# V09 — Resolved combat feedback and effects

Status: **DRAFT — no implementation authorization.** Wave: W3. Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
Facade emits combat_action_requested with attacker only after simulation_advanced; current action pose cannot know target, damage or removed death actor. SimEvent.amount is formula damage, not necessarily HP actually removed. AttackHit has damage and applied fields.

## Dependencies and boundaries
- Direct prerequisites: V00,V03; G1 resolved event payload; V04 integration seam.
- Existing feature/decision references: F02/F03/F07/F10/F12; SimEvent, AttackHit, MvpGame._on_stepped
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `game/presentation/fx/`
- `assets/fx/`
- `tests/unit/V09/`
- `tests/scenarios/V09/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Use existing authoritative models and events; no new gameplay mechanics.

## Actionable tasks
- V09-T01 — Define event-to-effect mapping: melee arc, Mage instant cast/bolt cosmetic, enemy hit flash, floating damage, death/reward/level cue. Use G1 resolved actor+target identity and positions, not animation callbacks. If only formula amount is available, label semantics or omit numbers; do not infer per-hit damage from aggregate HP delta.
- V09-T02 — Handle multiple hits same tick, target removed before snapshot, dedupe by producing scope + event ID, and stop/retry purge. Use bounded pools, TTL and coalescing at 4x; no impact on timing, positions, RNG or entitlement. Loot is automatic; cosmetic loot cue never a ground pickup.
- V09-T03 — Validate visual effects at 1x and 4x with rapid and simultaneous hits, rejected intent, overkill, player/boss same-step death, full pack and administrative despawn. Tune glow/shake intensity under owner-approved accessibility limits.

## Acceptance criteria (not run)
- **V09-AC01:** Every emitted impact/damage cue maps to one accepted resolved event; duplicate/rejected event produces no new hit; numbers use explicitly frozen semantics; death still visible if actor was removed in final snapshot.
- **V09-AC02:** Melee and cast effects read differently and do not suggest new AoE, delayed projectile, critical, dodge or telegraph mechanics. Reward cue reflects actual admission/rejection and EXP independently.
- **V09-AC03:** Bounds on nodes/particles/text and queue measured under 4x boss/adds; clear effects on profile/attempt boundary; identical simulation trace.

## Required evidence
Event-correlated normal gameplay video + frame sequence, rejected-hit/overkill and same-tick tests; stress clip at 4x; before/after R1 comparison without fabricated damage.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
