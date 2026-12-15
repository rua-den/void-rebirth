# VOID REBIRTH — development roadmap after V1 Foundation

Status (2026-12-15): **V1 Foundation merged; architecture GO; development GO; public V1.0 release HOLD.** The owner approved [PR #1](https://github.com/rua-den/void-rebirth/pull/1) at `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`; [post-merge CI](https://github.com/rua-den/void-rebirth/actions/runs/49465088821) passed. The [acceptance ledger](MVP_ACCEPTANCE.md) owns evidence and blockers. The [feature index](features/INDEX.md) records implementation, not universal acceptance. The [original phase plan](https://github.com/rua-den/void-rebirth/blob/3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158/docs/ROADMAP.md) is historical.

## Current gates

| Gate | State |
|---|---|
| V1 Foundation | COMPLETE for development. Preserve the merged architecture and implemented MVP. No new broad refactor. |
| Public V1.0 | HOLD. Exact Win64 build/audit, cross-revision parity, physical Windows iGPU and RTX qualification, save/relaunch/audio, remaining F15/F16 acceptance. |
| Next features | PROPOSED; separate owner approval. Worktree from current main; integrate reviewed slices rather than old V0.9 branches. |
| Foundation tag | Requested but not created at synchronization. Intended v1.0-foundation at exact foundation merge SHA, not public v1.0.0. |

Release qualification can stay pinned to the foundation revision while approved feature development advances on main. Milo owns physical Windows iGPU QA. Stock is default and Warrior/Grunt atlas flags independent opt-ins. Do not claim native 60 FPS from CI.

## Integrated phases
F00–F15 provide tooling, validated content, combat/idle sources, waves/boss/farm, loot/equipment/EXP, independent saves, normal UI and live presentation. F16 validation and approved tuning remain open. Historical phases 00–04 are not tasks to redo.

## Next work candidates — not authorization
The following is a proposal; version labels, scope and order beyond Foundation are not locked.

| Candidate slice | Existing base to reuse | Minimum useful deliverable |
|---|---|---|
| Equipment and asset pipeline (V02) | Nine item templates, three tiers, GearDisplay, LiveEquipmentRig, sockets, atlas cell lock | One approved Warrior/Mage set in real gameplay with committed equip/reload mapping and parity; then expand existing tiers. |
| UI/UX polish (V06–V11) | Existing menu, class preview, HUD, inventory, world picker, read model and callbacks | Functional menu/HUD/pack polish, real item values, 1080p and 720p readability, unchanged quit/save feedback. Can author in parallel with gear after freezing icon mapping. |
| Evolution (V13) | Locked body, mounts and motion library | Design alternatives first; approve form count, unlock, stats, save and preview before code. |
| Enemy/boss and area presentation (V04/V05/V09/V14) | Four live enemy rigs, cached floor, cues/audio | Visual/readability polish with matched load and native performance; no invented attacks or map mechanics. Environment redesign deferred to next presentation milestone per owner direction. |
| Smith and expanded content (V12/future IDs) | Item identity, catalog, progression and persistence | Decide economy, enhancement and migration before implementation. New maps/classes, rebirth and manual control require separate approvals. |

A later V2 first-area presentation milestone may combine approved slices. No new scope, date, budget, market or retention claim.

## Execution
Read [architecture](ARCHITECTURE.md), [decision register](DECISIONS.md), [visual implementation status](VISUAL_UX_OVERHAUL.md) and [canonical workflow](REVIEW_HANDOFF.md). One narrow writer per shared path; independent test/review at candidate SHA; actual normal-launch Godot evidence. No combat rule, save schema, locked body/motion or default renderer changes for presentation-only tasks. An approved gameplay change requires a new decision, acceptance oracle and targeted regression. Preserve historical evidence at exact SHA.
