# Presentation isolation refactor — owner-authorized narrow foundation

**Historical plan:** Presentation isolation and V1 hardening integrated at `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`. Architecture/development GO; public release HOLD. Do not dispatch the original refactor tasks again. See [current architecture](../ARCHITECTURE.md) and [acceptance ledger](../MVP_ACCEPTANCE.md). Original REVIEW/BLOCKED statements refer only to the historical candidate.

Status: REVIEW — implementation candidate written; static self-review complete, runtime verification BLOCKED. See [self-review](REFACTOR_SELF_REVIEW.md). owner requested plan, solo implementation and self-review. This authorizes architecture extraction, not V00–V15 art implementation, balance changes or main merge. Base `cab7b30edd284cd2cef53f7f1f555c502d4173ea`, target feature/visual-ux-overhaul. Preserve existing visuals and gameplay behavior. See [visual execution contract](EXECUTION_PLAN.md) and [canonical handoff](../REVIEW_HANDOFF.md).

## Work packages (serial, one developer)
- R00: baseline inventory, existing F14 private test seams, normal launch, facade signal order. Keep project settings, assets, domain, controller, simulation host, persistence and balance unchanged. Runtime verification required before declaring VERIFIED.
- R01: extract UI widget factory and screen builders (menu/class/world, combat HUD, inventory) from mvp_main.gd. Builders receive read model, flags and explicit named Callable command ports, never MvpGame or domain mutation. Composition root retains scene lifecycle, pending action feedback, save/quit, focus/scroll, and existing public/private test entry points. Preserve names, control ordering, layout, labels and behavior; no UI redesign.
- R02: isolate arena floor/enemy rendering and stickman glyph art from actor snapshot/rig pose logic. Retain ArenaView and StickmanRig class/path compatibility and debug/preview consumers, existing projection, anchor/pose math, draw order, scale. Do not introduce physics or change actor positions.
- R03: additive post-resolution observer envelope from MvpGame, with only primitive copied event data, scope (session generation, persisted attempt, character, event ID, tick) and actor/target identities, formula damage explicitly labelled. Preserve existing signals/order and all mutation code. No exact impact position or applied damage invented; these remain G1 follow-up gates. No new FX consumer or new gameplay rule.
- R04: add focused GUT contract checks and static diff audit. Test existing F14 smoke/action feedback/launch unchanged, baseline/candidate matched seed state and all affected suites using pinned engine. Self-review is not independent review. If runtime unavailable, mark NOT_RUN/BLOCKED and do not declare VERIFIED.

## Path ownership
R01: game/presentation/mvp/mvp_main.gd, game/presentation/ui/shared/, game/presentation/screens/{menu,classes,world,inventory}/, game/presentation/hud/. R02: game/presentation/arena/{arena_view,stickman_rig}.gd, game/presentation/{environment,enemies,characters/gear}/. R03: game/application/composition/mvp_game.gd additive observer only; no domain, simulation or save writes. R04: tests/unit/F14/test_presentation_boundaries.gd; this plan and self-review. Do not edit test runner/CI unless explicitly assigned; execute new file directly with GUT.

## Acceptance
1. Normal scene remains same path; existing UI control names, action semantics and focus/scroll preservation unchanged. Screen modules accept data and callbacks; no import of domain or facade. No UI fake stats/actions.
2. Renderers consume snapshot inputs and draw only. Same texture paths, drawing equations, joint transforms and pose behavior. No gameplay writes.
3. Existing facade signals retain order and payload; new observer data uses primitive copies, ordered accepted resolved events, no fake applied damage, no new simulation calls. Scope rejected if stale; terminal event available even after actor removed. Positions not provided by this slice.
4. Diff restricted to allowlist, no changes to core domain/controllers/simulation/persistence/content/project/assets. F14 existing/new tests, full bootstrap and exact-seed parity required; Windows normal gameplay screenshots required for visual equality. No PASS for unexecuted tests.

## Integration policy
Commit plan, then refactor and tests, then self-review. Push only to feature/visual-ux-overhaul, never main. Keep V features DRAFT, original reference and owner art approval gates remain. F15 seed 1 balance failures are not in scope. Do not launch parallel implementation until runtime gates and shared interface freeze verified.
