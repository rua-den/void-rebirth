extends GutTest
## M2.1 roster presentation from a hand-built model: empty slots, limits and both languages.

const Picker = preload("res://game/presentation/screens/classes/class_picker.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Language = preload("res://game/presentation/ui/shared/vietnamese.gd")

var _created := 0


func after_each() -> void:
	Language.apply(0)
	_created = 0


func _model(used: int, limit: int = 5) -> Dictionary:
	var rows: Array[Dictionary] = []
	for slot: int in range(1, used + 1):
		rows.append({"character_id": "char_%d" % slot, "class_id": "base", "ready": true,
			"level": 1, "selected": slot == 1})
	return {"v101": true, "available_characters": rows, "selected_character_id": "char_1",
		"roster_slot_limit": limit, "roster_used": used}


func _build(model: Dictionary, ready: bool = true, creatable: bool = true) -> VBoxContainer:
	var panel := VBoxContainer.new()
	add_child_autofree(panel)
	var create := (func() -> void: _created += 1) if creatable else Callable()
	Picker.add_choices(panel, model, ready, Widgets.new(), func(_id: StringName) -> void: pass, create)
	return panel


func _slots(panel: Node) -> Array:
	return panel.find_children("CreateSlot_*", "Button", true, false).map(
		func(node: Node) -> String: return String(node.name))


func test_every_unused_slot_is_offered_immediately_and_creates_only_when_pressed() -> void:
	var panel := _build(_model(2))
	assert_eq(_slots(panel), ["CreateSlot_3", "CreateSlot_4", "CreateSlot_5"])
	assert_eq(_created, 0, "Showing a slot creates nothing.")
	var slot := panel.find_child("CreateSlot_4", true, false) as Button
	assert_false(slot.disabled)
	slot.pressed.emit()
	assert_eq(_created, 1)


func test_full_oversized_and_unready_rosters() -> void:
	assert_eq(_slots(_build(_model(5))), [])
	assert_eq(_slots(_build(_model(6))), [])
	for button: Node in _build(_model(1), false).find_children("CreateSlot_*", "Button", true, false):
		assert_true((button as Button).disabled)
	assert_eq(_slots(_build(_model(1), true, false)), [], "No command, no control.")
	var plain := _model(1)
	plain.erase("roster_slot_limit")
	plain.erase("roster_used")
	assert_eq(_slots(_build(plain)), [], "A model without roster facts keeps the old list.")


## The loadout and attribute buttons below the roster must not be pushed off the column.
func test_offered_slots_take_no_more_height_than_the_single_large_card() -> void:
	var offered := _build(_model(1))
	var before := _build(_model(1), true, false)
	assert_true(offered.get_combined_minimum_size().y <= before.get_combined_minimum_size().y,
		"%s <= %s" % [offered.get_combined_minimum_size().y, before.get_combined_minimum_size().y])


func test_duplicate_base_cards_name_their_own_character() -> void:
	var panel := _build(_model(3))
	var captions: Array = []
	for slot: int in range(1, 4):
		captions.append((panel.find_child("Select_char_%d" % slot, true, false) as Button).text)
	assert_eq(captions, ["BASE  Character 1", "BASE  Character 2", "BASE  Character 3"])


func test_new_roster_strings_translate_to_vietnamese() -> void:
	var panel := _build(_model(1))
	Language.apply(1)
	var slot := panel.find_child("CreateSlot_2", true, false) as Button
	for source: String in [slot.text, slot.tooltip_text, "Character created",
			"All five character slots are in use.", "Character was not created. Nothing changed."]:
		var shown := String(TranslationServer.translate(source))
		assert_ne(shown, source, source)
		assert_false(shown.contains("Character"), shown)
		assert_false(shown.contains("Slot"), shown)
