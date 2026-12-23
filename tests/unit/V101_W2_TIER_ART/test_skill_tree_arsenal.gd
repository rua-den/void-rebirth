extends GutTest
## The read-only Rank I preview lists each profession's three families with locked Tier II/III icons.

const Screen = preload("res://game/presentation/screens/skill_tree/skill_tree_screen.gd")
const Model = preload("res://game/presentation/screens/skill_tree/skill_tree_model.gd")
const TierArt = preload("res://game/presentation/characters/gear/v101_tier_art.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")

const FAMILIES := {&"warrior": [&"sword", &"saber", &"hammer"], &"archer": [&"slingshot", &"bow", &"crossbow"],
	&"wizard": [&"wand", &"rod", &"spellbook"], &"brawler": [&"gloves", &"knuckle_dusters", &"claws"],
	&"assassin": [&"dagger", &"curved_sword", &"dual_blades"]}

var _view: SubViewport


func after_each() -> void:
	if is_instance_valid(_view):
		_view.free()
	_view = null


func _open(size: Vector2i) -> CanvasLayer:
	_view = SubViewport.new()
	_view.size = size
	_view.disable_3d = true
	add_child(_view)
	var button := Button.new()
	_view.add_child(button)
	var layer := Screen.open(button, {"v101": true, "class_id": "base", "level": 12, "weapon_family": "sword"}, Widgets.new())
	await wait_frames(3)
	return layer


func test_model_lists_three_locked_families_without_numbers() -> void:
	for row: Dictionary in Model.project({})["professions"]:
		var names: Array = row["arsenal"].map(func(entry: Dictionary) -> StringName: return entry["family"])
		assert_eq(names, FAMILIES[row["id"]], String(row["id"]))
		for entry: Dictionary in row["arsenal"]:
			assert_eq(entry["tiers"].size(), 2)
			for tier: Dictionary in entry["tiers"]:
				assert_eq(tier["state"], Model.State.LOCKED)
				assert_false(RegEx.create_from_string("[0-9]").search(tier["title"]) != null, tier["title"])


func test_every_profession_shows_its_real_icons_inside_the_screen() -> void:
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var layer := await _open(size)
		var bounds := Rect2(Vector2.ZERO, Vector2(size))
		for profession: StringName in FAMILIES:
			(layer.find_child("Tab_%s" % profession, true, false) as Button).pressed.emit()
			await wait_frames(2)
			for family: StringName in FAMILIES[profession]:
				for tier: int in [2, 3]:
					var button := layer.find_child("Node_arm_%s_%d" % [family, tier], true, false) as Button
					assert_not_null(button, "%s %d" % [family, tier])
					assert_same(button.icon, TierArt.icon(TierArt.weapon(TierArt.weapon_id(family, tier))))
					assert_eq(button.focus_mode, Control.FOCUS_ALL)
					assert_string_contains(button.tooltip_text, "Coming in Rank I")
					assert_true(bounds.encloses(button.get_global_rect()), "%s at %s" % [button.name, size])
			var canvas := layer.find_child("TreeCanvas", true, false) as Control
			var area := Rect2(Vector2.ZERO, canvas.size)
			for node: Node in canvas.get_children():
				assert_true(area.encloses(Rect2((node as Control).position, (node as Control).size)),
					"%s %s at %s" % [profession, node.name, size])
		_view.free()
		_view = null


func test_keyboard_focus_shows_the_locked_weapon_in_the_detail_pane() -> void:
	var layer := await _open(Vector2i(1280, 720))
	var button := layer.find_child("Node_arm_saber_3", true, false) as Button
	button.grab_focus()
	await wait_frames(2)
	assert_true(button.has_focus())
	var block := layer.find_child("NodeBlock", true, false)
	var text := ""
	for label: Node in block.find_children("*", "Label", true, false):
		text += (label as Label).text + "|"
	assert_string_contains(text, "Saber · Tier III")
	assert_string_contains(text, "LOCKED")
	assert_string_contains(text, "Coming in Rank I")
