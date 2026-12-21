extends GutTest
## Editor diagnostic contract only; fixtures do not enable trial weapons in a playable profile.

const Trace = preload("res://game/presentation/telemetry/playtest_projectile_trace.gd")
const Definitions = preload("res://game/content/definitions/v101_w2_trial_weapon_definitions.gd")
const Fixture = preload("res://tests/unit/V101_W2_BASE/weapon_definitions/trial_weapon_fixture.gd")


func _model(attempt: int = 91, family: String = "slingshot", state: String = "RUNNING") -> Dictionary:
	return {"v101": true, "app_state": state, "generation": 1, "attempt_id": attempt,
		"player": {"actor_id": 1}, "weapon_family": family}


func _launch(sequence: int, index: int, tick: int, target: int = 8) -> Dictionary:
	return {"type": SimEvent.PROJECTILE_RELEASED, "typed": true, "generation": 1, "attempt_id": 91, "actor_id": 1,
		"action_instance_id": sequence, "impact_index": index, "tick": tick, "release_tick": tick,
		"target_id": target, "origin_family_id": &"slingshot", "action_def_id": &"fixture_salvo",
		"delivery_kind": ActionDef.PROJECTILE, "trajectory": {
			"origin": Vector2(5, 6), "endpoint": Vector2(285, 6), "arrival_tick": tick + 40, "expiry_tick": tick + 41,
			"contact_policy": ActionDef.FIRST_ELIGIBLE_CONTACT, "travel_ticks_exact": 40.0}}


func _hit(launch: Dictionary, tick: int, victim: int) -> Dictionary:
	return launch.merged({"type": SimEvent.ATTACK_HIT, "target_id": victim, "tick": tick,
		"applied_damage": 47, "killed": false}, true)


func _wand_launch(sequence: int, tick: int) -> Dictionary:
	var wand := _launch(sequence, 0, tick)
	wand.erase("impact_index")
	wand.origin_family_id = &"wand"
	wand.action_def_id = &"w1_wand_normal"
	wand.trajectory = {"origin": Vector2.ZERO, "endpoint": Vector2(300, 0), "arrival_tick": tick + 60,
		"expiry_tick": tick + 61, "guidance": ActionDef.TRACK_LOCKED_TARGET}
	return wand


func test_legacy_wand_shape_remains_exact_and_requires_its_original_target() -> void:
	var rows: Array[Dictionary] = []
	var trace := Trace.new(rows.append)
	trace.observe_model(_model(91, "wand"))
	var first := _wand_launch(7, 12)
	trace.observe_events([first, first])
	trace.observe_events([_hit(first, 71, 9)]) # Wrong victim must not close a locked flight.
	trace.observe_model(_model(91, "sword"))
	var hit := _hit(first, 72, 8)
	hit.impact_index = 0 # The projector supplies 0 for legacy single impacts alternatively.
	hit.target_position_source = &"resolved_swept_contact"
	hit.target_position = Vector2(280, 42)
	trace.observe_events([hit, hit])
	var remaining := _wand_launch(9, 74)
	trace.observe_events([remaining])
	trace.clear(&"scene_exit")
	assert_eq(rows.size(), 4)
	if rows.size() != 4:
		return
	assert_eq(rows[0], {
		"event": &"launch", "logical_tick": 12, "generation": 1, "attempt": 91,
		"flight_sequence": 7, "actor_id": 1, "target_id": 8, "action_id": &"w1_wand_normal",
		"origin_family": &"wand", "equipped_family": "wand", "release_distance": 300.0,
		"release_origin": [0.0, 0.0], "guidance": ActionDef.TRACK_LOCKED_TARGET,
		"target_position_at_release": [300.0, 0.0], "estimated_straight_arrival_tick": 72, "scheduled_expiry_tick": 73})
	assert_eq(rows[1], {
		"event": &"impact", "logical_tick": 72, "generation": 1, "attempt": 91,
		"flight_sequence": 7, "actor_id": 1, "target_id": 8, "action_id": &"w1_wand_normal",
		"origin_family": &"wand", "equipped_family": "sword", "release_tick": 12,
		"applied_damage": 47, "killed": false, "target_center_at_contact": [280.0, 42.0]})
	assert_eq(rows[3], {
		"event": &"clear", "reason": &"scene_exit", "generation": 1, "attempt": 91,
		"actor_id": 1, "last_event_logical_tick": 74, "unresolved_sequences": [9]})


