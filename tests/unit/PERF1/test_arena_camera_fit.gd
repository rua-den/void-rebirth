extends GutTest
## Presentation camera: the boss-safe fit eases in instead of snapping, retargets without a jump and
## resets instantly. Pure interpolation; no scene, clock or simulation state is involved.

const NORMAL_SCALE: float = 1.0
const NORMAL_POS := Vector2(100.0, 50.0)
const BOSS_SCALE: float = 0.62
const BOSS_POS := Vector2(260.0, 190.0)


## Advances in 50 ms frames so the per-frame hitch clamp never interferes.
func _run(camera: ArenaCameraFit, seconds: float) -> void:
	var steps: int = roundi(seconds / 0.05)
	for i in steps:
		camera.advance(0.05)


func _settled() -> ArenaCameraFit:
	var camera := ArenaCameraFit.new()
	camera.retarget(NORMAL_SCALE, NORMAL_POS, false)
	return camera


func test_first_fit_snaps_even_when_animation_is_requested() -> void:
	var camera := ArenaCameraFit.new()
	assert_false(camera.has_value())
	camera.retarget(BOSS_SCALE, BOSS_POS, true)
	assert_true(camera.has_value())
	assert_false(camera.is_animating())
	assert_eq(camera.current_scale(), BOSS_SCALE)
	assert_eq(camera.current_position(), BOSS_POS)


func test_idle_resize_snaps_without_animation() -> void:
	var camera := _settled()
	var snapped_now: bool = camera.retarget(0.8, Vector2(10.0, 20.0), false)
	assert_true(snapped_now)
	assert_false(camera.is_animating())
	assert_eq(camera.current_scale(), 0.8)
	assert_eq(camera.current_position(), Vector2(10.0, 20.0))


func test_animated_fit_starts_at_the_shown_value_and_ends_exactly_on_target() -> void:
	var camera := _settled()
	camera.retarget(BOSS_SCALE, BOSS_POS, true)
	assert_true(camera.is_animating())
	assert_eq(camera.current_scale(), NORMAL_SCALE, "no pop on the frame the tween starts")
	assert_eq(camera.current_position(), NORMAL_POS)
	assert_eq(camera.target_scale(), BOSS_SCALE)
	assert_eq(camera.target_position(), BOSS_POS)
	var previous: float = camera.current_scale()
	var steps: int = 0
	while camera.is_animating() and steps < 200:
		camera.advance(1.0 / 60.0)
		assert_true(camera.current_scale() <= previous + 0.000001, "the zoom moves one way only")
		assert_true(camera.current_scale() >= BOSS_SCALE - 0.000001, "never overshoots the target")
		previous = camera.current_scale()
		steps += 1
	assert_false(camera.is_animating())
	assert_eq(camera.current_scale(), BOSS_SCALE, "settles exactly, no drift")
	assert_eq(camera.current_position(), BOSS_POS)
	assert_almost_eq(float(steps) / 60.0, ArenaCameraFit.DURATION, 0.05, "about 0.7 seconds")


func test_ease_is_in_out_and_monotonic() -> void:
	assert_eq(ArenaCameraFit.ease_in_out(0.0), 0.0)
	assert_eq(ArenaCameraFit.ease_in_out(1.0), 1.0)
	assert_almost_eq(ArenaCameraFit.ease_in_out(0.5), 0.5, 0.0001)
	assert_lt(ArenaCameraFit.ease_in_out(0.25), 0.25, "slow start")
	assert_gt(ArenaCameraFit.ease_in_out(0.75), 0.75, "slow finish")
	assert_eq(ArenaCameraFit.ease_in_out(-3.0), 0.0)
	assert_eq(ArenaCameraFit.ease_in_out(9.0), 1.0)
	var last: float = 0.0
	for i in 101:
		var value: float = ArenaCameraFit.ease_in_out(float(i) / 100.0)
		assert_true(value >= last)
		last = value


func test_scale_and_position_move_together_so_the_view_stays_centred() -> void:
	var camera := _settled()
	camera.retarget(BOSS_SCALE, BOSS_POS, true)
	_run(camera, 0.3)
	var weight: float = (camera.current_scale() - NORMAL_SCALE) / (BOSS_SCALE - NORMAL_SCALE)
	assert_almost_eq(camera.current_position().x, lerpf(NORMAL_POS.x, BOSS_POS.x, weight), 0.001)
	assert_almost_eq(camera.current_position().y, lerpf(NORMAL_POS.y, BOSS_POS.y, weight), 0.001)


func test_resize_during_the_tween_retargets_without_a_jump() -> void:
	var camera := _settled()
	camera.retarget(BOSS_SCALE, BOSS_POS, true)
	_run(camera, 0.3)
	var shown_scale: float = camera.current_scale()
	var shown_position: Vector2 = camera.current_position()
	var resized_pos := Vector2(300.0, 210.0)
	camera.retarget(0.5, resized_pos, false)
	assert_true(camera.is_animating(), "a resize keeps the tween running")
	assert_eq(camera.current_scale(), shown_scale, "no jump when the target moves")
	assert_eq(camera.current_position(), shown_position)
	assert_eq(camera.target_scale(), 0.5)
	assert_eq(camera.target_position(), resized_pos)
	for i in 14:
		camera.advance(0.05)
	assert_false(camera.is_animating(), "remaining time is kept, at most the full duration")
	assert_eq(camera.current_scale(), 0.5)
	assert_eq(camera.current_position(), resized_pos)


