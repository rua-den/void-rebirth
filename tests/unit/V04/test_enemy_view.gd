extends GutTest
## V04 EnemyView: snapshot mirroring, stale-ref rejection, locomotion, no-slide stance feet,
## silhouettes by size class, enrage once, death lifecycle and the presentation clock.

const Support = preload("res://tests/unit/V04/enemy_test_support.gd")
const PROFILES: Array[StringName] = [&"swarmer", &"grunt", &"brute", &"hollow_warden"]
const PLAYER_HEIGHT: float = 100.0
const SIZE_CLASS: Dictionary = {&"swarmer": 0.45, &"grunt": 0.7, &"brute": 1.2, &"hollow_warden": 2.0}


func _make(profile: StringName, id: int = 1) -> EnemyView:
	var v: EnemyView = Support.view(profile, id)
	add_child_autofree(v)
	return v


func _snap(id: int, profile: StringName, pos: Vector2) -> ActorSnapshot:
	return Support.actor(id, profile, pos).actor


func test_observe_places_view_exactly_on_snapshot_position_and_hp() -> void:
	var v: EnemyView = _make(&"grunt")
	var ok: bool = v.observe_snapshot(Support.actor(1, &"grunt", Vector2(120.5, -33.25), 25, 100).actor, Support.GEN, 4)
	assert_true(ok)
	assert_eq(v.position, Vector2(120.5, -33.25))
	assert_almost_eq(v.hp_fraction, 0.25, 0.0001)


func test_observe_rejects_wrong_actor_and_wrong_generation_without_moving() -> void:
	var v: EnemyView = _make(&"grunt")
	v.observe_snapshot(_snap(1, &"grunt", Vector2(10, 10)), Support.GEN, 1)
	assert_false(v.observe_snapshot(_snap(2, &"grunt", Vector2(500, 500)), Support.GEN, 2), "other actor")
	assert_false(v.observe_snapshot(Support.actor(1, &"grunt", Vector2(500, 500), 50, 100, Support.GEN + 1).actor, Support.GEN + 1, 2), "other generation")
	assert_false(v.observe_snapshot(_snap(1, &"grunt", Vector2(500, 500)), Support.GEN + 1, 2), "generation arg mismatch")
	assert_false(v.observe_snapshot(null, Support.GEN, 2), "null")
	assert_eq(v.position, Vector2(10, 10))


func test_stale_actor_ref_is_rejected_by_every_play_call() -> void:
	var v: EnemyView = _make(&"brute", 7)
	var stale_actor: ActorRef = ActorRef.create(Support.GEN, 8)
	var stale_generation: ActorRef = ActorRef.create(Support.GEN + 1, 7)
	for stale: ActorRef in [stale_actor, stale_generation, ActorRef.none()]:
		assert_false(v.play_attack(stale))
		assert_false(v.play_hurt(stale))
		assert_false(v.play_death(stale))
	assert_false(v.is_attacking())
	assert_eq(v.hurt_amount(), 0.0)
	assert_false(v.is_dying())
	var live: ActorRef = ActorRef.create(Support.GEN, 7)
	assert_true(v.play_attack(live))
	assert_true(v.play_hurt(live))
	assert_true(v.is_attacking())
	assert_gt(v.hurt_amount(), 0.0)


func test_locomotion_follows_displacement_and_facing() -> void:
	var v: EnemyView = _make(&"grunt")
	v.observe_snapshot(_snap(1, &"grunt", Vector2.ZERO), Support.GEN, 1)
	assert_false(v.is_moving())
	assert_eq(v.walk_distance(), 0.0)
	v.observe_snapshot(_snap(1, &"grunt", Vector2(-3, 0)), Support.GEN, 2)
	assert_true(v.is_moving())
	assert_eq(v.facing, -1.0)
	assert_almost_eq(v.walk_distance(), 3.0, 0.001)
	v.observe_snapshot(_snap(1, &"grunt", Vector2(0, 0)), Support.GEN, 3)
	assert_eq(v.facing, 1.0)
	# Standing still: the hold expires and no stride accumulates.
	var before: float = v.walk_distance()
	v.advance(1.0)
	assert_false(v.is_moving())
	assert_eq(v.walk_distance(), before)


