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
	await _unmount()
	var cases := _seed_decision_cases()
	if cases.is_empty() or not await _mount():
		return
	LANG.apply(1 if lang == "vi" else 0)
	await _settle()
	await _decision_frames(cases)
	await _unmount()
	_wipe()
	_seed_base(&"warrior")
	if not _seed_merchant() or not await _mount():
		return
	LANG.apply(1 if lang == "vi" else 0)
	await _settle()
	await _merchant_frames()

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
		expected_rolls.append({"stat": rolled.stat_id, "kind": rolled.kind, "value": rolled.value, "affix_id": rolled.affix_id})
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
		await _settle(1)
		var release := wheel.duplicate() as InputEventMouseButton
		release.pressed = false
		_view.push_input(release)
		await _settle()
		# Complete the wheel gesture and allow the scroll/focus layout to settle
		# before genuine pointer Back; the headless route otherwise races this click.
		await get_tree().create_timer(0.45).timeout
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
	if stage in ["02-pack-pinned", "03-stash-pinned", "06b-full-pack-long-pinned", "06c-full-pack-long-rolls",
			"07-weapon-tradeoff", "08-weapon-family", "09-rolls-long", "10-locked-worn", "11-stash-full"]:
		var view: PACK.View = _control("PackPopup").get_meta("pack_view")
		var score := view.score_value
		assert_true(score.is_visible_in_tree())
		assert_eq(score.get_line_count(), 1)
		var required := score.get_theme_font("font").get_string_size(score.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			score.get_theme_font_size("font_size")).x
		assert_eq(score.get_theme_font_size("font_size"), VoidTokens.FONT_ITEM_SCORE)
		assert_gte(score.size.x + 0.5, required)
		assert_false(score.get_global_rect().intersects(view.score_delta.get_global_rect()))
		for header: PACK.RollColumn in [view.selected_header, view.equipped_header]:
			for word: String in String(header.tr(header.title)).split(" ", false):
				assert_gte(header._header_room() + 0.5,
					header.get_theme_font("font", "Label").get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, header.title_px).x)
		print("W12_SCORE_GEOMETRY ", JSON.stringify({"stage": stage, "lines": score.get_line_count(),
			"width": score.size.x, "required": required, "font": score.get_theme_font_size("font_size"),
			"nonoverlap": not score.get_global_rect().intersects(view.score_delta.get_global_rect())}))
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

## All variants use existing template rules, validated by item creation and the owner graph.
func _variant(template: V101ItemTemplate, quality: StringName, offset: int, high: bool) -> Dictionary:
	var main: Array[ItemRolledValue] = []
	var affixes: Array[ItemRolledValue] = []
	var legal: Array[ItemRollRule] = []
	for rule: ItemRollRule in template.main_roll_rules:
		if rule.quality_id == quality:
			main.append(ItemRolledValue.create(rule.affix_id, rule.stat_id, rule.kind,
				rule.maximum if high else rule.minimum))
	for rule: ItemRollRule in template.affix_rules:
		if rule.quality_id == quality:
			legal.append(rule)
	for i: int in template.required_affix_count(quality):
		var rule := legal[(i + offset) % legal.size()]
		affixes.append(ItemRolledValue.create(rule.affix_id, rule.stat_id, rule.kind,
			rule.maximum if high else rule.minimum))
	var diag := ValidationResult.new()
	var item := V101ItemInstance.create(&"proof_item", template, quality, template.roll_schema_version,
		main, affixes, diag)
	if item == null:
		return {}
	var totals := {}
	for roll: ItemRolledValue in main + affixes:
		var key := "%s|%s" % [roll.stat_id, roll.kind]
		totals[key] = int(totals.get(key, 0)) + roll.value
	return {"template": template.template_id, "family": template.weapon_family_id,
		"quality": quality, "main": main, "affixes": affixes, "score": item.score(), "totals": totals}


func _loss(left: Dictionary, right: Dictionary) -> bool:
	for key: String in right.totals:
		if int(left.totals.get(key, 0)) < int(right.totals[key]):
			return true
	return false


func _admit(owner: V101ProfileItems, row: Dictionary, diag: ValidationResult) -> V101ProfileItems:
	return owner.stage_admit(HERO, row.template, row.quality, row.main, row.affixes, diag)


