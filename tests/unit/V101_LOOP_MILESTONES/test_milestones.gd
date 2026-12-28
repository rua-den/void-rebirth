extends GutTest
## P1-WP10 (LOOP_SYSTEMS 5.4): pure catalog and grant rules. Synthetic mockup rows.


func _row(level: int = 1, rank: String = "base") -> Dictionary:
	return {"level": level, "rank_id": rank, "skill_points": 0, "mastery_by_family": {},
		"wallet": {"gold": "0", "cogs": "0"}, "collection": {"milestones": []},
		"world_progress": {"foundation_complete": false, "areas": {}}}


func test_ids_are_stable_unique_and_accepted_by_the_save_block() -> void:
	var ids: Array[String] = []
	for entry: Dictionary in MilestoneCatalog.rows():
		assert_false(ids.has(entry["id"]), entry["id"])
		ids.append(entry["id"])
	assert_eq(MilestoneCatalog.ENEMIES.size(), 18)
	for id: String in ["ms.first_kill.grunt", "ms.first_kill.herald_of_the_void", "ms.area_clear.area_08",
			"ms.level.80", "ms.foundation", "ms.rank1", "ms.mastery.sword.25", "ms.first_gold",
			"ms.first_salvage", "ms.bounty.250"]:
		assert_true(ids.has(id), id)
	ids.sort()
	assert_true(V101LoopSaveBlocks.valid_collection({"milestones": ids}))


func test_skill_points_over_a_full_rank_one_run_total_55() -> void:
	var row := _row(1, "base")
	var milestone_sp := 0
	for level: int in range(2, 81):
		var before := row.duplicate(true)
		row["level"] = level
		if level == 30:
			row["rank_id"] = String(AttributeAllocation.RANK_1)
		MilestoneRules.grant(row, MilestoneRules.transitions(before, row))
	for area: int in range(1, 9):
		var before := row.duplicate(true)
		row["world_progress"]["areas"]["area_%02d" % area] = {"cleared": true}
		MilestoneRules.grant(row, MilestoneRules.transitions(before, row))
	milestone_sp = row["skill_points"]
	assert_eq(milestone_sp, 0, "milestones grant no skill points (V101-D50)")
	# The points are derived: +1 per level from Lv.31 and per cleared Area 04-08.
	assert_eq(SkillPointLedger.earned_for(80, AttributeAllocation.RANK_1,
		row["world_progress"]["areas"].keys()), 55)


func test_a_base_row_never_receives_skill_points() -> void:
	var row := _row()
	var events := MilestoneRules.grant(row, ["ms.area_clear.area_04"])
	assert_eq(events.size(), 1)
	assert_eq(row["skill_points"], 0)
	assert_eq(events[0]["reward"]["sp"], 0)


func test_each_id_pays_once_and_unknown_ids_pay_nothing() -> void:
	var row := _row()
	var first := MilestoneRules.grant(row, ["ms.first_kill.spitter", "ms.first_kill.spitter", "ms.nothing.here"])
	assert_eq(first.size(), 1)
	assert_eq(row["wallet"], {"gold": "36", "cogs": "0"}, "20 x M(area_02)")
	assert_eq(MilestoneRules.grant(row, ["ms.first_kill.spitter"]), [] as Array[Dictionary])
	assert_eq(row["wallet"], {"gold": "36", "cogs": "0"})
	assert_eq(row["collection"]["milestones"], ["ms.first_kill.spitter"])


func test_rewards_follow_the_catalog_table() -> void:
	var row := _row()
	MilestoneRules.grant(row, ["ms.area_clear.area_03", "ms.level.30", "ms.mastery.dagger.15", "ms.foundation"])
	assert_eq(row["wallet"], {"gold": str(450 + 1500), "cogs": str(90 + 15 + 25 + 50)})


func test_wallet_credit_is_bounded() -> void:
	var row := _row()
	row["wallet"]["gold"] = str(SaveWireNumbers.MAX_SAFE_INTEGER - 5)
	var events := MilestoneRules.grant(row, ["ms.rank1"])
	assert_eq(row["wallet"]["gold"], str(SaveWireNumbers.MAX_SAFE_INTEGER))
	assert_eq(events[0]["reward"]["gold"], 5)


