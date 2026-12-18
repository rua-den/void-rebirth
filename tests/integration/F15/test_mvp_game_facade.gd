extends GutTest
## F15 integration checks for the application facade and persisted independent characters.

var _game: MvpGame
var _save_dir: String


func before_each() -> void:
	_save_dir = "user://f15_%d" % Time.get_ticks_usec()
	_game = MvpGame.new(ProfileSaveStore.create(_save_dir))
	var loaded: SaveLoadResult = _game.initialize()
	assert_eq(loaded.status, SaveLoadResult.STATUS_NEW_PROFILE)


func after_each() -> void:
	_game.session.dispose()


func test_menu_exposes_area_rows_and_rejects_locked_area_with_action_id() -> void:
	var model: Dictionary = _game.get_read_model()
	assert_eq(model.app_state, "MENU")
	assert_eq(model.area_id, "area_01")
	assert_eq(model.areas.size(), 2)
	assert_true(model.areas[0].selectable)
	assert_false(model.areas[1].selectable)
	var rejected: Dictionary = _game.select_area(&"area_02")
	assert_false(rejected.accepted)
	assert_gt(rejected.action_id, 0)
	assert_eq(rejected.reason, &"locked_area")
	assert_eq(_game.get_read_model().area_id, "area_01")


func test_combat_hud_projects_ordered_detached_rows_and_a_separate_boss() -> void:
	var menu := _game.get_read_model()
	assert_eq(menu.player, {})
	assert_eq(menu.enemies.size(), 0)
	assert_false(menu.boss.present)
	assert_true(_game.select_character(&"warrior").accepted)
	var entry := WaveEntry.create(&"w1c0s0", &"grunt", 1)
	entry.edge = ArenaDefinition.EDGE_TOP
	entry.t = 0.5
	_game.director.schedule_override = [entry]
	assert_true(_game.start_run().accepted)
	var grunt := _game.session.spawner().actor_for(entry.spawn_id)
	assert_false(grunt.is_none())
	var host := _game.session.host()
	var diag := ValidationResult.new()
	var boss_position := Vector2(140, -20)
	var boss := host.register_actor(ActorSpawn.from_fixture(&"hollow_warden", Combatant.Team.ENEMY,
		boss_position), diag)
	var swarmer := host.register_actor(ActorSpawn.from_fixture(&"swarmer", Combatant.Team.ENEMY,
		Vector2(-100, 0)), diag)
	assert_true(diag.is_valid(), diag.summary())
	if not diag.is_valid():
		return
	_game.director.run.enraged = true

	var hud := _game.get_read_model()
	var player := _game._player_state()
	var stats := player.final_stats()
	assert_eq(hud.player.actor_id, _game._player.actor_id)
	assert_eq(hud.player.generation, _game.session.generation())
	assert_eq(hud.player.hp, player.hp())
	assert_eq(hud.stats, {"max_hp": stats.max_hp, "attack": stats.attack, "defense": stats.defense})
	assert_eq(hud.enemies.map(func(row: Dictionary) -> int: return row.actor_id),
		[grunt.actor_id, swarmer.actor_id])
	var boss_state := host.actor_state(boss)
	assert_eq(hud.boss, {"present": true, "hp": boss_state.hp(),
		"max_hp": boss_state.final_stats().max_hp, "enraged": true, "position": boss_position})

	var expected := hud.duplicate(true)
	hud.player.hp = -1
	hud.stats.attack = -1
	hud.enemies[0].definition_id = "edited"
	hud.enemies.clear()
	hud.boss.hp = -1
	var fresh := _game.get_read_model()
	for field: String in ["player", "stats", "enemies", "boss"]:
		assert_eq(fresh[field], expected[field], "%s is detached from the next HUD read." % field)


