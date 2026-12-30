extends "res://tests/integration/V101_W1_ACTIONS/v101_entry_case.gd"
## Live weapon swaps, Pack pointer swaps, previews and the projectile log of the real scene.


const PackPopup = preload("res://game/presentation/screens/inventory/pack_popup.gd")


func _pin_pack_cell(main: Control, cell_name: String) -> void:
	var cell := _button(main, cell_name)
	if cell == null:
		return
	var item_id := String(cell.get_meta("item_id", ""))
	assert_false(item_id.is_empty(), cell_name)
	var popup := main.get("_pack_popup") as Control
	var pinned := String(PackPopup.focus_anchor(popup).get("pinned_id", ""))
	if pinned == item_id:
		return
	if not pinned.is_empty():
		await _push_escape(main) # A pinned card can overlap the intended cell.
		assert_eq(main.get("_pack_popup"), popup)
		assert_eq(PackPopup.focus_anchor(popup).get("pinned_id"), "")
	await _mouse_click_step(main, cell_name)
	assert_eq(PackPopup.focus_anchor(popup).get("pinned_id"), item_id)


func test_live_weapon_true_sword_recovery_keeps_reward_earned_after_request_then_cold_reopens() -> void:
	if not _prepare_default_test():
		return
	var v1 := _hashes(DEFAULT_V1)
	var main := _start_live_weapon_scene(&"sword")
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var foe := _live_wave_body(game, 24.0)
	assert_not_null(foe)
	var started := _first_typed_start(game, &"sword")
	assert_not_null(started)
	if started == null:
		return
	var scope := [game.session.generation(), game.session.attempt_id(), game.director.run.wave, game.director.player.actor_id]
	var host := game.session.host()
	var actor := host.actor_state(game.director.player)
	var source: WarriorController = (host.get("_sources") as Array)[0]
	var initial_sequence: int = source.get("_next_sequence")
	var seen := _watch_live_swaps(game)
	var ticket := _wire_live_swap(game, &"item_2")
	var before := _hashes(DEFAULT_V2)
	assert_false(ticket.is_empty())
	assert_true(_wire_live_swap(game, &"not_a_bag_item").is_empty())
	assert_false(game.equip("item_2", runtime.revision()).accepted, "Generic Pack operation stays menu-only before C.")
	var accepted := _ask_live_swap(game, ticket)
	assert_eq(accepted.reason, &"queued_for_step")
	assert_eq(_ask_live_swap(game, ticket).reason, &"weapon_swap_pending")
	assert_eq(_hashes(DEFAULT_V2), before, "Click/queue must not write or change loadout.")
	while host.tick() <= started.release_tick:
		game.step()
	assert_eq(seen.size(), 0, "Old genuine action recovery still owns the foreground.")
	assert_eq(runtime.weapon_family(), &"sword")
	var earned := runtime.snapshot()
	assert_gt(int(earned.characters.char_1.exp), 0)
	assert_true(earned.item_instances.has("item_3"))
	assert_eq(_wire_live_swap(game, &"item_2"), ticket, "Unrelated XP/loot does not invalidate a displayed weapon view.")
	assert_eq(_hashes(DEFAULT_V2), before)
	var max_hp := actor.max_hp()
	_step_to_live_outcome(game, seen)
	assert_eq(seen[0].id, accepted.action_id)
	assert_true(seen[0].accepted)
	assert_eq(seen[0].tick, started.end_tick + 1)
	assert_eq(seen[0].family, "wand")
	assert_eq([game.session.generation(), game.session.attempt_id(), game.director.run.wave, game.director.player.actor_id], scope)
	assert_true(host.actor_state(game.director.player) == actor)
	assert_eq(actor.max_hp(), max_hp)
	assert_eq([actor.final_stats().physical_atk, actor.final_stats().magic_atk], [100, 105])
	assert_eq(game.snapshot().find(game.director.player).attack_range, 300.0)
	assert_true((host.get("_sources") as Array)[0] == source)
	assert_true(bool(source.get("_hold_at_typed_reach")))
	assert_gte(int(source.get("_next_sequence")), initial_sequence)
	var committed := runtime.snapshot()
	assert_eq(committed.characters.char_1.exp, earned.characters.char_1.exp)
	assert_eq(committed.characters.char_1.mastery_by_family, earned.characters.char_1.mastery_by_family)
	assert_eq(committed.item_instances, earned.item_instances)
	assert_eq(committed.characters.char_1.equipment.weapon, "item_2")
	assert_has(committed.characters.char_1.inventory, "item_1")
	assert_eq(_store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data(), committed)
	assert_false(runtime.has_checkpoint_changes(), "One swap promotion coalesces already earned dirty state.")
	assert_eq(_ask_live_swap(game, ticket).reason, &"stale_weapon_view")
	assert_true(game.return_to_menu().accepted)
	main.free()
	var reopened := _open_default()
	var loaded: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_eq(loaded.snapshot(), committed)
	assert_eq(_hashes(DEFAULT_V1), v1)


func test_live_weapon_actual_wand_flight_kill_preserves_old_credit_after_same_tick_sword_swap() -> void:
	if not _prepare_default_test():
		return
	var main := _start_live_weapon_scene(&"wand")
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var foe := _live_wave_body(game, 95.0)
	assert_not_null(foe)
	var old := _first_typed_start(game, &"wand")
	assert_not_null(old)
	if old == null:
		return
	var host := game.session.host()
	while host.tick() <= old.release_tick:
		game.step()
	assert_eq(host.bookkeeping_sizes().typed_flights, 1)
	var settled := _watch_live_swaps(game)
	var witness: Array[Dictionary] = []
	var facade: WeakRef = weakref(game)
	game.combat_events_resolved.connect(func(rows: Array[Dictionary]) -> void:
		for row: Dictionary in rows:
			if StringName(row.type) == SimEvent.ATTACK_HIT and int(row.get("action_instance_id", -1)) == old.action_sequence:
				var live: MvpGame = facade.get_ref()
				witness.append({"row": row, "family": live.get_read_model().weapon_family})
	)
	var request := _ask_live_swap(game, _wire_live_swap(game, &"item_1"))
	assert_true(request.accepted)
	_step_to_live_outcome(game, settled)
	assert_true(settled[0].accepted)
	assert_eq(settled[0].tick, old.end_tick + 1)
	assert_eq(runtime.weapon_family(), &"sword")
	assert_eq(runtime.selected_row().mastery_by_family.get("wand"), 10)
	assert_false(runtime.selected_row().mastery_by_family.has("sword"))
	assert_eq(runtime.selected_row().exp, 100)
	assert_eq(host.bookkeeping_sizes().typed_flights, 0)
	assert_eq(witness.size(), 1, "The post-step combat observer receives the old admitted impact.")
	if witness.size() == 1:
		assert_eq(witness[0].family, "sword")
		assert_eq(witness[0].row.origin_family_id, &"wand")
		assert_eq(witness[0].row.applied_damage, 40)


