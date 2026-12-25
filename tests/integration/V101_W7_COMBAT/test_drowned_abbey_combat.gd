extends GutTest

const AREA: StringName = &"area_05"
const TOTEM: StringName = &"totem"
const BOSS: StringName = &"abbess_of_tides"
const HEAL: StringName = &"v101_totem_heal"
const TOLL: StringName = &"v101_abbess_of_tides_bell_toll"
const TIDE: StringName = &"v101_abbess_of_tides_tidal_wave"
const ORB: StringName = &"v101_abbess_of_tides_attack"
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
		seed_value: int = 11, hero_attack: int = 1, hero_range: float = 30.0) -> void:
	var content := AreaRunContent.for_area(AREA)
	assert_not_null(content)
	var diag := ValidationResult.new()
	session = CombatSession.new()
	assert_true(session.start(1, seed_value, diag, HERO, content.enemy_builder), diag.summary())
	session.spawner().elites.chance_bps = StatRegistry.BPS
	session.spawner().elites.affix_pool = [EliteAffixes.ARMORED]
	var stats := StatBlock.create(1000000, hero_attack, 0)
	stats.move_speed = 600.0
	stats.attack_speed = StatRegistry.BPS
	stats.cast_speed = StatRegistry.BPS
	stats.projectile_speed = StatRegistry.BPS
	var action := ActionDef.new()
	action.action_id = &"fixture_attack"
	action.cooldown_group = action.action_id
	action.origin_family_id = &"sword"
	action.range_units = hero_range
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


## Stationary wounded recipients without their own encounter drivers, to test exact geometry.
func _receiver(id: StringName, position: Vector2) -> ActorRef:
	var diag := ValidationResult.new()
	var stats := StatBlock.create(1000, 0, 0)
	stats.attack_speed = StatRegistry.BPS
	stats.cast_speed = StatRegistry.BPS
	stats.projectile_speed = StatRegistry.BPS
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(id, &"w7_test", stats, StatBlock.new())
	spawn.definition_id = id
	spawn.position = position
	spawn.radius = 10.0
	spawn.passive_enemy = true
	var result := session.host().register_actor(spawn, diag)
	assert_not_null(result, diag.summary())
	return result


func test_totem_is_passive_and_pulse_at_120_clamps_friendly_living_hp_only() -> void:
	_open(3, [_entry(3, 0, TOTEM, Vector2.ZERO)], Vector2(0, 300))
	var totem := _bodies(TOTEM)[0]
	assert_eq(totem.elite_affix, &"")
	assert_eq(totem.actor.move_speed_units_per_second, 0.0)
	assert_eq(AreaBossContent.heal_radius(TOTEM), 120.0)
	assert_eq(session.host().submit_attack(AttackIntent.create(1, totem.actor.actor, player)),
		IntentRejection.INVALID_PAYLOAD)
	var near := _receiver(TOTEM, Vector2(120, 0))
	var far := _receiver(&"far", Vector2(121, 0))
	var boss := _receiver(BOSS, Vector2(0, 120))
	var full := _receiver(&"full", Vector2(-120, 0))
	var dead := _receiver(&"dead", Vector2(0, -120))
	for ref: ActorRef in [near, far, boss]:
		_damage(ref, 100)
	_damage(full, 10)
	_damage(dead, 1000)
	_damage(totem.actor.actor, 20)
	_step(119)
	assert_true(_find_events(SimEvent.FRIENDLY_HEAL_PULSE, HEAL).is_empty())
	assert_eq(session.host().actor_state(near).hp(), 900)
	assert_eq(session.host().actor_state(boss).hp(), 900)
	var self_hp := session.host().actor_state(totem.actor.actor).hp()
	_step()
	var pulse := _find_events(SimEvent.FRIENDLY_HEAL_PULSE, HEAL)
	assert_eq(pulse.size(), 1)
	assert_eq(pulse[0].tick, 119)
	assert_eq(pulse[0].area_shape.center, Vector2.ZERO)
	assert_eq(pulse[0].area_shape.radius, 120.0)
	assert_eq(session.host().actor_state(near).hp(), 940)
	assert_eq(session.host().actor_state(far).hp(), 900)
	assert_eq(session.host().actor_state(boss).hp(), 920)
	assert_eq(session.host().actor_state(full).hp(), 1000)
	assert_null(session.host().actor_state(dead))
	assert_eq(session.host().actor_state(totem.actor.actor).hp(), self_hp, "The healer does not heal itself.")
	var heals := _find_events(SimEvent.ALLY_HEALED, HEAL)
	assert_eq(heals.size(), 3)
	var actual := {}
	for event: SimEvent in heals:
		actual[event.other_actor.actor_id] = event.amount
	assert_eq(actual, {near.actor_id: 40, boss.actor_id: 20, full.actor_id: 10})
	_step(119)
	assert_eq(_find_events(SimEvent.FRIENDLY_HEAL_PULSE, HEAL).size(), 1)
	_step()
	assert_eq(_find_events(SimEvent.FRIENDLY_HEAL_PULSE, HEAL).size(), 2)
	assert_eq(_bodies(TOTEM)[0].actor.position, Vector2.ZERO)
	assert_true(_find_events(SimEvent.ACTION_STARTED, &"v101_totem_attack").is_empty())
	_damage(totem.actor.actor, session.host().actor_state(totem.actor.actor).hp())
	_step(120)
	assert_eq(_find_events(SimEvent.FRIENDLY_HEAL_PULSE, HEAL).size(), 2, "A dead support never pulses.")


