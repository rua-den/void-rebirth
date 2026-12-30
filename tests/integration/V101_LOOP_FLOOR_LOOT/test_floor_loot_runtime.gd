extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"
## Floor loot and in-run salvage through the real MvpGame path: a full Pack leaves the exact
## rolled drop on the floor, pickup mints it once, and salvage works while the run is on.

const PACK := V101ProfileItems.PACK_CAPACITY


## Rewrites the stored Pack to `count` items (copies of the trial item_2), then reopens.
func _with_pack(game: MvpGame, count: int = PACK) -> MvpGame:
	var candidate := game._v101.snapshot()
	var diag := ValidationResult.new()
	var catalog := game._v101._catalog
	var items := V101ItemWireCodec.decode(candidate, catalog, diag)
	var character := game._v101.selected_id()
	var model := items.item(&"item_2")
	while items.inventory(character).size() < count:
		items = items.stage_admit(character, model.template_id(), model.quality_id(),
			model.main_stats(), model.affixes(), diag)
	assert_true(diag.is_valid(), diag.summary())
	candidate.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	candidate["characters"][String(character)].merge(V101ItemWireCodec.encode_location(items, character), true)
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	_close(game)
	return _open(AreaCatalog.live())


func _floor(game: MvpGame) -> Array:
	return game.get_read_model()["floor_loot"]


func _drop_to(game: MvpGame, count: int) -> void:
	assert_true(_win_until(game, func() -> bool: return _floor(game).size() >= count, 40000),
		"%d floor drops" % count)


func _counter(game: MvpGame) -> int:
	return int(game._v101.snapshot()["next_item_counter"])


func _pack(game: MvpGame) -> Array:
	return _row(game)["inventory"]


func _bronze_in_pack(game: MvpGame) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in game._v101.inventory_ids():
		if game._v101.item(id).quality_id() == &"bronze":
			out.append(id)
	return out


func _salvage_now(game: MvpGame, id: StringName) -> Dictionary:
	return game.salvage_pack_now(id, game._v101.selected_id(), game._v101.revision())


func _quote(game: MvpGame, id: StringName) -> Dictionary:
	return game.quote_pack_salvage(id, game._v101.selected_id(), game._v101.revision())


func _request(game: MvpGame, id: StringName) -> Dictionary:
	return game.request_pack_salvage(id, game._v101.selected_id(), game._v101.revision())


static func _card(serial: int, template: String, target: int) -> Dictionary:
	return {"bounty_id": "bty_%d" % serial, "template": template, "area": "area_01", "params": {},
		"progress": 0, "target": target, "state": "active", "reward": {"gold": 100, "cogs": 20}}


## A Silver item from a seeded chest, opened at the menu.
func _with_silver() -> Array:
	var game := _boot(1, func(row: Dictionary) -> void:
		row["loop"]["bounties"].merge({"chest_queue": [{"chest_id": "chest_1", "band": 1, "source": "bounty"}],
			"chest_serial": 1}, true))
	assert_true(game.bounty_command(&"open_chest", "chest_1", game._v101.selected_id(),
		game._v101.revision()).accepted)
	var id: StringName = game._v101.inventory_ids().back()
	assert_eq(game._v101.item(id).quality_id(), &"silver")
	return [game, id]


func test_full_pack_drop_stays_on_the_floor_with_its_exact_roll() -> void:
	if not _guard():
		return
	var game := _with_pack(_boot())
	var counter := _counter(game)
	_start(game)
	assert_eq(_floor(game), [] as Array[Dictionary])
	_drop_to(game, 1)
	var entry: Dictionary = _floor(game)[0]
	var receipts := _events.filter(func(event: Dictionary) -> bool: return event.has("loot_floor_id"))
	assert_eq(receipts.size(), _floor(game).size())
	assert_eq(receipts[0]["loot_status"], LootDelivery.STATUS_REJECTED)
	assert_eq(receipts[0]["loot_rejection_reason"], "inventory_full")
	assert_eq(receipts[0]["loot_floor_id"], entry["floor_id"])
	assert_eq(receipts[0]["loot_template_id"], entry["template_id"])
	assert_eq(receipts[0]["loot_quality_id"], entry["quality_id"])
	assert_false(receipts[0].has("main") or receipts[0].has("affixes"), "Rolls stay private.")
	assert_eq(entry.keys(), ["floor_id", "template_id", "quality_id", "family_id", "slot_id", "position"])
	assert_eq(_counter(game), counter, "A floor item spends no ID.")
	assert_eq(_pack(game).size(), PACK)
	var full := game.pick_up_floor_loot(entry["floor_id"])
	assert_eq([full.accepted, full.reason, full.item_instance_id], [false, &"pack_full", ""])
	var all := game.pick_up_all_floor_loot()
	assert_eq([all.accepted, all.reason, all.picked, all.left], [false, &"pack_full", 0, _floor(game).size()])
	assert_true(game.return_to_menu().accepted)
	assert_eq(_floor(game), [] as Array[Dictionary])
	for text: String in _stored_texts():
		assert_false(text.replace("best_floor", "").replace("last_floor", "").contains("floor"), "The floor is never saved.")
	_start(game)
	assert_eq(_floor(game), [] as Array[Dictionary], "A menu return empties the floor.")
	game.return_to_menu()


