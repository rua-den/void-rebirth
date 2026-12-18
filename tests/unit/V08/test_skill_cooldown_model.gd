extends GutTest
## V08: the skill button separates a real cooldown from "busy" and drives its ring from the
## authoritative remaining ticks. A ready flag that flaps at zero remaining must never look like a cooldown.

const Model = preload("res://game/presentation/hud/skill_cooldown_model.gd")

const SWORD_TOTAL: int = 180


func _status(ticks: int, ready: bool, family: StringName = &"sword") -> Dictionary:
	return {"family": family, "action_id": &"w1_sword_active", "remaining_ticks": ticks, "ready": ready}


func test_ready_busy_flapping_never_becomes_a_cooldown() -> void:
	var model := Model.new()
	var states: Array[int] = []
	for ready: bool in [true, false, false, true, false, true, true, false]:
		var view := model.observe(_status(0, ready), &"sword", SWORD_TOTAL)
		states.append(int(view["state"]))
		assert_eq(int(view["remaining_ticks"]), 0)
		assert_eq(float(view["fraction"]), 0.0, "no ring while nothing is cooling down")
		assert_eq(String(view["seconds_text"]), "")
	assert_eq(states, [Model.State.READY, Model.State.BUSY, Model.State.BUSY, Model.State.READY,
		Model.State.BUSY, Model.State.READY, Model.State.READY, Model.State.BUSY])
	assert_false(states.has(Model.State.COOLDOWN))


func test_cooldown_ring_uses_authored_total_and_shrinks_with_remaining_ticks() -> void:
	var model := Model.new()
	var first := model.observe(_status(171, false), &"sword", SWORD_TOTAL)
	assert_eq(int(first["state"]), Model.State.COOLDOWN, "remaining ticks decide the state, not the ready flag")
	assert_eq(int(first["total_ticks"]), SWORD_TOTAL)
	assert_almost_eq(float(first["fraction"]), 171.0 / 180.0, 0.0001)
	var half := model.observe(_status(90, false), &"sword", SWORD_TOTAL)
	assert_almost_eq(float(half["fraction"]), 0.5, 0.0001)
	assert_eq(String(half["seconds_text"]), "1.5")
	var last := model.observe(_status(1, false), &"sword", SWORD_TOTAL)
	assert_eq(int(last["state"]), Model.State.COOLDOWN)
	assert_eq(String(last["seconds_text"]), "0.1", "rounded up so it never shows zero early")
	var done := model.observe(_status(0, true), &"sword", SWORD_TOTAL)
	assert_eq(int(done["state"]), Model.State.READY)
	assert_eq(float(done["fraction"]), 0.0)


func test_a_longer_authoritative_cooldown_than_authored_never_overflows_the_ring() -> void:
	var model := Model.new()
	var view := model.observe(_status(240, false), &"sword", SWORD_TOTAL)
	assert_eq(int(view["total_ticks"]), 240, "the authority wins when it is larger than the authored base")
	assert_almost_eq(float(view["fraction"]), 1.0, 0.0001)
	view = model.observe(_status(300, false), &"sword", SWORD_TOTAL)
	assert_lte(float(view["fraction"]), 1.0)
	assert_eq(int(view["total_ticks"]), 300)


func test_unknown_authored_total_falls_back_to_first_sighting() -> void:
	var model := Model.new()
	var view := model.observe(_status(120, false), &"sword", 0)
	assert_eq(int(view["total_ticks"]), 120)
	assert_almost_eq(float(view["fraction"]), 1.0, 0.0001)


func test_a_new_cycle_starts_a_new_total() -> void:
	var model := Model.new()
	model.observe(_status(100, false), &"sword", SWORD_TOTAL)
	model.observe(_status(0, true), &"sword", SWORD_TOTAL)
	var second := model.observe(_status(179, false), &"sword", SWORD_TOTAL)
	assert_eq(int(second["total_ticks"]), SWORD_TOTAL)


func test_missing_malformed_or_wrong_family_status_is_unavailable() -> void:
	var model := Model.new()
	var cases: Array[Dictionary] = [
		{},
		{"family": &"sword", "action_id": &"", "remaining_ticks": 0, "ready": true},
		{"family": &"sword", "action_id": &"a", "remaining_ticks": -1, "ready": true},
		{"family": &"sword", "action_id": &"a", "remaining_ticks": "3", "ready": true},
		{"family": &"sword", "action_id": &"a", "remaining_ticks": 3, "ready": "yes"},
		_status(5, false, &"wand"),
	]
	for status: Dictionary in cases:
		var view := model.observe(status, &"sword", SWORD_TOTAL)
		assert_eq(int(view["state"]), Model.State.UNAVAILABLE, str(status))
		assert_eq(float(view["fraction"]), 0.0)


func test_switching_family_resets_the_cycle() -> void:
	var model := Model.new()
	model.observe(_status(150, false), &"sword", SWORD_TOTAL)
	var wand := {"family": &"wand", "action_id": &"w1_wand_active", "remaining_ticks": 100, "ready": false}
	var view := model.observe(wand, &"wand", 150)
	assert_eq(int(view["total_ticks"]), 150, "the new family uses its own authored total")


func test_seconds_text_format() -> void:
	assert_eq(Model.seconds_text(0), "")
	assert_eq(Model.seconds_text(60), "1.0")
	assert_eq(Model.seconds_text(150), "2.5")
	assert_eq(Model.seconds_text(599), "10")
	assert_eq(Model.seconds_text(600), "10")
	assert_eq(Model.seconds_text(601), "11")
