extends GutTest

const Pack = preload("res://game/presentation/screens/inventory/pack_popup.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
var _commands: Array = []


func _record(quote: Dictionary, operation: StringName) -> void:
	_commands.append([quote, operation])


func test_quote_selection_cancel_confirm_and_protection() -> void:
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await _exercise(size)


func _exercise(size: Vector2i) -> void:
	_commands.clear()
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child_autofree(viewport)
	var item := {"item_instance_id": "item_3", "slot_id": "weapon", "template_id": "w1_starter_wand",
		"quality_id": "silver", "weapon_family": "wand", "tier": 2,
		"main_rolls": [{"stat_id": "magic_atk", "value": 39, "kind": "flat", "affix_id": ""}]}
	var equipped := {"item_instance_id": "item_2", "slot_id": "weapon", "template_id": "w1_starter_sword",
		"quality_id": "bronze", "weapon_family": "sword", "tier": 1,
		"main_rolls": [{"stat_id": "physical_atk", "value": 20, "kind": "flat", "affix_id": ""}]}
	var model := {"app_state": "MENU", "inventory": [item], "equipment": {"weapon": equipped}, "equipment_slots": ["weapon"]}
	var actions := {"equip": func(_id: String): pass, "unequip": func(_slot: StringName): pass,
		"transfer_stash": func(_id: String, _deposit: bool): pass,
		"request_pack_salvage": func(_q: Dictionary, _rect: Rect2): pass, "commit_gear": _record}
	var build := Pack.build(model, true, Widgets.new(), actions)
	var root: Control = build["root"]
	root.theme = load("res://assets/ui/theme/void_theme.tres")
	viewport.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	root.size = Vector2(size)
	var quote := {"id": "item_3", "level": 2, "cap": 8, "locked": false, "reason": "",
		"score": 39, "equipped_score": 20, "wallet_gold": 500, "wallet_cogs": 120, "gold": 450, "cogs": 108,
		"comparison": [{"stat_id": "magic_atk", "kind": "flat", "affix_id": "", "current": 39, "next": 41},
			{"stat_id": "magic_def", "kind": "flat", "affix_id": "", "current": 8, "next": 8, "first_change": 4}]}
	var detail := {"selected": item, "equipped": equipped, "gear_quote": quote, "salvage_quote": {"item_id": "item_3"}}
	build["inspect"].call(detail)
	(root.find_child("Item_item_3", true, false) as Button).pressed.emit()
	await wait_process_frames(2)
	# Primary decision controls and both quoted scores must not require More/hover.
	for name: String in ["ToggleGearLock", "OpenEnhance"]:
		var direct := root.find_child(name, true, false) as Button
		assert_not_null(direct, name)
		if direct != null:
			assert_true(direct.is_visible_in_tree(), name + " visible on pin")
	var score_value := root.find_child("ItemScoreValue", true, false) as Label
	assert_not_null(score_value)
	if score_value != null:
		assert_true(score_value.is_visible_in_tree())
		assert_string_contains(score_value.text, "39")
		var score_area := score_value.get_parent()
		var score_text: Array[String] = []
		for part: Label in score_area.find_children("*", "Label", true, false):
			if part.is_visible_in_tree():
				score_text.append(part.text)
		assert_string_contains(" ".join(score_text), "+19")
	(root.find_child("MoreActions", true, false) as Button).pressed.emit()
	await wait_process_frames(4)
	var bounds := Rect2(Vector2.ZERO, Vector2(size))
	var opener := root.find_child("OpenEnhance", true, false) as Button
	var lock := root.find_child("ToggleGearLock", true, false) as Button
	assert_string_contains(root.find_child("ItemScoreValue", true, false).get_parent().get_child(1).text, "+19")
	assert_string_contains(root.find_child("PackWeaponFamilyChange", true, false).text, "Physical → Magic")
	assert_true(bounds.encloses((build["panel"] as Control).get_global_rect()))
	assert_true(bounds.encloses(opener.get_global_rect()))
	var scroll := root.find_child("ItemComparisonScroll", true, false) as ScrollContainer
	scroll.scroll_vertical = 24
	var prior := scroll.scroll_vertical
	opener.grab_focus()
	opener.pressed.emit()
	await wait_process_frames(2)
	assert_eq(viewport.gui_get_focus_owner().name, &"CancelEnhance")
	assert_string_contains(root.find_child("GearContributions", true, false).text, "+39 → +41")
	assert_string_contains(root.find_child("GearContributions", true, false).text, "Changes at +4")
	assert_string_contains(root.find_child("GearCost_gold", true, false).text, "50 left")
	assert_string_contains(root.find_child("GearCost_cogs", true, false).text, "12 left")
	assert_true(Pack.cancel_preview(root))
	assert_same(viewport.gui_get_focus_owner(), opener)
	assert_eq(scroll.scroll_vertical, prior)
	assert_eq(_commands.size(), 0)
	await wait_process_frames(1)
	opener.pressed.emit()
	var confirm := root.find_child("ConfirmEnhance", true, false) as Button
	confirm.pressed.emit()
	confirm.pressed.emit()
	assert_eq(_commands, [[quote, &"enhance"]])
	await wait_process_frames(1)
	quote.merge({"locked": true, "score": 10, "reason": "Need 16 more cogs", "wallet_cogs": 92}, true)
	build["inspect"].call(detail)
	(root.find_child("MoreActions", true, false) as Button).pressed.emit()
	assert_string_contains(root.find_child("ItemScoreValue", true, false).get_parent().get_child(1).text, "-10")
	assert_string_contains(root.find_child("GearAffordabilityReason", true, false).text, "Need 16 more cogs")
	assert_false(root.find_child("OpenPackSalvage", true, false).visible)
	opener.pressed.emit()
	await wait_process_frames(2)
	assert_true(root.find_child("ConfirmEnhance", true, false).disabled)
	assert_true(Pack.cancel_preview(root))
	lock.pressed.emit()
	assert_eq(_commands.back(), [quote, &"lock"])
	await wait_process_frames(1)
	quote.merge({"id": "item_2", "level": 8, "reason": "Max +8", "score": 20}, true)
	build["inspect"].call({"selected": equipped, "equipped": equipped, "gear_quote": quote})
	(root.find_child("MoreActions", true, false) as Button).pressed.emit()
	opener.pressed.emit()
	await wait_process_frames(2)
	assert_string_contains(root.find_child("GearAffordabilityReason", true, false).text, "Max +8")
	assert_true(root.find_child("ConfirmEnhance", true, false).disabled)
	assert_null(root.find_child("GearCost_gold", true, false))
	assert_true(Pack.cancel_preview(root))
	assert_same(viewport.gui_get_focus_owner(), opener)
	assert_eq(_commands.size(), 2)
	# Native W1.1 showed a positive-score gear summary painting an insufficient
	# funds warning green. The warning must be semantically separate from gain.
	quote.merge({"id": "item_3", "level": 2, "score": 39,
		"reason": "Not enough gold or cogs.", "wallet_gold": 0, "wallet_cogs": 0}, true)
	build["inspect"].call(detail)
	var reason := root.find_child("GearAffordabilityReason", true, false) as Label
	assert_not_null(reason)
	if reason != null:
		assert_true(reason.is_visible_in_tree())
		assert_string_contains(reason.text, "Not enough gold or cogs.")
		var color := reason.get_theme_color(&"font_color")
		assert_gte(color.r, color.g, "A refusal may use warning/neutral color, never gain green.")
