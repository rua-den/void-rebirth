# V1 foundation architecture review — preserve combat, decouple presentation and control

**Historical review, superseded status:** Bounded hardening implemented, independently reviewed and owner-approved merge `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158` landed on 2026-12-15. Architecture/development GO; public release HOLD. See [implemented architecture](../ARCHITECTURE.md) and [acceptance ledger](../MVP_ACCEPTANCE.md). Original findings/HOLD/pins below concern the pre-hardening tree; do not reopen this refactor as an active task.

**Status: PROPOSED FOUNDATION HARDENING; implementation requires owner approval. Architecture gate HOLD for the proposed V1 foundation until the P1 boundaries below are accepted or explicitly deferred.** This is not a new game, renderer rewrite, change to the V1 game rules, or hardware signoff. Milo owns the existing physical Windows iGPU qualification. The owner's RTX laptop is reported playable; the reviewer did not execute that test.

## Baseline and evidence

- Repository `rua-den/void-rebirth`; reviewed branch `feature/atlas-runtime-rc` at `c5f296b31a80db9451f8eea6b98093339f96fe78`; audited runtime `1299fb06839ee5fb5b07dafd175c8822ce04c40c`; main `029915647a2eb513ce675f76816e5087f088eeca`.
- Read the current [architecture](../ARCHITECTURE.md), [first combat contracts](../contracts/F01-core-v0.md), [roadmap](../ROADMAP.md), [release handoff](../visual/SOL_V1_HANDOFF.md), core simulation and controllers, application composition, UI/arena, live rig dependencies, content, save codec/store, and release staging. Source locations below refer to the pinned tree. This is a targeted static review of the actual runtime paths, not an exhaustive semantic audit of every script. An attempted complete domain scan hit the connector request limit; no claim of full-domain scanning.
- Git tree: 196 GDScript files under game/ (20 application, 13 content, 3 controllers, 55 domain, 5 persistence, 100 presentation including labs). MvpGame 868 lines; MvpMain 754; SimulationHost 457; ArenaView 449. Size is evidence of concentrated responsibilities, not a reason by itself to split files.
- Historical exact RC reports 721 canonical + 2 F00 PASS. No new Godot/Windows execution, performance test, or architecture acceptance test in this review. See [atlas runtime review](../visual/reviews/atlas-runtime-rc/REVIEW.md). A new runtime SHA requires new regression and device qualification.

## Current architecture and actual coupling

```mermaid
flowchart TD
    UI["MvpMain: screens, lifecycle, input, telemetry, audio"] -->|"commands"| APP["MvpGame: facade, run/profile/rewards, read model"]
    APP --> SESSION["CombatSession + ConquestDirector"]
    SESSION --> HOST["SimulationHost: authoritative fixed steps"]
    HOST --> RULES["Domain movement / attack / HP / stats"]
    HOST -->|"produce(host, snapshot)"| CTRL["Idle Warrior / Mage / enemy sources"]
    CTRL -->|"target query + intents"| HOST
    APP --> SAVE["ProfileSaveStore / codec"]
    APP --> CONTENT["Catalogs and fixture tables"]
    HOST -->|"stepped"| SESSION
    SESSION -->|"ordered step results"| APP
    APP -->|"per-tick snapshot + event dictionaries"| UI
    UI --> ARENA["ArenaView: observer, contact queue, FX, audio"]
    ARENA --> LIVE["Live rig / vector / opt-in atlas"]
    LIVE --> LAB["Production lab scripts and motion JSON"]
```

Keep what works: one fixed-step authority; deterministic ordering and identity; typed move/attack intents; idle controllers without clocks; copied snapshots; explicit command validation, reward entitlements and atomic save recovery. Do not rewrite the domain or replace it with physics/animation callbacks. The code already separates application, domain, presentation and persistence substantially. The main risks are overly broad interfaces and composition coupling, not an absent architecture.

## Findings and priorities

