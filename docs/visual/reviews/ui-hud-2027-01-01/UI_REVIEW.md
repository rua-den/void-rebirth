# UI/UX and combat HUD review (2027-01-01)

Base: `main` at `a71867d0`. Evidence: 1920x1080 Vietnamese captures in `docs/board/img/screens/` and source reading. The game was not run. Nothing here is implemented or approved; it feeds a design discussion.

Paths are relative to `game/presentation/`. Severity: P1 hurts every session, P2 noticeable, P3 polish. Effort: S under half a day, M about 1-2 days, L more (estimates are guesses). Out of scope: stuck skill effects (handled elsewhere).

## 1. Five changes with the highest payoff

1. **Put floor loot under the actors** (P1, S-M). Item icons are painted over the hero, enemies and bars, so the hero appears to wear a boot on the head.
2. **Say "Pack full" once** (P1, S). It is currently said by four HUD widgets plus floating world text.
3. **Cut permanent combat chrome from about 17 boxes to 7** (P1, M). Merge the top centre into one plate and the bottom into one skill bar; drop stats, quest banner and static passive tiles from combat.
4. **Quiet the arena text and bars** (P1, S). Remove per-kill "+1 KN" labels, hide full-HP enemy bars, remove number backing plates, make the hero's own HP readable.
5. **Rebuild skill node states and paths** (P1, M-L). Show learnable / learned / equipped / locked by shape, show both gates up front, and draw only real prerequisites.

## 2. Findings per screen

### Combat HUD and combat readability

**C1. P1, S-M. Loot draws above everything in the arena.** `battle-14`, `battle-22`, `battle-29`. `hud/floor_loot_layer.gd:17` sets `LAYER_Z_INDEX = 395`; FX are at 100 and enemy bars at 200. `_free_spot` (same file) also nudges tags away from the drop point, so icons float in a ring. Change: paint the item art in the arena below the enemy layer, about 32 px with a small rarity ground disc; keep the invisible 52 px click target where it is. With Pack full, optionally collapse drops into the "pick up all" counter.

**C2. P1, S. "Pack full" is repeated.** `battle-06`, `battle-22`: red `TÚI 50/50` button, 440x92 item card "Túi đầy, đồ nằm trên sân", chip "Túi đầy · 3 món trên sân", button "NHẶT TẤT CẢ (3) · TÚI ĐẦY". `fx/fx_layer.gd` `_spawn_reward` also floats "Pack full: ... on the floor". Code: `hud/toast_strip.gd` (`CARD_SIZE`, `LOSS_POSITION`), `hud/floor_loot_layer.gd` `update`. Change: keep the red Pack button and add the floor count to it (`TÚI 50/50 · +3 trên sân`). Show the card once on the first refusal, then never while full. Remove the chip, the button suffix and the floating text.

**C3. P1, M. Top of screen is five stacked widgets in three columns.** `battle-14`: player plate 568x89, quest banner 520x55, wave plate 583x100, farm strip 310x57, kill streak text at y=207. "Tự cày" appears twice (title and strip). The farm-mode wave track is 30 identical gold segments and says nothing (`hud/progress_track.gd` `_draw`). Change: one centre plate of about 520x64: area and wave, hostile count, and in the track's slot the "Đến Đầm lầy hoang" button (farm) or the wave track / boss bar. Removes `hud/loop_panel.gd` `_build_strip` as a separate row. Kill streak moves to a small right-aligned line under the wallet, milestones only (25, 50, ...).

**C4. P1, S. Static information occupies combat.** `battle-14`: four stat chips (551 / 124 / 36 / 15), quest banner reading "TRONG TRÌNH ĐƠN" with two chest icons (for a different area than the one being farmed), `100%` and `+5 ATK` tiles that never change, and a permanent "Ô 2 Trống Bộ kỹ năng" tile. Code: `hud/combat_hud.gd:181-200`, `hud/next_goal_banner.gd`, `hud/next_goal_model.gd` `view`, `hud/skill_cluster.gd`. Change: stats and passives live in Pack and tooltips. Quest shows as a 3 s toast when progress changes. An empty class slot is a 40 px "+" or hidden.

