extends GutTest
## V101-D53 entry rules without a host: refresh, expiry, Burn cadence and stat rows.


func _merge(statuses: ActorStatuses, id: StringName, magnitude: int, duration: int, tick: int) -> void:
	statuses.merge(StatusDef.create(id, magnitude, duration), magnitude, tick)


func test_refresh_keeps_the_larger_magnitude_and_later_expiry_in_both_orders() -> void:
	for order: Array in [[[3000, 10], [1000, 40]], [[1000, 40], [3000, 10]]]:
		var statuses := ActorStatuses.new()
		for row: Array in order:
			_merge(statuses, StatusDef.SLOW, row[0], row[1], 5)
		assert_eq([statuses.magnitude_bps(StatusDef.SLOW), statuses.expires_tick(StatusDef.SLOW)],
			[3000, 45], str(order))


func test_entry_lives_through_applied_tick_plus_duration() -> void:
	var statuses := ActorStatuses.new()
	_merge(statuses, StatusDef.SLOW, 2000, 10, 100)
	assert_false(statuses.drop_expired(110))
	assert_eq(statuses.expires_tick(StatusDef.SLOW), 110)
	assert_true(statuses.drop_expired(111))
	assert_true(statuses.is_empty())


func test_move_factor_and_rows() -> void:
	var statuses := ActorStatuses.new()
	_merge(statuses, StatusDef.SLOW, 2500, 10, 0)
	assert_eq(statuses.move_speed_factor(), 0.75)
	assert_eq(statuses.stat_rows().size(), 0, "Slow scales movement only")
	_merge(statuses, StatusDef.STUN, 0, 10, 0)
	assert_eq(statuses.move_speed_factor(), 0.0)
	_merge(statuses, StatusDef.ARMOR_BREAK, 2000, 10, 0)
	_merge(statuses, StatusDef.HASTE, 1500, 10, 0)
	var rows := statuses.stat_rows().map(func(row: TypedStatContribution) -> Array:
		return [row.stat_id, row.modifier_kind, row.value])
	assert_eq(rows, [[&"physical_def", &"percent_bps", -2000], [&"attack_speed", &"flat", 1500]])
	statuses.merge(StatusDef.create(StatusDef.HASTE, 1500, 10, true), 1500, 1)
	assert_eq(statuses.stat_rows().size(), 3, "an equal Haste that raises cast speed adds it")


func test_burn_pulses_every_thirty_ticks_and_a_refresh_keeps_the_cadence() -> void:
	var statuses := ActorStatuses.new()
	var action := ActionInstance.new()
	action.source_stats = StatBlock.new()
	var burn := StatusDef.create(StatusDef.BURN, 100, 70)
	statuses.merge(burn, 100, 10, action)
	assert_null(statuses.take_burn_pulse(39))
	assert_not_null(statuses.take_burn_pulse(40))
	assert_null(statuses.take_burn_pulse(40), "consumed once")
	statuses.merge(burn, 100, 50, action)
	assert_not_null(statuses.take_burn_pulse(70))
	assert_not_null(statuses.take_burn_pulse(100))
	assert_false(statuses.drop_expired(120))
	assert_true(statuses.drop_expired(121))
