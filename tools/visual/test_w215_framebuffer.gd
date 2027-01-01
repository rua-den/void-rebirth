extends "res://tests/scenarios/V101_LOOP_WARRIOR/play_case.gd"
## Proof-only: production main + real mouse events, disposable promoted character.
## Only level / unspent points and checked authored item instances are staged; no UI model or screenshot is faked.
const PACK := preload("res://game/presentation/screens/inventory/pack_popup.gd")
const LANG := preload("res://game/presentation/ui/shared/vietnamese.gd")
const PACK_LAYOUT := preload("res://game/presentation/screens/inventory/pack_slot_layout.gd")
const GEAR_ICON := preload("res://game/presentation/ui/inventory/gear_icon.gd")
const ITEM_NAMES := preload("res://game/presentation/ui/shared/item_names.gd")
const ACTIVES := ["warrior_war_cry", "warrior_rending_slash"]

func test_w215_pack_stash_and_skills_framebuffers() -> void:
	if not _guard():
		return
	var size_text := OS.get_environment("VOID_W215_DIMS")
	var lang := OS.get_environment("VOID_W215_LANG")
	assert_true(size_text in ["1280x720", "1920x1080"])
	assert_true(lang in ["vi", "en"])
	if size_text not in ["1280x720", "1920x1080"] or lang not in ["vi", "en"]:
		return
	var parts := size_text.split("x")
	_view.size = Vector2i(int(parts[0]), int(parts[1]))
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_seed_base(&"warrior")
	if not await _mount():
		return
	await _promote_in_menu(&"warrior")
	await _unmount()
	_edit(func(row: Dictionary) -> void:
		row["level"] = 32
		row["skill_points"] = 2
		row["earned_attribute_points"] = AttributeAllocation.earned_for(32, AttributeAllocation.RANK_1)
		row["unspent_attribute_points"] = row["earned_attribute_points"])
	if not await _mount():
		return
	LANG.apply(1 if lang == "vi" else 0)
	await _settle()
	await _click("MenuInventory")
	var popup := _control("PackPopup")
	assert_not_null(popup)
	if popup == null:
		return
	var view: PACK.View = popup.get_meta("pack_view")
	assert_eq(view.pack_grid.get_child_count(), 50)
	assert_eq(view.slot_buttons.size(), 8)
	_assert_runtime_inventory_ids(view)
	await _shot("01-pack")
	var cell := view.pack_grid.get_child(0) as BaseButton
	assert_not_null(cell)
	if cell == null:
		return
	var item_id := String(cell.name).trim_prefix("Item_")
	assert_true(view.packed.has(item_id))
	await _click(String(cell.name))
	assert_eq(view.card_id, item_id)
	assert_true(view.card_pinned)
	_inspector_geometry(popup, view)
	await _shot("02-pack-pinned")
	await _click("MoreActions")
	await _click("Deposit_" + item_id)
	popup = _control("PackPopup")
	assert_not_null(popup)
	if popup == null:
		return
	view = popup.get_meta("pack_view")
	assert_eq(view.card_id, item_id, "pin follows same real instance")
	assert_true(view.card_pinned and view.stashed.has(item_id) and view.stash_section.visible)
	assert_eq(view.grids[1].get_meta("slots"), 24)
	assert_eq(view.grids[1].get_child_count(), view.stashed.size(), "occupied stash controls plus drawn empty slots")
	assert_eq(view.backdrops[1].slots, 24)
	var stash_ids: Array = []
	for child: Control in view.grids[1].get_children():
		stash_ids.append(String(child.get_meta("item_id", "")))
	stash_ids.sort()
	var projected_ids: Array = view.stashed.keys()
	projected_ids.sort()
	assert_eq(stash_ids, projected_ids, "exact occupied Stash instances")
	assert_eq(stash_ids, _sorted_strings(_game._v101.stash_ids()), "mounted runtime Stash IDs")
	_assert_runtime_inventory_ids(view)
	_inspector_geometry(popup, view)
	await _shot("03-stash-pinned")
	await _escape()
	assert_false(view.card_pinned)
	await _shot("04-stash")
	await _click("PackSkills")
	assert_not_null(_screen())
	if _screen() == null:
		return
	for active: String in ACTIVES:
		await _click("Card_" + active)
		await _click("Upgrade")
		await get_tree().create_timer(0.45).timeout # distinct UI purchase, not a double click
		await _settle()
	assert_eq(_hero_row()["learned_skills"], {"warrior_war_cry": 1, "warrior_rending_slash": 1})
	await _shot("05-skills")
	await _click("EditLoadout")
	await _click("Card_" + ACTIVES[0])
	await _click("SetSlot1")
	await _click("Card_" + ACTIVES[1])
	await _click("SetSlot2")
	assert_eq(_hero_row()["skill_loadout"], [], "draft not yet saved")
	await _shot("06-skill-loadout")
	await _click("ApplyLoadout")
	assert_eq(_hero_row()["skill_loadout"], ACTIVES)
	await _unmount()
	if not await _mount():
		return
	assert_eq(_hero_row()["skill_loadout"], ACTIVES, "order persists through reopen")
	await _unmount()
	var seeded := _seed_full_pack(lang)
	if seeded.is_empty() or not await _mount():
		return
	LANG.apply(1 if lang == "vi" else 0)
	await _settle()
	await _full_pack_frames(seeded)

