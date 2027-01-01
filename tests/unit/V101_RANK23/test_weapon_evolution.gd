extends GutTest
## V101-D99: at mastery 40 of the equipped family the weapon active hits 15% harder, at 80 30%
## harder with 15% less cooldown. Integers are floored and fixed when the action is accepted.

const Facts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")

const Cluster = preload("res://game/presentation/hud/skill_cluster.gd")
const Vietnamese = preload("res://game/presentation/ui/shared/vietnamese.gd")

const HERO: StringName = &"char_1"
const ATK: int = 1000
## mastery level -> [damage bps, cooldown bps], written from the decision, not read from the row.
const EXPECTED: Dictionary = {39: [10000, 10000], 40: [11500, 10000], 79: [11500, 10000], 80: [13000, 8500]}


func _cases() -> Array:
	var cases: Array = []
	for family: StringName in V101ItemTemplate.weapon_families():
		for mastery: int in EXPECTED:
			cases.append([family, mastery])
	return cases


func _bound(family: StringName, mastery: int) -> V101W2PlaytestPolicy.BoundLoadout:
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_owner_kit(diag)
	var bound := policy.compile_loadout(family, 80, AttributeAllocation.new(), [], [], [], diag,
		W2MasteryCombatStamp.create(family, mastery), V101ItemTemplate.FAMILY_CLASSES[family])
	assert_not_null(bound, diag.summary())
	return bound


@warning_ignore("integer_division")
func _scaled(value: int, bps: int) -> int:
	return value * bps / 10000


func test_every_weapon_active_evolves_at_its_mastery_steps(params = use_parameters(_cases())) -> void:
	var family: StringName = params[0]
	var mastery: int = params[1]
	var damage: int = EXPECTED[mastery][0]
	var authored := V101W2PlaytestPolicy.actions_for_family(family, ValidationResult.new())
	var bound := _bound(family, mastery)
	if bound == null or authored.size() != 2:
		return
	var base := authored[1]
	var active := bound.actions[1]
	var label := "%s at %d" % [family, mastery]
	assert_eq(active.coefficient_bps, _scaled(base.coefficient_bps, damage), label)
	assert_eq(active.supplemental_coefficient_bps, _scaled(base.supplemental_coefficient_bps, damage), label)
	assert_eq(active.area_zone_coefficient_bps, _scaled(base.area_zone_coefficient_bps, damage), label)
	var chain: Array[int] = []
	for coefficient: int in base.chain_coefficients:
		chain.append(_scaled(coefficient, damage))
	assert_eq(active.chain_coefficients, chain, label)
	assert_eq(active.cooldown_ticks, _scaled(base.cooldown_ticks, EXPECTED[mastery][1]), label)
	assert_eq([active.action_id, active.cooldown_group, active.windup_ticks, active.recovery_ticks],
		[base.action_id, base.cooldown_group, base.windup_ticks, base.recovery_ticks], label)
	assert_eq(bound.actions[0].coefficient_bps, authored[0].coefficient_bps, label + " normal attack")
	assert_true(active.validate().is_valid(), active.validate().summary())


func test_evolved_integers_are_floored() -> void:
	var active := _bound(&"rod", 80).actions[1]
	assert_eq(active.coefficient_bps, 18200)
	assert_eq(active.chain_coefficients, [14560, 11648, 9318] as Array[int], "9318.4 floors")
	assert_eq(active.cooldown_ticks, 229, "229.5 floors")


func test_the_skill_facts_give_the_evolved_values_for_a_passed_mastery() -> void:
	assert_eq(Facts.for_family(&"rod", 39), Facts.for_family(&"rod"))
	assert_false(String(Facts.for_family(&"rod")["active"]["tip"]).contains("Evolved"))
	var first: Dictionary = Facts.for_family(&"rod", 79)["active"]
	assert_string_contains(first["tip"], "161%")
	assert_string_contains(first["tip"], "Evolved at mastery 40: +15% damage")
	assert_eq(int(first["cooldown_ticks"]), 270)
	var second: Dictionary = Facts.for_family(&"rod", 80)["active"]
	assert_string_contains(second["tip"], "182%")
	assert_string_contains(second["tip"], "93.18%")
	assert_string_contains(second["tip"], "Evolved at mastery 80: +30% damage, -15% cooldown")
	assert_eq(int(second["cooldown_ticks"]), 229)


