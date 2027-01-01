# UI/UX review, round 2: design board and item/weapon detail (2027-01-01)

Design review only. No game, board or test file was changed, and nothing was committed. Every layout, size and status name below that the game does not have yet is a **proposal**. All numbers in the mockup are dummy data.

Companion: [mockup.html](mockup.html) (open from disk; views 1–4, and zoom buttons for 1080p and 720p).

## How this was checked

- Board: rendered in Edge through Playwright from `file://`, at 1920×1080 (and fit-zoom at 1366×768), several tabs and zoom levels.
- Screens: looked at the captures in `docs/board/img/screens/`, plus contact sheets of all enemy and hero images.
- Sizes: read from code (paths below are under `game/presentation/` unless they start with another folder). The captures can lag the code; the code wins.
- Godot was **not** run. Behaviour at 720p is inferred from `project.godot` (1920×1080, `canvas_items`) and the Godot stretch documentation.

Units: "logical px" is the 1920×1080 space the theme uses. In a 1280×720 window everything is drawn at 0.667×, so physical size = logical × 0.667.

## 1. Findings, by priority

### P1. Item detail text is small, and the decision numbers are the smallest

| Element | Size now (logical) | At 720p | Source |
|---|---|---|---|
| Stat name, equipped → new, difference | 16 | 10.7 | `screens/inventory/pack_popup.gd:1797-1803`, `:1182-1221` |
| Level · lock · score line | 16 | 10.7 | `pack_popup.gd:1096-1106` |
| "SELECTED" / "EQUIPPED" captions | 14 | 9.3 | `pack_popup.gd:569-570` |
| Card title "ITEM DETAILS" | 15 | 10 | `pack_popup.gd:2163`; `assets/ui/theme/void_theme.tres:1127` |
| Card and filter buttons | 15, 36 tall | 10, 24 | `screens/inventory/inventory_screen.gd:226-228` |
| Item name / quality line | 26 / 18 (floors 18 / 14) | 17 / 12 | `pack_popup.gd:481-485`, `:531-537` |
| Stat rows on "Rolls" | 22 (floor 16) | 14.7 | same |
| HUD "AUTO" / key mark | 12 / 14 | 8 / 9.3 | `hud/hud_style.gd:16-19` |
| Project floor | `FONT_MIN` 14, `FONT_SMALL` 15 | 9.3, 10 | `assets/ui/theme/void_tokens.gd:55-59` |

- The item name gets 26 px and the reason to equip it gets 16 px. The hierarchy is upside down.
- Published floors: Xbox asks at least 18 px body height on PC at 1080p; the Game Accessibility Guidelines suggest 28 px at 1080p (TV viewing distance). 14–15 px text is under the first figure, 16 px is at or just under it.
- Contrast is not the problem (muted `a3acba` on the card `212b38` is about 6.3:1). Size is.
- `void_tokens.gd:59` says "scale at 720p", but the stretch mode already scales text **down** at 720p. `pack_popup.gd:80` computes a scale from the logical viewport height, which should stay 1080 in a desktop window (inference, not run), so nothing compensates.

### P2. The comparison does not answer "should I swap?"

- The card is placed beside the pointer and covers the bag, the stat strip and the header (`pack_popup.gd:810-829`; capture `pack-compare.webp`). It is about 490 px of a 1920 px screen.
- Each stat takes two lines: name and difference, then "old → new" underneath. Values never line up in columns (`pack_popup.gd:1182-1221`).
- The score change, the best single summary the game has, is buried in "+0 / +5 · Unlocked · Score 4 (−1)" (`pack_popup.gd:1096-1106`).
- Move, Store, Enhance, Lock and "Where to find" sit behind "More" (`pack_popup.gd:1279-1286`).
- In the bag, all 50 cells look alike; upgrades carry only a 16×16 cue (`pack_popup.gd:323-335`, `:2500-2501`) and the top stat chips have icons without names (`:275-320`). This is M6/M7 from round 1, still open.
- Worn slots are 64 px and their facts are tooltip-only (`pack_popup.gd:2600-2641`).

### P3. Weapon detail hides what makes weapons different

- The card shows at most a passive **title**; the numbers are only in `tooltip_text` (`pack_popup.gd:1223-1240`).
- The normal attack and the weapon active are not on the card at all, although the data is ready: `SkillFacts.for_family()` returns normal, active and passive with icon, number, sentence and cooldown (`mvp/skills/v101_active_skill_facts.gd:50-107`).
- A family change shows only "X → Y · Weapon skills change" and a damage channel (`pack_popup.gd:1142-1153`).
- NN/g: do not put information needed to finish a task in a tooltip. Touch has no hover at all.

### P4. The board opens at 40%, and its canvas shrinks everything

