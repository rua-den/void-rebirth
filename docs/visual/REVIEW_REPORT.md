# Independent visual & UX overhaul review

**Status: DRAFT / REVISE BEFORE IMPLEMENTATION. Visual approval: WITHHELD. Runtime verification: NOT_RUN.** This is an independent source/design review and executable work breakdown, not a playtest or approval to code. English documentation per AGENTS.md. Owner explicitly requested documentation-only push to this branch; no merge, implementation, or gameplay tuning.

## 1. Reproducible review baseline

- Repository: rua-den/void-rebirth, branch `feature/visual-ux-overhaul`.
- Reviewed immutable HEAD: [a4de372f257a4d0a5f0f29756074bacb64e8ca4f](https://github.com/rua-den/void-rebirth/commit/a4de372f257a4d0a5f0f29756074bacb64e8ca4f); tree `0dbc649c0dcae03c93c2ac56709c640836a0cdb2`.
- Parent and current `codex/mvp-integration`: [1092e22a3ef3e01631d48c54e6c0d7fa1aa982e0](https://github.com/rua-den/void-rebirth/commit/1092e22a3ef3e01631d48c54e6c0d7fa1aa982e0). Compare confirms one commit ahead, zero behind, only docs/VISUAL_UX_OVERHAUL.md changed. Main at `ca21da1957c78d3ff1438e7d718d09557a0d7272`, branch 107 ahead/0 behind at inspection; not a main merge candidate.
- Inventory: recursive Git tree returned non-truncated. Inspected [visual draft](../VISUAL_UX_OVERHAUL.md), [design](../GAME_DESIGN.md), [architecture](../ARCHITECTURE.md), [decisions](../DECISIONS.md), [delegated slices](../decisions/DELEGATED-2026-12-13.md), [MVP acceptance](../MVP_ACCEPTANCE.md), [F00–F16 index](../features/INDEX.md) and relevant feature contract/acceptance sections, roadmap, phase handoff, historical reviews and F01 contract register, README, project.godot, AGENTS/CLAUDE, role instructions and orchestration/style guide. Source focus: MvpMain, ArenaView, StickmanRig, MvpGame read model/commands/event flow, SimEvent, StepResult, SimulationSnapshot, CombatantSnapshot, AttackHit, ItemCatalog. This is a targeted presentation review, not a line-by-line audit of all domain code or all test bodies.
- Viewed four actual older rendered debug images at [e272450](../wiki/development-log.md#2026-12-13--stickerman-arena-readability): Warrior, Mage, mixed enemies, Warden. Wiki explicitly says these precede current articulated rig. No normal-launch capture at reviewed SHA or continuous live recording available. Git clone failed due environment DNS; Godot not installed here. No runtime/performance/test claims.

## 2. Owner references and visual gap

All three owner-uploaded images were visually inspected from the file library (not web lookups). [Reference manifest](references/README.md) records exact retrieved WebP filenames, SHA-256, dimensions and provenance. These are stored derivatives of the named PNG/JPG originals, not proven original bytes. No reference binaries are in this branch tree. Exact original files or owner-confirmed canonical WebP copies must be attached before final visual approval. R1 is concept direction, not runtime footage; R2/R3 are third-party ads, reference only.

| Surface | Observed evidence at baseline / older capture | Target / proposed corrective work |
|---|---|---|
| Camera & environment | Earlier debug captures show small actors in empty patterned rectangle, gold border, no depth. Current ArenaView tiles floor and draws a border, normal shell centers at 0.72 scale; no layered scene. | R1 slightly angled landscape, open combat center framed by stone ruins, crimson foliage, purple crystals and warm lanterns. V05 separates layers and keeps real spawn edges visible; V00 locks safe viewport. |
| Character silhouette | Older white stick sprites with small weapon; current shared transform hierarchy and larger primitive black links, gold/blue glyphs. Current rendered size not measured. | R1 stronger head/armor/weapon read; R2/R3 black articulated limbs and increasing modular gear. V01 migrate existing rig; V02 actual equipment layers; V03 meaningful poses. Preserve 90–105 px neutral target unless explicitly revised. |
| Enemies | Older geometric red heads/purple boss. Current ArenaView uses idle_00 SVGs and tint for Warden. | Shape-distinct animated enemies, actual enrage, readable depth and HP, no new AI/attacks. V04. |
| HUD & menus | MvpMain constructs Control shell, menu, class portrait, inventory, HUD in one script; text/panels and repeated signature rebuild. Earlier debug captures display plain text, not current menu. | R1 upper-left portrait/HP, upper-center wave, gold accents, perimeter actions, uncluttered center. V06–V08/V10/V11 functional scenes with actual data; do not copy joystick, currencies, skill icons, quests or class/evolution labels as features. |
| Impact and feedback | Current actor-only action cue after resolved hit; no reliable target/damage/death presentation feed at facade boundary. | V09 actual hit/cast/death/loot cues; V14 bounded audio. R1 bright orange arc/damage indicates feel, not radius, multi-hit, crit or damage target. |
| Progression visibility | Class glyphs fixed; gear UI lists template IDs; no connection from current gear to rig. | V02/V10 visibly reflect committed item changes; V12/V13 remain design-only. No Smith, Evolution, Rebirth or additional classes/maps implemented. |

## 3. Review findings (must-fix before corresponding implementation gate)

- **R01 / BLOCKER — art reference portability:** missing original binary references in repository. Owner confirms canonical images, attach review-only with provenance, keep out of Godot import and shipping assets. V00 cannot be approved by a textual description alone.
- **R02 / must-fix — baseline evidence gap:** old wiki screenshots show debug sprite build; current normal rig/HUD not rendered in this review. Capture exact baseline before V changes, with both classes and HUD/inventory/menus at 1080p/720p; label direct-wave fixtures. Do not infer current pixels or animation quality from old frames.
- **R03 / must-fix — actual event seam:** [MvpGame](../../game/application/composition/mvp_game.gd) _on_stepped validates session/attempt/character, may stop session, publishes state, emits post-step snapshot, then attacker-only combat_action_requested on ATTACK_HIT. [SimEvent](../../game/application/simulation/sim_event.gd) has actor/other_actor/tick/attempt/event/character/amount; amount is formula damage, not guaranteed applied HP. [AttackHit](../../game/domain/combat/actions/attack_hit.gd) distinguishes damage/applied. A fatal target may have been removed before the snapshot. Never infer a hit from HP delta or attack intent; freeze a narrow read-only resolved-event/last-position bridge G1 before V03/V04/V09/V14. Terminal cleanup must not swallow death or leak stale effects. No timing change.
- **R04 / must-fix — ownership collision:** F04/F14/F15 already own arena, HUD/world/class/inventory and composition. The draft names new subtrees but lacks a migration writer. V15/Orchestrator owns old mvp/arena paths; feature agents own only new slices in specs, G1 adapter serialized. No parallel edits to shared scripts or project config.
- **R05 / must-fix — gear/progression truth:** rig WeaponGlyph/GearGlyph are class-fixed; facade equipment model returns template IDs, independent character profiles. Map real IDs to original visuals including Mage-compatible shared weapon IDs, pending/rejected action handling, fallback; no stats/hitbox/reach change. Do not calculate stat deltas in UI or claim unsupported stats.
- **R06 / must-fix — UI lifecycle:** current MvpMain retains pending action IDs, confirms discard, rebuilds layout on signature changes, restores focus/scroll, protects failed startup and checkpoint quit. Extraction must preserve these invariants, not replace with decorative buttons or optimistic success. F14-AC01–05 remain applicable; D16 delegated pause rules supersede older pending labels.
- **R07 / must-fix — misleading design extrapolation:** Ashen Forest label in R1 is not canonical area (The Hollow Reach); R2/R3 are third-party Brawler/Marksman examples. No currency/shop/quest mechanics, manual joystick, skill strip attacks, potion, evolution, smith or rebirth runtime. D15-a instant single-target hit and no collision/physical obstacles remain. No manual Dash except preview.
- **R08 / must-fix — regression and approval:** F15 normal seed 1 historically failed: Warrior wave 30, Mage wave 18, five failures each at 6dda40b; not rerun at current HEAD. Full D08 matrix, crash matrix and target Windows rendered performance pending. Separate baseline failure from visual regression; cannot mark MVP PASS or tune combat in visual branch. Require exact-SHA deterministic equivalence and independent rendered evidence.
- **R09 / must-fix — platform/art cost:** Compatibility renderer on RTX A1000 Mobile 4GB/32GB; VFX and environment must be bounded, 4x event burst and boss adds included. Frame time, simulation ticks and memory/queue data required; agree budgets before verdict.
- **R10 / nit — docs status drift:** F08/F09/F13 standalone docs still say DRAFT despite candidate implementation and index REVIEW; historical wiki boss-clear phrasing differs from D01 (boss death + player alive, remaining adds removed without reward). Use index, delegated records and current implementation as baseline; report inconsistencies rather than edit unrelated features here.

## 4. Architecture verdict and scope

Reuse/migrate the existing shared rig, facade and normal scene; not a replacement game. Presentation observes value snapshots and resolved notifications; application alone validates commands; domain and save authority unchanged. Cosmetic projection, interpolation, audio and animation never feed simulation, RNG, rewards, collision, attack timing, HP or save. No generalized event bus/ECS. See [execution plan](EXECUTION_PLAN.md) for interface register, DAG, disjoint ownership and proof protocol.

## 5. Feature specifications

- [V00 — Art direction, UI design system and reference lock](features/V00-art-direction.md) — W0
- [V01 — Modular shared player rig](features/V01-player-rig.md) — W1
- [V02 — Modular gear and visible equipment](features/V02-gear-layers.md) — W2
- [V03 — Player locomotion and action animation](features/V03-player-animation.md) — W2
- [V04 — Enemy silhouettes, motion and boss readability](features/V04-enemy-visuals.md) — W1
- [V05 — Layered arena and environment](features/V05-arena-environment.md) — W1
- [V06 — Functional main menu and screen shell](features/V06-main-menu.md) — W1
- [V07 — Class selection with live previews](features/V07-class-selection.md) — W2
- [V08 — Live combat HUD and run controls](features/V08-combat-hud.md) — W1
- [V09 — Resolved combat feedback and effects](features/V09-combat-feedback.md) — W3
- [V10 — Inventory, equipment and stats screen](features/V10-inventory-equipment.md) — W3
- [V11 — World and area selection](features/V11-world-map.md) — W1
- [V12 — Smith design only](features/V12-smith-design.md) — W1-D (optional)
- [V13 — Evolution silhouette design only](features/V13-evolution-design.md) — W2-D (optional)
- [V14 — Audio and accessibility/game feel](features/V14-audio-game-feel.md) — W4
- [V15 — Normal-launch integration and independent verification](features/V15-integration.md) — W5

V12/V13 are optional design-only work, not runtime prerequisites. All feature statuses DRAFT; no agent may begin implementation from these documents alone.

## 6. Owner decisions (before implementation)

1. Confirm/attach exact reference originals or approve hashed WebP copies as canonical; confirm R1 aesthetic and original R2/R3-derived modular design, not literal art reproduction.
2. Approve V00 board and tokens, 90–105px neutral body, area name The Hollow Reach, 1080p primary/720p secondary, layout and platform inputs (desktop mouse/keyboard now; mobile landscape/touch/safe area deferred unless approved).
3. Approve G1 narrow read-only event interface and damage-number semantics (recommend actual applied only if existing resolved result exposes it; otherwise formula-labelled or omit); approved class gear mapping, fallback and asset provenance.
4. Approve navigation exclusions, pause/visual feedback policy, audio settings scope (session only proposed), reduced flash/shake and accessibility limits; no new mechanics.
5. Approve rendered workload and budget targets; confirm independent Tester/Reviewer and baseline capture availability. Decide whether to authorize separate F15/F16 balance/crash work; not part of V feature implementation.
6. Explicitly approve implementation scope/waves after V00/reference gate; independent test and owner art approval again at integrated candidate.

**Final review verdict:** actionable proposal, not an art direction approval or runtime PASS. Documentation only; no merge into main; stop after documentation push until owner responds.