func test_live_weapon_early_failure_keeps_both_verified_copies_and_retries() -> void:
	_test_live_weapon_checkpoint_fault("after_temp_verify", false)


func test_live_weapon_late_failure_keeps_recoverable_prior_primary_and_retries() -> void:
	_test_live_weapon_checkpoint_fault("after_primary_to_backup", false)


func test_live_weapon_writer_holds_tick_accumulator_actor_and_lifecycle_through_real_hook() -> void:
	_test_live_weapon_checkpoint_fault("", true)


func test_live_weapon_failed_return_keeps_pending_but_success_cancels_exactly_once() -> void:
	if not _prepare_default_test():
		return
	var main := _start_live_weapon_scene(&"sword")
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var seen := _watch_live_swaps(game)
	var ticket := _wire_live_swap(game, &"item_2")
	var request := _ask_live_swap(game, ticket)
	assert_true(request.accepted)
	var tick := game.snapshot().tick
	game.profile_store.fault_hook = func(at: String) -> bool: return at == "after_temp_verify"
	assert_false(game.return_to_menu().accepted)
	assert_eq(game.snapshot().tick, tick)
	assert_eq(seen.size(), 0)
	assert_eq(_ask_live_swap(game, ticket).reason, &"weapon_swap_pending")
	game.profile_store.fault_hook = Callable()
	assert_true(game.return_to_menu().accepted)
	assert_eq(seen.size(), 1)
	assert_eq(seen[0].id, request.action_id)
	assert_false(seen[0].accepted)
	assert_eq(seen[0].state, MvpGame.AppState.MENU)
	assert_true(game.start_run(int(game.get_read_model().profile_revision)).accepted)
	assert_eq(game.get_read_model().weapon_family, "sword")
	assert_eq(_ask_live_swap(game, ticket).reason, &"stale_weapon_view")
	assert_eq(seen.size(), 1)


func test_live_weapon_full_pack_same_family_keeps_queued_action_and_aba_rejects_old_click() -> void:
	if not _prepare_default_test():
		return
	var catalog := V101W1BattleContent.item_catalog()
	var diag := ValidationResult.new()
	# Use an isolated test catalog solely so two genuine Sword instances can
	# carry different rolls; the production W1 Bronze starter range is fixed.
	var sword: V101ItemTemplate = catalog[&"w1_starter_sword"]
	sword.main_roll_rules = [ItemRollRule.create(&"bronze", &"", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 20, 25)]
	var store := ProfileSaveStore.create_v101(catalog, diag, DEFAULT_V2)
	var seed := V101ProfileBootstrap.initialize(store, 123, catalog)
	assert_true(seed.has_profile(), seed.diagnostics.summary())
	var setup := seed.snapshot.duplicate_data()
	var row: Dictionary = setup.characters.char_1
	row.inventory = ["item_2"]
	row.equipment = {"weapon": "item_1"}
	for i: int in range(3, V101ProfileItems.PACK_CAPACITY + 2):
		var id := "item_%d" % i
		var item: Dictionary = setup.item_instances.item_1.duplicate(true)
		item.instance_id = id
		if i == 3:
			item.main_stats[0].value = 25
		setup.item_instances[id] = item
		row.inventory.append(id)
	setup.next_item_counter = V101ProfileItems.PACK_CAPACITY + 2
	assert_eq(row.inventory.size(), V101ProfileItems.PACK_CAPACITY)
	var saved := store.save_snapshot(SaveSnapshot.create(setup))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	if not saved.succeeded():
		return
	var main := MAIN.instantiate() as Control
	main.set_script(W1SceneFixture)
	_default_mains.append(main)
	var runtime := V101ProfileRuntime.create(store, catalog, diag, V101ConquestRewards.create_representative_pilot(catalog, diag))
	assert_not_null(runtime, diag.summary())
	assert_true(main.call("inject_fixture", null, runtime), "Preserve the existing detached full-Pack W1 runtime.")
	add_child(main)
	var game: MvpGame = main.get("_game")
	assert_true(game.has_method(&"request_live_weapon_swap"))
	if not game.has_method(&"request_live_weapon_swap"):
		return
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	var foe := _live_wave_body(game, 24.0)
	assert_not_null(foe)
	if foe == null:
		return
	var host := game.session.host()
	var hero := game.director.player.duplicate_ref()
	var source: WarriorController = (host.get("_sources") as Array)[0]
	var view := _wire_live_swap(game, &"item_3")
	assert_true(_ask_live_swap(game, view).accepted)
	var scheduler: ActionScheduler = host.get("_scheduler")
	var installed: Dictionary = host.get("_bound_actions")[hero.actor_id]
	assert_eq(scheduler.submit(hero, foe.actor(), installed[&"w1_sword_active"]), &"")
	var settled := _watch_live_swaps(game)
	var step := game.step()
	assert_eq(settled.size(), 1)
	assert_true(settled[0].accepted)
	assert_eq(runtime.equipped_items().get(&"weapon"), &"item_3")
	assert_eq(runtime.inventory_ids().size(), V101ProfileItems.PACK_CAPACITY)
	assert_eq(runtime.inventory_ids()[1], &"item_1")
	assert_true((host.get("_sources") as Array)[0] == source)
	assert_eq(game.get_read_model().stats.physical_atk, 130, "Replace the rolled input and apply the Sword passive exactly once.")
	var preserved := step.events.filter(func(event: SimEvent) -> bool:
		return event.type == SimEvent.ACTION_STARTED and event.action_def_id == &"w1_sword_active")
	assert_eq(preserved.size(), 1, "Same family leaves the legitimate unstarted active selected, not the controller's normal.")
	assert_eq(scheduler.active_snapshot(hero).source_stats.physical_atk, 130)
	assert_eq(runtime.snapshot().item_instances, setup.item_instances)
	var before := _wire_live_swap(game, &"item_2")
	assert_true(_ask_live_swap(game, before).accepted)
	_step_to_live_outcome(game, settled, 2)
	assert_true(settled[1].accepted)
	assert_true(_ask_live_swap(game, _wire_live_swap(game, &"item_3")).accepted)
	_step_to_live_outcome(game, settled, 3)
	assert_true(settled[2].accepted)
	assert_eq(runtime.equipped_items().get(&"weapon"), &"item_3")
	assert_eq(runtime.inventory_ids().size(), V101ProfileItems.PACK_CAPACITY)
	var hashes := _hashes(DEFAULT_V2)
	assert_eq(_ask_live_swap(game, before).reason, &"stale_weapon_view")
	assert_eq(_hashes(DEFAULT_V2), hashes, "Old click cannot replay even when both physical item IDs are back in place.")
	assert_eq(_store_for_test_catalog(catalog).load_snapshot().snapshot.duplicate_data(), runtime.snapshot())


