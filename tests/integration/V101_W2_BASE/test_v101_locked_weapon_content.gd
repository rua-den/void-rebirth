extends GutTest
## Exact W2 data witnesses against the existing typed host, with no production binding.

const Content = preload("res://game/content/definitions/v101_w2_base_weapon_content.gd")
const Trial = preload("res://game/content/definitions/v101_w2_trial_weapon_definitions.gd")


func test_all_five_normal_policies_use_existing_lanes_and_owner_timing() -> void:
	var neutral := {
		&"sword": [30.0, 12, 30, 30, 10000, ActionDef.MELEE],
		&"slingshot": [280.0, 12, 36, 36, 8500, ActionDef.PROJECTILE],
		&"wand": [300.0, 12, 30, 30, 10000, ActionDef.PROJECTILE],
		&"gloves": [30.0, 10, 33, 33, 11000, ActionDef.MELEE],
		&"dagger": [35.0, 8, 24, 24, 8000, ActionDef.MELEE],
	}
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var diag := ValidationResult.new()
		var action := Content.normal_action(family, diag)
		assert_not_null(action, diag.summary())
		if action == null:
			continue
		assert_eq(action.origin_family_id, family)
		assert_eq(action.category, ActionDef.NORMAL)
		assert_eq(action.cooldown_group, Trial.NORMAL_LANE)
		assert_eq([action.range_units, action.windup_ticks, action.windup_ticks + action.recovery_ticks,
			action.cooldown_ticks, action.coefficient_bps, action.delivery_kind], neutral[family])
		assert_eq(action.damage_channel, DamageRequest.MAGIC if family == &"wand" else DamageRequest.PHYSICAL)
		assert_eq(action.projectile_guidance, ActionDef.TRACK_LOCKED_TARGET if family == &"wand" else &"")
		assert_eq(action.first_eligible_contact(), family == &"slingshot")
		if family == &"sword":
			assert_eq(action.cancel_windows, [Vector2i(5, 6), Vector2i(15, 16)] as Array[Vector2i])
		if family == &"sword" or family == &"wand":
			assert_eq(action.action_id, StringName("w1_%s_normal" % family))
		else:
			assert_eq(action.action_id, Trial.normal_id(family))
		action.range_units = 998.0
		assert_ne(Content.normal_action(family, diag).range_units, 998.0)


func test_authored_active_data_is_complete_but_only_supported_actions_are_bindable() -> void:
	var expected := {
		&"sword": [18000, 180, [12], 30],
		&"wand": [18500, 150, [12], 30],
		&"slingshot": [11000, 180, [12, 20, 28], 40],
		&"gloves": [12000, 240, [12], 34],
		&"dagger": [16000, 240, [8, 13, 18], 28],
	}
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var diag := ValidationResult.new()
		var spec := Content.active_spec(family, diag)
		assert_not_null(spec, diag.summary())
		if spec == null:
			continue
		assert_eq([spec.basis_points, spec.cooldown_ticks, spec.impact_ticks, spec.end_tick], expected[family])
		assert_eq(spec.split_pre_def_total, family == &"dagger")
		assert_eq(spec.stop_on_invalid_original_target, family == &"dagger")
		assert_eq(spec.freeze_projectile_heading, family == &"slingshot")
		if family == &"gloves" or family == &"dagger":
			assert_eq(spec.source_attribute, AttributeAllocation.STR if family == &"gloves" else AttributeAllocation.AGI)
			assert_eq(spec.attribute_basis_points, 2000 if family == &"gloves" else 1000)
			assert_true(Content.complete_action_bundle(family, diag).is_empty(),
				"Do not publish a partial loadout or approximate either active.")
			assert_true(diag.has_code(Content.CODE_PENDING_ACTION))
		else:
			assert_eq(spec.source_attribute, &"")
			var pair := Content.complete_action_bundle(family, diag)
			assert_eq(pair.size(), 2, diag.summary())
			if pair.size() != 2:
				continue
			var active := pair[1]
			assert_eq(active.cooldown_group, Trial.ACTIVE_LANE)
			assert_eq(active.category, ActionDef.WEAPON_ACTIVE)
			assert_eq(active.resource_cost, 0)
			assert_eq(active.action_id, spec.action_id)
			assert_eq(active.cooldown_ticks, spec.cooldown_ticks)
			if family == &"slingshot":
				assert_eq(active.impact_offsets, [12, 20, 28] as Array[int])
				assert_eq(active.projectile_travel_limit_units, 280.0)
				assert_eq(active.projectile_speed_units_s, 420.0)
				assert_eq(active.projectile_hit_radius, 3.0)
				assert_eq(active.projectile_expiry_ticks, 81)