func test_pulse_support_priority_breaks_sticky_selection_but_never_exceeds_reach() -> void:
	_open(3, [_entry(3, 0, &"grunt", Vector2(20, 0)), _entry(3, 1, TOTEM, Vector2(100, 0))])
	var grunt := _bodies(&"grunt")[0].actor.actor
	assert_true(session.host().acquire_target(player, TargetPolicy.any()).equals(grunt))
	_step(20)
	var support := _bodies(TOTEM)[0].actor.actor
	assert_true(session.host().acquire_target(player, TargetPolicy.any()).equals(support))
	assert_true(session.host().acquire_target(player, TargetPolicy.reach()).equals(grunt))
	assert_true(session.host().acquire_target(player, TargetPolicy.any()).equals(support))


func test_scheduled_support_placement_is_far_from_player_but_melee_reachable() -> void:
	_open(3, [_entry(3, 0, TOTEM, Vector2.INF)])
	var support := _bodies(TOTEM)[0]
	assert_gte(support.actor.position.length(), 200.0)
	assert_lte(support.actor.position.length(), 220.0)
	_step(121)
	assert_eq(_bodies(TOTEM)[0].actor.position, support.actor.position)
	assert_eq(_find_events(SimEvent.FRIENDLY_HEAL_PULSE, HEAL).size(), 1)


func test_real_idle_melee_reaches_and_kills_only_stationary_support() -> void:
	_open(3, [_entry(3, 0, TOTEM, Vector2.INF)], Vector2.ZERO, 11, 250)
	var support := _bodies(TOTEM)[0].actor.actor
	assert_true(session.bind_player_source(WarriorController.create(player)))
	for index: int in 240:
		_step()
		if session.host().actor_state(support) == null:
			break
	assert_null(session.host().actor_state(support))
	assert_eq(director.run.phase, ConquestRun.Phase.INTERMISSION)
	var credited := false
	for event: SimEvent in _find_events(SimEvent.ATTACK_HIT, &"fixture_attack"):
		credited = credited or (event.other_actor.equals(support) and event.killed)
	assert_true(credited, "Actual idle source, movement and scheduler killed the reachable support.")


