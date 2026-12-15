# VOID REBIRTH V1.0.1 — Character Progression & Battle Core Expansion

Status: owner-approved design direction, documentation and planning only. No runtime implementation or release authorization. [Decision lock](DECISIONS.md) V101-D01–D39 supersedes earlier next-scope proposals, not historical V1 acceptance evidence. Review baseline main `d4f3710eec68325db0142a9e957aef50f25fd09b` (foundation runtime merge `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`). Closed Beta reset; public V1.0 release remains HOLD.

## W0 technical lock
Read [data contract C01–C16](DATA_CONTRACT_LOCK.md), [asset/animation A01–A08](ASSET_ANIMATION_LOCK.md), [vocabulary fixture](contracts/LOCK_V1.json) and [W0 review](W0_REVIEW.md). These are the W1 technical integration baseline, not runtime implementation or final tuning. Conflicting illustrative draft fields in older plans defer to these contracts.

Mandatory [reuse architecture lock](REUSE_ARCHITECTURE_LOCK.md): data-driven skills and weapons, shared typed effect primitives, single authority and dependency/growth gates. No separate battle implementation per class or game mode.

## Player loop
Create unique character -> Base level 1 -> try five weapon families -> equip eight slots / allocate STR AGI VIT INT / grow mastery -> level 30 + Foundation Boss -> permanent profession Rank I -> learn and slot class skills / develop all three family options -> sequential areas / target farm -> level 80 + Infinite Farming / bounded EXP Reserve. Five professions, fifteen families, eight equipment slots, two current qualities. Rank II threshold 80 and Rank III threshold 150 are designed extension points, not playable here.

## Architecture target
```mermaid
flowchart TD
  IDLE["Idle controller + configurable tactics"] --> INTENT["Existing IntentSource / intent validation"]
  FUT["Future keyboard / touch / remote authority"] -.-> INTENT
  INTENT --> HOST["Existing fixed-step SimulationHost"]
  RULES["Mode balance ruleset (Idle now)"] --> HOST
  CHAR["Character / class / attributes / skill loadout"] --> STAT["Single StatCalculator"]
  EQUIP["Equipment: committed instances"] --> STAT
  STAT --> HOST
  HOST --> ACTION["Action state / queue / timing / projectile / resource"]
  ACTION --> RESOLVE["Authoritative damage / death / ordered events"]
  RESOLVE --> APP["Application: EXP entitlement / mastery / loot / world"]
  APP --> CHAR
  APP --> EQUIP
  APP --> SAVE["Versioned profile / personal inventory / shared stash"]
  RESOLVE --> PROJ["Detached snapshot / scoped presentation events"]
  APP --> PROJ
  PROJ --> VIEW["Animation / sprite / VFX / audio / functional UI"]
```
The diagram is proposed target data flow, not an implemented import graph. Keep domain independent of scenes, input devices, file I/O, render frame rate and mode-specific controllers. Existing simulation phases, actor scope, transaction/reward invariants and presentation bridge are the starting point. Only approved gameplay changes override V1 rules; keep unrelated regressions passing. No second combat engine for Action/PvP; do not build multiplayer now. Network authority and anti-cheat are future, not guaranteed by local determinism.

## Minimum module contracts (proposal)
- CharacterId independent from ClassId; class/rank gates and stable content keys; one profile containing characters, item ownership, stash, settings and version.
- Stats inputs: class growth + allocated primary attributes + family scaling + committed equipment contributions + eligible passives / temporary effects, interpreted by one ruleset. Typed final stat snapshot with physical/magic and independent speed dimensions; one calculator/reconciliation path for player and enemy. Freeze deterministic rounding, clamp and stacking order before content tuning.
- WeaponFamilyDef and SkillDef authored data: normal attack/active/passive IDs, action type, range/targeting, phase durations, impact shape, legal cancellation transitions, damage channel, scaling and costs. Mastery keyed by character/family; no dependency on skin. Actions capture stable action/actor/target identity and explicitly chosen stat/timing snapshot policy. 
- Controller proposes intents; simulation validates ownership, state, range, cooldown/resource and queue/cancel legality. Authoritative impacts, ordered events, explicit target-invalid/death behavior; stale attempt events cannot affect successor. Presentation never deals damage. Projectile flight belongs to simulation; pooled render effect mirrors it.
- Rewards are idempotent per entitlement. Derive mastery once from original EXP grant and the approved family attribution; separate RNG streams for battle and loot; reserve release must not generate loot, mastery or duplicated level rewards.
- Equipment and stash are transactions; one item instance exists in exactly one location. Recalculate stats once at a defined simulation boundary and publish committed read models; no hidden stat calculation in UI.
- Data-driven sequential Area gates and bounded farming. Define exact content and tuned numbers in versioned content tables, not class-specific hardcoded UI/host branches.
- Production presentation consumes semantic visual keys, mount/pose contracts and cues. Keep approved body/motion lock, stock default and independent atlas opt-ins; new assets may be promoted only after actual Godot fit/readability/performance proof.

## Acceptance posture
No implementation slice counts as complete on static art, placeholder UI with no commands, or a single class showcase. Need normal-launch playable Base to Rank I, all fifteen distinct functional weapon families, valid skill/resource/AI paths, eight-slot equip/stat tests, cross-character stash/save/relaunch, sequential area boss/farm and cap/reserve tests; deterministic regression traces and actual Windows performance/capture evidence. Explicitly report NOT RUN. Developer-only accelerated test fixtures are recommended, isolated from normal progression and not a reward path. Exact tuning tables, authoring and QA tasks are follow-up work, not completed by these docs.

Read [decision lock](DECISIONS.md), [source review](REVIEW.md), [implementation sequence](IMPLEMENTATION_PLAN.md), [equipment](EQUIPMENT_PLAN.md), [visual pipeline](VISUAL_PIPELINE.md). Keep [V1 foundation architecture](../ARCHITECTURE.md), [acceptance ledger](../MVP_ACCEPTANCE.md) and [review workflow](../REVIEW_HANDOFF.md) as existing runtime/evidence references.
