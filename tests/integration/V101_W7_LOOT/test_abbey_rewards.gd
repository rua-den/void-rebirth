extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"

const Rewards = preload("res://game/domain/rewards/loot/v101_w2_equipment_rewards.gd")
const Abbey = preload("res://game/content/items/v101_abbey_equipment_content.gd")
const Cinder = preload("res://game/content/items/v101_cinder_equipment_content.gd")
const AREA := &"area_05"
const CHEST := "first_clear_area_05"
const MARKER := "ms.first_clear_item.area_05"


func test_named_magic_defense_pool_uses_one_tier_two_roll_policy() -> void:
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	var abbey := Rewards.create_abbey_policy(catalog, diag)
	var cinder := Rewards.create_cinder_policy(catalog, diag)
	assert_true(diag.is_valid(), diag.summary())
	var slots := {}
	var families := {}
	for seed: int in 1600:
		var offer := abbey.offer_of_quality(Rewards.SILVER, "w7_slot_probe_%d" % seed)
		if not offer.dropped():
			fail_test("Missing Silver offer.")
			return
		slots[offer.slot_ticket] = offer.slot_id
		if offer.slot_id == &"weapon":
			families[offer.family_id] = true
		var template: V101ItemTemplate = catalog[offer.template_id]
		if template.tier != 2 or template.slot_id != offer.slot_id or Abbey.display_name(offer.template_id).is_empty():
			fail_test("Invalid named Abbey slot/tier.")
			return
	var observed := {}
	for slot: StringName in slots.values():
		observed[slot] = int(observed.get(slot, 0)) + 1
	assert_eq(slots.size(), 119)
	assert_eq(observed, {&"weapon": 30, &"helmet": 20, &"chest": 12, &"pants": 10,
		&"gloves": 10, &"boots": 10, &"necklace": 18, &"ring": 9})
	assert_eq(families.size(), V101ItemTemplate.weapon_families().size())
	assert_eq(Abbey.display_name(Abbey.template_id(&"helmet", true)), "Tideward Helm")
	assert_eq(Abbey.display_name(Abbey.template_id(&"necklace", true)), "Drowned Rosary")
	var helm: V101ItemTemplate = catalog[Abbey.template_id(&"helmet", true)]
	var old_helm: V101ItemTemplate = catalog[Cinder.template_id(&"helmet", true)]
	for quality: StringName in [Rewards.BRONZE, Rewards.SILVER, Rewards.GOLD]:
		assert_eq(_span(helm, quality, StatRegistry.MAGIC_DEF), _span(old_helm, quality, StatRegistry.MAGIC_DEF) + Vector2i(2, 2))
		assert_eq(_span(helm, quality, StatRegistry.PHYSICAL_DEF), _span(old_helm, quality, StatRegistry.PHYSICAL_DEF) - Vector2i(2, 2))
	assert_eq(_span(old_helm, Rewards.BRONZE, StatRegistry.MAGIC_DEF), Vector2i(4, 7))
	var pendant: V101ItemTemplate = catalog[Abbey.template_id(&"necklace", true)]
	assert_eq(_span(pendant, Rewards.BRONZE, StatRegistry.MAGIC_DEF), Vector2i(7, 9))
	assert_false(helm.is_eligible(&"base", &"base", 30))
	assert_false(helm.is_eligible(&"warrior", &"rank_1", 29))
	assert_true(helm.is_eligible(&"warrior", &"rank_1", 30))
	assert_true(helm.is_eligible(&"wizard", &"rank_1", 30))
	var sword: V101ItemTemplate = catalog[Abbey.template_id(&"sword")]
	assert_true(sword.is_eligible(&"warrior", &"rank_1", 30))
	assert_false(sword.is_eligible(&"wizard", &"rank_1", 30))
	# Area choice changes only the pool, never gate/quality draw identity.
	var claim := RewardEntitlementKey.create(&"char_1", 9, &"w21c0s0")
	var old_offer := cinder.roll(Rewards.BOSS, 11, claim, false)
	var new_offer := abbey.roll(Rewards.BOSS, 11, claim, false)
	assert_true(old_offer.dropped())
	assert_true(new_offer.dropped())
	assert_eq([old_offer.gate_ticket, old_offer.quality_ticket, old_offer.quality_id],
		[new_offer.gate_ticket, new_offer.quality_ticket, new_offer.quality_id])
	assert_false(Cinder.display_name(old_offer.template_id).is_empty())
	assert_false(Abbey.display_name(new_offer.template_id).is_empty())
	assert_ne(old_offer.template_id, new_offer.template_id)
	assert_eq(Rewards.drop_chance_bps(Rewards.SMALL, true), 300)
	assert_eq(Rewards.drop_chance_bps(Rewards.LARGE, true), 600)
	assert_eq(Rewards.quality_for_ticket(Rewards.LARGE, 46), &"")