func test_bell_warning_and_undertow_line_can_be_evaded_and_slow_only_on_hit() -> void:
	_open(8, [_entry(8, 0, &"bell_ringer", Vector2(40, 0))])
	_step()
	var bells := _find_events(SimEvent.ACTION_STARTED, &"v101_bell_ringer_attack")
	assert_eq(bells.size(), 1)
	assert_eq(bells[0].area_impact_tick - bells[0].tick, 45)
	assert_eq(bells[0].area_shape.kind, ImpactShape.Kind.CIRCLE)
	_move_player(Vector2(-180, 0), 25)
	_step(20)
	assert_true(_find_events(SimEvent.ATTACK_HIT, &"v101_bell_ringer_attack").is_empty())
	director.detach()
	director = null
	session.dispose()
	session = null
	events.clear()
	sequence = 0
	_open(12, [_entry(12, 0, &"undertow", Vector2(150, 0))])
	_step(2)
	var lines := _find_events(SimEvent.ACTION_STARTED, &"v101_undertow_attack")
	assert_eq(lines.size(), 1)
	var first := lines[0]
	assert_eq(first.area_shape.kind, ImpactShape.Kind.LINE)
	assert_eq(first.area_impact_tick - first.tick, 40)
	_move_player(Vector2(0, 90), 9)
	_step(33)
	assert_true(_find_events(SimEvent.ATTACK_HIT, &"v101_undertow_attack").is_empty())
	assert_false(session.host().actor_statuses(player).has(StatusDef.SLOW))
	_move_player(Vector2.ZERO, 9)
	for tick: int in 300:
		_step()
		if session.host().actor_statuses(player).has(StatusDef.SLOW):
			break
	assert_true(session.host().actor_statuses(player).has(StatusDef.SLOW))
	if session.host().actor_statuses(player).has(StatusDef.SLOW):
		assert_eq(session.host().actor_statuses(player)[StatusDef.SLOW].magnitude_bps, 2000)


func test_prior_alternates_guard_and_bells_without_boss_credit() -> void:
	_open(10, [_entry(10, 0, &"drowned_prior", Vector2(40, 0))])
	_step(410)
	var guards := _find_events(SimEvent.ACTION_STARTED, &"v101_drowned_prior_guard")
	var bells := _find_events(SimEvent.ACTION_STARTED, &"v101_drowned_prior_bell")
	assert_gte(guards.size(), 1)
	assert_gte(bells.size(), 1)
	assert_lt(guards[0].tick, bells[0].tick)
	var supports := _bodies(TOTEM)
	assert_eq(supports.size(), 1)
	assert_true(director.reward_metadata(supports[0].actor.actor).is_empty())
	assert_eq(supports[0].elite_affix, &"")
	assert_false(director.run.conquered())
	assert_eq(director.reward_metadata(_bodies(&"drowned_prior")[0].actor.actor).profile_id, &"drowned_prior")


