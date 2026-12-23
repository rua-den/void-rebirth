extends "res://tests/scenarios/V101_LOOP_FLOOR_LOOT_UI/floor_loot_rig.gd"
## A drop that landed on the floor is never called lost; without the floor key the old words stay.

const ToastChips = preload("res://game/presentation/hud/toast_chips.gd")


func _refused(on_floor: bool, spawn: String) -> Dictionary:
	var event := {"type": "enemy_reward", "attempt_id": 1, "session_generation": 1, "character_id": "c1",
		"spawn_id": spawn, "exp": 0, "loot_status": "rejected", "loot_template_id": "iron_sword"}
	if on_floor:
		event["loot_floor_id"] = 4
	return event


func _cue(on_floor: bool) -> String:
	var fx: FxLayer = autofree(FxLayer.new())
	fx.apply_reward(_refused(on_floor, "s1"), Vector2.ZERO)
	for effect: Dictionary in fx.live_effects():
		if effect["kind"] == FxEffect.Kind.TEXT:
			return effect["text"]
	return ""


func test_arena_cue_says_where_the_drop_went() -> void:
	assert_string_ends_with(_cue(true), "on the floor")
	assert_string_ends_with(_cue(false), "lost")


func test_chips_card_and_loss_note_follow_the_floor() -> void:
	for on_floor: bool in [true, false]:
		var chips := ToastChips.new()
		chips.push_reward(0, 0, 1, {"id": "x", "name": "Iron Sword"}, 0, 0, ToastChips.WARN_FULL, false, on_floor)
		chips.note_floor(1 if on_floor else 0)
		assert_eq(chips.view(1)["card"]["line"], "Pack full, on the floor" if on_floor else "Pack full, lost")
		assert_eq(chips.pack_loss_text(), "Pack full  ·  1 on the floor" if on_floor else "Pack full  ·  1 item lost")
	var full := ToastChips.new()
	full.push_reward(0, 0, 1, {}, 0, 0, ToastChips.WARN_FULL, false, true)
	full.note_floor(20)
	assert_eq(full.pack_loss_text(), "Pack full  ·  20 on the floor, oldest goes next")
	full.note_floor(0)
	assert_eq(full.pack_loss_text(), "Pack full")


func test_the_footer_and_pack_never_call_a_floor_drop_lost() -> void:
	await _open()
	await _start_run()
	await _drop([_row(1, Vector2.ZERO)])
	var model: Dictionary = _game.get_read_model().duplicate(true)
	model["last_message"] = "Inventory full; loot lost"
	_main.call("_update_status", model)
	assert_eq(_status(), "Pack full. Drops are on the floor.")
	for index: int in 29:
		var row: Dictionary = model["inventory"][0].duplicate()
		row["item_instance_id"] = "item_%d" % (50 + index)
		_game.extra_rows.append(row)
	_game.publish()
	await _click("CombatInventory")
	var hint := _node("TypedPackCapacityHint")
	assert_string_contains((hint.get_child(0).get_child(1) as Label).text, "Pack full. Drops stay on the floor.")
	assert_false(hint.tooltip_text.contains("lost"))
