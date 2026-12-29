# V1.0.1 — Dependency-first implementation plan

**Current playtest follow-up** · [W21 Windows feedback and resume checklist](W21_WINDOWS_FEEDBACK.md)

**Earlier deliveries** · [W12–W18 plan and main audit](W12_W18_PLAN.md). The earlier milestones below retain their original scope and dates.

Status: proposed sequencing, docs only. Owner approved D01–D39, not a blank check to start code or produce final art. Recommendation: define item and stat contracts first, build Equipment with Battle Core in a small vertical slice, scale classes/content after integration, then promote assets. No waterfall "finish all combat, then discover gear changes stats"; no large parallel refactor.

| Wave / gate | Work and dependencies | Ownership / integration gate |
|---|---|---|
| W0 Contracts | [W0 technical lock](DATA_CONTRACT_LOCK.md), [asset/animation lock](ASSET_ANIMATION_LOCK.md), [vocabulary fixture](contracts/LOCK_V1.json) recorded. Complete representative DTO/registry/action/fit fixtures and exact file ownership per [W0 review](W0_REVIEW.md). | One architecture/contract writer. Approve W0 decisions and exact path ownership before coding. |
| W1 Core skeleton + equipment vertical slice | A: evolve StatBlock/StatCalculator, attributes/growth and damage channels. B: extend equipment/inventory/rolled instances and eligibility against agreed stat contract. C: action scheduler/typed impact/cancel and ruleset seam against agreed stat and action contracts. D: new profile storage, ownership and save fixtures against frozen item/character DTOs. Use physical sword + magic wand pilot, all 8 slots, representative active/passive, real stat reconciliation. | Parallel after contracts; serialize edits to SimulationHost, ActorCombatState, MvpGame, save codec and shared DTOs. Integrator wires one end-to-end slice, not four independent systems. |
| W2 Base loop | Complete 5 trial weapon profiles, mastery XP/evolution, attribute points, loot generation, Level 30 + Foundation Boss, advancement/refund/reserve, initial stash. Test all Base families and both channels, normal-launch progression + save. | W1 integrated gate before extending catalog. Domain feature owners in disjoint paths; integration owner controls composition. |
| W3 Rank I | Five class profiles, ten additional families, two class-active slots, skill tree/books/points/passives, resources and Smart AI/custom tactics, sequential areas, smart/target loot through level 80 and farm. Tune EXP and balance in simulation fixtures. | Parallel content authors only once stable contracts and pilot. Integrate per profession/area vertical slice, not one giant merge. |
| W4 Presentation promotion and functional UX | Icon/atlas/weapon/equipment fit, actual motion and skill cues; eight-slot equip/stash, attributes, skill setup, area and character creation screens wired to real commands. Art pilot may run during W1/W2 after mount/visual-key contract. Batch production only after W2/W3 action and visual fit checks; no menu redesign. | Presentation owners cannot edit core rules to match art; runtime captures, render parity and performance gates. |
| W5 Qualification | Regression, deterministic traces, normal launch/relaunch, all five professions/15 families, area/boss/80 cap, actual asset fit, exact Win64 exports and native performance QA. | Independent reviewer; exact base/head/commands/exits/artifacts/NOT RUN. Public release remains distinct and HOLD until approved. |

[Reuse architecture lock](REUSE_ARCHITECTURE_LOCK.md) R01–R08 gates each wave. W1 proves shared damage/modify and a data-only variant; W3 adds status/effect primitives only when approved skill content requires them. No extra framework.

## Proposed feature owners (not assignments to spawned agents)
| Feature | Primary paths / seam | Dependency / test oracle |
|---|---|---|
| F01 Character + F02 Attributes | game/domain/progression/, game/domain/stats/, game/content/classes/ | Character/class IDs, rank/point conservation, single stat authority |
| F03 Equipment + F12 Inventory | game/domain/inventory/, game/content/items/ | Stat contract; rolled items, 8 slots, unique ownership, rollback |
| F04 Weapons + F08 Battle Core + F14 Ruleset | game/domain/combat/, game/application/simulation/ | Stat/action contracts; timed impacts, queue/cancel, damage channel, deterministic fixed step |
| F05 Mastery | game/domain/progression/, dedicated feature content | Original EXP entitlement/family attribution, cap, evolve once |
| F06 Skills + F07 Resources | dedicated domain/content modules (paths to freeze W0) | Action/stat/rank contract; costs, cooldown, learn/loadout validation |
| F09 AI | game/controllers/idle/, existing IntentSource contract | Query-only tactics, valid intents, custom rule order/fallback |
| F10 World + F11 Loot | existing application/world/reward and content seams | Area/rank gates, deterministic reward entitlement, smart/target tables |
| F13 Persistence | game/persistence/ | Stable profile/instance schema, atomic save/recovery, no legacy import |
| Integrator | game/application/composition/, simulation host, shared read models | Serialized shared files; normal launch real commands, no second authority |
| Presentation | game/presentation/, manifest/asset paths to freeze | Read-only events, visual key/mount fit; no domain dependency on art |

Exact per-file ownership and worktree branching must be recorded for each slice before starting parallel agents; overlaps in table are dependency boundaries, not permission for concurrent writers. Use current main, not stale feature branches. No broad engine rewrite, no new mode-specific combat engines. Tests belong alongside existing GUT organization; preserve compatible foundation tests and replace only intentionally superseded oracles with explicit V101-D references.

## First coding packet after approval
See [W1 starter packet](W1_PACKET.md) and [synthetic fixture](contracts/W1_FIXTURE.json) for the selected pilot engineering defaults. [Skill handoff](SKILL_HANDOFF.md) specifies mandatory design inputs, runtime outputs and asset outputs; no new agent role framework.
Freeze W0 schema and acceptance fixtures; W1 must prove an actual eight-slot loadout changes authoritative physical and magic stats, triggers timed attack/action and cancel correctly, persists stable rolled item and transfers through stash across two Base characters. Reuse existing stock art/placeholder icons and approved body lock. No production art needed to start W1. End with reproducible commands, exact SHA and independent review before expanding.

## Quantitative and visual verification
- Fixed-step deterministic traces across render rates and repeat seeds; impact tick vs event/animation, no early death from future hit, stale scope rejection, bounded queue/projectile lifetime. Separate RNG streams.
- Verify item roll and all ownership locations, atomic stat recalculation, invalid commands no mutation, no double rewards/point grants; fresh namespace and relaunch. Check all ranks and boundary tests.
- Validate every authored definition/visual key, legal actions, targeting, passive stacking, cooldown/resources, custom rules and fallback. Normal-launch smoke tests beyond fixtures; compare two types of representative build.
- Balance simulation across weapons/roles and realistic normal farming; target Lv30 2–3h and Lv80 20–30h cumulative. No claim of achieved pacing until measured. Test acceleration isolated from actual profile/reward paths.
- Preserve foundation low-end target (Compatibility renderer; 1080p/60 FPS target, not guaranteed), stock default, independent atlas opt-ins, native Windows iGPU and RTX A1000 4GB qualification. Use comparable load and exact build; no CI-only performance claim. See [acceptance ledger](../MVP_ACCEPTANCE.md).

## Continuous loop extension (2026-12-19)
The [continuous loop plan](CONTINUOUS_LOOP_PLAN.md) ([visual version](continuous-loop-plan.html)) inserts a P1 "Base loop continuity" phase (W2.5) between W2 and W3 and records delegated defaults EXT-01–18 for areas, pacing, professions, tactics, economy and endgame. It is planning only and grants no implementation, merge or release authority.
