class_name ConquestHarness
extends RefCounted
## Test-only: a CombatSession + ConquestDirector with a warrior of chosen strength.

var session := CombatSession.new()
var director := ConquestDirector.new(session)
var player: ActorRef = ActorRef.none()
var events: Array[ConquestEvent] = []
var placed_positions: Dictionary = {}  # spawn_id -> Vector2 at placement
var seed_value: int = 11


func _init() -> void:
	director.conquest_event.connect(_on_event)
	session.spawner().placed.connect(_on_placed)


func _on_event(event: ConquestEvent) -> void:
	events.append(event)


func dispose() -> void:
	director.detach()
	director.conquest_event.disconnect(_on_event)
	session.spawner().placed.disconnect(_on_placed)
	session.dispose()


func _on_placed(result: SpawnResult) -> void:
	var snap: CombatantSnapshot = session.snapshot().find(result.actor)
	if snap != null:
		placed_positions[result.spawn_id] = snap.actor.position


## attack_flat/hp_flat strengthen the warrior (debug player); zero = plain level-1 warrior.
func start(attempt: int, start_wave: int, final_wave: int, attack_flat: int, hp_flat: int, keep: bool = false) -> void:
	var diag := ValidationResult.new()
	assert(session.start(attempt, seed_value, diag), diag.summary())
	var spawn: ActorSpawn = ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO)
	if attack_flat > 0 or hp_flat > 0:
		spawn.contributions.append(StatContribution.create(&"debug", StatBlock.create(hp_flat, attack_flat, 0), StatBlock.new()))
	player = session.register_player(spawn, null, diag)
	session.host().add_source(WarriorController.create(player, Vector2.ZERO, null, diag))
	if keep:
		director.retry(player)
	else:
		director.begin(player, seed_value, start_wave, final_wave)


func types() -> Array[StringName]:
	var out: Array[StringName] = []
	for event: ConquestEvent in events:
		out.append(event.type)
	return out


func count(type: StringName) -> int:
	return types().count(type)


func step_until(max_ticks: int, stop_type: StringName) -> int:
	for tick: int in max_ticks:
		session.step()
		if count(stop_type) > 0:
			return tick
	return -1


func live_enemies() -> int:
	var n: int = 0
	for entry: CombatantSnapshot in session.snapshot().actors:
		if entry.team == Combatant.Team.ENEMY:
			n += 1
	return n