func test_a_resize_that_changes_nothing_does_not_restart_the_tween() -> void:
	var camera := _settled()
	camera.retarget(BOSS_SCALE, BOSS_POS, true)
	_run(camera, 0.35)
	var shown: float = camera.current_scale()
	camera.retarget(BOSS_SCALE, BOSS_POS, false)
	camera.retarget(BOSS_SCALE, BOSS_POS, true)
	assert_eq(camera.current_scale(), shown)
	for i in 8:
		camera.advance(0.05)
	assert_false(camera.is_animating(), "finishes on the original schedule (0.35 s played, 0.4 s more)")


func test_state_change_during_the_tween_reverses_from_the_shown_value() -> void:
	var camera := _settled()
	camera.retarget(BOSS_SCALE, BOSS_POS, true)
	_run(camera, 0.3)
	var shown_scale: float = camera.current_scale()
	camera.retarget(NORMAL_SCALE, NORMAL_POS, true)
	assert_eq(camera.current_scale(), shown_scale, "reversal starts where the view is")
	assert_true(camera.is_animating())
	for i in 60:
		camera.advance(0.05)
	assert_eq(camera.current_scale(), NORMAL_SCALE)
	assert_eq(camera.current_position(), NORMAL_POS)


func test_reset_forgets_the_fit_and_the_next_fit_snaps_instantly() -> void:
	var camera := _settled()
	camera.retarget(BOSS_SCALE, BOSS_POS, true)
	_run(camera, 0.2)
	camera.reset()
	assert_false(camera.has_value())
	assert_false(camera.is_animating(), "leaving combat or a new run stops any tween")
	camera.retarget(NORMAL_SCALE, NORMAL_POS, true)
	assert_false(camera.is_animating(), "the first fit after a reset never animates")
	assert_eq(camera.current_scale(), NORMAL_SCALE)
	assert_eq(camera.current_position(), NORMAL_POS)


func test_a_long_hitch_frame_advances_by_at_most_one_step() -> void:
	var camera := _settled()
	camera.retarget(BOSS_SCALE, BOSS_POS, true)
	camera.advance(5.0)
	assert_true(camera.is_animating(), "one stalled frame must not skip the whole transition")
	assert_gt(camera.current_scale(), BOSS_SCALE)


func test_advance_is_inert_when_nothing_is_animating() -> void:
	var camera := _settled()
	assert_false(camera.advance(0.5))
	assert_eq(camera.current_scale(), NORMAL_SCALE)


func test_fit_scale_matches_the_arena_rules() -> void:
	var arena := Rect2(Vector2(-480.0, -270.0), Vector2(960.0, 540.0))
	var roomy := Rect2(Vector2(0.0, 0.0), Vector2(1920.0, 1000.0))
	assert_eq(ArenaCameraFit.fit_scale(roomy, arena, 0.5), 1.0, "never above native size")
	var tight := Rect2(Vector2(0.0, 0.0), Vector2(480.0, 400.0))
	assert_almost_eq(ArenaCameraFit.fit_scale(tight, arena, 0.5), 0.5, 0.0001, "normal fit floors at 0.5")
	assert_almost_eq(ArenaCameraFit.fit_scale(tight, arena, 0.01), 0.5, 0.0001)
	var tiny := Rect2(Vector2(0.0, 0.0), Vector2(96.0, 54.0))
	assert_almost_eq(ArenaCameraFit.fit_scale(tiny, arena, 0.5), 0.5, 0.0001)
	assert_almost_eq(ArenaCameraFit.fit_scale(tiny, arena, 0.01), 0.1, 0.0001, "boss-safe fit may go lower")


func test_boss_safe_fit_target_is_smaller_and_still_centred() -> void:
	var zone := Rect2(Vector2(40.0, 120.0), Vector2(1840.0, 800.0))
	var ground := Rect2(Vector2(-480.0, -270.0), Vector2(960.0, 540.0))
	var boss := ground.grow_individual(180.0, 350.0, 180.0, 40.0)
	var normal_scale: float = ArenaCameraFit.fit_scale(zone, ground, 0.5)
	var boss_scale: float = ArenaCameraFit.fit_scale(zone.grow(-8.0), boss, 0.01)
	assert_lt(boss_scale, normal_scale, "the boss envelope needs more room")
	var position: Vector2 = ArenaCameraFit.fit_position(zone.grow(-8.0), boss, boss_scale)
	assert_eq(position + boss.get_center() * boss_scale, zone.grow(-8.0).get_center(), "envelope centre lands on the zone centre")