- **Bug:** `show()` stores the current camera under the page key *before* asking whether a stored camera exists (`tools/board/make_board.py:269-273`). On first load the page is already `issues`, so the default camera `z:.4` (`:222`) is stored and reused, and the landing tab is never fitted. It would fit at 100%.
- Other tabs fit to width only (`:227`): Screens, Enemies and Areas open at 38% (22% for Screens at 1366×768), Skills at 76%, Heroes at 100%.
- At 38%, 13 px body text renders at about 5 px and 11 px tags at about 4 px. An 800 px frame of a 1920 px capture is 306 px on screen, so a 16 px game label is about 2.6 px.
- At 100% the text is readable, but only about 1.6 screen frames fit per row, there are no scrollbars, and the wheel zooms instead of scrolling (`:230`).
- A permanent 340 px inspector shows only instructions until something is clicked (`:58`). Clicking an image opens a dialog with no previous/next and no 100% view (`:248`).
- Base sizes are small even at 100%: body 13, table 12, skill text 12, tags and status 11 (`:58`, `:86`, `:90`, `:95`, `:98`).

### P5. The board's content adds noise and can mislead

- **Heroes tab:** 15 weapon files contain only **4 different images** (compared by hash). Bow, crossbow, dagger and slingshot are identical and show no weapon; claws, dual blades, gloves and knuckle dusters are identical; so are sword, saber, hammer and curved sword; and wand, rod and spellbook. The images are about 40–50 × 72 px upscaled to 260 px and nearly invisible on the dark card (`tools/board/dump_board_data.gd:137-145`).
- **Enemy cards:** about half of the art shown is the old vector form, labelled "QA only" by the board itself, plus empty "no form 2 yet" boxes (`make_board.py:163-165`).
- **Issues:** 7 of 8 are "ok", and several of those notes say they are waiting for the owner's playtest or approval, so "done" and "your turn" look the same (`docs/board/status.js`). Cards are titled with internal ids such as `vfx-stuck` (`make_board.py:213`).
- Screen titles are English (`tools/board/capture_screens.gd:38-65`), the game UI is Vietnamese, skill and area names are English.
- "Skill build" and "Bag, skills tab" are the same screen twice. No capture shows a weapon detail, the Rolls tab, the stash or a 720p window. Some captures predate fixes (Codex boss name, Simulation label).

## 2. Text-size scale (proposal)

| Role | 1080p (logical) | 720p (physical) | Minimum (logical) |
|---|---|---|---|
| Item score | 44 | 29 | 40 |
| Item name | 32 | 21 | 28 |
| New stat value | 28 | 19 | 26 |
| Difference | 26 | 17 | 24 |
| Stat name, verdict, skill name, buttons | 22 | 14.7 | 20 |
| Description, effect sentence | 20 | 13.3 | 20 |
| Captions, chips, column heads, any other label | 18 | 12 | 18 |
| **Nothing below** | **18** | **12** | — |

Targets: buttons 56 px tall (minimum 48), stat rows 52–58 px, icons 112 px in the card header, 56 px in skill rows, 28 px in stat rows.

