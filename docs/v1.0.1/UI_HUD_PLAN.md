# Two enemy forms and the UI/HUD plan (V101-D106 to D120)

Date: 2027-01-01. Base: `a71867d0`. Evidence: [UI review](../visual/reviews/ui-hud-2027-01-01/UI_REVIEW.md), `docs/board/img/screens/`, `docs/board/img/enemies/`. Review item numbers (C1, S1, M1...) refer to that review. The game was not run for this record.

Status:
- **Part A (D106-D110) is authorized by the owner and starts now.**
- **Part B (D111-D120) is authorized: the owner reviewed the summary and said "Start the plan" (2027-01-01), with no edits.**

Nothing here authorizes a release, a tag, art promotion, or a balance, save or combat rule change. All numbers are temporary. All captures use mockup playtest data.

## Part A. Two enemy forms

**Painted** means the `clarity` art that is on by default today. **R01** means the animated set in `assets/review/r01/motion` (grunt, swarmer, brute, spitter, shieldbearer, hollow_warden, mire_matron, quarry_colossus).

### V101-D106 No toggles
Remove the "Animated enemies (R01)" and "High-detail enemies" settings rows. Saved values of both are ignored. The launch flags (`--stock-actor-art`, `--enemy-clarity`, `--r01-enemy-motion`, `--r01-actor-art`) keep forcing one look for QA. Enemies without an R01 set stay painted.

### V101-D107 Ordinary enemies: R01 from wave 11 (T)
- grunt, swarmer, brute, spitter, shieldbearer: R01 when the stage wave is 11 or higher, painted otherwise.
- The look is chosen once at spawn and never changes on a living ordinary enemy. Elites and summoned adds follow the same rule.
- The shell passes the current run's wave before the snapshot is rendered. Farm waves are 20 (Area 01) and 15 (others), so farming shows R01. Rift passes 0, so Rift stays painted.
- Why 11: it follows the wave-10 miniboss in areas 04-08 and comes before every farm wave.

### V101-D108 The three bosses change form at half HP
- hollow_warden, mire_matron, quarry_colossus spawn painted and switch once to R01 when HP is at or below 50% while alive. The wave rule does not apply to them.
- The trigger is the view's HP fraction, not the enrage event: only the Area 01 boss raises enrage (`conquest_director.gd`). For the Warden both happen at the same moment.
- Play the existing burst ring on the switch (the Warden also plays its R01 enrage clip). A view rebuilt below 50% shows R01 with no burst. A retry starts painted again.

### V101-D109 No extra visual cue
Grunt, Warden and Matron read clearly as two forms. Swarmer, brute and spitter differ moderately, shieldbearer and colossus weakly (same palette). Add no marker, tint or scale now. If the owner cannot tell them apart in play, tint or enlarge the weak R01 bodies.

### V101-D110 Making it work in builds
- All three export presets exclude `assets/review/r01/motion/*` today, so an exported build would never show R01. Remove that exclusion and add `assets/review/r01/motion/*.json` to `include_filter` (grip maps).
- Load the eight sets when the enemy layer starts, not at first spawn.
- A missing or invalid set falls back to painted, never to stock. The files stay under `assets/review`; this is not an art promotion.

**Owner files:** `enemies/enemy_layer.gd`, `enemies/enemy_view.gd`, `mvp/mvp_main.gd`, `hud/audio_panel.gd`, `audio/audio_prefs.gd`, `telemetry/playtest_trace.gd`, `ui/shared/vietnamese.gd` (paths under `game/presentation/`), `export_presets.cfg`, tests V04 and V14. Not `fx/**` or `arena_view.gd` (another agent holds them).

**Acceptance**
- Tests: wave 10 painted, wave 11 R01; farm R01; Rift painted; boss painted at 51% and R01 at 50%, one burst; no look change after spawn for ordinary enemies; a failed load gives painted.
- Captures: Area 01 waves 10 and 11, one farm wave, each boss above and below half HP. No R01 settings row.
- One exported build shows R01 (grunt cleaver and shield attached). NOT_RUN must be reported if no export is made.

## Part B. UI/HUD plan (approved 2027-01-01)

### V101-D111 The HUD is for watching first
Combat keeps hero HP, EXP, rage, skill and weapon cooldowns, stage progress, wallet, Pack and run controls. Skills stay clickable. Attack/defence chips and passive tiles leave combat (Pack and tooltips have them).

### V101-D112 Full Pack
Drops keep being drawn, under the actors; "Show floor items" already hides them. The state is said in one place: the red Pack button (`50/50` plus the floor count). The refusal card shows once per full spell. The floating "on the floor" text, the chip and the button suffix go. Warnings that an item is **lost** stay. No auto-salvage.

### V101-D113 Quest banner (confirmed with the plan)
It shows for 3 s when its goal or progress changes, then hides. It stays in the menu.

### V101-D114 Boss camera
Keep the stable fit (recorded tradeoff). Only remove the duplicate bar over the boss.