func test_live_weapon_pending_drops_on_real_defeat_without_a_swap_write_or_next_attempt_reuse() -> void:
	if not _prepare_default_test():
		return
	var main := _start_live_weapon_scene(&"sword")
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var seen := _watch_live_swaps(game)
	var view := _wire_live_swap(game, &"item_2")
	var req := _ask_live_swap(game, view)
	assert_true(req.accepted)
	var ordered: Array[String] = []
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase == "after_temp_verify":
			ordered.append("checkpoint")
		return false
	_force_return_scene_defeat(game)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_eq(seen.size(), 1)
	assert_false(seen[0].accepted)
	assert_eq(seen[0].id, req.action_id)
	assert_eq(seen[0].state, MvpGame.AppState.FAILED)
	assert_eq(ordered, ["checkpoint"], "Only the existing defeat checkpoint, no swap promotion.")
	assert_eq(runtime.weapon_family(), &"sword")
	assert_eq(_store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data(), runtime.snapshot())
	assert_true(game.retry().accepted)
	assert_eq(_ask_live_swap(game, view).reason, &"stale_weapon_view")
	assert_eq(seen.size(), 1)
	assert_eq(runtime.weapon_family(), &"sword")
	game.profile_store.fault_hook = Callable()


func test_live_weapon_one_write_consumes_proven_closed_receipts_after_failed_wave_checkpoint() -> void:
	if not _prepare_default_test():
		return
	var v1 := _hashes(DEFAULT_V1)
	var main := _start_live_weapon_scene(&"sword")
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var wall: Array[int] = [0]
	_bind_autosave_wall(game, wall)
	var failures := [0]
	var owner: WeakRef = weakref(game)
	game.profile_store.fault_hook = func(phase: String) -> bool:
		var live: MvpGame = owner.get_ref()
		if phase == "after_temp_verify" and live.director.run.wave == 1 and live.director.run.phase == ConquestRun.Phase.INTERMISSION:
			failures[0] += 1
			return true
		return false
	for i: int in 2400:
		if game.director.run.phase == ConquestRun.Phase.INTERMISSION:
			break
		game.step()
	assert_eq(failures, [1])
	assert_eq(game.director.run.wave, 1)
	assert_eq(game.director.run.phase, ConquestRun.Phase.INTERMISSION)
	var earned := runtime.snapshot()
	var prefix: int = runtime.get("_closed_receipt_prefix")
	assert_gt(prefix, 0)
	assert_eq(earned.characters.char_1.reward_claim_ids.size(), prefix)
	assert_eq(earned.characters.char_1.world_progress.areas.area_01.next_wave, 2)
	assert_eq(_store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data().characters.char_1.world_progress.areas.area_01.next_wave, 1)
	var writes := [0]
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase == "after_temp_verify":
			writes[0] += 1
		return false
	var seen := _watch_live_swaps(game)
	assert_true(_ask_live_swap(game, _wire_live_swap(game, &"item_2")).accepted)
	_step_to_live_outcome(game, seen)
	assert_true(seen[0].accepted)
	assert_eq(writes, [1])
	var persisted := _store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data()
	assert_eq(persisted.characters.char_1.reward_claim_ids, [])
	assert_eq(persisted.characters.char_1.exp, earned.characters.char_1.exp)
	assert_eq(persisted.characters.char_1.mastery_by_family, earned.characters.char_1.mastery_by_family)
	assert_eq(persisted.characters.char_1.world_progress, earned.characters.char_1.world_progress)
	assert_eq(persisted.item_instances, earned.item_instances)
	assert_eq(runtime.snapshot(), persisted)
	assert_false(runtime.has_checkpoint_changes())
	_auto_frame(game, wall, 30_000, 0.0)
	assert_eq(writes, [1], "No second timed checkpoint for the already accepted graph or receipt prefix.")
	assert_eq(_hashes(DEFAULT_V1), v1)
	game.profile_store.fault_hook = Callable()


func test_live_weapon_success_clears_the_failed_return_notice_after_the_pending_write() -> void:
	if not _prepare_default_test():
		return
	var main := _start_live_weapon_scene(&"sword")
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var outcomes := _watch_live_swaps(game)
	var pending := _ask_live_swap(game, _wire_live_swap(game, &"item_2"))
	assert_true(pending.accepted)
	game.profile_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	assert_false(game.return_to_menu().accepted)
	assert_true(game.save_notice.to_lower().contains("try return"))
	assert_eq(outcomes.size(), 0)
	assert_eq(runtime.weapon_family(), &"sword")
	game.profile_store.fault_hook = Callable()
	_step_to_live_outcome(game, outcomes)
	assert_eq(outcomes[0].id, pending.action_id)
	assert_true(outcomes[0].accepted)
	assert_eq(runtime.weapon_family(), &"wand")
	assert_false(runtime.has_checkpoint_changes())
	assert_eq(game.save_notice, "", "A completed whole-graph write clears only the earlier stale failure.")
	assert_eq(game.last_message, "Weapon swapped.")


