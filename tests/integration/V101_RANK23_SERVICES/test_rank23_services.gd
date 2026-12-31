extends GutTest
## V101-D89: the services treat Rank II and III as ranked, by order. Mockup data only.

const Offline := preload("res://game/application/composition/v101_offline.gd")
const Merchant := preload("res://game/application/composition/v101_merchant.gd")
const NextGoals := preload("res://game/application/projection/next_goal_facts.gd")
const HERO: StringName = &"char_1"
const RANKS: Array[String] = ["rank_1", "rank_2", "rank_3"]
const LEVELS: Dictionary = {"rank_1": 60, "rank_2": 80, "rank_3": 150}


func _catalog() -> Dictionary:
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(diag)
	assert_true(diag.is_valid(), diag.summary())
	return runtime._catalog


## A complete warrior row with every area cleared.
func _row(rank: String, level: int = -1, seed_value: int = 4242) -> Dictionary:
	var row := V101ProfileSaveCodec.new_character(String(HERO), seed_value)
	var at: int = LEVELS.get(rank, 30) if level < 0 else level
	row["class_id"] = "warrior"
	row["rank_id"] = rank
	row["level"] = at
	row["earned_attribute_points"] = AttributeAllocation.earned_for(at, StringName(rank))
	row["unspent_attribute_points"] = row["earned_attribute_points"]
	row["skill_points"] = SkillPointLedger.earned_for(at, StringName(rank), SkillPointLedger.BONUS_AREA_IDS)
	var unlocks: Array = []
	for index: int in 8:
		var id := "area_%02d" % (index + 1)
		unlocks.append(id)
		row["world_progress"]["areas"][id] = {"next_wave": 30, "cleared": true, "boss_clears": 1}
	row["world_progress"]["area_unlocks"] = unlocks
	row["world_progress"]["foundation_complete"] = true
	return row


