extends GutTest
## W3-03 class-active slots (V101-D22/D51): 0-2 learned distinct actives, no placeholders.

const CRY: StringName = &"warrior_war_cry"
const REND: StringName = &"warrior_rending_slash"
const SPLIT: StringName = &"warrior_earthsplitter"


func _ledger() -> SkillPointLedger:
	var diag := ValidationResult.new()
	var ledger := SkillPointLedger.restore(V101SkillCatalog.for_class(&"warrior"), &"warrior", &"rank_1",
		80, [], {"warrior_war_cry": 3, "warrior_iron_skin": 1, "warrior_rending_slash": 1,
			"warrior_earthsplitter": 1}, 43, diag)
	assert_true(diag.is_valid(), diag.summary())
	return ledger


func test_slot_count_is_two_at_rank_one_and_zero_at_base() -> void:
	assert_eq(SkillLoadoutRules.slot_count(&"rank_1"), 2)
	assert_eq(SkillLoadoutRules.slot_count(&"base"), 0)
	var base := SkillPointLedger.restore([] as Array[SkillNodeDef], &"base", &"base", 30, [], {}, 0,
		ValidationResult.new())
	assert_eq(SkillLoadoutRules.check(base, []), SkillLoadoutRules.OK)
	assert_eq(SkillLoadoutRules.check(base, [CRY]), SkillLoadoutRules.TOO_MANY_SLOTS)
	assert_eq(SkillLoadoutRules.set_slot(base, [], 0, CRY).reason, SkillLoadoutRules.BAD_SLOT)


func test_list_rules() -> void:
	var ledger := _ledger()
	for legal: Array in [[], ["warrior_war_cry"], ["warrior_rending_slash", "warrior_war_cry"]]:
		assert_eq(SkillLoadoutRules.check(ledger, legal), SkillLoadoutRules.OK, str(legal))
	var cases: Array = [
		[["warrior_war_cry", "warrior_rending_slash", "warrior_earthsplitter"], SkillLoadoutRules.TOO_MANY_SLOTS],
		[["warrior_war_cry", "warrior_war_cry"], SkillLoadoutRules.DUPLICATE_SKILL],
		[["warrior_war_cry", &"warrior_war_cry"], SkillLoadoutRules.DUPLICATE_SKILL],
		[[""], SkillLoadoutRules.UNKNOWN_SKILL],
		[["", "warrior_war_cry"], SkillLoadoutRules.UNKNOWN_SKILL],
		[[null], SkillLoadoutRules.UNKNOWN_SKILL],
		[["archer_volley"], SkillLoadoutRules.UNKNOWN_SKILL],
		[["warrior_iron_will"], SkillLoadoutRules.UNKNOWN_SKILL],
		[["warrior_iron_skin"], SkillLoadoutRules.NOT_ACTIVE],
		[["warrior_maelstrom"], SkillLoadoutRules.NOT_ACTIVE],
		[["warrior_whirl"], SkillLoadoutRules.NOT_LEARNED],
	]
	for case: Array in cases:
		assert_eq(SkillLoadoutRules.check(ledger, case[0]), case[1], str(case[0]))


func test_set_appends_and_replaces_without_mutating_the_input() -> void:
	var ledger := _ledger()
	var empty: Array = []
	var one := SkillLoadoutRules.set_slot(ledger, empty, 0, CRY)
	assert_eq([one.accepted, one.slots, empty], [true, ["warrior_war_cry"], []])
	var two := SkillLoadoutRules.set_slot(ledger, one.slots, 1, REND)
	assert_eq(two.slots, ["warrior_war_cry", "warrior_rending_slash"])
	assert_eq(one.slots, ["warrior_war_cry"])
	var swapped := SkillLoadoutRules.set_slot(ledger, two.slots, 0, SPLIT)
	assert_eq(swapped.slots, ["warrior_earthsplitter", "warrior_rending_slash"])


func test_set_rejects_gaps_bad_indexes_and_illegal_skills_unchanged() -> void:
	var ledger := _ledger()
	var cases: Array = [
		[[], 1, CRY, SkillLoadoutRules.BAD_SLOT],
		[[], -1, CRY, SkillLoadoutRules.BAD_SLOT],
		[["warrior_war_cry", "warrior_rending_slash"], 2, SPLIT, SkillLoadoutRules.BAD_SLOT],
		[["warrior_war_cry"], 1, CRY, SkillLoadoutRules.DUPLICATE_SKILL],
		[["warrior_war_cry"], 0, &"warrior_iron_skin", SkillLoadoutRules.NOT_ACTIVE],
		[["warrior_war_cry"], 1, &"warrior_whirl", SkillLoadoutRules.NOT_LEARNED],
		[["warrior_war_cry"], 1, &"archer_volley", SkillLoadoutRules.UNKNOWN_SKILL],
		[["warrior_war_cry"], 1, &"", SkillLoadoutRules.UNKNOWN_SKILL],
	]
	for case: Array in cases:
		var result := SkillLoadoutRules.set_slot(ledger, case[0], case[1], case[2])
		assert_eq([result.accepted, result.reason, result.slots], [false, case[3], case[0]], str(case))


func test_clearing_the_first_slot_moves_the_second_up() -> void:
	var ledger := _ledger()
	var slots: Array = ["warrior_war_cry", "warrior_rending_slash"]
	var cleared := SkillLoadoutRules.clear_slot(ledger, slots, 0)
	assert_eq([cleared.accepted, cleared.slots, slots.size()], [true, ["warrior_rending_slash"], 2])
	assert_eq(SkillLoadoutRules.clear_slot(ledger, cleared.slots, 0).slots, [])
	for index: int in [-1, 1]:
		var result := SkillLoadoutRules.clear_slot(ledger, cleared.slots, index)
		assert_eq([result.reason, result.slots], [SkillLoadoutRules.BAD_SLOT, ["warrior_rending_slash"]])
