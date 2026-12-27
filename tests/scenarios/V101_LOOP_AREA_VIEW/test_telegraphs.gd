extends GutTest
## Warnings draw exactly the published geometry, fill to impact and clean up.

const Support = preload("res://tests/scenarios/V101_LOOP_AREA_VIEW/support.gd")
const Layer = preload("res://game/presentation/fx/telegraph_layer.gd")


func _layer(tick: int = 101) -> Layer:
	var layer := Layer.new()
	add_child_autofree(layer)
	layer.observe_snapshot(Support.world(tick, [[1, &"mire_matron"]]))
	return layer


func _apply(layer: Layer, rows: Array[Dictionary]) -> void:
	for row: Dictionary in rows:
		layer.apply_action_row(row)


## Membership by the drawn polygons: inside the first loop and outside the hole.
func _drawn_contains(layer: Layer, point: Vector2) -> bool:
	for slot: Layer.Slot in layer.active_slots():
		var local: Vector2 = slot.get_transform().affine_inverse() * point
		var loops := slot.outlines()
		if Geometry2D.is_point_in_polygon(local, loops[0]) and (loops.size() == 1
				or not Geometry2D.is_point_in_polygon(local, loops[1])):
			return true
	return false


func test_drawn_area_equals_the_published_shape_for_every_kind() -> void:
	var origin := Vector2(35, -20)
	var shapes: Dictionary = {
		"circle": ImpactShape.circle(origin, 90.0),
		"repeated": ImpactShape.circle(origin, 40.0).repeated(PackedVector2Array([Vector2.ZERO, Vector2(0, 60), Vector2(0, -60)])),
		"cone": ImpactShape.cone(origin, Vector2(-1, 2), 170.0, 100.0),
		"wide cone": ImpactShape.cone(origin, Vector2(1, 1), 120.0, 240.0),
		"line": ImpactShape.line(origin, Vector2(2, -1), 260.0, 46.0),
		"ring": ImpactShape.ring(origin, 70.0, 140.0),
	}
	var rotated: ImpactShape = shapes["repeated"].duplicate_shape()
	rotated.facing = Vector2(1, 1).normalized()
	shapes["rotated repeats"] = rotated
	for name: String in shapes:
		var shape: ImpactShape = shapes[name]
		var layer := _layer()
		_apply(layer, Support.started(shape))
		assert_eq(layer.active_count(), maxi(1, shape.offsets.size()), name)
		var wrong := 0
		var inside := 0
		for x: int in range(-300, 301, 7):
			for y: int in range(-300, 301, 7):
				# Off-axis so the polygon ray test never runs through a vertex.
				var point := origin + Vector2(x + 0.31, y + 0.17)
				var expected := shape.contains(point)
				# Skip points within a pixel of the boundary (arcs are polygons).
				var edge := false
				for step: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
					edge = edge or shape.contains(point + step) != expected
				if edge:
					continue
				inside += 1 if expected else 0
				if _drawn_contains(layer, point) != expected:
					wrong += 1
					gut.p("%s differs at %s" % [name, point - origin])
		assert_eq(wrong, 0, name)
		assert_gt(inside, 20, name)


func test_published_row_carries_detached_geometry() -> void:
	var shape := ImpactShape.circle(Vector2.ZERO, 40.0).repeated(PackedVector2Array([Vector2(0, 60)]))
	var row: Dictionary = Support.started(shape)[0]
	assert_true(row["area_shape"].is_read_only())
	shape.offsets[0] = Vector2(9, 9)
	assert_eq(row["area_shape"]["offsets"][0], Vector2(0, 60))


