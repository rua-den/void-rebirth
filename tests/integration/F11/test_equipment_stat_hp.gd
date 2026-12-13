extends GutTest
## F11-T05: equipment through F02 reconciliation (D15-h), dead actors, rollback, host phase 0.

const NONE: Array[StatContribution] = []
var _catalog: ItemCatalog
var _inv: Inventory
var _eq: Equipment
var _state: ActorCombatState


func before_each() -> void:
	_catalog = ItemCatalog.fixture()
	_inv = Inventory.create(&"hero", _catalog)
	_eq = Equipment.create(_inv, _catalog)
	var diag := ValidationResult.new()
	_state = ActorCombatState.create(ActorRef.create(1, 1), FixtureStatTables.profile(&"warrior"), 1, NONE, diag)
	assert_true(diag.is_valid(), diag.summary())


func _hit(damage_plus_defense: int) -> void:
	_state.apply_damage(DamageRequest.create(ActorRef.create(1, 9), _state.actor(), damage_plus_defense))


func _add(template: StringName) -> String:
	return _inv.admit(template).item_instance_id


func test_equip_increase_adds_delta_to_injured_actor() -> void:
	_hit(102)  # 100 damage -> 120/220
	var plate: String = _add(&"hollow_plate")
	var result: EquipmentResult = _eq.equip_on(_state, 1, plate)
	assert_true(result.ok)
	assert_eq([result.stat_change.old_max_hp, result.stat_change.new_max_hp], [220, 385])
	assert_eq([_state.max_hp(), _state.hp()], [385, 285], "hp + 165, missing 100 unchanged")
	assert_eq(_state.final_stats().defense, 8)


func test_unequip_decrease_clamps_hp_to_new_max() -> void:
	var plate: String = _add(&"hollow_plate")
	_eq.equip_on(_state, 1, plate)
	assert_eq(_state.hp(), 385, "full actor stays full after increase")
	var result: EquipmentResult = _eq.unequip_on(_state, 1, &"armor")
	assert_true(result.ok)
	assert_eq([_state.max_hp(), _state.hp()], [220, 220])
	assert_true(_inv.has_item(plate))


func test_decrease_while_injured_is_min_of_hp_and_new_max_never_below_one() -> void:
	var plate: String = _add(&"hollow_plate")
	_eq.equip_on(_state, 1, plate)
	_hit(52)  # 50 damage -> 335/385
	_eq.unequip_on(_state, 1, &"armor")
	assert_eq(_state.hp(), 220, "min(335, 220)")
	var tiny: ActorCombatState = ActorCombatState.create(
		ActorRef.create(1, 2), ClassStatProfile.create(&"tiny", &"t", StatBlock.create(10, 1, 0), StatBlock.new()),
		1, NONE, ValidationResult.new()
	)
	assert_eq(tiny.max_hp(), 10)


func test_roundtrip_from_full_hp_does_not_change_hp_and_changes_apply_once() -> void:
	var plate: String = _add(&"hollow_plate")
	_eq.equip_on(_state, 1, plate)
	_eq.equip_on(_state, 1, plate)  # repeated delivery: rejected, no second reconciliation
	assert_eq([_state.max_hp(), _state.hp()], [385, 385])
	_eq.unequip_on(_state, 1, &"armor")
	_eq.equip_on(_state, 1, plate)
	_eq.unequip_on(_state, 1, &"armor")
	assert_eq([_state.max_hp(), _state.hp()], [220, 220])


func test_injured_roundtrip_follows_d15h_arithmetic_exactly() -> void:
	# FINDING: D15-h (+delta then min(hp, new_max)) lets a high-HP item roundtrip heal up to
	# min(delta, missing HP). This documents the rule as written; it is not chosen by F11.
	_hit(102)  # 120/220
	var plate: String = _add(&"hollow_plate")
	_eq.equip_on(_state, 1, plate)
	assert_eq(_state.hp(), 285)
	_eq.unequip_on(_state, 1, &"armor")
	assert_eq(_state.hp(), 220)


