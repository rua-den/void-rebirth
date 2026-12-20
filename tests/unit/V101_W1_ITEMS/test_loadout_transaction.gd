extends GutTest
## W1.03c: actual staged item -> complete source rows -> shared HP commit.
## Synthetic pilot only; no persistence, live facade or art.

func _template(id: StringName, family: StringName, stat: StringName) -> V101ItemTemplate:
	var t := V101ItemTemplate.new()
	t.template_id = id
	t.slot_id = &"weapon"
	t.weapon_family_id = family
	t.class_eligibility = [&"base"]
	t.allowed_quality_ids = [&"bronze"]
	t.affix_pool_id = &"fixture_pool"
	t.main_roll_rules = [ItemRollRule.create(&"bronze", &"", stat, &"flat", 20, 20)]
	t.affix_rules = [ItemRollRule.create(&"bronze", &"fixture_hp", &"max_hp", &"flat", 2, 2)]
	return t


## P0-WP12: restore trusts its detached catalog (create skips re-validation), so an invalid template
## must still be rejected there, whether or not any item uses it.
func test_restore_rejects_an_invalid_template_even_when_an_item_uses_it() -> void:
	var good := _template(&"fixture_sword", &"sword", &"physical_atk")
	var stash: Array[StringName] = []
	var ok_diag := ValidationResult.new()
	var ok := V101ProfileItems.restore({good.template_id: good}, {},
		{&"char_1": {"inventory": [], "equipment": {}}}, stash, 1, ok_diag)
	assert_not_null(ok, ok_diag.summary())
	var bad := _template(&"fixture_sword", &"sword", &"physical_atk")
	bad.allowed_quality_ids = []
	var diag := ValidationResult.new()
	var rejected := V101ProfileItems.restore({bad.template_id: bad}, {},
		{&"char_1": {"inventory": [], "equipment": {}}}, stash, 1, diag)
	assert_null(rejected)
	assert_false(diag.is_valid())
	# An item instance built against the invalid template is rejected by create() itself.
	var item_diag := ValidationResult.new()
	var main: Array[ItemRolledValue] = [ItemRolledValue.create(&"", &"physical_atk", &"flat", 20)]
	var affixes: Array[ItemRolledValue] = [ItemRolledValue.create(&"fixture_hp", &"max_hp", &"flat", 2)]
	assert_null(V101ItemInstance.create(&"item_1", bad, &"bronze", bad.roll_schema_version, main, affixes, item_diag))


