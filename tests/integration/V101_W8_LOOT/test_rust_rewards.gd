extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"

const Rewards = preload("res://game/domain/rewards/loot/v101_w2_equipment_rewards.gd")
const Rust = preload("res://game/content/items/v101_rust_equipment_content.gd")
const AREA := &"area_06"
const CHEST := "first_clear_area_06"
const MARKER := "ms.first_clear_item.area_06"
const PRIOR_ATTEMPTS := 32


func test_rust_two_tier_offense_pools_and_rank_gates() -> void:
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	for tier: int in [2, 3]:
		var policy := Rewards.create_rust_policy(catalog, diag, tier)
		assert_true(diag.is_valid(), diag.summary())
		var tickets := {}
		var families := {}
		for seed: int in 1800:
			var offer := policy.offer_of_quality(Rewards.SILVER, "w8_%d_slot_%d" % [tier, seed])
			if not offer.dropped():
				fail_test("Missing Silver offer.")
				return
			tickets[offer.slot_ticket] = offer.slot_id
			if offer.slot_id == &"weapon":
				families[offer.family_id] = true
			var item: V101ItemTemplate = catalog[offer.template_id]
			if item.tier != tier or item.slot_id != offer.slot_id or Rust.display_name(offer.template_id).is_empty():
				fail_test("Incorrect Rust tier or slot.")
				return
		var observed := {}
		for slot: StringName in tickets.values():
			observed[slot] = int(observed.get(slot, 0)) + 1
		assert_eq(tickets.size(), 139)
		assert_eq(observed, {&"weapon": 60, &"helmet": 10, &"chest": 12, &"pants": 10,
			&"gloves": 10, &"boots": 10, &"necklace": 9, &"ring": 18})
		assert_eq(families.size(), V101ItemTemplate.weapon_families().size())
		for family: StringName in V101ItemTemplate.weapon_families():
			var item: V101ItemTemplate = catalog[Rust.template_id(family, false, tier)]
			var class_id: StringName = V101ItemTemplate.FAMILY_CLASSES[family]
			assert_false(item.is_eligible(&"base", &"base", 30))
			assert_false(item.is_eligible(class_id, &"rank_1", 29 if tier == 2 else 54))
			assert_true(item.is_eligible(class_id, &"rank_1", 30 if tier == 2 else 55))
			assert_false(item.is_eligible(&"wizard" if class_id != &"wizard" else &"warrior", &"rank_1", 55))
			var stat := StatRegistry.MAGIC_ATK if class_id == &"wizard" else StatRegistry.PHYSICAL_ATK
			assert_eq(_span(item, Rewards.BRONZE, stat), Vector2i(44, 48) if tier == 2 else Vector2i(80, 88))
		var ring: V101ItemTemplate = catalog[Rust.template_id(&"ring", true, tier)]
		assert_eq(_span(ring, Rewards.BRONZE, StatRegistry.PHYSICAL_ATK), Vector2i(9, 11) if tier == 2 else Vector2i(16, 20))
		assert_eq(_span(ring, Rewards.BRONZE, StatRegistry.MAGIC_ATK), Vector2i(5, 7) if tier == 2 else Vector2i(8, 12))
		assert_eq(Rust.display_name(ring.template_id), "Ironheart Ring" if tier == 2 else "Forgeheart Ring")
		assert_false(ring.is_eligible(&"wizard", &"rank_1", 29 if tier == 2 else 54))
		assert_true(ring.is_eligible(&"wizard", &"rank_1", 30 if tier == 2 else 55))
		assert_eq(Rewards.drop_chance_bps(Rewards.SMALL, true), 300)
		assert_eq(Rewards.drop_chance_bps(Rewards.LARGE, true), 600)
	# Same entitlement and ticket lanes, different tier-specific templates only.
	var claim := RewardEntitlementKey.create(&"char_1", 33, &"w21c0boss")
	var two := Rewards.create_rust_policy(catalog, diag, 2).roll(Rewards.BOSS, 11, claim, false)
	var three := Rewards.create_rust_policy(catalog, diag, 3).roll(Rewards.BOSS, 11, claim, false)
	assert_true(two.dropped())
	assert_true(three.dropped())
	assert_eq([two.gate_ticket, two.quality_ticket, two.family_ticket, two.slot_ticket],
		[three.gate_ticket, three.quality_ticket, three.family_ticket, three.slot_ticket])
	assert_ne(two.template_id, three.template_id)
	var invalid := ValidationResult.new()
	assert_null(Rewards.create_frontier_policy(&"area_05", catalog, invalid, 3))
	assert_false(invalid.is_valid())