func _walk_no_slide(profile: StringName, dx: float) -> int:
	var v: EnemyView = _make(profile)
	var x: float = 0.0
	var tick: int = 1
	v.observe_snapshot(_snap(1, profile, Vector2(x, 0)), Support.GEN, tick)
	for i in 8:
		x += dx
		tick += 1
		v.observe_snapshot(_snap(1, profile, Vector2(x, 0)), Support.GEN, tick)
		v.advance(0.05)
	var measured: int = 0
	var prev_world: PackedFloat32Array = _world_feet(v)
	var prev_planted: Array[bool] = _planted(v)
	for i in 60:
		x += dx
		tick += 1
		v.observe_snapshot(_snap(1, profile, Vector2(x, 0)), Support.GEN, tick)
		v.advance(0.05)
		var world: PackedFloat32Array = _world_feet(v)
		var planted: Array[bool] = _planted(v)
		for leg in world.size():
			if prev_planted[leg] and planted[leg]:
				measured += 1
				assert_almost_eq(world[leg], prev_world[leg], 0.02, "%s leg %d slid" % [profile, leg])
		prev_world = world
		prev_planted = planted
	return measured


func _world_feet(v: EnemyView) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for foot: Vector2 in v.foot_positions():
		out.append(v.position.x + v.facing * foot.x)
	return out


func _planted(v: EnemyView) -> Array[bool]:
	var out: Array[bool] = []
	for i in v.foot_positions().size():
		out.append(v.foot_is_planted(i))
	return out


func test_stance_feet_do_not_slide_for_every_walker_in_both_directions() -> void:
	for profile: StringName in PROFILES:
		for dx: float in [1.8, -1.8]:
			var measured: int = _walk_no_slide(profile, dx)
			assert_gt(measured, 20, "%s dx %.1f must actually measure planted feet" % [profile, dx])


func test_a_swing_foot_moves_relative_to_the_ground() -> void:
	var v: EnemyView = _make(&"grunt")
	v.observe_snapshot(_snap(1, &"grunt", Vector2.ZERO), Support.GEN, 1)
	var seen_swing: bool = false
	var x: float = 0.0
	for i in 40:
		x += 1.5
		v.observe_snapshot(_snap(1, &"grunt", Vector2(x, 0)), Support.GEN, i + 2)
		v.advance(0.05)
		for leg in 2:
			if not v.foot_is_planted(leg):
				seen_swing = true
				assert_lt(v.foot_positions()[leg].y, 0.01, "swing foot lifts (y up is negative)")
	assert_true(seen_swing)


func test_silhouettes_match_size_classes_and_are_all_distinct() -> void:
	var heights: Dictionary = {}
	var shapes: Array[float] = []
	for profile: StringName in PROFILES:
		var box: Rect2 = _make(profile).silhouette_bounds()
		heights[profile] = box.size.y
		var expected: float = PLAYER_HEIGHT * float(SIZE_CLASS[profile])
		assert_almost_eq(box.size.y, expected, expected * 0.18, "%s height %.1f vs class %.1f" % [profile, box.size.y, expected])
		assert_almost_eq(box.end.y, 0.0, 6.0, "%s stands on its feet pivot" % profile)
		shapes.append(box.size.x / box.size.y)
	assert_lt(heights[&"swarmer"], heights[&"grunt"])
	assert_lt(heights[&"grunt"], heights[&"brute"])
	assert_lt(heights[&"brute"], heights[&"hollow_warden"])
	# Silhouette alone separates them: the swarmer is a wide flat shape, the grunt a tall narrow one.
	assert_gt(shapes[0], 1.25, "swarmer wider than tall")
	assert_lt(shapes[1], 1.0, "grunt taller than wide")
	for i in shapes.size():
		for j in range(i + 1, shapes.size()):
			var same: bool = is_equal_approx(shapes[i], shapes[j]) and is_equal_approx(heights[PROFILES[i]], heights[PROFILES[j]])
			assert_false(same)


func test_hp_bar_anchor_sits_above_the_silhouette_for_every_type() -> void:
	for profile: StringName in PROFILES:
		var v: EnemyView = _make(profile)
		v.observe_snapshot(_snap(1, profile, Vector2(40, 60)), Support.GEN, 1)
		var box: Rect2 = v.silhouette_bounds()
		assert_lt(v.hp_bar_anchor().y, 60.0 + box.position.y, "%s bar above head" % profile)
		assert_eq(v.hp_bar_anchor().x, 40.0)
		assert_gt(v.bar_width(), 20.0)