func _owner() -> V101ProfileItems:
	var sword := _template(&"fixture_sword", &"sword", &"physical_atk")
	var wand := _template(&"fixture_wand", &"wand", &"magic_atk")
	var diag := ValidationResult.new()
	var stash: Array[StringName] = []
	var items := V101ProfileItems.restore({sword.template_id: sword, wand.template_id: wand},
		{}, {&"char_1": {"inventory": [], "equipment": {}}}, stash, 1, diag)
	var affix: Array[ItemRolledValue] = [ItemRolledValue.create(&"fixture_hp", &"max_hp", &"flat", 2)]
	var main: Array[ItemRolledValue] = [ItemRolledValue.create(&"", &"physical_atk", &"flat", 20)]
	items = items.stage_admit(&"char_1", sword.template_id, &"bronze", main, affix, diag)
	main = [ItemRolledValue.create(&"", &"magic_atk", &"flat", 20)]
	items = items.stage_admit(&"char_1", wand.template_id, &"bronze", main, affix, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(items)
	return items


func _context() -> V101LoadoutContext:
	var ctx := V101LoadoutContext.new()
	ctx.character_id = &"char_1"
	ctx.actor_ref = ActorRef.create(1, 1)
	ctx.level = 2
	ctx.allocation = AttributeAllocation.new()
	assert_true(ctx.allocation.grant_levels(1, 2, &"base"))
	assert_true(ctx.allocation.allocate(&"vit", 3))
	assert_true(ctx.allocation.allocate(&"str", 2))
	ctx.class_rules = [AttributeScalingRule.create(&"vit", &"max_hp", &"flat", 2)]
	ctx.family_rules = {
		&"sword": [AttributeScalingRule.create(&"str", &"physical_atk", &"flat", 2)],
		&"wand": [],
	}
	ctx.family_passives = {
		&"sword": [TypedStatContribution.create(&"fixture_sword_passive", &"physical_atk", &"flat", 5)],
		&"wand": [TypedStatContribution.create(&"fixture_wand_passive", &"magic_atk", &"flat", 5)],
	}
	return ctx


func _profile() -> ClassStatProfile:
	var base := StatBlock.create(100, 100, 32)
	base.magic_atk = 80
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	return ClassStatProfile.create(&"fixture", &"w1", base, StatBlock.new())


func _spawn(items: V101ProfileItems, ctx: V101LoadoutContext) -> ActorCombatState:
	var diag := ValidationResult.new()
	var rows := V101LoadoutTransaction.resolve(items, ctx, diag)
	var state := ActorCombatState.create_v101(ctx.actor_ref, _profile(), ctx.level, rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(state)
	return state


func _hurt(state: ActorCombatState, amount: int) -> void:
	var snapshot := state.final_stats()
	snapshot.physical_atk = amount + 32
	var hit := state.apply_damage(DamageRequest.create_v101(ActorRef.create(1, 9), state.actor(),
		snapshot, DamageRequest.PHYSICAL, 10000))
	assert_eq(hit.applied, mini(amount, hit.hp_before))


func test_equip_swap_unequip_replaces_family_and_preserves_missing_hp() -> void:
	var items := _owner()
	var ctx := _context()
	var state := _spawn(items, ctx)
	_hurt(state, 40)
	assert_eq([state.max_hp(), state.hp()], [106, 66])
	var diag := ValidationResult.new()
	var sword := V101LoadoutTransaction.equip(items, state, ctx, &"item_1", true, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(sword)
	assert_eq(items.equipment(ctx.character_id).size(), 0)
	assert_eq(sword.weapon_family(ctx.character_id), &"sword")
	assert_eq([state.max_hp(), state.hp()], [108, 68])
	assert_eq([state.final_stats().physical_atk, state.final_stats().magic_atk], [129, 80])
	var wand := V101LoadoutTransaction.equip(sword, state, ctx, &"item_2", true, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(wand)
	assert_eq(wand.weapon_family(ctx.character_id), &"wand")
	assert_eq([state.max_hp(), state.hp()], [108, 68])
	assert_eq([state.final_stats().physical_atk, state.final_stats().magic_atk], [100, 105])
	assert_eq(wand.inventory(ctx.character_id), [&"item_1"] as Array[StringName])
	var bare := V101LoadoutTransaction.unequip(wand, state, ctx, &"weapon", true, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(bare)
	assert_eq(bare.weapon_family(ctx.character_id), &"")
	assert_eq([state.max_hp(), state.hp()], [106, 66])
	assert_eq([state.final_stats().physical_atk, state.final_stats().magic_atk], [100, 80])


func test_missing_or_invalid_passive_rolls_back_staged_swap() -> void:
	var items := _owner()
	var ctx := _context()
	var state := _spawn(items, ctx)
	var diag := ValidationResult.new()
	items = V101LoadoutTransaction.equip(items, state, ctx, &"item_1", true, diag)
	assert_not_null(items)
	var before := state.final_stats()
	ctx.family_passives.erase(&"wand")
	diag = ValidationResult.new()
	assert_null(V101LoadoutTransaction.equip(items, state, ctx, &"item_2", true, diag))
	assert_false(diag.is_valid())
	ctx.family_passives[&"wand"] = [TypedStatContribution.create(&"bad", &"unknown_stat", &"flat", 1)]
	diag = ValidationResult.new()
	assert_null(V101LoadoutTransaction.equip(items, state, ctx, &"item_2", true, diag))
	assert_true(diag.has_code(StatRegistry.CODE_UNKNOWN_STAT))
	assert_eq(items.weapon_family(ctx.character_id), &"sword")
	assert_eq(items.inventory(ctx.character_id), [&"item_2"] as Array[StringName])
	assert_true(state.final_stats().equals(before))
	assert_eq(state.hp(), 108)


func test_unsafe_stale_or_wrong_level_scope_is_rejected_unchanged() -> void:
	var items := _owner()
	var ctx := _context()
	var state := _spawn(items, ctx)
	var diag := ValidationResult.new()
	assert_null(V101LoadoutTransaction.equip(items, state, ctx, &"item_1", false, diag))
	assert_true(diag.has_code(V101ProfileItems.CODE_BOUNDARY))
	ctx.actor_ref = ActorRef.create(2, 1)
	diag = ValidationResult.new()
	assert_null(V101LoadoutTransaction.equip(items, state, ctx, &"item_1", true, diag))
	assert_true(diag.has_code(V101LoadoutTransaction.CODE_SCOPE))
	ctx.actor_ref = state.actor()
	ctx.level = 3
	diag = ValidationResult.new()
	assert_null(V101LoadoutTransaction.equip(items, state, ctx, &"item_1", true, diag))
	assert_true(diag.has_code(V101LoadoutTransaction.CODE_SCOPE))
	assert_eq(items.equipment(ctx.character_id).size(), 0)
	assert_eq([state.level(), state.hp(), state.max_hp()], [2, 106, 106])


func test_dead_or_legacy_actor_cannot_publish_staged_ownership() -> void:
	var items := _owner()
	var ctx := _context()
	var state := _spawn(items, ctx)
	_hurt(state, 1000)
	var diag := ValidationResult.new()
	assert_null(V101LoadoutTransaction.equip(items, state, ctx, &"item_1", true, diag))
	assert_true(diag.has_code(ActorCombatState.CODE_ACTOR_DEAD))
	assert_eq(state.hp(), 0)
	assert_eq(items.equipment(ctx.character_id).size(), 0)
	var legacy_rows: Array[StatContribution] = []
	diag = ValidationResult.new()
	var legacy := ActorCombatState.create(ctx.actor_ref, _profile(), ctx.level, legacy_rows, diag)
	assert_not_null(legacy)
	assert_null(V101LoadoutTransaction.equip(items, legacy, ctx, &"item_1", true, diag))
	assert_true(diag.has_code(ActorCombatState.CODE_STAT_CONTRACT_MISMATCH))
	assert_eq(legacy.hp(), 100)


func test_replayed_equip_and_invalid_allocation_leave_state_unchanged() -> void:
	var items := _owner()
	var ctx := _context()
	var state := _spawn(items, ctx)
	var diag := ValidationResult.new()
	items = V101LoadoutTransaction.equip(items, state, ctx, &"item_1", true, diag)
	assert_not_null(items)
	diag = ValidationResult.new()
	assert_null(V101LoadoutTransaction.equip(items, state, ctx, &"item_1", true, diag))
	assert_false(diag.is_valid())
	ctx.allocation = AttributeAllocation.new()
	diag = ValidationResult.new()
	assert_null(V101LoadoutTransaction.unequip(items, state, ctx, &"weapon", true, diag))
	assert_true(diag.has_code(V101LoadoutTransaction.CODE_SCOPE))
	assert_eq(items.weapon_family(ctx.character_id), &"sword")
	assert_eq([state.max_hp(), state.hp(), state.final_stats().physical_atk], [108, 108, 129])


const CHECKPOINT_DIR := "user://saves_v101/test_loadout_transaction/"


func _clear_checkpoint() -> void:
	DirAccess.make_dir_recursive_absolute(CHECKPOINT_DIR)
	for file: String in DirAccess.get_files_at(CHECKPOINT_DIR):
		DirAccess.remove_absolute(CHECKPOINT_DIR + file)


func _checkpoint_profile(items: V101ProfileItems, context: V101LoadoutContext) -> Dictionary:
	var p := V101ProfileSaveCodec.new_profile()
	var char_id := String(context.character_id)
	var rec := V101ProfileSaveCodec.new_character(char_id, 77)
	rec["level"] = context.level
	rec["earned_attribute_points"] = context.allocation.earned()
	rec["unspent_attribute_points"] = context.allocation.unspent()
	for key: StringName in AttributeAllocation.IDS:
		rec["attribute_allocations"][String(key)] = context.allocation.points(key)
	p["next_character_counter"] = 2
	p["last_character_id"] = char_id
	p["characters"][char_id] = rec
	p.merge(V101ItemWireCodec.encode_item_fields(items, ValidationResult.new()), true)
	rec.merge(V101ItemWireCodec.encode_location(items, context.character_id), true)
	return p


func _checkpoint_store() -> ProfileSaveStore:
	var sword := _template(&"fixture_sword", &"sword", &"physical_atk")
	var wand := _template(&"fixture_wand", &"wand", &"magic_atk")
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101({sword.template_id: sword, wand.template_id: wand}, diag, CHECKPOINT_DIR)
	assert_true(diag.is_valid(), diag.summary())
	return store


func test_checkpoint_rejection_preserves_exact_hp_floor_and_ownership() -> void:
	_clear_checkpoint()
	var items := _owner()
	var ctx := _context()
	var state := _spawn(items, ctx)
	var diag := ValidationResult.new()
	items = V101LoadoutTransaction.equip(items, state, ctx, &"item_1", true, diag)
	_hurt(state, 107)
	assert_eq([state.hp(), state.max_hp()], [1, 108])
	var p := _checkpoint_profile(items, ctx)
	var store := _checkpoint_store()
	assert_true(store.save_snapshot(SaveSnapshot.create(p)).succeeded())
	var before_stats := state.final_stats()
	for phase: String in ["after_temp_write", "after_temp_verify", "after_primary_to_backup"]:
		store.fault_hook = func(at: String) -> bool: return at == phase
		diag = ValidationResult.new()
		var rejected := V101LoadoutTransaction.checkpoint_command(items, p, 1, 1, state, ctx, &"unequip", &"weapon", true, store, diag)
		assert_true(rejected.is_empty(), phase)
		assert_false(diag.is_valid())
		assert_eq([state.hp(), state.max_hp()], [1, 108], phase)
		assert_true(state.final_stats().equals(before_stats))
		assert_eq(items.weapon_family(ctx.character_id), &"sword")
		assert_eq(_checkpoint_store().load_snapshot().snapshot.duplicate_data(), p)
		# Restore a primary for the next pre-promotion fault scenario.
		store.fault_hook = Callable()
		assert_true(store.save_snapshot(SaveSnapshot.create(p)).succeeded())
	store.fault_hook = Callable()
	diag = ValidationResult.new()
	var accepted := V101LoadoutTransaction.checkpoint_command(items, p, 1, 1, state, ctx, &"unequip", &"weapon", true, store, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(accepted.is_empty())
	assert_eq(accepted["revision"], 2)
	assert_eq([state.hp(), state.max_hp()], [1, 106])
	assert_eq(_checkpoint_store().load_snapshot().snapshot.duplicate_data(), accepted["profile"])
	_clear_checkpoint()


func test_checkpoint_scope_swap_and_stash_transfer() -> void:
	_clear_checkpoint()
	var items := _owner()
	var ctx := _context()
	var state := _spawn(items, ctx)
	var p := _checkpoint_profile(items, ctx)
	var store := _checkpoint_store()
	assert_true(store.save_snapshot(SaveSnapshot.create(p)).succeeded())
	var diag := ValidationResult.new()
	assert_true(V101LoadoutTransaction.checkpoint_command(items, p, 2, 1, state, ctx, &"equip", &"item_1", true, store, diag).is_empty())
	var wrong := p.duplicate(true)
	wrong["last_character_id"] = ""
	diag = ValidationResult.new()
	assert_true(V101LoadoutTransaction.checkpoint_command(items, wrong, 1, 1, state, ctx, &"equip", &"item_1", true, store, diag).is_empty())
	diag = ValidationResult.new()
	assert_true(V101LoadoutTransaction.checkpoint_command(items, p, 1, 1, state, ctx, &"equip", &"item_1", false, store, diag).is_empty())
	assert_eq([state.hp(), state.max_hp()], [106, 106])
	diag = ValidationResult.new()
	var equip := V101LoadoutTransaction.checkpoint_command(items, p, 1, 1, state, ctx, &"equip", &"item_1", true, store, diag)
	assert_true(diag.is_valid(), diag.summary())
	diag = ValidationResult.new()
	assert_true(V101LoadoutTransaction.checkpoint_command(items, equip["profile"], 2, 2, state, ctx, &"equip", &"item_2", true, store, diag).is_empty(), "Stale owner")
	diag = ValidationResult.new()
	var swap := V101LoadoutTransaction.checkpoint_command(equip["items"], equip["profile"], 2, 2, state, ctx, &"equip", &"item_2", true, store, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq([state.final_stats().physical_atk, state.final_stats().magic_atk], [100, 105])
	diag = ValidationResult.new()
	var deposit := V101LoadoutTransaction.checkpoint_command(swap["items"], swap["profile"], 3, 3, state, ctx, &"deposit", &"item_1", true, store, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(deposit["profile"]["shared_stash"], ["item_1"])
	assert_eq(_checkpoint_store().load_snapshot().snapshot.duplicate_data(), deposit["profile"])
	_clear_checkpoint()