### V101-D115 Words
"Bậc" stays for character rank. Skill rank becomes "Mức 2/5" ("Cấp" already means character level). Item tier wording is unchanged for now.

### V101-D116 No shared modal shell now
Only Skill build is rebuilt. Other secondary screens are later.

### V101-D117 Wave U1, Skill build (S1-S6) — first, the owner's main complaint
Owner files: `screens/skill_build/*`, `screens/skill_tree/skill_diagram.gd`, `ui/shared/vietnamese.gd`, their tests. No domain changes.
- Four node states readable in a greyscale capture: learnable (gold border, "+"), learned (green border, filled pips), equipped (slot number), locked (lock glyph, dim icon). Icons at least 72 px.
- One label per row gives both gates (level and branch points 3/6/10). Unmet level is highlighted in the label; unmet points show on the affected card (`1/3`).
- The only connectors are capstone to its target skill; an unmet capstone names the target.
- A learned active has one button per unlocked class slot that equips in one press, using the existing apply command and its availability rules. Edit and drag stay.
- No preview box for skills without an area; next-rank line always shown; unavailable respec looks disabled.
- Captures at 1920x1080 and 1280x720, Vietnamese and English, Rank I and Rank III: no clipped or overlapping text.

### V101-D118 Wave U2, arena readability (C1, C6, C7, C9, part of C2 and C11) — parallel with U1
Starts after Part A and the stuck-effect fix are merged. Owner files: `hud/floor_loot_layer.gd`, `fx/fx_layer.gd`, `fx/fx_painter.gd`, `fx/player_ground_ring.gd`, `arena/arena_view.gd`, `enemies/enemy_layer.gd`, `enemies/enemy_view.gd`, their tests. No `vietnamese.gd` or `mvp_main.gd` edits.
- Loot art (about 32 px, rarity disc) is drawn under every actor and bar, at the same spot as its 52 px click target.
- No per-kill EXP text; ordinary damage numbers have an outline and no plate.
- Enemy bars appear only after damage; elites, minibosses and rifts always. No bar over a boss.
- Hero bar about 64x7 px, drawn above actors and loot; ground ring about twice as strong.
- Guard arc at about half stroke width and alpha.
- Captures: one busy farm wave with a full Pack and one boss fight show all of the above.

### V101-D119 Wave U3, combat chrome (C3, C4, C5, rest of C2, C12) — after U1 and U2
Owner files: `hud/combat_hud.gd`, `skill_cluster.gd`, `class_skill_strip.gd`, `skill_button.gd`, `skill_tile.gd`, `loop_panel.gd`, `progress_track.gd`, `next_goal_banner.gd`, `toast_strip.gd`, `toast_chips.gd`, `kill_streak_view.gd`, `mvp/mvp_main.gd`, `ui/shared/vietnamese.gd`, their tests.
- With no drops and no notice, combat shows five framed boxes: player, centre, wallet/Pack, skill bar, utility buttons. "Pick up all" and one notice may add two (today about 17).
- One centre plate about 520x64: area, wave, hostiles, then the track, the boss bar or the "go to next area" button. "Auto farm" appears once.
- One centred skill bar: rage above, equal 72 px squares, cooldown on the icon, names in tooltips. An empty class slot is a 44 px "+". Top of the bar at y 940 or lower at 1080p.
- Speed, simulate, auto-run, settings and exit are one row of icon buttons (44 px or more) bottom right.
- Kill streak: small line under the wallet, at multiples of 25 (amends D84's display). The "Run started" toast is removed.
- Captures at 1920x1080 and 1280x720, including Rank III (four class slots plus Q): no overlap.

### V101-D120 Later and never
**Later, each its own issue:** M3 (Codex boss not discovered, likely bug) and M11 (missing wave number) as bug fixes; Pack screen (M6, M7); shared shell (M8); menu, tactics, bounties, settings, rank-up polish (M1, M2, M4, M5, M9, M10, M13); whole-number EXP (M12); merging tiny incoming hits (C8); dimming scenery (C10, with the arena work).
**Never under this plan:** auto-salvage on a full Pack, changing the boss camera fit, new HUD layout settings.

### V101-D121 Codex boss name and the hero bar beside a boss (2027-01-01)
Decided by the Advisor under the owner's delegation; the owner may revise it.
- **Codex area page:** for the selected character, the boss is named if a kill of that boss is counted or the area is recorded as cleared; otherwise "Undiscovered". Read only: a clear writes no kill entry, shows no kill count, adds no boss enemy page and changes no title, milestone or bounty. Saves whose clear is older than the kill counter therefore show the name.
- **Hero bar:** while the overhead bar would lie across a boss body it is drawn under the hero's feet, and it returns once it clears the body by 12 px. Size and layering stay as in D118.

## Order and review
Part A now. U1 now; U2 once Part A and the stuck-effect fix are merged; then U3. One writer per file, independent review per wave, affected suites per edit and one full gate before merging the UI work to `main`.
