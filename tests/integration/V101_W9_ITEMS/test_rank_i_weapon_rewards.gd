extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"

const AREA: StringName = &"area_06"
const CLASS_BY_FAMILY := {&"saber": &"warrior", &"hammer": &"warrior", &"claws": &"brawler",
	&"knuckle_dusters": &"brawler", &"crossbow": &"archer", &"bow": &"archer", &"dual_blades": &"assassin", &"rod": &"wizard", &"spellbook": &"wizard", &"curved_sword": &"assassin"}
const STARTER_BY_CLASS := {&"warrior": [&"item_1", &"sword"], &"archer": [&"item_2", &"slingshot"],
	&"brawler": [&"item_4", &"gloves"], &"assassin": [&"item_5", &"dagger"], &"wizard": [&"item_3", &"wand"]}
const CHEST: String = "first_clear_area_06"


func test_new_weapons_match_existing_tier_budget_and_register_their_art() -> void:
	var diag := ValidationResult.new()
	var kit := V101W2PlaytestPolicy.create_reward_kit(diag, true)
	assert_not_null(kit, diag.summary())
	if kit == null:
		return
	var catalog := kit.catalog(diag)
	for family: StringName in CLASS_BY_FAMILY.keys():
		var profession: StringName = CLASS_BY_FAMILY[family]
		var variant_ids: Array[StringName] = [
			V101CinderEquipmentContent.template_id(family),
			V101AbbeyEquipmentContent.template_id(family),
			V101RustEquipmentContent.template_id(family, false, 2),
			V101RustEquipmentContent.template_id(family, false, 3),
		]
		assert_eq(V101W2TrialWeaponDefinitions.schema2_template_id(family), &"")
		for index: int in variant_ids.size():
			var item: V101ItemTemplate = catalog.get(variant_ids[index])
			assert_not_null(item)
			if item == null:
				continue
			var tier := 3 if index == 3 else 2
			var level := 55 if tier == 3 else 30
			var visual := StringName("weapon_%s_t%d_%s" % [profession, tier, family])
			assert_eq(item.weapon_family_id, family)
			assert_eq(item.visual_key, visual)
			assert_eq(item.icon_key, visual)
			assert_eq(item.allowed_quality_ids, [&"bronze", &"silver", &"gold"])
			assert_false(item.is_eligible(&"base", &"base", 30))
			assert_false(item.is_eligible(&"warrior" if profession == &"wizard" else &"wizard", &"rank_1", level))
			assert_false(item.is_eligible(profession, &"rank_1", level - 1))
			assert_true(item.is_eligible(profession, &"rank_1", level))
			assert_eq(item.main_roll_rules[0].stat_id, StatRegistry.MAGIC_ATK if profession == &"wizard" else StatRegistry.PHYSICAL_ATK)
			assert_eq(item.main_roll_rules[0].minimum, 80 if tier == 3 else 44)
			assert_eq(item.main_roll_rules[0].maximum, 88 if tier == 3 else 48)
	assert_false(V101ItemTemplate.is_weapon_family_eligible(&"unknown_bow", &"archer", &"rank_1"))


