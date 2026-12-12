extends GutTest
## F03-AC04: D11-a fixed step and D16 accumulator rules, engine-free.

var _acc := FixedStepAccumulator.new()


func before_each() -> void:
	_acc = FixedStepAccumulator.new()


func test_exact_cadences_give_exact_steps() -> void:
	assert_eq(_acc.advance(1.0 / 60.0), 1)
	assert_eq(_acc.advance(1.0 / 30.0), 2)
	assert_eq(_acc.advance(1.0 / 15.0), 4)
	assert_eq(_acc.advance(1.0 / 120.0), 0)
	assert_eq(_acc.advance(1.0 / 120.0), 1)


func test_slow_frame_is_clamped_to_five_steps_and_backlog_discarded() -> void:
	assert_eq(_acc.advance(1.0), 5, "delta cap 0.25 s then 5 steps per frame")
	assert_lt(_acc.accumulated(), CombatConstants.DT, "backlog is never banked")
	assert_eq(_acc.advance(1.0 / 60.0), 1, "next normal frame runs one step, no catch-up")


func test_huge_and_invalid_deltas_are_bounded() -> void:
	assert_eq(_acc.advance(1.0e12), 5, "OS suspend/resume style delta")
	assert_eq(_acc.advance(INF), 0)
	assert_eq(_acc.advance(NAN), 0)
	assert_eq(_acc.advance(-1.0), 0)
	assert_eq(_acc.advance(0.0), 0)


func test_time_scale_options_and_step_cap() -> void:
	assert_false(_acc.set_time_scale(3))
	assert_false(_acc.set_time_scale(0))
	assert_eq(_acc.time_scale(), 1)
	assert_true(_acc.set_time_scale(2))
	assert_eq(_acc.max_steps_per_frame(), 10)
	assert_eq(_acc.advance(1.0 / 60.0), 2)
	assert_eq(_acc.advance(1.0), 10)
	assert_true(_acc.set_time_scale(4))
	assert_eq(_acc.max_steps_per_frame(), 20)
	assert_eq(_acc.advance(1.0), 20, "0.25 s * 4 = 60 steps wanted, capped at 20")


func test_fractional_remainder_is_kept_under_one_step() -> void:
	assert_eq(_acc.advance(0.010), 0)
	assert_eq(_acc.advance(0.010), 1)
	assert_between(_acc.accumulated(), 0.0, CombatConstants.DT)
