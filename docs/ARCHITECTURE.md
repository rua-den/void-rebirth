# VOID REBIRTH — implemented V1 foundation architecture

Architecture GO for owner-approved development main `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158` (2026-12-15), [PR #1](https://github.com/rua-den/void-rebirth/pull/1); public release HOLD. This describes the integrated seams, not a request to restart refactoring. [Pre-hardening review](architecture/V1_FOUNDATION_REVIEW.md) and [merge handoff](architecture/V1_MERGE_HANDOFF.md) are historical. [Acceptance ledger](MVP_ACCEPTANCE.md) separates evidence from residual work.

## Runtime structure and authority

```mermaid
flowchart TD
  INPUT["DesktopInputAdapter / future input source"] --> UI["MvpMain: screens / lifecycle"]
  UI -->|commands| APP["MvpGame facade"]
  APP --> SESSION["CombatSession / ConquestDirector / SpawnService"]
  SESSION --> HOST["SimulationHost: fixed-step authority"]
  HOST -->|phase-scoped query and snapshot| CTRL["IntentSource: Warrior / Mage / enemy AI"]
  CTRL -->|IntentBatch| HOST
  HOST --> RULES["Domain: movement / attacks / HP / stats"]
  APP --> PROG["Rewards / equipment / EXP / world"]
  APP --> SAVE["ProfileSaveStore / codec"]
  APP --> CONTENT["Catalogs / V1Roster"]
  HOST -->|ordered step results| APP
  APP --> PROJ["CombatVisualProjection: detached value rows"]
  PROJ --> BRIDGE["CombatPresentationBridge: scope filter"]
  APP -->|read model / snapshots| UI
  UI --> BRIDGE
  BRIDGE --> ARENA["ArenaView / contact queue"]
  ARENA --> RIG["LivePlayerRig / enemy rigs / opt-in atlas"]
  RIG --> MOTION["Runtime rig / locked motion JSON"]
  UI --> HUD["Menu / class preview / HUD / inventory / world"]
  UI --> TELEMETRY["PlaytestPerformanceSampler"]
```

Arrows show runtime calls and data flow, not permission for inward code to import presentation. One authoritative simulation; visual positions/contact timing never feed back into damage, cooldowns, movement, reward or unlock rules.

| Layer | Actual source and responsibility |
|---|---|
| Content | `game/content/` validated read-only authored definitions; `classes/v1_roster.gd` maps warrior/mage to player_warrior/player_mage. CharacterId is distinct from ClassId. Preserve save/item identities. |
| Domain | `game/domain/` authoritative pure combat, inventory, progression and stat rules. No scene/file-I/O dependency. |
| Application | `game/application/composition/mvp_game.gd`, `combat_session.gd`, spawning/conquest/world services and simulation host/clock; commands, run lifecycle, rewards and checkpoint scheduling. |
| Controllers | `game/application/simulation/intent_source.gd`, `controller_target_query.gd`, `game/controllers/idle/idle_player_source_factory.gd`, idle/enemy sources. Player source per attempt; query valid only during intent-production phase. |
| Projection | `game/application/projection/combat_visual_projection.gd` ordered detached read-only value rows, scoped identity and optional last-known anchors. |
| Platform | `game/platform/input/desktop_input_adapter.gd`; existing clock/window policies. Not completed manual/touch/gamepad combat. |
| Presentation | `game/presentation/mvp/`, `bridge/combat_presentation_bridge.gd`, `arena/`, `screens/`, `hud/`, `characters/`, `enemies/`, `environment/`, `audio/`, `telemetry/playtest_performance_sampler.gd`. Read models, snapshots, events; callback commands. |
| Persistence | `game/persistence/` versioned save mapping/store and backup/recovery. Checkpoint timing owned by application. Preserve schema and stable IDs unless approved migration is tested. |
| Art/runtime package | `game/presentation/characters/runtime/rig/`, `runtime/motion/`, `runtime/data/library.json`, `lock_overrides.json`. Live rig consumes promoted runtime modules. Labs are authoring only; `tools/release/build_windows.py` stages explicit runtime allowlist. |

## Stable seams
- Input: supply an attempt-scoped player IntentSource factory via existing composition. Idle remains default. Future manual input translates approved actions into legal intents; do not duplicate host, clock or attack rules. Query closes after phase; reject stale attempts.
- Gameplay: one stat/HP/reward authority, stable explicit fixed-step order, seeded RNG, scoped generation/attempt/actor identities and durable entitlement. Change catalog/rules only with approved decision, acceptance fixture and migration if needed. See [delegated decisions](decisions/DELEGATED-2026-12-13.md).
- Presentation: consume committed read model, detached snapshots and ordered cues via [presentation bridge](visual/PRESENTATION_BRIDGE.md); render-only effects do not create/retime damage. Frame interpolation must preserve per-tick reversals/spawn/death/contact cues. Gear uses committed template ID, not a second stat calculator.
- Lifecycle: Start/Retry failure disposes transient work without reusing durable attempt identity. Terminal intermission recognizes only the exact already-retired scope with no active successor; retain strict general SpawnService validation. F07/F15 regressions cover these.
- Persistence: validate before replacing live state; independent character ownership, stable committed progression and recovery. No implicit class switching, transfer or offline rewards.
- Art: preserve [body/mount/motion lock](visual/CHARACTER_BASE_LOCK.md). Runtime imports cannot depend on production_lab/tools/docs. Stock default, independent Warrior/Grunt atlas opt-ins; no global renderer/engine changes.

## Deliberately deferred
No general renderer factory, arbitrary roster, frame-only presentation or completed action/mobile platform. ArenaView still binds concrete live rig and observes ticks. Manual combat, touch, new skills/classes/maps, Smith/evolution, speed modifiers and save migration need feature-specific approval. Introduce only the seam required by that feature, not a speculative foundation refactor.

## Ownership and regression
Use [canonical workflow](REVIEW_HANDOFF.md) with exact shared-path assignment. Serialize facade, MvpMain, ArenaView, simulation contracts, project settings and CI. Pinned Godot 4.7.2 Standard, GUT 9.7.1, Compatibility; `python tools/bootstrap/check.py` covers static guard, import, canonical suites and smoke. [Post-merge CI](https://github.com/rua-den/void-rebirth/actions/runs/49465088821) passed 733 root JUnit executions. Cross-revision traces and native qualification remain separate. No claim of 60 FPS or final balance. Historical contract slices and original proposal: [pre-sync architecture](https://github.com/rua-den/void-rebirth/blob/3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158/docs/ARCHITECTURE.md); preserve their invariants and individual feature acceptance criteria.
