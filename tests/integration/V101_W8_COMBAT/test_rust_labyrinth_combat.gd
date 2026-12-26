extends GutTest

const AREA: StringName = &"area_06"
const CHARGER: StringName = &"charger"
const CHARGE: StringName = &"v101_charger_charge"
const TURRET: StringName = &"turret"
const BOSS: StringName = &"gearwright"
const DEPLOY: StringName = &"v101_gearwright_deploy"
const HEAT: StringName = &"v101_gearwright_overheat"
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
		seed_value: int = 11, hero_attack: int = 1, hero_range: float = 30.0,
		arena: ArenaDefinition = null, hero_action: ActionDef = null, hero_move_speed: float = 600.0) -> void:
	var content := AreaRunContent.for_area(AREA)
	assert_not_null(content)
	var diag := ValidationResult.new()
	session = CombatSession.new(arena)
	assert_true(session.start(1, seed_value, diag, HERO, content.enemy_builder), diag.summary())
	session.spawner().elites.chance_bps = StatRegistry.BPS
	session.spawner().elites.affix_pool = [EliteAffixes.ARMORED]
	session.spawner().elites.rust_mobile_affix_pool = [EliteAffixes.ARMORED]
	var stats := StatBlock.create(1000000, hero_attack, 0)
	stats.move_speed = hero_move_speed
	stats.attack_speed = StatRegistry.BPS
	stats.cast_speed = StatRegistry.BPS
	stats.projectile_speed = StatRegistry.BPS
	var action := ActionDef.new()
	action.action_id = &"fixture_attack"
	action.cooldown_group = action.action_id
	action.origin_family_id = &"sword"
	action.range_units = hero_range
	if hero_action != null:
		action = hero_action
		stats.magic_atk = hero_attack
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


func _wait_start(action_id: StringName, limit: int = 800) -> SimEvent:
	for index: int in limit:
		_step()
		var starts := _find_events(SimEvent.ACTION_STARTED, action_id)
		if not starts.is_empty():
			return starts.back()
	assert_true(false, "Timed out waiting for accepted action " + String(action_id))
	return null


func _opponent(position: Vector2) -> ActorRef:
	var diag := ValidationResult.new()
	var stats := StatBlock.create(1000, 1, 0)
	stats.attack_speed = StatRegistry.BPS
	stats.cast_speed = StatRegistry.BPS
	stats.projectile_speed = StatRegistry.BPS
	var normal := ActionDef.new()
	normal.action_id = &"dummy_attack"
	normal.origin_family_id = &"dummy"
	normal.cooldown_group = normal.action_id
	normal.range_units = 30.0
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"dummy", &"w8_test", stats, StatBlock.new())
	spawn.definition_id = &"dummy"
	spawn.character_id = &"dummy"
	spawn.team = Combatant.Team.PLAYER
	spawn.position = position
	spawn.radius = 10.0
	spawn.normal_action_id = normal.action_id
	spawn.action_definitions = [normal]
	var ref := session.host().register_actor(spawn, diag)
	assert_not_null(ref, diag.summary())
	return ref


func test_charge_sweeps_actual_first_contact_stops_and_knocks_only_one_body() -> void:
	_open(3, [_entry(3, 0, CHARGER, Vector2(-200, 0))])
	var warning := _wait_start(CHARGE)
	assert_not_null(warning)
	if warning == null:
		return
	assert_eq(warning.area_impact_tick - warning.tick, 45)
	assert_eq(warning.area_shape.width, 30.0)
	assert_lte(warning.area_shape.range_units, 260.0)
	var earlier := _opponent(Vector2(-80, 0))
	var tied := _opponent(Vector2(-80, 0))
	while session.host().tick() <= warning.area_impact_tick:
		_step()
	assert_true(_find_events(SimEvent.ATTACK_HIT, CHARGE).is_empty(),
		"No whole-line hit on warning release.")
	for index: int in 50:
		_step()
		if not _find_events(SimEvent.ATTACK_HIT, CHARGE).is_empty():
			break
	var hits := _find_events(SimEvent.ATTACK_HIT, CHARGE)
	assert_eq(hits.size(), 1)
	if hits.size() != 1:
		return
	assert_true(hits[0].other_actor.equals(earlier), "Earliest swept body; tie uses the lower ID.")
	assert_gt(hits[0].tick, warning.area_impact_tick)
	assert_eq(session.host().actor_snapshot(earlier).actor.position, Vector2(-50, 0))
	assert_eq(session.host().actor_snapshot(tied).actor.position, Vector2(-80, 0))
	assert_eq(session.host().actor_snapshot(player).actor.position, Vector2.ZERO)
	var src := _bodies(CHARGER)[0].actor.position
	assert_almost_eq(src.x, -95.0, 0.01)
	assert_eq(hits[0].projectile_contact_point, src)
	_step(45)
	assert_eq(_find_events(SimEvent.ATTACK_HIT, CHARGE).size(), 1)


