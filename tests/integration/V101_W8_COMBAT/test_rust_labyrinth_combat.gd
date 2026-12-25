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
