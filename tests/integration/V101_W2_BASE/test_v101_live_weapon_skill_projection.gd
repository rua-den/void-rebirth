extends GutTest
## Actual Godot scene/control proof. Synthetic roster and targets are isolated
## test inputs; no new owner starter data or viewport pixel claims.

const PackPopupPlan := preload("res://tests/support/pack_popup_plan.gd")
const MAIN = preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const Projector = preload("res://game/presentation/mvp/skills/v101_live_weapon_skill_projection.gd")
const Model = preload("res://game/presentation/mvp/skills/v101_weapon_skill_panel_model.gd")
const V1 = "user://saves/"
const W1 = ProfileSaveStore.V101_DIRECTORY
const W2 = V101W2PlaytestPolicy.SAVE_DIRECTORY
var _view: SubViewport
var _has_safe_root: bool = false


func _test_model(epoch: int = 0, tick: int = 9, attempt: int = 1, generation: int = 1,
		family: StringName = &"sword", ticks: int = 0, ready: bool = true) -> Dictionary:
	var actions := V101W2PlaytestPolicy.actions_for_family(family, ValidationResult.new())
	return {"w2_playtest": true, "app_state": "RUNNING", "run_phase": "WAVE", "paused": false,
		"presentation_paused": false, "weapon_family": String(family), "generation": generation,
		"attempt_id": attempt, "live_weapon_epoch": epoch, "tick": tick,
		"w2_panel_scope": {"family": family, "generation": generation, "attempt": attempt, "equip_revision": epoch},
		"w2_weapon_active": {"family": family, "action_id": actions[1].action_id, "remaining_ticks": ticks, "ready": ready}}


func _row(model: V101WeaponSkillPanelModel, family: StringName) -> Model.Row:
	assert_not_null(model)
	if model == null:
		return null
	for row: Model.Row in model.rows():
		if row.family_id == family:
			return row
	assert_true(false, "Missing authored family " + String(family))
	return null


func test_trusted_capture_rejects_stale_scope_ABA_clock_mismatch_pause_and_nonready_zero() -> void:
	var diag := ValidationResult.new()
	var adapter := Projector.create(diag)
	assert_not_null(adapter, diag.summary())
	if adapter == null:
		return
	var origin := _test_model()
	var old := Projector.capture(origin)
	assert_not_null(old, "Runtime epoch zero is valid on the first equipped attempt.")
	assert_eq(_row(adapter.present(origin, old, diag), &"sword").live_state, Model.State.READY)
	var view := adapter.present(origin, old, diag)
	for row: Model.Row in view.rows():
		assert_false(row.normal_text.is_empty())
		assert_false(row.active_text.is_empty())
		assert_false(row.passive_text.is_empty())
		assert_eq(row.base_cooldown_ticks,
			V101W2BaseWeaponContent.active_spec(row.family_id, ValidationResult.new()).cooldown_ticks)
		if row.family_id != &"sword":
			assert_eq(row.live_state, Model.State.REFERENCE_ONLY)
	for current: Dictionary in [_test_model(2), _test_model(0, 10), _test_model(0, 9, 2), _test_model(0, 9, 1, 2)]:
		assert_eq(_row(adapter.present(current, old, diag), &"sword").live_state, Model.State.UNAVAILABLE)
	var unknown := _test_model()
	unknown.w2_weapon_active = {}
	assert_null(Projector.capture(unknown))
	assert_eq(_row(adapter.present(unknown, old, diag), &"sword").live_state, Model.State.UNAVAILABLE)
	var unavailable := _test_model(0, 9, 1, 1, &"sword", 0, false)
	assert_null(Projector.capture(unavailable))
	assert_eq(_row(adapter.present(unavailable, old, diag), &"sword").live_state, Model.State.UNAVAILABLE)
	var positive := _test_model(0, 9, 1, 1, &"sword", 17, false)
	var cooling := Projector.capture(positive)
	assert_eq(_row(adapter.present(positive, cooling, diag), &"sword").remaining_ticks, 17)
	positive["presentation_paused"] = true
	assert_eq(_row(adapter.present(positive, cooling, diag), &"sword").live_state, Model.State.UNAVAILABLE)
	positive["presentation_paused"] = false
	positive.w2_weapon_active.action_id = &"attacker_fake_action"
	assert_eq(_row(adapter.present(positive, cooling, diag), &"sword").live_state, Model.State.UNAVAILABLE)
	var mismatched := _test_model(1)
	mismatched.w2_panel_scope.equip_revision = 0
	assert_null(Projector.capture(mismatched))
	assert_eq(_row(adapter.present(mismatched, null, diag), &"sword").live_state, Model.State.UNAVAILABLE)
	assert_true(diag.is_valid(), diag.summary())