func test_charge_detects_relative_crossing_between_ticks_even_when_both_endpoints_miss() -> void:
	_open(3, [_entry(3, 0, CHARGER, Vector2(-200, 0))])
	var warning := _wait_start(CHARGE)
	assert_not_null(warning)
	if warning == null:
		return
	# The ordinary controller moves once before this cast starts. Derive the
	# entire relative fixture from the accepted frozen warning, not spawn x.
	var crossing_origin := warning.area_shape.center + Vector2(96.0, 0.0)
	var hero_before := crossing_origin + Vector2(8.0, 14.0)
	var hero_after := hero_before - Vector2(10.0, 0.0)
	_move_player(hero_before, 20)
	var crossing_tick := warning.area_impact_tick + 16
	while session.host().tick() < crossing_tick:
		_step()
	assert_true(_find_events(SimEvent.ATTACK_HIT, CHARGE).is_empty())
	var before := _bodies(CHARGER)[0].actor.position
	assert_almost_eq(before.x, crossing_origin.x, EPS)
	assert_lt(session.host().actor_snapshot(player).actor.position.distance_to(hero_before), EPS)
	assert_gt(before.distance_to(hero_before), 15.0)
	assert_gt((before + Vector2(6.0, 0.0)).distance_to(hero_after), 15.0)
	_move_player(hero_after, 1)
	var hits := _find_events(SimEvent.ATTACK_HIT, CHARGE)
	assert_eq(hits.size(), 1, "The relative segments cross inside the radius despite both endpoint misses.")
	if hits.size() != 1:
		return
	assert_eq(hits[0].tick, crossing_tick)
	assert_lt(hits[0].swept_target_center.x, hero_before.x)
	assert_gt(hits[0].swept_target_center.x, hero_after.x)
	assert_almost_eq(hits[0].swept_target_center.y, 14.0, EPS)
	assert_true(hits[0].other_actor.equals(player))


func test_charge_contact_and_source_lethal_normal_on_same_tick_both_commit_once() -> void:
	_open(3, [_entry(3, 0, CHARGER, Vector2(-200, 0))], Vector2.ZERO, 11, 200000, 300.0)
	var warning := _wait_start(CHARGE)
	assert_not_null(warning)
	if warning == null:
		return
	var charger := _bodies(CHARGER)[0].actor.actor
	var length := warning.area_shape.center.length() - warning.area_shape.width * 0.5
	var contact_tick := warning.area_impact_tick + ceili(length / (360.0 / 60.0)) - 1
	while session.host().tick() < contact_tick:
		_step()
	assert_true(_find_events(SimEvent.ATTACK_HIT, CHARGE).is_empty())
	assert_eq(session.host().submit_attack(AttackIntent.create(10000, player, charger)), &"")
	_step()
	var dash_hits := _find_events(SimEvent.ATTACK_HIT, CHARGE)
	var normal_hits := _find_events(SimEvent.ATTACK_HIT, &"fixture_attack")
	assert_eq(dash_hits.size(), 1)
	assert_eq(normal_hits.size(), 1)
	if dash_hits.size() != 1 or normal_hits.size() != 1:
		return
	assert_eq(dash_hits[0].tick, contact_tick)
	assert_eq(normal_hits[0].tick, contact_tick)
	assert_true(normal_hits[0].killed)
	assert_gt(dash_hits[0].applied_damage, 0)
	assert_null(session.host().actor_state(charger))
	_step(90)
	assert_eq(_find_events(SimEvent.ATTACK_HIT, CHARGE).size(), 1)
	assert_true(_find_events(SimEvent.ACTION_MISSED, CHARGE).is_empty())


