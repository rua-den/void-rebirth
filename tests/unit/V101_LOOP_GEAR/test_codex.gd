extends GutTest

const Codex = preload("res://game/presentation/screens/menu/codex_screen.gd")
const Book = preload("res://game/application/composition/v101_codex.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
var _data: Dictionary
var _commands: Array = []


func _apply(op: StringName, value: String) -> Dictionary:
	_commands.append([op, value])
	_data[op] = (value == "on") if op == &"filter" else value
	return _data.duplicate(true)


func test_discovered_source_pin_title_filter_and_recovery() -> void:
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await _exercise(size)


func _exercise(size: Vector2i) -> void:
	_commands.clear()
	_data = {"pin": "", "title": "", "score": 41, "filter": false, "preview": "Last group · 2 salvaged",
		"pages": [
			{"kind": "area", "name": "The Hollow Reach", "id": "area_01", "detail": "Waves 1–10", "pinnable": true},
			{"kind": "area", "name": "Cinder Steppe", "id": "area_02", "detail": "Waves 11–20 · Elites", "pinnable": true},
			{"kind": "gear", "name": "Emberguard Gauntlets", "id": "gloves", "area_id": "area_02",
				"detail": "Base · Bronze · Observed 12–14", "pinnable": true},
			{"kind": "title", "name": "Hunter", "id": "hunter", "detail": "50 kills", "pinnable": false}]}
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child_autofree(viewport)
	var screen := Codex.new()
	screen.theme = load("res://assets/ui/theme/void_theme.tres")
	viewport.add_child(screen)
	screen.setup(_data.duplicate(true), Widgets.new(), _apply, "gloves")
	await wait_process_frames(4)
	var details := screen.find_child("CodexDetails", true, false) as Label
	var action := screen.find_child("CodexAction", true, false) as Button
	assert_string_contains(details.text, "Emberguard Gauntlets")
	assert_string_contains(details.text, "Waves 11–20")
	assert_eq(viewport.gui_get_focus_owner().name, &"CloseCodex")
	assert_true(Rect2(Vector2.ZERO, Vector2(size)).encloses(action.get_global_rect()))
	assert_eq(_commands, [])
	action.pressed.emit()
	assert_eq(_commands.back(), [&"pin", "area_02"])
	action.pressed.emit()
	assert_eq(_commands.back(), [&"pin", ""])
	screen.find_child("Codex_enemy", true, false).pressed.emit()
	assert_false(action.visible)
	assert_string_contains(details.text, "Nothing discovered")
	screen.find_child("Codex_title", true, false).pressed.emit()
	action.pressed.emit()
	assert_eq(_commands.back(), [&"title", "hunter"])
	action.pressed.emit()
	assert_eq(_commands.back(), [&"title", ""])
	screen.find_child("Codex_filter", true, false).pressed.emit()
	await wait_process_frames(3)
	assert_string_contains(details.text, "Last group")
	assert_string_contains(details.text, "keep ties")
	assert_true(Rect2(Vector2.ZERO, Vector2(size)).encloses(action.get_global_rect()))
	action.pressed.emit()
	assert_eq(_commands.back(), [&"filter", "on"])
	action.pressed.emit()
	assert_eq(_commands.back(), [&"filter", "off"])
	screen.find_child("CloseCodex", true, false).pressed.emit()
	assert_true(screen.is_queued_for_deletion())


func test_missing_item_and_rejected_change() -> void:
	var screen := Codex.new()
	add_child_autofree(screen)
	var reject := func(_operation: StringName, _value: String) -> Dictionary: return {}
	var book := {"pin": "", "title": "", "score": 0, "filter": false, "pages": [
		{"id": "other", "kind": "gear", "name": "Other gear", "detail": "Other source", "pinnable": true}]}
	screen.setup(book, Widgets.new(), reject, "missing")
	var action := screen.find_child("CodexAction", true, false) as Button
	assert_string_contains(screen.find_child("CodexDetails", true, false).text, "No known source")
	assert_false(action.visible)
	screen.find_child("Codex_filter", true, false).pressed.emit()
	action.pressed.emit()
	assert_string_contains(screen.find_child("CodexPageTitle", true, false).text, "Off")
	assert_string_contains(action.text, "ENABLE")
	assert_false(book.filter)


## V101-D121: the area page names a boss that was counted as killed or whose area is cleared. A
## clear alone adds no kill count, enemy page or title, and nothing is written back.
func test_a_cleared_area_names_its_boss_without_inventing_a_kill() -> void:
	var open := {"next_wave": 1, "cleared": false, "boss_clears": 0}
	var row := {"economy": Book.initial(), "equipment": {}, "world_progress": {
		"area_unlocks": ["area_01", "area_02", "area_03"], "areas": {
			"area_01": {"next_wave": 30, "cleared": true, "boss_clears": 1},
			"area_02": open.duplicate(), "area_03": open.duplicate()}}}
	row.economy.kills = {"quarry_colossus": 1} # Counted, as in a rift: no clear recorded.
	var before := row.duplicate(true)
	var pages: Dictionary = {}
	for page: Dictionary in Book.project(row, null, {}, "").pages:
		pages[page.id] = page
	assert_string_contains(pages.area_01.detail, "Boss · Hollow Warden")
	assert_string_contains(pages.area_02.detail, "Boss · Undiscovered")
	assert_string_contains(pages.area_03.detail, "Boss · Quarry Colossus")
	assert_false(pages.has("hollow_warden"), "a clear adds no boss enemy page")
	assert_eq(pages.values().filter(func(page: Dictionary) -> bool: return page.kind == "title"), [])
	assert_eq(row, before, "the projection writes nothing")
	# Another character's rows decide for that character.
	row.world_progress.areas.area_01 = open.duplicate()
	for page: Dictionary in Book.project(row, null, {}, "").pages:
		if page.id == "area_01":
			assert_string_contains(page.detail, "Boss · Undiscovered")