func _seed_decision_cases() -> Dictionary:
	var game := _facade()
	var diag := ValidationResult.new()
	var catalog: Dictionary = game._v101._catalog
	var profile := game._v101.snapshot()
	var owner := V101ItemWireCodec.decode(profile, catalog, diag)
	var variants: Array[Dictionary] = []
	var other: Dictionary = {}
	var ids: Array = catalog.keys()
	ids.sort()
	for id: StringName in ids:
		var template: V101ItemTemplate = catalog[id]
		if template.slot_id != &"weapon" or not template.is_eligible(&"warrior", RankRules.RANK_1, 32):
			continue
		for quality: StringName in template.allowed_quality_ids:
			for offset: int in maxi(1, template.affix_rules.size()):
				for high: bool in [false, true]:
					var row := _variant(template, quality, offset, high)
					if row.is_empty():
						continue
					if template.weapon_family_id == &"sword":
						variants.append(row)
					elif other.is_empty():
						other = row
	var worn: Dictionary = {}
	var trade: Dictionary = {}
	var upgrade: Dictionary = {}
	var long_roll: Dictionary = {}
	for variant: Dictionary in variants:
		if long_roll.is_empty() or variant.affixes.size() > long_roll.affixes.size():
			long_roll = variant
	assert_true(long_roll.affixes.size() >= 2)
	for left: Dictionary in variants:
		for right: Dictionary in variants:
			if left.score <= right.score or not _loss(left, right):
				continue
			for better: Dictionary in variants:
				if better.score > right.score and not _loss(better, right):
					# Dominance requires every worn key and no new negative contribution.
					if better.totals.keys().any(func(key: String) -> bool:
						return int(better.totals[key]) < int(right.totals.get(key, 0))):
						continue
					worn = right
					trade = left
					upgrade = better
					break
			if not worn.is_empty():
				break
		if not worn.is_empty():
			break
	assert_false(worn.is_empty(), "authored score-positive trade-off plus strict upgrade required")
	assert_false(other.is_empty(), "authored eligible alternate warrior family")
	if worn.is_empty() or other.is_empty() or owner == null:
		game.session.dispose()
		return {}
	while owner.shared_stash().size() < V101ProfileItems.SHARED_STASH_CAPACITY:
		owner = owner.stage_transfer(HERO, owner.inventory(HERO)[0], true, true, diag)
		if owner == null:
			fail_test(diag.summary())
			game.session.dispose()
			return {}
	var result := {}
	for entry: Array in [["worn", worn], ["trade", trade], ["family", other], ["upgrade", upgrade], ["long", long_roll]]:
		var instance := StringName("item_%d" % owner.next_item_counter())
		owner = _admit(owner, entry[1], diag)
		assert_not_null(owner, diag.summary())
		if owner == null:
			game.session.dispose()
			return {}
		result[entry[0]] = String(instance)
		if entry[0] == "worn":
			owner = owner.stage_equip(HERO, instance, &"warrior", RankRules.RANK_1, 32, true, diag)
			if owner != null:
				owner = owner.stage_gear(HERO, instance, &"lock", diag)
		elif entry[0] == "upgrade":
			owner = owner.stage_gear(HERO, instance, &"lock", diag)
		if owner == null:
			fail_test(diag.summary())
			game.session.dispose()
			return {}
	while owner.inventory(HERO).size() < V101ProfileItems.PACK_CAPACITY:
		owner = _admit(owner, trade, diag)
		if owner == null:
			fail_test(diag.summary())
			game.session.dispose()
			return {}
	profile.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	profile.characters[String(HERO)].merge(V101ItemWireCodec.encode_location(owner, HERO), true)
	assert_true(diag.is_valid(), diag.summary())
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(profile))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	game.session.dispose()
	return result if saved.succeeded() else {}


func _painted(node: Control) -> String:
	var lines := PackedStringArray()
	if node is Label or node is Button:
		lines.append(node.tr(node.text))
	for part: Node in node.find_children("*", "Control", true, false):
		if (part is Label or part is Button) and part.is_visible_in_tree():
			lines.append(part.tr(part.text))
	return "\n".join(lines)