func test_live_weapon_prepared_writer_cannot_heal_bound_actor_but_can_heal_other_actor() -> void:
	if not _prepare_default_test():
		return
	var main := _start_live_weapon_scene(&"sword")
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var host := game.session.host()
	var hero := game.director.player.duplicate_ref()
	var actor := host.actor_state(hero)
	var foe := _live_wave_body(game, 300.0)
	assert_not_null(foe)
	if foe == null:
		return
	var enemy := foe.actor()
	for target: ActorCombatState in [actor, foe.state]:
		var damage := DamageRequest.create_v101(target.actor(), target.actor(),
			StatBlock.create(1, target.final_stats().physical_def + 5, 0), DamageRequest.PHYSICAL, StatRegistry.BPS)
		assert_eq(target.apply_damage(damage).applied, 5)
	var player_hp := actor.hp()
	var enemy_hp := foe.state.hp()
	var seen := _watch_live_swaps(game)
	var calls: Array[Vector2i] = []
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase == "after_temp_verify":
			var healed_player := host.heal_actor(hero, 1)
			var healed_enemy := host.heal_actor(enemy, 1)
			calls.append(Vector2i(healed_player, healed_enemy))
		return false
	var pending := _ask_live_swap(game, _wire_live_swap(game, &"item_2"))
	assert_true(pending.accepted)
	_step_to_live_outcome(game, seen)
	assert_eq(calls, [Vector2i(0, 1)], "Only the actor protected by the verified ticket refuses immediate external HP changes.")
	assert_eq(actor.hp(), player_hp)
	assert_eq(foe.state.hp(), enemy_hp + 1)
	assert_true(seen[0].accepted)
	assert_eq(runtime.weapon_family(), &"wand")
	assert_eq(_store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data(), runtime.snapshot())
	game.profile_store.fault_hook = Callable()


func test_w1_weapon_previews_follow_committed_family_through_closed_pack_and_cold_reopen() -> void:
	if not _prepare_default_test():
		return
	ClassPreview.force_live = true # Exercise the actual preview nodes even without native window pixels.
	var input_view := _live_pack_viewport(Vector2i(1280, 720))
	var main := _open_default(input_view)
	await get_tree().process_frame
	await get_tree().process_frame
	var stock := _hashes(DEFAULT_V1)
	var game: MvpGame = main.get("_game")
	await _mouse_click(main, "MenuInventory")
	_assert_w1_registered_pack_icon(main, "Item_item_1", "sunedge")
	_assert_w1_registered_pack_icon(main, "Item_item_2", "emberwood")
	await _mouse_click(main, "Equip_item_1")
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_w1_preview(main, "HeroPortrait", false)
	await _mouse_click(main, "StartRun")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_not_null(_live_wave_body(game, 24.0))
	var strike := _first_typed_start(game, &"sword")
	assert_not_null(strike)
	if strike == null:
		return
	var outcomes := _watch_live_swaps(game)
	await _mouse_click(main, "CombatInventory")
	await _mouse_click(main, "Equip_item_2")
	await _mouse_click(main, "CombatInventory")
	assert_false(bool(main.get("_inventory_open")))
	assert_eq(outcomes.size(), 0)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_w1_preview(main, "HudPortrait", false)
	var hp_bar := main.find_child("PlayerHpBar", true, false)
	_step_to_live_outcome(game, outcomes)
	assert_true(outcomes.size() == 1 and outcomes[0].accepted)
	await get_tree().process_frame
	_assert_w1_preview(main, "HudPortrait", true)
	assert_true(main.find_child("PlayerHpBar", true, false) == hp_bar, "Only the frozen portrait is refreshed.")
	assert_true(game.return_to_menu().accepted)
	main.free()
	var cold := _open_default(input_view)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_w1_preview(cold, "HeroPortrait", true)
	await _mouse_click(cold, "MenuInventory")
	_assert_w1_registered_pack_icon(cold, "Slot_weapon", "emberwood")
	_assert_w1_registered_pack_icon(cold, "Item_item_1", "sunedge")
	var reopened: V101ProfileRuntime = cold.get("v101_profile_runtime")
	assert_eq(reopened.weapon_family(), &"wand")
	assert_eq(_hashes(DEFAULT_V1), stock)