| ID | Severity | Evidence and impact | Bounded V1 remedy |
|---|---|---|---|
| A01 | P1 | IntentSource.produce(host, snapshot) passes the full mutable SimulationHost. acquire_target intentionally stores target state; source comments claim read-only behavior. Host exposes actor_state/heal/register/submit/step. MvpGame._start_attempt hardcodes Warrior/Mage and adds source; host supports add_source but not scoped replacement. One pending intent per actor/kind and last sequence per actor mean multiple independent control producers can reject each other. | Narrow controller query capability; preserve the host-owned sticky target update exactly. Select one player source through an injected attempt-scoped factory; keep enemy sources separate. Establish authoritative intent sequencing and arbitration contract, not two producers racing. Default Idle only; demonstrate alternative test source without implementing real keyboard/mobile mode or mid-run mode switching. |
| A02 | P1 | MvpGame._on_stepped (468–570) computes visual anchors and emits snapshot + legacy hit + progress + resolved rows. MvpMain._on_simulation_advanced invokes ArenaView.render for every tick; render mirrors enemy/actor identities, gait, bindings before delivering hits; frame interpolation already exists. At 4x, observer work runs nominally 240/s, not 60. UI checks event scope again and directly finds PlayerStickmanRig for logging. | A single ordered presentation feed with explicit scope, tick, immutable/copy-safe event rows, positions before/after removal, lifecycle/terminal boundaries. Separate per-tick semantic observation from frame-time pose, draw and UI work. Extract visual projection and bridge first with unchanged behavior. Only coalesce expensive updates after parity tests preserve path length, reversal, spawn/death, event order, terminal hold and contact acknowledgement. No gameplay waits for visual contact. |
| A03 | P1 | LiveEquipmentRig extends production_lab/equipment_v08/equipment_rig.gd -> motion_v07/original_rig.gd -> motion_v05/stickman.gd. LiveMotionSampler loads locked_motion, motion_library and their JSON from production_lab. Release packager explicitly retains six scripts + two JSON and script UIDs from lab. ArenaView hardcodes LiveRig and casts to it for contact. | Promote the exact locked runtime dependencies to presentation/characters/runtime or equivalent stable paths, keep UIDs, bytes/keys and behavior, update refs, lab consumers, tests and packaging in one serialized change. Runtime must not import experimental lab. Establish a narrow actor-view/body renderer surface for pose, sockets, equipment, contact cues and bounds; one rig/pose solver, interchangeable art. Keep stock default and independent atlas flags. |
| A04 | P1 | MvpGame is 868 lines: profile selection, run, rewards/regen, command transactions, checkpoint, view projections. MvpMain 754 lines: wiring, screen composition, focus/quit, telemetry, input and view routing. Read model includes domain/arena objects and heterogeneous dictionaries; repeated scope logic and mutable public session/director/store/clock expose internals. | Retain one application facade and one thin Godot composition root; extract only proven seams (presentation projector/bridge; screen/navigation and lifecycle/perf adapter). Split profile/attempt logic where it is needed by A01/A05, keep reward/phase ordering. Use small typed contracts or validated/read-only rows for shared surfaces; avoid indiscriminate DTO rewrite. Views should use facade commands/read models, not host internals or scene node names. |
| A05 | P1 | CharacterIdentity contract explicitly says persistent character ID is not derived from class. MvpGame._character_id returns player_<class>; initialize selects mage only for player_mage; select_character accepts class ID. ProfileSaveCodec validates known classes/areas but not the fixed default ID/class pairing; stores exact fields, area_02/conquest coupling, duplicated level/EXP/wave/inventory limits. New IDs accepted by codec can be invisible to current selection path. | Centralize existing V1 roster/default ID mapping, use persistent character ID for record lookup and class for behavior. Preserve player_warrior/player_mage and item ownership IDs, save v1 keys/limits and recovery; define and test consistent supported-record validation. Do not silently discard accepted legacy records, invent class switching or introduce save migrations without approval. |
| A06 | P2 | SimulationClockAdapter extends Node and owns DisplayServer minimize/focus/quit; desktop Escape handling is in MvpMain; project logical viewport is 1920x1080. MoveIntent supports toward-point/target only; AttackIntent target-only, Cast reserved in header but not a separately implemented action. No input-neutral manual control or mobile lifecycle path is proven. | Isolate platform notifications and input mapping into adapter seams; preserve current desktop pause/checkpoint semantics and explicit step path. Define logical/world/screen transform ownership and lifecycle test inputs. Future direction/aim/skills must enter approved authoritative intents, not move CharacterBody2D or deal damage in UI. Do not implement touch, camera, active combat rules, new quality presets or background/offline progression now. |
| A07 | P2 | MvpGame initializes fixture catalogs and actor spawn uses FixtureCombatTables/FixtureStatTables; Inventory/Equipment/LootRoller depend on read-only content types. Class/area/wave/level/item-slot assumptions exist in content, facade and save validation. | Treat validated content as input, centralize current defaults gradually in one catalog/policy boundary; no rebalance. Keep combat formulas independent of specific renderer/class control mode. Defer new classes/areas/skill systems and schema growth to their own approved feature. |
| A08 | P2 | Optional atlas path is narrow but Warrior manifest parse is unchecked before indexing; audit_zip requires hashes of the two motion JSONs, not atlas manifest completeness. Grunt uses fallback on missing entry and dynamic hit flash. | Retain experimental status; validate manifests, fallback cleanly and explicitly test packaged opt-ins before calling them supported. Do not make atlas default or force skin work into V1. |
| A09 | P2 | Existing regression infrastructure is good, but the candidate retains hundreds of art/evidence files and mixed lab/runtime paths. The current CI wrapper uses a suite manifest; integration checks are not yet green on the final SHA. | Build a release allowlist from explicit runtime ownership. Preserve history on lab/QA branches; avoid mass moves/deletions, new test frameworks and unbounded reports. Add a small architecture check to the existing tooling, with a reviewed allowlist for pre-existing contract exceptions. |