func test_charge_source_death_during_warning_cannot_land_later() -> void:
	_open(3, [_entry(3, 0, CHARGER, Vector2(-200, 0))], Vector2.ZERO, 11, 200000, 300.0)
	var warning := _wait_start(CHARGE)
	assert_not_null(warning)
	if warning == null:
		return
	var charger := _bodies(CHARGER)[0].actor.actor
	assert_eq(session.host().submit_attack(AttackIntent.create(10000, player, charger)), &"")
	_step()
	assert_null(session.host().actor_state(charger))
	_step(160)
	assert_true(_find_events(SimEvent.ATTACK_HIT, CHARGE).is_empty())
	assert_true(_find_events(SimEvent.ACTION_MISSED, CHARGE).is_empty())


func test_charge_miss_reaches_locked_endpoint_and_recovers_exactly_40_full_ticks() -> void:
	_open(3, [_entry(3, 0, CHARGER, Vector2(-200, 0))])
	var warning := _wait_start(CHARGE)
	assert_not_null(warning)
	if warning == null:
		return
	var endpoint := warning.area_shape.center + warning.area_shape.facing * warning.area_shape.range_units
	_move_player(Vector2(0, 100), 12)
	for index: int in 120:
		_step()
		if not _find_events(SimEvent.ACTION_MISSED, CHARGE).is_empty():
			break
	var misses := _find_events(SimEvent.ACTION_MISSED, CHARGE)
	assert_eq(misses.size(), 1)
	if misses.size() != 1:
		return
	assert_eq(misses[0].miss_reason, ActionScheduler.DASH_MISS)
	assert_eq(misses[0].end_tick, misses[0].tick + 41)
	assert_eq(_bodies(CHARGER)[0].actor.position, endpoint)
	assert_true(_find_events(SimEvent.ATTACK_HIT, CHARGE).is_empty())
	_step(40)
	assert_eq(_bodies(CHARGER)[0].actor.position, endpoint)
	for event: SimEvent in _find_events(SimEvent.ACTION_STARTED, &"v101_charger_attack"):
		assert_true(event.tick <= misses[0].tick or event.tick >= misses[0].end_tick)
	_step(3)
	assert_ne(_bodies(CHARGER)[0].actor.position, endpoint, "Movement resumes after the complete miss-recovery window.")


func test_stationary_turret_is_reachable_and_real_idle_can_kill_it() -> void:
	_open(14, [_entry(14, 0, TURRET, Vector2.INF)], Vector2.ZERO, 11, 250)
	var turret := _bodies(TURRET)[0]
	assert_gte(turret.actor.position.length(), 200.0)
	assert_lte(turret.actor.position.length(), 220.0)
	assert_eq(turret.actor.move_speed_units_per_second, 0.0)
	assert_true(session.bind_player_source(WarriorController.create(player)))
	for index: int in 300:
		_step()
		if session.host().actor_state(turret.actor.actor) == null:
			break
		assert_eq(_bodies(TURRET)[0].actor.position, turret.actor.position)
	assert_null(session.host().actor_state(turret.actor.actor))
	assert_eq(director.run.phase, ConquestRun.Phase.INTERMISSION)


func test_stationary_turret_fires_from_legal_placement_at_centered_target() -> void:
	_open(14, [_entry(14, 0, TURRET, Vector2.INF)])
	var turret := _bodies(TURRET)[0]
	var origin := turret.actor.position
	assert_almost_eq(origin.length(), 210.0, EPS)
	_step(180)
	assert_eq(session.host().actor_snapshot(player).actor.position, Vector2.ZERO)
	assert_eq(_bodies(TURRET)[0].actor.position, origin)
	var action := &"v101_turret_attack"
	assert_gt(_find_events(SimEvent.PROJECTILE_RELEASED, action).size(), 0,
		"A stationary teaching-wave turret must threaten a centered target.")
	var hits := _find_events(SimEvent.ATTACK_HIT, action)
	assert_gt(hits.size(), 0)
	for hit: SimEvent in hits:
		assert_true(hit.actor.equals(turret.actor.actor))
		assert_true(hit.other_actor.equals(player))
		assert_gt(hit.applied_damage, 0)


