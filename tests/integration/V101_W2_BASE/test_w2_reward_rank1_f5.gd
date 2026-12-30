extends GutTest
## Actual F5 scene with its approved user argument. EXT-05: the disposable starting save
## has beaten the Warden without credit; a full-health Quarry Colossus must die to scheduled PvE.

const PackPopupPlan := preload("res://tests/support/pack_popup_plan.gd")
const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const DIRS := [DIRECTORY, V101W2PlaytestPolicy.SAVE_DIRECTORY, ProfileSaveStore.V101_DIRECTORY, "user://saves/"]
const DESIGN := Vector2i(1920, 1080)
const WARNING := "Rank I can use its class weapons and unlock more areas through progression. Some Warrior skills work now. Skill points can be refunded for gold in Skill Build. Tap Cancel to stay Base."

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


func _mount(args: PackedStringArray, fixture: V101ProfileRuntime = null) -> bool:
	_main = MAIN.instantiate() as Control
	if fixture != null:
		_main.set_script(Fixture)
		assert_true(bool(_main.call("inject_fixture", null, fixture)))
	else:
		_main.set_script(ArgsMain)
		_main.set("user_args", args)
	_view.add_child(_main)
	await _settle()
	_game = _main.get("_game")
	_runtime = _main.get("v101_profile_runtime")
	assert_not_null(_game)
	assert_not_null(_runtime)
	if _game == null or _runtime == null:
		return false
	_game.clock().set_process(false)
	if _runtime.offline != null:
		_runtime.offline.utc_now = func(): return 1700000000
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


func _editor_args() -> PackedStringArray:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), MAIN.resource_path)
	var args := String(ProjectSettings.get_setting("editor/run/main_run_args", "")).split(" ", false)
	var split_at := args.find("--")
	assert_gt(split_at, 0)
	return args.slice(split_at + 1) if split_at >= 0 else PackedStringArray()


func _hashes(dir: String = DIRECTORY) -> Array[String]:
	var hashes: Array[String] = []
	for file: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
		var path := dir + file
		hashes.append(FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "")
	return hashes


func _control(node_name: String) -> Control:
	for node: Node in _main.find_children(node_name, "Control", true, false):
		if not node.is_queued_for_deletion() and (node as Control).is_visible_in_tree():
			return node as Control
	return null


## The typed Pack is a modal: item actions belong to the selected cell, and Close replaces the chest.
func _click(node_name: String) -> bool:
	var plan := PackPopupPlan.click_plan(_main, node_name)
	for step: String in plan:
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


func _assert_visible_warning(physical_size: Vector2i) -> void:
	assert_eq(_view.size, physical_size)
	assert_eq(_main.get_viewport_rect().size, Vector2(DESIGN))
	var warning := _control("FirstAdvancementWarning") as Label
	assert_not_null(warning)
	if warning == null:
		return
	assert_eq(warning.text, WARNING)
	assert_false(warning.text.contains("view-only"), "Rank I stays playable (V101-D54).")
	assert_gt(warning.get_line_count(), 0)
	assert_eq(warning.get_visible_line_count(), warning.get_line_count(), "Full translated warning fits.")
	for name: String in ["FirstAdvancementWarning", "CancelFirstAdvancement", "ConfirmFirstAdvancement"]:
		var control := _control(name)
		assert_not_null(control, name)
		if control != null:
			var physical := _view.get_stretch_transform() * control.get_global_rect()
			assert_true(Rect2(Vector2.ZERO, Vector2(physical_size)).encloses(physical), str(physical))
	assert_eq(_view.gui_get_focus_owner(), _control("CancelFirstAdvancement"))