P1 means proposed must-fix foundation seam, not an observed crashing game. A06/A07/A08/A09 may be deferred with explicit owner acceptance; do not inflate V1 into a platform or content release. Do not score architecture by line count or invent percentages of readiness.

## Proposed target layers (dependency direction)

```mermaid
flowchart TD
    K["Keyboard / gamepad (future)"] --> I["Input adapter"]
    T["Touch / mobile (future)"] --> I
    U["Menu / HUD commands"] --> F["Application facade"]
    I --> P["Player control policy: Idle / future manual"]
    AI["Enemy AI"] --> P2["Enemy intent source"]
    P --> C["Narrow command + query contract"]
    P2 --> C
    F --> S["Run/session orchestration"]
    C --> H["SimulationHost: single step authority"]
    S --> H
    H --> D["Domain rules: unchanged"]
    S --> R["Reward / profile / checkpoint use cases"]
    R --> D
    R --> SAVE["Versioned storage adapter"]
    CATALOG["Validated content catalog"] --> S
    CATALOG --> R
    H --> O["Ordered step results / copied snapshots"]
    S --> O
    O --> B["Presentation feed / projection"]
    B --> V["Frame presenter + view factory"]
    B --> HUD["HUD read model"]
    V --> ART["Locked pose + mounts; vector or atlas body"]
    V --> FX["Enemy views / FX / audio / camera"]
    PLATFORM["Platform lifecycle + clock adapter"] --> S
```

Arrows are calls/data flow, not a claim that host imports renderer. Dependency rule: domain and authoritative simulation never depend on presentation, platform input, asset textures or save-file APIs. Application composes use cases; adapters depend on narrow application contracts. Content definitions can be injected into rules as read-only data. View/animation state never writes authoritative state. No global event bus, ECS, service locator, general plugin framework, or speculative dual-mode combat engine.

### Stable contracts to freeze

1. ActorRef (generation + actor id), persistent character identity, attempt/event/tick scope and command result codes. One accepted move/attack per actor/kind/step under existing rules. New control source selected once per attempt; sequence ownership deterministic; no direct raw Input in domain.
2. Existing 60 Hz fixed step, 1x/2x/4x policy and phases: phase-0 transactions, cooldown/intents, movement, attack, death, phase-5 rewards/run/spawn. Keep ordering/seed/RNG and reward entitlement keys. Frame delta, FPS, view visibility and renderer choice cannot change a fixed-tick trace.
3. Presentation packet boundary: ordered event identities, immutable-by-contract copied values, before/after/death positions, class/equipment IDs, pause/speed and lifecycle. Retain intermediate tick semantic changes; expensive rendering can consume a bounded frame projection. Contact cue release affects visuals/audio only; drop/replace view never changes gameplay. Snapshot ownership and observer lifetimes explicit.
4. Rig contract: pose library/version, axes, named sockets, mirrored facing, animation cue/contact times and equipment bounds. Art providers use the same solved pose and never own hit detection or saved data. No duplicate animation clocks.
5. Save v1 schema, supported roster IDs, inventory ID prefix and committed checkpoint semantics remain compatible. Future manual or mobile mode must not create a separate inventory, combat, save format or progression store just because the view changes.

## Small work packages and sequence

Create a **separate hardening branch from the audited candidate only after owner approval**. Do not disturb Milo's existing package/iGPU test pin. Each package is reviewed independently before the next dependency is integrated. No blanket rename or deleting files to reduce size. Proposed paths are boundaries; reuse existing code and names where clearer.