func test_character_creation_is_lazy_and_class_records_are_independent() -> void:
	assert_eq(_game.get_read_model().available_characters.size(), 2)
	assert_false(_game.get_read_model().available_characters[0].ready)
	assert_true(_game.select_character(&"mage").accepted)
	var after_mage: Dictionary = _game.get_read_model()
	assert_eq(after_mage.class_id, "mage")
	assert_true(after_mage.available_characters[1].ready)
	assert_false(after_mage.available_characters[0].ready)
	assert_true(_game.select_character(&"warrior").accepted)
	assert_true(_game.get_read_model().available_characters[0].ready)
	assert_eq(_game.get_read_model().available_characters[1].level, 1)
	var reloaded := MvpGame.new(ProfileSaveStore.create(_save_dir))
	var loaded: SaveLoadResult = reloaded.initialize()
	assert_eq(loaded.status, SaveLoadResult.STATUS_LOADED)
	var rows: Array = reloaded.get_read_model().available_characters
	assert_true(rows[0].ready)
	assert_true(rows[1].ready)
	reloaded.session.dispose()


func test_load_rejects_unknown_content_before_applying_candidate_profile() -> void:
	var store: ProfileSaveStore = ProfileSaveStore.create(_save_dir)
	var profile: Dictionary = ProfileSaveCodec.new_profile()
	profile["last_character_id"] = "player_warrior"
	profile["characters"]["player_warrior"] = {
		"class_id": "warrior", "level": 1, "exp": 0, "next_wave": 1,
		"conquest_complete": false, "area_unlocks": ["area_01"],
		"inventory": [{"item_instance_id": "player_warrior#1", "template_id": "missing_template"}],
		"equipment": {}, "item_counter": 1, "attempt_counter": 0, "run_seed": 9,
	}
	assert_eq(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_save_dir)), OK)
	var malformed_save := FileAccess.open(_save_dir + "/profile.json", FileAccess.WRITE)
	assert_not_null(malformed_save)
	malformed_save.store_string(JSON.stringify(profile))
	malformed_save.close()
	var candidate := MvpGame.new(store)
	var loaded: SaveLoadResult = candidate.initialize()
	assert_eq(loaded.status, SaveLoadResult.STATUS_FAILED)
	assert_false(candidate._initialized, "invalid references are rejected before replacing application state")
	candidate.session.dispose()


func test_wrong_character_primary_falls_back_to_valid_backup() -> void:
	var store := ProfileSaveStore.create(_save_dir)
	var writer := MvpGame.new(store)
	assert_eq(writer.initialize().status, SaveLoadResult.STATUS_NEW_PROFILE)
	var first := ProfileSaveCodec.new_profile()
	first["last_character_id"] = "player_warrior"
	first["characters"]["player_warrior"] = {"class_id": "warrior", "level": 3, "exp": 0, "next_wave": 1, "conquest_complete": false, "area_unlocks": ["area_01"], "inventory": [], "equipment": {}, "item_counter": 0, "attempt_counter": 2, "run_seed": 9}
	assert_true(store.save_snapshot(SaveSnapshot.create(first)).succeeded())
	var second := first.duplicate(true)
	second["characters"]["player_warrior"]["level"] = 7
	assert_true(store.save_snapshot(SaveSnapshot.create(second)).succeeded())
	var mismatched := second.duplicate(true)
	mismatched["characters"]["player_warrior"]["class_id"] = "mage"
	var raw := FileAccess.open(_save_dir + "/profile.json", FileAccess.WRITE)
	raw.store_string(JSON.stringify(mismatched))
	raw.close()
	var recovered := MvpGame.new(ProfileSaveStore.create(_save_dir))
	var loaded: SaveLoadResult = recovered.initialize()
	assert_eq(loaded.status, SaveLoadResult.STATUS_RECOVERED_BACKUP)
	assert_eq(recovered.get_read_model().class_id, "warrior")
	assert_eq(recovered.get_read_model().level, 3)
	writer.session.dispose()
	recovered.session.dispose()


