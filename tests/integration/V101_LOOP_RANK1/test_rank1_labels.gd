extends GutTest
## W3-10 (V101-D57): a Rank I character is named by profession and rank wherever the menu shows a
## class name, and every such label fits its box. Mockup read models only.
## The project draws a 1920x1080 canvas into the window (canvas_items), so a 1280x720 window is
## modelled as that canvas rendered at 1280x720. This is a layout check, not a rendered one.

const Fx = preload("res://tests/unit/V06/ui_fixtures.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const MenuScreen = preload("res://game/presentation/screens/menu/menu_screen.gd")
const Classes = preload("res://game/presentation/screens/classes/class_picker.gd")

const WINDOW := Vector2i(1280, 720)
const CANVAS := Vector2i(1920, 1080)
const LABELS: Dictionary = {"warrior": "WARRIOR · RANK I", "archer": "ARCHER · RANK I",
	"wizard": "WIZARD · RANK I", "brawler": "BRAWLER · RANK I", "assassin": "ASSASSIN · RANK I"}


## The selected character is Rank I. With two, the other one is a Base beside it.
func _model(profession: String, roster_size: int) -> Dictionary:
	var selected := "char_%d" % roster_size
	var roster: Array[Dictionary] = []
	if roster_size == 2:
		roster.append({"character_id": "char_1", "class_id": "base", "ready": true, "level": 4, "selected": false})
	roster.append({"character_id": selected, "class_id": "base", "ready": true, "level": 80, "selected": true,
		"rank_id": "rank_1", "profession": profession})
	return Fx.menu_model({"v101": true, "class_id": "base", "rank_id": "rank_1", "profession": profession,
		"selected_character_id": selected, "available_characters": roster, "level": 80,
		"weapon_family": "", "equipment": {}, "mastery_by_family": {}})


func _menu(model: Dictionary) -> Control:
	var viewport := SubViewport.new()
	viewport.size = WINDOW
	viewport.size_2d_override = CANVAS
	viewport.size_2d_override_stretch = true
	add_child_autofree(viewport)
	var root: Control = Fx.host(Vector2(CANVAS))
	viewport.add_child(root)
	var content := HBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.get_node("Margin/Column").add_child(content)
	MenuScreen.build(content, model, true, false, Widgets.new(), Fx.commands([]))
	await wait_process_frames(4)
	return root


static func _text_width(control: Control, text: String) -> float:
	var font := control.get_theme_font("font")
	var size := control.get_theme_font_size("font_size")
	var widest := 0.0
	for line: String in text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	return widest


## The card's text ends before the level chip and stays inside the card and its column.
func _assert_card_fits(root: Control, id: String) -> void:
	var card := root.find_child("Select_" + id, true, false) as Button
	var box := card.get_theme_stylebox("normal")
	var start := box.content_margin_left
	if card.icon != null:
		start += card.get_theme_constant("icon_max_width") + card.get_theme_constant("h_separation")
	var chip: Control = null
	for child: Node in card.get_children():
		if child is PanelContainer:
			chip = child
	assert_not_null(chip, "level chip")
	var end := card.global_position.x + start + _text_width(card, card.text)
	assert_lte(end, chip.global_position.x, "%s stops before the chip" % card.text)
	var line_height := card.get_theme_font("font").get_height(card.get_theme_font_size("font_size"))
	assert_lte(line_height * card.text.split("\n").size(), card.size.y, card.text + " fits the card height")
	var scroll := root.find_child("CharacterScroll", true, false) as Control
	assert_true(scroll.get_global_rect().grow(0.5).encloses(card.get_global_rect()), card.text + " in its column")
	assert_eq((root.find_child("MenuColumns", true, false).get_child(0) as Control).size.x,
		MenuScreen.CLASS_WIDTH, "the label does not widen the column")


func _assert_label_fits(root: Control, node_name: String) -> void:
	var label := root.find_child(node_name, true, false) as Label
	assert_lte(_text_width(label, label.text), label.size.x, label.text + " fits")
	assert_true(Rect2(Vector2.ZERO, Vector2(CANVAS)).encloses(label.get_global_rect()), label.text + " on screen")


func test_five_professions_have_five_distinct_labels_and_base_is_unchanged() -> void:
	var seen: Dictionary = {}
	for profession: String in LABELS:
		var label := Classes.label_of("base", "rank_1", profession)
		assert_eq(label, LABELS[profession])
		assert_false(label.contains("MAGE"), label)
		seen[label] = true
	assert_eq(seen.size(), 5)
	for rank: String in ["base", ""]:
		assert_eq(Classes.label_of("base", rank, "base"), "BASE")
		assert_eq(Classes.label_of("warrior", rank, ""), "WARRIOR")
		assert_eq(Classes.label_of("mage", rank, ""), "MAGE")


func test_a_lone_rank_one_character_is_named_and_fits() -> void:
	for profession: String in LABELS:
		var root: Control = await _menu(_model(profession, 1))
		var card := root.find_child("Select_char_1", true, false) as Button
		assert_eq(card.text, LABELS[profession])
		assert_eq((root.find_child("HeroSubline", true, false) as Label).text, LABELS[profession] + "  ·  LV 80")
		assert_eq((root.find_child("HeroName", true, false) as Label).text, "Kane", "the name is unchanged")
		_assert_card_fits(root, "char_1")
		_assert_label_fits(root, "HeroSubline")


func test_a_rank_one_character_beside_a_base_one_is_named_and_fits() -> void:
	for profession: String in LABELS:
		var root: Control = await _menu(_model(profession, 2))
		assert_eq((root.find_child("Select_char_1", true, false) as Button).text, "BASE  Character 1")
		assert_eq((root.find_child("Select_char_2", true, false) as Button).text,
			LABELS[profession] + "\nCharacter 2")
		# No supplied name: the heading falls back to the class label, never to BASE or MAGE.
		assert_eq((root.find_child("HeroName", true, false) as Label).text, LABELS[profession])
		for id: String in ["char_1", "char_2"]:
			_assert_card_fits(root, id)
		for node_name: String in ["HeroName", "HeroSubline"]:
			_assert_label_fits(root, node_name)
