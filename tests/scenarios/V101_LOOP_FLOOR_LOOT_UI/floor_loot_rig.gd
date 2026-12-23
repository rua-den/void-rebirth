extends GutTest
## Shared rig: the shipped scene on a disposable V2 fixture, with a stand-in facade that offers the
## floor loot and in-run salvage API. Input goes through the real viewport.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const DIR := "user://saves_v101/w2_floor_loot_ui_test/"
const CANVAS := Vector2i(1920, 1080)


class FloorGame extends MvpGame:
	var floor_rows: Array[Dictionary] = []
	## Every command the screen sent, in order.
	var calls: Array = []
	var reject_reason: StringName = &""
	var pack_quality := "bronze"
	var gone: Array[String] = []
	var extra_rows: Array[Dictionary] = []
	var revision_bump := 0
	var attempt_bump := 0
	var forced_state := ""
	var _token := 0
	var _quoted: Dictionary = {}

	func _init(store: ProfileSaveStore, areas: WorldCatalog, runtime: V101ProfileRuntime) -> void:
		super(store, areas, null, Callable(), runtime)

	func get_read_model() -> Dictionary:
		var model := super()
		if not forced_state.is_empty():
			model["app_state"] = forced_state
		model["floor_loot"] = floor_rows.duplicate(true) if model["app_state"] != "MENU" else []
		model["profile_revision"] = int(model.get("profile_revision", 0)) + revision_bump
		model["attempt_id"] = int(model.get("attempt_id", 0)) + attempt_bump
		var rows: Array = model.get("inventory", []).filter(
			func(row: Dictionary) -> bool: return not gone.has(String(row["item_instance_id"])))
		rows.append_array(extra_rows)
		model["inventory"] = rows
		return model

	func publish() -> void:
		state_changed.emit(get_read_model())

	func pick_up_floor_loot(floor_id: int) -> Dictionary:
		calls.append(["pick", floor_id])
		if reject_reason != &"":
			return {"accepted": false, "reason": reject_reason, "item_instance_id": ""}
		floor_rows = floor_rows.filter(func(row: Dictionary) -> bool: return row["floor_id"] != floor_id)
		publish()
		return {"accepted": true, "reason": &"ok", "item_instance_id": "item_%d" % (100 + floor_id)}

	func pick_up_all_floor_loot() -> Dictionary:
		calls.append(["all"])
		if reject_reason != &"":
			return {"accepted": false, "reason": reject_reason, "picked": 0, "left": floor_rows.size()}
		var picked := mini(2, floor_rows.size())
		floor_rows = floor_rows.slice(picked)
		publish()
		return {"accepted": true, "reason": &"ok", "picked": picked, "left": floor_rows.size()}

	func quote_pack_salvage(id: StringName, character: StringName, revision: int) -> Dictionary:
		if gone.has(String(id)) or not _v101.inventory_ids().has(id):
			return {}
		return {"item_id": id, "character_id": character, "revision": revision,
			"template_id": String(_v101.item(id).template_id()), "quality_id": pack_quality,
			"gold": 2, "cogs": 2, "keep_weapon": false, "needs_confirmation": pack_quality != "bronze"}

	func request_pack_salvage(id: StringName, character: StringName, revision: int) -> Dictionary:
		calls.append(["request", id, revision])
		_token += 1
		_quoted = quote_pack_salvage(id, character, revision)
		_quoted["action_id"] = _token
		return {"action_id": _token, "accepted": true, "reason": &"confirmation_required",
			"quote": _quoted.duplicate()}

	func cancel_pack_salvage(action_id: int) -> void:
		if action_id == _quoted.get("action_id", -1):
			calls.append(["cancel", action_id])
			_quoted = {}

	func confirm_pack_salvage(action_id: int) -> Dictionary:
		calls.append(["confirm", action_id])
		if action_id != _quoted.get("action_id", -1):
			return {"accepted": false, "reason": &"salvage_stale"}
		gone.append(String(_quoted["item_id"]))
		_quoted = {}
		publish()
		return {"accepted": true, "reason": &"ok"}

	func salvage_pack_now(id: StringName, _character: StringName, revision: int) -> Dictionary:
		calls.append(["now", id, revision])
		if pack_quality != "bronze":
			return {"accepted": false, "reason": &"confirmation_required", "gold": 0, "cogs": 0}
		gone.append(String(id))
		publish()
		return {"accepted": true, "reason": &"ok", "gold": 1, "cogs": 1}


