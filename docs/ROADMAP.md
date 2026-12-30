# VOID REBIRTH — development roadmap after V1 Foundation

## Current checkpoint — Idle M1, 30 December 2026

Idle M0 and M1 reached `main` through [PR #55](https://github.com/rua-den/void-rebirth/pull/55) at [`46c16f707efaee9426837aa589d02f95c82e8b78`](https://github.com/rua-den/void-rebirth/commit/46c16f707efaee9426837aa589d02f95c82e8b78). The reviewed tree is `ff87a3c74d0637fc0fa1fe59cc7627a1e8a4ab46`. The [candidate bootstrap](https://github.com/rua-den/void-rebirth/actions/runs/52777992851) passed 2,962 cases and 205,910 assertions. The [post-merge bootstrap](https://github.com/rua-den/void-rebirth/actions/runs/52779846632) passed all four shards. The [dashboard evidence](https://github.com/rua-den/void-rebirth/actions/runs/52777992849) captured 44 Godot frames across EN and VI at 720p and 1080p and completed the software-renderer benchmark.

| Lane | State and next gate |
|---|---|
| Idle M1 | Integrated. The dashboard defers Stag restoration until current hazards fit the reduced-effects capacity. Death fallback collects eligible existing floor loot before departure. The optional full-Pack hold requires a durable wave save before Resume. |
| M1 Windows owner playtest | NOT_RUN on this revision. Run the [M1 owner test](superpowers/plans/2026-12-30-idle-production-plan.md#m13--death-triggered-travel-and-full-pack-safety) at the pinned merge above. Record rendered bootstrap and actual F5 separately. |
| Colossus Goal art | Visual HOLD. The concept drifted from the source silhouette and scaffold. See the [review receipt](https://github.com/rua-den/void-rebirth/blob/40b2ea994fb95c6b88abe055f29ff271570a6db4/docs/superpowers/plans/2026-12-30-void-hybrid-a03-goal-board-retry-receipt.md). |
| Idle M2–M4 | Separate implementation approval required. M2.1 covers the five-slot roster and selected character isolation. M2.2 covers explicit Gold and Cogs stash transactions and save compatibility. See the [owner plan](superpowers/plans/2026-12-30-idle-production-plan.md). |

For the Windows owner playtest, use the pinned Godot 4.8 Standard engine and an isolated QA save. In a separate checkout, set a unique `config/custom_user_dir_name` under `[application]` in a local `override.cfg` before launching `project.godot` with F5. Confirm the save location before copying QA data. In a cleared Area, check Dashboard and Normal at a non-default speed, death fallback, full-Pack hold and Resume, then cold reopen after saving. Record the commit, renderer and driver, screenshots or log, and outcome per route. Physical Windows, iGPU, controller and mobile checks and the literal four-hour soak remain NOT_RUN.

## Historical planning checkpoint — 30 December 2026, after W21.5

**Documentation review approved; implementation and release not approved.** W21.5 reached [main `d1efb11b`](https://github.com/rua-den/void-rebirth/commit/d1efb11b7027ab0c2419923d62dd0195958ae069) through [PR #52](https://github.com/rua-den/void-rebirth/pull/52); all nine PR jobs and [four post-merge bootstrap shards](https://github.com/rua-den/void-rebirth/actions/runs/52720977549) passed. Preserve the compact Pack, Skill Loadout, weapon fixes and the 33 high-detail enemy profiles with persistent opt-outs.

The authoritative **Idle V1.0.1 design and proposed execution plan** are:

- [Owner's locked decisions (11 groups / 15 numbered locks)](superpowers/specs/2026-12-30-idle-design-reconciliation.md)
- [Idle production plan (M0–M4)](superpowers/plans/2026-12-30-idle-production-plan.md)
- [Original documentation-only review receipt](superpowers/plans/2026-12-30-idle-production-plan-review.md)

These three files are imported unchanged from the owner's reviewed planning head [`dd04dd8358d6b162f955290ca6127dcf89a64468`](https://github.com/rua-den/void-rebirth/commit/dd04dd8358d6b162f955290ca6127dcf89a64468), originally forked from `e09f61e`. The subsequent W21.5 runtime commit is preserved, not replaced. Statements in those files that a merge had not occurred describe their original review checkpoint. Approval to merge these documents does **not** authorize their executable checklists, new saves, assets, team or release.

### Priority: art first, then Idle gameplay

The owner chose at 16:42 ICT to **deepen the art direction first, then tackle gameplay**. This is an ordering decision for planning, not permission to generate, promote or replace assets or to start M0. It does not alter the earlier locked 11.1 order for *gameplay* and the first owner Windows playtest.

1. **Art direction / design deep dive (next).** First inventory the actual player and gear silhouettes, existing enemy profiles, artwork/atlas provenance, backgrounds, gameplay-scale telegraph readability, motion, skill/VFX/HUD clarity and cost. Identify why any current art feels weak at real scale. Propose 2–3 directions and a consistent style reference, evaluate them against an actual before-state and lightweight renderer/performance constraints, then let the owner choose one direction. Build a subsequent narrow pilot spec with exact asset IDs, source rights, reference/manifest/pivot/animation contract, fallback and acceptance rubric. No whole-roster redraw, art generation, game code, or runtime promotion is authorized here. This is **separate** from the Idle plan's non-goal of unsolicited art. `void-production-art` v3.4 and the [enemy status](maintenance/ENEMY_OVERHAUL_STATUS.md) remain relevant foundations: 33/33 high-detail profiles do not imply 33 textured Part Atlases. Preserve normal stock player path and existing opt-in flags; keep enemy clarity and motion settings distinct.
2. **Once the owner approves the art spec**, agree on its bounded execution branch, design/visual/test roles/model availability and measurable gates (actual native frames, both facing/pose checks, readability, deterministic combat parity, asset provenance, performance evidence). Only then do the approved art work; no incidental Idle lifecycle/reward changes in the art lane. Before broadening a pilot, obtain owner visual approval and exact-SHA QA/review. Art-first priority is not a waiver of the original engine/device/release gates.
3. **Idle gameplay after the art milestone**, separately authorized: re-pin then-current main; M0 authoritative save/reward baseline, M1 Simulation/Farm (four-hour offline cap, selected speed, death/full-Pack handling; first gameplay Windows playtest), M2 five-slot roster and explicit Gold/Cogs stash transfer, M3 Battle Summary and measured Farm recommendations, M4 integrated qualification. Preserve existing manuals, five professions/fifteen families, Rank I Lv80, eight areas, Rift payout restrictions, and all fifteen owner locks. No gameplay or save implementation now. The lean Sol-based team in the production plan remains a proposal; the earlier W21.5 six-lane assignment is completed, not blanket authorization for another team.

The previous [W22–W25 planning-only brainstorm](https://github.com/rua-den/void-rebirth/blob/9a0281191a7fe6e63b92f066b2ec1684c3713deb/docs/v1.0.1/roadmap/W22_W25_PROPOSAL.md) stays archived on its separate branch, **superseded as an implementation schedule** by the owner-locked Idle plan plus the art-first priority above. Its suggestions on story/encounter authoring, art and endgame are ideas only; none override the locked game decisions, authorize new content or define additional milestone work.

**Gate at that checkpoint:** owner review of the art direction and pilot design. See the current checkpoint above for subsequent M1 integration and remaining gates.

---

**Historical delivery reference** · [W12–W18 plan and main audit](v1.0.1/W12_W18_PLAN.md). The earlier milestones below retain their original scope and dates.

Status (2026-12-15): **V1 Foundation merged; architecture GO; development GO; public V1.0 release HOLD.** The owner approved [PR #1](https://github.com/rua-den/void-rebirth/pull/1) at `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`; [post-merge CI](https://github.com/rua-den/void-rebirth/actions/runs/49465088821) passed. The [acceptance ledger](MVP_ACCEPTANCE.md) owns evidence and blockers. The [feature index](features/INDEX.md) records implementation, not universal acceptance. The [original phase plan](https://github.com/rua-den/void-rebirth/blob/3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158/docs/ROADMAP.md) is historical.

For historical W2 development, integration and owner playtest, start from `develop/v1.0.1` and record its exact SHA. See [current status](maintenance/FINAL_STATUS.md) and [agent instructions](../AGENTS.md). Branch and authorization statements below describe the foundation checkpoint.

## Foundation gates on 15 December

| Gate | State |
|---|---|
| V1 Foundation | COMPLETE for development. Preserve the merged architecture and implemented MVP. No new broad refactor. |
| Public V1.0 | HOLD. Exact Win64 build/audit, cross-revision parity, physical Windows iGPU and RTX qualification, save/relaunch/audio, remaining F15/F16 acceptance. |
| V1.0.1 | DESIGN LOCKED (39 decisions); implementation plan proposed, no code authorization yet. Worktree from current main; integrate reviewed slices. |
| Foundation tag | Requested but not created at synchronization. Intended v1.0-foundation at exact foundation merge SHA, not public v1.0.0. |

Release qualification can stay pinned to the foundation revision while approved feature development advances on main. Milo owns physical Windows iGPU QA. Stock is default and Warrior/Grunt atlas flags independent opt-ins. Do not claim native 60 FPS from CI.

## Integrated phases
F00–F15 provide tooling, validated content, combat/idle sources, waves/boss/farm, loot/equipment/EXP, independent saves, normal UI and live presentation. F16 validation and approved tuning remain open. Historical phases 00–04 are not tasks to redo.

## Next milestone — V1.0.1 (design locked, implementation planning)

Owner-approved scope: [Character Progression & Battle Core Expansion](v1.0.1/MASTER_SPEC.md), [V101-D01–D39](v1.0.1/DECISIONS.md). Base to permanent profession at Lv.30, five professions / fifteen weapon families, eight-slot rolled equipment, class skills/resources/mastery, tactical Idle AI, sequential areas to Lv.80, shared stash and Closed Beta reset. Shared Battle Core; Idle ruleset only. Rank II/III, Action/PvP, menu redesign and broad visual overhaul deferred.

[Source review](v1.0.1/REVIEW.md) identifies contract changes and reuse seams. Proposed [execution plan](v1.0.1/IMPLEMENTATION_PLAN.md): freeze stats/item/action/save contracts, integrate battle and [eight-slot equipment](v1.0.1/EQUIPMENT_PLAN.md) pilot, complete Base, expand Rank I, promote [skill/item/weapon assets](v1.0.1/VISUAL_PIPELINE.md) after real fit tests, qualify. [W0 technical lock](v1.0.1/DATA_CONTRACT_LOCK.md) and [asset/animation lock](v1.0.1/ASSET_ANIMATION_LOCK.md) recorded; [W0 review](v1.0.1/W0_REVIEW.md) lists W1 packet gates. Authorize individual implementation waves separately. Historical earlier equipment/UI-first candidates are superseded; see pinned [prior roadmap](https://github.com/rua-den/void-rebirth/blob/d4f3710eec68325db0142a9e957aef50f25fd09b/docs/ROADMAP.md).

## Execution
Read [architecture](ARCHITECTURE.md), [decision register](DECISIONS.md), [visual implementation status](VISUAL_UX_OVERHAUL.md) and [canonical workflow](REVIEW_HANDOFF.md). One narrow writer per shared path; independent test/review at candidate SHA; actual normal-launch Godot evidence. No combat rule, save schema, locked body/motion or default renderer changes for presentation-only tasks. An approved gameplay change requires a new decision, acceptance oracle and targeted regression. Preserve historical evidence at exact SHA.
