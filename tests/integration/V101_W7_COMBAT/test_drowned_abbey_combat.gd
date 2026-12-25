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
	var near := _receiver(&"near", Vector2(120, 0))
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