func test_the_reward_producer_pays_rank_two_experience_levels_and_class_loot() -> void:
	var diag := ValidationResult.new()
	var catalog := _catalog()
	var pilot := V101ConquestRewards.create_w2_equipment_pilot(catalog,
		V101W2TrialRewardContent.family_weights(), diag, V101W2WearableContent.slot_weights(), true)
	var area := AreaCatalog.shared().find(&"area_04")
	var table := ExpFixtureData.for_rank(ExpFixtureData.area_table(&"area_04"), &"rank_2")
	var row := _row("rank_2", 80)
	row["exp"] = table.exp_to_next(80) - 1
	row["attempt_counter"] = 1
	row["first_loot_state"] = V101ProfileSaveCodec.FIRST_LOOT_CONSUMED
	var policy := pilot.equipment_for(area, 1)
	var group := V101W2EquipmentRewards.group_for_enemy(&"splitter")
	var spawn: StringName = &""
	var expected: StringName = &""
	for index: int in 4000:
		var id := StringName("w1c0s%d" % index)
		var key := RewardEntitlementKey.create(HERO, 1, id)
		var ranked := policy.roll(group, row["run_seed"], key, false, &"warrior")
		if ranked.dropped() and ranked.template_id != policy.roll(group, row["run_seed"], key, false, &"").template_id:
			spawn = id
			expected = ranked.template_id
			break
	assert_ne(spawn, &"", "A claim whose class lane changes the drop.")
	var profile := V101ProfileSaveCodec.new_profile()
	profile["characters"][String(HERO)] = row
	profile["last_character_id"] = String(HERO)
	profile["next_character_counter"] = 2
	var items := V101ItemWireCodec.decode(profile, catalog, diag)
	var claims: Array[Dictionary] = [{"actor_id": 2, "character_id": HERO, "attempt_id": 1,
		"spawn_id": spawn, "profile_id": &"splitter", "area_id": &"area_04", "wave": 1,
		"scale_wave": 1, "farm": false, "origin_family": &""}]
	var staged := V101ConquestRewards.stage(profile, items, claims, table, pilot,
		RandomNumberGenerator.new(), diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(staged.is_empty())
	if staged.is_empty():
		return
	var after: Dictionary = staged["profile"]["characters"][String(HERO)]
	assert_eq([after["level"], after["earned_attribute_points"]], [81, 505])
	assert_gt(after["exp"], -1)
	assert_eq(after["reward_claim_ids"].size(), 1)
	assert_eq(staged["events"][0]["loot_template_id"], String(expected))


func test_mastery_credits_and_passives_apply_above_rank_one() -> void:
	for rank: String in RANKS:
		var level: int = LEVELS[rank]
		var scope := V101WeaponMasteryRules.Scope.create(HERO, 1, StringName(rank), level, &"sword")
		var diag := ValidationResult.new()
		var claim := RewardEntitlementKey.create(HERO, 1, &"w1c0s0")
		var record := ProgressionRecord.new()
		record.level = level
		var award := LevelingService.apply_exp(record,
			ExpFixtureData.for_rank(ExpFixtureData.w1_table(), StringName(rank)), 500)
		var plan := V101WeaponMasteryRules.plan_credit(scope, {}, V101WeaponMasteryRules.AwardSource.KILL,
			claim, &"saber", award, false, diag)
		assert_true(diag.is_valid(), diag.summary())
		assert_eq([plan.status, plan.bank_after_x100], [V101WeaponMasteryRules.CreditStatus.CREDITED, 500], rank)
		var context := V101LoadoutContext.new()
		context.character_id = HERO
		context.class_id = &"warrior"
		context.rank_id = StringName(rank)
		context.level = level
		context.mastery_attempt_id = 1
		context.w2_mastery = V101LoadoutContext.MasteryInput.create(scope,
			{&"saber": V101WeaponMasteryRules.threshold_x100(8)})
		var rows: Array[TypedStatContribution] = []
		var stamp := V101LoadoutTransaction._append_mastery(rows, context, &"saber", diag)
		assert_true(diag.is_valid(), diag.summary())
		assert_eq([rows.size(), stamp.effective_level()], [2, 8], rank)


func test_skills_are_learned_and_slotted_by_the_rank_slot_count() -> void:
	for rank: String in RANKS:
		var row := _row(rank)
		var learned := SkillLoadoutTransaction.stage(row, SkillLoadoutTransaction.LEARN, &"warrior_war_cry")
		assert_true(learned.accepted, "%s %s" % [rank, learned.reason])
		assert_eq(learned.row["skill_points"], row["skill_points"] - 1)
		var slotted := SkillLoadoutTransaction.stage(learned.row, SkillLoadoutTransaction.SET_SLOT,
			&"warrior_war_cry", 0)
		assert_true(slotted.accepted, "%s %s" % [rank, slotted.reason])
		assert_true(SkillLoadoutTransaction.stage_loadout(slotted.row, ["warrior_war_cry"]).accepted, rank)
		assert_eq(SkillLoadoutTransaction.skill_books(row), 3, rank)
	var base := _row("base", 30)
	base["class_id"] = "base"
	assert_eq(SkillLoadoutTransaction.stage(base, SkillLoadoutTransaction.LEARN, &"warrior_war_cry").reason,
		SkillLoadoutTransaction.NOT_RANK_1)
	assert_eq(SkillLoadoutTransaction.skill_books(base), 0)


func test_bounties_draw_and_keep_the_career_family() -> void:
	for rank: String in RANKS:
		var row := _row(rank)
		assert_true(BountyService.draws_cards(row), rank)
		assert_true(BountyService.refill(row, &"wand"), rank)
		var active: Array = row["loop"]["bounties"]["active"]
		assert_eq(active.size(), V101LoopSaveBlocks.ACTIVE_BOUNTIES, rank)
		for entry: Dictionary in active:
			assert_ne(entry["template"], "armory_trial", rank)
			if entry["template"] == "mastery_drill":
				assert_eq(entry["params"]["family"], "sword", rank)
	assert_false(BountyService.draws_cards({"rank_id": "rank_4"}))


func test_offline_pay_levels_a_rank_two_character_above_80() -> void:
	var row := _row("rank_2", 80)
	for sample: int in 5:
		assert_true(Offline.record(row["offline"], "area_08", [3000000, 10, 5], 1000))
	var offline := Offline.new()
	offline.utc_now = func(): return 4600
	var candidate := {"last_character_id": String(HERO), "characters": {String(HERO): row},
		"offline_clock": {"active": false, "last_seen_utc": 1000, "max_seen_utc": 1000,
			"last_grant_id": "", "recipient": ""}}
	var diag := ValidationResult.new()
	var report := offline.settle(candidate, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_gt(int(report.get("levels", 0)), 0)
	assert_eq(row["level"], 80 + int(report.levels))
	assert_eq(row["earned_attribute_points"], 495 + 10 * int(report.levels))


func test_merchant_stock_follows_the_class_at_every_rank() -> void:
	var catalog := _catalog()
	var differs := false
	for seed_value: int in range(1, 13):
		var stocks := {}
		for rank: String in ["base", "rank_1", "rank_2", "rank_3"]:
			var row := _row(rank, -1, seed_value)
			Merchant.ensure(row, HERO, catalog)
			stocks[rank] = row["economy"]["merchant"]["offers"]
		assert_eq(stocks["rank_2"], stocks["rank_1"], str(seed_value))
		assert_eq(stocks["rank_3"], stocks["rank_1"], str(seed_value))
		differs = differs or stocks["base"] != stocks["rank_1"]
	assert_true(differs, "The class lane is visible in the stock.")


func test_next_level_and_rank_one_milestones_use_order() -> void:
	var table := ExpFixtureData.for_rank(ExpFixtureData.w1_table(), &"rank_2")
	assert_eq(NextGoals._next_level(_row("rank_2", 80), table),
		{"level": 81, "remaining_x100": 688800})
	assert_eq(NextGoals._next_level(_row("rank_2", 150), table), {})
	var base := _row("base", 30)
	assert_has(MilestoneRules.transitions(base, _row("rank_1", 30)), "ms.rank1")
	assert_does_not_have(MilestoneRules.transitions(_row("rank_1", 80), _row("rank_2", 80)), "ms.rank1")
	assert_true(MilestoneRules._held(_row("rank_2"), "ms.rank1".split(".")))
