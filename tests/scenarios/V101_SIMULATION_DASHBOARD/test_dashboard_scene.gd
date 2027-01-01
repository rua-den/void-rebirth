extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
## Actual product F5 composition, with isolated storage. Manual step delivery
## holds deterministic input; never changes the authored combat or payout.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const DaggerCue = preload("res://game/presentation/characters/live/dagger_contact_cue.gd")
const WeaponLooks = preload("res://game/presentation/characters/gear/v101_w2_weapon_visuals.gd")
const IconRegistry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")
const CombatHudScript = preload("res://game/presentation/hud/combat_hud.gd")

class RouteMain extends "res://game/presentation/mvp/mvp_main.gd":
	var full_reads := 0

	func _read_normal_model() -> Dictionary:
		full_reads += 1
		return super._read_normal_model()

	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray()

	func _launch_engine_args() -> PackedStringArray:
		return PackedStringArray()

var _main: Control
var _view: SubViewport


func after_each() -> void:
	if is_instance_valid(_main):
		var game: MvpGame = _main.get("_game")
		if game != null:
			game._v101.bound_store().wait_async()
		_main.free()
	if is_instance_valid(_view):
		_view.free()
	super.after_each()


func _launch() -> MvpGame:
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	_view.size_2d_override = Vector2i(1920, 1080)
	_view.size_2d_override_stretch = true
	add_child(_view)
	_main = MAIN.instantiate() as Control
	_main.set_script(RouteMain)
	_main.set("audio_prefs_path", "user://simulation_dashboard_test_audio.json")
	_view.add_child(_main)
	var game: MvpGame = _main.get("_game")
	_main.set_process(false)
	game.clock().set_process(false)
	await wait_process_frames(2)
	assert_true(_main.get("_product_composed_runtime"))
	assert_not_null(game.loop)
	return game


func _button(node_name: String) -> Button:
	for candidate: Node in _main.find_children(node_name, "Button", true, false):
		if not candidate.is_queued_for_deletion():
			return candidate as Button
	return null


func _press(node_name: String) -> bool:
	var button := _button(node_name)
	assert_not_null(button, node_name + " exists")
	if button == null:
		return false
	assert_true(button.is_visible_in_tree() and not button.disabled, node_name + " usable")
	if not button.is_visible_in_tree() or button.disabled:
		return false
	button.pressed.emit()
	await wait_process_frames(2)
	return true


func _start_product() -> MvpGame:
	var game := await _launch()
	assert_true(game.equip(&"item_1", game._v101.revision()).accepted)
	await wait_process_frames(2)
	await _press("StartRun")
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	return game


func test_simulation_dashboard_preserves_run_and_quiets_arena() -> void:
	if not _guard():
		return
	var game := await _start_product()
	# A natural controller earns its first ordinary receipt before switching.
	for i: int in 3600:
		if game.get_simulation_dashboard_model().session.get("kills", 0) > 0:
			break
		game.step()
	assert_gt(int(game.get_simulation_dashboard_model().session.get("gross_xp", 0)), 0)
	var before := game.get_simulation_dashboard_model()
	var profile := game._v101.snapshot()
	var arena: ArenaView = _main.get("_arena_view")
	assert_true(arena.visible)
	assert_true(game.state_changed.is_connected(Callable(_main, "_on_state_changed")))
	assert_true(game.simulation_advanced.is_connected(Callable(_main, "_on_simulation_advanced")))
	assert_true(game.combat_events_resolved.is_connected(Callable(_main, "_on_combat_events_resolved")))
	assert_true(game.clock().frame_advanced.is_connected(arena.present_frame))
	await _press("EnterSimulation")
	# These assertions deliberately observe the actual old behavior if the
	# entry control is absent: still drawing, still subscribed.
	assert_false(arena.visible, "Hidden arena should not draw.")
	assert_eq(arena.process_mode, Node.PROCESS_MODE_DISABLED)
	assert_false(game.state_changed.is_connected(Callable(_main, "_on_state_changed")))
	assert_false(game.simulation_advanced.is_connected(Callable(_main, "_on_simulation_advanced")))
	assert_false(game.combat_events_resolved.is_connected(Callable(_main, "_on_combat_events_resolved")))
	assert_false(game.clock().frame_advanced.is_connected(arena.present_frame))
	var after := game.get_simulation_dashboard_model()
	for key: String in ["generation", "attempt_id", "tick", "time_scale", "selected_character_id"]:
		assert_eq(after[key], before[key], key)
	assert_eq(game._v101.snapshot(), profile, "Presentation mode itself does not write progress.")
	var panel := _main.find_child("SimulationDashboard", true, false) as Control
	assert_not_null(panel)
	if panel == null:
		return
	assert_true(panel.is_visible_in_tree())
	var entered_ticks := int(after.session.sim_ticks)
	var full_before: int = _main.get("full_reads")
	for i: int in 120:
		game.step()
		_main.call("_process", 0.01)
	assert_gt(int(game.get_simulation_dashboard_model().session.sim_ticks), entered_ticks)
	assert_eq(arena.fx_layer().live_count(), 0)
	assert_eq(arena.enemy_layer().live_count(), 0)
	assert_eq(int(_main.get("full_reads")), full_before, "Hidden cadence must not query normal read model.")
	assert_false(game.set_time_scale(99).accepted)
	_main.call("_process", 0.3)
	assert_eq(int(_main.get("full_reads")), full_before, "Rejection also does not build normal model.")
	for speed: int in [2, 3, 4, 1]:
		await _press("SimulationCycleSpeed")
		assert_eq(game.time_scale, speed)
	assert_eq(int(_main.get("full_reads")), full_before)
	assert_true(await _press("SimulationReturnToMenu"))
	# The save may complete asynchronously. Poll the same actual parent path.
	for frame: int in 300:
		if game.app_state == MvpGame.AppState.MENU:
			break
		_main.call("_process", 0.016)
		await get_tree().process_frame
	_main.call("_process", 0.0)
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_false(panel.is_visible_in_tree())
	assert_true(game.state_changed.is_connected(Callable(_main, "_on_state_changed")))


