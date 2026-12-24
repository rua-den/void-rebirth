extends GutTest
## V101-D78: the white body flash of an enemy restarts at most once per 0.33 s of real time.
## Everything else about a hit (flinch, effects, number, health bar) is unchanged.

const Support = preload("res://tests/scenarios/V101_LOOP_BRAWLER_VIEW/support.gd")
const FRAME: float = 1.0 / 60.0

var world: Support


func after_each() -> void:
	if world != null:
		world.close()
	world = null


func _view(id: StringName = &"grunt", speed: int = 1) -> EnemyView:
	var view := EnemyView.new()
	add_child_autofree(view)
	view.set_process(false)
	view.configure(ActorRef.create(1, 2), id)
	view.set_presentation_clock(false, speed)
	return view


## The flash every hit drew before the cap, from the flinch clock it was tied to.
static func _uncapped(view: EnemyView, reduced: bool) -> float:
	var flash := maxf(0.0, view.hurt_amount() - 0.35) * 1.45
	return roundf(flash * 6.0) / 6.0 if reduced else flash


func test_one_hit_looks_as_before_at_every_speed() -> void:
	for id: StringName in [&"grunt", &"brute", &"hollow_warden", &"quarry_colossus"]:
		for speed: int in [1, 2, 4]:
			for reduced: bool in [false, true]:
				var view := _view(id, speed)
				view.set_reduced_cosmetics(reduced)
				assert_true(view.play_hurt(view.actor_ref))
				var lit := 0
				for frame: int in 20:
					view._process(FRAME)
					assert_almost_eq(view.rig().flash, _uncapped(view, reduced), 0.00001,
						"%s %dx reduced=%s frame %d" % [id, speed, reduced, frame])
					lit += 1 if view.rig().flash > 0.0 else 0
				assert_gt(lit, 0)
				view.free()


func test_a_quick_second_hit_flinches_without_flashing() -> void:
	for speed: int in [1, 4]:
		var view := _view(&"grunt", speed)
		view.play_hurt(view.actor_ref)
		for frame: int in 15: # 0.25 s of real time.
			view._process(FRAME)
		view.play_hurt(view.actor_ref)
		view._process(FRAME)
		assert_gt(view.hurt_amount(), 0.0, "%dx flinch" % speed)
		assert_eq(view.rig().flash, 0.0, "%dx no new flash" % speed)
		for frame: int in 5: # past 0.33 s.
			view._process(FRAME)
		view.play_hurt(view.actor_ref)
		view._process(FRAME)
		assert_gt(view.rig().flash, 0.0, "%dx flashes again" % speed)


func test_a_reused_view_flashes_at_once() -> void:
	var view := _view()
	view.play_hurt(view.actor_ref)
	view._process(FRAME)
	view.configure(ActorRef.create(1, 3), &"grunt")
	assert_eq(view.rig().flash, 0.0)
	view.play_hurt(view.actor_ref)
	view._process(FRAME)
	assert_gt(view.rig().flash, 0.0)


## The real host, arena and enemy layer: twelve strikes 6 ticks apart, `speed` ticks a frame.
func test_a_twelve_impact_flurry_restarts_the_flash_by_real_time_only() -> void:
	for speed: int in [1, 4]:
		after_each()
		world = Support.new(self)
		autofree(world.arena)
		world.open([Support.TWELVE], [Vector2(24, 0)])
		world.arena.set_presentation_clock(false, speed)
		var view := world.arena.enemy_layer().view_for(world.foes[0])
		view.set_process(false)
		var start := world.cast(Support.TWELVE)
		var hits := 0
		var restarts := 0
		var lit := 0
		var frames := 0
		var last := 0.0
		while world.resolved_tick() < int(start["end_tick"]):
			for i: int in speed:
				for row: Dictionary in world.step():
					hits += 1 if row["type"] == SimEvent.ATTACK_HIT else 0
			view._process(FRAME)
			var flash: float = view.rig().flash
			restarts += 1 if flash > last else 0
			lit += 1 if flash > 0.0 else 0
			frames += 1
			last = flash
		assert_eq(hits, 12)
		assert_eq(restarts, 3 if speed == 1 else 1, "%dx restarts" % speed)
		assert_gt(lit, 0)
		assert_lt(lit, frames / 2 + 1, "%dx: not white for the whole flurry (%d of %d)" % [speed, lit, frames])
		assert_gt(world.arena.fx_layer().count_kind(FxEffect.Kind.NUMBER), 0, "numbers stay")
		assert_lt(view.hp_fraction, 1.0, "the health bar still follows")