func test_one_group_can_hold_multiple_distinct_combat_contributions_without_aliasing() -> void:
	var diag := ValidationResult.new()
	var src := &"fixture_passive"
	var rows: Array[TypedStatContribution] = [
		TypedStatContribution.create(src, StatRegistry.MAX_HP, StatRegistry.FLAT, 4),
		TypedStatContribution.create(src, StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 7)]
	var group := Content.compile_passive_group(src, rows, [], diag)
	assert_not_null(group, diag.summary())
	if group == null:
		return
	rows[0].value = 999
	var view := group.combat_rows(diag)
	view[1].value = 999
	var final := StatCalculator.calculate_v101(V101W1BattleContent.base_profile(), 1, group.combat_rows(diag), diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(final.max_hp, 224)
	assert_eq(final.physical_atk, 107)
	assert_eq(group.source_id(), src)
	var sling := Content.equipped_passive(&"slingshot", diag)
	assert_eq(StatCalculator.calculate_v101(V101W1BattleContent.base_profile(), 1,
		sling.combat_rows(diag), diag).attack_speed, 10500)
	var duplicate: Array[TypedStatContribution] = [rows[0], rows[0]]
	assert_null(Content.compile_passive_group(src, duplicate, [], diag))
	assert_true(diag.has_code(ValidationResult.CODE_DUPLICATE_ID))


func test_gloves_primary_group_has_two_effects_and_no_implicit_conversion_or_spend() -> void:
	var diag := ValidationResult.new()
	var gloves := Content.equipped_passive(&"gloves", diag)
	assert_not_null(gloves, diag.summary())
	if gloves == null:
		return
	assert_eq(gloves.source_id(), &"w2_gloves_passive")
	var traits := gloves.primary_rows()
	assert_eq(traits.size(), 2)
	if traits.size() != 2:
		return
	assert_eq([traits[0].attribute_id, traits[0].basis_points], [AttributeAllocation.VIT, 500])
	assert_eq([traits[1].attribute_id, traits[1].basis_points], [AttributeAllocation.STR, 300])
	traits[1].basis_points = 999
	assert_eq(gloves.primary_rows()[1].basis_points, 300)
	assert_true(gloves.combat_rows(diag).is_empty())
	assert_true(diag.has_code(Content.CODE_PENDING_PASSIVE))
	diag = ValidationResult.new()
	var dagger := Content.equipped_passive(&"dagger", diag)
	assert_eq(dagger.primary_rows().size(), 1)
	assert_eq(dagger.primary_rows()[0].attribute_id, AttributeAllocation.AGI)
	assert_eq(dagger.primary_rows()[0].basis_points, 500)
	assert_true(dagger.combat_rows(diag).is_empty())
	assert_true(diag.has_code(Content.CODE_PENDING_PASSIVE))
	diag = ValidationResult.new()
	assert_null(Content.compile_passive_group(&"fixture_primary", [], [
		Content.PrimaryPercent.make(&"dex", 300)], diag))


func test_explicit_schema2_fixture_templates_never_change_w1_catalog_or_guess_rolls() -> void:
	var legacy_before := V101W1BattleContent.item_catalog()
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var diag := ValidationResult.new()
		var quality: Array[StringName] = [&"bronze"]
		var main: Array[ItemRollRule] = [ItemRollRule.create(&"bronze", &"",
			StatRegistry.MAGIC_ATK if family == &"wand" else StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 1, 2)]
		var template := Trial.compile_schema2_item(family, quality, main, [], diag)
		assert_not_null(template, diag.summary())
		if template == null:
			continue
		assert_eq(template.template_id, StringName("w2_trial_v2_%s" % family))
		assert_eq(template.roll_schema_version, 2)
		assert_eq(template.required_affix_count(&"bronze"), 0)
		assert_eq(template.weapon_family_id, family)
		assert_true(template.is_eligible(&"base", &"base", 1))
		quality.clear()
		main[0].minimum = 99
		assert_true(template.validate().is_valid(), "Compiler owns detached authored rows.")
		assert_null(Trial.compile_schema2_item(family, [&"bronze"], [], [], diag))
		assert_false(diag.is_valid())
	var legacy_after := V101W1BattleContent.item_catalog()
	assert_eq(legacy_after.keys(), legacy_before.keys())
	for key: StringName in legacy_after:
		assert_eq(legacy_after[key].roll_schema_version, 1)
		assert_eq(legacy_after[key].required_affix_count(&"bronze"), 1)


func _register_body(host: SimulationHost, x: float, hp: int, diag: ValidationResult) -> ActorRef:
	var seed := V101W1BattleContent.enemy_spawn(&"grunt", Vector2(x, 0), 1)
	seed.radius = 1.0
	seed.profile.base.max_hp = hp
	return host.register_actor(seed, diag)


func test_authored_sling_releases_three_frozen_heading_children_after_original_dies() -> void:
	var diag := ValidationResult.new()
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 61, &"char_1", true), diag.summary())
	# Neutral timing fixture: the equipped speed calculation is tested separately.
	var source := V101W1BattleContent.player_spawn(&"char_1", &"sword", 1, Vector2.ZERO, [])
	source.action_definitions = Content.complete_action_bundle(&"slingshot", diag)
	source.normal_action_id = Trial.normal_id(&"slingshot")
	var actor := host.register_actor(source, diag)
	var first := _register_body(host, 14.0, 25, diag)
	var second := _register_body(host, 60.0, 25, diag)
	var third := _register_body(host, 110.0, 25, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(actor.is_none())
	assert_eq(host.submit_attack(AttackIntent.create(1, actor, first, Trial.active_id(&"slingshot"))), &"")
	var release_ticks: Array[int] = []
	var hit_ids: Array[int] = []
	var hit_ticks: Array[int] = []
	var starts := 0
	for tick: int in 81:
		var resolved := host.step()
		for event: SimEvent in resolved.events:
			match event.type:
				SimEvent.ACTION_STARTED:
					starts += 1
					assert_eq(event.end_tick, 40)
				SimEvent.PROJECTILE_RELEASED:
					release_ticks.append(event.tick)
					assert_eq(event.origin_family_id, &"slingshot")
					assert_eq(event.trajectory["endpoint"], Vector2(280.0, 0.0))
				SimEvent.ATTACK_HIT:
					hit_ids.append(event.other_actor.actor_id)
					hit_ticks.append(event.tick)
					assert_true(event.killed)
	assert_eq(starts, 1)
	assert_eq(release_ticks, [12, 20, 28] as Array[int])
	assert_eq(hit_ids, [first.actor_id, second.actor_id, third.actor_id] as Array[int])
	if not hit_ticks.is_empty() and release_ticks.size() >= 2:
		assert_lt(hit_ticks[0], release_ticks[1], "The aim died before the second release.")
	assert_eq(host.bookkeeping_sizes().typed_flights, 0)
	var sword := Content.complete_action_bundle(&"sword", diag)
	var target := _register_body(host, 20.0, 500, diag)
	var swap := {"rebound": false}
	assert_eq(host.queue_boundary_action(actor, 2, func() -> void:
		var token := host.prepare_weapon_rebind(actor, sword, sword[0].action_id)
		swap.rebound = token != null and host.commit_weapon_rebind(actor, token)
	), &"")
	host.step()
	assert_true(swap.rebound, "The real typed rebind may commit once the Sling cast is settled.")
	assert_eq(host.submit_attack(AttackIntent.create(2, actor, target, &"w1_sword_active")), &"")
	var rejected := host.step()
	assert_true(rejected.rejections.any(func(entry: IntentRejection) -> bool:
		return entry.code == IntentRejection.ON_COOLDOWN or entry.diagnostics.has_code(IntentRejection.ON_COOLDOWN)))
	assert_eq(host.actor_state(target).hp(), 500, "Swapping families does not reset the spent active lane.")
	host.stop()


func test_all_five_validated_normals_resolve_the_shared_typed_hp_owner() -> void:
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var diag := ValidationResult.new()
		var host := SimulationHost.new()
		assert_true(host.start(1, diag, 61, &"char_1", true), diag.summary())
		var normal := Content.normal_action(family, diag)
		# Transport a single role to the headless host, not a published loadout.
		var source := V101W1BattleContent.player_spawn(&"char_1", &"sword", 1, Vector2.ZERO, [])
		source.action_definitions = [normal]
		source.normal_action_id = normal.action_id
		var player := host.register_actor(source, diag)
		var target := _register_body(host, 20.0, 500, diag)
		assert_true(diag.is_valid(), diag.summary())
		if family == &"gloves" or family == &"dagger":
			assert_eq(host.submit_attack(AttackIntent.create(1, player, target, Trial.active_id(family))),
				IntentRejection.INVALID_PAYLOAD)
		var victim := host.actor_state(target)
		var attacker_stats := host.actor_state(player).final_stats()
		var defending_stats := victim.final_stats()
		var magic := normal.damage_channel == DamageRequest.MAGIC
		var expected := DamageFormula.compute(attacker_stats.magic_atk if magic else attacker_stats.physical_atk,
			defending_stats.magic_def if magic else defending_stats.physical_def, normal.coefficient_bps)
		assert_eq(host.submit_attack(AttackIntent.create(2, player, target)), &"")
		var contacts: Array[SimEvent] = []
		for tick: int in 46:
			for event: SimEvent in host.step().events:
				if event.type == SimEvent.ATTACK_HIT:
					contacts.append(event)
		assert_eq(contacts.size(), 1, String(family))
		if not contacts.is_empty():
			assert_eq(contacts[0].origin_family_id, family)
			assert_true(contacts[0].other_actor.equals(target))
			assert_eq(contacts[0].applied_damage, expected)
		assert_eq(victim.hp(), 500 - expected)
		host.stop()
