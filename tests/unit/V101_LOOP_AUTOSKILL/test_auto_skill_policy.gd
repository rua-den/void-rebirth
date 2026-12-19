extends GutTest
## P0-WP02 pure policy: one shared primitive, per-family data, decides only a target or a hold.

func _row(id: int, hp: int, dist: float, hit: int, boss: bool = false) -> Dictionary:
	return {"ref": ActorRef.create(1, id), "hp": hp, "dist": dist, "hit": hit, "boss": boss}


func _rows(list: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in list:
		out.append(row)
	return out


func test_rules_are_data_per_family() -> void:
	assert_eq(AutoSkillPolicy.rule_for(&"slingshot").mode, AutoSkillPolicy.DURABLE)
	assert_eq(AutoSkillPolicy.rule_for(&"dagger").mode, AutoSkillPolicy.ANY, "Dagger casts when ready")
	assert_eq(AutoSkillPolicy.rule_for(&"wand").mode, AutoSkillPolicy.BOSS_FIRST)
	assert_eq(AutoSkillPolicy.rule_for(&"sword").mode, AutoSkillPolicy.ANY)
	assert_eq(AutoSkillPolicy.rule_for(&"gloves").mode, AutoSkillPolicy.ANY)


func test_no_target_is_no_cast_and_no_hold() -> void:
	var pick := AutoSkillPolicy.choose(AutoSkillPolicy.rule_for(&"slingshot"), null, _rows([]), 0)
	assert_null(pick.target)
	assert_false(pick.hold)


func test_any_prefers_current_then_nearest() -> void:
	var rule := AutoSkillPolicy.rule_for(&"sword")
	var rows := _rows([_row(2, 5, 20.0, 9), _row(3, 5, 10.0, 9)])
	assert_eq(AutoSkillPolicy.choose(rule, ActorRef.create(1, 2), rows, 0).target.actor_id, 2)
	assert_eq(AutoSkillPolicy.choose(rule, null, rows, 0).target.actor_id, 3)


func test_durable_skips_one_hit_targets_and_picks_durable() -> void:
	var rule := AutoSkillPolicy.rule_for(&"slingshot")
	var rows := _rows([_row(2, 10, 5.0, 10), _row(3, 11, 30.0, 10)])
	var pick := AutoSkillPolicy.choose(rule, ActorRef.create(1, 2), rows, 0)
	assert_eq(pick.target.actor_id, 3, "HP 10 dies to one 10-damage hit; HP 11 does not")
	assert_false(pick.hold)


func test_durable_holds_when_only_one_hit_targets() -> void:
	var rows := _rows([_row(2, 4, 5.0, 10)])
	var pick := AutoSkillPolicy.choose(AutoSkillPolicy.rule_for(&"slingshot"), null, rows, 0)
	assert_null(pick.target)
	assert_true(pick.hold)


func test_durable_never_holds_forever() -> void:
	var rule := AutoSkillPolicy.rule_for(&"slingshot")
	var rows := _rows([_row(2, 4, 5.0, 10), _row(3, 9, 6.0, 10)])
	var pick := AutoSkillPolicy.choose(rule, null, rows, int(rule.hold_cap_ticks))
	assert_eq(pick.target.actor_id, 3, "Cap reached: cast on the highest-HP in-range hostile")
	assert_false(pick.hold)


func test_boss_is_always_eligible_for_durable_families() -> void:
	var rows := _rows([_row(2, 99, 4.0, 10), _row(3, 3, 20.0, 10, true)])
	assert_eq(AutoSkillPolicy.choose(AutoSkillPolicy.rule_for(&"slingshot"), null, rows, 0).target.actor_id, 3)


func test_wand_picks_the_boss_over_a_nearer_or_current_target() -> void:
	var rows := _rows([_row(2, 50, 3.0, 5), _row(3, 500, 30.0, 5, true)])
	var pick := AutoSkillPolicy.choose(AutoSkillPolicy.rule_for(&"wand"), ActorRef.create(1, 2), rows, 0)
	assert_eq(pick.target.actor_id, 3)
	var no_boss := _rows([_row(2, 50, 3.0, 5)])
	assert_eq(AutoSkillPolicy.choose(AutoSkillPolicy.rule_for(&"wand"), null, no_boss, 0).target.actor_id, 2)
