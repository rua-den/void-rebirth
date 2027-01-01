extends GutTest

const Evaluator = preload("res://game/controllers/idle/tactics_evaluator.gd")


func test_reserve_is_a_typed_copied_default_off_flag() -> void:
	var action := ActionDef.new()
	action.action_id = &"ultimate"
	action.cooldown_group = action.action_id
	action.category = ActionDef.CLASS_ACTIVE
	action.resource_id = &"rage"
	action.resource_cost = 8000
	action.range_units = 60
	assert_eq(action.get("auto_reserve"), false, "legacy actions are not reserving")
	if not "auto_reserve" in action:
		return
	var props := action.get_property_list().filter(func(p: Dictionary) -> bool: return p.name == "auto_reserve")
	assert_eq(props[0].type, TYPE_BOOL)
	action.set("auto_reserve", true)
	assert_true(action.validate().is_valid())
	assert_eq(action.duplicate_def().get("auto_reserve"), true)
	action.resource_cost = 0
	assert_false(action.validate().is_valid())
	action.category = ActionDef.WEAPON_ACTIVE
	action.origin_family_id = &"sword"
	action.resource_id = &""
	assert_false(action.validate().is_valid())
	action.set("auto_reserve", false)
	assert_true(action.validate().is_valid(), "the ordinary zero-cost weapon remains valid")


func _decide(blocks: Dictionary, reserves: Array, rules: Array = []) -> Dictionary:
	var foe := {"id": 2, "distance": 20.0, "hp": 100, "max_hp": 100, "eligible": true, "elite": false,
		"boss": false, "ranged": false, "blocks": blocks, "reserve_slots": reserves}
	return Evaluator.evaluate({"auto": true, "preference": "balanced", "custom_rules": rules},
		{"current": 2, "hp": 100, "max_hp": 100, "resource": 7900, "reach": 100, "foes": [foe]})


func _rule(kind: String, slot: String) -> Dictionary:
	return {"id": "r1", "enabled": true, "when": [{"type": "target_is", "kind": "any"}],
		"then": {"type": kind, "slot": slot}}


func test_fallback_suppresses_only_later_class_slots() -> void:
	var blocks := {"class_1": "cooldown", "class_2": "resource", "class_3": "", "class_4": "", "weapon": ""}
	var result := _decide(blocks, ["class_2"])
	assert_eq(result.cast, "weapon")
	assert_eq(result.get("reserve_slot"), "class_2")
	blocks.class_1 = ""
	result = _decide(blocks, ["class_2"])
	assert_eq(result.cast, "class_1")
	assert_false(result.has("reserve_slot"))
	blocks.class_1 = "cooldown"
	result = _decide(blocks, ["class_2"], [_rule("cast", "class_4")])
	assert_eq(result.cast, "class_4")
	assert_false(result.fallback)
	result = _decide(blocks, ["class_2"], [_rule("hold", "class_2")])
	assert_eq(result.cast, "class_3")
	assert_false(result.has("reserve_slot"))
	blocks.class_3 = "resource"
	result = _decide(blocks, ["class_2", "class_3"])
	assert_eq(result.get("reserve_slot"), "class_2")
	result = _decide(blocks, ["class_2", "class_3"], [_rule("hold", "class_2")])
	assert_eq(result.get("reserve_slot"), "class_3")
	assert_eq(result.cast, "weapon")
	blocks.class_4 = "resource"
	result = _decide(blocks, ["class_4"])
	assert_eq(result.cast, "weapon")
	assert_false(result.has("reserve_slot"), "terminal slot holds back no later slot")


func test_resource_is_the_only_blocker() -> void:
	var blocks := {"class_1": "resource", "class_2": "", "weapon": ""}
	var result := _decide(blocks, [])
	assert_eq(result.cast, "class_2", "an explicit reason 'resource' alone is insufficient")
	assert_false(result.has("reserve_slot"))
	for other: String in ["active", "out of reach", "cooldown"]:
		blocks.class_1 = other
		assert_eq(_decide(blocks, []).cast, "class_2")
