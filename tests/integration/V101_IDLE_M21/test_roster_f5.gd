extends GutTest
## M2.1 through the actual F5 scene and pointer input: create the four empty slots, reopen and
## switch characters, and promote two characters into the same profession. Mock profile data only.

const PackPopupPlan := preload("res://tests/support/pack_popup_plan.gd")
const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const DIRS := [DIRECTORY, V101W2PlaytestPolicy.SAVE_DIRECTORY, ProfileSaveStore.V101_DIRECTORY, "user://saves/"]
const DESIGN := Vector2i(1920, 1080)
const SCOPED := ["selected_character_id", "class_id", "profession", "rank_id", "level", "exp", "wallet",
	"inventory", "equipment", "weapon_family", "mastery_by_family", "area_id", "area_unlocks", "can_start",
	"attribute_allocations", "unspent_attribute_points", "areas", "skill_build", "class_resource",
	"class_slots", "tactics"]

var _view: SubViewport
var _main: Control
var _game: MvpGame
var _runtime: V101ProfileRuntime
var _owns := false
var _quit_policy := true


class ArgsMain extends "res://game/presentation/mvp/mvp_main.gd":
	var user_args: PackedStringArray

	func _launch_user_args() -> PackedStringArray:
		return user_args


func _guard() -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and suffix.length() == 12 and suffix.is_valid_hex_number() \
		and expected.is_absolute_path() and actual == expected and actual.get_file() == name
	assert_true(safe, "Use only the bootstrap runner's disposable user root.")
	if not safe:
		return false
	for dir: String in DIRS:
		if DirAccess.dir_exists_absolute(dir) and not DirAccess.get_files_at(dir).is_empty():
			fail_test("Existing profile directory: " + dir)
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
		for dir: String in DIRS:
			for file: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME, ProfileSaveStore.TEMP_NAME]:
				if FileAccess.file_exists(dir + file):
					DirAccess.remove_absolute(dir + file)
		get_tree().auto_accept_quit = _quit_policy
	_owns = false


func _mount() -> bool:
	var args := String(ProjectSettings.get_setting("editor/run/main_run_args", "")).split(" ", false)
	_main = MAIN.instantiate() as Control
	_main.set_script(ArgsMain)
	_main.set("user_args", args.slice(args.find("--") + 1))
	_view.add_child(_main)
	await _settle()
	_game = _main.get("_game")
	_runtime = _main.get("v101_profile_runtime")
	assert_not_null(_runtime)
	if _game == null or _runtime == null:
		return false
	_game.clock().set_process(false)
	assert_true(_runtime.uses_reward_playtest_rank1(), "The product F5 route.")
	return _runtime.is_ready()


func _unmount() -> void:
	if is_instance_valid(_main):
		_main.set("_quit_checkpointed", true)
		_main.queue_free()
		await _settle()
	if _game != null:
		_game.session.dispose()
	_game = null
	_runtime = null
	_main = null


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _control(node_name: String) -> Control:
	for node: Node in _main.find_children(node_name, "Control", true, false):
		if not node.is_queued_for_deletion() and (node as Control).is_visible_in_tree():
			return node as Control
	return null


func _click(node_name: String) -> bool:
	for step: String in PackPopupPlan.click_plan(_main, node_name):
		if not await _click_step(step):
			return false
	return true


func _click_step(node_name: String) -> bool:
	var button := _control(node_name) as Button
	assert_not_null(button, node_name)
	if button == null:
		return false
	var ancestor := button.get_parent()
	while is_instance_valid(ancestor) and ancestor != _main:
		if ancestor is ScrollContainer:
			(ancestor as ScrollContainer).ensure_control_visible(button)
			await _settle()
			var contained := (ancestor as ScrollContainer).get_global_rect().has_point(button.get_global_rect().get_center())
			assert_true(contained, "Button inside clipped viewport: " + node_name)
			if not contained:
				return false
		ancestor = ancestor.get_parent()
	var center := button.get_global_rect().get_center()
	var physical := _view.get_stretch_transform() * center
	var onscreen := Rect2(Vector2.ZERO, Vector2(_view.size)).has_point(physical)
	assert_true(onscreen and not button.disabled, "%s at %s in %s" % [node_name, physical, _view.size])
	if not onscreen or button.disabled:
		return false
	var hover := InputEventMouseMotion.new()
	hover.position = center
	hover.global_position = center
	_view.push_input(hover, true)
	await _settle()
	for down: bool in [true, false]:
		var pointer := InputEventMouseButton.new()
		pointer.position = center
		pointer.global_position = center
		pointer.button_index = MOUSE_BUTTON_LEFT
		pointer.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		pointer.pressed = down
		_view.push_input(pointer, true)
		await _settle()
	return true