func _guard(size: Vector2i) -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().replace("\\", "/").trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().replace("\\", "/").trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and suffix.length() == 12 \
		and suffix.is_valid_hex_number() and expected.is_absolute_path() \
		and actual == expected and actual.get_file() == name
	assert_true(safe, "Refuse all save I/O outside the isolated test root.")
	if not safe:
		return false
	for directory: String in [V1, W1, W2]:
		var unused := not DirAccess.dir_exists_absolute(directory) or DirAccess.get_files_at(directory).is_empty()
		assert_true(unused, "Refusing previous profile " + directory)
		if not unused:
			return false
	_has_safe_root = true
	_view = SubViewport.new()
	_view.size = size
	# Headless SubViewport has no Window content scaling; reproduce the
	# project's fixed logical canvas stretch on the requested physical target.
	assert_eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items")
	_view.size_2d_override = Vector2i(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))
	_view.size_2d_override_stretch = true
	add_child(_view)
	return true


func after_each() -> void:
	if is_instance_valid(_view):
		_view.free()
	_view = null
	if not _has_safe_root:
		return
	for directory: String in [W2, W1]:
		for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME, ProfileSaveStore.TEMP_NAME]:
			if FileAccess.file_exists(directory + name):
				DirAccess.remove_absolute(directory + name)
	_has_safe_root = false


func _fixture_policy() -> V101W2PlaytestPolicy:
	var rows: Array[V101W2PlaytestPolicy.StarterRow] = []
	var diag := ValidationResult.new()
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var stat := StatRegistry.MAGIC_ATK if family == &"wand" else StatRegistry.PHYSICAL_ATK
		var item := V101W2TrialWeaponDefinitions.compile_schema2_item(family, [&"bronze"],
			[ItemRollRule.create(&"bronze", &"", stat, StatRegistry.FLAT, 20, 20)], [], diag)
		assert_not_null(item, diag.summary())
		rows.append(V101W2PlaytestPolicy.StarterRow.create(
			item, [ItemRolledValue.create(&"", stat, StatRegistry.FLAT, 20)]))
	return V101W2PlaytestPolicy.create(rows, diag)


func _mount(w2: bool) -> Control:
	var main := MAIN.instantiate() as Control
	main.set_script(Fixture)
	var diag := ValidationResult.new()
	var policy := _fixture_policy() if w2 else null
	var runtime := Fixture.make_w1(diag) if not w2 else (
		Fixture.make_legacy_w2(null, diag, policy) if policy != null else null)
	assert_not_null(runtime, diag.summary())
	assert_true(bool(main.call("inject_fixture", null, runtime)), diag.summary())
	_view.add_child(main)
	return main


func _button(main: Control, key: String) -> Button:
	var button := main.find_child(key, true, false) as Button
	assert_not_null(button, key)
	return button


## The typed Pack is a modal: item actions belong to the selected cell, and Close replaces the chest.
func _click(main: Control, key: String) -> void:
	for step: String in PackPopupPlan.click_plan(main, key):
		if step == "PackClose":
			await get_tree().process_frame  # A step may have just rebuilt the modal; let it lay out.
		await _click_step(main, step)


