extends "res://tests/unit/V101_LOOP_RESOURCE/resource_case.gd"
## V101-D46 time regeneration, caps, row validation and pool registration.


func test_each_class_regenerates_exactly_once_per_30_ticks() -> void:
	for class_id: StringName in CLASS_IDS:
		var row := _row(class_id, {"initial_x100": 1000})
		_open(row)
		_idle(30)  # ticks 0..29
		assert_eq(_amount(), 1000, "%s: no free regeneration before the interval" % class_id)
		_idle(1)
		assert_eq(_amount(), 1000 + int(row.regen_x100), "%s: tick 30" % class_id)
		_idle(29)
		assert_eq(_amount(), 1000 + int(row.regen_x100), "%s: tick 59" % class_id)
		_idle(1)
		assert_eq(_amount(), 1000 + 2 * int(row.regen_x100), "%s: tick 60" % class_id)


func test_each_class_starts_at_its_row_and_regen_stops_at_capacity() -> void:
	for class_id: StringName in CLASS_IDS:
		var row := _row(class_id)
		_open(row)
		assert_eq(_amount(), int(row.initial_x100), "%s initial" % class_id)
		_open(_row(class_id, {"initial_x100": 9999}))
		_idle(31)
		assert_eq(_amount(), 10000, "%s capped" % class_id)


func test_row_requires_exactly_the_contract_keys_and_bounded_integers() -> void:
	var good := _row(&"warrior")
	assert_eq(good.size(), ClassResourceRule.KEYS.size())
	assert_not_null(ClassResourceRule.from_row(good))
	var text_keys := {}
	for key: Variant in good:
		text_keys[String(key)] = String(good[key]) if good[key] is StringName else good[key]
	assert_not_null(ClassResourceRule.from_row(text_keys), "Ids may be authored as text.")
	for key: StringName in ClassResourceRule.KEYS:
		var missing := good.duplicate()
		missing.erase(String(key))
		assert_null(ClassResourceRule.from_row(missing), "missing %s" % key)
	var extra := good.duplicate()
	extra["gain_hit_dealt"] = 6
	assert_null(ClassResourceRule.from_row(extra))
	for bad: Dictionary in [
			{"resource_id": &""}, {"resource_id": 3}, {"capacity_x100": 0}, {"initial_x100": -1},
			{"initial_x100": 10001}, {"regen_x100": 10001}, {"regen_x100": 1.5},
			{"regen_interval_ticks": 0}, {"gain_hit_dealt_x100": -1}, {"gain_hit_taken_x100": 10001},
			{"gain_kill_x100": -1}, {"gain_combo_x100": 800}, {"combo_window_ticks": -1},
			{"gain_behind_x100": -1}, {"loss_hit_taken_bps": 10001}, {"gain_delivery_kind": &"area"}]:
		assert_null(ClassResourceRule.from_row(_row(&"warrior", bad)), str(bad))


func test_rule_must_describe_the_same_pool_and_is_detached() -> void:
	var row := _row(&"warrior")
	_start_host()
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, 1000, _hero_actions(&"rage", 3000))
	var foe := _foe(Vector2(30, 0))
	var ids: Array[StringName] = [SKILL]
	for mismatch: Dictionary in [{"resource_id": &"mana"}, {"capacity_x100": 9999},
			{"initial_x100": 1}, {"regen_x100": 101}, {"regen_interval_ticks": 31}]:
		assert_false(host.register_class_actions(hero, &"rank_1", ids, &"rage", 10000, 0, 100, 30,
			_rule(_row(&"warrior", mismatch))), str(mismatch))
	assert_eq(_amount(), -1, "Nothing registered by a rejected rule.")
	var rule := _rule(row)
	assert_true(host.register_class_actions(hero, &"rank_1", ids, &"rage", 10000, 0, 100, 30, rule))
	rule.gain_hit_dealt_x100 = 9000
	_use(&"strike", foe)
	assert_eq(_amount(), 600, "Later caller changes cannot reach the attempt.")


func test_pool_without_a_rule_keeps_time_regeneration_only() -> void:
	var foes := _open(_row(&"warrior"), [Vector2(30, 0)], 1000, 3000, false)
	assert_eq(_hits(_use(&"strike", foes[0])), 1)
	assert_eq(_hits(_struck_by(foes[0])), 1)
	assert_eq(_amount(), 0)
	_idle(29)
	assert_eq(_amount(), 100)


func test_accessor_reports_no_pool_and_retry_drops_the_old_one() -> void:
	_start_host()
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, 1000, _hero_actions(&"rage", 3000))
	var foe := _foe(Vector2(30, 0))
	assert_eq(_amount(), -1)
	assert_eq(_hits(_use(&"strike", foe)), 1, "An attempt without a pool is unchanged.")
	assert_eq(_amount(), -1)
	_open(_row(&"wizard"))
	var old := hero
	assert_true(host.start(2, ValidationResult.new(), 8, &"char_1", true))
	assert_eq(host.class_resource_amount(old), -1)