func test_stationary_turret_retirement_terminates_inflight_bolt_once(kill: bool = use_parameters([true, false])) -> void:
	_open(14, [_entry(14, 0, TURRET, Vector2.INF)], Vector2.ZERO, 11, 200000, 300.0)
	var turret := _bodies(TURRET)[0].actor.actor
	var action := &"v101_turret_attack"
	for index: int in 100:
		_step()
		if not _find_events(SimEvent.PROJECTILE_RELEASED, action).is_empty():
			break
	var launches := _find_events(SimEvent.PROJECTILE_RELEASED, action)
	assert_eq(launches.size(), 1)
	if launches.size() != 1:
		return
	assert_true(_find_events(SimEvent.ATTACK_HIT, action).is_empty())
	if kill:
		assert_eq(session.host().submit_attack(AttackIntent.create(10000, player, turret)), &"")
	else:
		assert_true(session.host().remove_actor(turret))
	_step()
	assert_null(session.host().actor_state(turret))
	var misses := _find_events(SimEvent.ACTION_MISSED, action)
	assert_eq(misses.size(), 1)
	if misses.size() != 1:
		return
	assert_eq(misses[0].miss_reason, ActionDelivery.SOURCE_RETIRED)
	assert_eq(misses[0].action_sequence, launches[0].action_sequence)
	assert_eq(misses[0].impact_index, launches[0].impact_index)
	assert_eq(misses[0].tick, session.host().tick() - 1)
	_step(90)
	assert_true(_find_events(SimEvent.ATTACK_HIT, action).is_empty())
	assert_eq(_find_events(SimEvent.ACTION_MISSED, action).size(), 1)


func test_charge_below_min_range_does_not_start() -> void:
	_open(3, [_entry(3, 0, CHARGER, Vector2(-80, 0))])
	_step(300)
	assert_true(_find_events(SimEvent.ACTION_STARTED, CHARGE).is_empty())
	assert_gt(_find_events(SimEvent.ACTION_STARTED, &"v101_charger_attack").size(), 0)


func test_charge_corner_warning_and_miss_stop_at_same_arena_endpoint() -> void:
	var arena := ArenaDefinition.fixture()
	arena.half_extents = Vector2(300, 200)
	_open(3, [_entry(3, 0, CHARGER, Vector2(100, 0))], Vector2(280, 0), 11, 1, 30.0, arena)
	var warning := _wait_start(CHARGE)
	assert_not_null(warning)
	if warning == null:
		return
	var endpoint := warning.area_shape.center + warning.area_shape.facing * warning.area_shape.range_units
	assert_almost_eq(endpoint.x, 300.0, EPS)
	_move_player(Vector2(280, 100), 12)
	for index: int in 120:
		_step()
		if not _find_events(SimEvent.ACTION_MISSED, CHARGE).is_empty():
			break
	assert_eq(_find_events(SimEvent.ACTION_MISSED, CHARGE).size(), 1)
	assert_eq(_bodies(CHARGER)[0].actor.position, endpoint)


func test_outer_patrol_last_survivor_is_killable_by_authored_gloves(role: StringName = use_parameters([
		&"riveter", &"vent_keeper"])) -> void:
	# A real held short weapon and authored player movement, with high damage
	# only to isolate pathing from durability. The final wave enemy must be
	# reachable without widening the player's patrol or injecting a hit.
	var diag := ValidationResult.new()
	var normal := V101W2BaseWeaponContent.normal_action(&"gloves", diag)
	assert_not_null(normal, diag.summary())
	if normal == null:
		return
	assert_eq(normal.range_units, 30.0)
	_open(12, [_entry(12, 0, role, Vector2(270.0, 0.0))], Vector2(220.0, 0.0), 11,
		200000, normal.range_units, null, normal, 120.0)
	var enemy := _bodies(role)[0].actor.actor
	assert_true(session.bind_player_source(WarriorController.create(player, Vector2.ZERO, null, diag)), diag.summary())
	var max_player_radius := 0.0
	for index: int in 2400:
		_step()
		max_player_radius = maxf(max_player_radius, session.host().actor_snapshot(player).actor.position.length())
		if session.host().actor_state(enemy) == null:
			break
	var landed := false
	for event: SimEvent in _find_events(SimEvent.ATTACK_HIT, normal.action_id):
		if event.other_actor.equals(enemy):
			landed = landed or event.killed
	assert_true(landed, "A live last-survivor ranged enemy must be killable by actual idle melee: " + String(role))
	assert_null(session.host().actor_state(enemy))
	assert_eq(director.run.phase, ConquestRun.Phase.INTERMISSION)
	assert_lte(max_player_radius, 220.0 + EPS, "No extension of the legal melee patrol.")