func _click_step(main: Control, key: String) -> void:
	var button := _button(main, key)
	if button == null:
		return
	assert_false(button.disabled, key + " must be actionable")
	var xy := button.get_global_rect().get_center()
	assert_true(main.get_viewport_rect().has_point(xy), key + " inside logical canvas: " + str(xy))
	var pixel := _view.get_stretch_transform() * xy
	assert_true(Rect2(Vector2.ZERO, Vector2(_view.size)).has_point(pixel), key + " inside target viewport: " + str(pixel))
	var motion := InputEventMouseMotion.new()
	motion.position = xy
	motion.global_position = xy
	_view.push_input(motion, true)
	await get_tree().process_frame
	for down: bool in [true, false]:
		var input := InputEventMouseButton.new()
		input.position = xy
		input.global_position = xy
		input.button_index = MOUSE_BUTTON_LEFT
		input.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		input.pressed = down
		_view.push_input(input, true)
		await get_tree().process_frame
	await get_tree().process_frame


func _start(main: Control) -> MvpGame:
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	assert_not_null(game)
	if game == null:
		return null
	await _click(main, "MenuInventory")
	await _click(main, "Equip_item_1")
	await _click(main, "StartRun")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	return game


func _park_for_clock(game: MvpGame) -> void:
	# Only fixture victim placement changes. Player controller, active
	# input/scheduler, real HP authority and Pack swap remain the game path.
	var host := game.session.host()
	game.step()
	var bodies: Dictionary = host.get("_combatants")
	var sources: Array[IntentSource] = host.get("_sources")
	for source: IntentSource in sources.duplicate():
		if source is EnemyChaseSource:
			sources.erase(source)
	for snap: CombatantSnapshot in host.snapshot().actors:
		if snap.team == Combatant.Team.ENEMY:
			var body: Combatant = bodies[snap.actor.actor.actor_id]
			body.position = Vector2(500.0, 400.0)
	var player: Combatant = bodies[game.director.player.actor_id]
	var stats := StatBlock.create(10000, 1, 2)
	stats.attack_speed = StatRegistry.BPS
	stats.cast_speed = StatRegistry.BPS
	stats.projectile_speed = StatRegistry.BPS
	stats.move_speed = 1.0
	var seed := ActorSpawn.new()
	seed.profile = ClassStatProfile.create(&"panel_fixture", &"w1", stats, StatBlock.new())
	seed.team = Combatant.Team.ENEMY
	seed.position = player.position + Vector2(24.0, 0.0)
	seed.definition_id = &"panel_fixture"
	var normal := ActionDef.new()
	normal.action_id = &"panel_fixture_normal"
	normal.origin_family_id = &"panel_fixture"
	normal.cooldown_group = &"panel_fixture_lane"
	seed.normal_action_id = normal.action_id
	seed.action_definitions = [normal]
	var diag := ValidationResult.new()
	var victim := host.register_actor(seed, diag)
	assert_not_null(victim, diag.summary())
	for ignored: int in 20:
		if bool(game.get_read_model().get("w2_weapon_active", {}).get("ready", false)):
			break
		game.step()


func _refresh_now(main: Control) -> Dictionary:
	var model: Dictionary = main.call("_current_read_model")
	main.call("_refresh", model)
	return model


func _visible_panel(main: Control) -> V101WeaponSkillPanel:
	var panel: V101WeaponSkillPanel = main.get("_w2_skill_reference")
	assert_not_null(panel)
	if panel != null:
		assert_true(panel.is_visible_in_tree(), "Panel visible: rect=%s min=%s target=%s" % [
			panel.get_global_rect(), panel.get_combined_minimum_size(), _view.size])
		var surface := Rect2(Vector2.ZERO, Vector2(_view.size))
		var pixels := _view.get_stretch_transform() * panel.get_global_rect()
		assert_true(surface.encloses(pixels), "Complete measured panel inside target viewport: %s" % pixels)
		var active := _button(main, "W2WeaponActive")
		var disclosure := _button(main, "W2SkillReferenceToggle")
		if active != null and disclosure != null:
			assert_true(active.get_parent() == main.get("_footer"), "Original Active stays in its existing footer.")
			assert_true(disclosure.get_parent() == main, "Disclosure never participates in the combat/Pack layout.")
			assert_false(panel.get_global_rect().intersects(active.get_global_rect()), "Active control stays unoccluded.")
			assert_false(panel.get_global_rect().intersects(disclosure.get_global_rect()), "Closing stays available with the panel open.")
			print("live skill reference target=%s panel=%s toggle=%s active=%s" % [_view.size, pixels,
				_view.get_stretch_transform() * disclosure.get_global_rect(), _view.get_stretch_transform() * active.get_global_rect()])
	return panel