func test_salvage_then_pickup_mints_once_and_is_saved_at_the_next_checkpoint() -> void:
	if not _guard():
		return
	var game := _with_pack(_boot())
	_start(game)
	_drop_to(game, 1)
	assert_true(game.set_paused(true).accepted)
	var entry: Dictionary = _floor(game)[0]
	var exact: FloorLoot.Entry = game._v101._floor.find(entry["floor_id"])
	var counter := _counter(game)
	var stored := _stored_texts()
	var gold := _gold(game)
	var victim: StringName = _bronze_in_pack(game)[0]
	var sold := _salvage_now(game, victim)
	assert_eq(sold, {"accepted": true, "reason": &"ok", "gold": 1, "cogs": 1})
	assert_eq(_gold(game), gold + 1 + 20, "Payout and first-salvage milestone, in one publication.")
	assert_true(_milestones(game).has("ms.first_salvage"))
	assert_eq(_salvage_now(game, victim).reason, &"salvage_stale")
	var revision := game._v101.revision()
	var picked := game.pick_up_floor_loot(entry["floor_id"])
	assert_true(picked.accepted, str(picked))
	assert_eq(picked.item_instance_id, "item_%d" % counter)
	assert_eq(game._v101.revision(), revision + 1)
	var owned := game._v101.item(StringName(picked.item_instance_id))
	assert_eq(owned.template_id(), exact.template_id)
	assert_eq(owned.quality_id(), exact.quality_id)
	assert_eq(V101ProfileRuntime._inspection_roll_rows(owned.main_stats()),
		V101ProfileRuntime._inspection_roll_rows(exact.main))
	assert_eq(V101ProfileRuntime._inspection_roll_rows(owned.affixes()),
		V101ProfileRuntime._inspection_roll_rows(exact.affixes))
	assert_eq(_pack(game).size(), PACK)
	assert_eq(_stored_texts(), stored, "No disk write per click during a run.")
	assert_eq(game.pick_up_floor_loot(entry["floor_id"]).reason, &"floor_item_gone")
	assert_eq(_counter(game), counter + 1)
	assert_true(game.return_to_menu().accepted)
	assert_true(_stored_row(game)["inventory"].has(picked.item_instance_id))
	assert_false(_stored_row(game)["inventory"].has(String(victim)))
	assert_eq(game.pick_up_floor_loot(entry["floor_id"]).reason, &"invalid_state")
	game = _reopen(game)
	assert_true(game._v101.inventory_ids().has(StringName(picked.item_instance_id)))


func test_pick_up_all_takes_the_oldest_until_the_pack_is_full() -> void:
	if not _guard():
		return
	var game := _with_pack(_boot())
	_start(game)
	_drop_to(game, 3)
	var rows := _floor(game)
	for index: int in 2:
		assert_true(_salvage_now(game, _bronze_in_pack(game)[0]).accepted)
	var counter := _counter(game)
	var all := game.pick_up_all_floor_loot()
	assert_eq([all.accepted, all.reason, all.picked, all.left], [true, &"ok", 2, rows.size() - 2])
	assert_eq(_floor(game), rows.slice(2))
	assert_eq(_pack(game).slice(-2), ["item_%d" % counter, "item_%d" % (counter + 1)])
	assert_eq(String(game._v101.item(StringName("item_%d" % counter)).template_id()), rows[0]["template_id"])
	game.return_to_menu()


func test_floor_survives_death_and_retry_and_stale_confirmation_does_not() -> void:
	if not _guard():
		return
	var game := _with_pack(_boot())
	_start(game)
	_drop_to(game, 1)
	var rows := _floor(game)
	var id := _bronze_in_pack(game)[0]
	var offer := _request(game, id)
	assert_true(offer.accepted, str(offer))
	_die(game)
	assert_eq(_floor(game), rows)
	assert_eq(game.pick_up_floor_loot(rows[0]["floor_id"]).reason, &"invalid_state")
	assert_eq(_salvage_now(game, id).reason, &"salvage_stale")
	assert_true(game.retry().accepted)
	assert_eq(_floor(game), rows)
	assert_eq(game.confirm_pack_salvage(offer.action_id).reason, &"salvage_stale")
	assert_true(game._v101.inventory_ids().has(id))
	game.return_to_menu()


