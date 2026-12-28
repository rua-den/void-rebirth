extends GutTest

const BossRig := preload("res://tests/integration/V101_LOOP_BOSSES/boss_rig.gd")


func test_frontier_rows_and_actions_validate() -> void:
	for definition: Array in [
		[&"area_07", &"caster", 1020, 151, 21, 24], [&"area_08", &"caster", 1320, 184, 26, 29],
		[&"area_08", &"phaser", 1540, 0, 27, 27], [&"area_07", &"briar_hart", 2890, 134, 23, 24],
		[&"area_08", &"rift_keeper", 3960, 0, 29, 28],
		[&"area_08", &"encounter_rift", 3000, 0, 0, 0], [&"area_08", &"lesson_rift", 1500, 0, 0, 0],
	]:
		var row := EnemyArchetypeContent.area_row(definition[0], definition[1])
		assert_eq([row.get("max_hp"), row.get("matk"), row.get("pdef"), row.get("mdef")], definition.slice(2))
		var spawn := EnemyArchetypeContent.spawn(definition[0], definition[1], Vector2.ZERO, 1)
		assert_not_null(spawn)
		if spawn != null:
			for action: ActionDef in spawn.action_definitions:
				assert_true(action.validate().is_valid(), action.validate().summary())
	for boss_id: StringName in [&"weeping_stag", &"herald_of_the_void"]:
		var spawn := AreaBossContent.spawn(boss_id, Vector2.ZERO, 1)
		assert_not_null(spawn)
		for action: ActionDef in spawn.action_definitions:
			assert_true(action.validate().is_valid(), action.validate().summary())


func test_shelter_reachable_for_stationary_and_slow_actors_at_each_corner() -> void:
	var bounds := Vector2(586.0, 316.0)
	var danger: Array[ImpactShape] = []
	var fallbacks := 0
	var placements := 0
	for seed: int in 64:
		for sign_hint: Vector2 in [Vector2.ONE, -Vector2.ONE, Vector2(1, -1), Vector2(-1, 1)]:
			var start := bounds * sign_hint
			for budget: float in [0.0, 15.0, 48.0]:
				var center := ShelterPlacement.choose(start, bounds, 80.0, budget, seed, danger)
				placements += 1
				if absf(center.x) < bounds.x - CombatConstants.EPS and absf(center.y) < bounds.y - CombatConstants.EPS:
					fallbacks += 1
				var safe := ShelterPlacement.destination(center, start, 80.0)
				var shape := ImpactShape.outside_circle(center, 80.0)
				assert_false(shape.contains(safe))
				assert_lte(safe.distance_to(start), budget + CombatConstants.EPS)
				assert_false(shape.contains(center + Vector2(80.0, 0.0)))
				assert_true(shape.contains(center + Vector2(80.01, 0.0)))
	gut.p("Shelter placement: %d projected interior centers / %d corner/low-speed samples." % [fallbacks, placements])


func test_stag_crosses_both_thresholds_and_releases_shelter_then_volley() -> void:
	var rig := BossRig.new(&"area_07")
	rig.start_fight()
	assert_eq(rig.boss_state().max_hp(), 46000)
	rig.wound(2900)
	rig.run(195)
	assert_eq(rig.director.boss_driver.phase(), 3)
	assert_eq(rig.enemies(&"caster").size(), 3)
	var starts := rig.of_type(SimEvent.ACTION_STARTED, FrontierCombatContent.LAMENT)
	assert_eq(starts.size(), 1)
	if not starts.is_empty():
		assert_eq(starts[0].area_impact_tick - starts[0].area_warning_tick, 60)
		assert_eq(starts[0].area_shape.kind, ImpactShape.Kind.OUTSIDE_CIRCLE)
	assert_eq(rig.of_type(SimEvent.ATTACK_HIT, FrontierCombatContent.LAMENT).size(), 0)
	rig.run(155)
	var volleys := rig.of_type(SimEvent.PROJECTILE_RELEASED, FrontierCombatContent.VOLLEY)
	assert_true(volleys.size() in [5, 10])
	var launches: Array[int] = []
	for event: SimEvent in volleys:
		assert_false(launches.has(event.action_sequence))
		launches.append(event.action_sequence)
	var hits := rig.of_type(SimEvent.ATTACK_HIT, FrontierCombatContent.VOLLEY)
	assert_lte(float(hits.size()), volleys.size() / 5.0)
	assert_true(rig.errors.is_empty(), str(rig.errors))
	rig.dispose()


