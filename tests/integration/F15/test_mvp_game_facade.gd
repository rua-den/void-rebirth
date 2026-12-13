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
	assert_true(store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	var candidate := MvpGame.new(store)
	var loaded: SaveLoadResult = candidate.initialize()
	assert_eq(loaded.status, SaveLoadResult.STATUS_FAILED)
	assert_false(candidate._initialized, "invalid references are rejected before replacing application state")
	candidate.session.dispose()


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
	var reloaded := MvpGame.new(ProfileSaveStore.create(_save_dir))
	assert_eq(reloaded.initialize().status, SaveLoadResult.STATUS_LOADED)
	assert_eq(reloaded.get_read_model().class_id, "warrior")
	assert_eq(reloaded.get_read_model().level, 1)
	reloaded.session.dispose()


func test_same_tick_death_reward_exp_and_full_inventory_drop_loss_are_composed_once() -> void:
	assert_true(_game.select_character(&"mage").accepted)
	for _i: int in 24:
		_game._inventory.admit(&"bone_charm")
	var loot_content: LootContent = LootContent.fixture()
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
	var before: int = _game._progression.exp_points
	var replay := StepResult.new()
	replay.ran = true
	replay.generation = _game.session.generation()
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