func _open_exact(id: String, prefix: String = "Item_") -> PACK.View:
	var root := _control("PackPopup")
	var view: PACK.View = root.get_meta("pack_view")
	var cell := _control(prefix + id)
	assert_not_null(cell)
	if cell == null:
		return null
	var scroll := view.stash_scroll if prefix == "StashItem_" else view.pack_scroll
	scroll.ensure_control_visible(cell)
	await _settle()
	if not await _click(prefix + id):
		return null
	assert_eq(view.card_id, id)
	assert_true(view.card_pinned)
	_inspector_geometry(root, view)
	return view


func _decision_frames(cases: Dictionary) -> void:
	if not await _click("MenuInventory"):
		return
	var before := _game._v101.snapshot()
	var revision := _game._v101.revision()
	var hashes := _save_hashes()
	var receipt := {"ids": cases}
	var view := await _open_exact(cases.trade)
	if view == null:
		return
	var quote := _game._v101.gear_quote(StringName(cases.trade))
	var selected: Dictionary = view.current_selection.selected
	var worn: Dictionary = view.current_selection.equipped
	var rows := PACK.comparison_rows(selected, worn)
	assert_gt(quote.score, quote.equipped_score)
	assert_true(rows.any(func(r: Dictionary) -> bool: return int(r.delta) < 0))
	assert_false(PACK.is_upgrade(selected, worn))
	assert_string_contains(_painted(_control("ItemVerdict")), view.popup.tr("Trade-off"))
	assert_string_contains(_painted(_control("ItemScoreValue")), str(quote.score))
	assert_true(view.changes.is_visible_in_tree())
	receipt["trade"] = {"score": quote.score, "worn_score": quote.equipped_score, "rows": rows}
	var first := view.changes.get_child(0) as Control
	var loss_index := 0
	for i: int in rows.size():
		if int(rows[i].delta) < 0:
			loss_index = i
			break
	var loss := view.changes.get_child(loss_index) as Control
	var compare := view.compare_scroll
	assert_true(compare.get_global_rect().grow(1.0).encloses(first.get_global_rect()), "Full first row visible on actual design canvas")
	var scroll_start := compare.scroll_vertical
	var point := _view.get_stretch_transform() * compare.get_global_rect().get_center()
	for attempt: int in 12:
		if compare.get_global_rect().grow(1.0).encloses(loss.get_global_rect()):
			break
		var wheel := InputEventMouseButton.new()
		wheel.position = point
		wheel.global_position = point
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		_view.push_input(wheel)
		await _settle(1)
		var release := wheel.duplicate() as InputEventMouseButton
		release.pressed = false
		_view.push_input(release)
		await _settle(2)
	assert_true(compare.get_global_rect().grow(1.0).encloses(loss.get_global_rect()), "Actual loss row is entirely visible before the screenshot")
	print("W12_LOSS_GEOMETRY ", JSON.stringify({"first_initial": true, "loss_visible": true,
		"scroll_from": scroll_start, "scroll_to": compare.scroll_vertical}))
	await _shot("07-weapon-tradeoff")
	await get_tree().create_timer(0.45).timeout
	await _click("MoreActions")
	await _click("OpenEnhance")
	assert_string_contains(_painted(_control("GearCost_gold")), str(quote.gold))
	assert_string_contains(_painted(_control("GearCost_cogs")), str(quote.cogs))
	await _click("CancelEnhance")
	assert_null(_control("GearPreview"))
	await _click("CloseItemCard")
	view = await _open_exact(cases.family)
	if view == null:
		return
	assert_ne(view.current_selection.selected.weapon_family, view.current_selection.equipped.weapon_family)
	assert_not_null(_control("PackWeaponFamilyChange"))
	for role: String in ["Normal", "Active", "Passive"]:
		assert_false(_painted(_control("Weapon" + role)).strip_edges().is_empty())
	receipt["family"] = {"from": view.current_selection.equipped.weapon_family,
		"to": view.current_selection.selected.weapon_family}
	await _shot("08-weapon-family")
	await _click("CloseItemCard")
	view = await _open_exact(cases.long)
	if view == null:
		return
	await _click("PackShowRolls")
	assert_eq(view.selected_rolls.rows, PACK.View._roll_entries(view.current_selection.selected))
	assert_gte(view.selected_rolls.row_px, VoidTokens.FONT_UI_BODY)
	assert_true(view.selected_rolls.rows.size() >= 1)
	receipt["rolls"] = view.selected_rolls.rows
	await _shot("09-rolls-long")
	await _click("CloseItemCard")
	view = await _open_exact(cases.upgrade)
	if view == null:
		return
	var lock_cell := view.cells[cases.upgrade] as PACK.CellButton
	assert_not_null(lock_cell.get_node_or_null("Lock_" + cases.upgrade))
	assert_not_null(lock_cell.get_node_or_null("Upgrade_" + cases.upgrade))
	assert_gte(lock_cell.icon_node.size.x, 40.0)
	assert_true(view.card_pinned)
	assert_string_contains(lock_cell.accessibility_name + " " + lock_cell.accessibility_description, view.popup.tr("Locked"))
	await _click("CloseItemCard")
	await _click("Slot_weapon")
	assert_eq(view.current_selection.selected.item_instance_id, cases.worn)
	assert_eq(view.current_selection.equipped.item_instance_id, cases.worn)
	assert_string_contains(_painted(_control("ItemVerdict")), view.popup.tr("ALREADY EQUIPPED"))
	var strip := _control("StatRow")
	assert_not_null(strip)
	assert_false(String(strip.call("chip_caption", 0)).is_empty())
	receipt["locked"] = true
	receipt["worn"] = true
	await _shot("10-locked-worn")
	# Exercise actual dock reflow at the two approved near-min logical widths, then
	# restore 1920x1080 before any remaining standard-size captures.
	var near: Array = []
	for logical: Vector2i in [Vector2i(1840, 1035), Vector2i(1824, 1026)]:
		_view.size_2d_override = logical
		await _settle(5)
		var current: PACK.View = _control("PackPopup").get_meta("pack_view")
		var target := current.cells[cases.upgrade] as PACK.CellButton
		assert_gte(target.icon_node.size.x, 40.0)
		var cue := target.get_node_or_null("Upgrade_" + cases.upgrade) as Control
		assert_not_null(cue)
		if cue == null:
			return
		assert_true(cue.is_visible_in_tree())
		near.append({"logical": [logical.x, logical.y], "cell": target.size.x, "icon": target.icon_node.size.x})
	_view.size_2d_override = DESIGN
	await _settle(5)
	receipt["near_min"] = near
	await _click("CloseItemCard")
	view = await _open_exact(cases.trade)
	if view == null:
		return
	await _click("MoreActions")
	var refusal := _control("Deposit_" + cases.trade) as Button
	assert_not_null(refusal)
	if refusal == null:
		return
	assert_true(refusal.disabled)
	assert_not_null(_control("SharedStashFullHint"))
	assert_eq(_game._v101.inventory_ids().size(), 50)
	assert_eq(_game._v101.stash_ids().size(), 24)
	assert_false(_game.transfer_stash(StringName(cases.trade), true, revision).accepted)
	await _shot("11-stash-full")
	await _click("CloseItemCard")
	await _click("StashTab")
	var stash_id := String(_game._v101.stash_ids()[0])
	view = await _open_exact(stash_id, "StashItem_")
	if view == null:
		return
	await _click("MoreActions")
	var take := _control("Withdraw_" + stash_id) as Button
	assert_not_null(take)
	if take == null:
		return
	assert_true(take.disabled)
	assert_false(_game.transfer_stash(StringName(stash_id), false, revision).accepted)
	await _click("CloseItemCard")
	await _escape()
	assert_eq(_focused(), "MenuInventory")
	assert_eq(_game._v101.snapshot(), before)
	assert_eq(_game._v101.revision(), revision)
	assert_eq(_save_hashes(), hashes)
	receipt["stash"] = 24
	receipt["pack"] = 50
	receipt["read_only"] = true
	print("W12_W2_DECISIONS ", JSON.stringify(receipt))