func test_live_pack_pointer_queues_sword_to_wand_through_reward_and_keeps_same_run() -> void:
	if not _prepare_default_test():
		return
	var v1 := _hashes(DEFAULT_V1)
	var main := _start_live_weapon_scene(&"sword", _live_pack_viewport())
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_not_null(_live_wave_body(game, 24.0))
	var fore := _first_typed_start(game, &"sword")
	assert_not_null(fore)
	if fore == null:
		return
	var rig := _base_rig(main)
	var hero := game.director.player.duplicate_ref()
	var scope := [game.session, game.session.generation(), game.session.attempt_id(), game.director.run.wave, hero.actor_id]
	var old_tick := game.snapshot().tick
	var saved_before := _hashes(DEFAULT_V2)
	var outcome := _watch_live_swaps(game)
	var audio: AudioDirector = main.get("_audio")
	var count_confirms := func() -> int:
		return audio.recent_requests().filter(func(req: Dictionary) -> bool: return req.get("cue") == &"ui_confirm").size()
	var confirms_before: int = int(count_confirms.call())
	await get_tree().process_frame
	await _mouse_click(main, "CombatInventory")
	_assert_w1_registered_pack_icon(main, "Slot_weapon", "sunedge")
	_assert_w1_registered_pack_icon(main, "Item_item_2", "emberwood")
	_assert_w1_registered_held(rig, "sunedge", Rect2(0, 0, 125, 305), Vector2(65, 237), Vector2(0.32, 0.523))
	await _pin_pack_cell(main, "Item_item_2")
	var swap := _button(main, "Equip_item_2")
	if swap == null:
		return
	assert_false(swap.disabled, "Normal in-battle Pack must expose legal Weapon SWAP without leaving.")
	assert_eq(swap.text, "SWAP")
	if swap.disabled:
		return
	await _pin_pack_cell(main, "Slot_weapon")
	assert_true(_button(main, "Unequip_weapon").disabled, "Live replacement does not unlock UNEQUIP.")
	await _pin_pack_cell(main, "Item_item_2")
	await _mouse_click_step(main, "Equip_item_2")
	var queued := _button(main, "Equip_item_2")
	assert_true(queued.disabled)
	assert_eq(queued.text, "QUEUED")
	assert_true(String(main.find_child("PackLoadoutGuide", true, false).text).to_lower().contains("queued"))
	assert_false(String(main.get("_status").text).to_lower().contains("weapon swapped"))
	var pending: Dictionary = game.get("_v101_live_swap")
	assert_false(pending.is_empty())
	var pending_id: int = int(pending.get("id", -1))
	var queued_epoch: int = int(game.get_read_model().live_weapon_epoch)
	assert_eq(count_confirms.call(), confirms_before, "A queued request does not play the success cue.")
	await _mouse_click(main, "CombatInventory")
	assert_false(bool(main.get("_inventory_open")))
	await _mouse_click(main, "CombatInventory")
	assert_true(bool(main.get("_inventory_open")))
	await _pin_pack_cell(main, "Item_item_2")
	assert_eq(_button(main, "Equip_item_2").text, "QUEUED")
	assert_true(_button(main, "Equip_item_2").disabled)
	assert_eq(game.get("_v101_live_swap").get("id"), pending_id, "Reopened Pack reuses the existing authoritative command.")
	assert_eq(game.get_read_model().live_weapon_epoch, queued_epoch)
	assert_eq(count_confirms.call(), confirms_before)
	assert_eq(runtime.weapon_family(), &"sword")
	_assert_w1_registered_held(rig, "sunedge", Rect2(0, 0, 125, 305), Vector2(65, 237), Vector2(0.32, 0.523))
	assert_eq(_hashes(DEFAULT_V2), saved_before)
	assert_eq(outcome.size(), 0)
	assert_false(game.clock().is_paused())
	while game.snapshot().tick <= fore.release_tick:
		game.step()
	assert_gt(game.snapshot().tick, old_tick, "The actual Pack does not pause or restart the run.")
	assert_gt(int(runtime.selected_row().exp), 0)
	assert_eq(outcome.size(), 0)
	assert_eq(_button(main, "Equip_item_2").text, "QUEUED", "Real XP/loot cannot clear the pending Pack row.")
	# Let older UI clicks naturally expire from the bounded audio pool
	# without advancing or altering a single authoritative combat tick.
	for i: int in 12:
		audio.advance(0.05)
	_step_to_live_outcome(game, outcome)
	if outcome.is_empty():
		return
	assert_true(outcome[0].accepted)
	assert_eq(outcome[0].id, pending_id)
	assert_eq(outcome[0].tick, fore.end_tick + 1)
	assert_eq(count_confirms.call(), confirms_before + 1, "Only the settled swap plays one confirmation.")
	assert_eq([game.session, game.session.generation(), game.session.attempt_id(), game.director.run.wave, game.director.player.actor_id], scope)
	assert_eq(runtime.weapon_family(), &"wand")
	assert_true(_base_rig(main) == rig)
	assert_eq(rig.call("_class_gear"), "staff")
	assert_eq(int(rig.get("_last_typed_action_id")), fore.action_sequence)
	# The old controls are queued for deletion by the rebuild. Check the
	# inputs/labels of the newly rendered panel after the UI frame settles.
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(String(main.find_child("PackLoadoutFeedback", true, false).text).to_lower().contains("swapped"))
	_assert_w1_registered_pack_icon(main, "Slot_weapon", "emberwood")
	_assert_w1_registered_pack_icon(main, "Item_item_1", "sunedge")
	_assert_w1_registered_held(rig, "emberwood", Rect2(0, 0, 96, 320), Vector2(47.03, 232.99), Vector2(0.35, 0.35))
	await _pin_pack_cell(main, "Item_item_1")
	assert_false(_button(main, "Equip_item_1").disabled)
	await _pin_pack_cell(main, "Slot_weapon")
	assert_true(_button(main, "Unequip_weapon").disabled)
	await _pin_pack_cell(main, "Item_item_1")
	assert_not_null(_live_wave_body(game, 90.0))
	var cast := _first_typed_start(game, &"wand")
	assert_not_null(cast)
	if cast != null:
		assert_gt(cast.action_sequence, fore.action_sequence)
		assert_eq(int(rig.get("_last_typed_action_id")), cast.action_sequence, "Real first new-family Cast reaches the original live rig.")
		assert_gte(rig.resolved_action_pose_time(), 0.0)
	assert_eq(_hashes(DEFAULT_V1), v1)


func test_live_pack_pointer_wand_to_sword_keeps_original_flight_audio_and_stale_view_cannot_replay() -> void:
	if not _prepare_default_test():
		return
	var main := _start_live_weapon_scene(&"wand", _live_pack_viewport())
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var audio: AudioDirector = main.get("_audio")
	assert_not_null(_live_wave_body(game, 95.0))
	var delivered: Array[Dictionary] = []
	game.combat_events_resolved.connect(func(rows: Array[Dictionary]) -> void:
		for row: Dictionary in rows:
			if row.type == SimEvent.ACTION_STARTED and row.get("origin_family_id") == &"wand":
				delivered.append(row)
	)
	var old := _first_typed_start(game, &"wand")
	assert_not_null(old)
	if old == null:
		return
	while game.snapshot().tick <= old.release_tick:
		game.step()
	assert_eq(game.session.host().bookkeeping_sizes().typed_flights, 1)
	var rig := _base_rig(main)
	var source := game.director.player.duplicate_ref()
	var scope := [game.session, game.session.generation(), game.session.attempt_id(), game.director.run.wave]
	var settled := _watch_live_swaps(game)
	await get_tree().process_frame
	await _mouse_click(main, "CombatInventory")
	await _pin_pack_cell(main, "Item_item_1")
	var old_button := _button(main, "Equip_item_1")
	if old_button == null:
		return
	assert_false(old_button.disabled, "A visible Sword Pack row is enabled in active Wand combat.")
	if old_button.disabled:
		return
	var stale: Callable = old_button.pressed.get_connections()[0].callable
	await _mouse_click_step(main, "Equip_item_1")
	_step_to_live_outcome(game, settled)
	if settled.is_empty():
		return
	assert_true(settled[0].accepted)
	assert_eq(settled[0].tick, old.end_tick + 1)
	assert_eq(runtime.weapon_family(), &"sword")
	_assert_w1_registered_held(rig, "sunedge", Rect2(0, 0, 125, 305), Vector2(65, 237), Vector2(0.32, 0.523))
	assert_eq(runtime.selected_row().mastery_by_family.get("wand"), 10)
	assert_eq(game.session.host().bookkeeping_sizes().typed_flights, 0)
	var hit_cues := audio.recent_requests().filter(func(req: Dictionary) -> bool: return req.get("source") == "hit")
	assert_true(hit_cues.any(func(req: Dictionary) -> bool: return req.get("cue") == &"mage_bolt"),
		"The old admitted Wand flight sounds like Wand, even with Sword equipped at impact.")
	await get_tree().process_frame
	await get_tree().process_frame
	await _pin_pack_cell(main, "Item_item_2")
	var wand_row := _button(main, "Equip_item_2")
	if wand_row == null:
		return
	assert_false(wand_row.disabled, "The finished swap made the outgoing Wand clickable again.")
	if wand_row.disabled:
		return
	await _mouse_click_step(main, "Equip_item_2")
	_step_to_live_outcome(game, settled, 2)
	if settled.size() != 2:
		return
	assert_true(settled[1].accepted)
	assert_eq(runtime.weapon_family(), &"wand")
	assert_eq([game.session, game.session.generation(), game.session.attempt_id(), game.director.run.wave], scope)
	assert_true(game.director.player.equals(source))
	assert_true(_base_rig(main) == rig)
	assert_eq(int(rig.get("_last_typed_action_id")), old.action_sequence)
	await get_tree().process_frame
	await get_tree().process_frame
	var exact := _hashes(DEFAULT_V2)
	stale.call()
	assert_eq(_hashes(DEFAULT_V2), exact)
	assert_eq(runtime.weapon_family(), &"wand")
	assert_eq(settled.size(), 2)
	assert_true(String(main.find_child("PackLoadoutFeedback", true, false).text).to_lower().contains("pick"))
	assert_eq(delivered.size(), 1)
	if not delivered.is_empty():
		var retired: Dictionary = delivered[0].duplicate(true)
		var logical := int(rig.get("_resolved_tick"))
		# Current actor/tick/family are valid on purpose; only the already
		# seen sequence makes this rewrapped old cue stale after the ABA.
		retired["tick"] = logical
		retired["start_tick"] = logical
		retired["release_tick"] = logical + 12
		retired["end_tick"] = logical + 30
		assert_false(rig.apply_typed_action_event(retired))
	assert_true(game.return_to_menu().accepted)
	main.free()
	var cold := _open_default()
	var reopened: V101ProfileRuntime = cold.get("v101_profile_runtime")
	assert_eq(reopened.weapon_family(), &"wand")
	assert_eq(reopened.selected_row().mastery_by_family.get("wand"), 10)


