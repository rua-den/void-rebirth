extends GutTest
## A real Colossus fight up to its first Exposed window, through the real presentation.

const Rig = preload("res://tests/integration/V101_LOOP_AREA_RUNTIME/area_rig.gd")

var _owns := false
var _rig: Rig


func after_each() -> void:
	if _rig != null:
		_rig.dispose()
		_rig = null
	if _owns:
		Rig.clean()
		_owns = false


func test_slam_position_and_guard_arc_through_exposed() -> void:
	_owns = Rig.guard(self)
	if not _owns:
		return
	_rig = Rig.new(&"area_03", 29, {&"str": 50, &"vit": 50}, 11, 21)
	assert_eq(_rig.errors, PackedStringArray())
	var view := ArenaView.new()
	add_child_autofree(view)
	view.set_area(&"area_03")
	var projection := CombatVisualProjection.new()
	var seen := {"slam": 0, "hidden": 0, "shown_after": 0, "exposed": 0, "mismatch": 0, "angle_error": 0.0, "impact": -1, "at": Vector2.INF}
	_rig.session.stepped.connect(func(result: StepResult) -> void:
		var snapshot: SimulationSnapshot = _rig.session.host().snapshot(true)
		view.render(snapshot, true)
		var rows := projection.prepare(result, false, snapshot)
		view.apply_typed_combat_events(rows)
		view.present_frame(1.0)
		var boss: CombatantSnapshot
		for entry: CombatantSnapshot in snapshot.actors:
			if entry.actor.definition_id == &"quarry_colossus":
				boss = entry
		if boss == null:
			return
		var enemy := view.enemy_layer().view_for(boss.actor.actor)
		if enemy == null:
			return
		for row: Dictionary in rows:
			if row.get("type") == SimEvent.ACTION_STARTED and row.has("area_shape") and seen["slam"] == 0:
				seen["slam"] = 1
				seen["impact"] = int(row["area_impact_tick"])
				seen["at"] = boss.actor.position
				var slot = view.telegraph_layer().active_slots().back()
				assert_almost_eq(slot.position.distance_to(boss.actor.position), 0.0, 0.01, "slam is centred on the boss")
				assert_eq(slot.position, row["area_shape"]["center"])
				assert_almost_eq(slot.radius, 110.0, 0.001)
		if not enemy.is_dying():
			seen["angle_error"] = maxf(seen["angle_error"], absf(angle_difference(enemy.guard_angle(), boss.facing.angle())))
			var exposed: bool = _rig.director.boss_driver.is_exposed(snapshot.tick)
			seen["exposed"] += 1 if exposed else 0
			seen["mismatch"] += 1 if exposed == enemy.guard_visible() else 0
			seen["hidden"] += 0 if enemy.guard_visible() else 1
			if seen["hidden"] > 0 and enemy.guard_visible():
				seen["shown_after"] += 1)
	for i: int in 1500:
		_rig.session.step()
		if i % 60 == 0:
			await wait_frames(1)
		if seen["shown_after"] > 5 or _rig.director.is_failed():
			break
	assert_false(_rig.director.is_failed())
	assert_eq(seen["slam"], 1)
	assert_gt(seen["exposed"], 100, "the authored window ran")
	assert_gt(seen["shown_after"], 5, "the arc returns")
	assert_lte(seen["mismatch"], 2, "arc hidden exactly while the driver says Exposed (boundary tick)")
	assert_almost_eq(seen["angle_error"], 0.0, 0.001)
