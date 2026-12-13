extends GutTest
## V05 ArenaEnvironment node: rebuild, leaks, quality, enraged toggle, presentation clock.

const B := Rect2(-600.0, -330.0, 1200.0, 660.0)


func _env() -> ArenaEnvironment:
	var e := ArenaEnvironment.new()
	e.set_bounds(B)
	return e


func test_set_bounds_rebuilds_and_same_bounds_is_noop() -> void:
	var e := _env()
	var sig := e.layout_signature()
	e.set_bounds(B)
	assert_eq(e.layout_signature(), sig)
	e.set_bounds(Rect2(-500, -300, 1000, 600))
	assert_ne(e.layout_signature(), sig)
	e.set_bounds(B)
	assert_eq(e.layout_signature(), sig, "resize back restores the identical layout")
	assert_eq(e.glow_sprites().size(), e.layout().glows.size())
	e.free()


func test_zero_bounds_clears_layers() -> void:
	var e := _env()
	e.set_bounds(Rect2())
	assert_true(e.layout().is_empty())
	assert_eq(e.glow_sprites().size(), 0)
	assert_eq(e.draw_object_count(), 2)
	e.free()


func test_repeated_set_bounds_and_free_do_not_leak() -> void:
	var warm := _env()
	warm.free()
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var tex_mem := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var e := _env()
	var steady_children := e.get_child_count()
	for i: int in range(25):
		e.set_bounds(Rect2(-600.0 + i, -330.0, 1200.0 - i, 660.0))
	assert_eq(e.get_child_count(), steady_children)
	e.free()
	assert_eq(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), orphans, "every rebuilt glow sprite was freed")
	assert_eq(Performance.get_monitor(Performance.OBJECT_NODE_COUNT), nodes)
	assert_lte(Performance.get_monitor(Performance.OBJECT_COUNT), objects + 2.0)
	assert_eq(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED), tex_mem, "no per-bounds textures")


func test_leak_detector_would_notice_unfreed_nodes() -> void:
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var leaked := Node2D.new()
	assert_eq(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), orphans + 1.0, "an unparented node is counted")
	leaked.free()
	assert_eq(Performance.get_monitor(Performance.OBJECT_NODE_COUNT), nodes)


func test_low_quality_reduces_draw_object_count_and_back() -> void:
	var e := _env()
	var full := e.draw_object_count()
	var sig := e.layout_signature()
	e.set_quality(ArenaEnvironment.Quality.LOW)
	assert_lt(e.draw_object_count(), full)
	assert_eq(e.quality(), ArenaEnvironment.Quality.LOW)
	e.set_quality(ArenaEnvironment.Quality.FULL)
	assert_eq(e.draw_object_count(), full)
	assert_eq(e.layout_signature(), sig)
	e.free()


func test_boss_enraged_toggles_once_per_change() -> void:
	var e := _env()
	e.set_boss_enraged(true)
	e.set_boss_enraged(true)
	assert_eq(e.enrage_toggle_count(), 1)
	assert_true(e.boss_enraged())
	e.advance_presentation(5.0)
	assert_almost_eq(e.enrage_amount(), 1.0, 0.0001)
	e.set_boss_enraged(false)
	assert_eq(e.enrage_toggle_count(), 2)
	e.advance_presentation(5.0)
	assert_almost_eq(e.enrage_amount(), 0.0, 0.0001)
	e.free()


func test_enraged_shifts_lantern_light_toward_red_subtly() -> void:
	var e := _env()
	var sprite := e.glow_sprites()[0]
	var calm := sprite.modulate
	e.set_boss_enraged(true)
	e.advance_presentation(5.0)
	var shifted := sprite.modulate
	assert_gt(shifted.r - shifted.b, calm.r - calm.b, "redder")
	assert_lt(absf(shifted.r - calm.r), 0.35, "subtle")
	e.free()


func test_presentation_clock_freezes_flicker_when_paused() -> void:
	var e := _env()
	e.advance_presentation(0.37)
	var live := e.glow_sprites()[0].modulate
	e.set_presentation_clock(true, 1)
	e.advance_presentation(0.5)
	e.advance_presentation(0.5)
	assert_eq(e.glow_sprites()[0].modulate, live, "frozen while paused")
	e.set_boss_enraged(true)
	e.advance_presentation(1.0)
	assert_eq(e.enrage_amount(), 0.0, "ease also frozen")
	e.set_presentation_clock(false, 2)
	e.advance_presentation(0.5)
	assert_ne(e.glow_sprites()[0].modulate, live, "moves again once running")
	e.free()


func test_low_quality_has_no_flicker() -> void:
	var e := _env()
	e.set_quality(ArenaEnvironment.Quality.LOW)
	var before := e.glow_sprites()[0].modulate
	e.advance_presentation(0.4)
	assert_eq(e.glow_sprites()[0].modulate, before)
	e.free()


func test_front_layer_sits_above_actors_and_stays_outside_playfield() -> void:
	var e := _env()
	assert_gt(e.front_layer().z_index, 0)
	for p: EnvironmentLayout.Prop in e.layout().front_props:
		assert_false(p.rect.intersects(B))
	assert_eq(e.back_layer_nodes().size(), 3)
	e.free()


func test_flicker_function_stays_within_amount() -> void:
	for i: int in range(200):
		var k := ArenaEnvironment.flicker(float(i) * 0.13, 0.3, 0.14)
		assert_between(k, 0.85, 1.15)
	assert_eq(ArenaEnvironment.flicker(1.0, 0.2, 0.0), 1.0)
