extends GutTest
## W3-10 (V101-D58, V101-D59): the XP target follows the area row and a Rank I character gets a
## free redraw of the cards it can never finish. Synthetic mockup rows only.


func _card(serial: int, template: String, target: int, params: Dictionary = {}, progress: int = 0,
		state: String = "active") -> Dictionary:
	return {"bounty_id": "bty_%d" % serial, "template": template, "area": "area_01", "params": params,
		"progress": progress, "target": target, "state": state, "reward": {"gold": 1, "cogs": 1}}


func _row(cards: Array, rank: String = "rank_1", profession: String = "warrior") -> Dictionary:
	var loop := V101LoopSaveBlocks.default_loop()
	loop["bounties"]["serial"] = cards.size()
	loop["bounties"]["last_rerolled_id"] = "salvager"
	loop["bounties"]["active"] = cards.duplicate(true)
	return {"run_seed": 77, "level": 31, "rank_id": rank, "class_id": profession,
		"mastery_by_family": {}, "loop": loop, "wallet": {"gold": "100", "cogs": "0"},
		"collection": {"milestones": []},
		"world_progress": {"area_unlocks": ["area_01", "area_02", "area_03"], "areas": {}}}


func _cards(row: Dictionary) -> Array:
	return row["loop"]["bounties"]["active"]


func test_the_xp_target_is_read_from_the_area_rows() -> void:
	var rng := RandomNumberGenerator.new()
	var areas: Array = BountyService.facts(_row([]), &"sword")["areas"]
	var targets: Array = areas.map(func(area: Dictionary) -> int:
		return BountyCatalog.offer("experience", area, {}, rng)["target"])
	assert_eq(targets, [5000, 6000, 9000])


func test_only_the_unfinishable_active_cards_are_redrawn_for_free() -> void:
	var stale := [_card(1, "armory_trial", 60), _card(2, "mastery_drill", 500, {"family": "dagger"})]
	var drill := _card(1, "mastery_drill", 500, {"family": "sword"}, 200)
	var trial := _card(3, "armory_trial", 60, {}, 60, "complete")
	for case: Array in [[stale[0], stale[1], trial], [stale[0], drill, trial], [drill, stale[1], trial]]:
		var row := _row(case)
		var again := row.duplicate(true)
		assert_true(BountyService.refill(row, &"sword"))
		for index: int in case.size():
			var card: Dictionary = _cards(row)[index]
			if case[index] in stale:
				assert_ne(card["template"], "armory_trial")
				assert_ne(card["bounty_id"], case[index]["bounty_id"])
				if card["template"] == "mastery_drill":
					assert_eq(card["params"]["family"], "sword")
			else:
				assert_eq(card, case[index], "kept with its progress")
		assert_eq(row["wallet"], again["wallet"], "free")
		assert_eq(row["loop"]["bounties"]["last_rerolled_id"], "salvager", "the paid reroll is untouched")
		assert_true(V101LoopSaveBlocks.valid_loop(row["loop"], ["area_01", "area_02", "area_03"]),
			JSON.stringify(_cards(row)))
		assert_true(BountyService.refill(again, &"sword"))
		assert_eq(again, row, "deterministic")
		assert_false(BountyService.refill(row, &"sword"), "nothing left to redraw")
		assert_eq(again, row)
		assert_eq(BountyService.board(row, 0)["reroll_cost"], BountyBoard.REROLL_GOLD)


func test_a_redrawn_card_is_never_stale_for_any_career() -> void:
	for profession: String in ["warrior", "archer", "wizard", "brawler", "assassin"]:
		var career := String(V101W2MasteryRewardCredit.career_family(StringName(profession)))
		# The career must override a held weapon of another family, and an empty hand.
		var other := "sword" if career != "sword" else "dagger"
		for held: String in [other, ""]:
			var drills := 0
			for seed_value: int in 60:
				var row := _row([_card(1, "armory_trial", 60), _card(2, "armory_trial", 60),
					_card(3, "armory_trial", 60)], "rank_1", profession)
				row["run_seed"] = seed_value
				assert_true(BountyService.refill(row, StringName(held)))
				for card: Dictionary in _cards(row):
					assert_ne(card["template"], "armory_trial", profession)
					if card["template"] == "mastery_drill":
						drills += 1
						assert_eq(card["params"]["family"], career, "%s holding '%s'" % [profession, held])
				assert_false(BountyService.refill(row, StringName(held)), "the redraw does not repeat")
			assert_gt(drills, 0, "%s holding '%s' is offered drills" % [profession, held])


func test_saber_drill_progress_survives_refill_and_a_swap_to_hammer() -> void:
	var saber := _card(1, "mastery_drill", 500, {"family": "saber"}, 200)
	var foreign := _card(2, "mastery_drill", 500, {"family": "claws"}, 300)
	var complete := _card(3, "mastery_drill", 500, {"family": "dagger"}, 500, "complete")
	for held: StringName in [&"saber", &"hammer"]:
		var row := _row([saber, foreign, complete])
		assert_true(BountyService.refill(row, held))
		assert_eq(_cards(row)[0], saber)
		assert_ne(_cards(row)[1]["bounty_id"], foreign["bounty_id"])
		assert_eq(_cards(row)[2], complete)
		assert_false(BountyService.refill(row, held))


func test_rank_i_draws_mastery_drills_for_new_equipped_families() -> void:
	for kit: Array in [["warrior", &"saber"], ["warrior", &"hammer"], ["brawler", &"claws"]]:
		var drills := 0
		for seed_value: int in 60:
			var row := _row([], "rank_1", kit[0])
			row["run_seed"] = seed_value
			assert_true(BountyService.refill(row, kit[1]))
			for card: Dictionary in _cards(row):
				if card["template"] == "mastery_drill":
					drills += 1
					assert_eq(card["params"]["family"], String(kit[1]))
		assert_gt(drills, 0, String(kit[1]))


func test_base_keeps_every_card() -> void:
	var cards := [_card(1, "armory_trial", 60), _card(2, "mastery_drill", 500, {"family": "dagger"}),
		_card(3, "salvager", 3)]
	var row := _row(cards, "base", "base")
	var before := row.duplicate(true)
	assert_false(BountyService.refill(row, &"sword"))
	assert_eq(row, before)
