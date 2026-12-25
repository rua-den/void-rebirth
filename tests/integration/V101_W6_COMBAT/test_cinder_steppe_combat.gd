extends GutTest

const AREA: StringName = &"area_04"
const SPLITTER: StringName = &"splitter"
const CHILD: StringName = &"splitter_child"
const BOSS: StringName = &"ember_khan"
const CHARGE: StringName = &"v101_ember_khan_charge"
const STORM: StringName = &"v101_ember_khan_storm"
const BOMBER: StringName = &"cinder_bomber"
const CALL: StringName = &"v101_ash_caller_call"
const HERO: StringName = &"char_1"
const EPS := 0.001

var session: CombatSession
var director: ConquestDirector
var player: ActorRef
var events: Array[SimEvent]
var sequence: int
var errors: PackedStringArray


func before_each() -> void:
	events = []
	sequence = 0
	errors = []


func after_each() -> void:
	if director != null:
		director.detach()
		director = null
	if session != null:
		session.dispose()
		session = null
	assert_eq(errors, PackedStringArray())


func _open(wave: int, entries: Array[WaveEntry], position: Vector2 = Vector2.ZERO,
		seed_value: int = 11) -> void:
	var content := AreaRunContent.for_area(AREA)
	assert_not_null(content)
	var diag := ValidationResult.new()
	session = CombatSession.new()
	assert_true(session.start(1, seed_value, diag, HERO, content.enemy_builder), diag.summary())
	session.spawner().elites.chance_bps = StatRegistry.BPS
	session.spawner().elites.affix_pool = [EliteAffixes.ARMORED]
	var stats := StatBlock.create(1000000, 1, 0)
	stats.move_speed = 600.0
	stats.attack_speed = StatRegistry.BPS
	stats.cast_speed = StatRegistry.BPS
	stats.projectile_speed = StatRegistry.BPS
	var action := ActionDef.new()
	action.action_id = &"fixture_attack"
	action.cooldown_group = action.action_id
	action.origin_family_id = &"sword"
	action.range_units = 30.0
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"fixture", &"w1", stats, StatBlock.new())
	spawn.character_id = HERO
	spawn.definition_id = &"fixture"
	spawn.team = Combatant.Team.PLAYER
	spawn.position = position
	spawn.radius = 14.0
	spawn.normal_action_id = action.action_id
	spawn.action_definitions = [action]
	player = session.register_player(spawn, null, diag)
	assert_false(player.is_none(), diag.summary())
	director = ConquestDirector.new(session)
	director.report_error = func(message: String) -> void: errors.append(message)
	director.schedule_override = entries
	director.begin(player, seed_value, wave, 21, AREA)
	director.schedule_override.clear()


func _entry(wave: int, index: int, id: StringName, position: Vector2) -> WaveEntry:
	var entry := WaveEntry.create(SpawnRequest.make_id(wave, 0, index), id, wave)
	entry.position = position
	return entry


func _step(count: int = 1) -> void:
	for index: int in count:
		events.append_array(session.step().events)


func _bodies(id: StringName) -> Array[CombatantSnapshot]:
	var result: Array[CombatantSnapshot] = []
	for body: CombatantSnapshot in session.snapshot().actors:
		if body.actor.definition_id == id:
			result.append(body)
	return result


func _find_events(kind: StringName, action: StringName) -> Array[SimEvent]:
	var result: Array[SimEvent] = []
	for event: SimEvent in events:
		if event.type == kind and event.action_def_id == action:
			result.append(event)
	return result