func test_failed_load_leaves_safe_read_model_and_blocks_mutations() -> void:
	assert_eq(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_save_dir)), OK)
	var raw := FileAccess.open(_save_dir + "/profile.json", FileAccess.WRITE)
	raw.store_string("not json")
	raw.close()
	var failed := MvpGame.new(ProfileSaveStore.create(_save_dir))
	assert_eq(failed.initialize().status, SaveLoadResult.STATUS_FAILED)
	assert_eq(failed.get_read_model().app_state, "MENU")
	assert_false(failed.get_read_model().save_notice.is_empty())
	assert_false(failed.select_character(&"mage").accepted)
	assert_false(failed.start_run().accepted)
	assert_false(failed.request_focus_checkpoint().succeeded())
	failed.session.dispose()


func test_attempt_reservation_is_saved_before_start_and_prevents_reload_reuse() -> void:
	assert_true(_game.select_character(&"warrior").accepted)
	_game.profile_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_write"
	var blocked: Dictionary = _game.start_run()
	assert_false(blocked.accepted)
	assert_eq(blocked.reason, &"save_failed")
	assert_false(_game.session.is_running(), "a failed reservation never starts the simulation")
	assert_eq(int(_game._character_record(&"warrior").attempt_counter), 1)
	assert_true(_game.last_message.begins_with("Save failed"))
	_game.session.dispose()

	var after_failed_reservation := MvpGame.new(ProfileSaveStore.create(_save_dir))
	assert_eq(after_failed_reservation.initialize().status, SaveLoadResult.STATUS_LOADED)
	assert_eq(int(after_failed_reservation._character_record(&"warrior").attempt_counter), 0)
	assert_true(after_failed_reservation.start_run().accepted)
	assert_eq(after_failed_reservation.session.attempt_id(), 1)
	after_failed_reservation.session.stop()
	assert_false(after_failed_reservation.session.is_running())

	var after_committed_reservation := MvpGame.new(ProfileSaveStore.create(_save_dir))
	assert_eq(after_committed_reservation.initialize().status, SaveLoadResult.STATUS_LOADED)
	assert_true(after_committed_reservation.start_run().accepted)
	assert_eq(after_committed_reservation.session.attempt_id(), 2)
	var resumed_tick: StepResult = after_committed_reservation.step()
	assert_eq(resumed_tick.generation, 1, "session ActorRef generation restarts locally after load")
	assert_eq(resumed_tick.attempt_id, 2, "step event identity uses the reserved per-character attempt")
	after_committed_reservation.session.dispose()
	after_failed_reservation.session.dispose()
	assert_eq(DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_dir + "/profile.json")), OK)
	var reserved_store := ProfileSaveStore.create(_save_dir)
	reserved_store.template_slots = after_committed_reservation._template_slots()
	var reserved_reload := MvpGame.new(reserved_store)
	assert_eq(reserved_reload.initialize().status, SaveLoadResult.STATUS_RECOVERED_BACKUP)
	assert_true(reserved_reload.start_run().accepted)
	assert_eq(reserved_reload.session.attempt_id(), 3, "backup reservation also prevents attempt reuse")
	reserved_reload.session.dispose()


func test_start_pause_speed_stop_and_reload_lifecycle() -> void:
	assert_true(_game.select_character(&"warrior").accepted)
	var started: Dictionary = _game.start_run()
	assert_true(started.accepted)
	assert_eq(_game.get_read_model().app_state, "RUNNING")
	assert_eq(_game.session.spawner().accounting().accepted_total, 3)
	assert_true(_game.set_paused(true).accepted)
	assert_eq(_game.step(), null)
	assert_true(_game.set_time_scale(4).accepted)
	assert_true(_game.set_paused(false).accepted)
	assert_true(_game.step() != null)
	assert_true(_game.stop_run().accepted)
	assert_eq(_game.get_read_model().app_state, "MENU")
	assert_true(_game.start_run().accepted)
	assert_false(_game.clock().is_paused(), "a new run clears the previous manual pause")
	assert_true(_game.step() != null, "the restarted run advances")
	assert_true(_game.stop_run().accepted)
	var reloaded := MvpGame.new(ProfileSaveStore.create(_save_dir))
	assert_eq(reloaded.initialize().status, SaveLoadResult.STATUS_LOADED)
	assert_eq(reloaded.get_read_model().class_id, "warrior")
	assert_eq(reloaded.get_read_model().level, 1)
	reloaded.session.dispose()


