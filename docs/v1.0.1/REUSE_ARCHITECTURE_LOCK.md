# V1.0.1 — Reuse and technical-debt containment lock

Status: W0 architecture constraint, requested by owner before W1 (2026-12-15). Applies to C03/C05–C09/C12/C14–C16, not a new gameplay decision or permission to implement future effects. D01–D39 remain unchanged. Baseline `f0c5652e2786ae69fd56525cec5cd131f877e740`. This is a target structure and acceptance gate, not implemented source. Keep the existing Godot 4 foundation, fixed-step host, actor identity, single stat/HP/reward authorities, transactions and presentation bridge.

## 1. Lessons from ASH REQUIEM (source-grounded)

Reviewed ASH main `0d4c5324e1ba89006f27c6f72d849f98c34f9c49`:
- [Containment plan](https://github.com/rua-den/ash-requiem/blob/0d4c5324e1ba89006f27c6f72d849f98c34f9c49/docs/ARCHITECTURE_CONTAINMENT_PLAN.md) records growth pressure, context and ownership overlap, shared-state reach-through, CI/test taxonomy and large procedural/UI hotspots. It explicitly protects proven combat rather than prescribing a rewrite.
- [SkillEffect](https://github.com/rua-den/ash-requiem/blob/0d4c5324e1ba89006f27c6f72d849f98c34f9c49/game/progression/skill_tree/skill_effect.gd) and [SkillApplier](https://github.com/rua-den/ash-requiem/blob/0d4c5324e1ba89006f27c6f72d849f98c34f9c49/game/progression/skill_tree/skill_applier.gd) already separate data and shared application, deterministic ordering and cloned authored resources. Reuse those principles, not their game-specific SOUL/STYLE/etc. targets or dynamic Resource.get/set(field) coupling. [SkillRuntime](https://github.com/rua-den/ash-requiem/blob/0d4c5324e1ba89006f27c6f72d849f98c34f9c49/game/progression/skill_tree/skill_runtime.gd) has a static profile and resource-specific accessors; for Void use explicit per-character/session state, not mutable static skill state. These are risk observations, not claims that ASH's current implementation is broken.
- Void [AttackPhase](../../game/domain/combat/actions/attack_phase.gd) validates shared range/cooldown/liveness, freezes simultaneous attack inputs and resolves through ActorCombatState; [IntentBatch](../../game/application/simulation/intent_batch.gd) currently only moves/attacks. [IdlePlayerSourceFactory](../../game/controllers/idle/idle_player_source_factory.gd) currently matches warrior/mage. Extend these existing seams instead of adding independent class combat loops. Preserve simultaneous valid impacts/mutual kills in the defined impact batch, unless an approved mechanic explicitly changes its oracle.

## 2. The central rule: author content; implement mechanics once

A class, weapon family, active skill, mastery variant, item affix, passive, enemy ability or future PvP skill is NOT its own combat engine. Each content definition references existing typed action, target, delivery, effect and condition primitives. Code is extended only when a genuinely new reusable mechanic is required. A new sword with different damage, range, cooldown and VFX should require data and art only. A new mechanic such as periodic damage may introduce one shared primitive and tests, never a copy in every skill.

```mermaid
flowchart TD
  CLASS["Class / weapon / enemy definitions"] --> SKILL["SkillDef + mastery/evolution data"]
  ITEMS["Items + affixes + learned passives"] --> STATS["Shared StatCalculator"]
  SKILL --> ACTION["Shared action scheduler"]
  INTENT["AI / future manual or network intent"] --> ACTION
  RULES["Mode balance data"] --> ACTION
  STATS --> ACTION
  ACTION --> TARGET["Shared target selection / delivery"]
  TARGET --> EFFECT["Typed effect resolver"]
  EFFECT --> HP["HP / damage / heal authority"]
  EFFECT --> STATUS["Status lifecycle / modifier contributions"]
  STATUS --> STATS
  HP --> EVENTS["Ordered committed events"]
  STATUS --> EVENTS
  EVENTS --> PROJ["Existing detached presentation projection"]
  EVENTS --> REWARD["Existing reward entitlement"]
  PROJ --> ART["Animation / VFX / HUD"]
```

The diagram shows data flow, not new Godot nodes or a reason for cyclic imports. Domain is engine-light and never imports application/controller/presentation/asset/save code. Application composes session-local objects, coordinates commands, tick order, rewards, checkpoint and projection. Content definitions are validated immutable data read through the agreed contract, not callbacks reaching into a live actor. Presentation receives committed event/snapshot values only.

## 3. Proposed module boundaries, adapted to existing paths

Do not move existing working files merely to match this map. Add directories/modules only when a W1/W2/W3 consumer exists. Exact filenames and ownership are frozen at dispatch. Keep a single orchestrator-owned integration point for host, actor state, shared DTOs, facade and tests.

| Boundary | Existing / planned home | Sole responsibility |
|---|---|---|
| Content | game/content/classes/, items/; add weapons/, skills/, effects/ only as consumed | immutable definitions/catalog, validated references, profiles and versioned balancing |
| Stat authority | game/domain/stats/ | calculation, typed modifier contributions, numeric bounds; no second calculator |
| Action | game/domain/combat/actions/ | action instance, timing, cooldown/cost checks, queue, cancel, hit identity |
| Target/delivery | existing game/domain/combat/targeting/ and movement/; projectile delivery under combat/ when needed | query eligible actor refs, shapes, ranges, deterministic order, travel |
| Effects | proposed game/domain/combat/effects/ | typed effect requests and small per-mechanic resolver handlers; dispatch once by effect kind |
| Status | proposed game/domain/combat/status/ when required | duration/period/stack/source ownership and trigger entitlements; submit shared stat/effect requests |
| HP | game/domain/combat/health/ | authoritative HP, damage result, healing and death; all effects delegate here |
| Character progression and inventory | game/domain/progression/, game/domain/inventory/ | unlocks, points/mastery/gear ownership; no damage logic |
| AI | game/controllers/idle/ | reuse targeting/tactical policy composition; emit intents only. Keep existing controllers until pilot parity; no five independent schedulers |
| Application | existing game/application/simulation/, composition/, projection/ | one simulation host, one event/projection pipeline, attempt-scoped wiring; no skill-specific switches |
| Persistence/presentation | existing game/persistence/, game/presentation/ | save durable values; render visual manifest, cue and motion keys. No effect resolution or authored Resource mutation |

Do not create a general-purpose plugin framework, event bus autoload, node per passive, scriptable graph language, ECS migration, universal base-class hierarchy or speculative multiplayer subsystem. Use typed GDScript value objects / validated Resources and explicit dependencies. A small centralized match/registry keyed by mechanic is fine; a switch keyed by skill/class/weapon ID in combat is not. Avoid reflection (arbitrary get/set(field)), string-script expressions, untyped owner back-references, deep inheritance and mutable shared definitions. No gameplay changes hidden inside a cosmetic or refactor commit.

## 4. Skill and effect contracts

[Skill handoff](SKILL_HANDOFF.md) owns the authoring input. Extend the existing C05/C07 action/effect contract with the following semantic separation:
- SkillDef: identity, owner/eligibility, unlock, level/mastery variant, ActionDef reference, passive contributions or allowed triggers, icon/motion/cue keys. No arbitrary script callback. ClassDef selects allowed families/skills, growth/resource and tactic profiles.
- ActionDef: delivery, target policy/shape, ordered effect applications at explicit impact offsets, timing, speed channel, cost, cooldown group, cancel policy. Ordinary attack and active skill use the same pipeline. Delivery (contact/projectile/instant) is distinct from the damage channel (physical/magic) and effect kind.
- EffectDef: stable effect_id, validated kind-specific payload (not free-form field path), target selector reference, phase or trigger reference, optional status reference. Each primitive handler validates typed inputs and produces authoritative requests/results through its designated domain owner. Ordered effect list references may be reused across skills. No duplicate health mutation in action, skill or VFX.
- EffectContext: attempt/actor/action/impact identity, source and eligible targets, tick, resolved ruleset/stat snapshot, origin family for mastery, deterministic RNG access where approved. Never a Node or arbitrary mutable owner. EffectResult: accepted/rejection, committed changes (applied damage/heal, effect instance/expiry, stat invalidation etc.), ordered event records. Host commits deterministic batches; death/reward remain existing authority.
- A status definition (only once a skill requires it): status_id, source/target scope, duration_ticks, period_ticks, stack key/policy (explicit refresh/replace/stack/ignore), cap, contribution or tick effect, expiry/cleanup rules. Runtime status instance belongs to target actor/attempt and carries source entitlement, applied/expiry/next-tick and stacks. Temporary buffs, debuffs and DoT share this lifecycle, not a Timer per skill. Permanent equipment/learned passive contributions are not fake infinite-duration statuses.
- Event triggers such as on_hit, on_kill or on_cast are explicit allowlisted conditions on committed events. Queue resulting effects in a deterministic bounded phase, with parent event/trigger identity, deduplication and a per-tick chain budget defined before enabling proc mechanics. No recursive direct damage from signal listeners, no feedback cycles (including self-triggered proc unless explicitly designed/tested). Resolve source/target death, expiry, cancel and attempt cleanup centrally. Separate gameplay RNG from cosmetic/loot RNG.

### Minimal effect vocabulary by stage (not approved skill content)
| Mechanic | W1 | Later, only when actual skill design needs it |
|---|---|---|
| damage | physical/magic, shared HP resolver | multi-hit, AoE and proc composition using same handler |
| stat_modifier | item and weapon/class passive through same contribution contract | timed stat status using same calculator |
| heal | retain existing HP authority; no new skill needed for pilot | active heal effect uses existing authority |
| apply_status, remove_status | design seam only; no speculative status runtime | one shared duration/stack/period lifecycle for buffs, debuffs, DoT/HoT |
| resource_change | existing planned action costs/regen; no arbitrary skill effects needed | shared resource authority for gain/drain effects |
| displacement, control, shields | not W1 | add typed primitives and tests when approved; no ad hoc class implementation |

Examples of composition, not final skill roster: a sword sweep = cone target query + melee delivery + damage; a wand bolt = target query + projectile delivery + same damage handler (magic channel); a future poisoned arrow = projectile + damage + apply_status with periodic shared damage; an armor buff = apply_status containing stat_modifier; a passive item and a learned passive with the same +HP both produce the same typed stat contribution. A skill can use multiple effects. Mastery evolution changes the resolved definition/parameters and visual variant, not a new skill execution engine. A new source (item, boss, weapon, class, PvP) with identical mechanic must reuse the primitive.

## 5. Deterministic execution and failure rules
Reuse C06/C07, including 60Hz and action IDs. Boundary commands and committed stat changes -> cooldown/resource & intents -> action/movement -> releases/eligible impact batch -> ordered effect results -> deaths -> application rewards/reconciliation -> detached projection. Freeze liveness/eligible targets at the existing impact batch boundary for simultaneous hits; apply channel-specific stat snapshots as specified in C06. Same-tick effect ordering must be explicit in content oracle, stable by action/impact/effect/target identity; do not let Dictionary iteration or scene order decide. No implicit mid-batch stat recalc that changes already frozen impact inputs. Define status periodic/expiry phase and simultaneous proc rules before first status skill; not implemented for W1. On invalid start, no resource/CD mutation; on invalid/canceled impact after valid start, use declared cost/cooldown policy, no duplicate hit/reward. On retry/death/stop scope cleanup, no old effect modifies a new actor. Buff/skill/gear stat changes go through one reconciliation boundary; preserve missing-HP and no-revival rules. 
Optimize only with evidence: cache validated immutable definitions, invalidate stats when relevant inputs change, bounded queues/active statuses/target sets/projectiles, no per-frame scanning all skills or cloning all resources on hit. Presentation pools independently. Test 1x/2x/4x and same tick traces across frame rates. No FPS claim without native test.

## 6. Non-negotiable integration/PR gates (R01–R08)
| Gate | Evidence required |
|---|---|
| R01 Single authority | One stat calculator, one damage/HP path, one action scheduler, one effect dispatch by mechanic. No class-specific copies or UI damage. |
| R02 Data-only extension proof | Add a third synthetic skill or variant using existing two pilot mechanics; change only definitions/fixtures and optionally art mapping, no host/calculator/handler/controller branches. Actual run must demonstrate result. |
| R03 Shared behavior | Sword physical and Wand magic both resolve through same damage primitive, distinct delivery/channel; same stat modifier from item/passive through shared calculator. Removing/replacing a passive removes exactly its contribution. |
| R04 Lifetime and rejection | Invalid definition fails validation; no dangling effect/asset key; invalid intent unchanged; scoped impacts exactly once, cancellation and mutual death test. When status enters scope: stacking/reapply/expiry, cleanse, periodic ticks, trigger dedup/budget, source/target death and retry tests. |
| R05 Dependency and context | No domain -> scene/controller/persistence/visual dependency, no mutable static profile/skill singleton, no reflection or arbitrary skill/class ID behavior switch. Report changed modules/owned paths and new imports. |
| R06 Growth review | Before/after production file counts, hotspots, largest changed files and cross-module dependencies, plus duplicated mechanic scan. New or growing mixed-responsibility files over ~300 nonblank LOC trigger review, not a hard cap or arbitrary split. Record reason for justified exceptions and owner; do not inflate file count for vanity. |
| R07 Test feedback | Focused deterministic unit tests per mechanic, integration tests for composition, exact seeded traces, normal-launch and native acceptance separately. Extend existing bootstrap/static checks with narrowly scoped dependency/content guards in W1; no new tool framework, no weakened tests. |
| R08 Delivery discipline | Each feature has a bounded scope, one writer for shared files, approved contract IDs, exact SHA, commands/exits, independent evidence and explicit NOT RUN. Refactor separately from new behavior when feasible; no unauthorized merge, no broad cleanup. |

The thresholds and guard tooling are proposed engineering checks selected for W1; no automated guard or runtime test has been added by this document. Avoid speculative abstractions: reuse two concrete consumers before generalizing beyond known contracts. If mechanic cannot be represented, stop that skill, propose a narrow primitive/contract update and its test oracle, review before coding. Do not smuggle a new primitive through per-skill custom GDScript.

## 7. W1 minimum changes / later gates
W1: extend existing typed stat/HP and action interfaces; implement only shared damage and passive modifier route, same scheduler for Sword/Wand, minimal class-active fixture. Prove R01–R05 with data-only third skill and rollback tests, validate content refs; maintain existing simultaneous-hit semantics. Orchestrator owns shared changes, no new full class or status tree. W2: use same definitions for remaining Base families and mastery. W3: author Rank I skill trees; add shared status/trigger primitives only for actual approved mechanic, with lifecycle fixtures before content scale. W4: presentation binds cue keys without new game-specific authority. Future Action/PvP uses same domain and mode ruleset with different input/authority, no promise of network implementation now.

Read [W1 packet](W1_PACKET.md), [data contract](DATA_CONTRACT_LOCK.md), [skill handoff](SKILL_HANDOFF.md), [asset lock](ASSET_ANIMATION_LOCK.md) and [review workflow](../REVIEW_HANDOFF.md). This lock is a documentation architecture decision, not a runtime certification.