**C5. P1, M. Bottom bar is split and tall.** `battle-14`: run-control plate (325x80) stacked above the class skill tiles, rage to their left, weapon cluster 55 px further right and at a different height, then TỰ CHẠY, gear, exit far left. The stack reaches y=878 and covers the lower arena. Code: `mvp/mvp_main.gd` `_build_presentation` / `_show_combat`, `hud/combat_hud.gd` `build_controls` (`RunColumn`). Change: one centred skill bar (rage above, slots 1, 2, weapon Q, equal 72 px squares, cooldown sweep on the icon, name in tooltip). Speed, simulate, auto-run, settings, exit become a row of 44 px icon buttons bottom right.

**C6. P1, S. Reward text competes with damage.** `battle-14`, `battle-22`: "+1 KN" labels with dark plates stack on the hero and on enemy bars, while bottom-left chips already total EXP and the top plate shows it too. `fx/fx_layer.gd` `_spawn_reward`; plates in `fx/fx_painter.gd` `_centered` (called with plate 1.0 / 0.8). Change: remove the per-kill EXP label; keep chips. Drop the plate for ordinary numbers and keep the 6 px outline; keep a plate only for criticals if wanted.

**C7. P1, S. Hero is the hardest actor to find; health is on the wrong actors.** `battle-29`, `boss-15` (72/770 HP, no visible bar over the hero): the hero's overhead bar is a hairline, while every untouched enemy carries a bright green bar (12+ in `battle-08`). `enemies/enemy_layer.gd` `Bars._draw`. Change: draw enemy bars only after damage (elites and bosses always). Hero bar about 64x7 px, own colour edge, above loot. Strengthen the existing ground ring (`fx/player_ground_ring.gd`) with about 2x line weight and brightness; body art stays as locked.

**C8. P2, S. Tiny incoming numbers add noise.** `battle-03`: red "1", "1" stacked over an outgoing "35". Change: hide incoming hits under about 2% max HP, or sum them into one number per 0.5 s.

**C9. P2, S. Guard arcs read as the hero's effect.** `boss-00`, `boss-09`: the bright blue arc with end ticks sits at the hero's feet and is the strongest ground shape. It is an enemy frontal guard (`enemies/enemy_view.gd:321` `GuardArc`, 9 px dark + 4.5 px light stroke). Change: about half the stroke and alpha, and show it only while the guard matters (hero within attack range).

**C10. P2, M. Scenery outshines actors.** `battle-08`: purple and red crystals and lanterns are more saturated than enemies; purple swarmers blend with purple crystals. Change: darken or desaturate crystals and lantern glow by about 30-40%. Arena redesign is deferred (`docs/VISUAL_UX_OVERHAUL.md` V05), so this is a tint only.

**C11. P2, M. Boss arena makes actors small.** `boss-00`: hero about 80 px, about 40 px less than in farm. The boss bar is also duplicated (top plate and over the boss) and stacked numbers cover the lower one (`boss-06`, `boss-12`). Change: keep only the top boss bar. The stable boss camera fit is a recorded tradeoff (`docs/visual/reviews/quarry-boss-camera/`); do not revert it without a decision (Q4).

**C12. P3, S.** Arena lanterns show through the wave plate as two squares (`battle-14`): raise plate opacity. The 700 px "Đã vào trận" toast (`battle-start`) should be removed. FPS is on by the owner's setting; no change.

### Skill build (`screens/skill_build/`)

**S1. P1, M. States look alike.** `skill-build`: twelve 380x185 cards with about 70% empty area, 48-56 px icons, 15 px grey second and third lines (`skill_build_screen.gd:694-697`). Learnable differs from locked mainly by one gold line; the selection highlight is louder than "learned" or "equipped". `_refresh_card`, `_draw_progress`. Change: 72-80 px icons and one state mark per node: learnable = gold border and "+" badge; learned = green border and filled rank pips; equipped = slot number badge; locked = 40% icon with lock glyph.