func test_same_tick_death_reward_exp_and_full_inventory_drop_loss_are_composed_once() -> void:
	assert_true(_game.select_character(&"mage").accepted)
	var reward_events: Array[Dictionary] = []
	_game.event_published.connect(func(event: Dictionary) -> void:
		if String(event.get("type", "")) == "enemy_reward":
			reward_events.append(event.duplicate(true))
	)
	for _i: int in 24:
		_game._inventory.admit(&"bone_charm")
	var loot_content: LootContent = LootContent.fixture()
	# The normal drop must still consume its roll and be rejected by the full inventory,
	# while this one-entry table makes the rolled item identity deterministic.
	loot_content.tables[LootContent.TABLE_TIER1] = {"ids": [&"bone_charm"], "weights": [1]}
	loot_content.drop_pct_by_enemy[&"grunt"] = 100
	_game.loot_roller = LootRoller.create(loot_content)
	_game.director.schedule_override = [WaveEntry.create(&"w1c0s0", &"grunt", 1)]
	_game.director.schedule_override[0].edge = ArenaDefinition.EDGE_TOP
	_game.director.schedule_override[0].t = 0.5
	assert_true(_game.start_run().accepted)
	var death_event: SimEvent
	for _tick: int in 1000:
		var result: StepResult = _game.step()
		for event: SimEvent in result.events:
			if event.type == SimEvent.ACTOR_DIED and not event.actor.equals(_game._player):
				death_event = event
				break
		if death_event != null:
			break
	assert_not_null(death_event, "the bounded deterministic fixture enemy should die")
	assert_eq(_game._progression.exp_points, 6, "EXP survives even when inventory rejects loot")
	assert_eq(_game._inventory.size(), 24)
	assert_eq(_game._inventory.item_counter(), 24, "rejected loot does not consume another item identity")
	assert_eq(_game.last_message, "Inventory full; loot lost")
	assert_eq(reward_events.size(), 1)
	assert_eq(reward_events[0].loot_status, "rejected")
	assert_eq(reward_events[0].loot_template_id, "bone_charm", "the reward event carries the rolled item identity")
	var before: int = _game._progression.exp_points
	var replay := StepResult.new()
	replay.ran = true
	replay.generation = _game.session.generation()
	replay.attempt_id = _game.session.attempt_id()
	replay.character_id = _game._run_character_id
	replay.events.append(death_event)
	_game._on_phase5_pre_spawn(replay)
	assert_eq(_game._progression.exp_points, before, "duplicate same-attempt death cannot repeat EXP")
	assert_eq(_game._inventory.size(), 24, "duplicate death cannot retry rejected loot")


func test_paused_equipment_command_waits_for_phase_zero_after_resume() -> void:
	assert_true(_game.select_character(&"warrior").accepted)
	var item: InventoryAdmitResult = _game._inventory.admit(&"rusted_blade")
	assert_true(item.is_accepted())
	assert_true(_game.start_run().accepted)
	assert_true(_game.set_paused(true).accepted)
	watch_signals(_game)
	var queued: Dictionary = _game.equip(item.item_instance_id)
	assert_true(queued.accepted)
	assert_eq(queued.reason, &"queued_for_step")
	assert_eq(_game._equipment.item_in(&"weapon"), "")
	assert_true(_game._inventory.has_item(item.item_instance_id))
	assert_eq(_game.step(), null)
	assert_true(_game.set_paused(false).accepted)
	assert_true(_game.step().ran)
	assert_signal_emitted_with_parameters(_game, "action_completed", [queued.action_id, &"equip", true, &"ok"])
	assert_eq(_game._equipment.item_in(&"weapon"), item.item_instance_id)
	assert_false(_game._inventory.has_item(item.item_instance_id))