func test_abbey_ordinary_totem_and_prior_use_large_group_not_boss() -> void:
	assert_eq(Rewards.group_for_enemy(&"totem"), Rewards.LARGE)
	assert_eq(Rewards.group_for_enemy(&"drowned_prior"), Rewards.LARGE)
	assert_eq(Rewards.group_for_enemy(&"abbess_of_tides"), Rewards.BOSS)


func test_abbey_farm_pays_tier_two_ordinary_and_never_another_clear() -> void:
	if not _guard():
		return
	var game := _abbey_frontier(13, true)
	assert_true(game.select_area(AREA).accepted)
	_start(game)
	assert_true(game.director.run.farm)
	_kill_until_rewards(game, 1)
	var receipts := _reward_events()
	assert_gt(receipts.size(), 0)
	if receipts.is_empty():
		return
	var first: Dictionary = receipts[0]
	assert_eq(first.get("loot_status"), LootDelivery.STATUS_ADMITTED)
	assert_eq(first.get("loot_quality_id"), "bronze")
	assert_eq(first.get("loot_slot_id"), "weapon")
	assert_true(bool(first.get("loot_first_ordinary_offer", false)))
	assert_false(Abbey.display_name(StringName(first.get("loot_template_id", ""))).is_empty())
	assert_eq(_boss_clears(game), 1)


func test_real_abbess_clear_and_rematch_pay_first_clear_once() -> void:
	if not _guard():
		return
	var game := _abbey_frontier(4)
	assert_true(game.select_area(AREA).accepted)
	_start(game)
	assert_true(_win_until(game, func() -> bool: return _boss_clears(game) == 1, 1200))
	_assert_boss_reward(_single_boss_receipt())
	assert_true(game.last_message.contains("First clear: +2000 gold, +400 cogs."), game.last_message)
	assert_eq(int(_row(game)["skill_points"]), int(_row(game)["level"]) - 30 + 2)
	assert_eq(_chests(game).count(CHEST), 1)
	assert_true(game.return_to_menu().accepted)
	game = _ranked_reopen(game)
	assert_eq(_chests(game).count(CHEST), 1)
	assert_true(_open_chest(game, CHEST).accepted, game.last_message)
	var awarded: StringName = game._v101.inventory_ids().back()
	assert_eq(game._v101.item(awarded).template_id(), Abbey.template_id(&"helmet", true), "Seed 4 selects Tideward Helm.")
	assert_true(game.equip(String(awarded), game._v101.revision()).accepted)
	game = _ranked_reopen(game)
	assert_eq(game._v101.equipped_items().get(&"helmet"), awarded)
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
	assert_eq(_chests(game).count(CHEST), 0)
	assert_eq(_milestones(game).count(MARKER), 1)