**S2. P1, S. Gates are revealed one at a time.** Cards say only "Cần cấp 40". Rows also need 3 / 6 / 10 points in the branch (`domain/skills/skill_node_def.gd:19-20`), but the ledger returns level first (`skill_point_ledger.gd:170-176`), so the point gate appears only after the level gate is met. Change: one row label across all three branches: "Cấp 40 · 3 điểm trong nhánh", with unmet parts highlighted.

**S3. P1, M. Connectors suggest paths that do not exist.** The diamond connectors join every row, but `skill_build_screen.gd:711` says rails only denote shared points. The real prerequisite is capstone to its target active: Maelstrom needs Whirl (row 3), Fault Line needs Earthsplitter (row 1). Change: remove row-to-row connectors, use tier bands (S2), and draw one line only from a capstone to its target. Show "Cần học Bổ đất" on the capstone card.

**S4. P1, M. Equipping is a hidden multi-step flow.** Slot 2 is "Trống" with 5 unspent points; a player must press "Chỉnh sửa", pick a skill, pick a slot, apply (`_refresh_loadout`). Change: "Gắn vào ô 1 / ô 2" buttons in the detail pane for a learned active, applied immediately; keep drag and drop.

**S5. P2, S. One word, three meanings.** "Bậc" is skill rank ("Bậc 0/5"), character rank ("Bậc I", "Ô 3 · Bậc II") and item tier ("Đồng · Bậc I", `pack-compare`). Change in `ui/shared/vietnamese.gd`: skill rank becomes "Cấp kỹ năng 0/5" or just pips; keep "Bậc" for character rank.