func test_phase_zero_equipment_batch_checkpoints_once_after_the_step_even_on_write_fault() -> void:
	assert_true(_game.select_character(&"warrior").accepted)
	var weapon: InventoryAdmitResult = _game._inventory.admit(&"rusted_blade")
	var armor: InventoryAdmitResult = _game._inventory.admit(&"patched_hide")
	assert_true(_game._checkpoint("focus").succeeded())
	assert_true(_game.start_run().accepted)
	var checkpoint_writes: Array[String] = []
	_game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase == "after_temp_write":
			checkpoint_writes.append(phase)
			return true
		return false
	assert_true(_game.set_paused(true).accepted)
	assert_true(_game.equip(weapon.item_instance_id).accepted)
	assert_true(_game.equip(armor.item_instance_id).accepted)
	assert_true(_game.set_paused(false).accepted)
	assert_true(_game.step().ran)
	assert_eq(_game._equipment.item_in(&"weapon"), weapon.item_instance_id)
	assert_eq(_game._equipment.item_in(&"armor"), armor.item_instance_id)
	assert_eq(checkpoint_writes.size(), 1, "the transaction batch checkpoints once at the completed step boundary")
	assert_true(_game.save_notice.begins_with("Save failed"), "the injected boundary write failure remains visible")
	_game.profile_store.fault_hook = Callable()
	assert_true(_game.request_focus_checkpoint().succeeded())
	var recovered := MvpGame.new(ProfileSaveStore.create(_save_dir))
	assert_eq(recovered.initialize().status, SaveLoadResult.STATUS_LOADED)
	assert_eq(recovered.get_read_model().equipment.weapon.item_instance_id, weapon.item_instance_id)
	assert_eq(recovered.get_read_model().equipment.armor.item_instance_id, armor.item_instance_id)
	recovered.session.dispose()


func test_discard_confirmation_is_invalidated_by_character_change() -> void:
	assert_true(_game.select_character(&"mage").accepted)
	var item: InventoryAdmitResult = _game._inventory.admit(&"rusted_blade")
	assert_true(_game._checkpoint("focus").succeeded())
	var confirmation: Dictionary = _game.discard(item.item_instance_id)
	assert_true(confirmation.accepted)
	assert_eq(confirmation.reason, &"confirmation_required")
	assert_true(_game.select_character(&"warrior").accepted)
	assert_true(_game.select_character(&"mage").accepted)
	var rejected: Dictionary = _game.confirm_discard(confirmation.action_id)
	assert_false(rejected.accepted)
	assert_eq(rejected.reason, &"obsolete_action")
	assert_true(_game._inventory.has_item(item.item_instance_id))


func test_same_tick_player_death_keeps_enemy_rewards_before_failed_run_resolution() -> void:
	assert_true(_game.select_character(&"mage").accepted)
	var loot_content: LootContent = LootContent.fixture()
	loot_content.drop_pct_by_enemy[&"grunt"] = 100
	_game.loot_roller = LootRoller.create(loot_content)
	_game.director.schedule_override = [WaveEntry.create(&"w1c0s0", &"grunt", 1)]
	_game.director.schedule_override[0].edge = ArenaDefinition.EDGE_TOP
	_game.director.schedule_override[0].t = 0.5
	assert_true(_game.start_run().accepted)
	var enemy: ActorRef = _game.session.spawner().actor_for(&"w1c0s0")
	assert_false(enemy.is_none())
	var player_state: ActorCombatState = _game._player_state()
	assert_true(player_state.change_stat_inputs(30, _game._equipment.contributions()).accepted)
	var player_hp: int = player_state.hp()
	player_state.apply_damage(DamageRequest.create(_game._player, _game._player, player_hp - 1 + player_state.final_stats().defense))
	var enemy_actor: Combatant = _game.session.host()._find(enemy)
	enemy_actor.position = Vector2(0.0, 20.0)
	var result: StepResult = _game.step()
	assert_true(result.events.any(func(event: SimEvent) -> bool: return event.type == SimEvent.ACTOR_DIED and event.actor.equals(_game._player)))
	assert_true(result.events.any(func(event: SimEvent) -> bool: return event.type == SimEvent.ACTOR_DIED and event.actor.equals(enemy)))
	assert_eq(_game._progression.exp_points, 6, "the enemy reward is applied before F07 resolves player death")
	assert_eq(_game.get_read_model().app_state, "FAILED")
	assert_false(_game.session.is_running(), "failed attempts stop further simulation steps")
	assert_true(_game.retry().accepted)
	assert_eq(_game.director.run.wave, 1, "retry restarts the same wave")