func test_herald_rifts_and_collapse_survive_full_timing_intervals() -> void:
	var rig := BossRig.new(&"area_08")
	rig.start_fight()
	assert_eq(rig.boss_state().max_hp(), 62000)
	rig.wound(2900)
	rig.run(90)
	var rifts := rig.enemies(&"encounter_rift")
	assert_eq(rifts.size(), 2)
	assert_eq(rig.director.boss_driver.phase(), 3)
	var collapse_rows := rig.of_type(SimEvent.AREA_UTILITY_RELEASED, FrontierCombatContent.COLLAPSE)
	assert_eq(collapse_rows.size(), 1)
	if collapse_rows.is_empty() or rifts.size() < 2:
		rig.dispose()
		return
	var collapse_start := rig.of_type(SimEvent.ACTION_STARTED, FrontierCombatContent.COLLAPSE)[0]
	var collapse := ArenaCollapse.new(_release_from(collapse_start))
	var start: int = collapse_rows[0].tick
	assert_false(collapse.pulse_due(start + 29))
	assert_true(collapse.pulse_due(start + 30))
	assert_eq(collapse.shape(start + 599).rect_half_extents(), Vector2(481, 211))
	assert_eq(collapse.shape(start + 600).rect_half_extents(), Vector2(480, 210))
	assert_true(collapse.pulse_due(start + 630))
	assert_false(collapse.future_shape().contains(Vector2(480, 210)))
	assert_true(collapse.future_shape().contains(Vector2(480.01, 210.01)))
	var due := rifts[0].summon_due_tick
	while rig.session.host().tick() < due:
		rig.step()
	var dead_ref: ActorRef = rifts[0].actor.actor
	var request := DamageRequest.create_v101(rig.player, dead_ref, StatBlock.create(1, 1, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	request.pre_defense_amount = 3000
	rig.session.host().actor_state(dead_ref).apply_damage(request)
	rig.run(2)
	assert_eq(rig.enemies(&"encounter_rift").size(), 1)
	assert_eq(rig.enemies(&"caster").size(), 1)
	assert_eq(rig.enemies(&"phaser").size(), 1)
	assert_true(rig.errors.is_empty(), str(rig.errors))
	rig.dispose()


func test_collapse_hits_a_corner_once_per_pulse_and_cancels_on_death() -> void:
	var rig := BossRig.new(&"area_08", 23, Vector2(586, 316))
	rig.start_fight()
	rig.wound(2900)
	rig.run(190)
	var releases := rig.of_type(SimEvent.AREA_UTILITY_RELEASED, FrontierCombatContent.COLLAPSE)
	var pulses := rig.of_type(SimEvent.ATTACK_HIT, FrontierCombatContent.COLLAPSE)
	assert_eq(releases.size(), 1)
	assert_eq(pulses.size(), 2)
	if releases.size() == 1 and pulses.size() == 2:
		assert_eq(pulses[0].tick - releases[0].tick, 90)
		assert_eq(pulses[1].tick - pulses[0].tick, 30)
		assert_eq(pulses[0].amount, 100000)
	rig.wound(0)
	rig.run(40)
	assert_null(rig.session.snapshot().collapse_shape)
	assert_eq(rig.of_type(SimEvent.ATTACK_HIT, FrontierCombatContent.COLLAPSE).size(), pulses.size())
	rig.dispose()


func test_orb_guidance_steers_through_tick_30_then_freezes() -> void:
	var spawn := EnemyArchetypeContent.spawn(&"area_07", &"caster", Vector2.ZERO, 1)
	var release := ActionInstance.pending(ActorRef.create(1, 1), ActorRef.create(1, 2), spawn.action_definitions[1])
	release.release_tick = 0
	release.release_target = Vector2(200, 0)
	release.source_stats = spawn.profile.base
	var flight := ActionFlight.create(release, Combatant.Team.ENEMY)
	assert_not_null(flight)
	for tick: int in range(1, 30):
		flight.step_first_contact_guide(tick, Vector2(200, 0), 1.0)
	assert_almost_eq(flight.travel_direction_at(29), Vector2.RIGHT, Vector2.ONE * 0.001)
	flight.step_first_contact_guide(30, Vector2(87, 200), 1.0)
	assert_almost_eq(flight.travel_direction_at(30), Vector2.DOWN, Vector2.ONE * 0.001)
	flight.step_first_contact_guide(31, Vector2(-200, 0), 1.0)
	assert_almost_eq(flight.travel_direction_at(31), Vector2.DOWN, Vector2.ONE * 0.001)
	assert_eq(flight.due_tick(), 100)


func test_phaser_locks_landing_and_uses_one_fast_melee() -> void:
	var rig := BossRig.new(&"area_08")
	var diag := ValidationResult.new()
	var spawn := EnemyArchetypeContent.spawn(&"area_08", &"phaser", Vector2(180, 0), 1)
	var phaser := rig.session.host().register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	var driver := AreaBossDriver.new()
	driver.start(AreaBossContent.encounter_record(&"phaser"), phaser, rig.session.host().tick())
	for index: int in 230:
		var result := rig.step()
		driver.step(rig.session.host(), result, rig.player, 1, Callable())
	var warnings := rig.of_type(SimEvent.ACTION_STARTED, FrontierCombatContent.PHASER_BLINK)
	var releases := rig.of_type(SimEvent.AREA_UTILITY_RELEASED, FrontierCombatContent.PHASER_BLINK)
	var followups := rig.of_type(SimEvent.ACTION_STARTED, FrontierCombatContent.PHASER_FAST)
	assert_eq(warnings.size(), 1)
	assert_eq(releases.size(), 1)
	assert_eq(followups.size(), 1)
	if warnings.size() == 1 and releases.size() == 1 and followups.size() == 1:
		assert_eq(releases[0].tick - warnings[0].tick, 20)
		assert_eq(followups[0].release_tick - followups[0].start_tick, 6)
		assert_lte(warnings[0].area_shape.center.length(), 30.0)
		assert_eq(rig.of_type(SimEvent.ATTACK_HIT, FrontierCombatContent.PHASER_BLINK).size(), 0)
	rig.dispose()


static func _release_from(event: SimEvent) -> ActionInstance:
	var def := AreaBossContent.spawn(&"herald_of_the_void", Vector2.ZERO, 1).action_definitions
	var matches := def.filter(func(action: ActionDef) -> bool: return action.action_id == event.action_def_id)
	var release := ActionInstance.pending(event.actor, event.other_actor, matches[0])
	release.area_telegraph = TelegraphedImpact.create(event.area_telegraph_identity, event.area_shape,
		event.actor, event.attempt_id, event.area_warning_tick, event.area_impact_tick, true)
	release.release_tick = event.area_impact_tick
	return release