func test_live_pack_pointer_rebinds_effective_wand_range_then_restores_sword_in_same_wave() -> void:
	if not _prepare_default_test():
		return
	var expected_range := 300.0
	var main := _start_live_weapon_scene(&"sword", _live_pack_viewport())
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var host := game.session.host()
	var actor_ref := game.director.player
	var foe := _live_wave_body(game, 24.0)
	var old_swing := _first_typed_start(game, &"sword")
	assert_not_null(foe)
	assert_not_null(old_swing)
	if foe == null or old_swing == null:
		return
	var hero: Combatant = host.get("_combatants")[actor_ref.actor_id]
	var scope := [game.session.generation(), game.session.attempt_id(), game.director.run.wave, actor_ref.actor_id]
	foe.position = Vector2(500, 0)
	var settled := _watch_live_swaps(game)
	await get_tree().process_frame
	await get_tree().process_frame
	await _mouse_click(main, "CombatInventory")
	await _pin_pack_cell(main, "Item_item_2")
	await _mouse_click_step(main, "Equip_item_2")
	var queued := _button(main, "Equip_item_2")
	if queued == null:
		return
	assert_eq(queued.text, "QUEUED")
	assert_eq(host.snapshot().find(actor_ref).attack_range, 30.0)
	assert_eq(settled.size(), 0)
	_step_to_live_outcome(game, settled)
	if settled.is_empty():
		return
	assert_true(settled[0].accepted)
	assert_eq(settled[0].family, "wand")
	assert_eq(host.snapshot().find(actor_ref).attack_range, expected_range)
	var origin := hero.position
	foe.position = origin + Vector2(expected_range, 0)
	var foe_id := foe.actor().actor_id
	var cast: SimEvent
	var release: SimEvent
	var impact: SimEvent
	for i: int in 80:
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if event.other_actor == null or event.other_actor.actor_id != foe_id or event.origin_family_id != &"wand":
				continue
			if event.type == SimEvent.ACTION_STARTED and cast == null:
				cast = event
			elif cast != null and event.action_sequence == cast.action_sequence:
				if event.type == SimEvent.PROJECTILE_RELEASED:
					release = event
				elif event.type == SimEvent.ATTACK_HIT:
					impact = event
		if impact != null:
			break
	assert_not_null(cast, "Actual auto combat starts Wand without walking into melee distance.")
	assert_not_null(release)
	assert_not_null(impact)
	if cast == null or release == null or impact == null:
		return
	assert_eq(cast.action_def_id, &"w1_wand_normal")
	assert_eq(release.tick - cast.tick, 12)
	assert_eq(impact.tick - release.tick, int(expected_range / 5.0) - 1)
	assert_eq(release.trajectory["origin"], origin)
	assert_almost_eq(Vector2(release.trajectory["endpoint"]).distance_to(origin), expected_range, 0.001)
	assert_eq(hero.position, origin)
	assert_gt(impact.applied_damage, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	await _pin_pack_cell(main, "Item_item_1")
	await _mouse_click_step(main, "Equip_item_1")
	_step_to_live_outcome(game, settled, 2)
	if settled.size() != 2:
		return
	assert_true(settled[1].accepted)
	assert_eq(settled[1].family, "sword")
	assert_eq(host.snapshot().find(actor_ref).attack_range, 30.0)
	assert_eq([game.session.generation(), game.session.attempt_id(), game.director.run.wave, game.director.player.actor_id], scope)
	var far := _live_wave_body(game, 260.0)
	assert_not_null(far)
	if far == null:
		return
	for i: int in 8:
		var step := game.step()
		if step == null:
			break
		assert_false(step.events.any(func(event: SimEvent) -> bool:
			return event.type == SimEvent.ACTION_STARTED and event.origin_family_id == &"sword"))
	far.position = hero.position + Vector2(24, 0)
	assert_not_null(_first_typed_start(game, &"sword"), "The same actor resumes actual Sword contact behavior.")
	print("W1_LIVE_RANGE_WITNESS reach=%.0f cast=%d release=%d hit=%d damage=%d reverse=30 scope=%s" %
		[expected_range, cast.tick, release.tick, impact.tick, impact.applied_damage, str(scope)])


func test_live_pack_projectile_log_joins_actual_300_hit_after_reverse_swap() -> void:
	if not _prepare_default_test():
		return
	var main := _open_projectile_log_scene(_live_pack_viewport())
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.equip("item_1", runtime.revision()).accepted)
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	var foe := _live_wave_body(game, 24.0)
	assert_not_null(foe)
	assert_not_null(_first_typed_start(game, &"sword"))
	if foe == null:
		return
	foe.position = Vector2(500, 0)
	var scope := [game.session.generation(), game.session.attempt_id(), game.director.run.wave, game.director.player.actor_id]
	var settled := _watch_live_swaps(game)
	await get_tree().process_frame
	await get_tree().process_frame
	await _mouse_click(main, "CombatInventory")
	await _pin_pack_cell(main, "Item_item_2")
	await _mouse_click_step(main, "Equip_item_2")
	_step_to_live_outcome(game, settled)
	if settled.is_empty():
		return
	assert_true(settled[0].accepted)
	var host := game.session.host()
	var hero: Combatant = host.get("_combatants")[game.director.player.actor_id]
	foe.position = hero.position + Vector2(300, 0)
	var release := _wait_wand_event(game, SimEvent.PROJECTILE_RELEASED)
	assert_not_null(release)
	if release == null:
		return
	var rows := _projectile_log_rows(main, 0, release.action_sequence)
	assert_eq(rows.size(), 1, "Admission alone logs the launch, not a hit.")
	if rows.size() != 1:
		return
	var launch := rows[0]
	assert_eq(launch.event, &"launch")
	assert_eq(launch.logical_tick, release.tick)
	assert_eq(launch.generation, scope[0])
	assert_eq(launch.attempt, scope[1])
	assert_eq(launch.actor_id, scope[3])
	assert_eq(launch.target_id, foe.actor().actor_id)
	assert_eq(launch.origin_family, &"wand")
	assert_eq(launch.equipped_family, "wand")
	assert_eq(launch.release_distance, 300.0)
	assert_eq(launch.estimated_straight_arrival_tick, release.tick + 60)
	assert_eq(launch.scheduled_expiry_tick, release.tick + 61)
	await get_tree().process_frame
	await get_tree().process_frame
	await _pin_pack_cell(main, "Item_item_1")
	await _mouse_click_step(main, "Equip_item_1")
	_step_to_live_outcome(game, settled, 2)
	if settled.size() != 2:
		return
	assert_true(settled[1].accepted)
	assert_lt(settled[1].tick, launch.estimated_straight_arrival_tick)
	assert_eq(runtime.weapon_family(), &"sword")
	var hit := _wait_wand_event(game, SimEvent.ATTACK_HIT, release.action_sequence)
	assert_not_null(hit)
	if hit == null:
		return
	rows = _projectile_log_rows(main, 0, release.action_sequence)
	assert_eq(rows.size(), 2, "One old release and one true impact.")
	if rows.size() != 2:
		return
	var impact := rows[1]
	assert_eq(impact.event, &"impact")
	assert_eq(impact.logical_tick, hit.tick)
	assert_eq(impact.logical_tick, launch.estimated_straight_arrival_tick - 1)
	assert_eq(impact.release_tick, launch.logical_tick)
	assert_eq(impact.origin_family, &"wand")
	assert_eq(impact.equipped_family, "sword")
	assert_eq(impact.applied_damage, hit.applied_damage)
	assert_eq(impact.killed, hit.killed)
	assert_eq([game.session.generation(), game.session.attempt_id(), game.director.run.wave, game.director.player.actor_id], scope)
	assert_true(game.return_to_menu().accepted)
	assert_eq(_projectile_log_rows(main, 0, release.action_sequence).size(), 2)


