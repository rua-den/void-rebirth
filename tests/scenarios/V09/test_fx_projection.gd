extends GutTest
## FxLayer driven by the real facade projection (MvpGame._resolved_visual_events), including a
## victim absent from the resolved snapshot and a boundary with read-only rows.

func test_removed_victim_still_bursts_from_projected_last_known_anchor() -> void:
	var result := StepResult.new()
	result.generation = 3
	result.attempt_id = 4
	result.character_id = &"player_warrior"
	result.tick = 10
	var attacker := ActorRef.create(3, 1)
	var target := ActorRef.create(3, 2)
	result.events.append(SimEvent.create(SimEvent.ATTACK_HIT, 1, 10, attacker, target, 55, 4, &"player_warrior"))
	result.events.append(SimEvent.create(SimEvent.ACTOR_DIED, 2, 10, target, ActorRef.none(), 0, 4, &"player_warrior"))
	var resolved: Dictionary = {1: Vector2(0, 0)}
	var previous: Dictionary = {1: Vector2(0, 0), 2: Vector2(80, 5)}
	var rows: Array[Dictionary] = MvpGame._resolved_visual_events(result, resolved, previous)
	assert_eq(rows.size(), 2)
	assert_eq(rows[0]["target_position_source"], &"last_known_snapshot")
	var fx := FxLayer.new()
	fx.bind_player(1, &"warrior")
	assert_eq(fx.apply_events(rows), 2)
	assert_eq(fx.count_kind(FxEffect.Kind.DEATH_BURST), 1)
	assert_eq(fx.count_kind(FxEffect.Kind.SLASH), 1)
	assert_eq(fx.apply_events(rows), 0, "re-emitted identical rows are duplicates")
	var numbers: Array[String] = []
	for entry: Dictionary in fx.live_effects():
		if entry["kind"] == FxEffect.Kind.NUMBER:
			numbers.append(entry["text"])
	assert_eq(numbers, ["55"], "number equals the projected formula_damage")
	assert_true(rows[0].is_read_only(), "layer consumed read-only rows without mutating them")
	fx.free()


func test_projection_without_any_position_yields_no_effects() -> void:
	var result := StepResult.new()
	result.generation = 1
	result.attempt_id = 1
	result.character_id = &"c"
	result.tick = 1
	result.events.append(SimEvent.create(SimEvent.ATTACK_HIT, 1, 1, ActorRef.create(1, 1), ActorRef.create(1, 2), 8, 1, &"c"))
	var rows: Array[Dictionary] = MvpGame._resolved_visual_events(result)
	var fx := FxLayer.new()
	assert_eq(fx.apply_events(rows), 1, "accepted event")
	assert_eq(fx.live_count(), 0, "but no guessed anchor, so no effect")
	fx.free()

func test_authored_gloves_normal_hit_keeps_only_victim_feedback() -> void:
	_assert_authored_melee_feedback(&"gloves", false, 10, 0)


func test_authored_gloves_active_hit_keeps_only_victim_feedback() -> void:
	_assert_authored_melee_feedback(&"gloves", true, 12, 0)


func test_authored_sword_hit_keeps_slash_and_victim_feedback() -> void:
	_assert_authored_melee_feedback(&"sword", false, 12, 1)


func _assert_authored_melee_feedback(family: StringName, active: bool, impact: int, slashes: int) -> void:
	var diag := ValidationResult.new()
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 61, &"char_1", true), diag.summary())
	# Use the actual reward-mode binder, including STR for the Gloves active.
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	assert_not_null(policy, diag.summary())
	if policy == null:
		host.stop()
		return
	var allocation := AttributeAllocation.new()
	assert_true(allocation.grant_levels(1, 2, AttributeAllocation.BASE))
	assert_true(allocation.allocate(AttributeAllocation.STR, 5))
	var loadout := policy.compile_loadout(family, 2, allocation, [], [], [], diag)
	assert_not_null(loadout, diag.summary())
	if loadout == null:
		host.stop()
		return
	assert_eq(loadout.primary.family_id(), family)
	var bundle := loadout.actions
	if active and family == &"gloves":
		assert_eq(bundle[1].supplemental_attribute_id, AttributeAllocation.STR)
		assert_gt(loadout.primary.value_q(AttributeAllocation.STR), 0)
		assert_eq(bundle[1].cooldown_ticks, 240)
	var source := loadout.player_spawn(&"char_1", 2, Vector2.ZERO)
	assert_not_null(source)
	if source == null:
		host.stop()
		return
	var enemy := V101W1BattleContent.enemy_spawn(&"grunt", Vector2(20.0, 0.0), 1)
	enemy.radius = 1.0
	enemy.profile.base.max_hp = 500
	var player := host.register_actor(source, diag)
	var target := host.register_actor(enemy, diag)
	assert_true(diag.is_valid() and not player.is_none() and not target.is_none(), diag.summary())
	if player.is_none() or target.is_none():
		host.stop()
		return
	var action_id := bundle[1].action_id if active else &""
	assert_eq(host.submit_attack(AttackIntent.create(1, player, target, action_id)), &"")
	var found := 0
	for i: int in 45:
		var step := host.step()
		var positions := CombatVisualProjection.actor_positions(host.snapshot())
		for row: Dictionary in CombatVisualProjection.resolved_events(step, positions):
			if row.type != SimEvent.ATTACK_HIT or row.actor_id != player.actor_id:
				continue
			found += 1
			assert_eq(row.origin_family_id, family)
			assert_eq(row.delivery_kind, ActionDef.MELEE)
			assert_eq(row.action_def_id, bundle[1 if active else 0].action_id)
			assert_eq(row.tick - row.start_tick, impact, "Authored, neutral-speed impact tick.")
			assert_eq(row.target_id, target.actor_id)
			assert_gt(row.applied_damage, 0)
			assert_eq(host.actor_state(target).hp(), 500 - int(row.applied_damage))
			_assert_melee_effects(row, player.actor_id, slashes)
			assert_eq(host.actor_state(target).hp(), 500 - int(row.applied_damage), "FX cannot touch HP.")
	assert_eq(found, 1, "The admitted action has exactly one real contact.")
	host.stop()


func _assert_melee_effects(row: Dictionary, player_id: int, slashes: int) -> void:
	var fx := FxLayer.new()
	fx.bind_player(player_id, &"warrior")
	assert_true(row.is_read_only())
	assert_eq(fx.apply_events([row]), 1)
	assert_eq(fx.count_kind(FxEffect.Kind.SLASH), slashes)
	assert_eq(fx.count_kind(FxEffect.Kind.SPARK), 1)
	assert_eq(fx.count_kind(FxEffect.Kind.HIT_FLASH), 1)
	assert_eq(fx.count_kind(FxEffect.Kind.NUMBER), 1)
	assert_eq(fx.live_count(), 3 + slashes, "No replacement actor effect was fabricated.")
	assert_gt(fx.flash_modulate_for(row.target_id).r, 1.0)
	assert_eq(fx.flash_modulate_for(player_id), Color.WHITE)
	for effect: Dictionary in fx.live_effects():
		match effect.kind:
			FxEffect.Kind.SPARK:
				assert_eq(effect.pos, row.target_position + Vector2(0.0, -FxLayer.CHEST_LIFT))
			FxEffect.Kind.NUMBER:
				assert_eq(effect.actor_id, row.target_id)
				assert_eq(effect.text, str(row.applied_damage))
	fx.free()
