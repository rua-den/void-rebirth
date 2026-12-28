extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"

const Rewards = preload("res://game/domain/rewards/loot/v101_w2_equipment_rewards.gd")
const Cinder = preload("res://game/content/items/v101_cinder_equipment_content.gd")
const AREA := &"area_04"
const CHEST := "first_clear_area_04"
const MARKER := "ms.first_clear_item.area_04"


func test_tier_two_pool_weights_and_rank_eligibility() -> void:
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	var policy := Rewards.create_cinder_policy(catalog, diag)
	assert_true(diag.is_valid(), diag.summary())
	var ticket_slots := {}
	var weapon_families := {}
	for seed: int in 1500:
		var offer := policy.offer_of_quality(Rewards.SILVER, "w6_slot_probe_%d" % seed)
		if not offer.dropped():
			fail_test("Missing Silver offer for seed %d." % seed)
			return
		ticket_slots[offer.slot_ticket] = offer.slot_id
		if offer.slot_id == &"weapon":
			weapon_families[offer.family_id] = true
		var item: V101ItemTemplate = catalog[offer.template_id]
		if item.tier != 2 or item.slot_id != offer.slot_id or Cinder.display_name(offer.template_id).is_empty():
			fail_test("Every offer needs a named Tier II item in the rolled slot.")
			return
	var observed := {}
	for slot: StringName in ticket_slots.values():
		observed[slot] = int(observed.get(slot, 0)) + 1
	assert_eq(ticket_slots.size(), 122)
	assert_eq(observed, {&"weapon": 30, &"helmet": 10, &"chest": 24, &"pants": 20,
		&"gloves": 10, &"boots": 10, &"necklace": 9, &"ring": 9})
	assert_eq(weapon_families.size(), V101ItemTemplate.weapon_families().size())
	assert_eq(Rewards.drop_chance_bps(Rewards.SMALL, true), 300)
	assert_eq(Rewards.drop_chance_bps(Rewards.LARGE, true), 600)
	assert_eq(Rewards.drop_chance_bps(Rewards.ELITE, true), 10000)
	assert_eq(Rewards.drop_chance_bps(Rewards.BOSS, true), 10000)
	var area := AreaCatalog.shared().find(AREA)
	for wave: int in [1, 10, area.farm_wave, area.boss_wave]:
		assert_eq(area.item_tier_at_wave(wave), 2)
	assert_eq(area.item_tier_at_wave(area.final_wave + 1), 0)
	var chest: V101ItemTemplate = catalog[Cinder.template_id(&"chest", true)]
	assert_false(chest.is_eligible(&"base", &"base", 30))
	assert_false(chest.is_eligible(&"warrior", &"rank_1", 29))
	assert_true(chest.is_eligible(&"warrior", &"rank_1", 30))
	assert_true(chest.is_eligible(&"wizard", &"rank_1", 30))
	var sword: V101ItemTemplate = catalog[Cinder.template_id(&"sword")]
	assert_true(sword.is_eligible(&"warrior", &"rank_1", 30))
	assert_false(sword.is_eligible(&"wizard", &"rank_1", 30))


func test_real_farm_first_ordinary_offer_is_bronze_tier_two() -> void:
	if not _guard():
		return
	var game := _cinder_frontier(13, true)
	assert_true(game.select_area(AREA).accepted)
	_start(game)
	assert_true(game.director.run.farm)
	_kill_until_rewards(game, 1)
	var receipts := _events.filter(func(event: Dictionary) -> bool: return event.get("type") == "enemy_reward")
	assert_gt(receipts.size(), 0)
	if receipts.is_empty():
		return
	var first: Dictionary = receipts[0]
	assert_eq(first.get("loot_status"), LootDelivery.STATUS_ADMITTED)
	assert_eq(first.get("loot_quality_id"), "bronze")
	assert_eq(first.get("loot_slot_id"), "weapon")
	assert_true(bool(first.get("loot_first_ordinary_offer", false)))
	assert_false(Cinder.display_name(StringName(first.get("loot_template_id", ""))).is_empty())
	assert_eq(_boss_clears(game), 1)


