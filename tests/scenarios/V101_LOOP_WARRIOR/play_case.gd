extends GutTest
## W3-14 shared fixture: the real main scene on the product route (the reward playtest argument),
## in a 1280x720 window over the 1920x1080 design canvas. Every profile edit is mockup setup data
## in the pinned runner's disposable user root.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const Widgets := preload("res://game/presentation/ui/shared/ui_widgets.gd")
const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const DESIGN := Vector2i(1920, 1080)
const HERO: StringName = &"char_1"
const CAREERS: Dictionary = {&"warrior": &"sword", &"archer": &"slingshot", &"wizard": &"wand",
	&"brawler": &"gloves", &"assassin": &"dagger"}

var _view: SubViewport
var _main: Control
var _game: MvpGame
var _owns := false
var _quit_policy := true


class ProductMain extends "res://game/presentation/mvp/mvp_main.gd":
	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray(["--w2-reward-playtest"])


func _guard() -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and expected.is_absolute_path() and actual == expected
	assert_true(safe, "Use only the pinned runner's disposable user root.")
	if not safe or (DirAccess.dir_exists_absolute(DIRECTORY) and not DirAccess.get_files_at(DIRECTORY).is_empty()):
		assert_false(safe, "Existing prepared profile directory.")
		return false
	_owns = true
	_quit_policy = get_tree().auto_accept_quit
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	_view.size_2d_override = DESIGN
	_view.size_2d_override_stretch = true
	add_child(_view)
	return true


func after_each() -> void:
	await _unmount()
	if is_instance_valid(_view):
		_view.free()
	_view = null
	if _owns:
		_wipe()
		get_tree().auto_accept_quit = _quit_policy
	_owns = false


func _wipe() -> void:
	for file: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + file)


# --- scene ---------------------------------------------------------------------------------------
func _mount() -> bool:
	_main = MAIN.instantiate() as Control
	_main.set_script(ProductMain)
	_view.add_child(_main)
	await _settle()
	_game = _main.get("_game")
	assert_not_null(_game, "the product route composed no game")
	if _game == null:
		return false
	_game.clock().set_process(false)
	return _game._v101.is_ready()


## Closes the scene; with the next `_mount` this is a reopen of the same save.
func _unmount() -> void:
	if is_instance_valid(_main):
		_main.queue_free()
		await _settle()
	if _game != null:
		_game.session.dispose()
	_game = null
	_main = null


func _settle(frames: int = 3) -> void:
	for ignored: int in frames:
		await get_tree().process_frame


## The live control of that name anywhere in the window (the overlays hang on the viewport).
func _control(node_name: String) -> Control:
	for node: Node in _view.find_children(node_name, "Control", true, false):
		var control := node as Control
		if not _leaving(control) and control.is_visible_in_tree():
			return control
	return null


static func _leaving(node: Node) -> bool:
	while node != null:
		if node.is_queued_for_deletion():
			return true
		node = node.get_parent()
	return false


## A real pointer click at the control's centre: an overlay or modal above it takes it instead.
func _click(node_name: String) -> bool:
	var control := _control(node_name)
	assert_not_null(control, "no visible control " + node_name)
	if control == null:
		return false
	if control is BaseButton:
		assert_false((control as BaseButton).disabled, node_name + " is disabled")
	var center := _view.get_stretch_transform() * control.get_global_rect().get_center()
	var hover := InputEventMouseMotion.new()
	hover.position = center
	hover.global_position = center
	_view.push_input(hover)
	await _settle(1)
	for down: bool in [true, false]:
		var pointer := InputEventMouseButton.new()
		pointer.position = center
		pointer.global_position = center
		pointer.button_index = MOUSE_BUTTON_LEFT
		pointer.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		pointer.pressed = down
		_view.push_input(pointer)
		await _settle(1)
	await _settle()
	return true


func _escape() -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.physical_keycode = KEY_ESCAPE
		key.pressed = down
		_view.push_input(key)
	await _settle()


func _screen() -> Control:
	var layer := _view.get_node_or_null("SkillBuildLayer")
	return null if layer == null or layer.is_queued_for_deletion() else layer.get_node("SkillBuildScreen")


func _focused() -> String:
	var owner := _view.gui_get_focus_owner()
	return "" if owner == null or _leaving(owner) else String(owner.name)


func _text(node_name: String) -> String:
	var label := _control(node_name) as Label
	return "" if label == null else label.text


# --- mockup profile setup ------------------------------------------------------------------------
func _facade() -> MvpGame:
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(diag)
	assert_not_null(runtime, diag.summary())
	var game := MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	game.host_loop()
	assert_true(game.initialize().has_profile())
	game.clock().set_process(false)
	return game


## Writes an edited copy of the hero's row; no scene may be mounted.
func _edit(change: Callable) -> void:
	var game := _facade()
	var data := game._v101.snapshot()
	change.call(data["characters"][String(HERO)])
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(data))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	game.session.dispose()


## A Base Lv.30 with its class weapon and the Foundation Boss beaten, ready to be promoted.
func _seed_base(profession: StringName) -> void:
	var game := _facade()
	var weapon := &""
	for row: Dictionary in game._v101.menu_projection()["inventory"]:
		if row["weapon_family"] == String(CAREERS[profession]):
			weapon = StringName(row["item_instance_id"])
	assert_true(game.equip(weapon, game._v101.revision()).accepted, game.last_message)
	game.session.dispose()
	_edit(func(row: Dictionary) -> void:
		row["level"] = 30
		row["exp"] = 0
		row["earned_attribute_points"] = 145
		row["unspent_attribute_points"] = 145
		var world: Dictionary = row["world_progress"]
		for id: String in ["area_01", "area_02", "area_03"]:
			world["areas"][id] = {"next_wave": 1 if id == "area_01" else 21, "cleared": true, "boss_clears": 1}
		world["area_unlocks"] = ["area_01", "area_02", "area_03"]
		world["foundation_complete"] = true)


## Chooses the Rank I class with the menu's own buttons.
func _promote_in_menu(profession: StringName) -> void:
	await _click("OpenFirstAdvancement")
	await _click("FirstAdvancement_%s" % profession)
	await _click("OpenFirstAdvancementConfirmation")
	await _click("ConfirmFirstAdvancement")
	assert_eq(_game._v101.selected_row().get("class_id"), String(profession), _game.last_message)


func _hero_row() -> Dictionary:
	return _game._v101.selected_row()


# --- run -----------------------------------------------------------------------------------------
func _rage() -> int:
	return _game.session.host().class_resource_amount(_game.director.player)


## Steps the mounted game until `done` answers true for a step; false when the run ends first.
func _step_until(done: Callable, limit: int = 5400) -> bool:
	for ignored: int in limit:
		var result := _game.step()
		if result == null:
			return false
		if done.call(result):
			return true
	return false


func _class_starts(result: StepResult) -> Array[SimEvent]:
	var out: Array[SimEvent] = []
	for event: SimEvent in result.events:
		if (event.type == SimEvent.ACTION_STARTED and event.actor.equals(_game.director.player)
				and event.action_category == ActionDef.CLASS_ACTIVE):
			out.append(event)
	return out


## The HUD redraws on its own cadence; this is that refresh, taken now.
func _refresh_hud() -> void:
	_main.call("_refresh", _game.get_read_model())
	await _settle()