func test_bronze_is_one_click_and_silver_needs_the_confirmation_in_menu_and_run() -> void:
	if not _guard():
		return
	var made := _with_silver()
	var game: MvpGame = made[0]
	var silver: StringName = made[1]
	assert_true(_quote(game, silver)["needs_confirmation"])
	assert_false(_quote(game, &"item_2")["needs_confirmation"])
	assert_eq(_salvage_now(game, silver), {"accepted": false, "reason": &"confirmation_required", "gold": 0, "cogs": 0})
	assert_eq(game.salvage_pack_now(&"item_2", game._v101.selected_id(), game._v101.revision() - 1).reason,
		&"salvage_stale", "The menu revision must match exactly.")
	assert_true(_salvage_now(game, &"item_2").accepted)
	assert_false(_stored_row(game)["inventory"].has("item_2"), "Menu salvage stays durable.")
	_start(game)
	var revision := game._v101.revision()
	assert_eq(_salvage_now(game, silver).reason, &"confirmation_required")
	var offer := game.request_pack_salvage(silver, game._v101.selected_id(), 0)
	assert_true(offer.accepted, "A run ignores the revision: " + str(offer))
	_kill_until_rewards(game, 2)
	assert_ne(game._v101.revision(), revision)
	var gold := _gold(game)
	assert_true(game.confirm_pack_salvage(offer.action_id).accepted)
	assert_false(game._v101.inventory_ids().has(silver))
	assert_eq(_gold(game), gold + 2)
	assert_eq(game.confirm_pack_salvage(offer.action_id).reason, &"salvage_stale")
	game.return_to_menu()


func test_run_salvage_counts_for_the_bounty_and_a_swapped_item_is_refused() -> void:
	if not _guard():
		return
	var game := _boot(1, func(row: Dictionary) -> void:
		var block: Dictionary = row["loop"]["bounties"]
		block["serial"] = 9
		block["active"] = [_card(1, "salvager", 3), _card(2, "unbroken", 50), _card(3, "prospector", 30000)])
	_start(game)
	var weapons := game._v101.inventory_ids()
	var incoming: StringName = &""
	for id: StringName in weapons:
		if game._v101.can_swap_live_weapon(game._v101.equipped_items()[&"weapon"], id):
			incoming = id
			break
	assert_ne(incoming, &"")
	var other: StringName = weapons.filter(func(id: StringName) -> bool: return id != incoming)[0]
	var offer := _request(game, incoming)
	assert_true(offer.accepted, str(offer))
	assert_true(game.request_live_weapon_swap(game.live_weapon_swap_view(incoming)).accepted)
	assert_eq(game.confirm_pack_salvage(offer.action_id).reason, &"weapon_swap_pending")
	assert_eq(_salvage_now(game, incoming).reason, &"weapon_swap_pending")
	assert_true(_win_until(game, func() -> bool:
		return game._v101.equipped_items()[&"weapon"] == incoming))
	assert_eq(_salvage_now(game, incoming).reason, &"salvage_stale", "An equipped item left the Pack.")
	assert_true(_salvage_now(game, other).accepted)
	assert_eq(_row(game)["loop"]["bounties"]["active"][0]["progress"], 1)
	assert_true(game.return_to_menu().accepted)
	assert_eq(_stored_row(game)["loop"]["bounties"]["active"][0]["progress"], 1)


func test_floor_is_cleared_when_the_run_moves_to_another_area() -> void:
	if not _guard():
		return
	var game := _with_pack(_boot(30, _boss_next))
	_start(game)
	_drop_to(game, 1)
	var first: int = _floor(game)[0]["floor_id"]
	assert_true(_win_until(game, func() -> bool: return game._running_area_id() != &"area_01", 40000),
		"advance")
	for row: Dictionary in _floor(game):
		assert_gt(row["floor_id"], first, "Only drops of the new area remain.")
	assert_null(game._v101._floor.find(first))
	game.return_to_menu()


func test_floor_survives_farm_cycles() -> void:
	if not _guard():
		return
	var game := _with_pack(_boot(1, _area_01_cleared))
	assert_true(game.select_area(&"area_01").accepted)
	_start(game)
	assert_true(game.director.run.farm)
	_drop_to(game, 1)
	var first: Dictionary = _floor(game)[0]
	var cycle := game.director.run.cycle
	assert_true(_win_until(game, func() -> bool: return game.director.run.cycle > cycle, 40000), "next cycle")
	assert_eq(_floor(game)[0], first)
	game.return_to_menu()