func _seed() -> bool:
	var diag := ValidationResult.new()
	var prior := V101W2RewardComposer.create_mastery_candidate(diag)
	assert_not_null(prior, diag.summary())
	if prior == null:
		return false
	var old := MvpGame.new(null, null, null, Callable(), prior)
	var loaded := old.initialize()
	assert_true(loaded.has_profile(), loaded.diagnostics.summary())
	if not loaded.has_profile():
		old.session.dispose()
		return false
	var equip := old.equip(&"item_1", prior.revision())
	assert_true(equip.get("accepted", false), str(equip))
	var data := prior.snapshot()
	var hero: Dictionary = data.characters.char_1
	hero.run_seed = 2
	hero.level = 30
	hero.exp = 0
	hero.exp_reserve = 12500
	hero.earned_attribute_points = 145
	hero.unspent_attribute_points = 5
	hero.attribute_allocations = {"str": 80, "agi": 10, "vit": 50, "int": 0}
	# EXT-05: the Area 03 boss gives the credit. The Warden is already beaten and gives none.
	hero.world_progress.areas.area_01 = {"next_wave": 30, "cleared": true, "boss_clears": 1}
	hero.world_progress.areas.area_02 = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	hero.world_progress.areas.area_03.next_wave = 21
	hero.world_progress.area_unlocks = ["area_01", "area_02", "area_03"]
	hero.loop.director.last_area = "area_03"
	hero.wallet = {"gold": "21", "cogs": "8"}
	hero.mastery_by_family = {"sword": 52000, "wand": 23}
	var other := V101ProfileSaveCodec.new_character("char_2", 789)
	other.wallet = {"gold": "34", "cogs": "13"}
	data["characters"]["char_2"] = other
	data.next_character_counter = 3
	var seeded := old.profile_store.save_snapshot(SaveSnapshot.create(data))
	old.session.dispose()
	assert_true(seeded.succeeded(), seeded.diagnostics.summary())
	return seeded.succeeded() and equip.get("accepted", false)


func _defeat_scheduled_boss() -> bool:
	var boss_ref: ActorRef
	for ignored: int in 120:
		for foe: CombatantSnapshot in _game.session.snapshot().actors:
			if foe.team == Combatant.Team.ENEMY and foe.actor.definition_id == &"quarry_colossus":
				boss_ref = foe.actor.actor
				break
		if boss_ref != null or _game.step() == null:
			break
	assert_not_null(boss_ref, "The actual Area 03 boss must spawn.")
	if boss_ref == null:
		return false
	var host := _game.session.host()
	var boss := host.actor_state(boss_ref)
	assert_eq(boss.hp(), boss.max_hp(), "No synthetic damage or completion.")
	assert_gte(boss.max_hp(), 2000)
	var sources: Array[IntentSource] = host.get("_sources")
	for source: IntentSource in sources.duplicate():
		if source is EnemyChaseSource:
			sources.erase(source)
	var bodies: Dictionary = host.get("_combatants")
	var hero: Combatant = bodies[_game.director.player.actor_id]
	for ignored: int in 9000:
		# Same legal deterministic fixture as Rank A: bound positions only.
		for body: Combatant in bodies.values():
			if body.team == Combatant.Team.ENEMY:
				body.position = hero.position + Vector2(24, 0) if body.state.actor().equals(boss_ref) else Vector2(640, 450)
		var step := _game.step()
		if step == null:
			return false
		for event: SimEvent in step.events:
			if (event.type == SimEvent.ATTACK_HIT and event.other_actor.equals(boss_ref)
					and event.action_def_id in [&"w1_sword_normal", &"w1_sword_active"] and event.killed):
				return true
	return false