func test_only_transitions_grant() -> void:
	var before := _row(19)
	before["mastery_by_family"] = {"sword": V101WeaponMasteryRules.threshold_x100(8) - 1}
	var after := before.duplicate(true)
	after["level"] = 20
	after["mastery_by_family"]["sword"] += 1
	after["world_progress"]["areas"]["area_01"] = {"cleared": true}
	assert_eq(MilestoneRules.transitions(before, after),
		["ms.level.20", "ms.mastery.sword.8", "ms.area_clear.area_01"] as Array[String])
	assert_eq(MilestoneRules.transitions(after, after), [] as Array[String], "no retroactive grant")


func test_foundation_and_rank_one_transitions() -> void:
	var before := _row(30)
	var after := before.duplicate(true)
	after["world_progress"]["foundation_complete"] = true
	assert_eq(MilestoneRules.transitions(before, after), ["ms.foundation"] as Array[String])
	var ranked := after.duplicate(true)
	ranked["rank_id"] = String(AttributeAllocation.RANK_1)
	assert_eq(MilestoneRules.transitions(after, ranked), ["ms.rank1"] as Array[String])


func test_board_lists_reachable_and_done_rows_with_countable_progress() -> void:
	var row := _row(12)
	row["collection"]["milestones"] = ["ms.level.10"]
	var rows := MilestoneRules.board(row)
	var by_id := {}
	for entry: Dictionary in rows:
		by_id[entry["id"]] = entry
	assert_true(by_id["ms.level.10"]["done"])
	assert_eq(by_id["ms.level.20"]["progress"], 12)
	assert_eq(by_id["ms.level.20"]["target"], 20)
	assert_false(by_id.has("ms.level.40"), "not reachable in this build")
	assert_false(by_id.has("ms.first_kill.totem"))
	assert_true(by_id.has("ms.area_clear.area_04"))
	assert_true(by_id.has("ms.area_clear.area_05"))
	assert_true(by_id.has("ms.area_clear.area_06"))
	assert_true(by_id.has("ms.area_clear.area_07"))
	assert_true(by_id.has("ms.area_clear.area_08"))
	assert_false(by_id.has("ms.area_clear.area_09"))


func test_facts_held_before_milestones_are_shown_as_reached_earlier_and_never_as_goals() -> void:
	var row := V101ProfileSaveCodec.new_character("char_1", 1)
	row["level"] = 20
	row["mastery_by_family"] = {"sword": V101WeaponMasteryRules.threshold_x100(8)}
	row["world_progress"]["areas"]["area_01"]["cleared"] = true
	var by_id := {}
	for entry: Dictionary in MilestoneRules.board(row):
		by_id[entry["id"]] = entry
	for id: String in ["ms.level.10", "ms.level.20", "ms.mastery.sword.8", "ms.area_clear.area_01"]:
		assert_true(by_id[id]["earlier"], id)
		assert_false(by_id[id]["done"], id)
	for id: String in ["ms.level.30", "ms.mastery.sword.15", "ms.first_salvage", "ms.first_kill.grunt"]:
		assert_false(by_id[id]["earlier"], id)
	var next: Dictionary = BountyService.goals(row)["next_milestone"]
	assert_false(["ms.level.10", "ms.level.20", "ms.mastery.sword.8"].has(next.get("id", "")), str(next))


func test_area_clear_names_and_visibility_match_catalog_without_changing_payouts() -> void:
	var catalog := AreaCatalog.live()
	var gold := [150, 270, 450, 450, 540, 630, 720, 810]
	var cogs := [30, 54, 90, 90, 108, 126, 144, 162]
	for area: AreaDefinition in catalog.areas:
		var entry := MilestoneCatalog.find("ms.area_clear." + String(area.id))
		assert_false(entry.is_empty(), String(area.id))
		assert_eq(entry["label"], "First clear: " + area.display_name)
		assert_eq(entry["title"], "Cleared: " + area.display_name)
		assert_eq(entry["available"], area.populated)
		assert_eq([entry["gold"], entry["cogs"], entry["sp"]],
			[gold[area.order], cogs[area.order], 1 if area.order >= 3 else 0])
	assert_eq(MilestoneCatalog.find("ms.area_clear.area_04")["label"], "First clear: Cinder Steppe")
	assert_eq(MilestoneCatalog.find("ms.area_clear.area_05")["title"], "Cleared: Drowned Abbey")
	assert_eq(MilestoneCatalog.find("ms.area_clear.area_06")["title"], "Cleared: Rust Labyrinth")