func test_tier_three_collects_before_equip_and_every_existing_career_can_equip() -> void:
	if not _guard():
		return
	var game := _boot(30)
	var profile := game._v101.snapshot()
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	var owner := V101ItemWireCodec.decode(profile, catalog, diag)
	var policy := Rewards.create_rust_policy(catalog, diag, 3)
	assert_not_null(owner, diag.summary())
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var offer := _offer_for(policy, Rust.template_id(family, false, 3))
		assert_not_null(offer)
		if offer == null:
			return
		var stocked := owner.stage_admit(&"char_1", offer.template_id, offer.quality_id, offer.main, offer.affixes, diag)
		assert_not_null(stocked, diag.summary())
		var id: StringName = stocked.inventory(&"char_1").back()
		var class_id: StringName = V101ItemTemplate.FAMILY_CLASSES[family]
		var blocked := ValidationResult.new()
		assert_null(stocked.stage_equip(&"char_1", id, class_id, &"rank_1", 54, true, blocked))
		assert_false(blocked.is_valid())
		assert_has(stocked.inventory(&"char_1"), id)
		var wrong := ValidationResult.new()
		var wrong_class := &"wizard" if class_id != &"wizard" else &"warrior"
		assert_null(stocked.stage_equip(&"char_1", id, wrong_class, &"rank_1", 55, true, wrong))
		assert_false(wrong.is_valid())
		var fitted := stocked.stage_equip(&"char_1", id, class_id, &"rank_1", 55, true, diag)
		assert_not_null(fitted, diag.summary())
		assert_eq(fitted.equipment(&"char_1").get(&"weapon"), id)
		assert_has(stocked.inventory(&"char_1"), id, "Rejected/staged equip must not mutate the source.")
	var equipped := owner
	for slot: StringName in V101ItemTemplate.SLOT_ORDER:
		var key := &"sword" if slot == &"weapon" else slot
		var offer := _offer_for(policy, Rust.template_id(key, slot != &"weapon", 3))
		assert_not_null(offer)
		if offer == null:
			return
		equipped = equipped.stage_admit(&"char_1", offer.template_id, offer.quality_id, offer.main, offer.affixes, diag)
		assert_not_null(equipped, diag.summary())
		var id: StringName = equipped.inventory(&"char_1").back()
		equipped = equipped.stage_equip(&"char_1", id, &"warrior", &"rank_1", 55, true, diag)
		assert_not_null(equipped, diag.summary())
		assert_eq(equipped.equipment(&"char_1").get(slot), id)
	assert_eq(equipped.equipment(&"char_1").size(), 8)


func test_real_wave_nine_to_ten_changes_paid_equipment_tier_once() -> void:
	if not _guard():
		return
	var seed := _seed_for_drops([9, 10])
	assert_gte(seed, 0)
	if seed < 0:
		return
	var game := _rust_frontier(seed, 50, 9)
	assert_true(game.select_area(AREA).accepted)
	_start(game)
	assert_eq(game.director.run.wave, 9)
	assert_eq(game.director.run.attempt_id, PRIOR_ATTEMPTS + 1)
	assert_true(_win_until(game, func() -> bool: return game.director.run.wave >= 11, 6000))
	var counts := {9: 0, 10: 0}
	for receipt: Dictionary in _reward_events():
		var spawn := String(receipt["spawn_id"])
		var wave := 9 if spawn.begins_with("w9c") else 10 if spawn.begins_with("w10c") else 0
		if wave == 0 or receipt.get("loot_status") != LootDelivery.STATUS_ADMITTED:
			continue
		var item := game._v101.item(StringName(receipt["loot_item_instance_id"]))
		assert_not_null(item)
		assert_true(String(item.template_id()).begins_with("w2_rust_t%d_" % (2 if wave == 9 else 3)))
		assert_ne(receipt.get("loot_quality_id"), "gold")
		counts[wave] += 1
	assert_gt(counts[9], 0, "An actual normal Wave 9 drop must be Tier II.")
	assert_gt(counts[10], 0, "An actual normal Wave 10 drop must be Tier III.")
	var content := AreaRunContent.for_area(AREA)
	var bailiffs := content.ordinary_entries(10, 0).filter(func(entry: WaveEntry) -> bool: return entry.profile_id == &"iron_bailiff")
	assert_eq(bailiffs.size(), 1)
	if bailiffs.size() == 1:
		var receipt := _receipt_for(String(bailiffs[0].spawn_id))
		assert_eq(receipt.get("exp"), content.leveling_table.base_exp[&"iron_bailiff"])
		assert_eq(Rewards.group_for_enemy(&"iron_bailiff"), Rewards.LARGE)
	assert_eq(_boss_clears(game), 0)
	assert_eq(_chests(game).count(CHEST), 0)