func test_obsolete_director_events_cannot_publish_or_mutate_active_wave() -> void:
	assert_true(_game.start_run().accepted)
	var row: Dictionary = _game._character_record(&"warrior")
	assert_eq(int(row.next_wave), 1)
	watch_signals(_game)
	var obsolete := ConquestEvent.new()
	obsolete.type = ConquestEvent.WAVE_COMPLETED
	obsolete.attempt_id = _game.session.attempt_id() - 1
	obsolete.event_id = 999
	obsolete.wave = 1
	obsolete.cycle = 0
	obsolete.identity = &"completed|old_attempt"
	_game._on_conquest_event(obsolete)
	assert_eq(int(row.next_wave), 1)
	assert_signal_not_emitted(_game, "event_published")
	var wrong_wave := ConquestEvent.new()
	wrong_wave.type = ConquestEvent.WAVE_COMPLETED
	wrong_wave.attempt_id = _game.session.attempt_id()
	wrong_wave.event_id = 999
	wrong_wave.wave = 2
	wrong_wave.cycle = 0
	_game._on_conquest_event(wrong_wave)
	assert_eq(int(row.next_wave), 1)
	assert_signal_not_emitted(_game, "event_published")


func test_same_numeric_attempt_from_other_character_is_rejected_by_stamped_origin() -> void:
	assert_true(_game.select_character(&"warrior").accepted)
	assert_true(_game.start_run().accepted)
	var old_event := ConquestEvent.new()
	old_event.type = ConquestEvent.WAVE_STARTED
	old_event.attempt_id = _game.session.attempt_id()
	old_event.session_generation = _game.session.generation()
	old_event.character_id = &"player_warrior"
	old_event.event_id = 900
	old_event.wave = 1
	old_event.cycle = 0
	old_event.identity = &"warrior_wave_1"
	assert_true(_game.stop_run().accepted)
	assert_true(_game.select_character(&"mage").accepted)
	assert_true(_game.start_run().accepted)
	assert_eq(_game.session.attempt_id(), old_event.attempt_id, "attempt counters are independent per character")
	assert_ne(_game.session.generation(), old_event.session_generation)
	watch_signals(_game)
	_game._on_conquest_event(old_event)
	assert_signal_not_emitted(_game, "event_published")
	assert_false(_game._character_record(&"mage").get("conquest_complete", false))


# Synthetic control uses the exact existing movement and attack intents.
class FoundationScriptedSource:
	extends IntentSource
	var actor: ActorRef
	var observed_query: ControllerTargetQuery
	var acquired_target: ActorRef = ActorRef.none()

	func _init(p_actor: ActorRef) -> void:
		actor = p_actor.duplicate_ref()

	func produce(query: ControllerTargetQuery, snapshot: SimulationSnapshot) -> IntentBatch:
		var batch := IntentBatch.new()
		var me := snapshot.find(actor)
		if me == null or me.actor.hp <= 0:
			return batch
		batch.moves.append(MoveIntent.toward_point(snapshot.tick * 2 + 1, actor, Vector2(100, 0), 0.0))
		observed_query = query
		var target := query.acquire_target(actor, TargetPolicy.reach())
		acquired_target = target.duplicate_ref()
		if not target.is_none() and me.cooldown_ticks == 0:
			batch.attacks.append(AttackIntent.create(snapshot.tick * 2 + 2, actor, target))
		return batch