func test_full_pack_and_chest_queue_keep_abbey_owed_after_cold_reload() -> void:
	if not _guard():
		return
	var game := _abbey_frontier(4)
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
	var queued_ids: Array[String] = []
	for number: int in range(1, V101LoopSaveBlocks.MAX_CHEST_QUEUE + 1):
		var id := "chest_%d" % number
		board["chest_queue"].append({"chest_id": id, "band": 1, "source": "bounty"})
		queued_ids.append(id)
	board["chest_serial"] = queued_ids.size()
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	game = _ranked_reopen(game)
	assert_true(game.select_area(AREA).accepted)
	_start(game)
	assert_true(_win_until(game, func() -> bool: return _boss_clears(game) == 1, 1200))
	assert_eq(_single_boss_receipt().get("loot_status"), LootDelivery.STATUS_REJECTED)
	assert_true(game.return_to_menu().accepted)
	game = _ranked_reopen(game)
	assert_eq(_chests(game), queued_ids)
	assert_does_not_have(_milestones(game), MARKER)
	assert_has(game.get_read_model()["loop_goals"]["first_clear_items"], {"area_id": "area_05", "state": "waiting"})
	assert_false(_open_chest(game, "chest_1").accepted)
	assert_true(game.last_message.contains("Pack full"))
	assert_false(_open_chest(game, CHEST).accepted)
	# Free five Pack places and then release the four owed areas in order, keeping
	# the earlier Cinder promise exactly as it was.
	for index: int in 5:
		assert_true(game.transfer_stash(game._v101.inventory_ids().back(), true, game._v101.revision()).accepted)
	for number: int in range(1, 5):
		assert_true(_open_chest(game, "chest_%d" % number).accepted, game.last_message)
	game = _ranked_reopen(game)
	assert_eq(_chests(game), ["chest_5", "first_clear_area_02", "first_clear_area_03", "first_clear_area_04", CHEST])
	assert_eq(_milestones(game).count(MARKER), 1)
	assert_true(_open_chest(game, CHEST).accepted, game.last_message)
	var awarded: StringName = game._v101.inventory_ids().back()
	var item := game._v101.item(awarded)
	assert_eq(item.quality_id(), &"silver")
	assert_eq(item.template_id(), Abbey.template_id(&"helmet", true))
	assert_true(game.equip(String(awarded), game._v101.revision()).accepted)
	game = _ranked_reopen(game)
	assert_eq(game._v101.equipped_items().get(&"helmet"), awarded)
	assert_true(_open_chest(game, "first_clear_area_04").accepted, game.last_message)
	assert_false(Cinder.display_name(game._v101.item(game._v101.inventory_ids().back()).template_id()).is_empty())
	assert_true(game.transfer_stash(game._v101.inventory_ids().back(), true, game._v101.revision()).accepted)
	assert_true(game.unequip(&"helmet", game._v101.revision()).accepted)
	assert_true(game.transfer_stash(awarded, true, game._v101.revision()).accepted)
	game = _ranked_reopen(game)
	assert_has(game._v101.stash_ids(), awarded)
	assert_true(game.transfer_stash(awarded, false, game._v101.revision()).accepted)
	assert_has(game._v101.inventory_ids(), awarded)
	assert_eq(game._v101.item(awarded).main_stats()[0].value, item.main_stats()[0].value)
	assert_false(_open_chest(game, CHEST).accepted)
	assert_eq(_milestones(game).count(MARKER), 1)


func test_abbess_bell_totems_die_without_receipts_or_economic_credit() -> void:
	if not _guard():
		return
	var game := _abbey_frontier()
	assert_true(game.select_area(AREA).accepted)
	_start(game)
	game.step()
	var before := _row(game)
	_events.clear()
	# Allow the actual Bell Toll ability to release. Keep the test hero alive
	# without altering enemy health or rewards while waiting for both summons.
	var totems: Array[CombatantSnapshot] = []
	var record := AreaBossContent.record(&"abbess_of_tides")
	var phase: Dictionary = record["phases"][0]
	var bell: Dictionary = record["actions"][&"v101_abbess_of_tides_bell_toll"]
	var wait_ticks := maxi(1000, 2 * int(phase["every_ticks"]) + int(bell["windup_ticks"]) + 120)
	for tick: int in wait_ticks:
		var hero := game.session.host().actor_state(game._player)
		if hero == null:
			break
		hero.heal(hero.max_hp())
		game.step()
		totems.clear()
		for body: CombatantSnapshot in game.snapshot().actors:
			if body.team == Combatant.Team.ENEMY and body.actor.definition_id == &"totem":
				totems.append(body)
		if totems.size() == 2:
			break
	assert_eq(totems.size(), 2, "Bell Toll must produce two bounded Totems.")
	if totems.size() != 2:
		return
	for totem: CombatantSnapshot in totems:
		assert_eq(totem.elite_affix, &"")
		assert_true(_strike(game, game._player, totem.actor.actor))
	game.step()
	assert_eq(_count_events("enemy_reward"), 0)
	var after := _row(game)
	for key: String in ["wallet", "inventory", "exp", "exp_reserve", "reward_claim_ids", "first_loot_state", "mastery_by_family"]:
		assert_eq(after[key], before[key], "Summoned Totems must never credit " + key)
	assert_eq(_boss_clears(game), 0)
	assert_true(_win_until(game, func() -> bool: return _boss_clears(game) == 1, 1200))
	_assert_boss_reward(_single_boss_receipt())


