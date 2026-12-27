extends RefCounted
## Real director, spawn service and typed host at the boss wave, with a passive player of
## huge HP and no defense so every boss hit is exact and survivable.

var session := CombatSession.new()
var director: ConquestDirector
var player: ActorRef
var events: Array[SimEvent] = []
var errors: PackedStringArray = []


func _init(area_id: StringName, seed_value: int = 7, player_position: Vector2 = Vector2.ZERO) -> void:
	var content := AreaRunContent.for_area(area_id)
	director = ConquestDirector.new(session)
	director.report_error = func(message: String) -> void: errors.append(message)
	var diag := ValidationResult.new()
	session.start(1, seed_value, diag, &"rig", content.enemy_builder)
	director.configure_area(content)
	var stats := StatBlock.create(1000000, 1, 0)
	stats.move_speed = 0.0
	stats.attack_speed = 10000
	stats.cast_speed = 10000
	stats.projectile_speed = 10000
	var action := ActionDef.new()
	action.action_id = &"rig_hit"
	action.origin_family_id = &"sword"
	action.cooldown_group = action.action_id
	action.range_units = 30.0
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"rig", &"w1", stats, StatBlock.new())
	spawn.definition_id = &"rig"
	spawn.character_id = &"rig"
	spawn.team = Combatant.Team.PLAYER
	spawn.position = player_position
	spawn.radius = 14.0
	spawn.action_definitions = [action]
	spawn.normal_action_id = action.action_id
	player = session.register_player(spawn, null, diag)
	director.begin(player, seed_value, 21)


func boss() -> ActorRef:
	return director.boss_driver.boss


func boss_state() -> ActorCombatState:
	return session.host().actor_state(boss())


func step() -> StepResult:
	var result := session.step()
	events.append_array(result.events)
	return result


func run(ticks: int) -> void:
	for index: int in ticks:
		step()


## Steps until the boss driver is live (the boss is placed on the first spawn pass).
func start_fight() -> void:
	while not director.boss_driver.is_active():
		step()


## Test-only direct HP loss, outside any combat path.
func wound(hp_bps: int) -> void:
	var state := boss_state()
	var amount: int = state.hp() - state.max_hp() * hp_bps / 10000
	state.apply_damage(_raw(amount))


func _raw(amount: int) -> DamageRequest:
	var request := DamageRequest.create_v101(player, boss(), StatBlock.create(1, 0, 0), DamageRequest.PHYSICAL, 10000)
	request.pre_defense_amount = amount + boss_state().final_stats().physical_def
	request.source_position = session.snapshot().find(boss()).actor.position
	request.victim_position = request.source_position
	return request


func enemies(definition_id: StringName) -> Array[CombatantSnapshot]:
	var result: Array[CombatantSnapshot] = []
	for entry: CombatantSnapshot in session.snapshot().actors:
		if entry.team == Combatant.Team.ENEMY and entry.actor.definition_id == definition_id:
			result.append(entry)
	return result


func of_type(type: StringName, action_id: StringName) -> Array[SimEvent]:
	var result: Array[SimEvent] = []
	for event: SimEvent in events:
		if event.type == type and event.action_def_id == action_id:
			result.append(event)
	return result


func trace() -> String:
	var lines: PackedStringArray = []
	for event: SimEvent in events:
		lines.append("%d %s %d>%d %d %s" % [event.tick, event.type, event.actor.actor_id,
			event.other_actor.actor_id, event.applied_damage, event.action_def_id])
	for entry: CombatantSnapshot in session.snapshot().actors:
		lines.append("%d %s %d" % [entry.actor.actor.actor_id, entry.actor.position, entry.actor.hp])
	return "\n".join(lines)


func dispose() -> void:
	director.detach()
	session.dispose()
