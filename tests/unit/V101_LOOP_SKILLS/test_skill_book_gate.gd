extends GutTest
## W3-03 capstone gate (V101-D50): 3 SP, the target active, and one Skill Book unless the
## capstone is already known. The rule only reports 0 or 1 to consume.


func _ledger(known: Array = [], level: int = 80) -> SkillPointLedger:
	var diag := ValidationResult.new()
	var ledger := SkillPointLedger.restore(V101SkillCatalog.for_class(&"warrior"), &"warrior", &"rank_1",
		level, [], {}, level - 30, diag, known)
	assert_true(diag.is_valid(), diag.summary())
	return ledger


## War Cry 5, Iron Skin 1: 10 SP in Vanguard without Whirl.
func _vanguard_without_whirl(ledger: SkillPointLedger) -> void:
	assert_true(ledger.learn(&"warrior_war_cry").accepted)
	for step: int in 4:
		assert_true(ledger.rank_up(&"warrior_war_cry").accepted)
	assert_true(ledger.learn(&"warrior_iron_skin").accepted)


func _ready_for_maelstrom(known: Array = []) -> SkillPointLedger:
	var ledger := _ledger(known)
	_vanguard_without_whirl(ledger)
	assert_true(ledger.learn(&"warrior_whirl").accepted)
	return ledger


func test_capstone_without_a_book_changes_nothing() -> void:
	var ledger := _ready_for_maelstrom()
	var before := ledger.learned()
	var result := ledger.learn(&"warrior_maelstrom", 0)
	assert_eq([result.accepted, result.reason, result.sp_spent, result.books_consumed],
		[false, SkillPointLedger.NO_SKILL_BOOK, 0, 0])
	assert_eq(ledger.learned(), before)
	assert_eq(ledger.known_capstones(), [] as Array[String])
	assert_eq(ledger.learn(&"warrior_maelstrom", -1).reason, SkillPointLedger.NO_SKILL_BOOK)


func test_capstone_consumes_exactly_one_book_once() -> void:
	var ledger := _ready_for_maelstrom()
	var spent := ledger.spent()
	var first := ledger.learn(&"warrior_maelstrom", 5)
	assert_eq([first.accepted, first.sp_spent, first.books_consumed, ledger.spent()], [true, 3, 1, spent + 3])
	assert_eq(ledger.known_capstones(), ["warrior_maelstrom"] as Array[String])
	var again := ledger.learn(&"warrior_maelstrom", 5)
	assert_eq([again.reason, again.books_consumed, ledger.spent()],
		[SkillPointLedger.ALREADY_LEARNED, 0, spent + 3])
	assert_eq(ledger.rank_up(&"warrior_maelstrom").reason, SkillPointLedger.MAX_RANK)


func test_a_known_capstone_needs_no_book_but_still_costs_sp() -> void:
	var ledger := _ready_for_maelstrom(["warrior_maelstrom"])
	var result := ledger.learn(&"warrior_maelstrom", 0)
	assert_eq([result.accepted, result.sp_spent, result.books_consumed], [true, 3, 0])


func test_target_active_must_be_learned_first() -> void:
	var ledger := _ledger()
	_vanguard_without_whirl(ledger)
	assert_eq(ledger.spent_in_branch(&"vanguard"), 10)
	var result := ledger.learn(&"warrior_maelstrom", 1)
	assert_eq([result.reason, result.books_consumed], [SkillPointLedger.TARGET_NOT_LEARNED, 0])
	assert_eq(ledger.rank_of(&"warrior_maelstrom"), 0)


func test_other_rejections_and_other_skills_consume_no_book() -> void:
	var ledger := _ledger()
	assert_eq(ledger.learn(&"warrior_maelstrom", 1).books_consumed, 0)
	assert_eq(ledger.learn(&"warrior_war_cry", 1).books_consumed, 0)
	var short := _ledger([], 65) # 35 SP
	for id: StringName in [&"warrior_war_cry", &"warrior_rending_slash", &"warrior_earthsplitter"]:
		assert_true(short.learn(id).accepted)
		for step: int in 4:
			assert_true(short.rank_up(id).accepted)
	assert_true(short.learn(&"warrior_iron_skin").accepted)
	for step: int in 4:
		if not short.rank_up(&"warrior_iron_skin").accepted:
			break
	assert_true(short.learn(&"warrior_whirl").accepted)
	while short.rank_up(&"warrior_whirl").accepted:
		pass
	assert_lt(short.unspent(), 3)
	var result := short.learn(&"warrior_maelstrom", 1)
	assert_eq([result.reason, result.books_consumed], [SkillPointLedger.NOT_ENOUGH_POINTS, 0])