func test_uncleared_abbey_cannot_open_forged_chest() -> void:
	if not _guard():
		return
	var game := _abbey_frontier()
	var profile := game._v101.snapshot()
	var row: Dictionary = profile["characters"]["char_1"]
	row["loop"]["bounties"]["chest_queue"].append({"chest_id": CHEST, "band": 5, "source": "milestone"})
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	var owner := V101ItemWireCodec.decode(profile, catalog, diag)
	assert_not_null(owner, diag.summary())
	var result := BountyService.open_chest(row, owner, &"char_1", catalog, CHEST, diag)
	assert_true(result.is_empty())
	assert_false(diag.is_valid())
	assert_eq(row["loop"]["bounties"]["chest_queue"].size(), 1)


func _span(item: V101ItemTemplate, quality: StringName, stat: StringName) -> Vector2i:
	for rule: ItemRollRule in item.main_roll_rules:
		if rule.quality_id == quality and rule.stat_id == stat:
			return Vector2i(rule.minimum, rule.maximum)
	return Vector2i(-1, -1)


func _abbey_frontier(seed: int = 4, cleared: bool = false) -> MvpGame:
	var game := _boot(30, func(row: Dictionary) -> void:
		_area_01_cleared(row)
		row["level"] = 40
		row["run_seed"] = seed
		row["class_id"] = "warrior"
		row["rank_id"] = "rank_1"
		row["earned_attribute_points"] = AttributeAllocation.earned_for(40, AttributeAllocation.RANK_1)
		row["unspent_attribute_points"] = row["earned_attribute_points"]
		row["skill_points"] = 11 + int(cleared)
		var world: Dictionary = row["world_progress"]
		for id: String in ["area_02", "area_03", "area_04"]:
			world["areas"][id] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
		world["areas"]["area_05"] = {"next_wave": 21, "cleared": cleared, "boss_clears": int(cleared)}
		world["area_unlocks"] = ["area_01", "area_02", "area_03", "area_04", "area_05"])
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
	return int(_row(game)["world_progress"]["areas"]["area_05"]["boss_clears"])


func _reward_events() -> Array:
	return _events.filter(func(event: Dictionary) -> bool: return event.get("type") == "enemy_reward")


func _single_boss_receipt() -> Dictionary:
	var kills := _reward_events()
	assert_eq(kills.size(), 1, "Exactly one rewarded boss death; summons cannot pay.")
	return kills[0] if kills.size() == 1 else {}


func _assert_boss_reward(reward: Dictionary) -> void:
	assert_eq(reward.get("loot_status"), LootDelivery.STATUS_ADMITTED)
	assert_eq(reward.get("exp"), 14400)
	assert_false(Abbey.display_name(StringName(reward.get("loot_template_id", ""))).is_empty())
	var currency: Dictionary = reward.get("wallet_credit", {})
	assert_between(int(currency.get("gold", -1)), 450, 675)
	assert_between(int(currency.get("cogs", -1)), 135, 180)


func _chests(game: MvpGame) -> Array:
	return _row(game)["loop"]["bounties"]["chest_queue"].map(
		func(chest: Dictionary) -> String: return chest["chest_id"])


func _open_chest(game: MvpGame, id: String) -> Dictionary:
	return game.bounty_command(&"open_chest", id, game._v101.selected_id(), game._v101.revision())
