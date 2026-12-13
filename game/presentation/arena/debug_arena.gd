extends Node2D
## Runnable debug arena (F04-T05): `<engine> --path . res://game/presentation/arena/debug_arena.tscn`.
## TEMPORARY: a stationary dummy Warrior (no controller) stands at the arena center and a small
## debug enemy list chases and kills it. F05/F06 replace the dummy with a real player +
## controller via CombatSession.register_player(); F07 replaces the debug list with wave
## schedules. This scene only renders host snapshots and never moves an actor.

const DEBUG_ENEMIES: Array[StringName] = [
	&"grunt", &"swarmer", &"grunt", &"brute", &"swarmer", &"grunt", &"swarmer", &"brute"
]
const ATTEMPT_ID: int = 1
const RUN_SEED: int = 20261213
## Fits the 960x540 viewport around the 1200x660 arena.
const VIEW_SCALE: float = 0.78

var _session := CombatSession.new()
var _view := ArenaView.new()
var _frames: int = 0


func _ready() -> void:
	_view.arena = _session.arena().duplicate_definition()
	_view.position = Vector2(480.0, 270.0)
	_view.scale = Vector2(VIEW_SCALE, VIEW_SCALE)
	add_child(_view)
	add_child(_session.clock())
	var diagnostics := ValidationResult.new()
	if not _session.start(ATTEMPT_ID, RUN_SEED, diagnostics):
		push_error("debug_arena: start failed: %s" % diagnostics.summary())
		return
	var dummy: ActorSpawn = ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER, _session.arena().player_start, 1)
	_session.register_player(dummy, null, diagnostics)
	var requests: Array[SpawnRequest] = []
	for index: int in DEBUG_ENEMIES.size():
		requests.append(_session.make_request(SpawnRequest.make_id(1, 0, index), DEBUG_ENEMIES[index]))
	_session.enqueue_spawns(requests)
	_session.stepped.connect(_on_stepped)
	_view.render(_session.snapshot())


func _process(_delta: float) -> void:
	_frames += 1


func _on_stepped(_result: StepResult) -> void:
	_view.render(_session.snapshot())


func _exit_tree() -> void:
	var snap: SimulationSnapshot = _session.snapshot()
	var accounting: SpawnAccounting = _session.spawner().accounting()
	print("F04_SMOKE frames=%d tick=%d actors=%d placed=%d pending=%d fps=%d" % [
		_frames, snap.tick, snap.actors.size(), accounting.placed_total, accounting.pending, Engine.get_frames_per_second()
	])
	_session.stop()
