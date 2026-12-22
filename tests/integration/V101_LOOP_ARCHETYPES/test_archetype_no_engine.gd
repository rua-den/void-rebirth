extends GutTest
## P1-WP04 / R01-R08: the archetypes are data over shared primitives. Shared code names
## neither of them, and the same hooks serve a data-only variant.

const Rig := preload("res://tests/integration/V101_LOOP_ARCHETYPES/support_rig.gd")


func _scripts(path: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(path):
		if file.ends_with(".gd"):
			found.append(path.path_join(file))
	for folder: String in DirAccess.get_directories_at(path):
		found.append_array(_scripts(path.path_join(folder)))
	return found


func test_shared_code_has_no_archetype_branch() -> void:
	var files: Array[String] = []
	for root: String in ["res://game/application", "res://game/domain", "res://game/controllers"]:
		files.append_array(_scripts(root))
	assert_gt(files.size(), 50)
	for file: String in files:
		var text := FileAccess.get_file_as_string(file).to_lower()
		for id: String in ["&\"spitter\"", "&\"shieldbearer\""]:
			assert_false(text.contains(id), "%s names %s" % [file, id])


func test_nothing_extends_the_combat_engine() -> void:
	var extension := RegEx.create_from_string(
		"\\bextends\\s+(\"[^\"]*(combatant|simulation_host|action_scheduler|action_delivery)\\.gd\""
		+ "|(Combatant|SimulationHost|ActionScheduler|ActionDelivery)\\b)")
	assert_not_null(extension.search("class Probe extends Combatant:"), "the pattern sees inner classes")
	var files := _scripts("res://game")
	assert_gt(files.size(), 100)
	for file: String in files:
		assert_null(extension.search(FileAccess.get_file_as_string(file)), file)


func test_turn_cap_keeps_the_smaller_explicit_cap() -> void:
	var combatant := Combatant.new()
	combatant.turn_cap_radians = deg_to_rad(2.0)
	for case: Array in [[deg_to_rad(1.0), 1.0], [deg_to_rad(10.0), 2.0], [-1.0, 2.0]]:
		combatant.facing = Vector2.RIGHT
		combatant.update_facing(Vector2.DOWN, case[0])
		assert_eq(combatant.facing, Vector2.RIGHT, "waits for the tick")
		combatant.advance_facing()
		assert_almost_eq(rad_to_deg(Vector2.RIGHT.angle_to(combatant.facing)), case[1], 0.0001)


func test_legacy_attempt_refuses_turn_rate() -> void:
	var host := SimulationHost.new()
	var diag := ValidationResult.new()
	assert_true(host.start(1, diag))
	var spawn := ActorSpawn.from_fixture(&"grunt", Combatant.Team.ENEMY, Vector2.ZERO)
	spawn.turn_rate_degrees_per_second = 120.0
	assert_null(host.register_actor(spawn, diag))
	assert_true(diag.has_code(IntentRejection.INVALID_PAYLOAD))
	host.stop()


func test_spawns_compose_shared_contracts() -> void:
	var spitter := EnemyArchetypeContent.spawn(&"area_02", &"spitter", Vector2.ZERO, 1)
	assert_eq(spitter.action_definitions.size(), 1)
	var spit: ActionDef = spitter.action_definitions[0]
	assert_true(spit.validate().is_valid())
	assert_true(spit.first_eligible_contact())
	assert_eq(spit.damage_channel, DamageRequest.MAGIC)
	assert_eq([spit.windup_ticks, spit.cooldown_ticks], [30, 90])
	var shield := EnemyArchetypeContent.spawn(&"area_03", &"shieldbearer", Vector2.ZERO, 1)
	assert_eq([shield.frontal_reduction_bps, shield.turn_rate_degrees_per_second], [6000, 120.0])
	assert_eq(shield.action_definitions[0].delivery_kind, ActionDef.MELEE)


func test_turn_limit_and_hold_range_are_data_only() -> void:
	var rig := Rig.new(Vector2.ZERO)
	var free := EnemyArchetypeContent.spawn(&"area_02", &"grunt", Vector2(300, 0), 1)
	var limited := EnemyArchetypeContent.spawn(&"area_02", &"grunt", Vector2(0, 300), 1)
	limited.turn_rate_degrees_per_second = 60.0
	var free_ref := rig.add(free)
	var limited_ref := rig.add(limited)
	rig.host.add_source(EnemyChaseSource.new({&"grunt": {"preferred_min": 250.0,
		"preferred_max": 260.0, "retreat_below": 0.0, "retreat_limit_ticks": 0}}))
	rig.step()
	assert_eq(rig.host.actor_facing(free_ref), Vector2.LEFT)
	assert_almost_eq(Vector2.RIGHT.angle_to(rig.host.actor_facing(limited_ref)), -deg_to_rad(1.0), 0.00001)
	rig.run(200)
	assert_between(rig.position_of(free_ref).length(), 249.999, 260.001)


func test_invalid_turn_rate_is_refused() -> void:
	var spawn := EnemyArchetypeContent.spawn(&"area_03", &"shieldbearer", Vector2.ZERO, 1)
	spawn.turn_rate_degrees_per_second = -1.0
	assert_false(spawn.validate().is_valid())