func test_riveter_and_vent_preserve_centered_ranged_spacing(role: StringName = use_parameters([
		&"riveter", &"vent_keeper"])) -> void:
	var row: Dictionary = EnemyArchetypeContent.hold_ranges()[role]
	var preferred_min := 135.0 if role == &"riveter" else 115.0
	var preferred_max := 175.0 if role == &"riveter" else 150.0
	assert_eq(float(row["preferred_min"]), preferred_min)
	assert_eq(float(row["preferred_max"]), preferred_max)
	assert_eq(float(row["retreat_below"]), 100.0 if role == &"riveter" else 85.0)
	assert_eq(int(row["retreat_limit_ticks"]), 40)
	assert_eq(float(row["engage_radius"]), 240.0, "Stay reachable to the existing 220/30 short melee patrol.")
	_open(12, [_entry(12, 0, role, Vector2(270.0, 0.0))])
	_step(600)
	var enemy := _bodies(role)[0]
	var gap := enemy.actor.position.length()
	assert_gte(gap, preferred_min - EPS)
	assert_lte(gap, preferred_max + EPS)
	assert_eq(enemy.attack_range, 180.0 if role == &"riveter" else 155.0)
	assert_gt(_find_events(SimEvent.ACTION_STARTED, StringName("v101_%s_attack" % role)).size(), 0)


func test_riveter_releases_one_ordered_three_bolt_burst() -> void:
	_open(8, [_entry(8, 0, &"riveter", Vector2(150, 0))])
	var start := _wait_start(&"v101_riveter_attack")
	assert_not_null(start)
	if start == null:
		return
	_step(55)
	var bolts := _find_events(SimEvent.PROJECTILE_RELEASED, &"v101_riveter_attack")
	assert_eq(bolts.size(), 3)
	if bolts.size() != 3:
		return
	for index: int in 3:
		assert_eq(bolts[index].action_sequence, start.action_sequence)
		assert_eq(bolts[index].impact_index, index)
		assert_eq(bolts[index].tick - start.tick, 24 + index * 12)


func test_vent_keeper_warns_frozen_target_then_iron_bailiff_chains_vent_into_charge() -> void:
	_open(12, [_entry(12, 0, &"vent_keeper", Vector2(130, 0))])
	var warning := _wait_start(&"v101_vent_keeper_attack")
	assert_not_null(warning)
	if warning == null:
		return
	assert_eq(warning.area_impact_tick - warning.tick, 45)
	assert_eq(warning.area_shape.center, Vector2.ZERO)
	_move_player(Vector2(0, 100), 12)
	_step(40)
	assert_true(_find_events(SimEvent.ATTACK_HIT, &"v101_vent_keeper_attack").is_empty())
	director.detach()
	director = null
	session.dispose()
	session = null
	events.clear()
	sequence = 0
	_open(10, [_entry(10, 0, &"iron_bailiff", Vector2(40, 0))])
	var vent := _wait_start(&"v101_iron_bailiff_vent")
	assert_not_null(vent)
	if vent == null:
		return
	var charge := _wait_start(&"v101_iron_bailiff_charge")
	assert_not_null(charge)
	if charge == null:
		return
	assert_gt(charge.tick, vent.area_impact_tick)
	assert_eq(charge.area_impact_tick - charge.tick, 45)
	assert_eq(_bodies(&"iron_bailiff").size(), 1)
	assert_eq(director.reward_metadata(_bodies(&"iron_bailiff")[0].actor.actor).profile_id, &"iron_bailiff")
	assert_false(director.run.conquered())


func _hit_boss_once(boss: ActorRef) -> SimEvent:
	var previous := _find_events(SimEvent.ATTACK_HIT, &"fixture_attack").size()
	sequence += 1
	assert_eq(session.host().submit_attack(AttackIntent.create(sequence, player, boss)), &"")
	_step()
	var hits := _find_events(SimEvent.ATTACK_HIT, &"fixture_attack")
	assert_eq(hits.size(), previous + 1)
	return hits.back() if hits.size() > previous else null


