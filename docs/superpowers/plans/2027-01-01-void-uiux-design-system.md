# VOID REBIRTH UI/UX Design System Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make existing item decisions, inventory, equipment, merchant, HUD and skill details clearer and visually consistent without redesigning passing screens or changing gameplay.

**Architecture:** Keep Godot's existing presentation projections and command callbacks; share scoped semantic typography/styles and real registered art. Normalize the Pack detail flow first, then reuse the proven contract across existing surfaces; reconcile skill information with Ascension S1–S7.

**Tech Stack:** Project-pinned Godot 4.8 (GL Compatibility), GDScript, GUT, Python bootstrap and actual Godot framebuffer evidence; Figma reference only.

**Spec:** [docs/superpowers/specs/2027-01-01-void-uiux-design-system-design.md](../specs/2027-01-01-void-uiux-design-system-design.md).

## Global Constraints

- Remote audit baseline `a2a01d0325466b28cb1f35ff43ee31c76251f358`. Record exact fresh local main HEAD/status; never overwrite uncommitted owner work. Use isolated task worktrees, one writer per path, verified task commits and independent review before OC integrates into main. Follow the owner's current push authorization; no release/tag/publication or branch deletion from this plan.
- **No change without a concrete defect/criterion or a needed shared-token consistency fix.** Start with R2 P1–P3/G1–G7; preserve already passing behavior. When a baseline passes a criterion, record no change. Board P4/P5/B1–B5 is separate reference maintenance, not a runtime redesign.
- 1920×1080 master, 1280×720 compatibility, EN/VI, existing canvas/stretch, real mouse/keyboard/controller input. New decision roles: title 40, heading 28, body 20, caption ≥18, name 32, score 44, value 28, delta 26, action/stat name 22 logical px; 56-height action (minimum 48), gap 12/pad 20, radii 14/8. Existing 72 skill tiles/44 HUD utilities retained. Use existing palette, white outside focus ring, exact tier/quality roles, no color-only state.
- 50 Pack (10 columns), 24 shared Stash (6×4), eight equipment slots, no new route, action, icon/art creation or art promotion. Preserve all existing gear-score, upgrade/quote/lock/salvage/transfer, currency, save, skill/balance, simulation and reward rules; read-only inspection never saves. No HTML port, guessed skill facts, duplicated combat calculations or invented shop. Figma draft is not runtime proof.
- W0→W1→W2→W3; W1 tasks serialized on `pack_popup.gd`. OC owns `vietnamese.gd` writes via batched string handoffs, and `mvp_main.gd` if integration wiring is unavoidable; skill/HUD owners serialize with S5/S6. W0–W2 use existing accepted projections; W3 follows integrated S5/S6 and before joint S7. Board has a separate writer. Do not claim execution, tests, images or model calls not performed.

## Review Focus

1. Aggregate Score rises but flat/percent stat loses value, or family changes: no false guaranteed upgrade, no mixed units (W1.2).
2. Long Vietnamese name/description in a full Pack at 720p: no clipped text or inaccessible action and no obscured grid/close (W1.1).
3. Locked, sole equippable weapon or pending salvage/refresh: hover/back/transfer cannot silently execute or lose a confirmation (W1.2/W2).
4. Missing exact art; equipped/selected/focused states: honest fallback, no wrong visual or ambiguous color-only state (W1.3).
5. Unlearned/capped/unsupported skill and active cooldown or skill evolution: show real data and no fabricated next rank, no extra cast (W3).

---

## Shared verification recipe

Run from a clean task worktree on Linux; use fresh disposable user/output roots and never the owner's saves. These are repository-pinned commands, not commands already run for this draft. For W0 capture baseline before edits. Keep logs outside committed source.