func test_first_clear_awards_new_weapon_then_swaps_stashes_and_cold_loads(
		family: StringName = use_parameters(CLASS_BY_FAMILY.keys())) -> void:
	if not _guard():
		return
	var diag := ValidationResult.new()
	var kit := V101W2PlaytestPolicy.create_reward_kit(diag, true)
	assert_not_null(kit, diag.summary())
	if kit == null:
		return
	var pool := V101W2EquipmentRewards.create_rust_policy(kit.catalog(diag), diag, 3)
	assert_not_null(pool, diag.summary())
	if pool == null:
		return
	var seed := _chest_seed(pool, family)
	assert_gte(seed, 0)
	if seed < 0:
		return
	var starter: StringName = STARTER_BY_CLASS[CLASS_BY_FAMILY[family]][0]
	var starter_family: StringName = STARTER_BY_CLASS[CLASS_BY_FAMILY[family]][1]
	var game := _ranked_fixture(seed, starter, family)
	assert_true(game.select_area(AREA).accepted)
	_start(game)
	assert_true(_win_until(game, func() -> bool:
		return bool(_row(game)["world_progress"]["areas"][String(AREA)]["cleared"]), 1200))
	assert_true(game.return_to_menu().accepted)
	game = _ranked_reopen(game)
	assert_true(_open_first_clear(game).accepted, game.last_message)
	var weapon_id: StringName = game._v101.inventory_ids().back()
	var offered := game._v101.item(weapon_id)
	assert_eq(offered.template_id(), V101RustEquipmentContent.template_id(family, false, 3))
	assert_eq(offered.quality_id(), &"silver")
	assert_false(_open_first_clear(game).accepted)

	var branches: Array = V101SkillCatalog.TREES[CLASS_BY_FAMILY[family]]["branches"]
	var expected: Array = []
	for index: int in 2:
		var skill: StringName = branches[index][2][0]
		expected.append(skill)
		for operation: StringName in [&"learn", &"set_slot"]:
			var scope := {"character_id": game._v101.selected_id(), "profile_revision": game._v101.revision()}
			var result := game.skill_command(operation, skill, -1 if operation == &"learn" else index, scope)
			assert_true(result.accepted, str(result))
	var equipped_slots := func(current: MvpGame) -> Array:
		return current.get_read_model()["class_slots"].map(func(row: Dictionary) -> StringName: return row["skill_id"])
	var revision := game._v101.revision()
	_block_saves()
	var refused := game.equip(String(weapon_id), revision)
	_unblock_saves()
	assert_false(refused.accepted)
	assert_eq(game._v101.weapon_family(), starter_family)
	assert_eq(game._v101.revision(), revision)
	assert_has(game._v101.inventory_ids(), weapon_id)
	assert_true(game.equip(String(weapon_id), revision).accepted, game.last_message)
	assert_false(game.equip(String(starter), revision).accepted)

	game = _ranked_reopen(game)
	assert_eq(game._v101.weapon_family(), family)
	assert_true(game._v101.can_start_conquest())
	_start(game)
	assert_eq(game.session.host().equipped_weapon_active_status(game._player).get("family"), family)
	assert_eq(equipped_slots.call(game), expected)
	var swap := game.live_weapon_swap_view(starter)
	assert_false(swap.is_empty())
	assert_true(game.request_live_weapon_swap(swap).accepted)
	for tick: int in 80:
		if game._v101.weapon_family() == starter_family:
			break
		game.step()
	assert_eq(game._v101.weapon_family(), starter_family)
	assert_eq(equipped_slots.call(game), expected)
	assert_true(game.return_to_menu().accepted)
	assert_true(game.transfer_stash(weapon_id, true, game._v101.revision()).accepted)

	game = _ranked_reopen(game)
	assert_eq(_row(game)["skill_loadout"].map(func(id: String) -> StringName: return StringName(id)), expected)
	assert_has(game._v101.stash_ids(), weapon_id)
	assert_eq(game._v101.weapon_family(), starter_family)
	var restored := game._v101.item(weapon_id)
	assert_eq(restored.template_id(), offered.template_id())
	assert_eq(restored.main_stats()[0].value, offered.main_stats()[0].value)
	assert_eq(restored.affixes()[0].value, offered.affixes()[0].value)
	assert_true(game.transfer_stash(weapon_id, false, game._v101.revision()).accepted)
	assert_true(game.equip(String(weapon_id), game._v101.revision()).accepted)


func _chest_seed(pool: V101W2EquipmentRewards.Policy, family: StringName) -> int:
	for seed: int in 300:
		var offer := pool.offer_of_quality(&"silver", "void_rebirth|chest|1|%d|%s" % [seed, CHEST], CLASS_BY_FAMILY[family])
		if offer.family_id == family:
			return seed
	return -1


