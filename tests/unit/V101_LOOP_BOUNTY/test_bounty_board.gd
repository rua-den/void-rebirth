extends GutTest
## P1-WP09 (LOOP_SYSTEMS 4.11): pure draw, progress, claim, reroll and chest queue oracles.
## Synthetic mockup blocks only.


func _area(id: String, extra: Dictionary = {}) -> Dictionary:
	var area := {"id": id, "band": BountyBoard.band_of(id),
		"xp_mult_bps": AreaCatalog.shared().find(StringName(id)).xp_mult_bps, "cleared": false, "next_wave": 1,
		"final_wave": 30 if id == "area_01" else 21, "roster": ["grunt", "swarmer"], "newest": "",
		"highest": true}
	area.merge(extra, true)
	return area


func _facts(areas: Array = [], level: int = 1, held: String = "sword", mastery: Dictionary = {}) -> Dictionary:
	return {"run_seed": 77, "level": level, "held_family": held, "mastery": mastery,
		"areas": areas if not areas.is_empty() else [_area("area_01")]}


func _block() -> Dictionary:
	return V101LoopSaveBlocks.default_loop()["bounties"]


func _entry(template: String, target: int, params: Dictionary = {}, area: String = "area_01") -> Dictionary:
	return {"bounty_id": "bty_1", "template": template, "area": area, "params": params, "progress": 0,
		"target": target, "state": "active", "reward": {"gold": 1, "cogs": 1}}


func _with(entry: Dictionary) -> Dictionary:
	var block := _block()
	block["serial"] = 1
	block["active"] = [entry]
	return block


func _kill(extra: Dictionary = {}) -> Dictionary:
	var event := {"type": "kill", "enemy": "grunt", "area": "area_01", "family": "sword",
		"active": false, "splash": false, "tick": 10, "attempt": 1}
	event.merge(extra, true)
	return event


func _valid(block: Dictionary, areas: Array = ["area_01", "area_02", "area_03"]) -> bool:
	var loop := V101LoopSaveBlocks.default_loop()
	loop["bounties"] = block.duplicate(true)
	var cards: Array = loop["bounties"]["active"]
	while cards.size() < V101LoopSaveBlocks.ACTIVE_BOUNTIES: # A saved board is empty or full.
		var filler := _entry("salvager", 3)
		filler["bounty_id"] = "bty_%d" % (cards.size() + 1)
		loop["bounties"]["serial"] = cards.size() + 1
		cards.append(filler)
	return V101LoopSaveBlocks.valid_loop(loop, areas)


func test_first_draw_forces_armory_trial_and_has_three_distinct_templates() -> void:
	var block := _block()
	assert_true(BountyBoard.ensure(block, _facts()))
	assert_eq(block["serial"], 3)
	assert_eq(block["active"][0]["template"], "armory_trial")
	var names: Array = block["active"].map(func(e: Dictionary) -> String: return e["template"])
	assert_eq(names.size(), 3)
	assert_false(names[1] == names[2] or names.slice(1).has("armory_trial"))
	assert_true(_valid(block, ["area_01"]), JSON.stringify(block))
	assert_false(BountyBoard.ensure(block, _facts()), "a full board is not redrawn")


func test_draws_are_deterministic_by_serial_and_never_repeat_on_the_board() -> void:
	var first := _block()
	var second := _block()
	var areas := [_area("area_01", {"cleared": true, "highest": false}),
		_area("area_02", {"cleared": true, "highest": false, "newest": "spitter"}),
		_area("area_03", {"newest": "shieldbearer"})]
	var facts := _facts(areas, 20, "sword", {"sword": V101WeaponMasteryRules.threshold_x100(9)})
	facts["refinable"] = true
	BountyBoard.ensure(first, facts)
	BountyBoard.ensure(second, facts)
	assert_eq(JSON.stringify(first), JSON.stringify(second))
	var seen := {}
	for index: int in 400:
		first["active"][index % 3] = BountyBoard.draw(first, facts)
		var names := {}
		for entry: Dictionary in first["active"]:
			names[entry["template"]] = true
			seen[entry["template"]] = true
		assert_eq(names.size(), 3, "no duplicate template")
		assert_true(_valid(first), JSON.stringify(first["active"]))
	assert_eq(seen.size(), BountyCatalog.TEMPLATES.size(), "every live template can be drawn: " + str(seen.keys()))
	assert_true(seen.has("refiner"))
	for absent: String in ["elite_hunter", "class_rhythm", "riftwalker"]:
		# Only future templates remain excluded.
		assert_false(seen.has(absent))