```bash
set -euo pipefail
python tools/bootstrap/setup.py --engine
engine="$PWD/.tools/godot/Godot_v4.8-stable_linux.x86_64"
run_dir="$(mktemp -d)"
test ! -e override.cfg
printf '[application]\nconfig/custom_user_dir_name="void-rebirth-test-uiux"\n' > override.cfg
export XDG_DATA_HOME="$run_dir/import-home"
"$engine" --headless --editor --import --path .
gut() {
  local suite="$1" work
  work="$(mktemp -d "$run_dir/gut.XXXXXX")"
  XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" \
  VOID_BOOTSTRAP_ISOLATED_USER="$work/data/void-rebirth-test-uiux" \
  timeout 180 "$engine" --headless --path . -s addons/gut/gut_cmdln.gd \
    -gconfig= "-gtest=res://$suite" -gdisable_colors -gexit 2>&1 | tee "$work/run.log"
  grep -q 'All tests passed' "$work/run.log"
  if grep -E '^(SCRIPT ERROR|ERROR):' "$work/run.log"; then return 1; fi
}
```

Red test runs use the identical GUT invocation and require the intended assertion failure, not a parse error. Green runs require nonzero test/assertion counts and no unexpected errors. Before integration also run `python tools/bootstrap/check.py --godot "$engine"` (default suite manifest; use a fresh clean verification worktree without a pre-existing override). CI `.github/workflows/bootstrap.yml` runs four shards using `python tools/bootstrap/shard.py <0..3> 4 <manifest>` then `python tools/bootstrap/check.py --suites <manifest>`. Preserve actual result.json/XML/logs by candidate SHA. For renderer evidence, run the existing proof-only W21.5 route and screenshots as in `.github/workflows/w215-ui-evidence.yml`:

```bash
gut tools/visual/test_w215_gameplay_route.gd
export LIBGL_ALWAYS_SOFTWARE=1
for dims in 1920x1080 1280x720; do
  for lang in en vi; do
    dest="$run_dir/$dims-$lang"; mkdir -p "$dest"
    export XDG_DATA_HOME="$dest/home" XDG_CONFIG_HOME="$dest/config"
    export VOID_BOOTSTRAP_ISOLATED_USER="$XDG_DATA_HOME/void-rebirth-test-uiux"
    export VOID_W215_CAPTURE_DIR="$dest" VOID_W215_DIMS="$dims" VOID_W215_LANG="$lang"
    xvfb-run -a -s '-screen 0 2048x1200x24 +extension GLX' timeout 180 "$engine" \
      --display-driver x11 --rendering-method gl_compatibility --rendering-driver opengl3 \
      --audio-driver Dummy --resolution "$dims" --path . -s addons/gut/gut_cmdln.gd \
      -gconfig= -gtest=res://tools/visual/test_w215_framebuffer.gd -gopacity=0 \
      -gdisable_colors -gexit 2>&1 | tee "$dest/run.log"
    grep -q 'All tests passed' "$dest/run.log"
    if grep -E '^(SCRIPT ERROR|ERROR):' "$dest/run.log"; then exit 1; fi
  done
done
```

Baseline existing output set: 01-pack, 02-pack-pinned, 03-stash-pinned, 04-stash, 05-skills, 06-skill-loadout. Workflow checks true PNG IHDR dimensions and distinct SHA256s; preserve these stages and extend corresponding expected list/trigger paths when adding proof stages below. Verify `W215_ACTUAL_CHAIN` in continuous-route log, actual image visually reviewed at 100%, candidate SHA and per-set hashes. Do not set `VOID_W215_LOGIC_ONLY` for screenshots; native renderer required. Physical Windows iGPU proof remains owner-only and NOT_RUN unless measured. Remove only this worktree's generated override after verification; leave owner files alone.

## W0 — Baseline, scoped design roles and evidence contract (G1)

**Files:** `assets/ui/theme/void_tokens.gd`, `tools/visual/build_theme.gd`, generated `assets/ui/theme/void_theme.tres`, `tests/unit/V06/test_visual_tokens.gd`; reference R2 and Figma. OC assigns a separate evidence-test owner to `tools/visual/test_w215_framebuffer.gd` and workflow.