## A detached save fixture built solely from the same product catalog and ownership
## validator as the mounted route. Use deterministic genuine authored rolls, not UI text.
func _seed_full_pack(lang: String) -> Dictionary:
	var game := _facade()
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag, true)
	assert_not_null(policy, diag.summary())
	if policy == null:
		game.session.dispose()
		return {}
	var catalog := policy.catalog(diag)
	var profile := game._v101.snapshot()
	var owner := V101ItemWireCodec.decode(profile, catalog, diag)
	assert_not_null(owner, diag.summary())
	if owner == null:
		game.session.dispose()
		return {}
	# Pick the longest authored VI name among genuinely equip-eligible gold
	# weapons at the actual level/rank. Both locales use the same template.
	LANG.apply(1)
	var ids: Array = catalog.keys()
	ids.sort()
	var picked: V101ItemTemplate
	var vi_name := ""
	for id: StringName in ids:
		var template: V101ItemTemplate = catalog[id]
		if (template.slot_id != &"weapon" or not template.allowed_quality_ids.has(&"gold")
				or not template.is_eligible(&"warrior", RankRules.RANK_1, 32)):
			continue
		var english := ITEM_NAMES.of(String(id))
		var translated := String(TranslationServer.translate(StringName(english)))
		if translated != english and translated.length() > vi_name.length():
			picked = template
			vi_name = translated
	assert_not_null(picked, "A genuinely localized, eligible gold weapon is required.")
	if picked == null:
		LANG.apply(1 if lang == "vi" else 0)
		game.session.dispose()
		return {}
	var english_name := ITEM_NAMES.of(String(picked.template_id))
	var expected_meta := "Gold · %s" % GEAR_ICON.tier_name(picked.tier)
	var vi_meta := String(TranslationServer.translate(StringName(expected_meta)))
	LANG.apply(1 if lang == "vi" else 0)
	var main: Array[ItemRolledValue] = []
	var affixes: Array[ItemRolledValue] = []
	for rule: ItemRollRule in picked.main_roll_rules:
		if rule.quality_id == &"gold":
			main.append(ItemRolledValue.create(rule.affix_id, rule.stat_id, rule.kind, rule.maximum))
	for rule: ItemRollRule in picked.affix_rules:
		if rule.quality_id == &"gold" and affixes.size() < picked.required_affix_count(&"gold"):
			affixes.append(ItemRolledValue.create(rule.affix_id, rule.stat_id, rule.kind, rule.maximum))
	assert_false(main.is_empty())
	assert_eq(affixes.size(), picked.required_affix_count(&"gold"))
	var target_id := "item_%d" % owner.next_item_counter()
	assert_lt(owner.inventory(HERO).size(), V101ProfileItems.PACK_CAPACITY)
	while owner != null and owner.inventory(HERO).size() < V101ProfileItems.PACK_CAPACITY:
		owner = owner.stage_admit(HERO, picked.template_id, &"gold", main, affixes, diag)
	assert_not_null(owner, diag.summary())
	if owner == null:
		game.session.dispose()
		return {}
	profile.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	profile.characters[String(HERO)].merge(V101ItemWireCodec.encode_location(owner, HERO), true)
	assert_true(diag.is_valid(), diag.summary())
	var saved: SaveResult = game.profile_store.save_snapshot(SaveSnapshot.create(profile))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	game.session.dispose()
	if not saved.succeeded():
		return {}
	var expected_rolls: Array = []
	for rolled: ItemRolledValue in main + affixes:
		expected_rolls.append({"stat": rolled.stat_id, "kind": rolled.kind, "value": rolled.value})
	return {"id": target_id, "template": String(picked.template_id), "english": english_name,
		"localized": vi_name if lang == "vi" else english_name, "vi_name": vi_name,
		"quality": "gold", "tier": picked.tier, "english_meta": expected_meta,
		"vi_meta": vi_meta, "localized_meta": vi_meta if lang == "vi" else expected_meta,
		"roll_count": expected_rolls.size(), "rolls": expected_rolls}


