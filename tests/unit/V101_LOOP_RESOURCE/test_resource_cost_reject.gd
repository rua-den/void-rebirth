extends "res://tests/unit/V101_LOOP_RESOURCE/resource_case.gd"
## D23/D24: cost is debited on an accepted start only, at the exact hundredths boundary.


func test_each_class_rejects_one_short_and_accepts_the_exact_cost() -> void:
	for class_id: StringName in CLASS_IDS:
		var foes := _open(_row(class_id, {"initial_x100": 2999}))
		var result := _use(SKILL, foes[0])
		assert_true(_rejected(result, ClassActionState.INSUFFICIENT_RESOURCE), class_id)
		assert_eq(_hits(result), 0)
		assert_eq(_amount(), 2999, "%s: no debit" % class_id)
		foes = _open(_row(class_id, {"initial_x100": 3000}))
		assert_eq(_hits(_use(SKILL, foes[0])), 1)
		assert_eq(_amount(), 0, "%s: exact cost" % class_id)


func test_empty_pool_rejects_without_starting_a_cooldown() -> void:
	var foes := _open(_row(&"warrior"))
	assert_true(_rejected(_use(SLOW_SKILL, foes[0]), ClassActionState.INSUFFICIENT_RESOURCE))
	assert_eq(_amount(), 0)
	assert_eq(host.cancel_action(hero), ActionScheduler.CANCEL_DENIED, "Nothing started.")


func test_cooldown_and_reach_rejections_do_not_debit() -> void:
	var foes := _open(_row(&"wizard", {"regen_x100": 0}), [Vector2(30, 0), Vector2(900, 0)])
	_submit(hero, foes[1], SKILL)
	var result := host.step()
	assert_true(_rejected(result, IntentRejection.OUT_OF_REACH))
	assert_eq(_amount(), 10000)
	_use(SLOW_SKILL, foes[0])
	assert_eq(_amount(), 7000)
	_idle(30)
	assert_true(_rejected(_use(SLOW_SKILL, foes[0]), IntentRejection.ON_COOLDOWN))
	assert_eq(_amount(), 7000)


func test_weapon_actions_never_spend_the_pool() -> void:
	var foes := _open(_row(&"wizard", {"regen_x100": 0}))
	for id: StringName in [&"strike", &"shot", &"flurry"]:
		_use(id, foes[0])
		_idle(10)
		assert_eq(_amount(), 10000, id)
