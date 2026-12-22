extends RefCounted
## Builders for area view tests: published rows made through the real projection.

const Enemy = preload("res://tests/unit/V04/enemy_test_support.gd")
const GEN: int = 3


static func started(shape: ImpactShape, source_id: int = 1, action_id: StringName = &"test_area",
		warning: int = 100, impact: int = 160, sequence: int = 1) -> Array[Dictionary]:
	var event := SimEvent.create(SimEvent.ACTION_STARTED, sequence, warning, ActorRef.create(GEN, source_id),
		ActorRef.create(GEN, 900), 0, 1, &"c")
	event.typed = true
	event.action_sequence = sequence
	event.action_def_id = action_id
	event.start_tick = warning
	event.release_tick = impact
	event.end_tick = impact + 10
	event.area_shape = shape
	event.area_warning_tick = warning
	event.area_impact_tick = impact
	var result := StepResult.new()
	result.tick = warning
	result.generation = GEN
	result.attempt_id = 1
	result.character_id = &"c"
	result.events.append(event)
	return CombatVisualProjection.resolved_events(result)


static func world(tick: int, enemies: Array, running: bool = true) -> SimulationSnapshot:
	var actors: Array[CombatantSnapshot] = [Enemy.player(900)]
	for entry: Array in enemies:
		actors.append(Enemy.actor(entry[0], entry[1], entry[2] if entry.size() > 2 else Vector2(200, 0)))
	var snapshot := Enemy.snapshot(actors, tick)
	snapshot.running = running
	return snapshot