func test_abbess_toll_live_cap_phase_and_tidal_warning_cleanup() -> void:
	_open(21, [])
	for index: int in 960:
		_step()
		if _bodies(TOTEM).size() == 2:
			break
	var supports := _bodies(TOTEM)
	assert_eq(supports.size(), 2)
	if supports.size() != 2:
		return
	assert_eq(director.boss_driver.phase(), 1)
	for support: CombatantSnapshot in supports:
		assert_gte(support.actor.position.length(), 200.0)
		assert_lte(support.actor.position.length(), 220.0)
		assert_true(director.reward_metadata(support.actor.actor).is_empty())
		assert_eq(support.elite_affix, &"")
	assert_ne(supports[0].actor.position, supports[1].actor.position)
	assert_gt(_find_events(SimEvent.ACTION_STARTED, ORB).size(), 0)
	var boss := _bodies(BOSS)[0].actor.actor
	var removed := supports[0].actor.actor
	var retained := supports[1].actor.actor
	_damage(removed, session.host().actor_state(removed).hp())
	var refill_interval: int = AreaBossContent.record(BOSS)["phases"][0]["every_ticks"]
	for index: int in refill_interval + 200:
		_step()
		assert_lte(_bodies(TOTEM).size(), 2)
		if _bodies(TOTEM).size() == 2:
			break
	assert_eq(_bodies(TOTEM).size(), 2)
	assert_null(session.host().actor_state(removed))
	assert_not_null(session.host().actor_state(retained))
	var bhp := session.host().actor_state(boss).hp()
	var bmax := session.host().actor_state(boss).max_hp()
	_damage(boss, bhp - floori(bmax * 0.50))
	_step()
	assert_eq(director.boss_driver.phase(), 2)
	var phase_two_tick := session.host().tick()
	for index: int in 660:
		_step()
		if not _find_events(SimEvent.ACTION_STARTED, TIDE).is_empty():
			break
	var tide := _find_events(SimEvent.ACTION_STARTED, TIDE)
	assert_eq(tide.size(), 1)
	if tide.size() != 1:
		return
	var warning := tide[0]
	assert_eq(warning.area_impact_tick - warning.tick, 50)
	assert_eq(warning.area_shape.kind, ImpactShape.Kind.LINE)
	assert_eq(warning.area_shape.width, 80.0)
	assert_eq(warning.area_shape.range_units, 1200.0)
	assert_true(warning.area_shape.contains(Vector2(599, warning.area_shape.center.y + 40.0)))
	assert_false(warning.area_shape.contains(Vector2(599, warning.area_shape.center.y + 41.0)))
	assert_eq(session.host().actor_snapshot(boss).attack_interval_ticks, 70)
	var previous := -1
	var faster := false
	for orb: SimEvent in _find_events(SimEvent.ACTION_STARTED, ORB):
		if orb.tick < phase_two_tick:
			continue
		if previous >= 0:
			faster = faster or orb.tick - previous == 70
		previous = orb.tick
	assert_true(faster, "Actual phase-two orb cadence reaches 70 ticks when uninterrupted.")
	_move_player(Vector2(0, warning.area_shape.center.y + 90.0), 12)
	_step(40)
	assert_true(_find_events(SimEvent.ATTACK_HIT, TIDE).is_empty())
	var pulse_count := _find_events(SimEvent.FRIENDLY_HEAL_PULSE, HEAL).size()
	var orb_hit_count := _find_events(SimEvent.ATTACK_HIT, ORB).size()
	_damage(boss, session.host().actor_state(boss).hp())
	_step(150)
	assert_true(director.run.conquered())
	assert_eq(session.host().actor_count(Combatant.Team.ENEMY), 0)
	assert_eq(session.spawner().pending_count(), 0)
	assert_eq(_find_events(SimEvent.FRIENDLY_HEAL_PULSE, HEAL).size(), pulse_count)
	assert_eq(_find_events(SimEvent.ATTACK_HIT, ORB).size(), orb_hit_count)


func test_bounded_guidance_commits_heading_after_thirty_ticks() -> void:
	var orb := AreaBossContent.spawn(BOSS, Vector2.ZERO, 1).action_definitions[0]
	assert_eq(orb.projectile_guidance_ticks, 30)
	assert_true(orb.projectile_ends_with_source)
	assert_true(orb.validate().is_valid())
	var stats := StatBlock.create(1000, 10, 0)
	stats.projectile_speed = StatRegistry.BPS
	var action := ActionInstance.pending(ActorRef.create(1, 2), ActorRef.create(1, 1), orb)
	action.release_origin = Vector2.ZERO
	action.release_target = Vector2(220, 0)
	action.release_tick = 0
	action.source_stats = stats
	var flight := ActionFlight.create(action, Combatant.Team.ENEMY)
	assert_not_null(flight)
	for index: int in range(1, 31):
		assert_false(flight.step_selected_target(index, Vector2(220, float(index) * 4.0)).is_finite())
	var prior_heading := flight.travel_direction_at(30)
	var prior_center := flight.guided_segment()[1]
	assert_false(flight.step_selected_target(31, Vector2(220, -200)).is_finite())
	assert_almost_eq(flight.travel_direction_at(31).dot(prior_heading), 1.0, EPS)
	assert_almost_eq(flight.guided_segment()[1].distance_to(prior_center), 4.0, EPS)