class TamperingStager extends V101W2RewardComposer.Stager:
	var tamper := false
	var refused := 0

	func stage(profile: Dictionary, owner: V101ProfileItems, claims: Array[Dictionary],
			table: LevelingTable, draws: RandomNumberGenerator, diag: ValidationResult) -> V101ProfileRuntime.MemoryRewardBatch:
		var batch := super.stage(profile, owner, claims, table, draws, diag)
		if batch != null and tamper:
			refused += batch.lost_offers.entries().size()
			batch.profile["characters"][String(profile["last_character_id"])]["attempt_counter"] += 1
		return batch


func _pilot(catalog: Dictionary) -> V101ConquestRewards.Pilot:
	var diag := ValidationResult.new()
	var pilot := V101ConquestRewards.create_w2_equipment_pilot(catalog,
		V101W2TrialRewardContent.family_weights(), diag, V101W2WearableContent.slot_weights())
	assert_not_null(pilot, diag.summary())
	return pilot


func test_a_rejected_reward_step_adds_nothing_to_the_floor() -> void:
	if not _guard():
		return
	var game := _with_pack(_boot())
	_close(game)
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	var runtime := V101ProfileRuntime.create_playtest(policy, diag)
	var stager := TamperingStager.new(_pilot(policy.catalog(diag)))
	stager.tamper = true
	assert_true(runtime.bind_playtest_memory_rewards(stager, diag), diag.summary())
	game = MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(game)
	assert_true(game.initialize().has_profile())
	game.clock().set_process(false)
	_start(game)
	assert_true(_win_until(game, func() -> bool: return stager.refused > 0, 40000), "a refused drop")
	assert_eq(_floor(game), [] as Array[Dictionary])
	assert_eq(_row(game)["reward_claim_ids"], [])
	game.return_to_menu()


func test_capturing_a_lost_offer_changes_neither_the_batch_nor_the_draws() -> void:
	if not _guard():
		return
	var game := _with_pack(_boot())
	var profile := game._v101.snapshot()
	var diag := ValidationResult.new()
	var catalog := game._v101._catalog
	var items := V101ItemWireCodec.decode(profile, catalog, diag)
	var character := String(game._v101.selected_id())
	var attempt := 1
	profile["characters"][character]["attempt_counter"] = attempt
	var claims: Array[Dictionary] = []
	for index: int in 12:
		claims.append({"actor_id": index + 1, "character_id": StringName(character), "attempt_id": attempt,
			"spawn_id": StringName("w1c0s%d" % index), "profile_id": &"grunt", "scale_wave": 1,
			"farm": false, "origin_family": &""})
	var results: Array[Dictionary] = []
	var lost := V101ConquestRewards.W2LostCapture.new()
	for capture: V101ConquestRewards.W2LostCapture in [null, lost]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var staged := V101ConquestRewards.stage(profile, items, claims, ExpFixtureData.w1_table(),
			_pilot(catalog), rng, diag, null, capture)
		assert_false(staged.is_empty(), diag.summary())
		results.append(staged)
	assert_eq(results[0]["profile"], results[1]["profile"])
	assert_eq(results[0]["events"], results[1]["events"])
	assert_eq(results[0]["rng_state"], results[1]["rng_state"])
	assert_gt(lost.entries().size(), 0)


func test_a_floor_entry_lies_where_its_enemy_died() -> void:
	if not _guard():
		return
	var game := _with_pack(_boot())
	_start(game)
	var checked: Array[Vector2] = []
	for index: int in 40000:
		if checked.size() >= 3 or game.app_state != MvpGame.AppState.RUNNING:
			break
		var target: CombatantSnapshot = null
		for actor: CombatantSnapshot in game.snapshot().actors:
			if actor.team == Combatant.Team.ENEMY:
				target = actor
				break
		var floor_before := _floor(game).size()
		var rewards_before := _count_events("enemy_reward")
		if target != null:
			_strike(game, game._player, target.actor.actor)
		game.step()
		game.advance_loop(0.0)
		if target != null and _floor(game).size() == floor_before + 1 \
				and _count_events("enemy_reward") == rewards_before + 1:
			assert_eq(_floor(game).back()["position"], target.actor.position)
			checked.append(target.actor.position)
	assert_eq(checked.size(), 3, "Three drops with a known victim.")
	assert_true(checked.any(func(position: Vector2) -> bool: return position != checked[0]))
	game.return_to_menu()


## Everything a refused command must leave alone.
func _holdings(game: MvpGame) -> Dictionary:
	var row := _row(game)
	return {"pack": row["inventory"].duplicate(), "wallet": row["wallet"].duplicate(),
		"floor": _floor(game), "counter": _counter(game), "revision": game._v101.revision()}


func _try_all_commands(game: MvpGame, seen: Array) -> void:
	var before := _holdings(game)
	if before["floor"].is_empty():
		return
	var victim := _bronze_in_pack(game)[0]
	seen.append([game.pick_up_floor_loot(before["floor"][0]["floor_id"]).reason,
		game.pick_up_all_floor_loot().reason, _salvage_now(game, victim).reason])
	assert_eq(_holdings(game), before)