class FloorMain extends "res://tests/support/v101_mvp_scene_fixture.gd":
	func _create_game(areas: WorldCatalog) -> MvpGame:
		return FloorGame.new(profile_store, areas, v101_profile_runtime)


var _main: Control
var _view: SubViewport
var _game: FloorGame
var _runtime: V101ProfileRuntime
var _quit_policy: bool


func before_each() -> void:
	_quit_policy = get_tree().auto_accept_quit
	DirAccess.make_dir_recursive_absolute(DIR)
	_wipe()


func after_each() -> void:
	if is_instance_valid(_view):
		_view.free()
	get_tree().auto_accept_quit = _quit_policy
	_wipe()
	DirAccess.remove_absolute(DIR)


func _wipe() -> void:
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + file)


func _open(size: Vector2i = CANVAS) -> void:
	_view = SubViewport.new()
	_view.size = size
	_view.size_2d_override = CANVAS
	_view.size_2d_override_stretch = true
	add_child(_view)
	# Without a window the viewport has to be told the pointer is in it, or motion reaches nothing.
	_view.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
	var catalog := V101W1BattleContent.item_catalog()
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101(catalog, diag, DIR)
	_runtime = V101ProfileRuntime.create(store, catalog, diag,
		V101ConquestRewards.create_representative_pilot(catalog, diag))
	assert_not_null(_runtime, diag.summary())
	_main = MAIN.instantiate() as Control
	_main.set_script(FloorMain)
	assert_true(bool(_main.call("inject_fixture", null, _runtime)))
	_view.add_child(_main)
	_game = _main.get("_game")
	_game.clock().set_process(false)
	await _settle()


## Equips the sword and starts a run, leaving the wand (item_2) in the Pack.
func _start_run() -> void:
	assert_true(_game.equip("item_1", _runtime.revision()).accepted)
	assert_true(_game.start_run(_runtime.revision()).accepted)
	_game.clock().set_process(false)
	await _settle()


func _row(floor_id: int, position: Vector2, quality: String = "bronze",
		template: String = "w1_starter_wand", slot: String = "weapon") -> Dictionary:
	return {"floor_id": floor_id, "template_id": template, "quality_id": quality,
		"family_id": "wand", "slot_id": slot, "position": position}


func _drop(rows: Array) -> void:
	_game.floor_rows.assign(rows)
	_game.publish()
	await _settle()


func _settle() -> void:
	await wait_process_frames(3)


func _node(node_name: String) -> Control:
	for node: Node in _main.find_children(node_name, "Control", true, false):
		if not node.is_queued_for_deletion():
			return node as Control
	return null


func _layer() -> Node2D:
	return (_main.get("_arena_view") as ArenaView).floor_loot_layer()


func _picker() -> Control:
	return _main.get("_floor_picker")


## Canvas rectangle of one floor item.
func _spot(floor_id: int) -> Rect2:
	return _picker().call("screen_rect", floor_id)


func _move(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	_view.push_input(move, true)
	await get_tree().process_frame


func _tap(point: Vector2) -> void:
	await _move(point)
	for down: bool in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = point
		mouse.global_position = point
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		mouse.pressed = down
		_view.push_input(mouse, true)
		await get_tree().process_frame
	await _settle()


func _click(node_name: String) -> void:
	var button := _node(node_name) as Button
	assert_not_null(button, node_name)
	if button != null:
		assert_true(button.is_visible_in_tree() and not button.disabled, node_name)
		await _tap(button.get_global_rect().get_center())


func _key(keycode: Key) -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = keycode
		key.physical_keycode = keycode
		key.pressed = down
		_view.push_input(key, true)
		await get_tree().process_frame
	await _settle()


func _status() -> String:
	return (_main.get("_status") as Label).text