func test_real_idle_melee_retargets_and_kills_a_bell_toll_summon() -> void:
	_open(21, [], Vector2.ZERO, 11, 250)
	for index: int in 960:
		_step()
		if _bodies(TOTEM).size() == 2:
			break
	var supports := _bodies(TOTEM)
	assert_eq(supports.size(), 2)
	if supports.size() != 2:
		return
	var ids: Array[ActorRef] = [supports[0].actor.actor, supports[1].actor.actor]
	assert_true(session.bind_player_source(WarriorController.create(player)))
	var killed_support := false
	for index: int in 300:
		_step()
		for ref: ActorRef in ids:
			killed_support = killed_support or session.host().actor_state(ref) == null
		if killed_support:
			break
	assert_true(killed_support, "Unassisted idle controller can reach and break the healing formation.")
	assert_eq(_bodies(BOSS).size(), 1)


func test_abbess_rank_one_enrage_uses_300_seconds_and_15_second_stacks() -> void:
	_open(21, [])
	var boss := _bodies(BOSS)[0].actor.actor
	var state := session.host().actor_state(boss)
	var base_magic: int = AreaBossContent.record(BOSS)["matk"]
	@warning_ignore("integer_division")
	var one_stack := base_magic * 1000 / StatRegistry.BPS
	@warning_ignore("integer_division")
	var two_stacks := base_magic * 2000 / StatRegistry.BPS
	_step(14401)
	assert_eq(state.final_stats().magic_atk, base_magic)
	_step(3599)
	assert_eq(session.host().tick(), 18000)
	assert_eq(state.final_stats().magic_atk, base_magic)
	_step()
	assert_eq(state.final_stats().magic_atk, base_magic + one_stack)
	_step(900)
	assert_eq(state.final_stats().magic_atk, base_magic + two_stacks)


func _wait_for_orb_release() -> SimEvent:
	for index: int in 960:
		_step()
		var releases := _find_events(SimEvent.PROJECTILE_RELEASED, ORB)
		if not releases.is_empty():
			return releases.back()
	assert_true(false, "Timed out waiting for a real guided projectile release.")
	return null


func _terminals_for(release: SimEvent) -> Array[SimEvent]:
	var result: Array[SimEvent] = []
	for event: SimEvent in events:
		if event.type in [SimEvent.ATTACK_HIT, SimEvent.ACTION_MISSED] and event.actor.equals(release.actor) \
				and event.action_sequence == release.action_sequence and event.impact_index == release.impact_index:
			result.append(event)
	return result


func test_lethal_player_normal_retires_inflight_orb_once_after_same_tick_deaths() -> void:
	_open(21, [], Vector2.ZERO, 11, 200000, 300.0)
	var release := _wait_for_orb_release()
	assert_not_null(release)
	if release == null:
		return
	var boss := _bodies(BOSS)[0].actor.actor
	var dummy := _receiver(&"cleanup_dummy", Vector2(0, 200))
	_damage(dummy, 1000)
	assert_eq(session.host().submit_attack(AttackIntent.create(10000, player, boss)), &"")
	_step()
	assert_null(session.host().actor_state(boss), "Actual shared normal action killed Abbess.")
	var terminals := _terminals_for(release)
	assert_eq(terminals.size(), 1)
	if terminals.size() != 1:
		return
	var terminal := terminals[0]
	assert_eq(terminal.type, SimEvent.ACTION_MISSED)
	assert_eq(terminal.miss_reason, ActionDelivery.SOURCE_RETIRED)
	assert_eq(terminal.action_def_id, ORB)
	assert_eq(terminal.tick, session.host().tick() - 1)
	var previous := 0
	var latest_death := 0
	var death_count := 0
	for event: SimEvent in events:
		if event.tick != terminal.tick:
			continue
		assert_gt(event.event_id, previous)
		previous = event.event_id
		if event.type == SimEvent.ACTOR_DIED:
			latest_death = event.event_id
			death_count += 1
	assert_eq(death_count, 2)
	assert_gt(terminal.event_id, latest_death)
	_step(120)
	assert_eq(_terminals_for(release).size(), 1, "No later hit/duplicate miss from a retired source.")


func test_missing_orb_target_resolves_once_then_source_cleanup_cannot_duplicate_it() -> void:
	_open(21, [])
	var release := _wait_for_orb_release()
	assert_not_null(release)
	if release == null:
		return
	assert_true(session.host().remove_actor(player))
	_step()
	var terminals := _terminals_for(release)
	assert_eq(terminals.size(), 1)
	if terminals.size() == 1:
		assert_eq(terminals[0].type, SimEvent.ACTION_MISSED)
	_step(120)
	assert_eq(_terminals_for(release).size(), 1)