func test_w1_projectile_log_distinguishes_miss_expiry_fizzle_and_scope_clear() -> void:
	if not _prepare_default_test():
		return
	var main := _open_projectile_log_scene()
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.equip("item_2", runtime.revision()).accepted)
	for mode: StringName in [&"fizzle", &"miss", &"expired", &"clear"]:
		assert_true(game.start_run(runtime.revision()).accepted)
		game.clock().set_process(false)
		game.clock().process_window_frame(0.0, false)
		var foe := _live_wave_body(game, 300.0)
		assert_not_null(foe)
		if foe == null:
			return
		var host := game.session.host()
		if mode == &"expired":
			var slow: Array[TypedStatContribution] = [
				TypedStatContribution.create(&"playtest_slow_fixture", StatRegistry.PROJECTILE_SPEED, StatRegistry.FLAT, -5000)]
			assert_true(host.actor_state(game.director.player).change_stat_inputs_v101(1, slow).accepted)
		var initial_hp := foe.state.hp()
		var first := main.projectile_log.size()
		if mode == &"fizzle":
			var cast := _wait_wand_event(game, SimEvent.ACTION_STARTED)
			assert_not_null(cast)
			if cast == null:
				return
			foe.position.x += 12.0
			var fizzle := _wait_wand_event(game, SimEvent.ACTION_MISSED, cast.action_sequence)
			assert_not_null(fizzle)
			if fizzle != null:
				assert_eq(fizzle.miss_reason, IntentRejection.OUT_OF_REACH)
			assert_true(_projectile_log_rows(main, first, cast.action_sequence).is_empty(), "No flight was admitted on a pre-release fizzle.")
			assert_true(game.return_to_menu().accepted)
			continue
		var release := _wait_wand_event(game, SimEvent.PROJECTILE_RELEASED)
		assert_not_null(release)
		if release == null:
			return
		if mode == &"clear":
			assert_true(game.return_to_menu().accepted)
			assert_eq(_projectile_log_rows(main, first, release.action_sequence).size(), 1)
			var end: Dictionary = main.projectile_log.back()
			assert_eq(end.event, &"clear")
			assert_eq(end.reason, &"return_to_menu")
			assert_eq(end.unresolved_sequences, [release.action_sequence])
			assert_false(end.has("logical_tick"), "A clear has no simulated terminal tick.")
			continue
		if mode == &"miss":
			assert_true(host.remove_actor(foe.actor()), "The old target was retired after the physical launch.")
		var terminal := _wait_wand_event(game, SimEvent.ACTION_MISSED, release.action_sequence)
		assert_not_null(terminal)
		if terminal == null:
			return
		var rows := _projectile_log_rows(main, first, release.action_sequence)
		assert_eq(rows.size(), 2)
		if rows.size() == 2:
			assert_eq(rows[0].event, &"launch")
			assert_eq(rows[1].event, mode)
			assert_eq(rows[1].logical_tick, terminal.tick)
			assert_eq(rows[1].reason, terminal.miss_reason)
			assert_false(rows[1].has("applied_damage"))
			assert_eq(terminal.tick, rows[0].scheduled_expiry_tick if mode == &"expired" else release.tick + 1)
		assert_eq(terminal.miss_reason, ActionDelivery.FLIGHT_EXPIRED if mode == &"expired" else IntentRejection.TARGET_MISSING)
		assert_eq(foe.state.hp(), initial_hp)
		assert_true(game.return_to_menu().accepted)


