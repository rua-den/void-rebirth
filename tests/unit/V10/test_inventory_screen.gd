extends GutTest
## V10: presentation of the pack and equipment panel. Mockup fixtures only.

const InventoryScreen = preload("res://game/presentation/screens/inventory/inventory_screen.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")


func _actions(calls: Array[String]) -> Dictionary:
	return {
		"unequip": func(slot: StringName): calls.append("unequip:" + String(slot)),
		"equip": func(item_id: String): calls.append("equip:" + item_id),
		"discard": func(item_id: String): calls.append("discard:" + item_id),
		"confirm_discard": func(): calls.append("confirm"),
		"cancel_discard": func(): calls.append("cancel"),
	}


func _build(model: Dictionary, ready: bool = true, confirm: int = -1, calls: Array[String] = []) -> Dictionary:
	var built: Dictionary = InventoryScreen.build(model, ready, confirm, Widgets.new(), _actions(calls))
	add_child_autofree(built["panel"])
	return built


func _items(count: int) -> Array:
	var ids: Array[String] = []
	for id: StringName in GearDisplay.known_ids():
		ids.append(String(id))
	var items: Array = []
	for i: int in range(count):
		items.append({"template_id": ids[i % ids.size()], "item_instance_id": "player_warrior#%d" % (i + 1)})
	return items


func _texts(root: Node) -> Array[String]:
	var found: Array[String] = []
	for node: Node in root.find_children("*", "Label", true, false):
		found.append((node as Label).text)
	for node: Node in root.find_children("*", "Button", true, false):
		found.append((node as Button).text)
	return found


func test_no_raw_identifier_is_shown() -> void:
	var model := {"app_state": "RUNNING", "equipment": {"weapon": {"template_id": "iron_falchion"}}, "inventory": _items(9) + [{"template_id": "mystery_relic", "item_instance_id": "x#1"}]}
	var panel: Control = _build(model)["panel"]
	for text: String in _texts(panel):
		assert_false(text.contains("_"), "no raw id in '%s'" % text)
	assert_true(_texts(panel).has("Iron Falchion"))
	assert_true(_texts(panel).has("Mystery Relic"), "unknown template is humanized, not hidden")


func test_equipped_slots_carry_a_marker_and_empty_slots_do_not() -> void:
	var model := {"app_state": "RUNNING", "equipment": {"weapon": {"template_id": "rusted_blade"}}, "inventory": []}
	var panel: Control = _build(model)["panel"]
	assert_eq(panel.find_children("EquippedMarker", "PanelContainer", true, false).size(), 1)
	assert_not_null(panel.find_child("Unequip_weapon", true, false))
	assert_null(panel.find_child("Unequip_armor", true, false))
	assert_true(_texts(panel).has("EMPTY") or _texts(panel).any(func(t: String) -> bool: return t.contains("EMPTY")))


func test_empty_pack_shows_a_placeholder_and_capacity() -> void:
	var panel: Control = _build({"app_state": "MENU", "inventory": []})["panel"]
	assert_not_null(panel.find_child("EmptyPack", true, false))
	assert_eq(((panel.find_child("CapacityChip", true, false) as Control).get_child(0) as Label).text, "0 / 24")


func test_full_pack_warns_and_marks_capacity_as_danger() -> void:
	var panel: Control = _build({"app_state": "MENU", "inventory": _items(24)})["panel"]
	var chip := panel.find_child("CapacityChip", true, false) as Control
	assert_eq(chip.theme_type_variation, &"ChipDanger")
	assert_true(_texts(panel).any(func(t: String) -> bool: return t.begins_with("Pack full")))
	assert_not_null(panel.find_child("Equip_player_warrior#24", true, false))


func test_rejected_loot_message_surfaces_as_a_notice() -> void:
	var panel: Control = _build({"app_state": "RUNNING", "inventory": _items(24), "last_message": "Inventory full; loot lost"})["panel"]
	assert_true(_texts(panel).any(func(t: String) -> bool: return t.contains("last drop was lost")))


func test_commands_are_disabled_and_unfocusable_when_profile_not_ready() -> void:
	var model := {"app_state": "RUNNING", "equipment": {"weapon": {"template_id": "rusted_blade"}}, "inventory": _items(1)}
	var panel: Control = _build(model, false)["panel"]
	for button_name: String in ["Unequip_weapon", "Equip_player_warrior#1", "Discard_player_warrior#1"]:
		var button := panel.find_child(button_name, true, false) as Button
		assert_true(button.disabled, button_name)
		assert_eq(button.focus_mode, Control.FOCUS_NONE, button_name)