func test_fill_reaches_the_outline_at_impact_then_releases() -> void:
	var layer := _layer(101)
	_apply(layer, Support.started(ImpactShape.circle(Vector2.ZERO, 80.0), 1, &"a", 100, 160))
	var slot: Layer.Slot = layer.active_slots()[0]
	layer.observe_snapshot(Support.world(131, [[1, &"mire_matron"]]))
	assert_almost_eq(slot.progress, 0.5, 0.001)
	assert_almost_eq(slot.grow.scale.x, 0.5, 0.001)
	layer.sample(0.5)
	assert_almost_eq(slot.progress, 30.5 / 60.0, 0.001)
	layer.observe_snapshot(Support.world(161, [[1, &"mire_matron"]]))
	assert_almost_eq(slot.grow.scale.x, 1.0, 0.001)
	assert_eq(layer.active_count(), 1, "impact flash")
	layer.observe_snapshot(Support.world(180, [[1, &"mire_matron"]]))
	assert_eq(layer.active_count(), 0)


func test_lob_leaves_its_authored_zone() -> void:
	var zone: Dictionary = AreaBossContent.record(&"mire_matron")["actions"][&"v101_mire_matron_lob"]["zone"]
	var layer := _layer(101)
	_apply(layer, Support.started(ImpactShape.circle(Vector2.ZERO, 40.0), 1, &"v101_mire_matron_lob"))
	layer.observe_snapshot(Support.world(171, [[1, &"mire_matron"]]))
	assert_true(layer.active_slots()[0].zone_live)
	layer.observe_snapshot(Support.world(160 + int(zone["duration_ticks"]), [[1, &"mire_matron"]]))
	assert_eq(layer.active_count(), 1)
	layer.observe_snapshot(Support.world(161 + int(zone["duration_ticks"]), [[1, &"mire_matron"]]))
	assert_eq(layer.active_count(), 0)


func test_cleanup_on_cancel_death_missing_caster_and_attempt_end() -> void:
	var shape := ImpactShape.circle(Vector2.ZERO, 40.0)
	var layer := _layer()
	_apply(layer, Support.started(shape))
	layer.apply_action_row({"type": SimEvent.ACTION_CANCELLED, "generation": Support.GEN, "actor_id": 1, "action_instance_id": 1})
	assert_eq(layer.active_count(), 0, "cancel")
	_apply(layer, Support.started(shape))
	layer.apply_events([Support.Enemy.died_row(1)] as Array[Dictionary])
	assert_eq(layer.active_count(), 0, "death")
	_apply(layer, Support.started(shape))
	layer.observe_snapshot(Support.world(110, []))
	assert_eq(layer.active_count(), 0, "caster gone")
	layer.observe_snapshot(Support.world(111, [[1, &"mire_matron"]]))
	_apply(layer, Support.started(shape))
	layer.observe_snapshot(Support.world(112, [[1, &"mire_matron"]], false))
	assert_eq(layer.active_count(), 0, "attempt ended")
	layer.observe_snapshot(Support.world(113, [[1, &"mire_matron"]]))
	_apply(layer, Support.started(shape))
	var next := Support.world(1, [[1, &"mire_matron"]])
	next.generation = Support.GEN + 1
	layer.observe_snapshot(next)
	assert_eq(layer.active_count(), 0, "new generation")


func test_player_area_actions_are_not_warnings() -> void:
	var layer := _layer()
	_apply(layer, Support.started(ImpactShape.circle(Vector2.ZERO, 40.0), 900))
	assert_eq(layer.active_count(), 0)


func test_arena_view_clears_warnings_on_terminal_presentation() -> void:
	var view := ArenaView.new()
	add_child_autofree(view)
	view.render(Support.world(101, [[1, &"mire_matron"]]))
	view.apply_typed_combat_events(Support.started(ImpactShape.circle(Vector2.ZERO, 40.0)))
	assert_eq(view.telegraph_layer().active_count(), 1)
	view.retain_terminal_presentation()
	assert_eq(view.telegraph_layer().active_count(), 0)


func test_sampling_never_redraws_or_allocates_nodes() -> void:
	var layer := _layer(101)
	_apply(layer, Support.started(ImpactShape.circle(Vector2.ZERO, 40.0).repeated(
		PackedVector2Array([Vector2.ZERO, Vector2(0, 60), Vector2(0, -60)])), 1, &"v101_mire_matron_lob"))
	await wait_frames(3)
	var redraws := [0]
	for slot: Layer.Slot in layer.active_slots():
		slot.base.draw.connect(func() -> void: redraws[0] += 1)
		slot.grow.draw.connect(func() -> void: redraws[0] += 1)
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for i: int in 2000:
		layer.sample(float(i % 10) / 10.0)
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), nodes)
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_COUNT)), objects)
	await wait_frames(3)
	assert_eq(redraws[0], 0, "a running warning only changes transforms and modulation")