func test_overlapping_casts_and_three_ordinals_have_each_one_terminal() -> void:
	var rows: Array[Dictionary] = []
	var trace := Trace.new(rows.append)
	trace.observe_model(_model())
	var first := _launch(7, 0, 12)
	var middle := _launch(7, 1, 20)
	var last := _launch(7, 2, 28)
	var wide := _launch(4294967303, 0, 31)
	for shot: Dictionary in [first, middle, last, wide]:
		trace.observe_events([shot, shot])
		trace.observe_events([shot])
	trace.observe_events([_hit(middle, 33, 9).merged({"attempt_id": 90}, true),
		_hit(middle, 33, 9).merged({"release_tick": 19}, true),
		_hit(middle, 33, 9).merged({"origin_family_id": &"wand"}, true),
		_hit(middle, 33, 9).merged({"action_def_id": &"wrong"}, true),
		_hit(middle, 33, 9).merged({"impact_index": 3}, true)])
	var impact := _hit(middle, 34, 99)
	impact.projectile_contact_point = Vector2(99, 6)
	impact.target_position_source = &"resolved_swept_contact"
	impact.target_position = Vector2(101, 6)
	trace.observe_model(_model(91, "sword"))
	trace.observe_events([impact, impact])
	trace.observe_events([_hit(wide, 35, 9), _hit(first, 35, 10)])
	var miss := last.merged({"type": SimEvent.ACTION_MISSED, "tick": 69, "miss_reason": ActionDelivery.FLIGHT_EXPIRED}, true)
	trace.observe_events([miss])
	trace.clear(&"scene_exit")
	assert_eq(rows.size(), 8)
	if rows.size() != 8:
		return
	assert_eq(rows.map(func(row: Dictionary) -> int: return row.flight_sequence),
		[7, 7, 7, 4294967303, 7, 4294967303, 7, 7])
	assert_eq(rows.map(func(row: Dictionary) -> int: return row.impact_index), [0, 1, 2, 0, 1, 0, 0, 2])
	assert_eq(rows.map(func(row: Dictionary) -> StringName: return row.event),
		[&"launch", &"launch", &"launch", &"launch", &"impact", &"impact", &"impact", &"expired"])
	assert_eq(rows[0].release_distance, 280.0)
	assert_eq(rows[0].flight_cap_endpoint, [285.0, 6.0])
	assert_false(rows[0].has("impact_target_id"))
	assert_eq(rows[4].aim_target_id, 8)
	assert_eq(rows[4].target_id, 99)
	assert_eq(rows[4].impact_target_id, 99)
	assert_eq(rows[4].equipped_family, "sword")
	assert_eq(rows[4].projectile_contact_point, [99.0, 6.0])
	assert_eq(rows[4].target_center_at_contact, [101.0, 6.0])
	assert_false(rows[7].has("impact_target_id"))
	assert_false(rows[7].has("applied_damage"))


func test_retry_and_defeat_report_unresolved_children_without_confusing_them_with_misses() -> void:
	var rows: Array[Dictionary] = []
	var trace := Trace.new(rows.append)
	trace.observe_model(_model())
	var first := _launch(8, 0, 4)
	var later := _launch(8, 1, 7)
	var other := _launch(8, 2, 9)
	trace.observe_events([first])
	trace.observe_events([later])
	trace.observe_events([other])
	trace.observe_model(_model(91, "slingshot", "FAILED"))
	assert_eq(rows.size(), 3, "Defeat keeps the same-tick terminal batch.")
	trace.observe_events([_hit(other, 10, 11)])
	trace.observe_events([_hit(first, 10, 11)])
	trace.observe_model(_model(92))
	var retry := first.merged({"attempt_id": 92}, true)
	trace.observe_events([retry, first])
	trace.observe_events([_hit(retry, 5, 12)])
	trace.clear(&"scene_exit")
	assert_eq(rows.size(), 7)
	if rows.size() != 7:
		return
	assert_eq(rows[3].event, &"impact")
	assert_eq(rows[3].impact_index, 2)
	assert_eq(rows[4].event, &"clear")
	assert_eq(rows[4].reason, &"run_failed")
	assert_eq(rows[4].unresolved_sequences, [8])
	assert_eq(rows[4].unresolved_flights,
		[{"flight_sequence": 8, "impact_index": 0}, {"flight_sequence": 8, "impact_index": 1}])
	assert_false(rows[4].has("logical_tick"))
	assert_eq(rows[5].attempt, 92)
	assert_eq(rows[6].attempt, 92)
	assert_eq(rows[6].impact_target_id, 12)


