extends "res://tests/scenarios/V101_LOOP_WARRIOR/play_case.gd"

const SLASH := "warrior_rending_slash"

func _items() -> Array:
	var all: Array = []
	for id in _game._v101.inventory_ids():
		all.append(String(id))
	for id in _game._v101.equipped_items().values():
		all.append(String(id))
	for id in _game._v101.stash_ids():
		all.append(String(id))
	all.sort()
	return all

func test_full_equip_skills_fight_reload() -> void:
	if not _guard():
		return
	_seed_base(&"warrior")
	if not await _mount():
		return
	await _promote_in_menu(&"warrior")
	await _unmount()
	# Fixture setup only: give the freshly promoted hero their normal Lv31 learning budget.
	_edit(func(row: Dictionary) -> void:
		row["level"] = 31
		row["skill_points"] = 1
		row["earned_attribute_points"] = AttributeAllocation.earned_for(31, AttributeAllocation.RANK_1)
		row["unspent_attribute_points"] = row["earned_attribute_points"])
	if not await _mount():
		return
	var starter: String = String(_game._v101.equipped_items().get(&"weapon", &""))
	assert_false(starter.is_empty())
	var starting_ids := _items()
	assert_eq(starting_ids.count(starter), 1)
	if not await _click("MenuInventory"):
		return
	if not await _click("Slot_weapon"):
		return
	if not await _click("Unequip_weapon"):
		return
	assert_true(_game._v101.inventory_ids().has(StringName(starter)))
	assert_eq(_items(), starting_ids, "Unequip conserves all initial IDs")
	if _control("Equip_" + starter) == null:
		if not await _click("Item_" + starter):
			return
	if not await _click("Equip_" + starter):
		return
	assert_eq(String(_game._v101.equipped_items().get(&"weapon", &"")), starter)
	assert_eq(_items(), starting_ids, "Equip conserves all initial IDs")
	if not await _click("PackSkills"):
		return
	if not await _click("Card_" + SLASH) or not await _click("Upgrade"):
		return
	if not await _click("EditLoadout") or not await _click("Card_" + SLASH):
		return
	if not await _click("SetSlot1") or not await _click("ApplyLoadout"):
		return
	assert_eq(_hero_row()["skill_loadout"], [SLASH])
	if not await _click("CloseSkillBuild") or not await _click("StartRun"):
		return
	assert_eq(_game.get_read_model()["app_state"], "RUNNING")
	var counters := {"start": 0, "damage": 0}
	var landed := _step_until(func(result: StepResult) -> bool:
		for e: SimEvent in _class_starts(result):
			if String(e.action_def_id) == SLASH:
				counters.start += 1
		for e: SimEvent in result.events:
			if e.type == SimEvent.ATTACK_HIT and e.actor.equals(_game.director.player) and String(e.action_def_id) == SLASH:
				counters.damage += e.applied_damage
		return counters.damage > 0)
	assert_true(landed, "equipped character naturally earns resource and lands the slotted class action")
	assert_gt(int(counters.start), 0)
	if not await _click("ReturnToMenu"):
		return
	var before_reload := _items()
	for id in starting_ids:
		assert_eq(before_reload.count(id), 1, str("starting ID after play: ", id))
	await _unmount()
	if not await _mount():
		return
	assert_eq(_items(), before_reload, "same on-disk owned/equipped/Stash IDs after reopening")
	assert_eq(String(_game._v101.equipped_items().get(&"weapon", &"")), starter)
	assert_eq(_hero_row()["skill_loadout"], [SLASH])
	print("W215_ACTUAL_CHAIN weapon=", starter, " initial_ids=", starting_ids.size(), " reload_ids=", before_reload.size(), " class_starts=", counters.start, " applied_damage=", counters.damage)