Why 18 as the floor: it matches the Xbox PC figure at 1080p, is 12 px at 720p (Valve's recommended size for Steam Deck, whose screen is 1280×800) and stays above the Xbox handheld 14 px minimum at 1080p. These sources measure glyph height, not font size, so they must be re-checked on real captures.

Token changes: `FONT_MIN` 14 → 18, `FONT_SMALL` 15 → 18, `MutedLabel` 15 → 18, `ChipLabel` 14 → 18, `EyebrowLabel` 15 → 18, `CardButton` 15 → 22, HUD `FONT_AUTO` 12 → 18 and `FONT_KEY` 14 → 18.

Because the whole canvas is scaled, bigger logical sizes also fix 720p without a second layout. A user "Text size: Normal / Large" setting (does not exist) is a later, larger step: scaling the canvas content would need the screens to reflow.

## 3. Item and weapon detail layout (proposal)

One card component, 600 px wide, used for inspect, compare and weapon. See mockup views 1–3.

```
[icon 112] Name 32                              Score 44
           Quality · Tier · Slot 20              ▼/▲ difference 22
           [level +n/cap] [lock] [worn] 18
[ Verdict line 22: ▲/▼ + words ]                          comparison only
Stat (icon + name 22) | Equipped 22 | This 28 | Change 26
... one row per stat, same order as the stat strip, right-aligned numbers
WHEN EQUIPPED 18                                           weapons only
  [56] Normal attack 22 / effect 20
  [56] Active 22 [cooldown] / effect 20
  [56] Passive 22 / full sentence 20
[ PRIMARY (fills) ] [ secondary ] [ secondary ]      [trash]
```

Rules:

1. One table replaces the "Changes / Rolls" tabs and the two stacked headers. A single item (no comparison) drops the Equipped and Change columns.
2. Direction is shown by arrow **and** sign **and** colour, never colour alone.
3. The verdict uses only what the game already computes: the score difference and `is_upgrade` (`pack_popup.gd:1871-1887`). When score rises but a stat falls, it names the stat that fell. Do not invent a weighting or a "power" number.
4. A different weapon family adds one warning line above the skill rows ("Weapon skills change: Sword → Wand").
5. Nothing needed to decide lives only in a tooltip.
6. One primary action: Equip/Swap for a bag item, Enhance for a worn one. Lock and Enhance are visible; Move and Store may stay under "More"; Salvage is separated at the far right with its current confirmation.
7. **Placement (closes M7):** a clicked (pinned) item docks the card in the right column under the worn-slot row, where the character preview is. "Try on" shows the preview in the space below. Hover may keep a floating preview card. See mockup view 4.
8. A weapon card is about 760 px tall and fills the column; in that state the preview hides or the skill section scrolls. The header and actions must never scroll.

Not designed here, because the fields do not exist: set bonuses, item level requirements, favourites, side-by-side of three items.

### Skill detail

Skill build is readable after U1 (names 20 px, lines 17 px: `screens/skill_build/skill_build_screen.gd:29-30`, `:634-636`). Two smaller steps: raise lines to 20 and hints to 18 (`:526`, `:575`, `:582`), and use the empty lower half of the detail panel for a "Current rank | Next rank" table instead of the "Next rank: …" sentence (`screens/skill_build/skill_build_model.gd:255-332`). Skill tiles in the HUD keep their size; only the 12 px "AUTO" mark grows.

## 4. Other screens

Still open from [round 1](../ui-hud-2027-01-01/UI_REVIEW.md) and the [HUD plan](../../../v1.0.1/UI_HUD_PLAN.md): M1, M2, M4, M5, M6, M7, M8, M9, M10, M12, M13, C8, C10. This round adds only:

- Every secondary screen inherits the 14–15 px theme sizes (for example `screens/menu/menu_screen.gd:321-533`, `screens/menu/area_picker.gd:141-228`); the token change in section 2 covers them, but each needs a capture afterwards for overflow.
- Battle captures: quest card, bag chip and skill box text is the hardest to read on the dark arena; apply the 18 px floor there too.
- Enemy art reads well at its native size. Hero art does not (see P5).

## 5. Board page changes

In order of value. All are in `tools/board/`; rebuild with `python tools/board/make_board.py` (`index.html` is generated, do not hand-edit it).

1. **Fix the first-load zoom.** Only store a camera when leaving a page that has actually been rendered (`make_board.py:269-273`).
2. **Make reading pages normal pages.** Replace the pan/zoom canvas with a vertically scrolling responsive grid: Issues and Skills one to two columns, Screens two columns (about 780 px each at 1920), Enemies three. Wheel scrolls, browser zoom works.
3. **Type:** base 16 px, nothing under 14 px, muted text a step lighter.
4. **Lightbox:** previous/next with arrow keys, "Fit" and "100%", caption with title. The note box moves into the lightbox or a collapsible drawer instead of a permanent 340 px column.
5. **Landing tab:** three groups — "Waiting for you", "Being worked on", "Done" (collapsed). Needs a new status such as `try` (does not exist) in `status.js`, human titles instead of ids, newest first.
6. **Content:** Vietnamese screen titles; hide the old vector forms and empty "form 2" boxes behind a toggle; drop the duplicate skill capture.
7. **Fix or remove the Heroes tab:** render the real weapon art per family, or show "no art yet" instead of a duplicate.
8. **New captures** once the card changes: weapon detail, comparison, stash, and one 1280×720 set.

## 6. Work list

Effort is relative: S = a few lines in one file; M = several functions plus tests; L = layout restructure with tests and new captures.

| # | Change | Owner files | Effort |
|---|---|---|---|
| B1 | First-load zoom fix | `tools/board/make_board.py` | S |
| B2 | Board type sizes, Vietnamese titles, hide old forms | `make_board.py`, `capture_screens.gd` | S |
| B3 | Scrolling grid and lightbox | `make_board.py` | M |
| B4 | Issue statuses and titles | `make_board.py`, `docs/board/status.js`, `docs/board/README.md` | S |
| B5 | Hero renders and new captures | `tools/board/dump_board_data.gd`, `capture_screens.gd` | M |
| G1 | Type floor and tokens | `assets/ui/theme/void_tokens.gd`, `void_theme.tres`, `hud/hud_style.gd`, theme generator if the `.tres` is generated (not checked) | M: small edit, wide overflow check |
| G2 | Pack card sizes and button height | `screens/inventory/pack_popup.gd`, `inventory_screen.gd:226-228` | M |
| G3 | One comparison table and verdict line | `pack_popup.gd` (`_build_comparison` `:2774-2832`, `_show_changes`) | L |
| G4 | Dock the pinned card | `pack_popup.gd` (`:73-80`, `:810-829`, `:2154-2167`) | L |
| G5 | Weapon skill rows and visible passive | `pack_popup.gd` (`_show_passive`), `mvp/skills/v101_active_skill_facts.gd` (read only), `ui/shared/vietnamese.gd` | M |
| G6 | Bag cells: upgrade marker, named stat chips (M6) | `pack_popup.gd` | M |
| G7 | Skill detail rank table | `screens/skill_build/skill_build_screen.gd`, `skill_build_model.gd` | M |

Suggested order: B1, G2 with G1, G5, G3 with G4, B2–B5, G6, G7. Pack tests that name the card nodes will need updating with G3 and G4 (`tests/unit/V101_LOOP_GEAR/test_pack_gear.gd`, `tests/integration/V101_W2_BASE/test_v101_pack_inspect.gd` and others). New UI strings need Vietnamese entries; the Vietnamese wording in the mockup is a draft. D120 keeps the Pack screen work as its own issues.

## 7. What other games and guides do

| Pattern | Seen in | Use here |
|---|---|---|
| Name and main power number first, fixed stats, divider, then extra properties | Diablo IV tooltip ([PureDiablo](https://www.purediablo.com/diablo4/Affixes), search summary) | Score in the header, stable row order |
| Players ask for consistent stat order so compared items line up, differences in their own place, no wall of text | [Blizzard forum feedback](https://us.forums.blizzard.com/en/d4/t/feedback-item-tooltip-ui-adjustments-for-pc-image-text/14605) (player opinions) | One aligned table |
| A text-size option for the UI | [Diablo IV accessibility](https://news.blizzard.com/en-gb/article/23954932/combatting-demons-with-accessibility-in-diablo-iv) | Later setting |
| Skimmable modifier list with icons; negatives in red | [Last Epoch player proposal](https://forum.lastepoch.com/t/overhauling-tooltips-to-better-present-information/16076) | Icon + name rows |
| A separate tooltip layout when comparing | [Last Epoch 1.2.1 notes](https://maxroll.gg/last-epoch/news/last-epoch-patch-1-2-1-notes) | Comparison is its own state of the card |
| Complaints that inventory text is too small on large displays | [Path of Exile forum](https://www.pathofexile.com/forum/view-thread/3597421) | Treat the owner's complaint as common |
| Next-level values wanted next to current ones | [Diablo II: Resurrected forum](https://us.forums.blizzard.com/en/d2r/t/unable-to-see-next-skill-level-values/166030) (search summary) | Skill rank table |
| Colour-coded differences and an upgrade arrow | [Idle game devlog](https://caprog.itch.io/emoji-battle-clicker/devlog/1029688/inventory-ui-improvements-equipment-quality-of-life-improvements) (search summary) | Arrow on bag cells |

Text size and interaction guidance:

- [Xbox Accessibility Guideline 101](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/101) and [its detail page](https://docs.xbox.com/build/game-principles/accessibility/xag-deep-dives/xag-101-text-display): 18 px (PC) and 26 px (console) at 1080p, scalable to 200%.
- [Xbox handheld guidelines](https://docs.xbox.com/build/gdk-and-engines/handheld/handheld-guidelines-and-testcases): 14 px minimum, 18 recommended at 1080p.
- [Steam Deck compatibility](https://partner.steamgames.com/doc/steamdeck/compat): 9 px minimum, 12 recommended at 1280×800.
- [Game Accessibility Guidelines](https://gameaccessibilityguidelines.com/use-an-easily-readable-default-font-size/): 28 px at 1080p.
- [NN/g tooltip guidelines](https://www.nngroup.com/articles/tooltip-guidelines/).
- [Godot multiple resolutions](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html).

## 8. Not checked

- The game was not run: no live 720p or ultrawide capture, no live weapon card, Rolls tab, stash or confirmation.
- The "Now" item and weapon cards in the mockup are rebuilt from code sizes, not captured. Only the "Now" comparison is a real capture.
- The mockup uses Open Sans or a system fallback, so line widths will differ slightly from the game.
- Glyph heights were not measured against the Xbox or Steam methods on a device; no real screen or viewing distance was tested.
- Rank II and III skill screens are not in the board, so they were not reviewed.
- Items marked "search summary" were not read as full pages.