func test_real_farm_fifteen_uses_tier_three_and_no_repeat_first_clear() -> void:
	if not _guard():
		return
	var seed := _seed_for_drops([15], 1)
	assert_gte(seed, 0)
	if seed < 0:
		return
	var game := _rust_frontier(seed, 55, 21, true)
	assert_true(game.select_area(AREA).accepted)
	_start(game)
	assert_true(game.director.run.farm)
	assert_eq(game.director.run.wave, 15)
	assert_true(_win_until(game, func() -> bool:
		return _reward_events().any(func(event: Dictionary) -> bool: return event.get("loot_status") == LootDelivery.STATUS_ADMITTED), 6000))
	for receipt: Dictionary in _reward_events():
		if receipt.get("loot_status") == LootDelivery.STATUS_ADMITTED:
			assert_true(String(receipt["loot_template_id"]).begins_with("w2_rust_t3_"))
	assert_eq(_boss_clears(game), 1)


func test_ordinary_stationary_turret_earns_exactly_one_large_group_receipt() -> void:
	if not _guard():
		return
	var game := _rust_frontier(15, 55, 14)
	assert_true(game.select_area(AREA).accepted)
	_start(game)
	var content := AreaRunContent.for_area(AREA)
	var turrets := content.ordinary_entries(14, 0).filter(func(entry: WaveEntry) -> bool: return entry.profile_id == &"turret")
	assert_gt(turrets.size(), 0)
	if turrets.is_empty():
		return
	var spawn := String(turrets[0].spawn_id)
	var expected := -1
	for tick: int in 6000:
		for body: CombatantSnapshot in _bodies(game, &"turret"):
			if String(game.session.spawner().spawn_id_of(body.actor.actor)) == spawn:
				expected = int(content.leveling_table.base_exp[&"turret"]) * (1 if body.elite_affix == &"" else EliteAffixes.XP_MULT)
		_kill_enemies(game)
		game.step()
		game.advance_loop(0.0)
		if not _reward_events().filter(func(event: Dictionary) -> bool: return event.get("spawn_id") == spawn).is_empty():
			break
	assert_gt(expected, 0)
	var receipt := _receipt_for(spawn)
	assert_eq(receipt.get("exp"), expected, "Use the observed ordinary/elite status of the actual turret.")
	assert_eq(Rewards.group_for_enemy(&"turret"), Rewards.LARGE)
	assert_eq(_boss_clears(game), 0)