**Interface:** Add scoped VoidTokens constants `FONT_UI_HEADING=28`, `FONT_UI_BODY=20`, `FONT_UI_CAPTION=18`, `FONT_ITEM_NAME=32`, `FONT_ITEM_SCORE=44`, `FONT_STAT_VALUE=28`, `FONT_STAT_DELTA=26`, `FONT_UI_ACTION=22`, `UI_ACTION_HEIGHT=56`, `UI_ACTION_MIN_HEIGHT=48` (ints). Keep legacy defaults and palette; create needed theme variants via generator, not divergent hand-edits. Do not inflate controls that already pass.

- [ ] Capture baseline with shared recipe; record each failing R2 criterion, its scene/locale/size, current measured rect/font and screenshot. If source/proof changed since audit, use actual baseline.
- [ ] Add `test_scoped_decision_roles_match_design` to visual token tests: assert exact constants above, contrast ≥4.5 for enabled primary/secondary/gain/loss labels on relevant panel, white outer focus ring ≥3 vs stone, legacy theme remains valid. Run `gut tests/unit/V06/test_visual_tokens.gd` red on new roles.
- [ ] Introduce roles; generate theme with `"$engine" --headless --path . -s res://tools/visual/build_theme.gd` (existing generator). Scope adoption to following tasks; no global default type changes without baseline evidence and all inherited screens checked.
- [ ] Run `gut tests/unit/V06/test_visual_tokens.gd`, `gut tests/unit/V06/test_icon_registry.gd`; regenerate twice and verify generated theme is reproducible. Existing tests remain green. Record SHA and commit only relevant files, review.

## W1 — Pack, item and inspector vertical slice

### W1.1 — Decision size and pinned geometry (G2/G4, P1/P2)

**Files:** `game/presentation/screens/inventory/pack_popup.gd`, `inventory_screen.gd`, `tests/unit/V10/test_inventory_screen.gd`, `tests/integration/V101_W2_BASE/test_v101_pack_inspect.gd`.

**Interfaces:** Keep `PackPopup.Layout.compute(viewport: Vector2, with_stash: bool) -> Dictionary` with existing keys; add `inspector_width: float` and `inspector_docked: bool` to its returned dictionary. Preserve `View.activate_item(id: String)`, `focus_item`, `hover_item`, `close_item_card`, `set_tab(tab: StringName, focus_first: bool = true) -> bool`, `focus_anchor(root: Control) -> Dictionary`, existing item/action IDs and comparison scroll. GUT fixture finds `PackPopup`, `PackGrid`, `ItemCard`, `ItemComparisonScroll`, `ItemActions`, `PackClose`.

- [ ] Add `test_pinned_details_dock_without_covering_pack` and `test_long_localized_details_stay_readable_and_actions_fixed` using same real fixture at 1920×1080 and 1280×720. Assert card fits modal, pinned card rect does not intersect PackGrid/header/close, actions outside scroll and reachable, 50 cells with ≥48 logical targets; inspect font roles match W0, keyboard Back returns item and modal Back returns opener; hashes and revision unchanged. For narrow fallback, assert dedicated detail-page Back and restored grid, not overlay. Run inventory + integration tests red on current overlapping/card-size behavior.
- [ ] Reserve right-hand detail area for clicked/pinned item in Layout; target 600 logical width and existing eight-slot equipment/preview compatibility. Use same component; separate body scroll from header/actions. Adjust only affected sizes and geometry. Keep existing hover preview only if non-occluding and not required to decide; keep full Rolls accessible. Preserve `PackPopup.allows_focus` and modal/pin/draft identity. Never rebuild grid on selection.
- [ ] Run `gut tests/unit/V10/test_inventory_screen.gd`, `gut tests/integration/V101_W2_BASE/test_v101_pack_inspect.gd`, `gut tests/unit/V101_LOOP_GEAR/test_pack_gear.gd`. Run framebuffer recipe; review 02-pack-pinned and 03-stash-pinned, extend proof fixture with long VI name/full Pack. Commit scoped changes and request independent review.

