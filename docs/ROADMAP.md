# VOID REBIRTH — development roadmap after V1 Foundation

**Next deliveries** · [W12–W18 plan and main audit](v1.0.1/W12_W18_PLAN.md). The earlier milestones below retain their original scope and dates.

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