func test_real_gearwright_clear_silver_tier_three_rematch_and_ring_round_trip() -> void:
	if not _guard():
		return
	var game := _rust_frontier(15, 55)
	assert_true(game.select_area(AREA).accepted)
	_start(game)
	assert_true(_win_until(game, func() -> bool: return _boss_clears(game) == 1, 1200))
	_assert_boss_reward(_single_boss_receipt())
	assert_true(game.last_message.contains("First clear: +3000 gold, +600 cogs."), game.last_message)
	assert_eq(int(_row(game)["skill_points"]), int(_row(game)["level"]) - 30 + 3)
	assert_eq(_chests(game).count(CHEST), 1)
	assert_true(game.return_to_menu().accepted)
	game = _ranked_reopen(game)
	assert_eq(_chests(game).count(CHEST), 1)
	assert_true(_open_chest(game, CHEST).accepted, game.last_message)
	var awarded: StringName = game._v101.inventory_ids().back()
	var item := game._v101.item(awarded)
	assert_eq(item.quality_id(), &"silver")
	assert_eq(item.template_id(), Rust.template_id(&"ring", true, 3), "Seed 15 selects Forgeheart Ring.")
	assert_true(game.equip(String(awarded), game._v101.revision()).accepted)
	game = _ranked_reopen(game)
	assert_eq(game._v101.equipped_items().get(&"ring"), awarded)
	assert_true(game.unequip(&"ring", game._v101.revision()).accepted)
	assert_true(game.transfer_stash(awarded, true, game._v101.revision()).accepted)
	game = _ranked_reopen(game)
	assert_has(game._v101.stash_ids(), awarded)
	assert_true(game.transfer_stash(awarded, false, game._v101.revision()).accepted)
	assert_true(game.equip(String(awarded), game._v101.revision()).accepted)
	game = _ranked_reopen(game)
	assert_eq(game._v101.equipped_items().get(&"ring"), awarded)
	assert_eq(game._v101.item(awarded).main_stats()[0].value, item.main_stats()[0].value)
	assert_false(_open_chest(game, CHEST).accepted)
	var before := _row(game)
	assert_true(game.select_area(AREA).accepted)
	_events.clear()
	assert_true(game.start_boss_rematch(game._v101.revision()).accepted)
	assert_true(_win_until(game, func() -> bool: return _boss_clears(game) == 2, 1200))
	var repeat := _single_boss_receipt()
	_assert_boss_reward(repeat)
	var wallet: Dictionary = repeat.get("wallet_credit", {}).duplicate()
	for event: Dictionary in _events:
		if event.get("type") == "milestone_unlocked":
			for coin: String in ["gold", "cogs"]:
				wallet[coin] = int(wallet.get(coin, 0)) + int(event["reward"][coin])
	var after := _row(game)
	for coin: String in ["gold", "cogs"]:
		assert_eq(int(after["wallet"][coin]) - int(before["wallet"][coin]), int(wallet.get(coin, -1)))
	assert_eq(int(after["skill_points"]), int(before["skill_points"]) + int(after["level"]) - int(before["level"]))
	assert_eq(_milestones(game).count(MARKER), 1)
	assert_eq(_chests(game).count(CHEST), 0)


func test_full_pack_and_queue_preserve_rust_owed_and_lv50_can_stash_not_equip() -> void:
	if not _guard():
		return
	var game := _rust_frontier(15, 50)
	var candidate := game._v101.snapshot()
	var row: Dictionary = candidate["characters"]["char_1"]
	while row["inventory"].size() < V101ProfileItems.PACK_CAPACITY:
		var id := "item_%d" % int(candidate["next_item_counter"])
		var copy: Dictionary = candidate["item_instances"]["item_2"].duplicate(true)
		copy["instance_id"] = id
		candidate["item_instances"][id] = copy
		row["inventory"].append(id)
		candidate["next_item_counter"] = int(candidate["next_item_counter"]) + 1
	var board: Dictionary = row["loop"]["bounties"]
	var queued: Array[String] = []
	for number: int in range(1, V101LoopSaveBlocks.MAX_CHEST_QUEUE + 1):
		var id := "chest_%d" % number
		board["chest_queue"].append({"chest_id": id, "band": 1, "source": "bounty"})
		queued.append(id)
	board["chest_serial"] = queued.size()
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	game = _ranked_reopen(game)
	assert_true(game.select_area(AREA).accepted)
	_start(game)
	assert_true(_win_until(game, func() -> bool: return _boss_clears(game) == 1, 1200))
	assert_eq(_single_boss_receipt().get("loot_status"), LootDelivery.STATUS_REJECTED)
	assert_true(game.return_to_menu().accepted)
	game = _ranked_reopen(game)
	assert_eq(_chests(game), queued)
	assert_does_not_have(_milestones(game), MARKER)
	assert_false(_open_chest(game, "chest_1").accepted)
	assert_true(game.last_message.contains("Pack full"))
	assert_false(_open_chest(game, CHEST).accepted)
	for index: int in 6:
		assert_true(game.transfer_stash(game._v101.inventory_ids().back(), true, game._v101.revision()).accepted)
	for number: int in range(1, 6):
		assert_true(_open_chest(game, "chest_%d" % number).accepted, game.last_message)
	game = _ranked_reopen(game)
	assert_eq(_chests(game), ["first_clear_area_02", "first_clear_area_03", "first_clear_area_04", "first_clear_area_05", CHEST])
	assert_true(_open_chest(game, CHEST).accepted, game.last_message)
	var awarded: StringName = game._v101.inventory_ids().back()
	assert_eq(game._v101.item(awarded).template_id(), Rust.template_id(&"ring", true, 3))
	assert_false(game.equip(String(awarded), game._v101.revision()).accepted)
	assert_has(game._v101.inventory_ids(), awarded)
	assert_true(game.transfer_stash(awarded, true, game._v101.revision()).accepted)
	game = _ranked_reopen(game)
	assert_has(game._v101.stash_ids(), awarded)
	assert_true(game.transfer_stash(awarded, false, game._v101.revision()).accepted)
	assert_has(game._v101.inventory_ids(), awarded)
	assert_false(_open_chest(game, CHEST).accepted)
	assert_eq(_milestones(game).count(MARKER), 1)
	assert_has(_chests(game), "first_clear_area_05")