func test_real_ember_khan_kill_and_rematch_credit_first_clear_only_once() -> void:
	if not _guard():
		return
	# Family tickets change with the live Rank I pool. Keep the Saber equip oracle.
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	var policy := Rewards.create_cinder_policy(catalog, diag)
	assert_true(diag.is_valid(), diag.summary())
	var saber_seed := -1
	for seed: int in 1000:
		var offer := policy.offer_of_quality(Rewards.SILVER, "void_rebirth|chest|1|%d|%s" % [seed, CHEST], &"warrior")
		if offer.family_id == &"saber":
			saber_seed = seed
			break
	assert_gte(saber_seed, 0)
	if saber_seed < 0:
		return
	var game := _cinder_frontier(saber_seed)
	assert_true(game.select_area(AREA).accepted)
	_start(game)
	assert_true(_win_until(game, func() -> bool: return _boss_clears(game) == 1, 600))
	var first := _boss_reward()
	_assert_boss_reward(first)
	assert_true(game.last_message.contains("First clear: +1500 gold, +300 cogs."), game.last_message)
	assert_eq(int(_row(game)["skill_points"]), int(_row(game)["level"]) - 30 + 1)
	assert_eq(_chests(game).count(CHEST), 1)
	assert_eq(_milestones(game).count(MARKER), 1)
	assert_true(game.return_to_menu().accepted)
	game = _ranked_reopen(game)
	assert_eq(_boss_clears(game), 1)
	assert_eq(_chests(game).count(CHEST), 1)
	assert_true(_open_chest(game).accepted, game.last_message)
	var weapon: StringName = game._v101.inventory_ids().back()
	assert_eq(game._v101.item(weapon).template_id(), Cinder.template_id(&"saber"))
	assert_true(game.equip(String(weapon), game._v101.revision()).accepted)
	game = _ranked_reopen(game)
	assert_eq(game._v101.equipped_items().get(&"weapon"), weapon)
	var gold := _gold(game)
	var cogs := int(_row(game)["wallet"]["cogs"])
	var skill_points := int(_row(game)["skill_points"])
	var level := int(_row(game)["level"])
	assert_true(game.select_area(AREA).accepted)
	_events.clear()
	assert_true(game.start_boss_rematch(game._v101.revision()).accepted)
	assert_true(_win_until(game, func() -> bool: return _boss_clears(game) == 2, 600))
	var repeat := _boss_reward()
	_assert_boss_reward(repeat)
	var credited: Dictionary = repeat.get("wallet_credit", {}).duplicate()
	for event: Dictionary in _events:
		if event.get("type") == "milestone_unlocked":
			for coin: String in ["gold", "cogs"]:
				credited[coin] = int(credited.get(coin, 0)) + int(event["reward"][coin])
	assert_eq(_gold(game) - gold, credited.get("gold", -1))
	assert_eq(int(_row(game)["wallet"]["cogs"]) - cogs, credited.get("cogs", -1))
	assert_eq(int(_row(game)["skill_points"]), skill_points + int(_row(game)["level"]) - level)
	assert_eq(_chests(game).count(CHEST), 0)
	assert_eq(_milestones(game).count(MARKER), 1)


func test_first_clear_chest_waits_for_pack_space_then_round_trips_through_stash() -> void:
	if not _guard():
		return
	var game := _cinder_frontier()
	var candidate := game._v101.snapshot()
	var row: Dictionary = candidate["characters"]["char_1"]
	while row["inventory"].size() < V101ProfileItems.PACK_CAPACITY:
		var id := "item_%d" % int(candidate["next_item_counter"])
		var copy: Dictionary = candidate["item_instances"]["item_2"].duplicate(true)
		copy["instance_id"] = id
		candidate["item_instances"][id] = copy
		row["inventory"].append(id)
		candidate["next_item_counter"] = int(candidate["next_item_counter"]) + 1
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	game = _ranked_reopen(game)
	assert_true(game.select_area(AREA).accepted)
	_start(game)
	assert_true(_win_until(game, func() -> bool: return _boss_clears(game) == 1, 600))
	assert_eq(_boss_reward().get("loot_status"), LootDelivery.STATUS_REJECTED)
	assert_true(game.return_to_menu().accepted)
	assert_eq(_chests(game).count(CHEST), 1)
	assert_false(_open_chest(game).accepted)
	assert_true(game.last_message.contains("Pack full"), game.last_message)
	game = _ranked_reopen(game)
	assert_eq(_chests(game).count(CHEST), 1)
	assert_true(game.transfer_stash(&"item_2", true, game._v101.revision()).accepted)
	assert_true(_open_chest(game).accepted, game.last_message)
	var awarded: StringName = game._v101.inventory_ids().back()
	var item := game._v101.item(awarded)
	assert_eq(item.quality_id(), &"silver")
	assert_eq(item.template_id(), Cinder.template_id(&"chest", true), "Seed 13 selects Cinderforged Plate.")
	assert_true(game.transfer_stash(awarded, true, game._v101.revision()).accepted)
	game = _ranked_reopen(game)
	assert_eq(game._v101.item(awarded).main_stats()[0].value, item.main_stats()[0].value)
	assert_eq(game._v101.item(awarded).affixes()[0].value, item.affixes()[0].value)
	assert_false(_open_chest(game).accepted)
	assert_has(game._v101.stash_ids(), awarded)
	assert_true(game.transfer_stash(awarded, false, game._v101.revision()).accepted)
	assert_has(game._v101.inventory_ids(), awarded)
	assert_true(game.equip(String(awarded), game._v101.revision()).accepted)
	game = _ranked_reopen(game)
	assert_eq(game._v101.equipped_items().get(&"chest"), awarded)
	assert_true(game.unequip(&"chest", game._v101.revision()).accepted)
	game = _ranked_reopen(game)
	assert_does_not_have(game._v101.equipped_items(), &"chest")
	assert_has(game._v101.inventory_ids(), awarded)