func test_simulation_suspend_resume_settles_once() -> void:
	if not _guard():
		return
	var game := await _launch()
	assert_true(game.equip(&"item_1", game._v101.revision()).accepted)
	# Seed only the measured farm history with the same valid wire fixture as
	# the offline runtime tests; the actual suspend, receipt and resume below
	# go through the production scene and durable store.
	var candidate := game._v101.snapshot()
	var row: Dictionary = candidate.characters[String(game._v101.selected_id())]
	_area_01_cleared(row)
	row.level = 30
	row.earned_attribute_points = AttributeAllocation.earned_for(30, AttributeAllocation.BASE)
	row.unspent_attribute_points = row.earned_attribute_points
	for i: int in 5:
		V101ProfileRuntime.Offline.record(row.offline, "area_01", [16092, 92, 21], 2580)
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	_main.set("_quit_checkpointed", true)
	_main.free()
	_view.free()
	game = await _launch()
	var utc := [int(Time.get_unix_time_from_system()) + 10]
	var uptime := [1000]
	game._v101.offline.utc_now = func(): return utc[0]
	game._v101.offline.uptime = func(): return uptime[0]
	await _press("StartRun")
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_true(game.director.run.farm)
	if not await _press("EnterSimulation"):
		return
	var before := game.get_simulation_dashboard_model()
	var anchor: int = utc[0]
	_main.notification(NOTIFICATION_APPLICATION_PAUSED)
	assert_true(_main.get("_suspended"))
	assert_false(game.clock().is_processing())
	var old := game._v101.snapshot()
	utc[0] += 3600
	uptime[0] += 3600000
	_main.notification(NOTIFICATION_APPLICATION_RESUMED)
	await wait_process_frames(2)
	assert_true(is_instance_valid(_main.get("_away_panel")))
	assert_false(game.clock().is_processing(), "No clock resumes behind the away acknowledgement.")
	var paid := game._v101.snapshot()
	var id: String = String(game._v101.selected_id())
	assert_eq(int(paid.characters[id].wallet.gold) - int(old.characters[id].wallet.gold), 3780)
	assert_eq(int(paid.characters[id].wallet.cogs) - int(old.characters[id].wallet.cogs), 864)
	assert_eq(paid.offline_clock.last_grant_id, "offline|%d" % anchor)
	assert_eq(paid.offline_clock.recipient, id)
	assert_true(await _press("CloseAway"))
	game.clock().set_process(false) # Continue deterministic manual delivery.
	assert_false(_main.get("_suspended"))
	assert_eq(game.get_simulation_dashboard_model().attempt_id, before.attempt_id)
	assert_eq(game.get_simulation_dashboard_model().session.gross_xp, before.session.gross_xp,
		"Away earnings are not fabricated as farm combat earnings.")
	_main.notification(NOTIFICATION_APPLICATION_RESUMED)
	assert_eq(game._v101.snapshot(), paid, "A repeated resume does not pay again.")
	assert_true((_main.find_child("SimulationDashboard", true, false) as Control).is_visible_in_tree())
	var durable := game.profile_store.capture_verified_v101_primary(ValidationResult.new())
	assert_not_null(durable)
	assert_eq(durable.data().offline_clock.last_grant_id, paid.offline_clock.last_grant_id)


## Same underlying product route, valid cold save staged at a known authored
## encounter; only progression is prepared, no enemy HP/intent/action injection.
func _area_route(wave: int, weapon: StringName = &"item_1") -> MvpGame:
	var game := await _launch()
	assert_true(game.equip(weapon, game._v101.revision()).accepted)
	var candidate := game._v101.snapshot()
	var row: Dictionary = candidate.characters[String(game._v101.selected_id())]
	_area_01_cleared(row)
	row.level = 30
	row.earned_attribute_points = AttributeAllocation.earned_for(30, AttributeAllocation.BASE)
	row.unspent_attribute_points = row.earned_attribute_points
	row.world_progress.areas.area_02.next_wave = wave
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	_main.set("_quit_checkpointed", true)
	_main.free()
	_view.free()
	game = await _launch()
	assert_true(game.select_area(&"area_02").accepted)
	await wait_process_frames(2)
	await _press("StartRun")
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(game.get_simulation_dashboard_model().wave, wave)
	return game


func _pointer_press(node_name: String) -> bool:
	# A newly visible container control must have completed actual layout before
	# sampling its rendered pointer target.
	await wait_process_frames(2)
	var button := _button(node_name)
	assert_not_null(button, node_name + " reachable")
	if button == null:
		return false
	var center := button.get_global_rect().get_center()
	var physical := _view.get_stretch_transform() * center
	assert_true(Rect2(Vector2.ZERO, Vector2(_view.size)).has_point(physical))
	assert_true(button.is_visible_in_tree() and not button.disabled, node_name + " usable")
	if not button.is_visible_in_tree() or button.disabled:
		return false
	var hover := InputEventMouseMotion.new()
	hover.position = center
	hover.global_position = center
	_view.push_input(hover, true)
	await wait_process_frames(2)
	for down: bool in [true, false]:
		var pointer := InputEventMouseButton.new()
		pointer.position = center
		pointer.global_position = center
		pointer.button_index = MOUSE_BUTTON_LEFT
		pointer.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		pointer.pressed = down
		_view.push_input(pointer, true)
		await wait_process_frames(2)
	return true


func _until_visual(game: MvpGame, key: String, matches: Callable, limit: int) -> Dictionary:
	for i: int in limit:
		var cues := game.snapshot_visual_state()
		if cues.status == &"ok":
			for row: Dictionary in cues[key]:
				if matches.call(row, cues.resolved_tick):
					return cues
		if game.app_state != MvpGame.AppState.RUNNING:
			break
		game.step()
	return {}