func test_formation_leader_walks_into_distant_support_ring_and_receives_real_heal() -> void:
	_open(21, [], Vector2(0, -120))
	_step(180)
	var boss := _bodies(BOSS)[0].actor.actor
	# Follow the leader with ordinary movement, inside the reachable patrol disc.
	# A close melee opponent makes the minimum-200 spawn distance initially
	# incompatible with being within the leader's 120-radius healing ring.
	for index: int in 600:
		var leader := session.host().actor_snapshot(boss)
		var follow := (leader.actor.position + Vector2(0, 24)).limit_length(220.0)
		_move_player(follow, 1)
		if _bodies(TOTEM).size() == 2:
			break
	var supports := _bodies(TOTEM)
	assert_eq(supports.size(), 2)
	if supports.size() != 2:
		return
	var initial := session.host().actor_snapshot(boss).actor.position
	var initial_nearest := INF
	for support: CombatantSnapshot in supports:
		initial_nearest = minf(initial_nearest, initial.distance_to(support.actor.position))
	assert_gt(initial_nearest, 120.0, "The formation cannot heal until the leader actually walks into range.")
	var state := session.host().actor_state(boss)
	var boss_max := state.max_hp()
	_damage(boss, floori(boss_max * 0.10))
	var healed: SimEvent
	for index: int in 660:
		_step()
		for event: SimEvent in _find_events(SimEvent.ALLY_HEALED, HEAL):
			if event.other_actor.equals(boss):
				healed = event
				break
		if healed != null:
			break
	assert_not_null(healed, "A living distant Totem must eventually heal a wounded leader through real movement.")
	if healed == null:
		return
	assert_eq(healed.amount, floori(boss_max * 0.02))
	var final := session.host().actor_snapshot(boss).actor.position
	assert_gt(initial.distance_to(final), 1.0)
	assert_lte(final.length(), 220.0)
	var healer := session.host().actor_snapshot(healed.actor)
	assert_not_null(healer)
	assert_lte(final.distance_to(healer.actor.position), 120.0 + EPS)


func test_ranged_idle_reaches_guarded_support_without_chasing_outside_disc() -> void:
	_open(21, [], Vector2.ZERO, 11, 250, 300.0)
	for index: int in 960:
		_step()
		if _bodies(TOTEM).size() == 2:
			break
	var supports := _bodies(TOTEM)
	assert_eq(supports.size(), 2)
	if supports.size() != 2:
		return
	var ids: Array[ActorRef] = [supports[0].actor.actor, supports[1].actor.actor]
	assert_true(session.bind_player_source(WarriorController.create(player, Vector2.ZERO, null, null, true)))
	var killed := false
	for index: int in 600:
		_step()
		assert_lte(session.host().actor_snapshot(player).actor.position.length(), 220.0 + EPS)
		for ref: ActorRef in ids:
			killed = killed or session.host().actor_state(ref) == null
		if killed:
			break
	assert_true(killed, "The existing typed reach policy must break the formation with normal attacks.")
	assert_eq(_bodies(BOSS).size(), 1)