func _prepare_playable_base_alternate() -> bool:
	# Existing real menu transfers keep the same authored Wand instance.
	if (not await _click("MenuInventory") or not await _click("Item_item_3")
			or not await _click("MoreActions") or not await _click_step("Deposit_item_3")):
		return false
	assert_has(_runtime.stash_ids(), &"item_3")
	assert_does_not_have(_runtime.inventory_ids(), &"item_3")
	# The Pack is a modal: switch character only after closing it.
	if not await _click("PackClose") or not await _click("Select_char_2") or not await _click("MenuInventory"):
		return false
	if (not await _click("StashTab") or not await _click("StashItem_item_3")
			or not await _click("MoreActions") or not await _click_step("Withdraw_item_3")):
		return false
	assert_does_not_have(_runtime.stash_ids(), &"item_3")
	assert_has(_runtime.inventory_ids(), &"item_3")
	if (not await _click("BagTab") or not await _click("Item_item_3")
			or not await _click_step("Equip_item_3") or not await _click("PackClose")):
		return false
	assert_eq(_runtime.selected_id(), &"char_2")
	assert_eq(_runtime.equipped_items().get(&"weapon"), &"item_3")
	assert_eq(_runtime.weapon_family(), &"wand")
	assert_true(_game.get_read_model().can_start)
	if not await _click("Select_char_1"):
		return false
	assert_eq(_runtime.selected_id(), &"char_1")
	return _control("OpenFirstAdvancement") != null


func _use_base_alternate(promoted: Dictionary, passive_hashes: Array[String]) -> void:
	_assert_rank_menu()
	var choice := _control("Select_char_2") as Button
	assert_not_null(choice, "Rank I must not strand the other playable Base.")
	assert_not_null(_control("Select_char_1"), "The Rank I character is on the roster.")
	assert_eq(_hashes(), passive_hashes)
	assert_eq(_runtime.snapshot(), promoted)
	if choice == null or not await _click("Select_char_2"):
		return
	assert_eq(_runtime.selected_id(), &"char_2")
	var selected := promoted.duplicate(true)
	selected["last_character_id"] = "char_2"
	assert_eq(_runtime.snapshot(), selected, "The explicit switch changes only the selected ID.")
	var switched := _hashes()
	assert_ne(switched[0], passive_hashes[0])
	assert_eq(switched[1], passive_hashes[0], "Ordinary selection rotates the previously valid Rank primary.")
	assert_not_null(_control("Select_char_1"), "The Rank I character stays selectable.")
	assert_not_null(_control("MenuInventory"))
	assert_true(_game.get_read_model().can_start)
	if not await _click("StartRun"):
		return
	_game.clock().process_window_frame(0.0, false)
	var landed := false
	for i: int in 270:
		var step := _game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if (event.character_id == &"char_2" and event.type == SimEvent.ATTACK_HIT
					and event.origin_family_id == &"wand" and event.actor.equals(_game.director.player)):
				landed = true
				break
		if landed:
			break
	assert_true(landed, "Actual ordinary Wand attack on the selected Base.")
	if not await _click("ReturnToMenu"):
		return
	assert_eq(_runtime.snapshot().characters.char_1, promoted.characters.char_1)
	assert_eq(_runtime.snapshot().characters.char_2.equipment, promoted.characters.char_2.equipment)
	assert_not_null(_control("MenuInventory"))
	# The Rank I card is picked and started with the ordinary menu buttons.
	if not await _click("Select_char_1"):
		return
	assert_eq(_runtime.selected_id(), &"char_1")
	_assert_rank_menu()
	if not await _click("StartRun"):
		return
	_game.clock().process_window_frame(0.0, false)
	assert_eq(_game.app_state, MvpGame.AppState.RUNNING)
	assert_gt(_game.session.host().actor_state(_game.director.player).max_hp(), 0)
	assert_eq(_runtime.selected_row()["rank_id"], "rank_1")
	await _click("ReturnToMenu")


func _open_offer() -> bool:
	if not await _click("OpenFirstAdvancement") or not await _click("FirstAdvancement_warrior"):
		return false
	return await _click("OpenFirstAdvancementConfirmation")


func _assert_menu_actions_enabled() -> void:
	for name: String in ["StartRun", "MenuInventory", "OpenSkillTree"]:
		var button := _control(name) as Button
		assert_not_null(button, name)
		if button != null:
			assert_false(button.disabled, name + " is enabled again")