func _assert_scope_unchanged(game: MvpGame, before: Dictionary, profile: Dictionary) -> void:
	var after := game.get_simulation_dashboard_model()
	for key: String in ["generation", "attempt_id", "tick", "time_scale", "selected_character_id"]:
		assert_eq(after[key], before[key], key)
	assert_eq(game._v101.snapshot(), profile)


func _assert_restored_actors(game: MvpGame, arena: ArenaView) -> void:
	var snapshot := game.snapshot()
	assert_true(arena.visible)
	assert_ne(arena.process_mode, Node.PROCESS_MODE_DISABLED)
	assert_eq(arena.drawn_actor_count(), snapshot.actors.size())
	assert_true(game.state_changed.is_connected(Callable(_main, "_on_state_changed")))
	assert_true(game.simulation_advanced.is_connected(Callable(_main, "_on_simulation_advanced")))
	assert_true(game.combat_events_resolved.is_connected(Callable(_main, "_on_combat_events_resolved")))
	assert_true(game.clock().frame_advanced.is_connected(arena.present_frame))
	for entry: CombatantSnapshot in snapshot.actors:
		if entry.team == Combatant.Team.ENEMY:
			var enemy := arena.enemy_layer().view_for(entry.actor.actor)
			assert_not_null(enemy)
			if enemy != null:
				assert_eq(enemy.position, entry.actor.position)
		else:
			var rig := arena.get("_player_rig") as Node2D
			assert_not_null(rig)
			if rig != null:
				assert_eq(rig.position, entry.actor.position)


func test_simulation_restores_current_matron_warning_and_zone_without_replay() -> void:
	if not _guard():
		return
	var game := await _area_route(21)
	assert_true(await _pointer_press("EnterSimulation"))
	var warning := await _until_visual(game, "areas", func(row: Dictionary, now: int) -> bool:
		return row.source_team == Combatant.Team.ENEMY and row.kind == &"warning" \
			and row.action_def_id == &"v101_mire_matron_lob" and now > row.area_warning_tick + 5, 1200)
	assert_false(warning.is_empty(), "Actual Matron starts a legal current warning.")
	if warning.is_empty():
		return
	var before := game.get_simulation_dashboard_model()
	var profile := game._v101.snapshot()
	var arena: ArenaView = _main.get("_arena_view")
	assert_true(await _pointer_press("SimulationReturnNormal"))
	_assert_scope_unchanged(game, before, profile)
	_assert_restored_actors(game, arena)
	# Actual repeated area offsets, not a single placeholder shape or age zero.
	var oversized := warning.duplicate()
	var synthetic: Array[Dictionary] = []
	# Structural limit only, not a fabricated legal gameplay path.
	for i: int in 33:
		synthetic.append(warning.areas[0])
	oversized["areas"] = synthetic
	assert_false(arena.can_restore_current(oversized, game.time_scale), "Never partially restore an oversized danger pool.")
	var slot_count := 0
	for area: Dictionary in warning.areas:
		if area.source_team == Combatant.Team.ENEMY:
			slot_count += maxi(1, area.area_shape.offsets.size())
	var slots: Array = arena.telegraph_layer().active_slots()
	assert_eq(slots.size(), slot_count)
	if not slots.is_empty():
		assert_gt(slots[0].progress, 0.0, "Current elapsed warning, no historical START replay.")
		assert_false(slots[0].shelter_tip)
	assert_eq(arena.fx_layer().count_kind(FxEffect.Kind.CAST), 0)
	assert_true(await _pointer_press("EnterSimulation"))
	var zone := await _until_visual(game, "areas", func(row: Dictionary, now: int) -> bool:
		return row.source_team == Combatant.Team.ENEMY and row.kind == &"zone" \
			and now > row.zone_start_tick + 5, 500)
	assert_false(zone.is_empty(), "Actual Matron ground zone survives its carrier action.")
	if zone.is_empty():
		return
	before = game.get_simulation_dashboard_model()
	profile = game._v101.snapshot()
	assert_true(await _pointer_press("SimulationReturnNormal"))
	_assert_scope_unchanged(game, before, profile)
	_assert_restored_actors(game, arena)
	var restored := arena.telegraph_layer().active_slots().filter(func(slot): return slot.zone_live)
	assert_gt(restored.size(), 0)
	assert_eq(arena.fx_layer().count_kind(FxEffect.Kind.CAST), 0)


func _hostile_flight_ids(cues: Dictionary) -> Array[Vector2i]:
	var ids: Array[Vector2i] = []
	for row: Dictionary in cues.get("flights", []):
		if row.source_team == Combatant.Team.ENEMY:
			ids.append(Vector2i(int(row.action_instance_id), maxi(0, int(row.impact_index))))
	return ids


func _visible_flights(arena: ArenaView) -> Array[Vector2i]:
	var ids: Array[Vector2i] = []
	for effect: Dictionary in arena.fx_layer().live_effects():
		if effect.kind == FxEffect.Kind.BOLT and effect.has("action_instance_id"):
			ids.append(Vector2i(int(effect.action_instance_id), maxi(0, int(effect.get("impact_index", 0)))))
	return ids


