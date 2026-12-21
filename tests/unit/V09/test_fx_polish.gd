extends GutTest
## V09 polish round 2: number lanes, slash anchoring, measured anchors, calm level-up cue.

const Support = preload("res://tests/unit/V04/enemy_test_support.gd")

var _fx: FxLayer


func before_each() -> void:
	_fx = FxLayer.new()
	_fx.bind_player(1, &"warrior")


func after_each() -> void:
	_fx.free()


func _numbers() -> Array[FxEffect]:
	var out: Array[FxEffect] = []
	for e: FxEffect in _fx._pool:
		if e.active and e.kind == FxEffect.Kind.NUMBER:
			out.append(e)
	return out


func test_burst_numbers_fan_out_without_overlap() -> void:
	# Four targets at the same spot (a 4x burst on a clump) must not print on top of each other.
	var rows: Array = []
	for i: int in 4:
		var row: Dictionary = FxTestRows.hit(20 + i, 1, 2 + i, 10 + i)
		row["target_position"] = Vector2(90.0, 10.0)
		rows.append(row)
	_fx.apply_events(FxTestRows.rows(rows))
	var numbers: Array[FxEffect] = _numbers()
	assert_eq(numbers.size(), 4)
	for i: int in numbers.size():
		for j: int in range(i + 1, numbers.size()):
			var a: Vector2 = FxPainter.number_position(numbers[i])
			var b: Vector2 = FxPainter.number_position(numbers[j])
			assert_true(absf(a.x - b.x) >= 52.0 or absf(a.y - b.y) >= 24.0, "numbers %d and %d overlap" % [i, j])


func test_numbers_on_one_target_stack_into_separate_lanes() -> void:
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 7), FxTestRows.hit(2, 1, 2, 9)]))
	var numbers: Array[FxEffect] = _numbers()
	assert_eq(numbers.size(), 2)
	assert_ne(numbers[0].to, numbers[1].to, "second number takes another lane")


func test_slash_apex_lands_on_the_target() -> void:
	var slash := FxEffect.new()
	for pair: Array in [[Vector2(100.0, 40.0), Vector2(190.0, 60.0)], [Vector2(300.0, 40.0), Vector2(210.0, 40.0)]]:
		slash.pos = pair[0]
		slash.to = pair[1]
		var dir: Vector2 = (slash.to - slash.pos).normalized()
		var apex: Vector2 = FxPainter.slash_center(slash) + dir * FxPainter.slash_radius(slash)
		assert_lt(apex.distance_to(slash.to), 0.01, "the cut's apex is on the target chest, along the swing direction")
		assert_lt(FxPainter.slash_center(slash).distance_to(slash.to), 80.0, "arc stays around the target")


func test_explicit_height_moves_the_chest_anchor() -> void:
	_fx.set_actor_height(2, 200.0)
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10)]))
	var flash_y: float = NAN
	for e: Dictionary in _fx.live_effects():
		if e["kind"] == FxEffect.Kind.HIT_FLASH:
			flash_y = (e["pos"] as Vector2).y
	# Target ground y is 20 (FxTestRows: 10 * target id).
	assert_almost_eq(flash_y, 20.0 - 200.0 * FxLayer.CHEST_FRACTION, 0.01)


func test_invalid_height_is_ignored_and_clear_forgets_it() -> void:
	_fx.set_actor_height(2, -5.0)
	_fx.set_actor_height(3, NAN)
	assert_eq(_fx._heights.size(), 0)
	_fx.set_actor_height(2, 120.0)
	_fx.clear()
	assert_eq(_fx._heights.size(), 0)


func test_player_rig_height_drives_the_attacker_anchor() -> void:
	var arena := Node2D.new()
	add_child_autofree(arena)
	var rig := PlayerRig.new()
	rig.configure(ActorRef.create(1, 1), &"warrior")
	rig.set_display_scale(2.0)
	arena.add_child(rig)
	var layer := FxLayer.new()
	layer.bind_player(1, &"warrior")
	arena.add_child(layer)
	layer.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10)]))
	var slash_y: float = NAN
	for e: Dictionary in layer.live_effects():
		if e["kind"] == FxEffect.Kind.SLASH:
			slash_y = (e["pos"] as Vector2).y
	assert_almost_eq(slash_y, -rig.body_height() * FxLayer.CHEST_FRACTION, 0.01)
	assert_gt(rig.body_height(), 100.0, "the rig reports a real height")