## The shell footer (hint bar and QUIT) must stay inside the viewport in every menu state.
func _assert_footer_fits(state: String) -> void:
	var viewport := _main.get_viewport_rect()
	var targets := {"QuitButton": _main.find_child("QuitButton", true, false), "HintBar": _main.get("_status_toast")}
	for name: String in targets:
		var control := targets[name] as Control
		assert_not_null(control, name)
		if control != null:
			var rect := control.get_global_rect()
			assert_true(viewport.encloses(rect), "%s inside viewport (%s) %s: %s" % [name, str(viewport), state, str(rect)])


## The hero column never scrolls: its action buttons must be fully on screen. `required` lists the
## buttons the state must offer; any other present action is still checked.
func _assert_actions_fit(state: String, required: Array[String]) -> void:
	var viewport := _main.get_viewport_rect()
	for name: String in ["StartRun", "MenuInventory", "OpenSkillTree", "OpenFirstAdvancement"]:
		var button := _control(name) as Button
		if name in required:
			assert_not_null(button, "%s present %s" % [name, state])
		if button != null:
			var rect := button.get_global_rect()
			assert_true(viewport.encloses(rect), "%s fully inside viewport %s: %s in %s" % [name, state, str(rect), str(viewport)])


func test_menu_footer_stays_on_screen_in_tall_states_at_720p_and_1080p() -> void:
	if not _guard() or not _seed() or not await _mount(_editor_args()):
		return
	assert_gt(int(_runtime.snapshot().characters.char_1.unspent_attribute_points), 0, "Lv.30 profile with attribute points")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		_view.size = size
		await _settle()
		_assert_footer_fits("Lv.30 with points %s" % str(size))
		_assert_actions_fit("Lv.30 with points %s" % str(size), ["StartRun", "MenuInventory", "OpenSkillTree", "OpenFirstAdvancement"])
		if not await _click("OpenFirstAdvancement"):
			return
		_assert_footer_fits("picker open %s" % str(size))
		_assert_actions_fit("picker open %s" % str(size), ["StartRun", "MenuInventory", "OpenSkillTree"])
		if not await _click("FirstAdvancement_warrior"):
			return
		_assert_footer_fits("class picked %s" % str(size))
		_assert_actions_fit("class picked %s" % str(size), ["StartRun", "MenuInventory", "OpenSkillTree"])
		if not await _click("CloseFirstAdvancement"):
			return
		_assert_footer_fits("back at Base %s" % str(size))
		_assert_actions_fit("back at Base %s" % str(size), ["StartRun", "MenuInventory", "OpenSkillTree", "OpenFirstAdvancement"])


func _assert_rank_menu() -> void:
	var model := _game.get_read_model()
	# V101-D54: Rank I uses the normal menu; promotion is not offered twice.
	assert_eq(model["class_id"], "base")
	assert_eq(model["profession"], "warrior")
	assert_eq(model["rank_id"], "rank_1")
	assert_eq(model["level"], 30)
	assert_eq(model["exp_to_next"], 115500)
	assert_true(model["can_start"])
	assert_true(model["equipment_editable"])
	for name: String in ["StartRun", "MenuInventory"]:
		assert_not_null(_control(name), name)
	for name: String in ["OpenFirstAdvancement", "FirstAdvancementProfessions"]:
		assert_null(_control(name), name)