func _row_clock(panel: V101WeaponSkillPanel, family: StringName) -> Label:
	if panel == null:
		return null
	var row := panel.find_child("Family_" + String(family), true, false)
	assert_not_null(row)
	return row.find_child("LiveCooldown", true, false) as Label if row != null else null


func _exercise_layout(width: int, height: int, run_lifecycle: bool) -> void:
	if not _guard(Vector2i(width, height)):
		return
	var main := _mount(true)
	var notice := main.find_child("W2PlaytestNotice", true, false) as Label
	assert_not_null(notice)
	if notice != null:
		assert_eq(notice.text, "W2 PLAYTEST · NO LOOT / XP")
	assert_eq(main.get_viewport_rect().size, Vector2(_view.size_2d_override), "Game sees project design canvas.")
	assert_eq(_view.get_stretch_transform() * Vector2(_view.size_2d_override), Vector2(width, height))
	var game := await _start(main)
	if game == null:
		return
	_park_for_clock(game)
	var before := _refresh_now(main)
	assert_null(main.get("_w2_skill_reference"), "Collapsed by default, not an invisible allocated panel.")
	assert_true(bool(before.w2_weapon_active.ready), "Fresh before opening: %s" % before.w2_weapon_active)
	await _click(main, "W2SkillReferenceToggle")
	await get_tree().process_frame
	await get_tree().process_frame
	var panel := _visible_panel(main)
	if panel == null:
		return
	assert_eq(int(game.get_read_model().tick), int(before.tick), "Disclosure is not a combat action or extra timer.")
	var sword := _row_clock(panel, &"sword")
	assert_not_null(sword)
	if sword != null:
		assert_eq(sword.text, "Sẵn sàng")
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var row := panel.find_child("Family_" + String(family), true, false)
		assert_not_null(row)
		if row == null:
			return
		for label: String in ["NormalText", "ActiveText", "PassiveText", "BaseCooldown"]:
			var text_node := row.find_child(label, true, false) as Label
			assert_not_null(text_node)
			if text_node != null:
				assert_false(text_node.text.is_empty())
				assert_true(panel.get_global_rect().encloses(text_node.get_global_rect()))
		if family != &"sword":
			assert_false(_row_clock(panel, family).visible, "No other weapon gets the live clock.")
	if not run_lifecycle:
		await _click(main, "W2SkillReferenceToggle")
		assert_null(main.get("_w2_skill_reference"))
		for i: int in 20:
			var stepped := game.step()
			assert_not_null(stepped)
			if stepped != null:
				assert_false(stepped.events.any(func(event: SimEvent) -> bool:
					return event.type == SimEvent.ACTION_STARTED and event.action_def_id == &"w1_sword_active"),
					"Opening and closing never schedules the active weapon action.")
		return

	await _click(main, "W2WeaponActive")
	assert_eq(game.get_read_model().w2_weapon_active.remaining_ticks, 0, "Button queues the existing skill; it does not spend ahead of the fixed tick.")
	var started := false
	for ignored: int in 55:
		var step := game.step()
		if step != null and step.events.any(func(event: SimEvent) -> bool:
			return event.type == SimEvent.ACTION_STARTED and event.action_def_id == &"w1_sword_active"):
			started = true
			break
	assert_true(started, "Original active control still reaches the authoritative action scheduler.")
	var old_sword := _refresh_now(main)
	assert_gt(int(old_sword.w2_weapon_active.remaining_ticks), 0)
	var old_sample: Projector.CapturedRead = main.get("_w2_skill_sample")
	if sword != null:
		assert_true(sword.text.begins_with("Đang hồi"), "Live Sword cooldown: %s / %s" % [sword.text, old_sword.w2_weapon_active])
	for swap: Array in [["Equip_item_3", &"wand"], ["Equip_item_1", &"sword"]]:
		await _click(main, "CombatInventory")
		assert_null(main.get("_w2_skill_reference"), "Pack takes precedence over reference overlay.")
		await _click(main, swap[0])
		for ignored: int in 160:
			if game.get_read_model().weapon_family == String(swap[1]):
				break
			game.step()
		assert_eq(game.get_read_model().weapon_family, String(swap[1]))
		await get_tree().process_frame
		if bool(main.get("_inventory_open")):
			await _click(main, "CombatInventory")
		_refresh_now(main)
		await _click(main, "W2SkillReferenceToggle")
		await get_tree().process_frame
		var now_panel := _visible_panel(main)
		var held := _row_clock(now_panel, swap[1])
		if held != null:
			assert_true(held.visible, "Only newest equipped family shows a live badge: %s" % swap[1])
	var fresh := _refresh_now(main)
	var adapter: Projector = main.get("_w2_skill_projection")
	assert_eq(fresh.weapon_family, old_sword.weapon_family)
	assert_gt(int(fresh.live_weapon_epoch), int(old_sword.live_weapon_epoch))
	assert_eq(_row(adapter.present(fresh, old_sample, ValidationResult.new()), &"sword").live_state, Model.State.UNAVAILABLE)
	var mixed := fresh.duplicate(true)
	mixed["w2_weapon_active"] = old_sword["w2_weapon_active"].duplicate(true)
	main.call("_refresh", mixed)
	var stale_display := _row_clock(main.get("_w2_skill_reference"), &"sword")
	if stale_display != null:
		assert_eq(stale_display.text, "Chưa có dữ liệu hồi chiêu", "A current ABA header cannot re-stamp old optional numbers.")

	var hero := game.director.player
	var source := game.session.host().actor_state(hero)
	assert_true(source.apply_damage(DamageRequest.create_v101(hero, hero,
		StatBlock.create(1, 10000, 0), DamageRequest.PHYSICAL, StatRegistry.BPS)).killed)
	game.step()
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_null(main.get("_w2_skill_reference"))
	await get_tree().process_frame
	await _click(main, "RetryWave")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	var retry := _refresh_now(main)
	assert_gt(int(retry.attempt_id), int(fresh.attempt_id))
	assert_eq(_row(adapter.present(retry, old_sample, ValidationResult.new()), &"sword").live_state, Model.State.UNAVAILABLE)
	assert_null(main.get("_w2_skill_reference"))
	await _click(main, "W2SkillReferenceToggle")
	await get_tree().process_frame
	_visible_panel(main)
	await _click(main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_null(main.get("_w2_skill_reference"))
	assert_null(main.find_child("W2SkillReferenceToggle", true, false))


func test_real_w2_scene_720_layout_cooldown_aba_retry_return_and_same_active_button() -> void:
	await _exercise_layout(1280, 720, true)


func test_real_w2_scene_1080_layout_opens_and_closes_without_action() -> void:
	await _exercise_layout(1920, 1080, false)


func test_explicit_w1_fixture_combat_has_no_reference_panel_or_toggle() -> void:
	if not _guard(Vector2i(1280, 720)):
		return
	var main := _mount(false)
	var game := await _start(main)
	if game == null:
		return
	assert_false(bool(game.get_read_model().get("w2_playtest", false)))
	assert_null(main.find_child("W2SkillReferenceToggle", true, false))
	assert_null(main.find_child("V101WeaponSkillPanel", true, false))
	assert_null(main.get("_w2_skill_projection"))