const BUSY := [&"invalid_state", &"invalid_state", &"run_transition_busy"]


func test_commands_from_a_reward_listener_are_refused() -> void:
	if not _guard():
		return
	var game := _with_pack(_boot())
	_start(game)
	_drop_to(game, 1)
	# One free place, so a command that got through would change something.
	assert_true(_salvage_now(game, _bronze_in_pack(game)[0]).accepted)
	var seen: Array = []
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.get("type") == "enemy_reward":
			_try_all_commands(game, seen))
	_kill_until_rewards(game, _count_events("enemy_reward") + 1)
	assert_false(seen.is_empty())
	for reasons: Array in seen:
		assert_eq(reasons, BUSY)
	game.return_to_menu()


func test_commands_from_a_loop_events_listener_are_refused() -> void:
	if not _guard():
		return
	var game := _with_pack(_boot())
	var seen: Array = []
	game._v101.loop_events.connect(func(_batch: Array[Dictionary]) -> void:
		_try_all_commands(game, seen))
	_start(game)
	_drop_to(game, 1)
	var from_reward := seen.size()
	assert_gt(from_reward, 0, "The first kill pays a milestone inside the reward step.")
	# The first-salvage milestone is announced from inside the salvage command itself.
	assert_true(_salvage_now(game, _bronze_in_pack(game)[0]).accepted)
	assert_eq(seen.size(), from_reward + 1)
	for reasons: Array in seen:
		assert_eq(reasons, BUSY)
	game.return_to_menu()


func test_a_rejected_candidate_leaves_everything_untouched() -> void:
	if not _guard():
		return
	var game := _with_pack(_boot())
	_start(game)
	_drop_to(game, 1)
	assert_true(game.set_paused(true).accepted)
	var victim := _bronze_in_pack(game)[0]
	assert_true(_salvage_now(game, victim).accepted)
	var before := _holdings(game)
	var row := _row(game).duplicate(true)
	game.profile_store.candidate_validator = func(_data: Dictionary) -> ValidationResult:
		var refused := ValidationResult.new()
		refused.add(ValidationResult.CODE_OUT_OF_RANGE, "test", "checkpoint", "Refused.")
		return refused
	var picked := game.pick_up_floor_loot(before["floor"][0]["floor_id"])
	assert_eq([picked.accepted, picked.reason], [false, &"invalid_state"])
	assert_eq(game.pick_up_all_floor_loot().picked, 0)
	assert_eq(_salvage_now(game, _bronze_in_pack(game)[0]).reason, &"salvage_not_saved")
	assert_eq(_holdings(game), before)
	assert_eq(_row(game), row)
	game.profile_store.candidate_validator = Callable()
	assert_true(game.pick_up_floor_loot(before["floor"][0]["floor_id"]).accepted)
	game.return_to_menu()


func test_a_refused_loop_write_keeps_the_salvage_and_its_payout() -> void:
	if not _guard():
		return
	var game := _boot()
	_start(game)
	assert_true(game.set_paused(true).accepted)
	var character := String(game._v101.selected_id())
	game.profile_store.candidate_validator = func(data: Dictionary) -> ValidationResult:
		var result := ValidationResult.new()
		if data["characters"][character]["collection"]["milestones"].has("ms.first_salvage"):
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "test", "collection", "Refused.")
		return result
	var gold := _gold(game)
	assert_true(_salvage_now(game, &"item_2").accepted)
	assert_false(_pack(game).has("item_2"))
	assert_eq(_gold(game), gold + 1)
	assert_false(_milestones(game).has("ms.first_salvage"))
	assert_eq(_unlock_events("ms.first_salvage"), 0)
	game.profile_store.candidate_validator = Callable()
	assert_true(game.return_to_menu().accepted)
	assert_false(_stored_row(game)["inventory"].has("item_2"))


func test_run_salvage_at_the_wallet_limit_keeps_the_item() -> void:
	if not _guard():
		return
	var limit := str(SaveWireNumbers.MAX_SAFE_INTEGER)
	var game := _boot(1, func(row: Dictionary) -> void: row["wallet"] = {"gold": limit, "cogs": "0"})
	_start(game)
	var before := _holdings(game)
	assert_eq(_salvage_now(game, &"item_2").reason, &"salvage_wallet_limit")
	var offer := _request(game, &"item_2")
	assert_eq(game.confirm_pack_salvage(offer.action_id).reason, &"salvage_wallet_limit")
	assert_eq(_holdings(game), before)
	game.return_to_menu()


