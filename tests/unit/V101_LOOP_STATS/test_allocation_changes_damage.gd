extends GutTest
## P0-WP01 integration check: an allocated point changes authoritative damage, not only the HUD.
## Uses the real W2 loadout compile, SimulationHost and attack_hit events.


func _damage_for(strength: int) -> int:
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	assert_not_null(policy, diag.summary())
	if policy == null:
		return -1
	var allocation := AttributeAllocation.new()
	assert_true(allocation.grant_levels(1, 30, AttributeAllocation.BASE))
	if strength > 0:
		assert_true(allocation.allocate(AttributeAllocation.STR, strength))
	var loadout := policy.compile_loadout(&"sword", 1, allocation, [],
		AttributeScalingRule.class_rules(), AttributeScalingRule.family_rules(&"sword"), diag)
	assert_not_null(loadout, diag.summary())
	if loadout == null:
		return -1
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 61, &"char_1", true), diag.summary())
	var player := host.register_actor(loadout.player_spawn(&"char_1", 1, Vector2.ZERO), diag)
	var foe := V101W1BattleContent.enemy_spawn(&"grunt", Vector2(24.0, 0.0), 1)
	foe.radius = 1.0
	foe.profile.base.max_hp = 5000
	var target := host.register_actor(foe, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(host.submit_attack(AttackIntent.create(1, player, target, loadout.actions[0].action_id)), &"")
	var damage := -1
	for i: int in 90:
		var step := host.step()
		for event: SimEvent in step.events:
			if event.type == SimEvent.ATTACK_HIT and damage < 0:
				damage = event.amount
	host.stop()
	return damage


func test_a_real_allocated_str_point_raises_authoritative_damage() -> void:
	var none := _damage_for(0)
	var many := _damage_for(20)
	assert_gt(none, 0, "A hit lands with no allocation.")
	assert_gt(many, none, "STR allocation (class + Sword family) must raise the authoritative hit.")