func test_unavailable_templates_are_never_offered() -> void:
	var rng := RandomNumberGenerator.new()
	var fresh := _area("area_01")
	for template: String in ["boss_slayer", "swift_cycle", "farm_cycles", "splash_master", "newcomer"]:
		assert_eq(BountyCatalog.offer(template, fresh, _facts(), rng), {}, template)
	assert_eq(BountyCatalog.offer("mastery_drill", fresh, _facts([], 1, ""), rng), {})
	assert_eq(BountyCatalog.offer("frontier", _area("area_01", {"next_wave": 30}), _facts(), rng), {})


func test_reward_formula_per_area() -> void:
	assert_eq(BountyCatalog.reward("hunt_archetype", 1), {"gold": 150, "cogs": 30})
	assert_eq(BountyCatalog.reward("hunt_area", 2), {"gold": 315, "cogs": 63})
	assert_eq(BountyCatalog.reward("armory_trial", 3), {"gold": 600, "cogs": 120})
	assert_eq(BountyCatalog.reward("salvager", 8), {"gold": 540, "cogs": 108})


## V101-D58: the XP target follows the area XP multiplier. V101-D43: gold follows M(area). Rewards
## do not change.
func test_xp_and_gold_targets_scale_by_area_and_counts_do_not() -> void:
	var rng := RandomNumberGenerator.new()
	var xp := BountyCatalog.DEFAULT_XP_X100
	assert_eq(xp, 5000)
	for row: Array in [["area_01", 5000, 30], ["area_02", 6000, 54], ["area_03", 9000, 90]]:
		var area := _area(row[0])
		assert_eq(BountyCatalog.offer("experience", area, _facts(), rng), {"target": row[1], "params": {}}, row[0])
		assert_eq(BountyCatalog.offer("prospector", area, _facts(), rng), {"target": row[2], "params": {}}, row[0])
	var third := _area("area_03", {"cleared": true})
	assert_eq(BountyCatalog.offer("boss_slayer", third, _facts(), rng)["target"], 1)
	assert_true(BountyCatalog.offer("refiner", third, _facts(), rng).is_empty())
	assert_eq(BountyCatalog.offer("farm_cycles", third, _facts(), rng)["target"], 5)
	assert_eq(BountyCatalog.offer("unbroken", third, _facts(), rng)["target"], 5)


func test_a_card_saved_with_the_unscaled_target_stays_valid_and_claimable() -> void:
	var block := _with(_entry("experience", BountyCatalog.DEFAULT_XP_X100, {}, "area_03"))
	assert_true(_valid(block), "saved target below the current one")
	BountyBoard.apply(block, {"type": "xp", "amount": BountyCatalog.DEFAULT_XP_X100})
	assert_eq(block["active"][0]["state"], "complete")
	var claimed := BountyBoard.claim(block, "bty_1", _facts([_area("area_03")], 30))
	assert_eq(claimed, {"reward": {"gold": 1, "cogs": 1}, "band": 3})