func test_confirmation_only_appears_when_a_discard_is_pending() -> void:
	var model := {"app_state": "RUNNING", "inventory": _items(2)}
	assert_null((_build(model)["panel"] as Control).find_child("ConfirmDiscard", true, false))
	var calls: Array[String] = []
	var panel: Control = _build(model, true, 3, calls)["panel"]
	(panel.find_child("ConfirmDiscard", true, false) as Button).pressed.emit()
	(panel.find_child("CancelDiscard", true, false) as Button).pressed.emit()
	assert_eq(calls, ["confirm", "cancel"])


func test_focusing_an_item_updates_the_detail_strip() -> void:
	var model := {"app_state": "RUNNING", "inventory": [
		{"template_id": "rusted_blade", "item_instance_id": "a#1"}, {"template_id": "void_shard", "item_instance_id": "a#2"}]}
	var panel: Control = _build(model)["panel"]
	var detail := panel.find_child("ItemDetail", true, false) as Control
	var heading := detail.get_child(0).get_child(0) as Label
	assert_true(heading.text.begins_with("Rusted Blade"))
	(panel.find_child("Equip_a#2", true, false) as Button).focus_entered.emit()
	assert_true(heading.text.begins_with("Void Shard"))
	assert_string_contains((detail.get_child(0).get_child(1) as Label).text, "void")


func test_scroll_handle_and_panel_name_contract() -> void:
	var built: Dictionary = _build({"app_state": "RUNNING", "inventory": _items(3)})
	assert_eq((built["panel"] as Control).name, &"PackAndEquipment")
	assert_true(built["scroll"] is ScrollContainer)


func test_every_gear_icon_key_draws_without_error() -> void:
	var entries: Array[GearDisplay.Entry] = []
	for id: StringName in GearDisplay.known_ids():
		entries.append(GearDisplay.describe(id))
	for slot: StringName in GearDisplay.SLOTS:
		entries.append(GearDisplay.default_for(slot))
	var keys: Dictionary = {}
	for entry: GearDisplay.Entry in entries:
		keys[entry.icon_key] = true
		var icon: Control = GearIcon.create(entry, 64.0)
		add_child_autofree(icon)
		icon.queue_redraw()
	await wait_process_frames(2)
	assert_eq(keys.size(), 12, "twelve distinct icon keys")
	assert_eq(GearIcon.tier_color(9), GearIcon.TIER_COLORS[3], "tier is clamped")


func test_w2_stat_chips_keep_numeric_labels_and_distinct_semantic_icons() -> void:
	var stats := {"max_hp": 217, "physical_atk": 54, "magic_atk": 17, "physical_def": 26, "magic_def": 13}
	var panel: Control = _build({"v101": true, "w2_playtest": true, "stats": stats})["panel"]
	var row := panel.get_node("StatRow") as HBoxContainer
	assert_eq(row.get_child_count(), 5)
	var expected := {
		"max_hp": ["HP  217", "hp"],
		"physical_atk": ["P ATK  54", "sword"],
		"magic_atk": ["M ATK  17", "staff"],
		"physical_def": ["P DEF  26", "shield_physical"],
		"magic_def": ["M DEF  13", "shield_magic"],
	}
	for stat_id: String in expected:
		var chip := row.get_node("Stat_" + stat_id) as Control
		var label := chip.find_child("Value", true, false) as Label
		var icon := chip.find_child("Icon", true, false) as TextureRect
		assert_eq(label.text, expected[stat_id][0])
		assert_not_null(icon.texture, stat_id)
		if icon.texture != null:
			assert_eq(icon.texture.resource_path.get_file(), "icon_%s.svg" % expected[stat_id][1])
		assert_gte(icon.custom_minimum_size.x, 22.0)
		assert_eq(icon.focus_mode, Control.FOCUS_NONE)


func test_w2_combat_stat_strip_preserves_item_height_in_the_pack() -> void:
	var stats := {"max_hp": 1850, "physical_atk": 420, "magic_atk": 375, "physical_def": 113, "magic_def": 90}
	var panel: Control = _build({"app_state": "RUNNING", "v101": true, "w2_playtest": true, "stats": stats})["panel"]
	panel.theme = preload("res://assets/ui/theme/void_theme.tres")
	var row := panel.get_node("StatRow") as HBoxContainer
	assert_eq(row.get_child_count(), 5)
	assert_lte(row.get_combined_minimum_size().y, 28.0, "Do not push item actions down with a second stats line.")
	assert_lte(row.get_combined_minimum_size().x, 500.0, "Keep the stat strip inside the Pack column.")
	var physical := row.get_node("Stat_physical_atk") as Control
	var label := physical.find_child("Value", true, false) as Label
	var icon := physical.find_child("Icon", true, false) as TextureRect
	assert_eq(label.text, "P ATK 420")
	assert_not_null(icon.texture)
	assert_gte(icon.custom_minimum_size.x, 19.0)
