# V14 — Audio and accessibility/game feel

Status: **DRAFT — no implementation authorization.** Wave: W4. Baseline: `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. See [review report](../REVIEW_REPORT.md), [execution and interface contract](../EXECUTION_PLAN.md), [reference manifest](../references/README.md).

## Goal and source-grounded gap
Visual draft calls for licensed audio and volume controls, but audio cannot advance simulation or promise persisted settings without an approved storage policy.

## Dependencies and boundaries
- Direct prerequisites: V00,V09; G1 event IDs and V06 settings/navigation agreement.
- Existing feature/decision references: D11/D15/D16; existing Compatibility renderer and no audio settings persistence contract
- Own only the following proposed future write paths (exact task allowlist must be refined before dispatch):
- `game/presentation/audio/`
- `assets/audio/`
- `tests/unit/V14/`
- `tests/scenarios/V14/`
- All other paths read-only; no edits to combat, controller, content balance, save schema, project config or shared composition. V15/Orchestrator alone owns legacy wiring and serialized approved interface changes. Use existing authoritative models and events; no new gameplay mechanics.

## Actionable tasks
- V14-T01 — Create original or license-compatible short cues for valid melee/cast/hurt/death/loot/enrage plus restrained ambience; provenance per file, no third-party ripped media.
- V14-T02 — Route by accepted resolved events, bounded concurrent voices and duplicate suppression; audio buses master/music/SFX or approved simplified option; implement session-only volume/mute controls unless owner approves a separate preferences store. V15 owns shared audio bus/project changes.
- V14-T03 — Define reduced-flash/shake controls with V09 or owner-approved defaults; respect pause/stop/retry, background focus policy and 4x overload. No hitstop altering simulation.

## Acceptance criteria (not run)
- **V14-AC01:** Audio cues match actual events (no rejected/duplicate hit sound), clear distinction between Warrior/Mage and boss; no old audio after retry.
- **V14-AC02:** Volume/mute operates on actual buses, settings labels truthful, no profile schema change; focus/pause behavior verified.
- **V14-AC03:** Voice count bounded under 4x/add workload; no sim timing, RNG or damage changes; licenses/attribution complete.

## Required evidence
Continuous normal play with audible cues and volume/mute demonstration; event/audio log, concurrency observation and asset licenses; silent mode remains playable.

Use [shared evidence and regression protocol](../EXECUTION_PLAN.md#verification-and-evidence). Record base/head, prerequisites, tool versions, exact command/exit code, fixture and outcome per criterion. A preview or mockup is not runtime proof. Tests are NOT_RUN; no PASS/READY until approved prerequisites and independent evidence.