func test_simulation_restores_current_hostile_projectile_with_same_visible_identity() -> void:
	if not _guard():
		return
	var game := await _area_route(3)
	var flight := await _until_visual(game, "flights", func(row: Dictionary, now: int) -> bool:
		return row.source_team == Combatant.Team.ENEMY and now > row.release_tick + 2, 2400)
	assert_false(flight.is_empty(), "Actual Spitter projectile before contact.")
	if flight.is_empty():
		return
	var arena: ArenaView = _main.get("_arena_view")
	assert_true(game.set_paused(true).accepted)
	_main.call("_process", 0.0)
	var prior := _visible_flights(arena)
	var hostile := _hostile_flight_ids(flight)
	assert_true(prior.any(func(id: Vector2i): return id in hostile), "Matched Normal displayed an actual hostile flight.")
	assert_true(await _pointer_press("EnterSimulation"))
	var before := game.get_simulation_dashboard_model()
	var profile := game._v101.snapshot()
	assert_true(await _pointer_press("SimulationReturnNormal"))
	_assert_scope_unchanged(game, before, profile)
	_assert_restored_actors(game, arena)
	var after := _visible_flights(arena)
	for id: Vector2i in prior:
		if id in hostile:
			assert_true(id in after, "No newly omitted visible hostile flight %s" % str(id))
	for effect: Dictionary in arena.fx_layer().live_effects():
		if effect.kind == FxEffect.Kind.BOLT and Vector2i(int(effect.get("action_instance_id", -1)),
				maxi(0, int(effect.get("impact_index", 0)))) in hostile:
			assert_gt(float(effect.age), 0.0, "Restored actual age, not a new launch.")
	assert_eq(arena.fx_layer().count_kind(FxEffect.Kind.CAST), 0)
	assert_true(game.presentation_paused())
	assert_true(game.set_paused(false).accepted)
	_main.call("_process", 0.0)
	# Follow the same already admitted hostile identity through actual expiry/contact.
	var identity: Vector2i = hostile[0]
	for i: int in 150:
		if not _hostile_flight_ids(game.snapshot_visual_state()).has(identity):
			break
		game.step()
	assert_false(_hostile_flight_ids(game.snapshot_visual_state()).has(identity))
	assert_false(_visible_flights(arena).has(identity), "Actual terminal row/expiry retires the restored BOLT.")


func _hidden_player_action(game: MvpGame, family: StringName, after_first: bool) -> Dictionary:
	return _until_visual(game, "actions", func(row: Dictionary, now: int) -> bool:
		var count := maxi(1, row.planned_impact_ticks.size())
		return row.source_team == Combatant.Team.PLAYER and row.origin_family_id == family \
			and row.action_def_id == V101W2TrialWeaponDefinitions.active_id(family) \
			and row.next_release_tick > now and row.next_impact_index < count \
			and (row.next_impact_index > 0 if after_first else row.next_impact_index == 0), 2400)


func _matching_player_action(cues: Dictionary, family: StringName) -> Dictionary:
	for row: Dictionary in cues.get("actions", []):
		if row.source_team == Combatant.Team.PLAYER and row.origin_family_id == family:
			return row
	return {}


func _future_contact(game: MvpGame, action: Dictionary, release: bool) -> SimEvent:
	for i: int in 180:
		var result := game.step()
		if result == null:
			break
		for event: SimEvent in result.events:
			if event.action_sequence != int(action.action_instance_id) or event.actor.actor_id != int(action.actor_id):
				continue
			if event.type == (SimEvent.PROJECTILE_RELEASED if release else SimEvent.ATTACK_HIT):
				return event
	return null


func test_simulation_restores_dagger_future_contact_without_old_hit() -> void:
	if not _guard():
		return
	var game := await _area_route(21, &"item_5")
	assert_true(await _pointer_press("EnterSimulation"))
	var cues := _hidden_player_action(game, &"dagger", true)
	assert_false(cues.is_empty(), "Genuine multi-hit active after a hidden prior contact.")
	if cues.is_empty():
		return
	var action := _matching_player_action(cues, &"dagger")
	assert_gt(int(action.next_impact_index), 0)
	# The narrow adapter is independently fenced to a real current owner scope.
	var probe := DaggerCue.new()
	probe.bind(ActorRef.create(int(cues.generation), int(action.actor_id)),
		int(cues.attempt_id), StringName(cues.character_id),
		WeaponLooks.find_trial_look(&"w2_trial_v2_dagger", &"dagger", &"weapon"))
	var stale := cues.duplicate()
	stale["attempt_id"] = int(cues.attempt_id) + 1
	stale.make_read_only()
	assert_false(probe.hydrate_current(action, stale, int(cues.resolved_tick)))
	assert_true(probe.hydrate_current(action, cues, int(cues.resolved_tick)))
	assert_false(probe.hydrate_current(action, cues, int(cues.resolved_tick)), "No duplicate admission.")
	assert_true(await _pointer_press("SimulationReturnNormal"))
	var arena: ArenaView = _main.get("_arena_view")
	var rig = arena.get("_player_rig")
	assert_not_null(rig)
	if rig == null:
		return
	assert_eq(rig.dagger_contact_index(), -1, "No fabricated previous contact.")
	var next := _future_contact(game, action, false)
	assert_not_null(next, "Actual same action has a later contact.")
	if next != null:
		assert_gt(next.applied_damage, 0)
		assert_eq(next.impact_index, action.next_impact_index)
		assert_eq(rig.dagger_contact_index(), next.impact_index, "Restored cue accepts the actual future ordinal.")


func test_simulation_restores_paired_future_contact_after_hidden_windup() -> void:
	if not _guard():
		return
	var game := await _area_route(21, &"item_4")
	assert_true(await _pointer_press("EnterSimulation"))
	var cues := _hidden_player_action(game, &"gloves", false)
	assert_false(cues.is_empty(), "Actual paired weapon windup.")
	if cues.is_empty():
		return
	var action := _matching_player_action(cues, &"gloves")
	assert_true(await _pointer_press("SimulationReturnNormal"))
	var rig = (_main.get("_arena_view") as ArenaView).get("_player_rig")
	assert_not_null(rig)
	if rig == null:
		return
	assert_false(rig.gloves_contact_now())
	var next := _future_contact(game, action, false)
	assert_not_null(next)
	if next != null:
		assert_gt(next.applied_damage, 0)
		assert_true(rig.gloves_contact_now(), "Only the later actual contact drives the pose.")