| Package | Owner / primary paths | Dependencies | Acceptance |
|---|---|---|---|
| H00 Freeze and characterization | Orchestrator / tests + docs + tools/bootstrap | Exact RC | Record source/package/engine; existing canonical 721 + 2, runner controls, eight combat parity traces or equivalent regenerated from exact baseline, stock visual/contact, reward/save fixtures; preserve historical proof and identify exact expected tests. Add failing boundary checks as needed without weakening current tests. |
| H01 Control seam | Simulation/application/controller owner: intent_source, host, combat_session, mvp_game wiring, idle/enemy sources, F03/F05/F06 tests | H00 | Narrow query facade preserves sticky-target state; controller factory accepts test source, exactly one player producer; invalid/duplicate/stale intents rejected; same default idle trace and cooldown/damage/loot. Test synthetic move+attack input at fixed ticks without any scene, not a real manual feature. No new movement rules. |
| H02 Presentation seam | Application projection + presentation owner: mvp_game visual methods, mvp_main, arena_view/enemy_layer, V03/V04/V09 tests | H01; serialize facade edits | Extract projector/bridge, preserve event order, snapshots and contact. A fake presenter or no presenter produces same fixed-step combat/reward/save traces. Frame rendering receives latest state plus ordered events; preserve intermediate path/lifecycle information. Compare slow frames, simultaneous death, Retry and 1x/2x/4x, anchors, fallback counts and profiler results. Do not mandate coalescing if evidence shows it unsafe. |
| H03 Runtime rig promotion | Visual owner: live/rig/production_lab referenced scripts, data and UIDs, release allowlist, affected tests | H00; integrate after H02 if shared arena/rig paths | No live->production_lab dependency; labs consume runtime; exact motion JSON content, poses, joints, mounts, contact times and pixels on matched stock states; atlas flags independent; same preview and equip behavior; clean import and pack audit. |
| H04 Roster/lifecycle guard | Application/persistence owner: roster mapping, save codec/store, facade, platform clock/input adapters, F13/F15 tests | H01/H02; serialize facade and shared test files | Existing save v1 roundtrip, independent items, unsupported/malformed recovery, consistent default roster, no silent loss, checkpoint interruptions and desktop focus/minimize/quit unchanged. Platform event tests through explicit inputs; future input mapping is replaceable. No mobile export or new save schema. |
| H05 Foundation release | Orchestrator / CI and integration | H01–H04 or explicit owner deferral | Exact final SHA with dependency guard, canonical suite, replay parity, normal 30-wave/farm/save, asset/package audit, visual/contact regression and final Win64 qualification. Milo reruns affected hardware gate on final build. Owner reviews diff before merge/tag. |

Do not extract every MvpGame method into a service. Start with measurable responsibilities and tests. If a proposed change is larger/riskier than the verified seam, stop at the smallest safe boundary and record residual debt. H03 can be prepared independently on its own worktree; H01/H02/H04 share composition files and must not be parallel writers. Keep existing combat rule files unchanged unless a separately demonstrated defect and owner approval require it.

### CI guard and debt policy

- Check direct res:// dependencies and class references for forbidden direction; no runtime reference to production_lab after promotion. A lightweight test/linter using existing Python/GUT tooling is enough; explicitly document allowed read-only content dependencies and avoid false claims of proving all dynamic references.
- No production modules import tests, QA/artist tools or development scenes; export staging/audit must prove exclusion, not merely folder names.
- Freeze public command/event schemas, identity and dependency ownership in a small contract document; only update it alongside affected tests.
- Maintain bounded event/view queues, disposal on run transitions, no duplicate source registration, no unbounded diagnostic logs. Keep large reference images and QA captures outside the distributable; retain source evidence on branches.
- Review exact changed-path ownership and tests before adding each feature. Reject a new class, renderer or input adapter that needs to duplicate damage, loot, save or wave logic.

## Decision

Architecture review: **HOLD for the proposed foundation hardening, with good existing combat core to preserve.** This is a proposed gate and does not overrule the owner's release decision. Atlas art and new manual/mobile features are not V1 prerequisites. Milo's hardware qualification remains separate and no physical iGPU result was independently run here. No new runtime files were changed, no branch merged/tagged/deleted. Approve the bounded plan before implementation; if keeping the current release code unchanged, explicitly accept the listed architecture debt and perform the original hardware/integration gate.
