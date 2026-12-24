extends GutTest
## Detached menu witness. No real player store, verified-primary reader, unlock
## endpoint, reward or mutation is mounted. The inputs are display-only fixtures.

const RankMenu = preload("res://game/presentation/mvp/rank_progression/v101_rank_progression_menu.gd")
const Confirmation = preload("res://game/presentation/mvp/rank_progression/v101_rank_profession_confirmation.gd")
const Menu = preload("res://game/presentation/screens/menu/menu_screen.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const GAME_THEME = preload("res://assets/ui/theme/void_theme.tres")
const DESIGN := Vector2i(1920, 1080)
const LABELS := {&"warrior": "Warrior", &"archer": "Archer", &"wizard": "Wizard",
	&"brawler": "Brawler", &"assassin": "Assassin"}

var _view: SubViewport
var _root: Control
var _dock: HBoxContainer
var _panel: V101RankProgressionMenu
var _modal: V101RankProfessionConfirmation
var _picks: Array[StringName] = []
var _requests: Array[StringName] = []
var _dismissals: Array[String] = []
var _stamp := {"character_id": &"char_1", "profile_revision": 34, "generation": 3, "attempt": 0}


func after_each() -> void:
	if is_instance_valid(_view):
		_view.free()
	_view = null
	_modal = null
	_picks.clear()
	_requests.clear()
	_dismissals.clear()


func _base_read() -> Dictionary:
	var read := _stamp.duplicate(true)
	read.merge({"class_id": &"base", "rank_id": &"base", "level": 30, "reserve_x100": 9550,
		"verified_primary": true, "foundation": &"durable_clear", "durable_revision": 32,
		"reason": &"pending", "professions": {&"warrior": &"eligible", &"archer": &"eligible",
			&"wizard": &"eligible", &"brawler": &"equipment_incompatible", &"assassin": &"eligible"}}, true)
	return read


func _setup(size: Vector2i) -> void:
	_view = SubViewport.new()
	_view.size = size
	_view.size_2d_override = DESIGN
	_view.size_2d_override_stretch = true
	add_child(_view)
	_root = Control.new()
	_root.theme = GAME_THEME
	_view.add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dock = HBoxContainer.new()
	_dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dock.offset_left = 48
	_dock.offset_right = -48
	_dock.offset_top = 28
	_dock.offset_bottom = -74
	_root.add_child(_dock)
	await _settle()
	assert_eq(_root.get_viewport_rect().size, Vector2(DESIGN))
	assert_eq(_view.get_stretch_transform() * Vector2(DESIGN), Vector2(size))


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _mount(read: Dictionary, picker: bool, preselect: StringName = &"", stale_pack: bool = false) -> void:
	for old: Node in _dock.get_children():
		old.free()
	var ignored := func(_candidate: StringName): pass
	var ignored_action := func(): pass
	_panel = RankMenu.create(_stamp, read, preselect, picker, _pick, _request)
	var dummy: Control = VBoxContainer.new() if stale_pack else null
	var menu_button := Menu.build(_dock, {"class_id": "warrior", "area_name": "TEST AREA"}, true,
		stale_pack, Widgets.new(), {"select_character": ignored, "select_area": ignored,
			"start": ignored_action, "toggle_menu_inventory": ignored_action}, dummy, _panel)
	if _panel.is_read_only():
		assert_null(menu_button, "Post-Rank shell has no hidden action Button to accidentally bind.")
	if dummy != null and dummy.get_parent() == null:
		dummy.free()
	await _settle()


func _pick(profession: StringName) -> void:
	_picks.append(profession)


func _request(profession: StringName, opener: Rect2, sent_scope: Dictionary) -> void:
	_requests.append(profession)
	assert_eq(sent_scope, _stamp)
	assert_ne(opener, Rect2())
	sent_scope["generation"] = 999 # Callback mutation cannot re-stamp the view.
	_modal = Confirmation.create(profession, 25, opener, _close.bind("confirm"), _close.bind("cancel"))
	_root.add_child(_modal)


func _close(outcome: String) -> void:
	_dismissals.append(outcome)
	if is_instance_valid(_modal):
		_modal.queue_free()


func _node(node_name: String) -> Control:
	return _root.find_child(node_name, true, false) as Control


func _label(node_name: String) -> String:
	var label := _node(node_name) as Label
	assert_not_null(label, node_name)
	return label.text if label != null else ""


func _button(node_name: String) -> Button:
	var button := _node(node_name) as Button
	assert_not_null(button, node_name)
	if button == null:
		return null
	assert_true(button.is_visible_in_tree(), node_name)
	var rect := button.get_global_rect()
	assert_true(_root.get_viewport_rect().encloses(rect), "%s obeys canvas bounds: %s" % [node_name, rect])
	var actual := _view.get_stretch_transform() * rect
	assert_true(Rect2(Vector2.ZERO, Vector2(_view.size)).encloses(actual), "%s obeys physical viewport bounds" % node_name)
	assert_gte(button.size.y, 40.0, "%s keeps a separate hit target" % node_name)
	return button


func _tap(node_name: String, repeated: bool = false) -> void:
	var button := _button(node_name)
	if button == null:
		return
	var point := button.get_global_rect().get_center()
	if not _root.get_viewport_rect().has_point(point):
		return
	await _tap_at(point, repeated)


func _tap_at(point: Vector2, repeated: bool = false) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	_view.push_input(move, true)
	await _settle()
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		event.double_click = repeated and down
		_view.push_input(event, true)
		await _settle()


func _key(keycode: Key) -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = keycode
		key.physical_keycode = keycode
		key.pressed = down
		_view.push_input(key, true)
		await _settle()


func _case(size: Vector2i) -> void:
	await _setup(size)
	await _mount(_base_read(), true)
	var opener := _button("OpenFirstAdvancementConfirmation")
	assert_true(opener.disabled, "Choosing a specific profession is required.")
	var grid := _node("FirstAdvancementProfessions")
	assert_eq(grid.get_child_count(), 5)
	for id: StringName in LABELS:
		var button := _button("FirstAdvancement_%s" % id)
		if button != null:
			assert_eq(button.text, LABELS[id])
	await _tap("FirstAdvancement_brawler")
	assert_eq(_picks, [&"brawler"])
	assert_true(opener.disabled)
	assert_eq(_label("StatusLine"), "Some gear does not fit this class")
	await _tap("FirstAdvancement_wizard")
	assert_eq(_picks, [&"brawler", &"wizard"])
	assert_eq(_requests, [], "Selecting a role only changes the read-only projection.")
	assert_eq(_label("ReleaseLine"), "No EXP released")
	assert_false(opener.disabled)
	assert_eq(_label("StatusLine"), "Ready to choose a class")
	await _tap("OpenFirstAdvancementConfirmation")
	assert_eq(_requests, [&"wizard"])
	assert_eq(_view.gui_get_focus_owner(), _button("CancelFirstAdvancement"))
	_button("ConfirmFirstAdvancement")
	await _key(KEY_ENTER)
	assert_eq(_dismissals, ["cancel"], "Default Enter cancels.")
	await _tap("OpenFirstAdvancementConfirmation")
	var confirm := _button("ConfirmFirstAdvancement")
	confirm.grab_focus()
	await _key(KEY_ESCAPE)
	assert_eq(_dismissals, ["cancel", "cancel"], "Escape cancels even from deliberate Confirm focus.")
	await _tap("OpenFirstAdvancementConfirmation")
	await _tap_at(opener.get_global_rect().get_center())
	await _tap("ConfirmFirstAdvancement", true)
	assert_eq(_dismissals, ["cancel", "cancel"], "An opener or repeated double-click cannot confirm.")
	await _tap("ConfirmFirstAdvancement")
	assert_eq(_dismissals, ["cancel", "cancel", "confirm"], "Fresh deliberate confirmation is routed once.")
	assert_eq(_requests, [&"wizard", &"wizard", &"wizard"])


func test_detached_picker_modal_real_controls_720p() -> void:
	await _case(Vector2i(1280, 720))


func test_detached_picker_modal_real_controls_1080p() -> void:
	await _case(Vector2i(1920, 1080))


func test_post_rank_world_is_static_and_localizes_all_five_professions() -> void:
	await _setup(Vector2i(1280, 720))
	for id: StringName in LABELS:
		var read := _base_read()
		read["rank_id"] = &"rank_1"
		read["class_id"] = id
		read["reason"] = &"already_specialized"
		await _mount(read, true, &"", true)
		assert_true(_panel.is_read_only())
		assert_eq(_label("RankIProfession"), LABELS[id])
		assert_eq(_label("RankIWorldStatus"), "This view only shows progress and cannot start a run.")
		assert_eq(_label("ReleaseLine"), "No EXP released")
		var menu_columns := _node("MenuColumns")
		assert_eq(menu_columns.find_children("*", "Button", true, false).size(), 0,
			"No interactive world, class picker, combat or Pack controls, even with a stale open Pack.")
		var world_status := _node("RankIWorldStatus")
		assert_true(_root.get_viewport_rect().encloses(world_status.get_global_rect()))
		for optional: String in ["StartRun", "MenuInventory", "HeroPortrait", "MenuExpBar",
				"FirstAdvancementProfessions", "PackPopup"]:
			assert_null(_node(optional), optional + " is absent")
	assert_eq(_picks, [])
	assert_eq(_requests, [])


func test_bad_scope_or_unverified_primary_never_displays_a_confirmation_offer() -> void:
	await _setup(Vector2i(1920, 1080))
	var stale_cases: Array[Dictionary] = [
		{"character_id": &"char_2"}, {"profile_revision": 33}, {"generation": 2}, {"attempt": 1},
		{"verified_primary": false}, {"verified_primary": 1}, {"professions": {}},
		{"profession": &"wizard", "reason": &"eligible", "professions": {}},
		{"foundation": &"pending_save", "durable_revision": 0}]
	for dirty: Dictionary in stale_cases:
		var read := _base_read()
		read.merge(dirty, true)
		await _mount(read, true, &"wizard")
		var begin := _button("OpenFirstAdvancementConfirmation")
		assert_true(begin.disabled, str(dirty))
		if dirty.get("verified_primary") in [false, 1]:
			assert_ne(_label("FoundationLine"), "Foundation Boss: cleared and saved")
		await _tap("OpenFirstAdvancementConfirmation")
		assert_null(_node("FirstAdvancementConfirmation"))
	assert_eq(_requests, [])
	assert_eq(_dismissals, [])


func _non_english_texts() -> Array[String]:
	var bad: Array[String] = []
	for node: Node in _root.find_children("*", "", true, false):
		var text := ""
		if node is Label:
			text = (node as Label).text
		elif node is Button:
			text = (node as Button).text
		for i: int in text.length():
			var code := text.unicode_at(i)
			if code >= 0xC0 and code != 0xD7 and code != 0xB7 and code != 0x2713 and code < 0x2000:
				bad.append(text)
				break
	return bad


func test_every_rank_i_panel_state_is_english_only() -> void:
	await _setup(Vector2i(1280, 720))
	await _mount(_base_read(), true)
	assert_eq(_non_english_texts(), [], "Picker, nothing selected")
	await _tap("FirstAdvancement_brawler")
	await _mount(_base_read(), true, &"brawler")
	assert_eq(_non_english_texts(), [], "Picker with an ineligible class")
	await _mount(_base_read(), true, &"wizard")
	await _tap("OpenFirstAdvancementConfirmation")
	assert_not_null(_modal)
	assert_eq(_non_english_texts(), [], "Confirmation modal")
	_close("cancel")
	for id: StringName in LABELS:
		var read := _base_read()
		read["rank_id"] = &"rank_1"
		read["class_id"] = id
		read["reason"] = &"already_specialized"
		await _mount(read, true, &"", true)
		assert_eq(_non_english_texts(), [], "Rank I view-only " + String(id))
	var unavailable := {}
	await _mount(unavailable, true)
	assert_eq(_non_english_texts(), [], "Unavailable projection")