func test_boss_spawned_splitters_and_their_children_never_credit_rewards() -> void:
	if not _guard():
		return
	var game := _cinder_frontier()
	assert_true(game.select_area(AREA).accepted)
	_start(game)
	game.step()
	var bosses := _enemy_bodies(game, &"ember_khan")
	assert_eq(bosses.size(), 1)
	if bosses.size() != 1:
		return
	var before := _row(game)
	_events.clear()
	# Cross the authored gate using the current actor HP and defense. This fixture
	# stages the phase, not a fixed damage or boss-balance oracle.
	var ref := bosses[0].actor.actor
	var state := game.session.host().actor_state(ref)
	assert_not_null(state)
	if state == null:
		return
	assert_eq(game.director.boss_driver.phase(), 1)
	var gate: int = AreaBossContent.record(&"ember_khan")["phases"][1]["enter_hp_bps"]
	var target_hp := maxi(1, floori(float(state.max_hp()) * gate / StatRegistry.BPS) - 1)
	assert_gt(state.hp(), target_hp)
	if state.hp() <= target_hp:
		return
	var hit := DamageRequest.create_v101(game._player, ref, StatBlock.create(1, 1, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	hit.pre_defense_amount = state.hp() - target_hp + state.combat_stats().physical_def
	var result := state.apply_damage(hit)
	assert_true(result.accepted)
	assert_false(result.killed)
	assert_eq(result.hp_after, target_hp)
	game.step()
	assert_eq(game.director.boss_driver.phase(), 2)
	var splitters := _enemy_bodies(game, &"splitter")
	assert_eq(splitters.size(), 3)
	for splitter: CombatantSnapshot in splitters:
		assert_true(_strike(game, game._player, splitter.actor.actor))
	for tick: int in 21:
		game.step()
	var children := _enemy_bodies(game, &"splitter_child")
	assert_eq(children.size(), 6)
	for child: CombatantSnapshot in children:
		assert_true(_strike(game, game._player, child.actor.actor))
	game.step()
	assert_true(_enemy_bodies(game, &"splitter_child").is_empty())
	assert_eq(_count_events("enemy_reward"), 0)
	var after := _row(game)
	for key: String in ["wallet", "inventory", "exp", "exp_reserve", "reward_claim_ids", "first_loot_state"]:
		assert_eq(after[key], before[key], "Rewardless deaths must not mutate " + key)
	assert_eq(_boss_clears(game), 0)
	assert_true(_win_until(game, func() -> bool: return _boss_clears(game) == 1, 600))
	_assert_boss_reward(_boss_reward())


func test_full_chest_queue_preserves_owed_cinder_item_alongside_earlier_clears() -> void:
	if not _guard():
		return
	var game := _cinder_frontier(1)
	var candidate := game._v101.snapshot()
	var row: Dictionary = candidate["characters"]["char_1"]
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
	assert_true(_win_until(game, func() -> bool: return _boss_clears(game) == 1, 600))
	assert_true(game.return_to_menu().accepted)
	game = _ranked_reopen(game)
	assert_eq(_chests(game), queued_ids, "The full queue cannot displace older chests.")
	assert_does_not_have(_milestones(game), MARKER)
	assert_has(game.get_read_model()["loop_goals"]["first_clear_items"], {"area_id": "area_04", "state": "waiting"})
	assert_false(_open_chest(game).accepted)
	var paid_wallet: Dictionary = _row(game)["wallet"]
	_events.clear()
	for number: int in range(1, 4):
		assert_true(game.bounty_command(&"open_chest", "chest_%d" % number,
			game._v101.selected_id(), game._v101.revision()).accepted, game.last_message)
	game = _ranked_reopen(game)
	assert_eq(_chests(game), ["chest_4", "chest_5", "first_clear_area_02", "first_clear_area_03", CHEST])
	assert_eq(_milestones(game).count(MARKER), 1)
	assert_true(_open_chest(game).accepted, game.last_message)
	var awarded: StringName = game._v101.inventory_ids().back()
	var item := game._v101.item(awarded)
	assert_eq(item.quality_id(), &"silver")
	assert_eq(item.template_id(), Cinder.template_id(&"pants", true), "Seed 1 selects Ashguard Greaves.")
	assert_true(game.equip(String(awarded), game._v101.revision()).accepted)
	game = _ranked_reopen(game)
	assert_eq(game._v101.equipped_items().get(&"pants"), awarded)
	assert_true(game.unequip(&"pants", game._v101.revision()).accepted)
	assert_true(game.transfer_stash(awarded, true, game._v101.revision()).accepted)
	game = _ranked_reopen(game)
	assert_does_not_have(game._v101.equipped_items(), &"pants")
	assert_has(game._v101.stash_ids(), awarded)
	assert_true(game.transfer_stash(awarded, false, game._v101.revision()).accepted)
	assert_has(game._v101.inventory_ids(), awarded)
	assert_false(_open_chest(game).accepted)
	assert_eq(_milestones(game).count(MARKER), 1)
	var wallet: Dictionary = _row(game)["wallet"]
	var silver_bonus := 0
	for event: Dictionary in _events:
		if event.get("type") == "milestone_unlocked":
			assert_eq(event.get("id"), "ms.first_silver")
			silver_bonus += int(event["reward"]["cogs"])
	assert_eq(wallet["gold"], paid_wallet["gold"], "Claiming chests does not replay first-clear currency.")
	assert_eq(int(wallet["cogs"]), int(paid_wallet["cogs"]) + silver_bonus)


func _enemy_bodies(game: MvpGame, definition_id: StringName) -> Array[CombatantSnapshot]:
	var bodies: Array[CombatantSnapshot] = []
	for body: CombatantSnapshot in game.snapshot().actors:
		if body.team == Combatant.Team.ENEMY and body.actor.definition_id == definition_id:
			bodies.append(body)
	return bodies


func _cinder_frontier(seed: int = 13, cleared: bool = false) -> MvpGame:
	var game := _boot(30, func(row: Dictionary) -> void:
		_area_01_cleared(row)
		row["run_seed"] = seed
		row["class_id"] = "warrior"
		row["rank_id"] = "rank_1"
		row["skill_points"] = int(cleared)
		var world: Dictionary = row["world_progress"]
		world["areas"]["area_02"] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
		world["areas"]["area_03"] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
		world["areas"]["area_04"] = {"next_wave": 21, "cleared": cleared, "boss_clears": int(cleared)}
		world["area_unlocks"] = ["area_01", "area_02", "area_03", "area_04"])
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
	return int(_row(game)["world_progress"]["areas"]["area_04"]["boss_clears"])


func _boss_reward() -> Dictionary:
	var kills := _events.filter(func(event: Dictionary) -> bool: return event.get("type") == "enemy_reward")
	assert_eq(kills.size(), 1, "Exactly one rewarded boss death.")
	return kills[0] if kills.size() == 1 else {}


func _assert_boss_reward(reward: Dictionary) -> void:
	assert_eq(reward.get("loot_status"), LootDelivery.STATUS_ADMITTED)
	assert_false(Cinder.display_name(StringName(reward.get("loot_template_id", ""))).is_empty())
	var currency: Dictionary = reward.get("wallet_credit", {})
	assert_between(int(currency.get("gold", -1)), 350, 525)
	assert_between(int(currency.get("cogs", -1)), 105, 140)


func _chests(game: MvpGame) -> Array:
	return _row(game)["loop"]["bounties"]["chest_queue"].map(
		func(chest: Dictionary) -> String: return chest["chest_id"])


func _open_chest(game: MvpGame) -> Dictionary:
	return game.bounty_command(&"open_chest", CHEST, game._v101.selected_id(), game._v101.revision())