func test_changes_during_a_boundary_write_survive_and_are_saved_next() -> void:
	if not _guard():
		return
	var game := _with_pack(_boot())
	_start(game)
	_drop_to(game, 1)
	assert_true(game.set_paused(true).accepted)
	var victim := _bronze_in_pack(game)[0]
	assert_true(game._v101.checkpoint_current_async())
	assert_true(game.profile_store.has_pending_async())
	assert_true(_salvage_now(game, victim).accepted)
	var gold := _gold(game)
	assert_true(game._v101.checkpoint_current_async())
	assert_true(game.profile_store.has_pending_async())
	var picked := game.pick_up_floor_loot(_floor(game)[0]["floor_id"])
	assert_true(picked.accepted, str(picked))
	assert_false(_pack(game).has(String(victim)))
	assert_true(_pack(game).has(picked.item_instance_id))
	assert_false(_stored_row(game)["inventory"].has(picked.item_instance_id), "Written before the pickup.")
	assert_true(game.request_focus_checkpoint().succeeded())
	var stored := _stored_row(game)
	assert_true(stored["inventory"].has(picked.item_instance_id))
	assert_false(stored["inventory"].has(String(victim)))
	assert_eq(int(stored["wallet"]["gold"]), gold)
	game.return_to_menu()


func test_a_confirmation_from_the_previous_area_is_refused() -> void:
	if not _guard():
		return
	var game := _boot(30, _boss_next)
	_start(game)
	var offer := _request(game, &"item_2")
	assert_true(offer.accepted, str(offer))
	assert_true(_win_until(game, func() -> bool: return game._running_area_id() != &"area_01", 40000),
		"advance")
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(game.confirm_pack_salvage(offer.action_id).reason, &"salvage_stale")
	assert_true(game._v101.inventory_ids().has(&"item_2"))
	game.return_to_menu()


func test_disabled_auto_pickup_leaves_roll_for_manual_pickup_with_pack_space() -> void:
	if not _guard():
		return
	var game := _boot()
	game._v101.configure_pickup({"enabled": false})
	var before := _pack(game).size()
	_start(game)
	_drop_to(game, 1)
	assert_eq(_pack(game).size(), before)
	var entry: Dictionary = _floor(game)[0]
	assert_true(game.pick_up_floor_loot(entry.floor_id).accepted)
	assert_eq(_pack(game).size(), before + 1)
	assert_true(game.return_to_menu().accepted)


func test_live_wearable_round_trip_uses_the_same_instance_and_weapon() -> void:
	if not _guard():
		return
	var game := _boot()
	_start(game)
	var find_gear := func() -> Dictionary:
		for row: Dictionary in game.get_read_model().inventory:
			if row.slot_id != "weapon":
				return row
		return {}
	assert_true(_win_until(game, func() -> bool: return not find_gear.call().is_empty(), 20000))
	var gear: Dictionary = find_gear.call()
	if gear.is_empty():
		return
	var weapon := game._v101.weapon_family()
	var slot := StringName(gear.slot_id)
	var open_revision := game._v101.revision()
	var equip := game.capture_live_wearables()
	assert_true(equip.is_valid())
	assert_true(_win_until(game, func() -> bool: return game._v101.revision() > open_revision))
	assert_false(game.equip(gear.item_instance_id, open_revision).accepted)
	assert_true(equip.call(&"equip", StringName(gear.item_instance_id)).accepted)
	assert_true(_win_until(game, func() -> bool: return game._v101.equipped_items().has(slot), 300))
	assert_eq(String(game._v101.equipped_items().get(slot, "")), gear.item_instance_id)
	assert_false(equip.call(&"unequip", slot).accepted, "The old panel cannot remove newly equipped gear.")
	var take_off := game.capture_live_wearables()
	assert_true(take_off.call(&"unequip", slot).accepted)
	assert_true(_win_until(game, func() -> bool: return not game._v101.equipped_items().has(slot), 300))
	assert_true(game._v101.inventory_ids().has(StringName(gear.item_instance_id)))
	assert_false(equip.call(&"equip", StringName(gear.item_instance_id)).accepted, "Same IDs, different equipment generation.")
	assert_eq(game._v101.weapon_family(), weapon)
	assert_true(game.return_to_menu().accepted)