func _seed_merchant() -> bool:
	var game := _facade()
	var profile := game._v101.snapshot()
	var row: Dictionary = profile.characters[String(HERO)]
	row.world_progress.areas.area_01 = {"next_wave": 30, "cleared": true, "boss_clears": 1}
	row.world_progress.areas.area_02 = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	row.world_progress.area_unlocks = ["area_01", "area_02", "area_03"]
	row.world_progress.foundation_complete = true
	row.wallet.gold = "55"
	var catalog := game._v101._catalog
	var found := false
	for seed: int in range(1, 65):
		row.run_seed = seed
		row.economy.merchant = V101ProfileRuntime.Merchant.initial()
		V101ProfileRuntime.Merchant.ensure(row, HERO, catalog)
		for offer: Dictionary in row.economy.merchant.offers:
			var template: V101ItemTemplate = catalog.get(StringName(offer.get("template_id", "")))
			if template != null and template.slot_id == &"weapon" and template.weapon_family_id == &"gloves":
				found = true
		if found:
			break
	assert_true(found, "real generated weapon gloves fixture required")
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(profile))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	game.session.dispose()
	return found and saved.succeeded()


func _merchant_frames() -> void:
	if not await _click("OpenBounties") or not await _click("Tab_merchant"):
		return
	var model := _game.get_read_model()
	var shop: Dictionary = model.merchant
	var before := _game._v101.snapshot()
	var revision := _game._v101.revision()
	var hashes := _save_hashes()
	var facts: Array = []
	var weapon_gloves := false
	for slot: int in [0, 1, 3]:
		var offer: Dictionary = shop.offers[slot]
		var card := _control("Stock_%d" % slot)
		assert_not_null(card)
		if card == null:
			return
		var template: V101ItemTemplate = _game._v101._catalog[StringName(offer.template_id)]
		var icon := card.find_child("ItemIcon", true, false) as Control
		var buy := card.find_child("Buy_%d" % slot, true, false) as Button
		assert_not_null(icon)
		if icon == null or buy == null:
			return
		var expect := PACK.View._typed_look({"template_id": offer.template_id,
			"tier": offer.tier, "quality_id": offer.quality}, String(template.slot_id))
		var reference := GEAR_ICON.create(expect, 56.0)
		assert_same(icon.call("registered_icon_texture"), reference.call("registered_icon_texture"))
		assert_eq(icon.get("entry").slot, template.slot_id)
		reference.free()
		assert_gte(icon.size.x, 40.0)
		assert_gte(buy.size.y, float(VoidTokens.UI_ACTION_MIN_HEIGHT))
		assert_false(icon.get_global_rect().intersects(buy.get_global_rect()))
		var painted := _painted(card).to_lower()
		assert_string_contains(painted, card.tr("Tier %d" % offer.tier).to_lower())
		assert_string_contains(painted, card.tr(ITEM_NAMES.of(offer.template_id)).to_lower())
		assert_string_contains(painted, card.tr(String(offer.quality).capitalize()).to_lower())
		assert_string_contains(painted, str(offer.price))
		assert_eq(buy.disabled, not String(offer.reason).is_empty())
		if buy.disabled:
			assert_string_contains(painted, card.tr(String(offer.reason).to_upper()).to_lower())
		for roll: Dictionary in offer.main + offer.affixes:
			assert_string_contains(painted, card.tr(PACK.View._stat_name(roll.stat_id)).to_lower())
			assert_string_contains(painted, PACK.View._stat_amount(roll.stat_id, roll.kind, roll.value).to_lower())
		if template.weapon_family_id == &"gloves":
			weapon_gloves = true
		facts.append({"template": offer.template_id, "tier": offer.tier, "quality": offer.quality,
			"price": offer.price, "rolls": offer.main + offer.affixes, "reason": offer.reason})
	assert_true(weapon_gloves)
	await _shot("12-merchant-offer")
	await _click("Refresh")
	assert_eq(_focused(), "CancelRefresh")
	await _shot("13-merchant-refusal-refresh")
	await _click("CancelRefresh")
	assert_eq(_focused(), "Refresh")
	assert_eq(_game.get_read_model().merchant, shop)
	assert_eq(_game._v101.snapshot(), before)
	assert_eq(_game._v101.revision(), revision)
	assert_eq(_save_hashes(), hashes)
	await _click("CloseBounties")
	assert_eq(_focused(), "OpenBounties")
	print("W2_MERCHANT ", JSON.stringify({"offers": facts, "weapon_gloves": weapon_gloves,
		"serial": shop.serial, "read_only": true, "cancel_focus": "Refresh"}))
