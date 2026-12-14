# VOID REBIRTH art bible (V00)

Status: **DRAFT for owner review.** Implements V00-T02/T03 from [V00](../features/V00-art-direction.md). Tokens live in `assets/ui/theme/void_tokens.gd` and the Theme in `assets/ui/theme/void_theme.tres`. Nothing here changes combat, balance or persistence.

**Reference lock (V00-AC01): BLOCKED.** R1/R2/R3 are recorded in [references](../references/README.md) but the exact owner binaries are not in the repository. This bible is derived from the written observations only. The owner has to confirm the board and any deviation; no image is shipped or traced.

## Direction in one paragraph

Dark-fantasy stickman action. The world is cool dark stone lit by a few warm lanterns and violet crystals. Actors are the brightest, highest-contrast things on screen. The player is a black-limbed articulated stickman with modular angular gear, a white-haired helmet silhouette and a crimson cape. Enemies are violet-threat silhouettes with a glowing eye. HUD is quiet dark panels with gold accents and never competes with the arena.

## Lighting priorities (what the eye must find first)

1. Player rig and weapon (rim light, brightest values).
2. Enemy eyes and hit flashes (violet / white / gold).
3. Health bars and floating numbers.
4. Floor motif, lanterns and crystals (low contrast, never brighter than actors).
5. Foliage and edge dressing (darkest, outside the combat-safe rectangle).

## Palette and tokens

Authoritative values are the constants in `VoidTokens`. Semantic rules:

| Meaning | Token | Rule |
|---|---|---|
| Surfaces | `STONE_*`, `PANEL*` | Cool, desaturated. No pure black or white areas. |
| Primary accent, Warrior | `GOLD` | Primary action, selected state, Warrior parts. |
| Mage | `MAGE_ACCENT`, `MAGE_GLOW` | Mage parts and cast effects only. |
| Health | `HP_GOOD` -> `HP_LOW` -> `HP_CRITICAL` | Colour never carries meaning alone: every bar has a numeric label. |
| Experience | `EXP_BLUE` | EXP bars only. |
| Threat | `ENEMY_*`, `CRYSTAL_VIOLET` | Enemies and hazards. Never gold or blue. |
| Warm light | `LANTERN_*` | Props and the arena glow only. |

Contrast: normal UI text >= 4.5:1 against its panel. `INK` on `PANEL` and `INK_MUTED` on `PANEL` pass; disabled text is exempt by convention. Selected state uses a 2 px gold border and does not rely on colour alone (check mark in label text).

## Typography

Godot's built-in font (no extra licence to track). Design sizes at 1080p: title 40, heading 24, body 18, small 15; nothing below 14. At 720p the shell scales the whole canvas (stretch mode `canvas_items`), so ratios are preserved.

## Spacing and shape

4-step scale 6 / 12 / 20 / 32 / 48. Panel radius 14, control radius 8. Buttons 50 px high at 1080p. Panel surfaces extend 22x16 px past their layout box so content sits inside the visible edge (see `ui_widgets.gd`).

## Actor proportions and conventions

- Player neutral pose: **90-105 visible px head to feet at the 1080p normal view, weapon excluded.** This is the approved figure and is not changed here.
- Origin is the feet centre; actors face +X and mirror with `scale.x = -1`.
- Z-order within an actor, back to front: back arm, back leg, cape, torso, gear, front leg, head, helmet, front arm, weapon.
- Depth sort between actors is by foot Y. Visual only; simulation coordinates are never altered.
- Outline `OUTLINE`, 2-3 px at 1080p; a soft elliptical contact shadow under every actor.
- Enemy size classes relative to the player's 100 px: Swarmer 0.45, Grunt 0.7, Brute 1.2, Hollow Warden 2.0. Shape must differ without colour.

## Animation principles (V03/V04)

- Locomotion phase advances with **distance travelled**, so feet do not slide.
- Run cycle has contact, down, passing and up poses; the body bobs twice per stride and leans into the direction of travel.
- Weapons ride the hand with only a small secondary swing; they never windmill.
- Attacks have anticipation, strike and recovery. **The hit is already resolved by the simulation (D15-a); animation follows it and never delays or invents impact.**
- Priority: death > hurt > attack/cast > locomotion > idle. Idle always breathes slightly.
- Everything is driven by snapshots and resolved events; no animation callback changes game state.

## Icon and asset rules

- Originals only, drawn for this project; nothing traced from the references or other games. Provenance in each `ASSET.md`.
- SVG 1.1 or code-drawn geometry or baked PNG from code. Palette from `VoidTokens` only.
- Naming `<asset>_<state>_<nn>`; pivots as above.
- Mockups and sheets are labelled DESIGN or PREVIEW and are never runtime evidence.

## Out of scope (stay future / non-interactive)

Currencies, skills, quests, joystick, rebirth, shop and smithing as working features. R1's smith navigation is design-only (V12). Class evolution forms are design-only (V13).