## The shell footer must stay inside the viewport with five cards in the roster.
func _assert_menu_fits() -> void:
	var viewport := _main.get_viewport_rect()
	var targets := {"QuitButton": _main.find_child("QuitButton", true, false), "HintBar": _main.get("_status_toast"),
		"StartRun": _control("StartRun"), "MenuInventory": _control("MenuInventory")}
	for name: String in targets:
		var control := targets[name] as Control
		assert_not_null(control, name)
		if control != null:
			assert_true(viewport.encloses(control.get_global_rect()), "%s inside %s: %s" % [name, str(viewport), str(control.get_global_rect())])


func _names(pattern: String) -> Array:
	return _main.find_children(pattern, "Button", true, false).filter(func(node: Node) -> bool:
		return not node.is_queued_for_deletion()).map(func(node: Node) -> String: return String(node.name))


func _scoped() -> Dictionary:
	var model := _game.get_read_model()
	var out := {}
	for key: String in SCOPED:
		var value: Variant = model.get(key)
		out[key] = value.duplicate(true) if value is Array or value is Dictionary else value
	# The profile revision advances with every switch; it is not row state.
	if out.skill_build is Dictionary:
		out.skill_build.erase("revision")
	return out


## Lv.30 with the Foundation Boss beaten: the existing legal first-advancement prerequisite.
static func _promotable(row: Dictionary) -> void:
	row.level = 30
	row.earned_attribute_points = AttributeAllocation.earned_for(30, AttributeAllocation.BASE)
	row.unspent_attribute_points = row.earned_attribute_points
	row.world_progress.areas.area_01 = {"next_wave": 30, "cleared": true, "boss_clears": 1}
	row.world_progress.areas["area_02"] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	row.world_progress.areas["area_03"] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	row.world_progress.area_unlocks = ["area_01", "area_02", "area_03"]
	row.world_progress.foundation_complete = true


## Writes mock rows through the product store while no scene is mounted.
func _edit_profile(edit: Callable) -> bool:
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(diag)
	assert_not_null(runtime, diag.summary())
	var game := MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	var loaded := game.initialize()
	assert_true(loaded.has_profile(), loaded.diagnostics.summary())
	var data := runtime.snapshot()
	edit.call(data)
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(data))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	game.session.dispose()
	return saved.succeeded()


