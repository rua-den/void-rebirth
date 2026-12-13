extends GutTest
## F05-T04/T05 headless debug fixtures (version fixture-v1-delegated-2026-12-13). One-enemy and
## multi-enemy runs through the shared host only; the trace is the comparison surface for F06.

const FIXTURE_VERSION: StringName = &"fixture-v1-delegated-2026-12-13"

## Depends on the shared test rig in tests/integration/F05/support/.
var _rig: F05Rig


func after_each() -> void:
	if _rig != null:
		_rig.finish()


func test_one_enemy_fixture_exact_trace() -> void:
	assert_eq(WarriorControllerParams.FIXTURE_LABEL, FIXTURE_VERSION)
	_rig = F05Rig.make()
	var grunt: ActorRef = _rig.add_enemy(&"grunt", Vector2(100, 0))
	_rig.run(19)
	assert_eq(_rig.me().actor.position, Vector2(47.5, 0))
	_rig.run(1)
	assert_eq(_rig.me().actor.position, Vector2(48, 0), "stops exactly at reach 52, never overshoots")
	_rig.run(100)
	assert_eq(_rig.hit_ticks_by(_rig.warrior), [19, 59, 99] as Array[int], "first attack on first tick in reach, 40-tick cadence")
	assert_eq(_rig.death_ids(), [grunt.actor_id])
	assert_eq(_rig.events_of(SimEvent.ATTACK_HIT)[0].amount, 18)
	assert_eq(_rig.unexpected_rejections().size(), 0)


func test_multi_enemy_fixture_is_deterministic_across_runs() -> void:
	var first: Array = _multi_trace()
	var second: Array = _multi_trace()
	assert_eq(first, second)
	var deaths: int = 0
	for row: Array in first:
		if row[1] == SimEvent.ACTOR_DIED:
			deaths += 1
	assert_eq(deaths, 5, "all five enemies died, chained without wasted hits")


func test_target_loss_and_pursuit_boundary_fixture() -> void:
	_rig = F05Rig.make()
	var inside: ActorRef = _rig.add_enemy(&"swarmer", Vector2(250, 0))
	var outside: ActorRef = _rig.add_enemy(&"swarmer", Vector2(-281, 0))
	_rig.run(300)
	assert_null(_rig.snap(inside), "pursued to the bound and killed")
	assert_not_null(_rig.snap(outside), "beyond the leash: never targeted")
	assert_eq(_rig.snap(outside).actor.hp, _rig.snap(outside).actor.max_hp)
	assert_lt(_rig.me().actor.position.length(), 10.001)


func _multi_trace() -> Array:
	var rig := F05Rig.make()
	for point: Vector2 in [Vector2(60, 40), Vector2(60, -40), Vector2(-90, 10), Vector2(200, 120), Vector2(-200, -100)]:
		rig.add_enemy(&"swarmer", point)
	rig.run(900)
	var trace: Array = []
	for event: SimEvent in rig.events:
		trace.append([event.tick, event.type, event.actor.actor_id, event.other_actor.actor_id, event.amount])
	rig.finish()
	return trace