func test_simulation_restores_shooter_future_release_without_recoil_replay() -> void:
	if not _guard():
		return
	var game := await _area_route(21, &"item_2")
	assert_true(game.set_time_scale(4).accepted)
	assert_true(await _pointer_press("EnterSimulation"))
	var cues := _hidden_player_action(game, &"slingshot", true)
	assert_false(cues.is_empty(), "Genuine later shot pending in an admitted player's active.")
	if cues.is_empty():
		return
	var action := _matching_player_action(cues, &"slingshot")
	assert_true(await _pointer_press("SimulationReturnNormal"))
	var arena: ArenaView = _main.get("_arena_view")
	var rig = arena.get("_player_rig")
	assert_not_null(rig)
	if rig == null:
		return
	assert_ne(rig.rendered_motion_id(), "slingshot_recoil", "No old launch recoil.")
	assert_eq(arena.fx_layer().count_kind(FxEffect.Kind.CAST), 0)
	var next := _future_contact(game, action, true)
	assert_not_null(next)
	if next != null:
		assert_eq(next.impact_index, action.next_impact_index)
		assert_eq(rig.rendered_motion_id(), "slingshot_recoil", "The actual future release alone drives the recoil.")
		assert_true(_visible_flights(arena).has(Vector2i(next.action_sequence, maxi(0, next.impact_index))))


func test_simulation_respects_modal_refusal_and_terminal_retry() -> void:
	if not _guard():
		return
	var game := await _start_product()
	await _press("OpenLoopSettings")
	_main.call("_enter_simulation")
	assert_false(_main.get("_simulation_active"), "Open settings cannot disappear beneath mode entry.")
	await _press("LoopSettingsClose")
	assert_true(await _pointer_press("EnterSimulation"))
	var before := game.get_simulation_dashboard_model()
	_die(game)
	assert_true(_main.get("_simulation_active"))
	assert_true(_button("SimulationRetryWave").is_visible_in_tree())
	assert_true(await _pointer_press("SimulationRetryWave"))
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_gt(int(game.get_simulation_dashboard_model().attempt_id), int(before.attempt_id))
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	_view.push_input(cancel, true)
	await wait_process_frames(4)
	assert_false(_main.get("_simulation_active"), "Actual Escape returns to current normal run.")
	_assert_restored_actors(game, _main.get("_arena_view"))


func _dashboard_value(key: String) -> String:
	var label := _main.find_child("SimulationValue_" + key, true, false) as Label
	assert_not_null(label)
	return "" if label == null else label.text


func test_simulation_dashboard_distinguishes_incomplete_breakdowns_from_current_wallet() -> void:
	if not _guard():
		return
	var game := await _start_product()
	assert_true(await _pointer_press("EnterSimulation"))
	var model := game.get_simulation_dashboard_model()
	# Presentation-only mixed witness: actual owner facts detached from the
	# product, with deliberately uncertain batch breakdowns. No payout writes.
	model.session.xp_breakdown_complete = false
	model.session.currency_complete = false
	model.session.gross_xp = 200
	model.session.xp_applied = 50
	model.session.xp_reserve = 2
	model.session.xp_capped = 148
	model.session.xp_unknown_gross = 100
	model.session.direct_gold = 9
	model.session.direct_cogs = 3
	model.session.filtered_gold = 1
	model.session.filtered_cogs = 1
	model.session.capped_gold = 5
	model.session.capped_cogs = 2
	var dashboard := _main.find_child("SimulationDashboard", true, false)
	dashboard.call("update_model", model, "", false, true)
	assert_eq(_dashboard_value("gross_xp"), "2")
	assert_eq(_dashboard_value("xp_unknown_gross"), "1")
	for key: String in ["xp_applied", "xp_reserve", "xp_capped", "direct_gold", "direct_cogs", "filtered", "capped"]:
		assert_eq(_dashboard_value(key), "—", "Incomplete total is not presented as exact: " + key)
	assert_eq(_dashboard_value("wallet"), "%d / %d" % [model.wallet.gold, model.wallet.cogs])
	assert_eq(_dashboard_value("pack"), "%d / %d" % [model.pack_count, model.pack_limit])
	assert_true(game.get_simulation_dashboard_model().session.xp_breakdown_complete,
		"The synthetic UI witness did not mutate the owner.")


func test_simulation_perf_window_closes_before_restore_layout() -> void:
	if not _guard():
		return
	var game := await _start_product()
	assert_true(await _pointer_press("EnterSimulation"))
	var sampler = _main.get("_performance")
	for i: int in 5:
		game.step()
		_main.call("_process", 0.01)
	assert_gt(sampler.get("_perf_samples").size(), 0)
	_main.call("_request_normal_presentation")
	assert_eq(sampler.get("_perf_samples").size(), 0,
		"Hidden warmed sample window closes before any normal layout work.")
	_main.call("_process", 0.01)
	assert_eq(sampler.get("_perf_samples").size(), 0, "No mixed restore frame is sampled.")
	await wait_process_frames(4)
	assert_false(_main.get("_simulation_active"))


func _frontier_profile() -> MvpGame:
	var game := await _launch()
	assert_true(game.equip(&"item_1", game._v101.revision()).accepted)
	var candidate := game._v101.snapshot()
	var row: Dictionary = candidate.characters[String(game._v101.selected_id())]
	# Same validated rank-I frontier wire fixture as the session metrics gate.
	_both_cleared(row)
	for i: int in range(3, 9):
		var id := "area_%02d" % i
		row.world_progress.area_unlocks.append(id)
		row.world_progress.areas[id] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	row.class_id = "warrior"
	row.rank_id = "rank_1"
	row.level = 70
	row.earned_attribute_points = AttributeAllocation.earned_for(70, AttributeAllocation.RANK_1)
	row.unspent_attribute_points = row.earned_attribute_points
	row.skill_points = SkillPointLedger.earned_for(70, AttributeAllocation.RANK_1,
		V101ProfileSaveCodec.cleared_area_ids(row.world_progress))
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	_main.set("_quit_checkpointed", true)
	_main.free()
	_view.free()
	return await _launch()


func _frontier_boss() -> MvpGame:
	var game := await _frontier_profile()
	assert_true(game.select_area(&"area_07").accepted)
	assert_true(game.start_boss_rematch(game._v101.revision()).accepted)
	await wait_process_frames(2)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	return game