func test_gearwright_scripted_turrets_and_phase_chargers_never_credit_kills() -> void:
	if not _guard():
		return
	var game := _rust_frontier(15, 55)
	assert_true(game.select_area(AREA).accepted)
	_start(game)
	game.step()
	var before := _row(game)
	_events.clear()
	var turrets: Array[CombatantSnapshot] = []
	for tick: int in 1000:
		var hero := game.session.host().actor_state(game._player)
		if hero == null:
			break
		hero.heal(hero.max_hp())
		game.step()
		turrets = _bodies(game, &"turret")
		if turrets.size() >= 2:
			break
	assert_eq(turrets.size(), 2)
	if turrets.size() != 2:
		return
	for body: CombatantSnapshot in turrets:
		assert_eq(body.elite_affix, &"")
		assert_true(game.director.reward_metadata(body.actor.actor).is_empty())
		assert_true(_strike(game, game._player, body.actor.actor))
	assert_false(game.get_read_model()["boss"]["overheat_bonus_ready"])
	game.step()
	var boss_view: Dictionary = game.get_read_model()["boss"]
	assert_true(boss_view["overheat_bonus_ready"])
	assert_eq(boss_view["exposed_ticks"], 0)
	assert_eq(boss_view["exposed_total_ticks"], 0)
	boss_view["overheat_bonus_ready"] = false
	assert_true(game.get_read_model()["boss"]["overheat_bonus_ready"], "Read-model changes do not write into the live encounter.")
	var bosses := _bodies(game, &"gearwright")
	assert_eq(bosses.size(), 1)
	if bosses.size() != 1:
		return
	var ref := bosses[0].actor.actor
	var state := game.session.host().actor_state(ref)
	var gate: int = AreaBossContent.record(&"gearwright")["phases"][1]["enter_hp_bps"]
	var target_hp := maxi(1, floori(float(state.max_hp()) * gate / StatRegistry.BPS) - 1)
	assert_gt(state.hp(), target_hp)
	if state.hp() <= target_hp:
		return
	var hit := DamageRequest.create_v101(game._player, ref, StatBlock.create(1, 1, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	hit.pre_defense_amount = state.hp() - target_hp + state.combat_stats().physical_def
	var impact := state.apply_damage(hit)
	assert_true(impact.accepted)
	assert_false(impact.killed)
	game.step()
	assert_eq(game.director.boss_driver.phase(), 2)
	var chargers: Array[CombatantSnapshot] = []
	for tick: int in 100:
		chargers = _bodies(game, &"charger")
		if chargers.size() == 2:
			break
		var hero := game.session.host().actor_state(game._player)
		if hero == null:
			break
		hero.heal(hero.max_hp())
		game.step()
	assert_eq(chargers.size(), 2)
	for body: CombatantSnapshot in chargers:
		assert_eq(body.elite_affix, &"")
		assert_true(game.director.reward_metadata(body.actor.actor).is_empty())
		assert_true(_strike(game, game._player, body.actor.actor))
	game.step()
	assert_eq(_reward_events().size(), 0)
	var after := _row(game)
	for key: String in ["wallet", "inventory", "exp", "exp_reserve", "reward_claim_ids", "first_loot_state", "mastery_by_family"]:
		assert_eq(after[key], before[key], "Summoned enemies cannot credit " + key)
	assert_eq(_boss_clears(game), 0)
	assert_true(_win_until(game, func() -> bool: return _boss_clears(game) == 1, 1200))
	_assert_boss_reward(_single_boss_receipt())
	assert_false(game.director.boss_driver.exposure_bonus_ready(), "Boss teardown clears any unspent opening.")


func _bodies(game: MvpGame, id: StringName) -> Array[CombatantSnapshot]:
	var bodies: Array[CombatantSnapshot] = []
	for body: CombatantSnapshot in game.snapshot().actors:
		if body.team == Combatant.Team.ENEMY and body.actor.definition_id == id:
			bodies.append(body)
	return bodies


func test_uncleared_rust_cannot_open_forged_first_clear() -> void:
	if not _guard():
		return
	var game := _rust_frontier()
	var profile := game._v101.snapshot()
	var row: Dictionary = profile["characters"]["char_1"]
	row["loop"]["bounties"]["chest_queue"].append({"chest_id": CHEST, "band": 6, "source": "milestone"})
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	var owner := V101ItemWireCodec.decode(profile, catalog, diag)
	assert_not_null(owner, diag.summary())
	assert_true(BountyService.open_chest(row, owner, &"char_1", catalog, CHEST, diag).is_empty())
	assert_false(diag.is_valid())


func _offer_for(policy: V101W2EquipmentRewards.Policy, template: StringName) -> V101W2EquipmentRewards.Offer:
	for index: int in 1000:
		var offer := policy.offer_of_quality(Rewards.SILVER, "w8_equip_%d" % index)
		if offer.template_id == template:
			return offer
	return null


func _seed_for_drops(waves: Array[int], cycle: int = 0) -> int:
	var content := AreaRunContent.for_area(AREA)
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	var two := Rewards.create_rust_policy(catalog, diag, 2)
	var three := Rewards.create_rust_policy(catalog, diag, 3)
	for seed: int in 1000:
		var matched := 0
		for wave: int in waves:
			var policy := two if wave < 10 else three
			for entry: WaveEntry in content.ordinary_entries(wave, cycle):
				var key := RewardEntitlementKey.create(&"char_1", PRIOR_ATTEMPTS + 1, entry.spawn_id)
				if policy.roll(Rewards.group_for_enemy(entry.profile_id), seed, key, false).dropped():
					matched += 1
					break
		if matched == waves.size():
			return seed
	return -1


func _span(item: V101ItemTemplate, quality: StringName, stat: StringName) -> Vector2i:
	for rule: ItemRollRule in item.main_roll_rules:
		if rule.quality_id == quality and rule.stat_id == stat:
			return Vector2i(rule.minimum, rule.maximum)
	return Vector2i(-1, -1)


func _rust_frontier(seed: int = 15, level: int = 50, wave: int = 21, cleared: bool = false) -> MvpGame:
	var game := _boot(30, func(row: Dictionary) -> void:
		_area_01_cleared(row)
		row["level"] = level
		row["run_seed"] = seed
		row["class_id"] = "warrior"
		row["rank_id"] = "rank_1"
		row["attempt_counter"] = PRIOR_ATTEMPTS
		row["first_loot_state"] = V101ProfileSaveCodec.FIRST_LOOT_CONSUMED
		row["earned_attribute_points"] = AttributeAllocation.earned_for(level, AttributeAllocation.RANK_1)
		row["unspent_attribute_points"] = row["earned_attribute_points"]
		row["skill_points"] = level - 30 + 2 + int(cleared)
		var world: Dictionary = row["world_progress"]
		for id: String in ["area_02", "area_03", "area_04", "area_05"]:
			world["areas"][id] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
		world["areas"]["area_06"] = {"next_wave": wave, "cleared": cleared, "boss_clears": int(cleared)}
		world["area_unlocks"] = ["area_01", "area_02", "area_03", "area_04", "area_05", "area_06"])
	return _ranked_reopen(game)


func _ranked_reopen(game: MvpGame) -> MvpGame:
	_close(game)
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(diag)
	assert_not_null(runtime, diag.summary())
	var ranked := MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(ranked)
	assert_true(ranked.host_loop())
	var opened := ranked.initialize()
	assert_true(opened.has_profile(), opened.diagnostics.summary())
	ranked.clock().set_process(false)
	ranked.event_published.connect(func(event: Dictionary): _events.append(event))
	return ranked


func _boss_clears(game: MvpGame) -> int:
	return int(_row(game)["world_progress"]["areas"]["area_06"]["boss_clears"])


func _reward_events() -> Array:
	return _events.filter(func(event: Dictionary) -> bool: return event.get("type") == "enemy_reward")


func _receipt_for(spawn: String) -> Dictionary:
	var receipts := _reward_events().filter(func(event: Dictionary) -> bool: return event.get("spawn_id") == spawn)
	assert_lte(receipts.size(), 1, "One entitlement per actual spawn.")
	return receipts[0] if receipts.size() == 1 else {}


func _single_boss_receipt() -> Dictionary:
	var kills := _reward_events()
	assert_eq(kills.size(), 1, "Boss plus summoned descendants pay exactly one boss receipt.")
	return kills[0] if kills.size() == 1 else {}


func _assert_boss_reward(reward: Dictionary) -> void:
	assert_eq(reward.get("loot_status"), LootDelivery.STATUS_ADMITTED)
	assert_eq(reward.get("exp"), 16800)
	assert_true(String(reward.get("loot_template_id", "")).begins_with("w2_rust_t3_"))
	var currency: Dictionary = reward.get("wallet_credit", {})
	assert_between(int(currency.get("gold", -1)), 600, 900)
	assert_between(int(currency.get("cogs", -1)), 180, 240)


func _chests(game: MvpGame) -> Array:
	return _row(game)["loop"]["bounties"]["chest_queue"].map(
		func(chest: Dictionary) -> String: return chest["chest_id"])


func _open_chest(game: MvpGame, id: String) -> Dictionary:
	return game.bounty_command(&"open_chest", id, game._v101.selected_id(), game._v101.revision())


func test_canopy_first_clear_and_rematch() -> void:
	_verify_frontier(7, 60, &"silver", 4000, 800)


func test_threshold_first_clear_and_rematch() -> void:
	_verify_frontier(8, 70, &"gold", 6000, 1200)


func _verify_frontier(index: int, level: int, quality: StringName, gold: int, cogs: int) -> void:
	if not _guard():
		return
	var area := "area_%02d" % index
	var chest := BountyBoard.FIRST_CLEAR_CHEST + area
	var game := _boot(30, func(row: Dictionary) -> void:
		_area_01_cleared(row)
		row["level"] = level
		row["class_id"] = "warrior"
		row["rank_id"] = "rank_1"
		row["attempt_counter"] = PRIOR_ATTEMPTS
		row["first_loot_state"] = V101ProfileSaveCodec.FIRST_LOOT_CONSUMED
		row["earned_attribute_points"] = AttributeAllocation.earned_for(level, AttributeAllocation.RANK_1)
		row["unspent_attribute_points"] = row["earned_attribute_points"]
		row["skill_points"] = level - 30 + index - 4
		var world: Dictionary = row["world_progress"]
		for n: int in range(2, index):
			world["areas"]["area_%02d" % n] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
			world["area_unlocks"].append("area_%02d" % (n + 1))
			row["collection"]["milestones"].append(BountyBoard.FIRST_CLEAR_MARKER + "area_%02d" % n)
		world["areas"][area]["next_wave"] = 21)
	game = _ranked_reopen(game)
	assert_eq(SkillLoadoutTransaction.skill_books(_row(game)), index - 6)
	assert_true(game.select_area(StringName(area)).accepted)
	_start(game)
	assert_true(_win_until(game, func() -> bool: return _row(game)["world_progress"]["areas"][area]["cleared"], 1200))
	assert_string_contains(game.last_message, "First clear: +%d gold, +%d cogs." % [gold, cogs])
	assert_true(game.return_to_menu().accepted)
	game = _ranked_reopen(game)
	assert_eq(SkillLoadoutTransaction.skill_books(_row(game)), index - 5)
	assert_eq(_chests(game).count(chest), 1)
	assert_true(_open_chest(game, chest).accepted, game.last_message)
	var item := game._v101.item(game._v101.inventory_ids().back())
	assert_eq(item.quality_id(), quality)
	assert_false(_open_chest(game, chest).accepted)
	assert_true(game.select_area(StringName(area)).accepted)
	assert_true(game.start_boss_rematch(game._v101.revision()).accepted)
	assert_true(_win_until(game, func() -> bool: return _row(game)["world_progress"]["areas"][area]["boss_clears"] == 2, 1200))
	assert_eq(SkillLoadoutTransaction.skill_books(_row(game)), index - 5)
	assert_eq(_chests(game).count(chest), 0)
	assert_eq(int(_row(game)["skill_points"]), int(_row(game)["level"]) - 30 + index - 3)