func test_enemy_view_height_drives_the_victim_anchor() -> void:
	var arena := FakeArena.new()
	add_child_autofree(arena)
	var actors: Array[CombatantSnapshot] = [Support.actor(7, &"grunt", Vector2(90.0, 10.0))]
	arena.layer.render(Support.snapshot(actors, 1))
	var layer := FxLayer.new()
	layer.bind_player(1, &"warrior")
	arena.add_child(layer)
	var row: Dictionary = FxTestRows.hit(1, 1, 7, 10)
	row["generation"] = Support.GEN
	row["target_position"] = Vector2(90.0, 70.0)
	layer.apply_events(FxTestRows.rows([row]))
	var view: EnemyView = arena.layer.view_for(ActorRef.create(Support.GEN, 7))
	assert_not_null(view)
	var height: float = -view.silhouette_bounds().position.y
	var flash_y: float = NAN
	for e: Dictionary in layer.live_effects():
		if e["kind"] == FxEffect.Kind.HIT_FLASH:
			flash_y = (e["pos"] as Vector2).y
	assert_almost_eq(flash_y, 70.0 - height * FxLayer.CHEST_FRACTION, 0.01)
	assert_ne(flash_y, 70.0 - FxLayer.CHEST_LIFT, "not the fixed fallback offset")


func test_level_up_cue_scales_with_player_height() -> void:
	_fx.set_actor_height(1, 300.0)
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 4)]))
	var level: Dictionary = {"type": "level_up", "attempt_id": 1, "session_generation": 1, "character_id": "c1", "level": 3}
	assert_eq(_fx.apply_reward(level, Vector2.ZERO), 1)
	var ring: FxEffect
	for e: FxEffect in _fx._pool:
		if e.active and e.kind == FxEffect.Kind.LEVEL_RING:
			ring = e
	assert_not_null(ring)
	assert_almost_eq(ring.size, 300.0 / FxLayer.DEFAULT_PLAYER_HEIGHT, 0.001)


func test_delayed_effect_is_not_drawn_before_its_start() -> void:
	var canvas := Node2D.new()
	var e := FxEffect.new()
	e.kind = FxEffect.Kind.HIT_FLASH
	e.age = -0.1
	e.ttl = 0.24
	var dispatched: Array[bool] = []
	canvas.draw.connect(func() -> void:
		dispatched.append(FxPainter.paint(canvas, e, true, false, ThemeDB.fallback_font)))
	add_child_autofree(canvas)
	await wait_process_frames(2)
	assert_eq(dispatched, [false], "the delayed effect is skipped in a real draw pass")
	e.age = 0.1
	canvas.queue_redraw()
	await wait_process_frames(2)
	assert_eq(dispatched, [false, true], "the same effect reaches its painter after its start")


class FakeArena extends Node2D:
	var layer := EnemyLayer.new()

	func _init() -> void:
		add_child(layer)

	func enemy_layer() -> EnemyLayer:
		return layer


func test_death_diamond_vertices_skip_degenerate_and_keep_normal_triangles() -> void:
	var center := Vector2(450.0, -200.0)
	assert_eq(FxPainter.diamond_vertices(center, 0.0, 0.0, 0.0).size(), 0)
	assert_eq(FxPainter.diamond_vertices(center, 0.0, 0.12, 0.06).size(), 0)
	assert_eq(FxPainter.diamond_vertices(center, NAN, 4.0, 2.0).size(), 0)
	assert_eq(FxPainter.diamond_vertices(Vector2.INF, 0.0, 4.0, 2.0).size(), 0)
	for p: float in [0.0, 0.5, 0.9, 0.99, 0.9999, 1.0]:
		var shrink: float = pow(1.0-p, 0.8)
		var points := FxPainter.diamond_vertices(center, 1.23, 6.0*shrink, 3.0*shrink)
		if not points.is_empty():
			assert_eq(Geometry2D.triangulate_polygon(points).size(), 6, "visible diamond is triangulable")
		else:
			assert_lt(3.0*shrink, 0.25)