func test_gearwright_remains_reachable_to_held_family_at_patrol_boundary(family: StringName = use_parameters([
		&"sword", &"gloves", &"dagger", &"slingshot", &"wand"])) -> void:
	# The legal top-center boss spawn starts beyond the idle patrol disc. A
	# stationary boundary fixture isolates the ordinary chase before idle starts.
	var diag := ValidationResult.new()
	var normal := V101W2BaseWeaponContent.normal_action(family, diag)
	assert_not_null(normal, diag.summary())
	if normal == null:
		return
	_open(21, [], Vector2(0.0, -220.0), 11, 250, normal.range_units, null, normal)
	_step(300)
	var boss := _bodies(BOSS)[0]
	assert_eq(boss.attack_range, 55.0, "Do not shorten the authored boss attack reach.")
	assert_eq(session.host().actor_snapshot(player).attack_range, normal.range_units)
	assert_true(session.bind_player_source(WarriorController.create(player, Vector2.ZERO, null, diag,
		normal.delivery_kind == ActionDef.PROJECTILE)), diag.summary())
	_step(450)
	var boss_hits := 0
	for hit: SimEvent in _find_events(SimEvent.ATTACK_HIT, normal.action_id):
		if hit.other_actor.equals(boss.actor.actor):
			boss_hits += 1
	assert_gt(boss_hits, 0, "The actual idle controller must physically reach and damage Gearwright: " + String(family))
	assert_lte(session.host().actor_snapshot(player).actor.position.length(), 220.0 + EPS,
		"Do not enlarge the player's patrol clamp to fix this encounter.")


func test_gearwright_live_turret_cap_refills_only_vacancy_and_phase_two_chargers_once() -> void:
	_open(21, [])
	for index: int in 1000:
		_step()
		assert_lte(_bodies(TURRET).size() + session.spawner().pending_count(), 4)
		if _bodies(TURRET).size() == 4:
			break
	var turrets := _bodies(TURRET)
	assert_eq(turrets.size(), 4)
	if turrets.size() != 4:
		return
	var seen := {}
	for turret: CombatantSnapshot in turrets:
		assert_true(director.reward_metadata(turret.actor.actor).is_empty())
		assert_eq(turret.elite_affix, &"")
		assert_lte(turret.actor.position.length(), 220.0)
		assert_false(seen.has(turret.actor.position))
		seen[turret.actor.position] = true
	var first_count := _find_events(SimEvent.ACTION_STARTED, DEPLOY).size()
	assert_eq(first_count, 2)
	_step(500)
	assert_eq(_find_events(SimEvent.ACTION_STARTED, DEPLOY).size(), first_count, "Full live cap skips a call.")
	var removed := turrets[0].actor.actor
	_damage(removed, session.host().actor_state(removed).hp())
	for index: int in 1000:
		_step()
		assert_lte(_bodies(TURRET).size(), 4)
		if _bodies(TURRET).size() == 4:
			break
	assert_eq(_bodies(TURRET).size(), 4)
	assert_null(session.host().actor_state(removed))
	assert_eq(_find_events(SimEvent.ACTION_STARTED, DEPLOY).size(), first_count + 1)
	var boss := _bodies(BOSS)[0].actor.actor
	var state := session.host().actor_state(boss)
	_damage(boss, floori(state.max_hp() * 0.45))
	_step()
	assert_eq(director.boss_driver.phase(), 2)
	var chargers := _bodies(CHARGER)
	assert_eq(chargers.size(), 2)
	for charger: CombatantSnapshot in chargers:
		assert_true(director.reward_metadata(charger.actor.actor).is_empty())
		assert_eq(charger.elite_affix, &"")
	_step(900)
	assert_eq(_bodies(CHARGER).size(), 2, "The phase entry summons occur once.")
	assert_gt(_find_events(SimEvent.ACTION_STARTED, CHARGE).size(), 0, "Rewardless Chargers use their real charge script.")
	_damage(boss, state.hp())
	_step()
	assert_true(director.run.conquered())
	assert_eq(session.host().actor_count(Combatant.Team.ENEMY), 0)
	assert_eq(session.spawner().pending_count(), 0)
	var turret_hits := _find_events(SimEvent.ATTACK_HIT, &"v101_turret_attack").size()
	_step(160)
	assert_eq(_find_events(SimEvent.ATTACK_HIT, &"v101_turret_attack").size(), turret_hits)


