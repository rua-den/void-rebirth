extends RefCounted
## Test rig: a typed host with one trusted player and archetype enemies from data.

var host := SimulationHost.new()
var diag := ValidationResult.new()
var player: ActorRef
var events: Array[SimEvent] = []
var _player_sequence: int = 0


func _init(player_position: Vector2, attack: int = 100, player_range: float = 120.0) -> void:
	host.start(1, diag, 1, &"rig", true)
	player = add_player(player_position, attack, player_range)


func add_player(position: Vector2, attack: int = 100, player_range: float = 120.0) -> ActorRef:
	var stats := StatBlock.create(10000, attack, 0)
	stats.move_speed = 120.0
	stats.attack_speed = 10000
	stats.cast_speed = 10000
	stats.projectile_speed = 10000
	var action := ActionDef.new()
	action.action_id = &"rig_hit"
	action.origin_family_id = &"sword"
	action.cooldown_group = action.action_id
	action.range_units = player_range
	action.windup_ticks = 1
	action.recovery_ticks = 1
	action.cooldown_ticks = 2
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"rig", &"w1", stats, StatBlock.new())
	spawn.definition_id = &"rig"
	spawn.character_id = &"rig"
	spawn.team = Combatant.Team.PLAYER
	spawn.position = position
	spawn.radius = 14.0
	spawn.action_definitions = [action]
	spawn.normal_action_id = action.action_id
	return host.register_actor(spawn, diag)


func add(spawn: ActorSpawn) -> ActorRef:
	return host.register_actor(spawn, diag)


func control() -> void:
	host.add_source(EnemyChaseSource.new())


func position_of(ref: ActorRef) -> Vector2:
	return host.snapshot().find(ref).actor.position


func move_player(destination: Vector2) -> void:
	_player_sequence += 1
	host.submit_move(MoveIntent.toward_point(_player_sequence, player, destination, 0.0))


func attack(target: ActorRef) -> void:
	_player_sequence += 1
	host.submit_attack(AttackIntent.create(_player_sequence, player, target))


func step() -> StepResult:
	var result := host.step()
	events.append_array(result.events)
	return result


func run(ticks: int) -> void:
	for i: int in ticks:
		step()


func first(type: StringName, source: ActorRef) -> SimEvent:
	for event: SimEvent in events:
		if event.type == type and event.actor.equals(source):
			return event
	return null


func trace() -> String:
	var lines: PackedStringArray = []
	for event: SimEvent in events:
		lines.append("%d %s %d>%d %d" % [event.tick, event.type, event.actor.actor_id,
			event.other_actor.actor_id, event.applied_damage])
	for entry: CombatantSnapshot in host.snapshot().actors:
		lines.append("%d %s %d" % [entry.actor.actor.actor_id, entry.actor.position, entry.actor.hp])
	return "\n".join(lines)
