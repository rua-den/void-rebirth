extends GutTest
## Director, spawn service and typed host together: data archetypes spawn with the authored
## rows, per-wave scaling and the area cap.


func _start(area_id: StringName, wave: int) -> Array:
	var content := AreaRunContent.for_area(area_id)
	var session := CombatSession.new()
	var director := ConquestDirector.new(session)
	director.report_error = func(message: String) -> void: fail_test(message)
	var diag := ValidationResult.new()
	assert_true(session.start(1, 7, diag, &"rig", content.enemy_builder), diag.summary())
	director.configure_area(content)
	var stats := StatBlock.create(1000000, 1, 100000)
	stats.move_speed = 0.0
	stats.attack_speed = 10000
	stats.cast_speed = 10000
	stats.projectile_speed = 10000
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"rig", &"w1", stats, StatBlock.new())
	spawn.definition_id = &"rig"
	spawn.character_id = &"rig"
	spawn.team = Combatant.Team.PLAYER
	spawn.position = Vector2.ZERO
	spawn.radius = 14.0
	var action := ActionDef.new()
	action.action_id = &"rig_hit"
	action.origin_family_id = &"sword"
	action.cooldown_group = action.action_id
	action.range_units = 30.0
	spawn.action_definitions = [action]
	spawn.normal_action_id = action.action_id
	var player := session.register_player(spawn, null, diag)
	director.begin(player, 7, wave)
	return [session, director]


func _enemies(session: CombatSession) -> Array[CombatantSnapshot]:
	var result: Array[CombatantSnapshot] = []
	for entry: CombatantSnapshot in session.snapshot().actors:
		if entry.team == Combatant.Team.ENEMY:
			result.append(entry)
	return result


func test_area_02_wave_8_spawns_scaled_rows_up_to_the_cap() -> void:
	var rig := _start(&"area_02", 8)
	var session: CombatSession = rig[0]
	var director: ConquestDirector = rig[1]
	assert_eq(director.run.final_wave, 21)
	assert_eq(session.spawner().enemy_cap(), 12)
	for tick: int in 600:
		session.step()
	var enemies := _enemies(session)
	assert_eq(enemies.size(), 12, "cap holds; 13 scheduled, the rest queues")
	assert_eq(session.spawner().pending_count(), 1)
	# Wave 8: HP +28%, ATK +21% on the area rows, floored by the stock scaler.
	var expected := {&"grunt": 112, &"swarmer": 56, &"brute": 394, &"spitter": 84}
	for entry: CombatantSnapshot in enemies:
		assert_eq(entry.actor.max_hp, expected[entry.actor.definition_id], String(entry.actor.definition_id))
	director.detach()
	session.dispose()


func test_area_03_shieldbearer_and_spitter_are_accepted() -> void:
	var rig := _start(&"area_03", 6)
	var session: CombatSession = rig[0]
	for tick: int in 400:
		session.step()
	var seen := {}
	for entry: CombatantSnapshot in _enemies(session):
		seen[entry.actor.definition_id] = true
	assert_true(seen.has(&"shieldbearer") and seen.has(&"spitter"), str(seen))
	assert_eq(session.spawner().accounting().failed_total, 0)
	assert_eq(session.spawner().accounting().rejected_total, 0)
	rig[1].detach()
	session.dispose()


func test_new_archetypes_stay_rejected_without_a_typed_builder() -> void:
	var session := CombatSession.new()
	var diag := ValidationResult.new()
	assert_true(session.start(1, 1, diag))
	var results := session.enqueue_spawns([session.make_request(&"w1c0s0", &"spitter")] as Array[SpawnRequest])
	assert_eq(results[0].reason, SpawnResult.REASON_UNKNOWN_PROFILE)
	session.dispose()


func test_area_01_keeps_the_stock_schedule_and_cap() -> void:
	var rig := _start(&"area_01", 5)
	var session: CombatSession = rig[0]
	var director: ConquestDirector = rig[1]
	assert_eq([director.run.final_wave, director.run.area_id, session.spawner().enemy_cap()], [30, &"", 10])
	director.detach()
	session.dispose()


func _trace(area_id: StringName) -> String:
	var rig := _start(area_id, 8)
	var session: CombatSession = rig[0]
	for tick: int in 500:
		session.step()
	var lines: PackedStringArray = []
	for entry: CombatantSnapshot in session.snapshot().actors:
		lines.append("%s %s %d" % [entry.actor.definition_id, entry.actor.position, entry.actor.hp])
	rig[1].detach()
	session.dispose()
	return "\n".join(lines)


func test_same_seed_places_and_moves_the_same_wave() -> void:
	assert_eq(_trace(&"area_03"), _trace(&"area_03"))