func test_pool_is_bounded_and_keeps_warnings_over_zones() -> void:
	var layer := _layer(101)
	var children := layer.get_child_count()
	for i: int in Layer.POOL_SIZE + 10:
		_apply(layer, Support.started(ImpactShape.circle(Vector2(i, 0), 40.0), 1, &"a", 100, 160, i + 1))
	assert_eq(layer.active_count(), Layer.POOL_SIZE)
	assert_eq(layer.get_child_count(), children)


func test_full_pool_evicts_a_lingering_zone_before_any_warning() -> void:
	var layer := _layer(101)
	_apply(layer, Support.started(ImpactShape.circle(Vector2(0, 999), 40.0), 1, &"v101_mire_matron_lob", 100, 160, 1))
	layer.observe_snapshot(Support.world(171, [[1, &"mire_matron"]]))
	assert_true(layer.active_slots()[0].zone_live)
	# Every later warning is older-or-newer than the zone; the oldest warning must survive.
	for i: int in Layer.POOL_SIZE - 1:
		_apply(layer, Support.started(ImpactShape.circle(Vector2(i, 0), 40.0), 1, &"a", 171, 231, i + 2))
	assert_eq(layer.active_count(), Layer.POOL_SIZE)
	_apply(layer, Support.started(ImpactShape.circle(Vector2(500, 0), 40.0), 1, &"a", 171, 231, 99))
	assert_eq(layer.active_count(), Layer.POOL_SIZE)
	var zones := 0
	var sequences: Array[int] = []
	for slot: Layer.Slot in layer.active_slots():
		zones += 1 if slot.zone_live else 0
		sequences.append(slot.sequence)
	assert_eq(zones, 0, "the zone goes first")
	assert_has(sequences, 2, "oldest warning kept")
	assert_has(sequences, 99)


func test_boss_hud_warning_comes_from_live_shape_and_expires_at_impact() -> void:
	var layer := _layer()
	layer.observe_snapshot(Support.world(101, [[1, &"ember_khan"]]))
	var shape := ImpactShape.line(Vector2.ZERO, Vector2.RIGHT, 320.0, 64.0)
	var rows := Support.started(shape, 1, &"v101_ember_khan_charge", 100, 145)
	_apply(layer, rows)
	assert_eq(layer.boss_warning_label(&"ember_khan"), "War Charge")
	assert_eq(layer.boss_warning_label(&"coal_warden"), "")
	layer.observe_snapshot(Support.world(146, [[1, &"ember_khan"]]))
	assert_eq(layer.boss_warning_label(&"ember_khan"), "", "The hazard is no longer a forthcoming hit.")
	layer.clear()
	assert_eq(layer.boss_warning_label(&"ember_khan"), "")


func test_abbess_warnings_are_live_boss_scoped_and_expire() -> void:
	var layer := _layer()
	for ability: StringName in [&"v101_abbess_of_tides_bell_toll", &"v101_abbess_of_tides_tidal_wave"]:
		layer.clear()
		layer.observe_snapshot(Support.world(101, [[1, &"abbess_of_tides"]]))
		var shape := ImpactShape.circle(Vector2.ZERO, 64.0) if ability == &"v101_abbess_of_tides_bell_toll" else ImpactShape.line(Vector2(-600, 30), Vector2.RIGHT, 1200.0, 80.0)
		_apply(layer, Support.started(shape, 1, ability, 100, 150))
		assert_eq(layer.boss_warning_label(&"abbess_of_tides"), "Bell Toll" if ability == &"v101_abbess_of_tides_bell_toll" else "Tidal Wave")
		assert_eq(layer.boss_warning_label(&"ember_khan"), "")
		layer.observe_snapshot(Support.world(151, [[1, &"abbess_of_tides"]]))
		assert_eq(layer.boss_warning_label(&"abbess_of_tides"), "")