### W1.2 — Aligned comparison, real decision and weapon facts (G3/G5, P2/P3)

**Files:** `pack_popup.gd` (internal `View.present(detail: Dictionary)`, `_show_passive`, comparison row builder and action presentation); read `game/presentation/mvp/skills/v101_active_skill_facts.gd`; add tests to existing Pack inspection/gear suites. OC owns localized strings in `game/presentation/ui/shared/vietnamese.gd`.

**Interfaces:** Keep `PackPopup.comparison_rows(selected: Dictionary, equipped: Dictionary) -> Array[Dictionary]`, `PackPopup.is_upgrade(row: Dictionary, equipped: Dictionary) -> bool` and exact runtime inspect/quote callbacks untouched. New visible node names `ItemScoreValue`, `ItemVerdict`, `WeaponKitRows`, `WeaponNormal`, `WeaponActive`, `WeaponPassive`; retain `PackShowChanges`, `PackShowRolls`, `SelectedItemRolls` and `EquippedItemRolls` behavior. Use `V101ActiveSkillFacts.for_family` result, accepted evolution step/projection from existing model, no invented resource field or runtime changes.

- [ ] Add `test_positive_score_with_loss_is_tradeoff_not_upgrade`: same slot, different instance, +gain and -loss; assert runtime is_upgrade false and visible verdict names the actual losing stat. Extend `test_changes_union_keeps_order_duplicates_mixed_kinds_and_authored_zero` to assert aligned visible Equipped/Selected/Delta, same order, exact flat/percent/pp/zero; no caption from raw identifier. Add `test_weapon_kit_visible_without_hover_and_family_change_is_explicit`: actual family switch, normal/active/passive text equals actual projection, known cooldown visible, unknown/unsupported none fabricated. Add `test_pending_confirmation_survives_hover_or_back`: official quote ID unchanged, Cancel does not write, locked/last weapon guard cannot salvage. Run inspection + existing salvage tests red for missing visible presentation.
- [ ] Build one aligned Changes table and separate accessible Rolls mode, header identity/score/score delta, verdict (+ inspect/equipped/empty/trade-off/family-change), signs/arrows/text as well as colors; same exact quotes and IDs. Show weapon rows for actual facts using localized labels, including family/channel change and evolution only if supplied. Make Lock and relevant Enhance visible, existing primary Equip/Swap/Enhance, More for lesser actions, separate Salvage (retain current confirmation policy). Have OC batch translations; no raw English in VI.
- [ ] Run `gut tests/integration/V101_W2_BASE/test_v101_pack_inspect.gd`, `gut tests/integration/V101_W2_BASE/test_v101_pack_salvage.gd`, `gut tests/integration/V101_W2_BASE/test_v101_pack_salvage_ui.gd`, `gut tests/unit/V101_LOOP_GEAR/test_pack_gear.gd`, `gut tests/integration/V101_W2_BASE/test_v101_live_weapon_skill_projection.gd`. Add actual proof stages `07-weapon-tradeoff`, `08-weapon-family`, `09-rolls-long`, `10-locked-worn` to framebuffer fixture/manifest; real seeded instances, real pointer and scroll. Inspect all four locale/size outputs, commit/review.

### W1.3 — Reuse exact icon and item states (G6)

**Files:** `pack_popup.gd`, `game/presentation/ui/inventory/pack_chrome.gd`, `gear_icon.gd`, `tests/unit/V10/test_inventory_screen.gd`, `tests/unit/V06/test_icon_registry.gd`; readonly tier-art tables.

**Interface:** Retain `GearIcon.create(for_entry: GearDisplay.Entry, extent: float, is_ghost: bool = false) -> Control`, `registered_icon_texture() -> Texture2D`, current chrome states and registry `texture(id: String) -> Texture2D`. Only shared visual states/accessibility, no registry additions or art promotion.