func _damage(ref: ActorRef, amount: int) -> void:
	var body := session.host().actor_snapshot(ref)
	var state := session.host().actor_state(ref)
	var request := DamageRequest.create_v101(player, ref, StatBlock.create(1, 0, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	request.pre_defense_amount = amount + state.final_stats().physical_def
	request.source_position = body.actor.position
	request.victim_position = body.actor.position
	assert_true(state.apply_damage(request).accepted)


func _move_player(point: Vector2, ticks: int) -> void:
	for index: int in ticks:
		sequence += 1
		assert_eq(session.host().submit_move(MoveIntent.toward_point(sequence, player, point, 0.0)), &"")
		_step()


func test_splitter_children_land_on_tick_20_at_the_death_position_and_block_completion() -> void:
	_open(10, [_entry(10, 0, SPLITTER, Vector2(110, 20))])
	var parent := _bodies(SPLITTER)[0]
	_damage(parent.actor.actor, parent.actor.hp)
	_step()
	assert_eq(session.spawner().pending_count(), 2)
	assert_eq(director.run.phase, ConquestRun.Phase.WAVE)
	_step(18)
	assert_eq(session.host().tick(), 19)
	assert_true(_bodies(CHILD).is_empty())
	_step()
	assert_eq(session.host().tick(), 20)
	var children := _bodies(CHILD)
	assert_eq(children.size(), 2)
	for index: int in children.size():
		var child := children[index]
		assert_eq(child.actor.position, parent.actor.position + Vector2(-16.0 if index == 0 else 16.0, 0))
		assert_eq(child.elite_affix, &"")
		var metadata := director.reward_metadata(child.actor.actor)
		assert_eq(metadata.get("profile_id"), CHILD)
		assert_eq(metadata.get("scale_wave"), 10)
	_step()
	assert_eq(EnemyArchetypeContent.area_row(AREA, CHILD), EnemyArchetypeContent.area_row(AREA, &"swarmer"))
	for child: CombatantSnapshot in _bodies(CHILD):
		_damage(child.actor.actor, child.actor.hp)
	_step()
	assert_eq(session.spawner().pending_count(), 0, "Children do not split.")
	assert_eq(director.run.phase, ConquestRun.Phase.INTERMISSION)


func test_splitter_children_bypass_a_full_cap_then_count_at_tick_60() -> void:
	_open(10, [_entry(10, 0, SPLITTER, Vector2(400, 0)),
		_entry(10, 1, &"grunt", Vector2(-400, 0)), _entry(10, 2, &"brute", Vector2(-450, 0))])
	session.spawner().set_enemy_cap(1)
	var parent := _bodies(SPLITTER)[0]
	_damage(parent.actor.actor, parent.actor.hp)
	_step(20)
	assert_eq(session.host().actor_count(Combatant.Team.ENEMY), 3)
	assert_eq(_bodies(CHILD).size(), 2)
	session.spawner().set_enemy_cap(2)
	_step(20)
	assert_eq(_bodies(&"brute").size(), 1, "Children use neither normal cap nor cadence.")
	_step(39)
	var pending := session.make_request(&"w10c0s3", &"brute")
	assert_eq(session.spawner().enqueue(pending).outcome, SpawnResult.Outcome.ACCEPTED)
	_step()
	assert_eq(session.host().tick(), 80)
	_damage(_bodies(&"grunt")[0].actor.actor, _bodies(&"grunt")[0].actor.hp)
	_step()
	assert_eq(_bodies(&"brute").size(), 1, "Grace ended exactly sixty ticks after child placement.")
	assert_eq(session.spawner().pending_count(), 1)


func test_player_death_cancels_pending_splits() -> void:
	_open(10, [_entry(10, 0, SPLITTER, Vector2(400, 0))])
	_damage(_bodies(SPLITTER)[0].actor.actor, _bodies(SPLITTER)[0].actor.hp)
	_step()
	assert_eq(session.spawner().pending_count(), 2)
	_damage(player, session.host().actor_state(player).hp())
	_step(30)
	assert_true(director.is_failed())
	assert_eq(session.spawner().accounting().cancelled_total, 2)
	assert_true(_bodies(CHILD).is_empty())


func test_bomber_commits_to_the_warning_and_only_hits_inside_it() -> void:
	_open(8, [_entry(8, 0, BOMBER, Vector2(40, 0))])
	_step()
	var starts := _find_events(SimEvent.ACTION_STARTED, &"v101_cinder_bomber_attack")
	assert_eq(starts.size(), 1)
	var warning := starts[0]
	assert_eq(warning.area_shape.kind, ImpactShape.Kind.CIRCLE)
	assert_eq(warning.area_shape.center, Vector2(40, 0))
	assert_eq(warning.area_impact_tick - warning.tick, 45)
	_move_player(Vector2(-100, 0), 10)
	_step(35)
	assert_true(_find_events(SimEvent.ATTACK_HIT, &"v101_cinder_bomber_attack").is_empty())
	assert_eq(_bodies(BOMBER)[0].actor.position, warning.area_shape.center, "Bomber committed to its original position.")
	_move_player(Vector2.ZERO, 10)
	_step(150)
	var hits := _find_events(SimEvent.ATTACK_HIT, &"v101_cinder_bomber_attack")
	assert_eq(hits.size(), 1)
	assert_eq(hits[0].other_actor.actor_id, player.actor_id)


func test_caller_summons_only_one_group_and_excludes_reward_and_elite_credit() -> void:
	_open(12, [_entry(12, 0, &"ash_caller", Vector2(150, 0))])
	_step(725)
	assert_eq(_find_events(SimEvent.AREA_UTILITY_RELEASED, CALL).size(), 1)
	assert_eq(_find_events(SimEvent.ATTACK_HIT, CALL).size(), 0)
	var summons := _bodies(&"swarmer")
	assert_eq(summons.size(), 2)
	for body: CombatantSnapshot in summons:
		assert_eq(body.elite_affix, &"")
		assert_true(director.reward_metadata(body.actor.actor).is_empty())
		_damage(body.actor.actor, body.actor.hp)
	_step(300)
	assert_true(_bodies(&"swarmer").is_empty(), "Killing reinforcements cannot refill the call budget.")


func test_wave_10_warden_marks_then_calls_and_kill_is_ordinary() -> void:
	_open(10, [])
	_step(560)
	var wardens := _bodies(&"coal_warden")
	assert_eq(wardens.size(), 1)
	assert_eq(wardens[0].elite_affix, &"")
	assert_eq(director.reward_metadata(wardens[0].actor.actor).get("profile_id"), &"coal_warden")
	var marked := _find_events(SimEvent.ACTION_STARTED, &"v101_coal_warden_ash_strike")
	var calls := _find_events(SimEvent.ACTION_STARTED, &"v101_coal_warden_call")
	assert_gt(marked.size(), 1)
	assert_gt(calls.size(), 0)
	assert_lt(marked[0].tick, calls[0].tick)
	assert_lt(calls[0].tick, marked[1].tick)
	for body: CombatantSnapshot in session.snapshot().actors:
		if body.team == Combatant.Team.ENEMY:
			_damage(body.actor.actor, body.actor.hp)
	_step()
	assert_false(director.run.conquered())


func test_ember_khan_charge_wakes_expire_and_cleanup_cancels_remaining_damage() -> void:
	_open(21, [], Vector2(0, -70))
	_step(2)
	var boss := _bodies(BOSS)[0]
	var warnings := _find_events(SimEvent.ACTION_STARTED, CHARGE)
	assert_eq(warnings.size(), 1)
	var warning := warnings[0]
	assert_eq(warning.area_shape.kind, ImpactShape.Kind.LINE)
	assert_eq(warning.area_zone_duration_ticks, 150)
	assert_eq(warning.area_impact_tick - warning.tick, 45)
	assert_true(warning.area_shape.contains(Vector2(0, -70)))
	_move_player(Vector2(90, -70), 9)
	_step(36)
	assert_true(_find_events(SimEvent.ATTACK_HIT, CHARGE).is_empty())
	assert_almost_eq(_bodies(BOSS)[0].actor.position.distance_to(boss.actor.position), 7.0, EPS)
	_move_player(Vector2(0, -70), 9)
	_step(150)
	var pulses := _find_events(SimEvent.ATTACK_HIT, CHARGE)
	assert_eq(pulses.size(), 5)
	assert_eq(pulses[0].tick, warning.area_impact_tick + 30)
	assert_eq(pulses[4].tick, warning.area_impact_tick + 150)
	while _find_events(SimEvent.ACTION_STARTED, CHARGE).size() == 1 and session.host().tick() < 310:
		_step()
	warnings = _find_events(SimEvent.ACTION_STARTED, CHARGE)
	assert_eq(warnings.size(), 2)
	_step(warnings[1].area_impact_tick - session.host().tick() + 1)
	var count_before := _find_events(SimEvent.ATTACK_HIT, CHARGE).size()
	assert_eq(count_before, 6, "Second cast has released its impact and is still burning.")
	_damage(boss.actor.actor, session.host().actor_state(boss.actor.actor).hp())
	_step(175)
	assert_eq(_find_events(SimEvent.ATTACK_HIT, CHARGE).size(), count_before)
	assert_true(director.run.conquered())


func test_ember_khan_phase_two_and_descendants_have_one_bounded_add_group() -> void:
	_open(21, [], Vector2(0, -70), 23)
	_step(2)
	var boss := _bodies(BOSS)[0]
	assert_eq(director.boss_driver.phase(), 1)
	_damage(boss.actor.actor, int(boss.actor.max_hp * 0.62))
	_step()
	assert_eq(director.boss_driver.phase(), 2)
	var adds := _bodies(SPLITTER)
	assert_eq(adds.size(), 3)
	for body: CombatantSnapshot in adds:
		assert_eq(body.elite_affix, &"")
		assert_true(director.reward_metadata(body.actor.actor).is_empty())
		_damage(body.actor.actor, body.actor.hp)
	_step(21)
	var children := _bodies(CHILD)
	assert_eq(children.size(), 6)
	for child: CombatantSnapshot in children:
		assert_eq(child.elite_affix, &"")
		assert_true(director.reward_metadata(child.actor.actor).is_empty())
	_step(240)
	var storms := _find_events(SimEvent.ACTION_STARTED, STORM)
	assert_eq(storms.size(), 1)
	assert_eq(storms[0].area_shape.offsets.size(), 4)
	var storm_hits := _find_events(SimEvent.ATTACK_HIT, STORM)
	assert_eq(storm_hits.size(), 1, "A player still inside the marked storm takes one hit.")
	if storm_hits.size() == 1:
		assert_eq(storm_hits[0].other_actor.actor_id, player.actor_id)
		assert_eq(storm_hits[0].tick, storms[0].area_impact_tick)
	assert_true(_bodies(SPLITTER).is_empty())
	assert_eq(director.boss_driver.phase(), 2)
	_damage(boss.actor.actor, session.host().actor_state(boss.actor.actor).hp())
	_step()
	assert_eq(session.host().actor_count(Combatant.Team.ENEMY), 0)
	assert_eq(session.spawner().pending_count(), 0)


func test_ember_khan_storm_casts_outside_charge_range_and_charge_remains_due() -> void:
	_open(21, [], Vector2(0, 310))
	var boss := _bodies(BOSS)[0]
	@warning_ignore("integer_division")
	var threshold_hp := boss.actor.max_hp * 6000 / StatRegistry.BPS
	_damage(boss.actor.actor, boss.actor.max_hp - threshold_hp)
	_step(190)
	assert_eq(director.boss_driver.phase(), 2)
	assert_gt(_bodies(BOSS)[0].actor.position.distance_to(Vector2(0, 310)), 320.0)
	assert_true(_find_events(SimEvent.ACTION_STARTED, CHARGE).is_empty())
	var storms := _find_events(SimEvent.ACTION_STARTED, STORM)
	assert_eq(storms.size(), 1, "A due, out-of-reach charge must not starve the longer-range storm.")
	if storms.size() != 1:
		return
	var warning := storms[0]
	assert_eq(warning.area_shape.kind, ImpactShape.Kind.CIRCLE)
	assert_eq(warning.area_shape.center, Vector2(0, 310))
	assert_eq(warning.area_shape.offsets.size(), 4)
	assert_eq(warning.area_impact_tick - warning.tick, 45)
	_move_player(_bodies(BOSS)[0].actor.position + Vector2(-100, 0), 60)
	_step(40)
	assert_true(_find_events(SimEvent.ATTACK_HIT, STORM).is_empty(), "The marked storm is escapable.")
	var charges := _find_events(SimEvent.ACTION_STARTED, CHARGE)
	assert_eq(charges.size(), 1, "The earlier charge is retried after the target returns in range.")
	if charges.size() == 1:
		assert_gt(charges[0].tick, warning.area_impact_tick)


func test_ember_khan_soft_enrage_starts_at_300_seconds_then_stacks_after_900_ticks() -> void:
	_open(21, [], Vector2(0, -70))
	var boss := _bodies(BOSS)[0].actor.actor
	var state := session.host().actor_state(boss)
	var base_atk: int = AreaBossContent.record(BOSS)["patk"]
	assert_eq([state.max_hp(), state.final_stats().physical_atk], [72000, 90], "Measured W6 balance row.")
	assert_eq(state.final_stats().physical_atk, base_atk)
	@warning_ignore("integer_division")
	var stack_one := base_atk * 1000 / StatRegistry.BPS
	@warning_ignore("integer_division")
	var stack_two := base_atk * 2000 / StatRegistry.BPS
	_step(14401)
	assert_eq(state.final_stats().physical_atk, base_atk, "The Base-boss epoch must not affect Ember Khan.")
	_step(3599)
	assert_eq(session.host().tick(), 18000)
	assert_eq(state.final_stats().physical_atk, base_atk, "Contribution commits on the next host step.")
	_step()
	assert_eq(state.final_stats().physical_atk, base_atk + stack_one)
	_step(899)
	assert_eq(session.host().tick(), 18900)
	assert_eq(state.final_stats().physical_atk, base_atk + stack_one)
	_step()
	assert_eq(state.final_stats().physical_atk, base_atk + stack_two)


func _seeded_trace(seed_value: int) -> Array:
	_open(10, [], Vector2.ZERO, seed_value)
	session.spawner().elites.affix_pool = EliteAffixes.AFFIX_IDS.duplicate()
	var trace: Array = []
	var seen: Dictionary = {}
	for tick: int in 300:
		_step()
		var live_elites := 0
		for body: CombatantSnapshot in session.snapshot().actors:
			if body.team != Combatant.Team.ENEMY:
				continue
			if body.elite_affix != &"":
				live_elites += 1
			var spawn_id := session.spawner().spawn_id_of(body.actor.actor)
			if seen.has(spawn_id):
				continue
			seen[spawn_id] = true
			trace.append([spawn_id, body.actor.definition_id, body.actor.position, body.elite_affix, tick])
			if body.actor.definition_id == SPLITTER:
				_damage(body.actor.actor, body.actor.hp)
		assert_lte(live_elites, EliteAffixes.MAX_ALIVE)
	director.detach()
	director = null
	session.dispose()
	session = null
	return trace


func test_seeded_replay_preserves_placements_and_affixes_with_the_elite_cap() -> void:
	var first := _seeded_trace(11)
	assert_gt(first.size(), 14)
	assert_eq(_seeded_trace(11), first)
	assert_ne(_seeded_trace(23), first)
