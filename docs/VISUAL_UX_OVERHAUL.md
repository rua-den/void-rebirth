# Visual and UX implementation status — V1 Foundation

Updated 2026-12-15 on merged main `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`. [Original proposal](https://github.com/rua-den/void-rebirth/blob/3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158/docs/VISUAL_UX_OVERHAUL.md) is historical. Integrated presentation is not final art approval or native performance certification. [Roadmap](ROADMAP.md) · [acceptance ledger](MVP_ACCEPTANCE.md) · [bridge](visual/PRESENTATION_BRIDGE.md).

| ID / original spec | Integrated source / scope | Current state / gap |
|---|---|---|
| V00 [Art direction](visual/features/V00-art-direction.md) | Theme/tokens and art bible | Style infrastructure; exact owner reference lock separate |
| V01 [Rig](visual/features/V01-player-rig.md) | characters/live, runtime/rig | Live locked rig; 25 CI tests |
| V02 [Gear](visual/features/V02-gear-layers.md) | gear/gear_display.gd, live/live_equipment_rig.gd | Existing mapping; 16 tests; richer art candidate |
| V03 [Animation](visual/features/V03-player-animation.md) | Live rig, runtime motion/data | Actual pose/cue path; 43 tests |
| V04 [Enemies](visual/features/V04-enemy-visuals.md) | enemies/ | Four live enemy rigs; 50 tests; Grunt atlas opt-in |
| V05 [Arena](visual/features/V05-arena-environment.md) | environment/arena_floor_art.gd | Cached floor; 28 tests; redesign deferred |
| V06 [Menu](visual/features/V06-main-menu.md) | screens/menu/ | Functional; 21 tests; polish candidate |
| V07 [Classes](visual/features/V07-class-selection.md) | screens/classes/, screens/preview/ | Two live previews; 10 tests |
| V08 [HUD](visual/features/V08-combat-hud.md) | hud/ | Live model; 18 tests; device layout separate |
| V09 [Feedback](visual/features/V09-combat-feedback.md) | projection, bridge, arena/FX | Ordered cues; 34 tests |
| V10 [Inventory](visual/features/V10-inventory-equipment.md) | screens/inventory/, ui/inventory/ | Committed gear/actions; 10 tests |
| V11 [World](visual/features/V11-world-map.md) | screens/world/ | One playable area, placeholder; 9 tests |
| V12 [Smith](visual/features/V12-smith-design.md) | docs/visual/smith/ | DESIGN ONLY, no approved economy |
| V13 [Evolution](visual/features/V13-evolution-design.md) | docs/visual/evolution/ | DESIGN ONLY, no approved unlock/stat/save rules |
| V14 [Audio](visual/features/V14-audio-game-feel.md) | presentation/audio/ | Actual audio path; 24 tests; native audio pending |
| V15 [Integration](visual/features/V15-integration.md) | mvp/, arena/, facade | Integrated; normal headless launch passes, native acceptance open |

Counts from [post-merge CI artifact](https://github.com/rua-den/void-rebirth/actions/runs/49465088821/artifacts/16844412011). Original specs keep their criteria; this table supersedes old blanket DRAFT implementation status. Do not rebuild implemented features from the original wave plan.

Use [reference provenance](visual/references/README.md), [art bible](visual/art-bible/ART_BIBLE.md) and [body lock](visual/CHARACTER_BASE_LOCK.md). Exact owner reference lock remains distinct from live implementation. Preserve graphite body, named mounts, motion and committed gear IDs; stock remains default. Do not substitute generated or internet art for canonical references. New artwork must render in actual Godot gameplay, with matched combat traces and load; static mockups are not runtime proof. Native 1080p reference, separate 720p readability. [Execution plan](visual/EXECUTION_PLAN.md) preserves historical interfaces and evidence rules. New work requires explicit approval against current main.

HUD and menu feedback follows the reduced-effects setting, which the live game keeps on for Full HD responsiveness: button tints and panels change at once, and milestone flashes are a short static edge. Tweened feedback appears only with reduced effects off.