func test_simulation_authored_stag_fan_preserves_visible_tuples_and_holds_over_capacity() -> void:
	if not _guard():
		return
	var game := await _frontier_boss()
	var volley: Dictionary = {}
	for i: int in 1500:
		var cues := game.snapshot_visual_state()
		if cues.status == &"ok":
			var fan: Array = cues.flights.filter(func(row: Dictionary):
				return row.source_team == Combatant.Team.ENEMY and row.action_def_id == &"v101_weeping_stag_volley")
			if fan.size() == 5:
				volley = cues
				break
		if game.app_state != MvpGame.AppState.RUNNING:
			break
		game.step()
	assert_false(volley.is_empty(), "Five simultaneous actual authored boss projectiles.")
	if volley.is_empty():
		return
	var arena: ArenaView = _main.get("_arena_view")
	var hostile := _hostile_flight_ids(volley)
	var prior := _visible_flights(arena)
	assert_eq(hostile.size(), 5)
	assert_gt(prior.filter(func(id: Vector2i): return id in hostile).size(), 0)
	assert_true(await _pointer_press("EnterSimulation"))
	assert_true(await _pointer_press("SimulationReturnNormal"))
	_assert_restored_actors(game, arena)
	for id: Vector2i in hostile:
		assert_true(id in _visible_flights(arena), "Actual hostile fan tuple present at cap8.")
	assert_eq(arena.fx_layer().count_kind(FxEffect.Kind.CAST), 0)
	# Attempt the same legal five-flight moment while paused at the reduced cap.
	assert_true(game.set_time_scale(4).accepted)
	arena.set_reduced_effects(true)
	assert_true(game.set_paused(true).accepted)
	_main.call("_process", 0.0)
	assert_lte(arena.fx_layer().count_kind(FxEffect.Kind.BOLT), 2)
	assert_true(await _pointer_press("EnterSimulation"))
	var before := game.get_simulation_dashboard_model()
	var profile := game._v101.snapshot()
	var store := game.profile_store
	store.wait_async()
	var primary := store.save_directory + ProfileSaveStore.FILE_NAME
	var backup := store.save_directory + ProfileSaveStore.BACKUP_NAME
	var primary_bytes := FileAccess.get_file_as_bytes(primary)
	assert_false(primary_bytes.is_empty(), "The rematch has a durable primary.")
	var backup_bytes := FileAccess.get_file_as_bytes(backup)
	game.event_published.connect(func(event: Dictionary): _events.append(event))
	var language = preload("res://game/presentation/ui/shared/vietnamese.gd")
	var messages: Array[String] = [
		"Too many active threats to restore safely.",
		"Quá nhiều mối nguy để hiện lại trận an toàn.",
	]
	for locale: int in messages.size():
		language.apply(locale)
		assert_true(await _pointer_press("SimulationReturnNormal"))
		assert_true(_main.get("_simulation_active"))
		assert_false(arena.visible)
		assert_eq(arena.fx_layer().live_count(), 0)
		assert_true(game.presentation_paused())
		assert_null(game.step(), "Paused defer cannot deliver a combat step.")
		assert_eq(game.time_scale, 4)
		assert_true(arena.fx_layer().is_reduced())
		assert_eq(int(arena.current_restore_capacity(volley, game.time_scale).bolt_cap), 2)
		_assert_scope_unchanged(game, before, profile)
		var feedback := _main.find_child("SimulationFeedback", true, false) as Label
		assert_true(feedback.is_visible_in_tree())
		assert_eq(String(feedback.tr(feedback.text)), messages[locale])
	language.apply(0)
	assert_true(_events.is_empty(), "The refused presentation action emits no game event.")
	assert_eq(FileAccess.get_file_as_bytes(primary), primary_bytes)
	assert_eq(FileAccess.get_file_as_bytes(backup), backup_bytes)

	if not await _pointer_press("SimulationResume"):
		return
	assert_false(game.presentation_paused(), "The dashboard Resume control unpauses the same fight.")
	var current := {}
	for i: int in 150:
		if game.step() == null:
			break
		var cues := game.snapshot_visual_state()
		if arena.can_restore_current(cues, game.time_scale):
			current = cues
			break
	assert_false(current.is_empty(), "Actual resumed combat clears enough of the volley.")
	if current.is_empty():
		return
	assert_gt(int(current.next_tick), int(before.tick))
	assert_eq(int(current.attempt_id), int(before.attempt_id))
	assert_true(_main.get("_simulation_active"), "Capacity clearing does not auto-return.")
	assert_false(arena.visible)
	assert_true(game.set_paused(true).accepted)
	var retry_before := game.get_simulation_dashboard_model()
	var retry_profile := game._v101.snapshot()
	store.wait_async()
	primary_bytes = FileAccess.get_file_as_bytes(primary)
	backup_bytes = FileAccess.get_file_as_bytes(backup)
	_events.clear()
	assert_true(await _pointer_press("SimulationReturnNormal"))
	assert_false(_main.get("_simulation_active"))
	_assert_scope_unchanged(game, retry_before, retry_profile)
	_assert_restored_actors(game, arena)
	assert_true(game.presentation_paused())
	assert_eq(game.time_scale, 4)
	assert_true(arena.fx_layer().is_reduced())
	assert_eq(int(arena.current_restore_capacity(current, game.time_scale).bolt_cap), 2)
	var expected := _hostile_flight_ids(current)
	var actual := _visible_flights(arena)
	for identity: Vector2i in expected:
		assert_true(identity in actual, "Every still-active hostile tuple is visible.")
	var current_ids: Array[Vector2i] = []
	for row: Dictionary in current.flights:
		current_ids.append(Vector2i(int(row.action_instance_id), maxi(0, int(row.impact_index))))
	for identity: Vector2i in actual:
		assert_true(identity in current_ids, "Only an authoritative current tuple may be visible.")
	assert_eq(actual.size(), mini(current_ids.size(), 2))
	var ground := arena.telegraph_layer().active_slots()
	assert_false(ground.is_empty(), "The cleared volley still leaves a real ground danger to restore.")
	assert_eq(ground.size(), int(arena.current_restore_capacity(current, game.time_scale).required_ground_slots))
	for slot in ground:
		assert_true(current.areas.any(func(row: Dictionary) -> bool:
			return row.source_team == Combatant.Team.ENEMY and int(row.action_instance_id) == slot.sequence))
		assert_false(slot.shelter_tip, "Silent return cannot replay the shelter cue.")
	assert_eq(arena.fx_layer().count_kind(FxEffect.Kind.CAST), 0)
	assert_true(_events.is_empty(), "Manual return emits no game event or reward.")
	assert_eq(FileAccess.get_file_as_bytes(primary), primary_bytes)
	assert_eq(FileAccess.get_file_as_bytes(backup), backup_bytes)
	print("SIMULATION_STAG_MANUAL_RETURN held_at=", before.tick, " retry_at=", retry_before.tick,
		" same_attempt=", retry_before.attempt_id, " current_hostile=", expected.size(),
		" visible_bolts=", actual.size())