func test_each_fact_advances_only_its_bounties_and_stops_at_the_target() -> void:
	var block := _with(_entry("hunt_archetype", 2, {"archetype": "grunt"}))
	BountyBoard.apply(block, _kill({"enemy": "brute"}))
	BountyBoard.apply(block, _kill({"area": "area_02"}))
	assert_eq(block["active"][0]["progress"], 0)
	for index: int in 5:
		BountyBoard.apply(block, _kill())
	assert_eq(block["active"][0]["progress"], 2)
	assert_eq(block["active"][0]["state"], "complete")

	block = _with(_entry("skill_finisher", 5))
	BountyBoard.apply(block, _kill())
	BountyBoard.apply(block, _kill({"active": true}))
	assert_eq(block["active"][0]["progress"], 1)

	block = _with(_entry("splash_master", 5))
	BountyBoard.apply(block, _kill({"splash": true}))
	assert_eq(block["active"][0]["progress"], 1)

	block = _with(_entry("mastery_drill", 500, {"family": "wand"}))
	BountyBoard.apply(block, {"type": "mastery", "family": "sword", "amount": 100})
	BountyBoard.apply(block, {"type": "mastery", "family": "wand", "amount": 100})
	assert_eq(block["active"][0]["progress"], 100)


func test_armory_trial_needs_three_families() -> void:
	var block := _with(_entry("armory_trial", 60))
	for index: int in 50:
		BountyBoard.apply(block, _kill({"family": "sword"}))
	assert_eq(block["active"][0]["progress"], 20)
	for family: String in ["wand", "dagger"]:
		for index: int in 20:
			BountyBoard.apply(block, _kill({"family": family}))
	assert_eq(block["active"][0]["state"], "complete")
	assert_true(_valid(block, ["area_01"]))


func test_multi_kill_counts_groups_inside_the_window() -> void:
	var block := _with(_entry("multi_kill", 5))
	for tick: int in [10, 20, 40, 41]:
		BountyBoard.apply(block, _kill({"tick": tick}))
	assert_eq(block["active"][0]["progress"], 1, "4 kills, one group")
	for tick: int in [100, 130, 131]:
		BountyBoard.apply(block, _kill({"tick": tick}))
	assert_eq(block["active"][0]["progress"], 1, "31 ticks starts a new window")
	for tick: int in [200, 200]:
		BountyBoard.apply(block, _kill({"tick": tick, "attempt": 2}))
	assert_eq(block["active"][0]["progress"], 1, "a new attempt never joins the old window")


func test_wave_death_frontier_farm_and_boss_facts() -> void:
	var block := _with(_entry("unbroken", 5))
	for index: int in 3:
		BountyBoard.apply(block, {"type": "wave", "area": "area_01", "wave": index, "farm": false})
	BountyBoard.apply(block, {"type": "death"})
	assert_eq(block["active"][0]["progress"], 0)

	block = _with(_entry("frontier", 5, {"wave": 8, "from": 3}))
	BountyBoard.apply(block, {"type": "wave", "area": "area_01", "wave": 4, "farm": false})
	BountyBoard.apply(block, {"type": "wave", "area": "area_01", "wave": 4, "farm": false})
	assert_eq(block["active"][0]["progress"], 2, "a repeated wave never counts twice")
	BountyBoard.apply(block, {"type": "wave", "area": "area_01", "wave": 7, "farm": false})
	assert_eq(block["active"][0]["state"], "complete")

	block = _with(_entry("swift_cycle", 1, {"seconds": 50}))
	BountyBoard.apply(block, {"type": "farm_cycle", "area": "area_01", "ticks": 3001})
	assert_eq(block["active"][0]["progress"], 0)
	BountyBoard.apply(block, {"type": "farm_cycle", "area": "area_01", "ticks": 3000})
	assert_eq(block["active"][0]["state"], "complete")

	block = _with(_entry("boss_slayer", 1))
	BountyBoard.apply(block, {"type": "boss", "area": "area_02"})
	assert_eq(block["active"][0]["state"], "active")
	BountyBoard.apply(block, {"type": "boss", "area": "area_01"})
	assert_eq(block["active"][0]["state"], "complete")