func test_five_slots_create_switch_and_reopen_stay_row_scoped() -> void:
	if not _guard() or not _edit_profile(func(data: Dictionary) -> void:
			var hero: Dictionary = data.characters.char_1
			_promotable(hero)
			hero.wallet = {"gold": "21", "cogs": "8"}
			hero.mastery_by_family = {"sword": 52000, "wand": 23}) or not await _mount():
		return
	assert_eq(_names("Select_*"), ["Select_char_1"])
	assert_eq(_names("CreateSlot_*"), ["CreateSlot_2", "CreateSlot_3", "CreateSlot_4", "CreateSlot_5"])
	if not await _click("MenuInventory") or not await _click("Item_item_1") or not await _click_step("Equip_item_1") \
			or not await _click("PackClose"):
		return
	var seen := {"char_1": _scoped()}
	assert_eq(seen.char_1.weapon_family, "sword")
	for slot: int in range(2, 6):
		var id := "char_%d" % slot
		if not await _click("CreateSlot_%d" % slot):
			return
		assert_eq(String(_runtime.selected_id()), id)
		assert_eq(_game.app_state, MvpGame.AppState.MENU)
		assert_not_null(_control("Select_" + id))
		var model := _game.get_read_model()
		assert_eq(model.level, 1)
		assert_eq(model.wallet, {"gold": 0, "cogs": 0})
		assert_eq(model.mastery_by_family, {})
		assert_eq(model.equipment, {})
		assert_eq(model.inventory.size(), 5)
		assert_false(model.can_start, "A new Base equips a starter first.")
		seen[id] = _scoped()
		_assert_menu_fits()
	assert_eq(_names("CreateSlot_*"), [])
	assert_eq(_names("Select_*").size(), 5)
	for slot: int in range(1, 6):
		var card := _control("Select_char_%d" % slot) as Button
		assert_not_null(card)
		if card != null:
			assert_true(card.text.contains("Character %d" % slot), card.text)

	# A new character equips one of its own starters, runs and earns on its own row.
	if not await _click("Select_char_3"):
		return
	var sword: String = ""
	for item: Dictionary in _game.get_read_model().inventory:
		if item.get("weapon_family", "") == "sword":
			sword = String(item.item_instance_id)
	assert_ne(sword, "")
	if not await _click("MenuInventory") or not await _click("Item_" + sword) or not await _click_step("Equip_" + sword) \
			or not await _click("PackClose") or not await _click("StartRun"):
		return
	_game.clock().process_window_frame(0.0, false)
	assert_eq(_game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(_game._run_character_id, &"char_3")
	assert_eq(_names("Select_*"), [], "No switching control during a run.")
	assert_eq(_names("CreateSlot_*"), [])
	if not await _click("ReturnToMenu"):
		return
	seen.char_3 = _scoped()
	for id: String in ["char_1", "char_2", "char_4", "char_5"]:
		if not await _click("Select_" + id):
			return
		assert_eq(_scoped(), seen[id], id)
	var stored: Dictionary = _runtime.snapshot().characters
	await _unmount()
	if not await _mount():
		return
	assert_eq(String(_runtime.selected_id()), "char_5", "The last selection reopens.")
	assert_eq(_names("Select_*").size(), 5)
	assert_eq(_names("CreateSlot_*"), [])
	for id: String in ["char_5", "char_1", "char_2", "char_3", "char_4", "char_1"]:
		if not await _click("Select_" + id):
			return
		assert_eq(_scoped(), seen[id], "reopened " + id)
	assert_eq(_runtime.snapshot().characters, stored)


func _card_shows(id: String, text: String) -> bool:
	var card := _control("Select_" + id)
	return card != null and card.find_children("*", "Label", true, false).any(
		func(node: Node) -> bool: return (node as Label).text == text)


## Equips the selected character's own starter sword through the Pack.
func _equip_sword() -> bool:
	var sword := ""
	for item: Dictionary in _game.get_read_model().inventory:
		if item.get("weapon_family", "") == "sword":
			sword = String(item.item_instance_id)
	assert_ne(sword, "")
	return sword != "" and await _click("MenuInventory") and await _click("Item_" + sword) \
		and await _click_step("Equip_" + sword) and await _click("PackClose")


func _advance(frames: int) -> void:
	for frame: int in frames:
		_game.clock().process_window_frame(0.1, false)


func test_two_characters_promote_into_the_same_profession_with_distinct_labels() -> void:
	if not _guard() or not await _mount():
		return
	if not await _click("CreateSlot_2"):
		return
	await _unmount()
	if not _edit_profile(func(data: Dictionary) -> void:
			_promotable(data.characters.char_1)
			_promotable(data.characters.char_2)) or not await _mount():
		return
	for id: String in ["char_1", "char_2"]:
		if not await _click("Select_" + id) or not await _click("OpenFirstAdvancement") \
				or not await _click("FirstAdvancement_warrior") or not await _click("OpenFirstAdvancementConfirmation") \
				or not await _click("ConfirmFirstAdvancement"):
			return
		assert_eq(_runtime.selected_row().rank_id, "rank_1")
		assert_eq(_runtime.selected_row().class_id, "warrior")
	# Give the second Rank I row its own level, past the Base cap.
	await _unmount()
	if not _edit_profile(func(data: Dictionary) -> void:
			var row: Dictionary = data.characters.char_2
			row.level = 35
			row.earned_attribute_points = AttributeAllocation.earned_for(35, AttributeAllocation.RANK_1)
			row.unspent_attribute_points = row.earned_attribute_points
			row.skill_points = SkillPointLedger.earned_for(35, AttributeAllocation.RANK_1,
				V101ProfileSaveCodec.cleared_area_ids(row.world_progress))) or not await _mount():
		return
	assert_eq((_control("Select_char_1") as Button).text, "WARRIOR · RANK I\nCharacter 1")
	assert_eq((_control("Select_char_2") as Button).text, "WARRIOR · RANK I\nCharacter 2")
	assert_true(_card_shows("char_1", "LV 30"), "Each card names its own level.")
	assert_true(_card_shows("char_2", "LV 35"), "Each card names its own level.")
	_assert_menu_fits()

	# Same profession, separate skills: only char_2 learns and slots one.
	if not await _click("Select_char_2"):
		return
	for command: Array in [[&"learn", -1], [&"set_slot", 0]]:
		var result := _game.skill_command(command[0], &"warrior_war_cry", command[1],
			{"character_id": "char_2", "profile_revision": _runtime.revision()})
		assert_true(result.accepted, str(result))
		await _settle()
	assert_true(await _equip_sword(), "char_2 equips its own sword.")
	var seen := {"char_2": _scoped()}
	if not await _click("Select_char_1") or not await _equip_sword():
		return
	seen.char_1 = _scoped()
	assert_true(seen.char_2.skill_build.learned.has("warrior_war_cry"))
	assert_eq(seen.char_1.skill_build.learned, {})
	assert_ne(seen.char_1.skill_build.loadout, seen.char_2.skill_build.loadout)

	# One actor across Normal and Simulation: no roster control until the run is left.
	if not await _click("Select_char_2") or not await _click("StartRun"):
		return
	_advance(3)
	assert_eq(_game.app_state, MvpGame.AppState.RUNNING)
	assert_false(_game.get_read_model().class_resource.is_empty(), "The outgoing actor holds a resource pool.")
	if not await _click("EnterSimulation"):
		return
	_advance(10)
	var dashboard := _game.get_simulation_dashboard_model()
	assert_eq(dashboard.selected_character_id, "char_2")
	assert_eq(dashboard.session.get("character_id"), "char_2")
	assert_gt(int(dashboard.session.get("sim_ticks", 0)), 0)
	assert_eq(_names("Select_*"), [])
	assert_eq(_names("CreateSlot_*"), [])
	assert_false(_game.select_character_id(&"char_1", _runtime.revision()).accepted)
	assert_false(_game.create_character(_runtime.revision()).accepted)
	if not await _click("SimulationReturnToMenu"):
		return
	await _settle()
	assert_eq(_game.app_state, MvpGame.AppState.MENU)
	var left: Dictionary = _runtime.snapshot().characters.char_2
	if not await _click("Select_char_1"):
		return
	assert_eq(_game.app_state, MvpGame.AppState.MENU)
	assert_null(_game.step(), "The next character needs an explicit start.")
	assert_eq(_game.get_simulation_dashboard_model().session, {"available": false})
	assert_eq(_scoped(), seen.char_1, "Nothing of the outgoing run follows the selection.")
	assert_eq(_runtime.snapshot().characters.char_2, left)
	await _unmount()
	if not await _mount():
		return
	assert_eq(_scoped(), seen.char_1, "reopened char_1")
	if not await _click("Select_char_2"):
		return
	var again := _scoped()
	assert_eq(again.skill_build.learned, seen.char_2.skill_build.learned)
	assert_eq(again.skill_build.loadout, seen.char_2.skill_build.loadout)
	assert_eq(again.equipment, seen.char_2.equipment)
