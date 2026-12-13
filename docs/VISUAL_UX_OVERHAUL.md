# Visual & UX overhaul — DRAFT for independent review
Base: codex/mvp-integration. Do not merge main or implement until owner approves review.
## Diagnosis
F14 explicitly excludes final art and advanced menus. mvp_main.gd builds the shell, menu, HUD and inventory programmatically; arena_view.gd uses idle-only enemy SVGs and placeholder floor; stickman_rig.gd has articulated poses but primitive drawn gear. Preserve MvpGame facade, deterministic simulation, save semantics and existing tests. MVP_ACCEPTANCE.md records unresolved Warrior wave 30 and Mage wave 18 progression blockers; visual work must not conceal them.
## Reference lock
Owner supplied three images: 1000002882.png (Ashen Forest gameplay concept), 1000002878.jpg (Brawler evolution), 1000002877.jpg (Marksman evolution). Binary attachment pending; reviewer must obtain originals from owner before approving art. Do not substitute internet images. First reference governs landscape framing, central combat, dark stone arena, purple crystals, warm lanterns, red foliage, gold UI accents, upper-left portrait/HP, upper-center wave progress, left navigation and bottom skill strip. Other two govern black stick limbs, readable modular armor, oversized weapons and progressive silhouettes, not literal copying of third-party assets. Concept numbers, currency, joystick, skills and evolution names are illustrative, not approved mechanics. Do not bake HUD or actors into background. Reference screenshots are review-only, not shipping assets.
## Feature ownership and acceptance
| ID | Scope / owned paths | Dependencies | Evidence |
|---|---|---|---|
| V00 | Art bible, palette, typography, scale, theme tokens; docs/visual/, assets/ui/theme/ | none | owner-approved style board and screen wireframes |
| V01 | Modular player rig; game/presentation/characters/rig/ | V00 | stable anchors, facing, live pose preview |
| V02 | Gear layers; assets/characters/, game/presentation/characters/gear/ | V01 | equip changes visible weapon/armor without changing hitboxes |
| V03 | Player animation; game/presentation/characters/animation/ | V01 | idle/run/attack/cast/hit/death in live game; dash preview only unless approved |
| V04 | Enemy visuals; game/presentation/enemies/, assets/enemies/ | V00 | walk/attack/hit/death, distinct grunt/swarmer/brute/boss |
| V05 | Arena; game/presentation/environment/, assets/tiles/ | V00 | layered floor, props, lighting, readable paths and actor depth |
| V06 | Main menu; game/presentation/screens/menu/ | V00 | functional navigation and focus |
| V07 | Class selection; game/presentation/screens/classes/ | V00,V01 | live Warrior/Mage previews, valid selection |
| V08 | Combat HUD; game/presentation/hud/ | V00 | live HP/EXP/wave/farm, pause/speed/stop/retry; no fake values |
| V09 | Combat feedback; game/presentation/fx/, assets/fx/ | V00,V03 | resolved hit/cast effects, damage text, no fabricated hits |
| V10 | Inventory/equipment; game/presentation/screens/inventory/ | V00,V02 | real equip/unequip/discard, stats and rejection feedback |
| V11 | World map; game/presentation/screens/world/ | V00 | area selection, locked/coming-soon states |
| V12 | Smith UI design; docs/visual/smith/ | V00 | mockup only until upgrade mechanics approved |
| V13 | Evolution preview design; docs/visual/evolution/ | V00,V02 | original silhouettes; no unapproved progression |
| V14 | Audio/game feel; game/presentation/audio/ | V00,V09 | licensed assets, volume controls, no simulation timing changes |
| V15 | Integration; existing mvp/ and arena/ composition | V01–V11,V14 | normal launch, rendered captures and independent regression |
## Architecture
Use reusable Godot Control scenes and Theme resources, CanvasLayer HUD, Node2D actor scenes and modular textured or vector parts. Keep simulation coordinates authoritative; interpolate visuals only. Existing snapshots and resolved events drive presentation; distinguish attack request from confirmed hit. Stable actor identity/generation prevents stale effects. No domain mutation by UI. Reuse existing rig contracts where feasible; reviewer must decide migration vs replacement. No hardcoded mock stats or decorative clickable controls without behavior. Do not change balance, save schema, or engine version under visual scope.
## Parallel execution
After V00 approval and frozen UI/actor/event interfaces, parallelize UI (V06/V08/V11), character (V01 then V02/V03), enemy/environment (V04/V05), VFX (V09 after event contract). Separate worktrees and disjoint owned paths. Orchestrator alone edits shared composition, project config and shared contracts; integrate in dependency order. Developer and independent tester use existing agent workflows. Reviewer must expand each V feature into tasks, identify collisions with existing F14 ownership, and document base/head SHAs and test commands. Do not start V12/V13 mechanics.
## Acceptance gates
Capture real Godot normal launch at 1920x1080 and proposed 1280x720; mobile landscape safe-area/input support is a review decision, not a claim. Provide screenshots of menu, class selection, both combat classes, inventory, world selection, boss and death/retry; record continuous gameplay showing locomotion, attack/cast, enemy movement and equipment changes. Compare side-by-side with owner references and explain deviations. No static concept masquerading as runtime. Test mouse/keyboard, focus, clipping, live data, rejected actions and save reload; rerun existing headless tests, deterministic combat regression and target Windows rendered performance. Report frame timings and workload, not invented PASS. Owner signs off visual direction separately from automated tests. Existing balance blockers remain separate acceptance gates.
## Independent review handoff
Read GAME_DESIGN, ARCHITECTURE, F14, MVP_ACCEPTANCE, delegated decisions, presentation sources and agent instructions. Verify branch ancestry and exact baseline. Produce docs/visual/REVIEW_REPORT.md, feature specs under docs/visual/features/, dependency DAG, proposed execution waves and owner decision list. Review asset provenance and attach exact owner references before approval. Keep status DRAFT; no implementation, no merge, no force push.