func test_tracker_retains_only_a_bounded_set_and_reopens_capacity_on_terminal() -> void:
	var counts := {"launch": 0, "impact": 0}
	var trace := Trace.new(func(row: Dictionary) -> void:
		if counts.has(String(row.event)):
			counts[String(row.event)] += 1)
	trace.observe_model(_model())
	var capacity := ActionDelivery.MAX_FLIGHTS
	for sequence: int in range(1, capacity + 1):
		trace.observe_events([_launch(sequence, 0, sequence)])
	assert_eq(counts.launch, capacity)
	var boundary := capacity + 1
	# Projected launches are emitted before terminals on the same tick. Keep
	# both the outgoing action's owed release and the new immediate release.
	trace.observe_events([_launch(capacity + 1, 2, boundary), _launch(capacity + 2, 0, boundary),
		_launch(capacity + 3, 0, boundary), _hit(_launch(1, 0, 1), boundary, 9),
		_hit(_launch(2, 0, 2), boundary, 10)])
	assert_eq(counts.launch, capacity + 2)
	assert_eq(counts.impact, 2)
	trace.observe_events([_hit(_launch(capacity + 3, 0, boundary), boundary + 1, 11)])
	assert_eq(counts.impact, 2, "Retention cannot exceed the delivery cap plus two boundary releases.")
	trace.observe_events([_launch(capacity + 4, 0, boundary + 2)])
	assert_eq(counts.launch, capacity + 3, "Terminal releases opened capacity again.")
	trace.clear(&"scene_exit")
	trace.observe_events([_hit(_launch(3, 0, 3), boundary + 3, 9)])
	assert_eq(counts.impact, 2, "Past or reset shots retain no terminal association.")


func test_real_host_salvo_projects_first_aim_death_and_later_victim_for_each_child() -> void:
	var diag := ValidationResult.new()
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 91, &"char_1", true))
	var active := Fixture.active(&"slingshot")
	active.windup_ticks = 2
	active.recovery_ticks = 4
	active.impact_offsets = [2, 4, 6]
	active.projectile_collision = ActionDef.FIRST_ELIGIBLE_CONTACT
	active.projectile_travel_limit_units = 140.0
	active.projectile_hit_radius = 1.0
	active.freeze_projectile_heading = true
	var authored := Definitions.compile(&"slingshot", Fixture.normal(&"slingshot"), active,
		Fixture.passive(&"slingshot"), Fixture.main_rules(), Fixture.affix_rules(), diag)
	assert_not_null(authored, diag.summary())
	if authored == null:
		host.stop()
		return
	var seed := V101W1BattleContent.player_spawn(&"char_1", &"sword", 1, Vector2.ZERO, [authored.family_passive()])
	seed.action_definitions = authored.actions()
	seed.normal_action_id = Definitions.normal_id(&"slingshot")
	var source := host.register_actor(seed, diag)
	var original := V101W1BattleContent.enemy_spawn(&"brute", Vector2(9, 0), 1)
	original.profile.base.max_hp = 5
	var aim := host.register_actor(original, diag)
	var body := V101W1BattleContent.enemy_spawn(&"grunt", Vector2(60, 0), 1)
	body.radius = 0.0
	body.profile.base.max_hp = 500
	var victim := host.register_actor(body, diag)
	assert_true(diag.is_valid(), diag.summary())
	var rows: Array[Dictionary] = []
	var trace := Trace.new(rows.append)
	trace.observe_model(_model())
	assert_eq(host.submit_attack(AttackIntent.create(1, source, aim, active.action_id)), &"")
	while host.tick() <= 22:
		var step := host.step()
		trace.observe_events(CombatVisualProjection.resolved_events(step, CombatVisualProjection.actor_positions(host.snapshot())))
	assert_eq(rows.size(), 6)
	if rows.size() == 6:
		assert_eq(rows.map(func(row: Dictionary) -> int: return row.flight_sequence), [1, 1, 1, 1, 1, 1])
		var impacts := rows.filter(func(row: Dictionary) -> bool: return row.event == &"impact")
		assert_eq(impacts.map(func(row: Dictionary) -> int: return row.impact_index), [0, 1, 2])
		assert_eq(impacts.map(func(row: Dictionary) -> int: return row.impact_target_id), [aim.actor_id, victim.actor_id, victim.actor_id])
		var logged_victim_damage := 0
		for hit: Dictionary in impacts:
			assert_eq(hit.aim_target_id, aim.actor_id)
			assert_true(hit.has("projectile_contact_point"))
			assert_gt(hit.applied_damage, 0)
			if hit.impact_target_id == victim.actor_id:
				logged_victim_damage += int(hit.applied_damage)
		assert_eq(logged_victim_damage, 500 - host.actor_state(victim).hp())
		assert_true(rows[1].killed)
	assert_eq(host.bookkeeping_sizes().typed_flights, 0)
	host.stop()