- [ ] Add `test_upgrade_and_lock_states_not_color_only`: marker only if is_upgrade, visible sign/shape or label + localized accessible name; equipped/locked/selected/focus distinct; stat chips have visible name/abbreviation + actual value; exact tier/quality and correct semantic icon identity. Verify fallback is family/generic, not different model. Assert old plate-resource reuse, no per-cell reallocation/tick. Run V10 and icon tests red for unidentified states.
- [ ] Improve affected markers/named chips using existing chrome and cached icon helpers. Keep empty drop targets and real controls; no redraw-wide rebuild.
- [ ] Run V10, V06 registry, Pack unit/inspection tests as above; inspect full and selected captures and pointer/key navigation. Commit/review.

## W2 — Equipment, Shared Stash and existing Void Merchant consistency

**Files:** `inventory_screen.gd`, `pack_popup.gd`, `gear_preview.gd` only if necessary, `game/presentation/screens/bounty/bounty_screen.gd` (`_render_merchant(model: Dictionary, board: Dictionary) -> void`), `tests/unit/V10/test_inventory_screen.gd`, `tests/integration/V101_W2_BASE/test_v101_pack_inspect.gd`, `tests/integration/V101_LOOP_BOUNTY/test_merchant.gd`, `test_bounty_screen.gd`. Current merchant service `game/application/composition/v101_merchant.gd` is read-only reference.

- [ ] Prove W1 contract on existing eight equipped slots and menu Shared Stash; add `test_transfer_keeps_exact_selected_identity_and_refusal` to integration tests: 24 stash slots, full stash/Pack reasons, valid transfer pin follows same ID, focus restores for keyboard/controller after backing out, no save on refused or inspection. Existing real merchant test suite covers actual roll, price, full Pack, sold and refresh cancel. Add `test_merchant_offer_uses_item_roles_and_exact_quote`: visible localized identity, tier/quality/actual roll, price and disabled reason; refresh Cancel preserves stock/revision, no new actions. Baseline test before changes; skip any passing screen.
- [ ] Reuse W1 state/detail styles only where necessary, keep gear preview and transfer route; retain `Buy_%d`, `Refresh`, `ConfirmRefresh`, `CancelRefresh`, existing backend offer IDs/revision/token/price. No new merchant route. If absent on local main, mark merchant design-only deferred.
- [ ] Run `gut tests/unit/V10/test_inventory_screen.gd`, `gut tests/integration/V101_W2_BASE/test_v101_pack_inspect.gd`, `gut tests/integration/V101_LOOP_BOUNTY/test_merchant.gd`, `gut tests/integration/V101_LOOP_BOUNTY/test_bounty_screen.gd`, `gut tests/integration/V101_RANK23_SERVICES/test_rank23_services.gd`. Extend proof with `11-stash-full`, `12-merchant-offer`, `13-merchant-refusal-refresh` when real route present; stage real fixture data, inspect explicit reasons and correct focus/input. Run all four renderer sets and review. Commit only defects/consistency fixes backed by evidence.

## W3 — HUD & skill information after Ascension S5/S6 (G1/G7)

**Files:** `game/presentation/hud/hud_style.gd`, `combat_hud.gd`, `skill_tile.gd`, `skill_cluster.gd` as needed; `game/presentation/screens/skill_build/skill_build_model.gd`, `skill_build_screen.gd`, `game/presentation/screens/skill_tree/skill_tree_screen.gd` only if failing criteria. Ascension owner hands off accepted projection, actual skill ID/role map, S5/S6 integration SHA and tests; no parallel writes. Shared localization, theme and board serialized by OC.

**Interfaces:** Preserve `CombatHud.build_status`, `build_controls` and `update`, existing commands/cooldown model and five groups. Preserve `SkillBuildModel.effect_text(skill_id: StringName, rank: int, learned: Dictionary = {}) -> String`. If G7 is not already satisfied by S5/S6, add read-only `static func rank_effects(skill_id: StringName, rank: int, learned: Dictionary = {}) -> Dictionary` with `current_rank: int`, `current: String`, `next_rank: int` (0 when none), `next: String` (empty when none). Reuse _rank_count, _effect_at, _ranked_value and accepted Ascension facts rather than parse translated text. Keep current tooltip compatibility.