func test_editor_colossus_confirm_and_cancel_at_720p_and_1080p_reopen_rank_menu() -> void:
	if not _guard() or not _seed():
		return
	var args := _editor_args()
	assert_eq(args, PackedStringArray([V101W2PlaytestPolicy.REWARD_LAUNCH_FLAG]))
	if not await _mount(args) or not await _prepare_playable_base_alternate():
		return
	assert_true(_runtime.uses_reward_playtest_rank1())
	assert_eq(_game.profile_store.save_directory, DIRECTORY)
	assert_false(_runtime.loop_world().foundation_complete)
	var initial_hashes := _hashes()
	var stamp: Dictionary = _game.get_read_model()["w2_rank1_scope"]
	var stale := stamp.duplicate()
	stale["generation"] = int(stale["generation"]) + 1
	assert_eq(_game.first_advancement_status(stale), {})
	assert_eq(_game.first_advancement_status(stamp)["foundation"], &"not_cleared")
	assert_not_null(_control("StartRun"))
	assert_not_null(_control("MenuInventory"))
	if not await _click("MenuInventory"):
		return
	assert_not_null(_control("PackAndEquipment"))
	assert_null(_control("OpenFirstAdvancement"))
	await _click("MenuInventory")
	assert_eq((_control("OpenFirstAdvancement") as Button).text, "CHOOSE RANK I CLASS")
	if not await _click("OpenFirstAdvancement"):
		return
	# The open picker is modal for menu commands: START and Pack cannot run behind it.
	for blocked: String in ["StartRun", "MenuInventory", "OpenSkillTree", "OpenBounties"]:
		var behind := _control(blocked) as Button
		assert_not_null(behind, blocked)
		if behind != null:
			assert_true(behind.disabled, blocked + " is disabled while the picker is open")
	assert_eq(_game.get_read_model()["app_state"], "MENU")
	if not await _click("FirstAdvancement_warrior"):
		return
	var begin := _control("OpenFirstAdvancementConfirmation") as Button
	assert_not_null(begin)
	if begin != null:
		assert_true(begin.disabled)
	# A class picked but not committed never repeats the Base token.
	var character_lines := 0
	for node: Node in _main.find_children("*", "Label", true, false):
		var text := (node as Label).text
		if text.begins_with("Lv.30"):
			character_lines += 1
			assert_eq(text, "Lv.30 · Base")
	assert_gt(character_lines, 0, "The Rank I progress character line is shown.")
	await _click("CloseFirstAdvancement")
	_assert_menu_actions_enabled()
	_assert_footer_fits("after Back")
	assert_eq(_hashes(), initial_hashes)
	if not await _click("StartRun"):
		return
	_game.clock().process_window_frame(0.0, false)
	assert_eq(_game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(_game.director.run.wave, 21)
	assert_eq(_game.first_advancement_status(stamp), {})
	var cleared := _defeat_scheduled_boss()
	assert_true(cleared, "A real typed Sword impact must kill the scheduled Quarry Colossus.")
	if not cleared:
		return
	await _settle()
	assert_true(_runtime.loop_world().foundation_complete)
	assert_has(_runtime.snapshot().characters.char_1.collection.milestones, "ms.foundation")
	assert_true(_game.get_read_model().goal_facts.promotion_ready, "The in-run goal sees the stored credit.")
	if not await _click("ReturnToMenu"):
		return
	assert_eq(_game.app_state, MvpGame.AppState.MENU)
	assert_eq(_runtime.durable_revision(), _runtime.revision())
	await _unmount()
	if not await _mount(args):
		return
	var base_disk := _hashes()
	var base := _runtime.snapshot()
	var hero: Dictionary = base.characters.char_1
	assert_eq(hero.exp_reserve, 12500 + 7200)
	assert_eq(hero.mastery_by_family, {"sword": 52000 + 7200, "wand": 23})
	assert_gt(int(hero.wallet.gold), 21)
	assert_gt(int(hero.wallet.cogs), 8)
	var ready_stamp: Dictionary = _game.get_read_model()["w2_rank1_scope"]
	var read := _game.first_advancement_status(ready_stamp)
	assert_eq(read["verified_primary"], true)
	assert_eq(read["foundation"], &"durable_clear")
	assert_eq(read["professions"][&"warrior"], &"eligible")
	assert_eq(read["professions"][&"archer"], &"equipment_incompatible")
	if not await _open_offer():
		return
	_assert_visible_warning(Vector2i(1280, 720))
	assert_eq(_hashes(), base_disk)
	if not await _click("CancelFirstAdvancement"):
		return
	assert_null(_control("FirstAdvancementConfirmation"))
	assert_not_null(_control("StartRun"))
	assert_not_null(_control("MenuInventory"))
	_assert_menu_actions_enabled()
	_assert_footer_fits("after Cancel")
	assert_eq(_hashes(), base_disk)
	assert_eq(_runtime.snapshot(), base)
	_view.size = Vector2i(1920, 1080)
	await _settle()
	if not await _open_offer():
		return
	_assert_visible_warning(Vector2i(1920, 1080))
	assert_eq(_hashes(), base_disk)
	if not await _click("ConfirmFirstAdvancement"):
		return
	_assert_rank_menu()
	_assert_footer_fits("Rank I committed")
	_assert_actions_fit("Rank I committed", [])
	var committed := _hashes()
	assert_ne(committed[0], base_disk[0])
	assert_eq(committed[1], base_disk[0], "The exact prior Base primary is the backup.")
	var expected := base.duplicate(true)
	expected.characters.char_1.class_id = "warrior"
	expected.characters.char_1.rank_id = "rank_1"
	expected.characters.char_1.unspent_attribute_points = 145
	_add_rank1_milestone(expected.characters.char_1)
	expected.characters.char_1.attribute_allocations = {"str": 0, "agi": 0, "vit": 0, "int": 0}
	# The verified Quarry clear now opens Cinder when Rank I commits; its fresh row is unchanged.
	assert_eq(hero.world_progress.area_unlocks, ["area_01", "area_02", "area_03"])
	assert_eq(hero.world_progress.areas.area_04, {"next_wave": 1, "cleared": false, "boss_clears": 0})
	expected.characters.char_1.world_progress.area_unlocks.append("area_04")
	assert_eq(_runtime.snapshot(), expected, "Besides the milestone and Cinder unlock, no wallet/owner/bank/reserve/level or other-character changes.")
	await _unmount()
	if not await _mount(args):
		return
	_assert_rank_menu()
	assert_eq(_hashes(), committed, "A cold Rank I menu must not touch either valid save.")
	assert_eq(_runtime.snapshot(), expected)
	for path: String in DIRS:
		if path != DIRECTORY:
			assert_eq(_hashes(path), ["", ""], path)
	assert_eq(_view.size, Vector2i(1920, 1080))
	await _use_base_alternate(expected, committed)


func test_hot_rank1_can_switch_to_a_playable_base_at_720p() -> void:
	if not _guard() or not _seed():
		return
	if not await _mount(_editor_args()) or not await _prepare_playable_base_alternate():
		return
	if not await _click("StartRun"):
		return
	_game.clock().process_window_frame(0.0, false)
	var cleared := _defeat_scheduled_boss()
	assert_true(cleared)
	if not cleared:
		return
	await _settle()
	if not await _click("ReturnToMenu") or not await _open_offer():
		return
	_assert_visible_warning(Vector2i(1280, 720))
	if not await _click("ConfirmFirstAdvancement"):
		return
	await _use_base_alternate(_runtime.snapshot(), _hashes())


func test_explicit_w1_and_old_kit_fixtures_keep_ordinary_menu_without_rank_picker() -> void:
	if not _guard():
		return
	for legacy_w2: bool in [false, true]:
		var diag := ValidationResult.new()
		var fixture := Fixture.make_legacy_w2(null, diag) if legacy_w2 else Fixture.make_w1(diag)
		assert_not_null(fixture, diag.summary())
		if fixture == null or not await _mount(PackedStringArray(), fixture):
			return
		assert_false(_runtime.uses_reward_playtest_rank1())
		assert_eq(_game.first_advancement_status({}), {})
		assert_not_null(_control("StartRun"))
		assert_not_null(_control("MenuInventory"))
		assert_null(_control("OpenFirstAdvancement"))
		await _unmount()
	assert_eq(_hashes(), ["", ""], "Neither explicit historical fixture opens earned save.")


## EXT-72: the confirmation commits the profession milestone and its 500 gold with it.
static func _add_rank1_milestone(row: Dictionary) -> void:
	row["wallet"]["gold"] = str(int(row["wallet"]["gold"]) + 500)
	var owned: Array = row["collection"]["milestones"]
	owned.append("ms.rank1")
	owned.sort()