## Prepare an actual two-area fallback with controlled existing rolled offers on the volatile floor.
func _death_floor_fixture() -> Dictionary:
	var game := _boot(30, func(row: Dictionary) -> void:
		_area_01_cleared(row)
		row["loop"]["bounties"].merge({"chest_queue": [{"chest_id": "chest_1",
			"band": 1, "source": "bounty"}], "chest_serial": 1}, true))
	assert_true(game.bounty_command(&"open_chest", "chest_1", game._v101.selected_id(),
		game._v101.revision()).accepted)
	var silver: V101ItemInstance = game._v101.item(game._v101.inventory_ids().back())
	assert_eq(silver.quality_id(), &"silver")
	game = _with_pack(game)
	assert_true(game.select_area(&"area_02").accepted)
	assert_true(game.set_loop_settings({"retry_limit": 0}).accepted)
	_start(game)
	var bronze: V101ItemInstance = game._v101.item(_bronze_in_pack(game)[0])
	var rejected := _add_floor_roll(game, bronze)
	var eligible := _add_floor_roll(game, silver)
	var overflow := _add_floor_roll(game, silver)
	assert_true(_salvage_now(game, bronze.instance_id()).accepted)
	assert_eq(_pack(game).size(), PACK - 1)
	game._v101.configure_pickup({"enabled": true, "grade": 1, "tier": 1})
	return {"game": game, "rejected": rejected, "eligible": eligible, "overflow": overflow}


func _add_floor_roll(game: MvpGame, item: V101ItemInstance) -> FloorLoot.Entry:
	var entry := FloorLoot.Entry.new()
	entry.character_id = game._v101.selected_id()
	entry.template_id = item.template_id()
	entry.quality_id = item.quality_id()
	entry.main.assign(item.main_stats())
	entry.affixes.assign(item.affixes())
	game._v101._floor.add(entry)
	return entry


func test_death_fallback_admits_only_eligible_floor_roll_once() -> void:
	if not _guard():
		return
	var fixture := _death_floor_fixture()
	var game: MvpGame = fixture.game
	var counter := _counter(game)
	var owner := game._v101.selected_id()
	var item_id := StringName("item_%d" % counter)
	_die(game)
	assert_eq(game.pick_up_floor_loot(fixture.eligible.floor_id).reason, &"invalid_state")
	assert_eq(_counter(game), counter)
	game.advance_loop(0.0)
	assert_eq(game.selected_area_id, &"area_01")
	assert_eq(game._v101.selected_id(), owner)
	assert_eq(_counter(game), counter + 1)
	assert_eq(_pack(game).size(), PACK)
	assert_eq(_floor(game).size(), 0)
	var admitted := game._v101.item(item_id)
	assert_not_null(admitted)
	if admitted != null:
		var expected: FloorLoot.Entry = fixture.eligible
		assert_eq(admitted.template_id(), expected.template_id)
		assert_eq(admitted.quality_id(), expected.quality_id)
		assert_eq(V101ProfileRuntime._inspection_roll_rows(admitted.main_stats()),
			V101ProfileRuntime._inspection_roll_rows(expected.main))
		assert_eq(V101ProfileRuntime._inspection_roll_rows(admitted.affixes()),
			V101ProfileRuntime._inspection_roll_rows(expected.affixes))
	assert_true(_stored_row(game)["inventory"].has(String(item_id)))


func _block_fallback_reservation(game: MvpGame, attempt: int) -> Array[int]:
	var reservation_writes: Array[int] = [0]
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase != "after_temp_write":
			return false
		var staged: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY + "profile.json.tmp"))
		if int(staged["characters"][String(game._v101.selected_id())]["attempt_counter"]) == attempt:
			return false
		reservation_writes[0] += 1
		return true
	return reservation_writes


func test_death_fallback_retry_after_checkpoint_and_reservation_failure() -> void:
	if not _guard():
		return
	var fixture := _death_floor_fixture()
	var game: MvpGame = fixture.game
	var counter := _counter(game)
	var attempt := game.session.attempt_id()
	var item_id := "item_%d" % counter
	_die(game)
	_block_saves()
	game.advance_loop(0.0)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_eq(game.selected_area_id, &"area_02")
	assert_eq(game.session.attempt_id(), attempt)
	assert_false(_stored_row(game)["inventory"].has(item_id))
	assert_eq(_counter(game), counter + 1, "The same in-memory item is retained for retry.")
	assert_eq(_floor(game).map(func(row: Dictionary) -> int: return row.floor_id),
		[fixture.rejected.floor_id, fixture.overflow.floor_id])
	_unblock_saves()
	var reservation_writes := _block_fallback_reservation(game, attempt)
	for frame: int in 12:
		game.advance_loop(FRAME)
	assert_eq(reservation_writes[0], 1, "The departure committed and the reservation alone was refused.")
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_eq(game.selected_area_id, &"area_02")
	assert_eq(game.session.attempt_id(), attempt)
	assert_true(_stored_row(game)["inventory"].has(item_id))
	assert_eq(_counter(game), counter + 1)
	game.profile_store.fault_hook = Callable()
	_wait_countdown(game)
	assert_eq(game.selected_area_id, &"area_01")
	assert_eq(game.session.attempt_id(), attempt + 1)
	assert_eq(_counter(game), counter + 1, "Neither fallback retry may mint a second item.")
	game = _reopen(game)
	assert_eq(_counter(game), counter + 1)
	assert_true(_pack(game).has(item_id))
	assert_eq(_floor(game).size(), 0)