- [ ] Add `test_hud_essential_labels_readable_without_new_occlusion` in `tests/unit/V08/test_hud_layout.gd`: retain arena/camera envelopes, skill tile 72, utilities 44, no extra persistent panels, known 12/14 AUTO/key labels become ≥18 only when baseline criterion fails; cooldown/ready/disabled/empty/auto and counts correspond to real model. Add `test_current_next_rank_use_actual_projection` to `tests/unit/V101_LOOP_SKILL_UI/test_skill_build_model.gd` and a visible-table oracle to `tests/unit/V101_LOOP_SKILL_UI/test_skill_build_screen.gd`: unlearned preview labeled, valid current/next values derived from catalog, capped/unsupported no fake rank, learned/cast/resource/gates unchanged; old Apply draft not persisted until action. Run `gut tests/unit/V101_LOOP_SKILL_UI/test_skill_build_model.gd`, `gut tests/unit/V101_LOOP_SKILL_UI/test_skill_build_screen.gd` and HUD tests red only for unmet criteria.
- [ ] Fix evidenced label size/overlap and shared-token inconsistencies; do not rebuild HUD. Use Current | Next rank table for G7 where useful, effect lines 20/hints 18, no needless new panels or rewrites. Integrate accepted Ascension role/identity data. Keep existing 5-cluster watch-first HUD and popup/non-occlusion/cast behavior.
- [ ] Run `gut tests/unit/V08/test_hud_layout.gd`, `gut tests/unit/V08/test_combat_hud.gd`, `gut tests/unit/V08/test_skill_cooldown_model.gd`, `gut tests/unit/V101_W2_SKILLTREE/test_skill_tree_model.gd`, `gut tests/unit/V101_W2_SKILLTREE/test_skill_tree_screen.gd`, `gut tests/unit/V101_LOOP_SKILL_UI/test_skill_build_model.gd`, `gut tests/unit/V101_LOOP_SKILL_UI/test_skill_build_screen.gd`, `gut tests/integration/V101_W10_SKILLS/test_w10_skill_build.gd`, `gut tools/visual/test_w215_gameplay_route.gd`; test the accepted S5/S6 suite too. Add genuine proof `14-hud-ready`, `15-hud-cooldown`, `16-skill-rank-detail`, preserving original skills/loadout stages. Check 1080p and 720p EN/VI frames. Commit/review only actual changes.

## Integrated review and completion (joint S7)

- [ ] Tester and reviewer independently validate each criterion G1–G7 against same candidate SHA and exact visible test/fixture. Evidence matrix records baseline defect, scoped edit or NO_CHANGE (pass), 1920×1080 EN/VI master and 1280×720 EN/VI compatibility, actual input path and test exit/count; report missing proof as NOT_RUN. Ensure no focus escape or unintentional save/transaction, no save/economy/gameplay/skill calculation/art changes and all real route controls preserved.
- [ ] Ensure required tests are present in `tools/bootstrap/suites.json` or existing suite files, update W21.5 framebuffer workflow paths/expected stage validation for modified proof set (same evidence owner; if a stage cannot run because the surface is absent, explicit deferred scope rather than silent green). Run full bootstrap and renderer commands above after S5/S6 integrated; OC checks all CI gates green and no regression.
- [ ] Refresh Figma design only if helpful: approved component variants and 1920×1080 master plus 720p compatibility frames, not whole art-library upload; record Figma QA limitation separately. Board maintenance is separate: one owner checks local WIP and `tools/board/make_board.py`, only then regenerates actual captures/reference per `docs/board/README.md`. Do not hand-edit generated index or claim board status equals playtest.
- [ ] Follow `docs/REVIEW_HANDOFF.md` and repository roles. OC integrates verified commits into main per current owner authorization, not before proof. Report exact base/head, actual model/effort and role, green/red/NOT_RUN, captures/CI link, remaining owner Windows iGPU qualification. No further implementation authorized by a design-only draft itself.