func test_foundation_can_inject_one_player_source_without_a_renderer() -> void:
	var calls: Array[ActorRef] = []
	var sources: Array[FoundationScriptedSource] = []
	var factory := func(_class_id: StringName, actor: ActorRef, _diagnostics: ValidationResult) -> IntentSource:
		calls.append(actor.duplicate_ref())
		var source := FoundationScriptedSource.new(actor)
		sources.append(source)
		return source
	var game := MvpGame.new(ProfileSaveStore.create(_save_dir + "_control"), null, null, factory)
	assert_true(game.initialize().has_profile())
	game.director.schedule_override = [WaveEntry.create(&"w1c0s0", &"grunt", 1)]
	game.director.schedule_override[0].edge = ArenaDefinition.EDGE_TOP
	game.director.schedule_override[0].t = 0.5
	assert_true(game.start_run().accepted)
	assert_eq(calls.size(), 1)
	if calls.size() == 1:
		var actor: ActorRef = calls[0]
		var before: Vector2 = game.snapshot().find(actor).actor.position
		assert_false(game.session.bind_player_source(FoundationScriptedSource.new(actor)), "one player source per attempt")
		var enemy: ActorRef = game.session.spawner().actor_for(&"w1c0s0")
		assert_false(enemy.is_none())
		if not enemy.is_none():
			game.session.host()._find(enemy).position = Vector2(20, 0)
			var result: StepResult = game.step()
			assert_gt(game.snapshot().find(actor).actor.position.x, before.x, "injected movement uses the same host")
			var hits: Array[SimEvent] = result.events.filter(func(event: SimEvent) -> bool: return event.type == SimEvent.ATTACK_HIT and event.actor.equals(actor))
			assert_eq(hits.size(), 1, "injected attack resolves through authoritative combat")
			if hits.size() == 1:
				assert_eq(hits[0].amount, 18)
				assert_true(hits[0].other_actor.equals(enemy))
			assert_eq(game.snapshot().find(enemy).actor.hp, 22, "normal warrior damage, no alternate combat engine")
			assert_true(sources[0].acquired_target.equals(enemy), "query worked inside the phase")
			assert_not_null(sources[0].observed_query)
			if sources[0].observed_query != null:
				assert_true(sources[0].observed_query.acquire_target(actor, TargetPolicy.any()).is_none(), "host closes the actual phase capability")
	game.stop_run()
	assert_true(game.start_run().accepted)
	assert_eq(calls.size(), 2, "new attempt gets a fresh source")
	game.stop_run()
	game.session.dispose()


func test_foundation_roster_ids_are_explicit_and_save_v1_compatible() -> void:
	assert_eq(V1Roster.character_id_for_class(&"warrior"), &"player_warrior")
	assert_eq(V1Roster.character_id_for_class(&"mage"), &"player_mage")
	assert_eq(V1Roster.character_id_for_class(&"unknown"), &"")
	assert_false(V1Roster.matches(&"player_warrior", &"mage"))
	assert_true(_game.select_character_id(&"player_mage").accepted)
	assert_eq(_game.get_read_model().selected_character_id, "player_mage")
	assert_false(_game.select_character_id(&"unknown_character").accepted)
	assert_eq(_game.get_read_model().selected_character_id, "player_mage")
	var reloaded := MvpGame.new(ProfileSaveStore.create(_save_dir))
	assert_true(reloaded.initialize().has_profile())
	assert_eq(reloaded.get_read_model().selected_character_id, "player_mage")
	assert_eq(reloaded.get_read_model().class_id, "mage")
	reloaded.session.dispose()