## Delayed admission and one already committed action may move the actual cast
## off its due tick. At most two of the current longest 65-tick actions fit
## ahead of it; compare deadlines with that bounded scheduler slack, not wall time.
func test_abbess_toll_opening_and_repeat_deadline_survive_phase_change_and_full_cap() -> void:
	var row := AreaBossContent.record(BOSS)
	var opening: Dictionary = row["phases"][0]
	var later: Dictionary = row["phases"][1]
	var repeat: int = opening["every_ticks"]
	var first: int = opening.get("first_ticks", repeat + 1)
	var warning_ticks: int = row["actions"][TOLL]["windup_ticks"]
	const QUEUE_SLACK := 130
	assert_eq(int(later["every_ticks"]), repeat, "Only orbs accelerate in phase II, not Toll.")
	_open(21, [])
	_step(first)
	assert_true(_find_events(SimEvent.ACTION_STARTED, TOLL).is_empty(),
		"Even a legal opening Toll cannot start before its authored deadline.")
	assert_true(_bodies(TOTEM).is_empty())
	for index: int in QUEUE_SLACK + warning_ticks + 2:
		_step()
		if _bodies(TOTEM).size() == 2:
			break
	var initial_starts := _find_events(SimEvent.ACTION_STARTED, TOLL)
	var initial_releases := _find_events(SimEvent.AREA_UTILITY_RELEASED, TOLL)
	var supports := _bodies(TOTEM)
	assert_eq([initial_starts.size(), initial_releases.size(), supports.size()], [1, 1, 2])
	if initial_starts.size() != 1 or initial_releases.size() != 1 or supports.size() != 2:
		return
	var first_start := initial_starts[0].tick
	assert_gte(first_start, first)
	assert_lte(first_start, first + QUEUE_SLACK)
	assert_eq(initial_releases[0].tick - first_start, warning_ticks)
	var lost := supports[0].actor.actor
	var kept := supports[1].actor.actor
	var boss := _bodies(BOSS)[0].actor.actor
	_damage(lost, session.host().actor_state(lost).hp())
	var state := session.host().actor_state(boss)
	_damage(boss, state.hp() - floori(state.max_hp() * 0.50))
	_step()
	assert_eq(director.boss_driver.phase(), 2)
	# Crossing the phase while a slot is vacant must not reset the first-delay
	# clock, release another immediate Toll or replenish on each frame.
	var earliest_repeat := first_start + repeat - QUEUE_SLACK
	while session.host().tick() < earliest_repeat:
		_step()
		assert_eq(_find_events(SimEvent.ACTION_STARTED, TOLL).size(), 1)
		assert_eq(_bodies(TOTEM).size(), 1)
	var latest_repeat := first_start + repeat + QUEUE_SLACK
	while session.host().tick() <= latest_repeat + warning_ticks + 1:
		_step()
		assert_lte(_bodies(TOTEM).size(), 2)
		if _bodies(TOTEM).size() == 2:
			break
	var repeat_starts := _find_events(SimEvent.ACTION_STARTED, TOLL)
	var repeat_releases := _find_events(SimEvent.AREA_UTILITY_RELEASED, TOLL)
	assert_eq([repeat_starts.size(), repeat_releases.size(), _bodies(TOTEM).size()], [2, 2, 2])
	if repeat_starts.size() != 2 or repeat_releases.size() != 2 or _bodies(TOTEM).size() != 2:
		return
	var second_start := repeat_starts[1].tick
	assert_gte(second_start, earliest_repeat)
	assert_lte(second_start, latest_repeat)
	assert_eq(repeat_releases[1].tick - second_start, warning_ticks)
	assert_ne(repeat_starts[0].action_sequence, repeat_starts[1].action_sequence)
	assert_null(session.host().actor_state(lost))
	assert_not_null(session.host().actor_state(kept))
	var tidal_before := _find_events(SimEvent.ACTION_STARTED, TIDE).size()
	var orbs_before := _find_events(SimEvent.ACTION_STARTED, ORB).size()
	# Leave both supports alive for a complete further due window. An
	# exhausted cap skips the cast, while both real attack tracks continue.
	while session.host().tick() <= second_start + repeat + QUEUE_SLACK + warning_ticks:
		_step()
		assert_eq(_bodies(TOTEM).size(), 2)
		assert_eq(_find_events(SimEvent.ACTION_STARTED, TOLL).size(), 2)
	assert_eq(_find_events(SimEvent.AREA_UTILITY_RELEASED, TOLL).size(), 2)
	assert_eq(session.spawner().pending_count(), 0)
	assert_gt(_find_events(SimEvent.ACTION_STARTED, TIDE).size(), tidal_before)
	assert_gt(_find_events(SimEvent.ACTION_STARTED, ORB).size(), orbs_before)
	assert_eq(director.boss_driver.phase(), 2)
