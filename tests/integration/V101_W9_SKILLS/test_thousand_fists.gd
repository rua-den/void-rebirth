extends "res://tests/unit/V101_LOOP_BRAWLER/brawler_case.gd"


func test_actual_cast_stuns_on_final_contact_only() -> void:
	const FISTS: StringName = &"brawler_hundred_fists"
	var learned := {String(FISTS): 1, "brawler_thousand_fists": 1}
	var cast := ClassSkillCompiler.compile(&"brawler", FISTS, 1, &"gloves", learned)
	assert_true(cast.accepted, String(cast.reason))
	if not cast.accepted:
		return
	_open(cast.action, 60)
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, foes[0], FISTS)), &"")
	var start := -1
	var contacts: Array[int] = []
	var first_stun := -1
	for ignored: int in 121:
		var step_result := host.step()
		assert_eq(step_result.rejections.size(), 0)
		for event: SimEvent in step_result.events:
			if event.action_def_id != FISTS:
				continue
			if event.type == SimEvent.ACTION_STARTED:
				start = event.tick
			elif event.type == SimEvent.ATTACK_HIT:
				contacts.append(event.tick - start)
		if first_stun < 0 and host.actor_statuses(foes[0]).has(StatusDef.STUN):
			first_stun = step_result.tick - start
	assert_eq(contacts, cast.action.impact_offsets)
	assert_eq(first_stun, 109, "Stun starts one tick after the final contact")
	assert_eq(host.class_resource_amount(hero), 0, "The 18 contacts share one resource cost")