func test_simulation_save_refusal_preserves_live_run_and_durable_retry() -> void:
	if not _guard():
		return
	var game := await _start_product()
	assert_true(await _pointer_press("EnterSimulation"))
	for i: int in 3600:
		if game.get_simulation_dashboard_model().session.get("kills", 0) > 0:
			break
		game.step()
	assert_gt(int(game.get_simulation_dashboard_model().session.get("gross_xp", 0)), 0)
	game.profile_store.wait_async()
	var durable := game.profile_store.capture_verified_v101_primary(ValidationResult.new())
	assert_not_null(durable)
	var before := game.get_simulation_dashboard_model()
	var reads: int = _main.get("full_reads")
	game.profile_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	assert_true(await _pointer_press("SimulationReturnToMenu"))
	game.profile_store.fault_hook = Callable()
	assert_true(_main.get("_simulation_active"))
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(game.get_simulation_dashboard_model().attempt_id, before.attempt_id)
	assert_eq(game.get_simulation_dashboard_model().tick, before.tick)
	assert_eq(int(_main.get("full_reads")), reads)
	var feedback := _main.find_child("SimulationFeedback", true, false) as Label
	assert_string_contains(feedback.text, "Try Return to Menu again.")
	var persisted := game.profile_store.capture_verified_v101_primary(ValidationResult.new())
	assert_not_null(persisted)
	assert_eq(persisted.data(), durable.data(), "Failed replacement did not corrupt the old durable primary.")
	assert_true(await _pointer_press("SimulationReturnToMenu"))
	await wait_process_frames(3)
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_false(_main.get("_simulation_active"))
	assert_true(game.state_changed.is_connected(Callable(_main, "_on_state_changed")))
	assert_eq(String(_main.get("_feedback")), "Returned to menu. Progress saved automatically.",
		"Fresh explicit successful save feedback survives deferred menu presentation.")


func test_simulation_intermission_and_auto_retry_preserve_current_attempt_scope() -> void:
	if not _guard():
		return
	var game := await _start_product()
	assert_true(await _pointer_press("EnterSimulation"))
	# Actual director completes the rest boundary. Controlled lethal blows
	# shorten this lifecycle fixture; no phase setter or fake event.
	assert_true(_win_until(game, func(): return game.get_simulation_dashboard_model().run_phase == "INTERMISSION", 3600))
	var rest := game.get_simulation_dashboard_model()
	var profile := game._v101.snapshot()
	assert_true(await _pointer_press("SimulationReturnNormal"))
	_assert_scope_unchanged(game, rest, profile)
	assert_eq(game.get_simulation_dashboard_model().run_phase, "INTERMISSION")
	_assert_restored_actors(game, _main.get("_arena_view"))
	assert_true(await _pointer_press("EnterSimulation"))
	var reads: int = _main.get("full_reads")
	var old := game.get_simulation_dashboard_model()
	_die(game)
	assert_eq(game.get_simulation_dashboard_model().session.deaths, 1)
	# Functional real countdown at declared delta, not a wall-clock benchmark.
	for i: int in 16:
		_main.call("_process", 0.25)
		if game.app_state == MvpGame.AppState.RUNNING:
			break
		await get_tree().process_frame
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_true(_main.get("_simulation_active"))
	assert_eq(int(_main.get("full_reads")), reads)
	var now := game.get_simulation_dashboard_model()
	assert_gt(int(now.attempt_id), int(old.attempt_id))
	assert_eq(now.session.deaths, 1)
	assert_eq(now.session.attempt_id, now.attempt_id)
	assert_true(await _pointer_press("SimulationReturnNormal"))
	_assert_restored_actors(game, _main.get("_arena_view"))


func test_simulation_rift_terminal_returns_to_actual_menu_without_extra_action() -> void:
	if not _guard():
		return
	var game := await _frontier_profile()
	assert_true(game.start_rift(1, game._v101.revision()).accepted)
	await wait_process_frames(2)
	assert_true(await _pointer_press("EnterSimulation"))
	assert_true(await _pointer_press("SimulationCycleSpeed"))
	assert_eq(game.time_scale, 2)
	assert_string_contains(String(_main.get("_feedback")), "Speed set")
	var player := game._player
	# Controlled lethal blow in the real Rift route (failure has priority).
	var lethal := false
	for i: int in 64:
		if _strike(game, ActorRef.create(player.generation, 999999), player):
			lethal = true
			break
	assert_true(lethal)
	game.step()
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	await wait_process_frames(3)
	assert_false(_main.get("_simulation_active"))
	assert_false((_main.get("_arena_view") as ArenaView).visible)
	assert_true(game.state_changed.is_connected(Callable(_main, "_on_state_changed")))
	assert_eq(game.get_simulation_dashboard_model().generation, -1)
	assert_true(game.get_simulation_dashboard_model().session.frozen)
	assert_eq(game.last_message, "Void Rift ended. Return to Void Threshold Farm.")
	assert_false(String((_main.get("_status") as Label).text).contains("Speed set"),
		"An automatic terminal menu must not retain transient hidden speed feedback.")