func test_claim_once_replaces_the_card_and_every_fifth_claim_queues_a_chest() -> void:
	var block := _block()
	var facts := _facts()
	BountyBoard.ensure(block, facts)
	assert_eq(BountyBoard.claim(block, "bty_1", facts), {}, "unfinished")
	for index: int in 5:
		var card: Dictionary = block["active"][0]
		card["progress"] = card["target"]
		card["state"] = "complete"
		var claimed := BountyBoard.claim(block, card["bounty_id"], facts)
		assert_eq(claimed["reward"], card["reward"])
		assert_false(block["active"][0]["bounty_id"] == card["bounty_id"])
		assert_eq(BountyBoard.claim(block, card["bounty_id"], facts), {}, "double claim")
		assert_eq(block["chest_queue"].size(), 1 if index == 4 else 0)
	assert_eq(block["claimed_total"], 5)
	assert_eq(block["chest_queue"][0], {"chest_id": "chest_1", "band": 1, "source": "bounty"})
	assert_true(_valid(block, ["area_01"]))


func test_chest_queue_holds_five_and_keeps_the_rest_pending() -> void:
	var block := _block()
	block["pending_chests"] = 8
	BountyBoard.drain(block, 1)
	assert_eq(block["chest_queue"].size(), 5)
	assert_eq(block["pending_chests"], 3)
	block["chest_queue"].pop_front()
	BountyBoard.drain(block, 2)
	assert_eq(block["chest_queue"].size(), 5)
	assert_eq(block["pending_chests"], 2)
	assert_eq(block["chest_queue"].back(), {"chest_id": "chest_6", "band": 2, "source": "bounty"})


func test_reroll_excludes_the_rerolled_template() -> void:
	var block := _block()
	var facts := _facts()
	BountyBoard.ensure(block, facts)
	for index: int in 40:
		var before: Dictionary = block["active"][1]
		assert_true(BountyBoard.reroll(block, before["bounty_id"], facts))
		assert_false(block["active"][1]["template"] == before["template"])
		assert_eq(block["last_rerolled_id"], before["template"])
	block["active"][1]["progress"] = block["active"][1]["target"]
	block["active"][1]["state"] = "complete"
	assert_false(BountyBoard.reroll(block, block["active"][1]["bounty_id"], facts), "finished cards are claimed")
	assert_false(BountyBoard.reroll(block, "bty_999", facts))


func test_claimed_ids_are_pruned_to_64() -> void:
	var block := _block()
	var facts := _facts()
	BountyBoard.ensure(block, facts)
	for index: int in 70:
		var card: Dictionary = block["active"][0]
		card["progress"] = card["target"]
		card["state"] = "complete"
		BountyBoard.claim(block, card["bounty_id"], facts)
		block["chest_queue"].clear()
	assert_eq(block["claimed_ids"].size(), 64)
	assert_eq(block["claimed_total"], 70)


func test_save_shape_rejects_a_card_with_missing_or_mistyped_params() -> void:
	for entry: Dictionary in [_entry("hunt_archetype", 5), _entry("newcomer", 5, {"archetype": 3}),
			_entry("frontier", 5, {"wave": 6}), _entry("frontier", 5, {"from": 1}),
			_entry("mastery_drill", 5), _entry("swift_cycle", 1, {"seconds": "fifty"})]:
		assert_false(_valid(_with(entry)), JSON.stringify(entry))
	for entry: Dictionary in [_entry("hunt_archetype", 5, {"archetype": "grunt"}),
			_entry("frontier", 5, {"wave": 6, "from": 1}), _entry("swift_cycle", 1, {"seconds": 50}),
			_entry("mastery_drill", 5, {"family": "sword"}), _entry(BountyBoard.SPENT, 1)]:
		assert_true(_valid(_with(entry)), JSON.stringify(entry))


func test_claim_without_replacement_marks_the_place_spent() -> void:
	var block := _block()
	var facts := _facts()
	BountyBoard.ensure(block, facts)
	var card: Dictionary = block["active"][0]
	card["progress"] = card["target"]
	card["state"] = "complete"
	assert_false(BountyBoard.claim(block, card["bounty_id"], facts, false).is_empty())
	var spent: Dictionary = block["active"][0]
	assert_eq(spent["template"], BountyBoard.SPENT)
	assert_false(BountyBoard.reroll(block, spent["bounty_id"], facts))
	BountyBoard.apply(block, _kill({"active": true}))
	assert_eq(block["active"][0], spent)
	assert_true(_valid(block, ["area_01"]))