func _save_hashes() -> Dictionary:
	var hashes := {}
	for file: String in DirAccess.get_files_at(DIRECTORY):
		hashes[file] = FileAccess.get_sha256(DIRECTORY.path_join(file))
	return hashes


func _sorted_strings(ids: Array) -> Array:
	var strings: Array = []
	for id: Variant in ids:
		strings.append(String(id))
	strings.sort()
	return strings


func _assert_runtime_inventory_ids(view: PACK.View) -> void:
	var runtime_ids := _sorted_strings(_game._v101.inventory_ids())
	var occupied: Array = []
	for cell: Control in view.pack_grid.get_children():
		var id := String(cell.get_meta("item_id", ""))
		if not id.is_empty():
			occupied.append(id)
	occupied.sort()
	assert_eq(occupied, runtime_ids, "mounted runtime Pack IDs")
	assert_eq(_sorted_strings(view.packed.keys()), runtime_ids, "exact Pack projection IDs")


func _inspector_geometry(popup: Control, view: PACK.View) -> void:
	var card := view.item_card.get_global_rect()
	var root_bounds := popup.get_global_rect().grow(1.0)
	var panel_bounds := view.panel.get_global_rect()
	assert_true(root_bounds.encloses(panel_bounds), "Pack modal stays inside popup")
	assert_true(root_bounds.encloses(card), "Inspector stays inside popup")
	assert_true(panel_bounds.grow(1.0).encloses(card))
	assert_false(card.intersects(view.close_button.get_global_rect()))
	assert_false(card.intersects((popup.find_child("InventoryHeader", true, false) as Control).get_global_rect()))
	assert_true(view.geometry["inspector_docked"], "production 1920x1080 logical canvas")
	assert_almost_eq(card.size.x, 600.0, 1.0)
	assert_true(view.equipment_column.is_visible_in_tree())
	assert_false(card.intersects(view.equipment_column.get_global_rect()))
	var grid := (view.grids[1] if view.stash_section != null and view.stash_section.visible else view.pack_grid) as Control
	var grid_scroll: ScrollContainer = view.stash_scroll if grid != view.pack_grid else view.pack_scroll
	assert_true(grid.is_visible_in_tree())
	var visible_grid := grid.get_global_rect().intersection(grid_scroll.get_global_rect())
	assert_false(card.intersects(visible_grid))
	assert_false(view.compare_scroll.get_global_rect().intersects(view.action_row.get_global_rect()))
	assert_true(card.grow(1.0).encloses(view.action_row.get_global_rect()))