func test_shelter_shows_safe_boundary_and_one_tip_per_generation() -> void:
	var layer := _layer()
	layer.observe_snapshot(Support.world(101, [[1, &"weeping_stag"]]))
	var shape := ImpactShape.outside_circle(Vector2(80, 25), 80.0)
	_apply(layer, Support.started(shape, 1, &"v101_weeping_stag_lament"))
	var slot: Layer.Slot = layer.active_slots()[0]
	assert_true(slot.shelter_tip)
	assert_eq(slot.position, shape.center)
	assert_false(shape.contains(shape.center))
	assert_true(shape.contains(shape.center + Vector2(81, 0)))
	assert_almost_eq(slot.outlines()[0][0].length(), 80.0, 0.01)
	assert_eq(layer.boss_warning_label(&"weeping_stag"), "Lament · Shelter inside · 1.0 s")
	_apply(layer, Support.started(shape, 1, &"v101_weeping_stag_lament", 100, 160, 2))
	assert_false(layer.active_slots()[1].shelter_tip)


func test_collapse_borders_follow_snapshot_and_clear_on_teardown() -> void:
	var layer := _layer()
	var warning := Support.world(101, [[1, &"herald_of_the_void"]])
	warning.collapse_shape = ImpactShape.outside_rect(Vector2(600, 330))
	warning.collapse_future_shape = ImpactShape.outside_rect(Vector2(480, 210))
	layer.observe_snapshot(warning)
	_apply(layer, Support.started(warning.collapse_shape, 1, &"v101_herald_collapse"))
	assert_eq(layer.active_count(), 1)
	assert_eq(layer.boss_warning_label(&"herald_of_the_void"), "Collapse · Stay inside · 1.0 s")
	var border := layer.get_node("CollapseBoundary")
	assert_eq(border.current, Rect2(-600, -330, 1200, 660))
	assert_eq(border.future, Rect2(-480, -210, 960, 420))
	warning.tick = 400
	warning.collapse_shape = ImpactShape.outside_rect(Vector2(555, 285))
	layer.observe_snapshot(warning)
	layer.sample(0.9)
	assert_eq(border.current, Rect2(-555, -285, 1110, 570))
	assert_eq(layer.active_count(), 1, "persistent live border counts as an active warning")
	layer.clear()
	assert_false(border.current.has_area())
	assert_false(border.future.has_area())
	assert_eq(layer.active_count(), 0)


func test_blink_shimmer_and_sigil_use_published_impact_tick() -> void:
	var layer := _layer()
	layer.observe_snapshot(Support.world(101, [[1, &"herald_of_the_void"], [2, &"caster"]]))
	var blink := ImpactShape.circle(Vector2(31, 62), 55.0)
	_apply(layer, Support.started(blink, 1, &"v101_herald_blink", 100, 145))
	var blink_slot: Layer.Slot = layer.active_slots()[0]
	assert_eq(blink_slot.position, blink.center)
	assert_false(blink_slot.grow.visible)
	layer.observe_snapshot(Support.world(116, [[1, &"herald_of_the_void"], [2, &"caster"]]))
	assert_true(blink_slot.grow.visible)
	var sigil := ImpactShape.circle(Vector2(-17, 42), 50.0)
	_apply(layer, Support.started(sigil, 2, &"v101_caster_sigil", 115, 160, 2))
	var sigil_slot: Layer.Slot = layer.active_slots()[1]
	assert_eq(sigil_slot.grow.scale, Vector2.ONE)
	layer.observe_snapshot(Support.world(146, [[1, &"herald_of_the_void"], [2, &"caster"]]))
	assert_true(sigil_slot.rim.visible)
	assert_lt(sigil_slot.grow.scale.x, 0.5, "the inner rim shrinks over the fixed outer boundary")
	assert_eq(sigil_slot.position, sigil.center)