func _ranked_fixture(seed: int, starter: StringName, family: StringName) -> MvpGame:
	var game := _boot(30)
	if starter != &"item_1":
		assert_true(game.equip(String(starter), game._v101.revision()).accepted)
	var profile := game._v101.snapshot()
	var row: Dictionary = profile["characters"]["char_1"]
	_area_01_cleared(row)
	row["level"] = 55
	row["run_seed"] = seed
	row["class_id"] = String(CLASS_BY_FAMILY[family])
	row["rank_id"] = "rank_1"
	row["attempt_counter"] = 32
	row["first_loot_state"] = V101ProfileSaveCodec.FIRST_LOOT_CONSUMED
	row["earned_attribute_points"] = AttributeAllocation.earned_for(55, AttributeAllocation.RANK_1)
	row["unspent_attribute_points"] = row["earned_attribute_points"]
	row["skill_points"] = 27
	var world: Dictionary = row["world_progress"]
	for id: String in ["area_02", "area_03", "area_04", "area_05"]:
		world["areas"][id] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	world["areas"][String(AREA)] = {"next_wave": 21, "cleared": false, "boss_clears": 0}
	world["area_unlocks"] = ["area_01", "area_02", "area_03", "area_04", "area_05", String(AREA)]
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(profile))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	return _ranked_reopen(game)


func _ranked_reopen(game: MvpGame) -> MvpGame:
	_close(game)
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(diag)
	assert_not_null(runtime, diag.summary())
	var reopened := MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(reopened)
	assert_true(reopened.host_loop())
	var opened := reopened.initialize()
	assert_true(opened.has_profile(), opened.diagnostics.summary())
	reopened.clock().set_process(false)
	return reopened


func _open_first_clear(game: MvpGame) -> Dictionary:
	return game.bounty_command(&"open_chest", CHEST, game._v101.selected_id(), game._v101.revision())


func test_profession_tickets_cover_each_weight_and_preserve_nonweapon_rolls() -> void:
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	var invalid := ValidationResult.new()
	assert_null(V101W2EquipmentRewards.create_policy([], catalog, invalid))
	assert_false(invalid.is_valid())
	var single := V101W2EquipmentRewards.create_policy(
		[V101W2EquipmentRewards.FamilyWeight.create(&"sword", 1)], catalog, diag)
	assert_eq(single.profession_weight(&"wizard"), 0)
	assert_eq(single.family_ticket("fallback", &"wizard"), 1)
	assert_eq(single.family_ticket("single", &"warrior"), 1)
	for index: int in range(2, 9):
		var area := StringName("area_%02d" % index)
		var policy := V101W2EquipmentRewards.create_policy(V101W2TrialRewardContent.family_weights(),
			catalog, diag, V101W2WearableContent.slot_weights()) if index < 4 else (
			V101W2EquipmentRewards.create_frontier_policy(area, catalog, diag, 3 if index >= 6 else 2))
		assert_true(diag.is_valid(), diag.summary())
		if policy == null:
			return
		for profession: StringName in STARTER_BY_CLASS:
			var n := 0
			assert_eq(policy.full_ticket(profession, 0), -1)
			for ticket: int in range(1, policy._total + 1):
				var family := LootRoller.id_for_weight_roll(policy._families, policy._weights, ticket)
				if V101ItemTemplate.FAMILY_CLASSES[family] == profession:
					n += 1
					assert_eq(policy.full_ticket(profession, n), ticket)
			assert_eq(policy.profession_weight(profession), n)
			assert_eq(policy.full_ticket(profession, n + 1), -1)
		for seed: int in 32:
			var prefix := "loot|%s|%d" % [area, seed]
			var plain := policy.offer_of_quality(&"silver", prefix)
			var smart := policy.offer_of_quality(&"silver", prefix, &"wizard")
			assert_eq([smart.slot_ticket, smart.slot_id, smart.quality_id],
				[plain.slot_ticket, plain.slot_id, plain.quality_id])
			if plain.slot_id != &"weapon":
				assert_eq(smart.template_id, plain.template_id)
				assert_eq(_roll_values(smart.main), _roll_values(plain.main))
				assert_eq(_roll_values(smart.affixes), _roll_values(plain.affixes))


func _roll_values(rolls: Array[ItemRolledValue]) -> Array:
	return rolls.map(func(v: ItemRolledValue) -> Array: return [v.affix_id, v.stat_id, v.kind, v.value])