func test_failed_actions_leave_stats_hp_and_inventory_unchanged() -> void:
	_hit(102)
	var plate: String = _add(&"hollow_plate")
	_eq.equip_on(_state, 1, plate)
	var inv_before: Dictionary = _inv.snapshot()
	var eq_before: Dictionary = _eq.snapshot()
	var stats_before: Array = [_state.max_hp(), _state.hp(), _state.final_stats().defense]
	assert_eq(_eq.equip_on(_state, 1, "hero#77").error, EquipmentResult.ERROR_UNKNOWN_ITEM)
	assert_eq(_eq.equip_on(_state, 1, plate).error, EquipmentResult.ERROR_ALREADY_EQUIPPED)
	assert_eq(_eq.unequip_on(_state, 1, &"weapon").error, EquipmentResult.ERROR_SLOT_EMPTY)
	assert_eq(_inv.snapshot(), inv_before)
	assert_eq(_eq.snapshot(), eq_before)
	assert_eq([_state.max_hp(), _state.hp(), _state.final_stats().defense], stats_before)


func test_full_inventory_unequip_leaves_stats_and_hp_unchanged() -> void:
	var small: Inventory = Inventory.create(&"hero", _catalog, 1)
	var eq: Equipment = Equipment.create(small, _catalog)
	var plate: String = small.admit(&"hollow_plate").item_instance_id
	eq.equip_on(_state, 1, plate)
	small.admit(&"bone_charm")
	var hp_before: int = _state.hp()
	var result: EquipmentResult = eq.unequip_on(_state, 1, &"armor")
	assert_eq(result.error, EquipmentResult.ERROR_INVENTORY_FULL)
	assert_eq([_state.max_hp(), _state.hp()], [385, hp_before])
	assert_eq(eq.item_in(&"armor"), plate)


func test_dead_actor_is_not_revived_and_nothing_changes() -> void:
	var plate: String = _add(&"hollow_plate")
	_hit(10000)
	assert_eq(_state.hp(), 0)
	var inv_before: Dictionary = _inv.snapshot()
	var result: EquipmentResult = _eq.equip_on(_state, 1, plate)
	assert_false(result.ok)
	assert_eq(result.error, EquipmentResult.ERROR_ACTOR_DEAD)
	assert_eq(_state.hp(), 0)
	assert_eq(_state.max_hp(), 220)
	assert_eq(_inv.snapshot(), inv_before)
	assert_eq(_eq.item_in(&"armor"), "")


func test_stat_rejection_rolls_back_inventory_and_equipment() -> void:
	var plate: String = _add(&"hollow_plate")
	var inv_before: Dictionary = _inv.snapshot()
	var result: EquipmentResult = _eq.equip_on(_state, 0, plate)  # level 0 is invalid for F02
	assert_false(result.ok)
	assert_eq(result.error, EquipmentResult.ERROR_STAT_REJECTED)
	assert_eq(_inv.snapshot(), inv_before)
	assert_eq(_eq.item_in(&"armor"), "")
	assert_eq(_state.max_hp(), 220)


func test_level_up_keeps_equipment_contributions() -> void:
	_eq.equip_on(_state, 1, _add(&"warden_edge"))
	assert_eq(_state.final_stats().attack, 44)
	var change: StatChangeResult = _eq.apply_to(_state, 5)
	assert_true(change.accepted)
	assert_eq(_state.final_stats().attack, floori(52 * 110 / 100.0))
	assert_eq(_state.max_hp(), 300)


func test_host_applies_equipment_at_phase_zero_also_for_damage_that_tick() -> void:
	var host := SimulationHost.new()
	var diag := ValidationResult.new()
	assert_true(host.start(1, diag), diag.summary())
	var warrior: ActorRef = host.register_actor(ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO), diag)
	var grunt: ActorRef = host.register_actor(ActorSpawn.from_fixture(&"grunt", Combatant.Team.ENEMY, Vector2(10, 0)), diag)
	assert_not_null(warrior, diag.summary())
	assert_eq(_eq.equip(_add(&"warden_edge")).ok, true)
	assert_eq(host.queue_stat_change(warrior, 1, _eq.contributions()), &"")
	host.submit_attack(AttackIntent.create(1, warrior, grunt))
	var result: StepResult = host.step()
	# grunt defense from the F03 fixture; attack 44 instead of 18 proves phase-0 ordering
	var unequipped_damage: int = 18 - FixtureStatTables.profile(&"grunt").base.defense
	assert_eq(result.events[0].amount, 44 - FixtureStatTables.profile(&"grunt").base.defense)
	assert_gt(result.events[0].amount, unequipped_damage)
	host.stop()
