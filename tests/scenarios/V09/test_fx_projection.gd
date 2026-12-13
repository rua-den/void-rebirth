extends GutTest
## FxLayer driven by the real facade projection (MvpGame._resolved_visual_events), including a
## victim absent from the resolved snapshot and a boundary with read-only rows.

func test_removed_victim_still_bursts_from_projected_last_known_anchor() -> void:
	var result := StepResult.new()
	result.generation = 3
	result.attempt_id = 4
	result.character_id = &"player_warrior"
	result.tick = 10
	var attacker := ActorRef.create(3, 1)
	var target := ActorRef.create(3, 2)
	result.events.append(SimEvent.create(SimEvent.ATTACK_HIT, 1, 10, attacker, target, 55, 4, &"player_warrior"))
	result.events.append(SimEvent.create(SimEvent.ACTOR_DIED, 2, 10, target, ActorRef.none(), 0, 4, &"player_warrior"))
	var resolved: Dictionary = {1: Vector2(0, 0)}
	var previous: Dictionary = {1: Vector2(0, 0), 2: Vector2(80, 5)}
	var rows: Array[Dictionary] = MvpGame._resolved_visual_events(result, resolved, previous)
	assert_eq(rows.size(), 2)
	assert_eq(rows[0]["target_position_source"], &"last_known_snapshot")
	var fx := FxLayer.new()
	fx.bind_player(1, &"warrior")
	assert_eq(fx.apply_events(rows), 2)
	assert_eq(fx.count_kind(FxEffect.Kind.DEATH_BURST), 1)
	assert_eq(fx.count_kind(FxEffect.Kind.SLASH), 1)
	assert_eq(fx.apply_events(rows), 0, "re-emitted identical rows are duplicates")
	var numbers: Array[String] = []
	for entry: Dictionary in fx.live_effects():
		if entry["kind"] == FxEffect.Kind.NUMBER:
			numbers.append(entry["text"])
	assert_eq(numbers, ["55"], "number equals the projected formula_damage")
	assert_true(rows[0].is_read_only(), "layer consumed read-only rows without mutating them")
	fx.free()


func test_projection_without_any_position_yields_no_effects() -> void:
	var result := StepResult.new()
	result.generation = 1
	result.attempt_id = 1
	result.character_id = &"c"
	result.tick = 1
	result.events.append(SimEvent.create(SimEvent.ATTACK_HIT, 1, 1, ActorRef.create(1, 1), ActorRef.create(1, 2), 8, 1, &"c"))
	var rows: Array[Dictionary] = MvpGame._resolved_visual_events(result)
	var fx := FxLayer.new()
	assert_eq(fx.apply_events(rows), 1, "accepted event")
	assert_eq(fx.live_count(), 0, "but no guessed anchor, so no effect")
	fx.free()