func _full_pack_frames(seeded: Dictionary) -> void:
	var before := _game._v101.snapshot()
	var revision := _game._v101.revision()
	var hashes := _save_hashes()
	assert_eq(_game._v101.inventory_ids().size(), V101ProfileItems.PACK_CAPACITY)
	if not await _click("MenuInventory"):
		return
	var popup := _control("PackPopup")
	assert_not_null(popup)
	if popup == null:
		return
	var view: PACK.View = popup.get_meta("pack_view")
	assert_eq(view.packed.size(), V101ProfileItems.PACK_CAPACITY)
	assert_eq(view.pack_grid.get_child_count(), V101ProfileItems.PACK_CAPACITY)
	assert_eq(view.slot_buttons.size(), 8)
	var expected_ids: Array = view.packed.keys()
	expected_ids.sort()
	var actual_ids: Array = []
	for cell: Control in view.pack_grid.get_children():
		actual_ids.append(String(cell.get_meta("item_id", "")))
		assert_gte(cell.size.x, 48.0)
		assert_gte(cell.size.y, 48.0)
	actual_ids.sort()
	assert_eq(actual_ids, expected_ids)
	_assert_runtime_inventory_ids(view)
	# Reconciliation may legitimately write layout on opening the newly-furnished
	# Pack. Snapshot only after that mount is settled; the following pin/Back is read-only.
	assert_true(FileAccess.file_exists(PACK_LAYOUT.PATH))
	var layout_hash := FileAccess.get_sha256(PACK_LAYOUT.PATH)
	assert_eq(layout_hash.length(), 64)
	await _shot("06a-full-pack")
	var id: String = seeded["id"]
	var cell_name := "Item_" + id
	var source := _control(cell_name)
	assert_not_null(source)
	if source == null:
		return
	assert_true(view.pack_scroll.get_global_rect().encloses(source.get_global_rect()),
		"first added valid instance must be reachable by the actual pointer")
	if not await _click(cell_name):
		return
	popup = _control("PackPopup")
	assert_not_null(popup)
	if popup == null:
		return
	view = popup.get_meta("pack_view")
	assert_true(view.card_pinned)
	assert_eq(view.card_id, id)
	assert_eq(view.current_selection["selected"]["template_id"], seeded["template"])
	assert_eq(view.current_selection["selected"]["quality_id"], seeded["quality"])
	assert_eq(int(view.current_selection["selected"]["tier"]), seeded["tier"])
	assert_eq(view.selected_header.title, seeded["english"])
	assert_eq(view.selected_header.tr(view.selected_header.title), seeded["localized"])
	assert_eq(view.selected_header.title_px, VoidTokens.FONT_ITEM_NAME)
	assert_eq(view.selected_header.caption_px, VoidTokens.FONT_UI_CAPTION)
	assert_eq(view.selected_header.sub_px, VoidTokens.FONT_UI_CAPTION)
	assert_eq(view.selected_header.subtitle, seeded["english_meta"])
	assert_eq(view.selected_header.tr(view.selected_header.subtitle), seeded["localized_meta"])
	assert_gte(view.selected_header.size.y + 1.0, view.selected_header.header_height())
	_inspector_geometry(popup, view)
	var equip := _control("Equip_" + id) as Button
	assert_not_null(equip)
	if equip == null:
		return
	assert_false(equip.disabled)
	assert_gte(equip.size.y, float(VoidTokens.UI_ACTION_MIN_HEIGHT))
	assert_true(view.item_card.get_global_rect().grow(1.0).encloses(equip.get_global_rect()))
	await _shot("06b-full-pack-long-pinned")
	if not await _click("PackShowRolls"):
		return
	assert_true(view.selected_rolls.is_visible_in_tree())
	assert_eq(view.selected_rolls.rows.size(), seeded["roll_count"])
	var selected: Dictionary = view.current_selection["selected"]
	assert_eq(view.selected_rolls.rows, PACK.View._roll_entries(selected))
	assert_eq(view.selected_rolls.rows, seeded["rolls"], "independent authored rule values reach the visible Rolls projection")
	assert_gte(view.selected_rolls.row_px, VoidTokens.FONT_UI_BODY)
	var fixed := view.action_row.get_global_rect()
	var header_fixed := view.selected_header.get_global_rect()
	var scroll := view.compare_scroll
	var bar := scroll.get_v_scroll_bar()
	var initial := scroll.scroll_vertical
	var possible := bar.max_value > bar.page + 1.0
	if possible:
		var point := _view.get_stretch_transform() * scroll.get_global_rect().get_center()
		var wheel := InputEventMouseButton.new()
		wheel.position = point
		wheel.global_position = point
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		_view.push_input(wheel)
		await _settle()
		assert_gt(scroll.scroll_vertical, initial, "real pointer scroll moves authored roll content")
		assert_eq(view.action_row.get_global_rect(), fixed)
		assert_eq(view.selected_header.get_global_rect(), header_fixed)
	_inspector_geometry(popup, view)
	await _shot("06c-full-pack-long-rolls")
	print("W11_FULL_PACK ", JSON.stringify({"id": id, "template": seeded["template"],
		"english": seeded["english"], "vi_name": seeded["vi_name"], "localized": seeded["localized"],
		"roll_count": seeded["roll_count"], "rolls": seeded["rolls"],
		"quality": seeded["quality"], "tier": seeded["tier"],
		"english_meta": seeded["english_meta"], "vi_meta": seeded["vi_meta"],
		"localized_meta": view.selected_header.tr(view.selected_header.subtitle), "layout_sha256": layout_hash,
		"capacity": view.packed.size(),
		"logical": [int(popup.size.x), int(popup.size.y)], "viewport": [_view.size.x, _view.size.y],
		"inspector_width": view.item_card.size.x, "scroll_possible": possible,
		"scroll_from": initial, "scroll_to": scroll.scroll_vertical}))
	if not await _click("CloseItemCard"):
		return
	assert_false(view.card_pinned)
	assert_false(view.item_card.visible)
	assert_eq(_focused(), cell_name)
	await _escape()
	assert_null(_control("PackPopup"))
	assert_eq(_focused(), "MenuInventory")
	assert_eq(_game._v101.snapshot(), before)
	assert_eq(_game._v101.revision(), revision)
	assert_eq(_save_hashes(), hashes)
	assert_eq(FileAccess.get_sha256(PACK_LAYOUT.PATH), layout_hash, "read-only pin/Back keeps reconciled layout bytes")
	print("W11_FULL_PACK_BACK id=", id, " focus=MenuInventory read_only=true layout_sha256=", layout_hash)

func _shot(stage: String) -> void:
	# A headless logic preflight produces zero PNGs, never visual certification.
	if OS.get_environment("VOID_W215_LOGIC_ONLY") == "1":
		print("W215_LOGIC_ONLY ", stage)
		return
	var dir := OS.get_environment("VOID_W215_CAPTURE_DIR")
	var valid_out := dir.is_absolute_path() and DirAccess.dir_exists_absolute(dir)
	assert_true(valid_out)
	assert_ne(DisplayServer.get_name(), "headless", "renderer required")
	if DisplayServer.get_name() == "headless" or not valid_out:
		return
	await _settle(3)
	await RenderingServer.frame_post_draw
	var im := _view.get_texture().get_image()
	assert_not_null(im)
	if im == null:
		return
	assert_eq(im.get_size(), _view.size)
	assert_eq(DisplayServer.window_get_size(), _view.size, "no resize of either physical or output size")
	assert_eq(TranslationServer.get_locale(), OS.get_environment("VOID_W215_LANG"))
	assert_false(im.is_invisible())
	assert_eq(im.save_png(dir.path_join(stage + ".png")), OK)
	print("W215_FRAMEBUFFER ", stage, " ", im.get_size(), " ", TranslationServer.get_locale())
