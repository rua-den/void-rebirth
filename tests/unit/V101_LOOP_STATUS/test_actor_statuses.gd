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


func _haste(statuses: ActorStatuses, source: StringName, magnitude: int, duration: int, tick: int,
		gain: int = 0) -> void:
	statuses.merge(StatusDef.create(StatusDef.HASTE, magnitude, duration, false, gain), magnitude,
		tick, null, source)


## V101-D72 oracles: Rampage 2500 for 360 ticks, War Cry 2300 for 480 ticks, in both orders.
## `applications` maps the landing tick to [source, magnitude, duration]; an entry landed on tick
## N is merged at the start of N + 1.
func test_two_hastes_never_add_and_each_expires_on_its_own() -> void:
	var rampage := [&"warrior_rampage", 2500, 360]
	var cry := [&"warrior_war_cry", 2300, 480]
	for row: Array in [
		[{100: rampage, 200: cry}, {201: 2500, 460: 2500, 461: 2300, 680: 2300, 681: 0}],
		[{100: cry, 200: rampage}, {101: 2300, 200: 2300, 201: 2500, 560: 2500, 561: 2300,
			580: 2300, 581: 0}],
	]:
		var statuses := ActorStatuses.new()
		var seen: Dictionary = {}
		for tick: int in range(101, 700):
			if row[0].has(tick - 1):
				var applied: Array = row[0][tick - 1]
				_haste(statuses, applied[0], applied[1], applied[2], tick - 1)
			statuses.drop_expired(tick)
			seen[tick] = statuses.magnitude_bps(StatusDef.HASTE)
			var rows := statuses.stat_rows()
			assert_eq(rows.size(), 0 if seen[tick] == 0 else 1, "one row at most, tick %d" % tick)
			if not rows.is_empty():
				assert_eq(rows[0].value, seen[tick])
		for tick: int in row[1]:
			assert_eq(seen[tick], row[1][tick], "tick %d" % tick)
		assert_true(statuses.is_empty())


func test_the_same_haste_source_refreshes_one_entry() -> void:
	var statuses := ActorStatuses.new()
	_haste(statuses, &"a", 3000, 10, 0)
	_haste(statuses, &"a", 2000, 40, 5)
	assert_eq(statuses.describe()[StatusDef.HASTE], {"magnitude_bps": 3000, "expires_tick": 45})
	assert_false(statuses.drop_expired(45))
	assert_true(statuses.drop_expired(46))
	assert_true(statuses.is_empty(), "no second entry was left behind")


func test_equal_hastes_report_the_longer_one() -> void:
	for order: Array in [[10, 40], [40, 10]]:
		var statuses := ActorStatuses.new()
		_haste(statuses, &"a", 2000, order[0], 0)
		_haste(statuses, &"b", 2000, order[1], 0)
		assert_eq([statuses.magnitude_bps(StatusDef.HASTE), statuses.expires_tick(StatusDef.HASTE)],
			[2000, 40], str(order))


## V101-D73: the gain of the largest entry that has one, and it ends with that entry.
func test_the_normal_hit_gain_belongs_to_its_own_entry() -> void:
	var statuses := ActorStatuses.new()
	assert_eq(statuses.normal_gain_x100(), 0)
	_haste(statuses, &"strong_plain", 5000, 100, 0)
	_haste(statuses, &"weak", 1000, 100, 0, 900)
	_haste(statuses, &"middle", 2000, 20, 0, 300)
	assert_eq(statuses.normal_gain_x100(), 300, "the larger of the entries with a gain")
	statuses.drop_expired(21)
	assert_eq([statuses.normal_gain_x100(), statuses.magnitude_bps(StatusDef.HASTE)], [900, 5000])
	statuses.drop_expired(101)
	assert_eq(statuses.normal_gain_x100(), 0)
	for order: Array in [[300, 400], [400, 300]]:
		var equal := ActorStatuses.new()
		_haste(equal, &"a", 2000, 10, 0, order[0])
		_haste(equal, &"b", 2000, 10, 0, order[1])
		assert_eq(equal.normal_gain_x100(), 400, str(order))