func test_simulation_dashboard_cards_and_controls_fit_en_vi_720_and_1080() -> void:
	if not _guard():
		return
	var game := await _start_product()
	var entry := _button("EnterSimulation")
	# V101-D119: one of the icon buttons of the utility row, with a drawn chart glyph and a tooltip.
	assert_eq([entry.text, entry.tooltip_text], ["", "Simulation"])
	var glyph := entry.get_child(0) as Control
	assert_not_null(glyph, "Entry shows its glyph.")
	assert_true(entry.get_global_rect().grow(0.5).encloses(glyph.get_global_rect()), "The glyph stays in the button.")
	assert_gte(minf(entry.size.x, entry.size.y), 44.0, "A full-size target.")
	var prior_locale := TranslationServer.get_locale()
	for dims: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		_view.size = dims
		for locale: int in [0, 1]:
			preload("res://game/presentation/ui/shared/vietnamese.gd").apply(locale)
			await wait_process_frames(4)
			entry = _button("EnterSimulation")
			assert_not_null(entry)
			assert_eq(entry.text, "")
			assert_eq(entry.tooltip_text, "Simulation")
			var expected := "Simulation" if locale == 0 else "Mô phỏng"
			assert_eq(entry.tr(entry.tooltip_text), expected)
			assert_eq(entry.accessibility_name, expected, "The icon-only entry has a localized spoken name.")
			var glyphs := 0
			for child: Node in entry.get_children():
				if child is CombatHudScript.ChartGlyph:
					glyphs += 1
					assert_true(child.is_visible_in_tree())
					assert_eq(child.mouse_filter, Control.MOUSE_FILTER_IGNORE)
					assert_true(entry.get_global_rect().grow(0.5).encloses(child.get_global_rect()))
			assert_eq(glyphs, 1)
			assert_gte(minf(entry.size.x, entry.size.y), 44.0)
	TranslationServer.set_locale(prior_locale)
	assert_true(await _pointer_press("EnterSimulation"))
	var dashboard := _main.find_child("SimulationDashboard", true, false) as Control
	var widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
	var language = preload("res://game/presentation/ui/shared/vietnamese.gd")
	for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		_view.size = resolution
		for locale: int in [0, 1]:
			language.apply(locale)
			await wait_process_frames(4)
			var scope := "%s %s" % [resolution, TranslationServer.get_locale()]
			var card_rects: Array[Rect2] = []
			var card_nodes: Array[Control] = []
			for value: Label in dashboard.find_children("SimulationValue_*", "Label", true, false):
				assert_true(value.is_visible_in_tree(), scope + " " + String(value.name))
				var row := value.get_parent() as HBoxContainer
				var card := row.get_parent() as Control
				var content := card.get_global_rect()
				var caption := row.get_child(0) as Label
				assert_true(content.grow(0.1).encloses(value.get_global_rect()), scope + " value inside card")
				assert_true(content.grow(0.1).encloses(caption.get_global_rect()), scope + " caption inside card")
				assert_false(value.get_global_rect().intersects(caption.get_global_rect()), scope + " caption/value separate")
				assert_gte(value.size.y + 0.1, value.get_minimum_size().y, scope + " value text height")
				assert_gte(caption.size.y + 0.1, caption.get_minimum_size().y, scope + " caption text height")
				if card not in card_nodes:
					card_nodes.append(card)
					# The actual shared SurfaceStack draws outside its layout bounds.
					var bleed: Vector2 = widgets.PANEL_BLEED
					card_rects.append(Rect2(content.position - bleed, content.size + bleed * 2.0))
			assert_eq(card_rects.size(), 3, scope + " exactly three visible cards")
			for i: int in card_rects.size():
				assert_true(dashboard.get_global_rect().grow(0.1).encloses(card_rects[i]), scope + " painted card in dashboard")
				for j: int in range(i + 1, card_rects.size()):
					assert_false(card_rects[i].intersects(card_rects[j]), scope + " painted cards must not occlude adjacent values")
			for name: String in ["SimulationReturnNormal", "SimulationCycleSpeed", "SimulationReturnToMenu"]:
				var button := _button(name)
				var rect := button.get_global_rect()
				assert_gt(button.get_theme_constant("icon_max_width"), 0, scope + " bounded icon " + name)
				assert_lte(button.get_theme_constant("icon_max_width"), 28, scope + " compact icon " + name)
				assert_gte(rect.size.y, 44.0, scope + " usable button " + name)
				assert_true(dashboard.get_global_rect().encloses(rect), scope + " button stays visible")
				for paint: Rect2 in card_rects:
					assert_false(paint.intersects(rect), scope + " card/button do not overlap")
	language.apply(0)
	assert_true(await _pointer_press("SimulationReturnNormal"))
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)


func test_auto_run_has_its_own_icon_and_the_wave_phase_names_its_number() -> void:
	if not _guard():
		return
	var game := await _start_product()
	var opener := _button("OpenLoopSettings")
	assert_not_null(opener)
	if opener == null:
		return
	assert_eq(opener.icon, IconRegistry.texture("auto_run"))
	assert_eq(opener.icon.resource_path, "res://assets/ui/icons/icon_auto_run.svg")
	assert_ne(opener.icon, IconRegistry.texture("retry"), "not the replay arrow")
	await _press("EnterSimulation")
	var model := game.get_simulation_dashboard_model()
	assert_eq(model.run_phase, "WAVE")
	var status := _main.find_child("SimulationRunStatus", true, false) as Label
	var phase := status.get_parent().get_child(2) as Label
	assert_eq(phase.text, "WAVE %02d / %02d" % [model.wave, model.wave_total])
	assert_gt(int(model.wave), 0)