func test_w1_projectile_trace_preserves_final_batch_before_defeat_clear_and_ignores_replay() -> void:
	var rows: Array[Dictionary] = []
	var trace := preload("res://game/presentation/telemetry/playtest_projectile_trace.gd").new(rows.append)
	var model := {"v101": true, "app_state": "RUNNING", "generation": 1, "attempt_id": 2,
		"player": {"actor_id": 1}, "weapon_family": "wand"}
	trace.observe_model(model)
	var common := {"typed": true, "generation": 1, "attempt_id": 2, "actor_id": 1, "target_id": 3,
		"action_def_id": &"w1_wand_normal", "origin_family_id": &"wand", "delivery_kind": ActionDef.PROJECTILE}
	var first := common.merged({"type": SimEvent.PROJECTILE_RELEASED, "tick": 12, "release_tick": 12, "action_instance_id": 7,
		"trajectory": {"origin": Vector2.ZERO, "endpoint": Vector2(300, 0), "arrival_tick": 72, "expiry_tick": 73}})
	var other := first.merged({"tick": 42, "release_tick": 42, "action_instance_id": 9,
		"trajectory": {"origin": Vector2.ZERO, "endpoint": Vector2(300, 0), "arrival_tick": 102, "expiry_tick": 103}}, true)
	trace.observe_events([first, first])
	trace.observe_events([first])
	trace.observe_events([other])
	assert_eq(rows.size(), 2)
	trace.observe_model(model.merged({"app_state": "FAILED", "player": {}, "weapon_family": "sword"}, true))
	assert_eq(rows.size(), 2, "FAILED comes before final authoritative projection; don't clear yet.")
	var impact := common.merged({"type": SimEvent.ATTACK_HIT, "tick": 72, "release_tick": 12, "action_instance_id": 7,
		"applied_damage": 40, "killed": true})
	trace.observe_events([impact, impact])
	trace.observe_events([impact])
	assert_eq(rows.size(), 4)
	assert_eq(rows[2].event, &"impact")
	assert_eq(rows[2].equipped_family, "sword")
	assert_eq(rows[3].event, &"clear")
	assert_eq(rows[3].reason, &"run_failed")
	assert_eq(rows[3].unresolved_sequences, [9])


func test_live_pack_pointer_full_pack_uses_weapon_row_and_keeps_other_slots_locked() -> void:
	if not _prepare_default_test():
		return
	var store := _store(DEFAULT_V2)
	var seed := V101ProfileBootstrap.initialize(store, 288, V101W1BattleContent.item_catalog())
	assert_true(seed.has_profile())
	if not seed.has_profile():
		return
	var filled := seed.snapshot.duplicate_data()
	filled.characters.char_1.equipment = {"weapon": "item_1"}
	filled.characters.char_1.inventory = ["item_2"]
	for i: int in range(3, V101ProfileItems.PACK_CAPACITY + 2):
		var id := "item_%d" % i
		var item: Dictionary = filled.item_instances.item_1.duplicate(true)
		item.instance_id = id
		filled.item_instances[id] = item
		filled.characters.char_1.inventory.append(id)
	filled.next_item_counter = V101ProfileItems.PACK_CAPACITY + 2
	assert_true(store.save_snapshot(SaveSnapshot.create(filled)).succeeded())
	var viewport := _live_pack_viewport(Vector2i(1280, 720))
	var main := _open_default(viewport)
	assert_eq(viewport.size, Vector2i(1280, 720))
	assert_eq(main.get_viewport_rect().size, Vector2(1920, 1080))
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	await _mouse_click(main, "CombatInventory")
	assert_eq(runtime.inventory_ids().size(), 50)
	var cap := main.find_child("CapacityChip", true, false)
	assert_eq((cap.get_child(0) as Label).text, "50 / 50")
	await _pin_pack_cell(main, "Item_item_2")
	var wand := _button(main, "Equip_item_2")
	if wand == null:
		return
	assert_false(wand.disabled, "Full Pack still swaps its occupied Weapon at the actual viewport pointer.")
	if wand.disabled:
		return
	await _pin_pack_cell(main, "Slot_weapon")
	assert_true(_button(main, "Unequip_weapon").disabled)
	var outcomes := _watch_live_swaps(game)
	await _pin_pack_cell(main, "Item_item_2")
	await _mouse_click_step(main, "Equip_item_2")
	_step_to_live_outcome(game, outcomes)
	if outcomes.is_empty():
		return
	assert_true(outcomes[0].accepted)
	assert_eq(runtime.inventory_ids().size(), 50)
	assert_eq(runtime.inventory_ids()[0], &"item_1")
	assert_eq(runtime.weapon_family(), &"wand")
	assert_eq(runtime.snapshot().item_instances, filled.item_instances)
	# Non-weapon condition from a detached view only. The actual W1 pilot
	# has no chest item; it must not leak the live permission to that row.
	var other_model := game.get_read_model()
	other_model["inventory"] = [{"item_instance_id": "not_weapon", "template_id": "fixture_chest",
		"slot_id": "chest", "weapon_family": "wand"}]
	var screen = preload("res://game/presentation/screens/inventory/inventory_screen.gd")
	var composition: Dictionary = main.call("_screen_actions")
	var separate: Dictionary = screen.build(other_model, true, -1, main.get("_widgets"), composition)
	var panel: Control = separate["panel"]
	var armor := panel.find_child("Equip_not_weapon", true, false) as Button
	assert_not_null(armor)
	assert_true(armor.disabled)
	panel.free()
