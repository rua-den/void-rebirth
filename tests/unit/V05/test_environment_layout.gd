extends GutTest
## V05 layout: determinism, playfield confinement, quality cost, depth helper.

const B := Rect2(-600.0, -330.0, 1200.0, 660.0)


func test_same_seed_same_layout_hash() -> void:
	var a := EnvironmentLayout.build(B, 77, false)
	var b := EnvironmentLayout.build(B, 77, false)
	assert_eq(a.signature(), b.signature())
	assert_gt(a.stones.size(), 100)


func test_different_seed_or_quality_changes_hash() -> void:
	var a := EnvironmentLayout.build(B, 77, false).signature()
	assert_ne(a, EnvironmentLayout.build(B, 78, false).signature())
	assert_ne(a, EnvironmentLayout.build(B, 77, true).signature())


func test_bounds_change_then_restore_is_stable() -> void:
	var first := EnvironmentLayout.build(B, 5, false).signature()
	var other := EnvironmentLayout.build(Rect2(-400, -250, 800, 500), 5, false).signature()
	assert_ne(first, other)
	assert_eq(first, EnvironmentLayout.build(B, 5, false).signature())


func test_tall_props_never_intersect_playfield() -> void:
	for seed_value: int in [1, 2, 99, 20261213]:
		for low: bool in [false, true]:
			var l := EnvironmentLayout.build(B, seed_value, low)
			assert_gt(l.props.size(), 10, "props exist")
			for p: EnvironmentLayout.Prop in l.props + l.front_props:
				assert_false(EnvironmentLayout.violates_playfield(p, B), "prop %d at %s" % [p.kind, p.foot])


func test_violation_detector_flags_prop_inside_playfield() -> void:
	var p := EnvironmentLayout.Prop.new()
	p.rect = Rect2(-10.0, -10.0, 20.0, 20.0)
	assert_true(EnvironmentLayout.violates_playfield(p, B))
	p.occlusion_safe = true
	assert_false(EnvironmentLayout.violates_playfield(p, B))


func test_props_resize_to_small_bounds_stay_outside() -> void:
	var small := Rect2(-200, -120, 400, 240)
	var l := EnvironmentLayout.build(small, 3, false)
	for p: EnvironmentLayout.Prop in l.props + l.front_props:
		assert_false(p.rect.intersects(small))


func test_decals_are_flat_and_flagged_occlusion_safe() -> void:
	var l := EnvironmentLayout.build(B, 9, false)
	assert_gt(l.decals.size(), 0)
	for d: EnvironmentLayout.FloorDecal in l.decals + l.chips:
		assert_true(d.occlusion_safe)


func test_ground_covers_screen_and_spawn_edges() -> void:
	var l := EnvironmentLayout.build(B, 9, false)
	assert_true(l.ground.encloses(Rect2(-960.0, -540.0, 1920.0, 1080.0)))
	assert_true(l.ground.encloses(B.grow(100.0)))


func test_centre_ring_is_inside_open_centre() -> void:
	var l := EnvironmentLayout.build(B, 9, false)
	assert_true(B.grow(-100.0).encloses(Rect2(l.ring_center - Vector2(l.ring_rx, l.ring_ry), Vector2(l.ring_rx, l.ring_ry) * 2.0)))
	for p: EnvironmentLayout.Prop in l.props:
		assert_gt(l.ring_norm(p.foot), 1.5, "centre stays free of props")


func test_low_quality_issues_fewer_draw_ops() -> void:
	var full := EnvironmentLayout.build(B, 9, false)
	var low := EnvironmentLayout.build(B, 9, true)
	assert_lt(low.draw_op_estimate(), full.draw_op_estimate())
	assert_lt(low.glows.size(), full.glows.size())


func test_empty_bounds_gives_empty_layout() -> void:
	var l := EnvironmentLayout.build(Rect2(), 1, false)
	assert_true(l.is_empty())
	assert_eq(l.draw_op_estimate(), 0)
	assert_eq(l.stones.size(), 0)


func test_depth_sorts_by_foot_y_and_is_visual_only() -> void:
	var l := EnvironmentLayout.build(B, 9, false)
	for i: int in range(1, l.props.size()):
		assert_true(l.props[i - 1].foot.y <= l.props[i].foot.y + 0.001)
	assert_lt(EnvironmentDepth.z_for_foot(-100.0), EnvironmentDepth.z_for_foot(100.0))
	assert_eq(EnvironmentDepth.sort_key(1.0e9), 4000, "clamped")
	var node := Node2D.new()
	var before := node.position
	EnvironmentDepth.apply_foot_depth(node, 120.0)
	assert_eq(node.z_index, 120)
	assert_eq(node.position, before, "depth never moves the node")
	node.free()