**S6. P2, S.** Detail pane wastes space between the text and the preview, and the preview for a self buff is an icon in a ring (`skill-build`; `screens/skill_tree/skill_diagram.gd`). Show the next-rank line always, and hide the preview for skills with no area. Locked slots 3 and 4 can be one grey line. "Hoàn toàn bộ điểm · 1800 vàng" next to "...trong trình đơn" reads as enabled and unclear in Vietnamese: disable visibly or hide when opened from battle (the capture's origin is a guess).

### Menu and secondary screens

| ID | Sev | Capture, code | Finding | Change | Effort |
|----|-----|---------------|---------|--------|--------|
| M1 | P2 | `menu`, `screens/menu/menu_screen.gd` | "2 chests" twice (top banner and "NHIỆM VỤ · 2 RƯƠNG"); four large "+ Ô 2..5" buttons outrank equipment | Badge on the quest button only; new characters behind one "Nhân vật" button | M |
| M2 | P2 | `menu` | 5 unspent skill points and 42 attribute points are quiet; START dominates them all | Gold count badges on "Bộ kỹ năng" and the attribute header | S |
| M3 | P2 | `menu`, `codex` | Menu says the Ashen area boss was beaten once; Codex says "Trùm · Chưa khám phá" | Probable bug (cause not checked); verify the Codex discovery source | S |
| M4 | P2 | `tactics`, `screens/tactics/tactics_screen.gd:97` | An empty class slot shows a lock icon; "Nghề 1" reads as "profession 1" | Empty-slot icon; "Kỹ năng 1" | S |
| M5 | P2 | `tactics` | "BẬT TỰ ĐỘNG" and "Cân bằng" are both gold; six "+ Thêm quy tắc" rows, five disabled | Gold = selected state only; show one add row | S |
| M6 | P2 | `pack`, `ui/inventory/`, `screens/inventory/pack_popup.gd` | 50 near-identical bronze cells; no upgrade marker; stat chips unlabeled | Green arrow on upgrades, dim duplicates, labels or tooltips on stats | M |
| M7 | P2 | `pack-compare` | Item card covers the title, stats and full-pack notice | Dock comparison in the empty right column under the preview | M |
| M8 | P2 | `pack`, `skill-build`, `codex`, `bounties`, `rank-up` | Modal vs full screen; "ĐÓNG", "ĐÓNG Esc", "QUAY LẠI"; Pack tabs and skill tabs differ; rank-up uses its own purple frame | One shell: title, tabs, wallet, "Đóng Esc" at the same position | M |
| M9 | P3 | `bounties` | 60% blank; greyed "MỞ" explained only by a footnote; re-roll button is the strongest control | Reason on the disabled button; quieter re-roll; centre the column | S |
| M10 | P3 | `settings` | Gold "BẬT" on nearly every row; tall modal (overflow at 720p is a guess) | Switch style; two columns. Drop the R01 row (already requested by the owner) | S |
| M11 | P3 | `simulation` | A lone "ĐỢT" label with no number (probable bug); many all-zero rows | Add the number; hide zero rows | S |
| M12 | P3 | `away-summary`, `menu`, HUD | EXP with two decimals ("+2502.05", "470.57 / 1599") | Round down for display only | S |
| M13 | P3 | `rank-up` | Four "Thiếu" lines with equal weight | Checklist with progress bars | S |

## 3. Proposed layouts

### Combat HUD (1920x1080)

```
+--------------------------------------------------------------------------------+
| [portrait HP 770/770 ====]    +- NGOẠI Ô TRO TÀN · Cày 1 · x9 -+    o28318 *5362|
| [Kane Lv36  EXP ----     ]    |   [ Đến Đầm lầy hoang > ]      |  [TÚI 50/50 +8]|
|                               +--------------------------------+   streak x25   |
|                                                                                |
|                                                                                |
|                 ARENA: actors, telegraphs, damage numbers only                 |
|                 loot art under actors · bars only on damaged enemies           |
|                                                                                |
|  (quest / reward toast,                                                        |
|   fades after 3 s)             [==== rage 70/100 ====]        [Nhặt tất cả (8)]|
|                                  [ 1 ]  [ 2 ]  [ Q ]      [1x][sim][auto][*][>]|
+--------------------------------------------------------------------------------+
```
Boss fight: the centre plate's second line becomes the boss name and HP bar; the warning line sits under it.

### Skill build

```
+--------------------------------------------------------------------------------+
| Túi đồ | Kho chung | [Kỹ năng]                     Điểm: 5        [Đóng Esc]  |
| Nội tại: Ý chí sắt                                                             |
+--------------------------------------------------+-----------------------------+
|              TIÊN PHONG   CUỒNG CHIẾN   PHÁ ĐỊA  | ĐANG DÙNG                   |
|              Kiếm · 0đ    Đao · 1đ      Búa · 0đ | [1 Chém xé][2 +][Q Kiếm]    |
| Cấp 31         (+)          (1)*          (+)    | Ô 3-4 mở ở Bậc II-III       |
| ------------------------------------------------ |-----------------------------|
| Cấp 40 · 3đ    [lock]       [lock]       [lock]  | CHIẾN HỐNG       cấp ..... |
| ------------------------------------------------ | Chủ động · 30 Nộ · 15s      |
| Cấp 50 · 6đ    [lock]       [lock]       [lock]  | Hiện tại / Cấp sau          |
|                  |            |             ^    | [preview, area skills only] |
| Cấp 60         [cap]        [cap]         [cap]--+ |                           |
|                              (line: capstone -> | [ Học (1 điểm) ]            |
|                               its target skill) | [Gắn ô 1]  [Gắn ô 2]        |
+--------------------------------------------------+-----------------------------+
(+) learnable   (1)* learned, equipped in slot 1   [lock] locked   [cap] capstone
```
Fault Line's line runs from row 4 up to Earthsplitter in row 1; route it in the column gutter.

## 4. Open questions that need a design decision

1. Is the HUD for watching (idle) or for playing? If watching, Q and rage can shrink further and the stat chips definitely go.
2. Loot with a full Pack: keep drawing every drop, or only a counter? Auto-salvage on full is a gameplay change and is not proposed here.
3. Is the next-goal / quest banner wanted in combat at all? It was added deliberately (`hud/next_goal_model.gd`), so this needs the owner.
4. Boss camera: accept smaller actors for a stable fit, or zoom in and reserve less headroom?
5. Should "Bậc" stay for character rank, with a new word for skill level and item tier?
6. One shared modal shell for all secondary screens now, or only fix Pack and Skill build first?

## Not verified

No runtime test, no 1366x768 / 720p check, no English captures. Motion, timing and flashing cannot be judged from stills. Pixel sizes are read from captures and are approximate.
