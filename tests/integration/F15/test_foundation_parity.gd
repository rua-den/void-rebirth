extends GutTest
## Same deterministic fixture with real default controllers, observer off/on and
## 1x/2x/4x. Record actual HP/position/cooldown/target, ordered combat events,
## rewards and durable terminal state. A test-only forced death bounds the run.
## No Godot scene or alternative combat implementation participates.

const SEED: int = 648371
const COMBAT_TICKS: int = 120


func _record_trace(class_id: StringName, speed: int, observe: bool) -> Dictionary:
	var folder := "user://foundation_parity_%s_%d_%s_%d" % [class_id, speed, str(observe), Time.get_ticks_usec()]
	var game := MvpGame.new(ProfileSaveStore.create(folder))
	var trace: Array[String] = []
	var published: Array[Dictionary] = []
	var observed := {"snapshots": 0, "events": 0}
	assert_true(game.initialize().has_profile())
	assert_true(game.select_character(class_id).accepted)
	game._character_record(class_id)["run_seed"] = SEED
	game.director.schedule_override = [WaveEntry.create(&"w1c0s0", &"grunt", 1)]
	game.director.schedule_override[0].edge = ArenaDefinition.EDGE_TOP
	game.director.schedule_override[0].t = 0.5
	game.event_published.connect(func(event: Dictionary) -> void: published.append(event.duplicate(true)))
	if observe:
		game.simulation_advanced.connect(func(_snapshot: SimulationSnapshot) -> void: observed["snapshots"] += 1)
		game.combat_events_resolved.connect(func(rows: Array[Dictionary]) -> void: observed["events"] += rows.size())
	assert_true(game.set_time_scale(speed).accepted)
	assert_true(game.start_run().accepted)
	var enemy: ActorRef = game.session.spawner().actor_for(&"w1c0s0")
	assert_false(enemy.is_none())
	if enemy.is_none():
		game.stop_run()
		game.session.dispose()
		return {}
	# Matched initial state: a single real grunt in reach for both classes.
	game.session.host()._find(enemy).position = Vector2(20, 0)
	var record_step := func(result: StepResult) -> void:
		var parts := PackedStringArray([F03Fixtures.fingerprint(game.snapshot())])
		for event: SimEvent in result.events:
			parts.append(F03Fixtures.event_line(event))
		for rejection: IntentRejection in result.rejections:
			parts.append("rej:%s:%s" % [rejection.actor.label(), rejection.code])
		trace.append(" ; ".join(parts))
	game.session.stepped.connect(record_step)
	for _frame: int in range(COMBAT_TICKS / speed):
		game.clock().advance_frame(1.0 / 60.0)
	assert_eq(game.session.host().tick(), COMBAT_TICKS, "same authoritative tick boundary")
	assert_eq(trace.size(), COMBAT_TICKS)
	assert_true(published.any(func(event: Dictionary) -> bool: return event.get("type") == "enemy_reward"), "real kill and reward before the forced terminal")
	assert_true(trace.any(func(line: String) -> bool: return "attack_hit" in line), "real authoritative attack")
	assert_eq(game.director.run.phase, ConquestRun.Phase.INTERMISSION, "forced terminal exercises already-completed scope cleanup")
	var player: ActorCombatState = game._player_state()
	assert_not_null(player)
	if player != null:
		# Not a balance test: force the same final death after genuine combat.
		player._hp = 0
		game.clock().advance_frame(1.0 / 60.0)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_false(game.session.is_running())
	assert_eq(trace.size(), COMBAT_TICKS + 1)
	assert_true(trace[-1].contains("actor_died"))
	if observe:
		assert_eq(int(observed["snapshots"]), COMBAT_TICKS + 1)
		assert_gt(int(observed["events"]), 0)
	var model: Dictionary = game.get_read_model()
	var saved: SaveLoadResult = game.profile_store.load_snapshot()
	assert_true(saved.has_profile())
	var profile: Dictionary = saved.snapshot.duplicate_data() if saved.has_profile() else {}
	var result := {
		"trace": trace,
		"published": published,
		"profile": profile,
		"terminal": {"state": model.app_state, "wave": model.wave, "level": model.level, "exp": model.exp, "inventory": model.inventory, "equipment": model.equipment},
	}
	game.session.stepped.disconnect(record_step)
	game.director.detach()
	game.session.dispose()
	return result


func test_default_warrior_and_mage_traces_ignore_observers_and_frame_speed() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var reference: Dictionary = _record_trace(class_id, 1, false)
		assert_false(reference.is_empty())
		if reference.is_empty():
			continue
		print("FOUNDATION_PARITY %s sha256=%s ticks=%d" % [class_id, JSON.stringify(reference).sha256_text(), reference.trace.size()])
		for speed: int in [1, 2, 4]:
			for observe: bool in [false, true]:
				if speed == 1 and not observe:
					continue
				var actual: Dictionary = _record_trace(class_id, speed, observe)
				assert_eq(actual, reference, "%s %dx observer=%s: identical combat, reward, save and terminal trace" % [class_id, speed, str(observe)])