func test_missed_overheat_uses_effective_exposure_and_locks_attacks(
		bonus: bool = use_parameters([false, true])) -> void:
	# Selected from the complete, natural Lv55 mixed T2/T3 route (113.03s
	# Gearwright encounter). Keep the authoring lock distinct from damage fixtures.
	var authored := AreaBossContent.record(BOSS)
	assert_eq(int(authored["max_hp"]), 250000)
	assert_eq(int(authored["patk"]), 160)
	assert_eq(float(authored["hold_range"]["engage_radius"]), 240.0)
	_open(21, [], Vector2.ZERO, 11, 200, 300.0)
	_step(200)
	var boss := _bodies(BOSS)[0].actor.actor
	var state := session.host().actor_state(boss)
	assert_eq(state.max_hp(), int(authored["max_hp"]))
	assert_eq(state.final_stats().physical_atk, int(authored["patk"]))
	_damage(boss, floori(state.max_hp() * 0.45))
	_step()
	assert_eq(director.boss_driver.phase(), 2)
	var warning := _wait_start(HEAT, 900)
	assert_not_null(warning)
	if warning == null:
		return
	assert_eq(warning.area_impact_tick - warning.tick, 60)
	assert_eq(warning.area_shape.radius, 90.0)
	assert_false(director.boss_driver.is_exposed(session.host().tick()))
	var raw := _hit_boss_once(boss)
	assert_not_null(raw)
	if raw == null:
		return
	var expected_normal := DamageFormula.compute(200, state.final_stats().physical_def)
	assert_eq(raw.amount, expected_normal)
	if bonus:
		var turret := _bodies(TURRET)[0].actor.actor
		_damage(turret, session.host().actor_state(turret).hp())
		_step()
	assert_eq(director.boss_driver.exposure_bonus_ready(), bonus)
	assert_eq(director.boss_driver.exposed_total(session.host().tick()), 0, "Warning and ready cue are not already exposure.")
	_move_player(warning.area_shape.center + Vector2(112, 0), 20)
	while session.host().tick() < warning.area_impact_tick:
		_step()
	assert_false(director.boss_driver.is_exposed(session.host().tick()))
	_step()
	assert_eq(_find_events(SimEvent.AREA_UTILITY_RELEASED, HEAT).size(), 1)
	assert_true(_find_events(SimEvent.ATTACK_HIT, HEAT).is_empty(), "A dodged Overheat still releases and exposes.")
	var first := warning.area_impact_tick + 1
	assert_eq(session.host().tick(), first)
	assert_true(director.boss_driver.is_exposed(first))
	var duration := 210 if bonus else 150
	assert_eq(director.boss_driver.exposed_remaining(first), duration)
	assert_eq(director.boss_driver.exposed_total(first), duration)
	assert_false(director.boss_driver.exposure_bonus_ready())
	var exposed := _hit_boss_once(boss)
	assert_not_null(exposed)
	if exposed != null:
		assert_eq(exposed.amount, DamageFormula.compute(260, state.final_stats().physical_def))
	var end := first + duration
	while session.host().tick() < end:
		assert_true(director.boss_driver.is_exposed(session.host().tick()))
		assert_eq(director.boss_driver.exposed_remaining(session.host().tick()), end - session.host().tick())
		_step()
	assert_false(director.boss_driver.is_exposed(end))
	assert_eq(director.boss_driver.exposed_remaining(end), 0)
	assert_eq(director.boss_driver.exposed_total(end), 0)
	assert_eq(int(AreaBossContent.record(BOSS)["actions"][HEAT]["exposed"]["ticks"]), 150)
	for event: SimEvent in events:
		if event.actor.equals(boss) and event.tick >= first and event.tick < end:
			assert_false(event.type in [SimEvent.ACTION_STARTED, SimEvent.ATTACK_HIT, SimEvent.AREA_UTILITY_RELEASED],
				"Gearwright must not start or deliver any attack during Exposed.")
	var recovered := _hit_boss_once(boss)
	assert_not_null(recovered)
	if recovered != null:
		assert_eq(recovered.amount, expected_normal)
	_step(180)
	var resumed := false
	for event: SimEvent in events:
		resumed = resumed or (event.actor.equals(boss) and event.type == SimEvent.ACTION_STARTED and event.tick >= end)
	assert_true(resumed, "Real attacks resume when exposure expires.")