func test_the_player_sees_the_evolution_at_the_bound_mastery(params = use_parameters([[39, 270, ""],
		[40, 270, "Evolved at mastery 40: +15% damage"], [80, 229, "Evolved at mastery 80: +30% damage, -15% cooldown"]])) -> void:
	var mastery: int = params[0]
	var line: String = params[2]
	var model := {"mastery_by_family": {"rod": V101WeaponMasteryRules.threshold_x100(mastery)}, "level": 80, "rank_id": "rank_1"}
	assert_eq(Facts.mastery_level(model, &"rod"), mastery)
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 23, HERO, true))
	var diag := ValidationResult.new()
	var spawn := _bound(&"rod", mastery).player_spawn(HERO, 80, Vector2.ZERO)
	var status := host.equipped_weapon_active_status(host.register_actor(spawn, diag))
	assert_true(diag.is_valid(), diag.summary())
	# The ring total and the tooltip step come from the bound action, not from the profile.
	assert_eq([status.cooldown_ticks, status.mastery_level], [params[1], mastery])
	host.stop()
	var tip := Cluster.active_tooltip(&"rod", {"state": Cluster.Model.State.READY}, mastery)
	assert_eq("\n".join(tip.split("\n").slice(1)), line)
	assert_true(tip.get_slice("\n", 0).ends_with("  [%s]" % Cluster.KEY_NAME), tip)
	var prior := TranslationServer.get_locale()
	Vietnamese.apply(1)
	if not line.is_empty():
		assert_true(tr(tip).get_slice("\n", 1).begins_with("Tiến hóa ở độ thành thạo %d:" % mastery), tr(tip))
	TranslationServer.set_locale(prior)


func test_a_weapon_swap_keeps_the_accepted_values() -> void:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 23, HERO, true))
	var diag := ValidationResult.new()
	var profile := V101W1BattleContent.base_profile()
	profile.base.magic_atk = ATK
	var spawn := ActorSpawn.new()
	spawn.team = Combatant.Team.PLAYER
	spawn.definition_id = &"base"
	spawn.character_id = HERO
	spawn.profile = profile
	spawn.level = 80
	spawn.radius = 12.0
	spawn.position = Vector2.ZERO
	spawn.action_definitions = _bound(&"spellbook", 80).actions
	spawn.normal_action_id = spawn.action_definitions[0].action_id
	var sigil := spawn.action_definitions[1].action_id
	var hero := host.register_actor(spawn, diag)
	var foe_spawn := V101W1BattleContent.enemy_spawn(&"grunt", Vector2(100, 0), 1)
	foe_spawn.profile.base.max_hp = 1000000
	foe_spawn.profile.base.magic_def = 0
	var foe := host.register_actor(foe_spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, foe, sigil)), &"")
	var damage: Array[int] = []
	_step(host, 40, foe, damage)
	var incoming := _bound(&"rod", 0).actions
	var committed: Array = []
	assert_eq(host.queue_boundary_action(hero, 1, func() -> bool:
		var token := host.prepare_weapon_rebind(hero, incoming, incoming[0].action_id)
		committed.append(token != null and host.commit_weapon_rebind(hero, token))
		return true), &"")
	_step(host, 260, foe, damage)
	assert_eq(committed, [true], "swapped while the sigil was still pulsing")
	var pulses: Array[int] = []
	pulses.resize(8)
	pulses.fill(_scaled(ATK, 4550))
	assert_eq(damage, pulses, "every pulse keeps the mastery 80 coefficient")
	# The sigil's cooldown was 408 ticks (480 x 0.85), not the swapped weapon's and not 480.
	_step(host, 90, foe, damage)
	host.submit_attack(AttackIntent.create(2, hero, foe, incoming[1].action_id))
	assert_string_contains(_refusals(host.step()), String(IntentRejection.ON_COOLDOWN))
	_step(host, 30, foe, damage)
	host.submit_attack(AttackIntent.create(3, hero, foe, incoming[1].action_id))
	assert_eq(_refusals(host.step()), "")
	host.stop()


func _step(host: SimulationHost, ticks: int, foe: ActorRef, damage: Array[int]) -> void:
	for index: int in ticks:
		var before := host.actor_state(foe).hp()
		var result := host.step()
		assert_true(result.rejections.is_empty(), str(result.rejections))
		if host.actor_state(foe).hp() < before:
			damage.append(before - host.actor_state(foe).hp())


## The host wraps a refused action start; the reason is in the diagnostics.
func _refusals(result: StepResult) -> String:
	var out := ""
	for rejection: IntentRejection in result.rejections:
		out += rejection.diagnostics.summary()
	return out