func test_death_fallback_leaves_floor_unadmitted_when_auto_pickup_is_disabled() -> void:
	if not _guard():
		return
	var game: MvpGame = _death_floor_fixture().game
	var counter := _counter(game)
	game._v101.configure_pickup({"enabled": false})
	_die(game)
	game.advance_loop(0.0)
	assert_eq(game.selected_area_id, &"area_01")
	assert_eq(_counter(game), counter)
	assert_eq(_pack(game).size(), PACK - 1)
	assert_eq(_floor(game).size(), 0)


func test_death_fallback_refuses_a_stale_generation_and_departure_is_cold_safe() -> void:
	if not _guard():
		return
	var game: MvpGame = _death_floor_fixture().game
	var counter := _counter(game)
	var attempt := game.session.attempt_id()
	_die(game)
	var current := game.loop.pending_command().duplicate()
	var stale := current.duplicate()
	stale["fallback_generation"] = game.session.generation() - 1
	game.loop.hold(stale)
	for frame: int in 12:
		game.advance_loop(FRAME)
	assert_eq(game.selected_area_id, &"area_02")
	assert_eq(game.session.attempt_id(), attempt)
	assert_eq(_counter(game), counter)
	if game.app_state != MvpGame.AppState.FAILED:
		return
	game.loop.hold(current)
	_block_saves()
	for frame: int in 12:
		game.advance_loop(FRAME)
	assert_eq(_counter(game), counter + 1, "The live attempt keeps the staged admission.")
	assert_eq(_stored_record(game)["last_area"], "area_02", "The source remains cold-resumable.")
	_unblock_saves()
	game = _reopen(game)
	assert_eq(_counter(game), counter, "Only the previous complete snapshot survived.")
	assert_eq(game.loop.resume_area(), &"area_02")
	assert_eq(_floor(game).size(), 0)

func test_death_fallback_keeps_the_committed_item_on_cold_reopen_after_a_refused_reservation() -> void:
	if not _guard():
		return
	var game: MvpGame = _death_floor_fixture().game
	var counter := _counter(game)
	var attempt := game.session.attempt_id()
	var item_id := "item_%d" % counter
	_die(game)
	var reservation_writes := _block_fallback_reservation(game, attempt)
	game.advance_loop(0.0)
	assert_eq(reservation_writes[0], 1)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	game = _reopen(game)
	assert_eq(_counter(game), counter + 1)
	assert_true(_pack(game).has(item_id))
	assert_eq(game.loop.resume_area(), &"area_02")
	assert_eq(_floor(game).size(), 0)
	assert_eq(game._v101.selected_attempt_counter(), attempt)
	assert_true(game.select_area(&"area_02").accepted)
	_start(game)
	_die(game)
	game.advance_loop(0.0)
	assert_eq(game.selected_area_id, &"area_01")
	assert_eq(_counter(game), counter + 1, "The cold retry has no floor entry to re-admit.")
	assert_true(_stored_row(game)["inventory"].has(item_id))


func test_manual_retry_preserves_death_fallback_pickup_during_the_hold() -> void:
	if not _guard():
		return
	var fixture := _death_floor_fixture()
	var game: MvpGame = fixture.game
	var counter := _counter(game)
	var attempt := game.session.attempt_id()
	var item_id := "item_%d" % counter
	_die(game)
	_block_saves()
	var refused := game.retry()
	_unblock_saves()
	assert_eq([refused.accepted, refused.reason], [false, &"save_failed"])
	assert_eq(game.selected_area_id, &"area_02")
	assert_eq(game.session.attempt_id(), attempt)
	assert_eq(_counter(game), counter + 1, "Retry before any frame stages the exact same admission.")
	assert_false(_stored_row(game)["inventory"].has(item_id))
	assert_true(game.loop.pending_command().is_empty(), "The automatic hold is still active.")
	var held: Dictionary = game.loop.capture().command
	var stale := held.duplicate()
	stale["attempt"] = attempt - 1
	game.loop.hold(stale)
	var stale_result := game.retry()
	assert_eq([stale_result.accepted, stale_result.reason], [false, &"stale_scope"])
	assert_eq(game.selected_area_id, &"area_02")
	game.loop.hold(held)
	assert_true(game.retry().accepted, "Explicit Retry can retry the durable departure during the hold.")
	assert_eq(game.selected_area_id, &"area_01")
	assert_eq(game.session.attempt_id(), attempt + 1)
	assert_eq(_counter(game), counter + 1)
	assert_eq(_pack(game).size(), PACK)
	assert_true(_stored_row(game)["inventory"].has(item_id))
	assert_eq(_floor(game).size(), 0)
