extends "res://tests/unit/V101_LOOP_RESOURCE/resource_case.gd"
## D47: a cancel after an accepted start refunds neither resource nor cooldown.


func test_cancel_after_start_refunds_nothing_for_any_class() -> void:
	for class_id: StringName in CLASS_IDS:
		var foes := _open(_row(class_id, {"initial_x100": 6000, "regen_x100": 0}), [Vector2(30, 0)], 100)
		_use(SLOW_SKILL, foes[0])
		assert_eq(_amount(), 3000, "%s: debited at start" % class_id)
		_idle(4)
		assert_eq(host.cancel_action(hero), &"", class_id)
		assert_eq(_amount(), 3000, "%s: no refund" % class_id)
		_idle(20)
		assert_eq(host.actor_state(foes[0]).hp(), 100, "The cancelled impact never lands.")
		assert_eq(_amount(), 3000, "%s: no gain either" % class_id)
		assert_true(_rejected(_use(SLOW_SKILL, foes[0]), IntentRejection.ON_COOLDOWN), class_id)
		assert_eq(_amount(), 3000)


func test_denied_cancel_keeps_the_single_debit() -> void:
	var foes := _open(_row(&"wizard", {"regen_x100": 0}))
	_use(SLOW_SKILL, foes[0])
	assert_eq(host.cancel_action(hero), ActionScheduler.CANCEL_DENIED)
	_idle(12)
	assert_eq(host.actor_state(foes[0]).hp(), 900)
	assert_eq(_amount(), 7000)


func test_cancelled_weapon_action_generates_no_later_gain() -> void:
	var foes := _open(_row(&"warrior", {"regen_x100": 0}))
	_use(&"flurry", foes[0])
	assert_eq(_amount(), 600)
	_idle(1)
	assert_eq(host.cancel_action(hero), &"")
	_idle(10)
	assert_eq(_amount(), 600, "The unsent second impact gives nothing.")