func test_enrage_transforms_only_the_warden_and_only_once() -> void:
	var boss: EnemyView = _make(&"hollow_warden")
	assert_false(boss.enraged)
	boss.set_enraged(true)
	assert_true(boss.enraged)
	assert_true(boss.burst_playing())
	boss.advance(2.0)
	assert_false(boss.burst_playing(), "burst ends")
	assert_almost_eq(boss.enrage_amount(), 1.0, 0.001)
	boss.set_enraged(true)
	assert_false(boss.burst_playing(), "a repeated accept never replays the transformation")
	for profile: StringName in [&"swarmer", &"grunt", &"brute"]:
		var other: EnemyView = _make(profile, 2)
		other.set_enraged(true)
		assert_false(other.enraged, "%s ignores the boss mood" % profile)
		assert_eq(other.enrage_amount(), 0.0)


func test_enrage_without_animation_snaps_and_reset_clears() -> void:
	var boss: EnemyView = _make(&"hollow_warden")
	boss.set_enraged(true, false)
	assert_false(boss.burst_playing())
	assert_eq(boss.enrage_amount(), 1.0)
	boss.set_enraged(false)
	assert_false(boss.enraged)
	assert_eq(boss.enrage_amount(), 0.0)


func test_death_lifecycle_and_rejections() -> void:
	var v: EnemyView = _make(&"swarmer", 5)
	var ref: ActorRef = ActorRef.create(Support.GEN, 5)
	assert_false(v.is_dying())
	assert_true(v.play_death(ref))
	assert_true(v.is_dying())
	assert_false(v.play_death(ref), "no second death")
	assert_false(v.play_attack(ref), "dead enemies do not attack")
	assert_false(v.play_hurt(ref))
	assert_false(v.death_finished())
	v.advance(5.0)
	assert_true(v.death_finished())
	assert_almost_eq(v.modulate.a, 0.0, 0.001, "fully faded")


func test_attack_and_hurt_expire() -> void:
	var v: EnemyView = _make(&"brute", 5)
	var ref: ActorRef = ActorRef.create(Support.GEN, 5)
	v.play_attack(ref)
	v.play_hurt(ref)
	v.advance(3.0)
	assert_false(v.is_attacking())
	assert_eq(v.hurt_amount(), 0.0)


func test_attack_turns_toward_target_position() -> void:
	var v: EnemyView = _make(&"grunt", 5)
	v.observe_snapshot(_snap(5, &"grunt", Vector2(100, 0)), Support.GEN, 1)
	assert_eq(v.facing, 1.0)
	assert_true(v.play_attack(ActorRef.create(Support.GEN, 5), Vector2(-200, 0)))
	assert_eq(v.facing, -1.0)
	assert_true(v.play_attack(ActorRef.create(Support.GEN, 5)), "no target keeps facing")
	assert_eq(v.facing, -1.0)


func test_pause_freezes_motion_and_speed_scales_the_clock() -> void:
	var v: EnemyView = _make(&"grunt")
	v.play_attack(ActorRef.create(Support.GEN, 1))
	v.set_presentation_clock(true, 1)
	var t0: float = v.clock_time()
	v._process(0.5)
	assert_eq(v.clock_time(), t0, "paused: no advance")
	assert_true(v.is_attacking(), "attack frozen mid-pose, not finished")
	v.set_presentation_clock(false, 1)
	v._process(0.1)
	assert_almost_eq(v.clock_time() - t0, 0.1, 0.0001)
	v.set_presentation_clock(false, 4)
	var t1: float = v.clock_time()
	v._process(0.1)
	assert_almost_eq(v.clock_time() - t1, 0.4, 0.0001)
	v.set_presentation_clock(false, 0)
	assert_eq(v.clock_speed(), 1, "speed floors at 1x")


func test_observe_with_interpolation_shows_blend_then_exact_target() -> void:
	var v: EnemyView = _make(&"grunt")
	v.observe_snapshot(_snap(1, &"grunt", Vector2(0, 0)), Support.GEN, 1, true)
	v.observe_snapshot(_snap(1, &"grunt", Vector2(10, 0)), Support.GEN, 2, true)
	assert_eq(v.position, Vector2(0, 0))
	v.present(0.5)
	assert_eq(v.position, Vector2(5, 0))
	v.present(1.0)
	assert_eq(v.position, Vector2(10, 0))
