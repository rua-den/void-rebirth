extends GutTest
## W2 menu polish: the menu uses the 1080p canvas (hero stage, gear tiles, world card) without
## pushing any command off screen. Layout only; mockup read models, no real profile.

const Fx = preload("res://tests/unit/V06/ui_fixtures.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const MenuScreen = preload("res://game/presentation/screens/menu/menu_screen.gd")
const Areas = preload("res://game/presentation/screens/world/area_picker.gd")

const CANVAS := Vector2(1920, 1080)

var _log: Array[String] = []


func before_each() -> void:
	ClassPreview.force_live = true


func after_each() -> void:
	ClassPreview.force_live = false


## A new-shape Base profile with attribute points, the tallest character column of the product menu.
func _model() -> Dictionary:
	return Fx.menu_model({
		"v101": true, "class_id": "base", "selected_character_id": "char_1",
		"available_characters": [{"character_id": "char_1", "class_id": "base", "ready": true, "level": 4, "selected": true}],
		"level": 4, "exp": 11, "exp_to_next": 63, "weapon_family": "",
		"equipment": {"helmet": {"item_instance_id": "item_1", "template_id": "w1_cap", "tier": 0, "quality_id": "bronze"}},
		"mastery_by_family": {}, "unspent_attribute_points": 15,
		"attribute_allocations": {&"str": 0, &"agi": 0, &"vit": 0, &"int": 0},
		"stats": {"max_hp": 292, "p_atk": 131, "m_atk": 86, "p_def": 16, "m_def": 11},
	})


func _menu(model: Dictionary, profile_ready: bool = true) -> Control:
	_log.clear()
	var root: Control = Fx.host(CANVAS)
	add_child_autofree(root)
	var content := HBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.get_node("Margin/Column").add_child(content)
	var commands := Fx.commands(_log)
	commands["allocate_attribute"] = func(id: StringName) -> void: _log.append("allocate:" + String(id))
	MenuScreen.build(content, model, profile_ready, false, Widgets.new(), commands)
	await wait_process_frames(4)
	return root


func _rect(root: Control, node_name: String) -> Rect2:
	var node := root.find_child(node_name, true, false) as Control
	assert_not_null(node, node_name)
	return node.get_global_rect() if node != null else Rect2()


func test_columns_are_centred_on_the_canvas() -> void:
	var root: Control = await _menu(_model())
	var columns := root.find_child("MenuColumns", true, false) as Control
	var first := (columns.get_child(0) as Control).get_global_rect()
	var last := (columns.get_child(columns.get_child_count() - 1) as Control).get_global_rect()
	assert_almost_eq(first.position.x, CANVAS.x - last.end.x, 1.0, "equal side margins")
	assert_gte(first.position.x - Widgets.PANEL_BLEED.x, 0.0, "panel plates stay on screen")


func test_hero_stage_and_portrait_use_the_free_height() -> void:
	var root: Control = await _menu(_model())
	var stage := _rect(root, "HeroStage")
	var portrait := _rect(root, "HeroPortrait")
	assert_gte(stage.size.y, 250.0, "the stage takes the free height")
	assert_gte(minf(portrait.size.x, portrait.size.y), 240.0, "a large figure")
	assert_true(stage.grow(1.0).encloses(portrait), "the figure stays inside its stage")
	assert_lte(stage.end.y, _rect(root, "HeroName").position.y + 0.5, "never overlaps the name")


func test_commands_stay_on_screen_and_attributes_need_no_scrolling() -> void:
	var root: Control = await _menu(_model())
	var canvas := Rect2(Vector2.ZERO, CANVAS)
	for button_name: String in ["StartRun", "MenuInventory", "OpenSkillTree"]:
		assert_true(canvas.encloses(_rect(root, button_name)), button_name + " on screen")
	var scroll := _rect(root, "CharacterScroll")
	assert_lte(_rect(root, "Allocate_int").end.y, scroll.end.y + 0.5, "attributes visible without scrolling")


func test_gear_tiles_are_large_and_empty_slots_stay_quiet() -> void:
	var root: Control = await _menu(_model())
	var filled := root.find_child("LoadoutSlot_helmet", true, false) as Control
	var empty := root.find_child("LoadoutSlot_ring", true, false) as Control
	for tile: Control in [filled, empty]:
		assert_gte(tile.size.y, MenuScreen.GEAR_TILE_HEIGHT)
		assert_gte(tile.size.x, 100.0)
	assert_eq(empty.tooltip_text, "Ring: empty")
	var empty_box := empty.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(empty_box.bg_color, VoidTokens.PANEL_DISABLED, "an empty slot does not look filled")


func test_selected_area_card_grows_and_the_locked_one_does_not() -> void:
	var root: Control = await _menu(_model())
	var selected := root.find_child("Area_area_01", true, false) as Button
	var locked := root.find_child("Area_area_02", true, false) as Button
	assert_gte(selected.size.y, MenuScreen.AREA_FEATURE_HEIGHT)
	assert_eq(locked.size.y, Areas.QUIET_CARD_HEIGHT, "unavailable content keeps its quiet size")
	assert_true(locked.disabled)
	var caption_top: float = selected.get_theme_stylebox("normal").content_margin_top
	assert_gt(caption_top, MenuScreen.AREA_FEATURE_HEIGHT - 100.0, "caption sits under the taller art")
	for child: Node in selected.get_children():
		if child is Label and child.name == "AreaTitle":
			assert_lte((child as Control).get_rect().end.y, caption_top, "title stays on the art")
	assert_true(Rect2(Vector2.ZERO, CANVAS).encloses(selected.get_global_rect()))
	for child: Node in selected.get_children():
		if child.get("use_hollow_reach") == true:
			assert_eq((child.get("_crop") as AtlasTexture).region, MenuScreen.AREA_ART_REGION,
				"the taller art shows a matching region of the same master")


func _held_prop(root: Control, owner_name: String) -> Node2D:
	var owner := root.find_child(owner_name, true, false)
	var preview := owner as ClassPreview
	if preview == null:
		for child: Node in owner.get_children():
			if child is ClassPreview:
				preview = child
	return preview.rig.call("body_renderer").call("weapon_node") as Node2D


func test_unarmed_base_shows_no_blade_and_the_level_has_two_digits() -> void:
	var root: Control = await _menu(_model())
	for owner_name: String in ["HeroPortrait", "Select_char_1"]:
		assert_eq(_held_prop(root, owner_name).modulate.a, 0.0, owner_name + " holds nothing")
	assert_false((root.find_child("HeroPortrait", true, false) as ClassPreview).loop_actions)
	var chip_texts: Array[String] = []
	for node: Node in root.find_child("Select_char_1", true, false).find_children("*", "Label", true, false):
		chip_texts.append((node as Label).text)
	assert_has(chip_texts, "LV 04")


func test_armed_base_keeps_its_weapon_visible() -> void:
	var model := _model()
	model["weapon_family"] = "sword"
	model["equipment"] = {"weapon": {"item_instance_id": "item_2", "slot_id": "weapon", "weapon_family": "sword",
		"template_id": String(V101W2TrialWeaponDefinitions.schema2_template_id(&"sword")), "tier": 1, "quality_id": "bronze"}}
	var root: Control = await _menu(model)
	for owner_name: String in ["HeroPortrait", "Select_char_1"]:
		assert_eq(_held_prop(root, owner_name).modulate.a, 1.0, owner_name)


func test_unavailable_profile_keeps_every_enlarged_control_disabled() -> void:
	var root: Control = await _menu(_model(), false)
	for button_name: String in ["StartRun", "MenuInventory", "OpenSkillTree", "Area_area_01", "Select_char_1"]:
		assert_true((root.find_child(button_name, true, false) as Button).disabled, button_name)
	assert_true(Rect2(Vector2.ZERO, CANVAS).encloses(_rect(root, "StartReason")))
	assert_eq(_log, [])


## Three open areas, two of them cleared, with the progress a committed profile carries.
func _area_model() -> Dictionary:
	var model := _model()
	model["area_id"] = "area_03"
	model["areas"] = []
	for row: Array in [["area_01", 30, true], ["area_02", 21, true], ["area_03", 21, false]]:
		model["areas"].append({"area_id": row[0], "display_name": row[0], "unlocked": true, "selectable": true,
			"playable": true, "final_wave": row[1], "cleared": row[2], "lock_reason": "",
			"next_wave": 12, "boss_clears": 2})
	return model


func test_area_badges_and_facts_stay_inside_their_cards() -> void:
	var root: Control = await _menu(_area_model())
	for id: String in ["area_01", "area_02", "area_03"]:
		var card := root.find_child("Area_" + id, true, false) as Button
		for child: Node in card.get_children():
			if child is PanelContainer or child is Label:
				var rect := (child as Control).get_global_rect()
				assert_true(card.get_global_rect().encloses(rect), "%s %s leaves the card: %s" % [id, child.name, rect])
		assert_not_null(card.icon, id + " shows its state as an icon")
		assert_true(Rect2(Vector2.ZERO, CANVAS).encloses(card.get_global_rect()), id + " on screen")


func test_area_facts_come_from_catalog_and_row() -> void:
	var root: Control = await _menu(_area_model())
	var cleared := root.find_child("Area_area_01", true, false).find_child("AreaFacts", false, false) as Label
	assert_eq(cleared.text, "LV 1–10  ·  HOLLOW WARDEN  ·  BOSS CLEARS 2")
	var open := root.find_child("Area_area_03", true, false).find_child("AreaFacts", false, false) as Label
	assert_eq(open.text, "LV 20–30  ·  QUARRY COLOSSUS  ·  NEXT WAVE 12 / 21")
	assert_eq(Areas.facts_text({"area_id": "area_02", "selectable": true}), "LV 10–20  ·  MIRE MATRON",
		"no progress is invented for a row without it")


func test_reserved_slots_take_no_room_and_hold_no_control() -> void:
	var root: Control = await _menu(_model())
	for slot_name: String in ["NextGoalSlot", "BountiesSlot"]:
		var slot := root.find_child(slot_name, true, false) as Control
		assert_false(slot.visible, slot_name)
		assert_eq(slot.get_child_count(), 0, slot_name)


func test_character_column_has_no_gap_under_the_equipment() -> void:
	var root: Control = await _menu(_model())
	var grid := _rect(root, "LoadoutGrid")
	var bar := _rect(root, "MenuExpBar")
	assert_lte(bar.position.y - grid.end.y, 60.0, "only the level line sits between gear and its bar")


func test_hover_and_focus_brighten_a_button_without_moving_it() -> void:
	var root: Control = await _menu(_model())
	var button := root.find_child("OpenSkillTree", true, false) as Button
	var before := button.get_global_rect()
	button.grab_focus()
	await wait_seconds(0.2)
	assert_gt(button.self_modulate.r, 1.0)
	assert_eq(button.get_global_rect(), before)
	button.release_focus()
	await wait_seconds(0.2)
	assert_almost_eq(button.self_modulate.r, 1.0, 0.01)


func test_gear_tiles_of_a_new_profile_share_the_spare_height() -> void:
	var root: Control = await _menu(_model().merged({"unspent_attribute_points": 0}, true))
	var tile := root.find_child("LoadoutSlot_helmet", true, false) as Control
	assert_lte(tile.size.y, MenuScreen.GEAR_TILE_HEIGHT * 2.0, "tiles, not tall slabs: %s" % tile.size)
