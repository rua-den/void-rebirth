extends GutTest
## Explicit W1 fixture balance on the actual MvpMain / Director / shared host.
## No project launch policy, external save, or production balance is changed.
## EXT-60: v4 world records; new profiles are save version 4.
const V2Shape = preload("res://tests/integration/V101_LOOP_SAVE/v2_shape.gd")

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const W1SceneFixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const DIRECTORY := "user://saves_v101/w1_conquest_reward_test/"
var _quit_policy: bool


func before_each() -> void:
	_quit_policy = get_tree().auto_accept_quit
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	_clear_fixture()


func after_each() -> void:
	get_tree().auto_accept_quit = _quit_policy
	_clear_fixture()
	DirAccess.remove_absolute(DIRECTORY)


func _clear_fixture() -> void:
	for file: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + file)


func _store(skills: Dictionary = {}) -> ProfileSaveStore:
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101(V101W1BattleContent.item_catalog(), diag, DIRECTORY, skills)
	assert_not_null(store, diag.summary())
	return store


func _pilot(distinct_farm_table: bool = false) -> V101ConquestRewards.Pilot:
	var content := LootContent.fixture()
	for table: StringName in content.tables:
		content.tables[table] = {"ids": [&"w1_starter_wand"], "weights": [1]}
	if distinct_farm_table:
		content.tables[LootContent.TABLE_TIER2] = {"ids": [&"w1_starter_sword"], "weights": [1]}
		content.tables[LootContent.TABLE_BOSS] = {"ids": [&"w1_starter_sword"], "weights": [1]}
	content.drop_pct_by_enemy = {&"grunt": 100, &"swarmer": 100, &"brute": 100}
	var diag := ValidationResult.new()
	var pilot := V101ConquestRewards.create_pilot(content, ExpFixtureData.W1_MASTERY_RATIO_BPS, V101W1BattleContent.item_catalog(), diag)
	assert_not_null(pilot, diag.summary())
	return pilot


func _open(store: ProfileSaveStore, pilot: V101ConquestRewards.Pilot) -> Control:
	var main := MAIN.instantiate() as Control
	main.set_script(W1SceneFixture)
	var diag := ValidationResult.new()
	var runtime := V101ProfileRuntime.create(store, V101W1BattleContent.item_catalog(), diag, pilot)
	assert_not_null(runtime, diag.summary())
	assert_true(runtime.initialize(123).has_profile())
	assert_true(main.call("inject_fixture", null, runtime), "Preserve the existing detached W1 reward pilot.")
	add_child_autofree(main)
	return main


func _hero(game: MvpGame) -> ActorRef:
	for snapshot: CombatantSnapshot in game.snapshot().actors:
		if snapshot.team == Combatant.Team.PLAYER:
			return snapshot.actor.actor
	return ActorRef.none()


func _enemy(game: MvpGame) -> ActorRef:
	for snapshot: CombatantSnapshot in game.snapshot().actors:
		if snapshot.team == Combatant.Team.ENEMY:
			return snapshot.actor.actor
	return ActorRef.none()


func _hashes() -> Dictionary:
	var result: Dictionary = {}
	for file: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
		result[file] = FileAccess.get_sha256(DIRECTORY + file)
	return result


func test_typed_immediate_and_delayed_hits_preserve_one_actual_lethal_origin_in_either_order() -> void:
	for first: StringName in [&"wand", &"sword"]:
		var host := SimulationHost.new()
		var diag := ValidationResult.new()
		assert_true(host.start(1, diag, 7, &"char_1", true), diag.summary())
		var heroes: Dictionary = {}
		var second := &"sword" if first == &"wand" else &"wand"
		for family: StringName in [first, second]:
			var spawn := V101W1BattleContent.player_spawn(&"char_1", family, 1, Vector2.ZERO, [])
			if family == &"wand":
				spawn.action_definitions[0].windup_ticks = 7
			heroes[family] = host.register_actor(spawn, diag)
		var grunt := V101W1BattleContent.enemy_spawn(&"grunt", Vector2(30, 0), 1)
		grunt.profile.base.max_hp = 10
		var target := host.register_actor(grunt, diag)
		assert_true(diag.is_valid(), diag.summary())
		assert_eq(host.submit_attack(AttackIntent.create(1, heroes[second], target)), &"")
		assert_eq(host.submit_attack(AttackIntent.create(1, heroes[first], target)), &"")
		var arena := ArenaView.new()
		add_child_autofree(arena)
		arena.fx_layer().set_scope(1, &"char_1", 7)
		arena.fx_layer().bind_player(heroes[&"wand"].actor_id, &"base")
		var saw_bolt := false
		var hits: Array[SimEvent] = []
		var deaths: Array[SimEvent] = []
		for tick: int in 14:
			var resolved := host.step()
			var positions := CombatVisualProjection.actor_positions(host.snapshot())
			arena.apply_typed_combat_events(CombatVisualProjection.resolved_events(resolved, positions))
			for effect: Dictionary in arena.fx_layer().live_effects():
				if effect.kind == FxEffect.Kind.BOLT:
					saw_bolt = true
			for event: SimEvent in resolved.events:
				if event.type == SimEvent.ATTACK_HIT:
					hits.append(event)
				elif event.type == SimEvent.ACTOR_DIED:
					deaths.append(event)
		assert_true(saw_bolt, "The admitted Wand projectile reached the real FX layer.")
		var effects := arena.fx_layer().live_effects()
		assert_false(effects.any(func(effect: Dictionary) -> bool: return effect.kind == FxEffect.Kind.BOLT),
			"Real terminal rows retire the flight even if this damage application changed no HP.")
		assert_eq(effects.any(func(effect: Dictionary) -> bool: return effect.kind == FxEffect.Kind.ARCANE_IMPACT), first == &"wand",
			"The zero-applied Wand terminal does not create a false hit effect.")
		assert_eq(hits.size(), 2)
		assert_eq(deaths.size(), 1)
		if hits.size() == 2 and deaths.size() == 1:
			assert_eq(hits[0].tick, 12)
			assert_eq(hits[1].tick, 12)
			assert_eq(hits[0].origin_family_id, first)
			assert_eq(hits[1].origin_family_id, second)
			assert_eq(hits[0].applied_damage, 10)
			assert_eq(hits[1].applied_damage, 0)
			assert_true(hits[0].killed)
			assert_false(hits[1].killed)
			assert_true(deaths[0].actor.equals(target))
		host.stop()


func test_real_conquest_awards_before_checkpoint_then_retries_without_reroll_and_reopens() -> void:
	var pilot := _pilot()
	var store := _store()
	var seed := V101ProfileRuntime.create(store, V101W1BattleContent.item_catalog(), ValidationResult.new())
	assert_true(seed.initialize(123).has_profile())
	var initial := seed.snapshot()
	initial["characters"]["char_1"]["exp"] = 2100  # Three real small kills from the exact 24-point threshold.
	assert_true(store.save_snapshot(SaveSnapshot.create(initial)).succeeded())
	var main := _open(store, pilot)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.equip("item_1", runtime.revision()).accepted)
	var rewards: Array[Dictionary] = []
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.type == "enemy_reward":
			rewards.append(event))
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	var hashes_before := _hashes()
	var hero := _hero(game)
	assert_false(hero.is_none())
	for tick: int in 1400:
		game.step()
		if not rewards.is_empty():
			break
	assert_eq(rewards.size(), 1)
	if rewards.is_empty():
		fail_test("No authoritative kill in the real Wave 1.")
		return
	assert_eq(rewards[0].exp, 100)
	assert_eq(rewards[0].get("exp_scale", 1), 100)
	assert_eq(rewards[0].origin_family, "sword")
	assert_eq(rewards[0].loot_status, LootDelivery.STATUS_ADMITTED)
	assert_eq(runtime.selected_row()["exp"], 2200)
	assert_eq(runtime.selected_row()["mastery_by_family"], {"sword": 10})
	assert_eq(runtime.selected_row()["reward_claim_ids"].size(), 1)
	assert_eq(runtime.item(&"item_3").template_id(), &"w1_starter_wand")
	assert_eq(_hashes(), hashes_before, "No disk writes on the kill tick.")
	var credited := runtime.snapshot()
	var live_rng: RandomNumberGenerator = game.get("_loot_rng")
	var after_roll := live_rng.state
	store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	assert_false(game.request_focus_checkpoint().succeeded())
	assert_true(game.save_notice.begins_with("Save failed"))
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_true(game.step() != null, "Save failure cannot pause the shared simulation.")
	assert_eq(runtime.snapshot(), credited)
	assert_eq(live_rng.state, after_roll)
	assert_eq(_hashes(), hashes_before, "Neither recoverable copy is replaced by an interrupted temp write.")
	assert_eq(store.load_snapshot().snapshot.duplicate_data()["characters"]["char_1"]["exp"], 2100)
	store.fault_hook = Callable()
	assert_true(game.request_focus_checkpoint().succeeded())
	assert_eq(store.load_snapshot().snapshot.duplicate_data(), credited)
	assert_eq(rewards.size(), 1)
	assert_eq(live_rng.state, after_roll)
	assert_eq(game.save_notice, "")

	for tick: int in 4000:
		game.step()
		if runtime.selected_row()["level"] == 2 and not _enemy(game).is_none():
			break
	assert_eq(runtime.selected_row()["level"], 2)
	assert_eq(runtime.selected_row()["earned_attribute_points"], 5)
	assert_eq(runtime.selected_row()["unspent_attribute_points"], 5)
	assert_eq(game.session.host().actor_state(hero).level(), 2)
	assert_gt(int(store.load_snapshot().snapshot.duplicate_data()["characters"]["char_1"]["world_progress"]["areas"]["area_01"]["next_wave"]), 1)
	var enemy := _enemy(game)
	assert_false(enemy.is_none())
	if enemy.is_none():
		return
	# Controlled lethal setup on the same live HP owner; Director processes the actual death.
	var lethal := DamageRequest.create_v101(enemy, hero, StatBlock.create(1, 10000, 0), DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_true(game.session.host().actor_state(hero).apply_damage(lethal).killed)
	game.step()
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_true(game.director.is_failed())
	assert_false(game.session.is_running())
	var after_death := runtime.snapshot()
	assert_eq(store.load_snapshot().snapshot.duplicate_data(), after_death)
	assert_true(game.retry().accepted)
	game.clock().set_process(false)
	assert_eq(game.session.attempt_id(), 2)
	assert_eq(game.session.host().actor_state(_hero(game)).level(), 2)
	assert_eq(runtime.snapshot()["item_instances"], after_death["item_instances"])
	assert_eq(runtime.selected_row()["reward_claim_ids"], [], "A successful retry retains awards, not closed attempt receipts.")
	var previous_count := rewards.size()
	for tick: int in 1600:
		game.step()
		if rewards.size() > previous_count:
			break
	assert_eq(rewards.size(), previous_count + 1)
	if rewards.size() > previous_count:
		assert_eq(rewards[-1].attempt_id, 2)
		assert_eq(runtime.selected_row()["reward_claim_ids"].size(), 1, "The new attempt can earn the same scheduled spawn once.")
	assert_true(game.stop_run().accepted)
	assert_true(game.request_quit_checkpoint().succeeded())
	var persisted := runtime.snapshot()
	main.queue_free()
	await get_tree().process_frame
	var reopened := _open(_store(), pilot)
	await get_tree().process_frame
	var restored: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_eq(restored.snapshot(), persisted)
	assert_eq(restored.selected_row()["mastery_by_family"], runtime.selected_row()["mastery_by_family"])


func test_replayed_entitlement_and_rejected_batch_preserve_rerolled_items_and_rng() -> void:
	var catalog := V101W1BattleContent.item_catalog()
	var diag := ValidationResult.new()
	var runtime := V101ProfileRuntime.create(_store(), catalog, diag, _pilot())
	assert_not_null(runtime, diag.summary())
	assert_true(runtime.initialize(123).has_profile())
	assert_true(runtime.menu_loadout(&"equip", &"item_1", runtime.revision(), true, diag), diag.summary())
	assert_eq(runtime.reserve_attempt(runtime.revision(), true, diag), 1)
	var original := runtime.snapshot()
	var items := V101ItemWireCodec.decode(original, catalog, diag)
	assert_not_null(items, diag.summary())
	var table := ExpFixtureData.w1_table()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var seed_state := rng.state
	var pilot := _pilot()
	var first := {"actor_id": 2, "character_id": "char_1", "attempt_id": 1,
		"spawn_id": "w1c0g1", "profile_id": "grunt", "scale_wave": 1, "origin_family": "wand"}
	var late := {"actor_id": 3, "character_id": "char_1", "attempt_id": 2,
		"spawn_id": "w1c0g2", "profile_id": "grunt", "scale_wave": 1, "origin_family": "sword"}
	assert_true(V101ConquestRewards.stage(original, items, [first, late], table, pilot, rng, diag).is_empty())
	assert_false(diag.is_valid())
	assert_eq(rng.state, seed_state)
	assert_eq(runtime.snapshot(), original)
	diag = ValidationResult.new()
	var initial := V101ConquestRewards.stage(original, items, [first], table, pilot, rng, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(initial.is_empty())
	if initial.is_empty():
		return
	assert_eq(initial.profile["characters"]["char_1"]["mastery_by_family"], {"wand": 10})
	assert_ne(initial.rng_state, seed_state)
	rng.state = initial.rng_state
	assert_true(V101ConquestRewards.stage(initial.profile, initial.items, [first], table, pilot, rng, diag).is_empty())
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(rng.state, initial.rng_state)
	assert_eq(initial.items.inventory(&"char_1"), [&"item_2", &"item_3"])
	var capped := original.duplicate(true)
	capped["characters"]["char_1"].merge({"level": 30, "earned_attribute_points": 145,
		"unspent_attribute_points": 145}, true)
	var reserve := V101ConquestRewards.stage(capped, items, [first], table, pilot, rng, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(reserve.is_empty())
	if not reserve.is_empty():
		var row: Dictionary = reserve.profile["characters"]["char_1"]
		assert_eq(row.level, 30)
		assert_eq(row.exp, 0)
		assert_eq(row.exp_reserve, 100)
		assert_eq(row.mastery_by_family, {"wand": 10})
		assert_eq(row.earned_attribute_points, 145)


func test_real_delayed_wand_awards_level_on_mutual_death_without_reviving_base() -> void:
	var store := _store()
	var catalog := V101W1BattleContent.item_catalog()
	var seed := V101ProfileRuntime.create(store, catalog, ValidationResult.new())
	assert_true(seed.initialize(123).has_profile())
	var before := seed.snapshot()
	before["characters"]["char_1"]["exp"] = 2300
	assert_true(store.save_snapshot(SaveSnapshot.create(before)).succeeded())
	var main := _open(store, _pilot())
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.equip("item_2", runtime.revision()).accepted)
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	var hero := _hero(game)
	var host := game.session.host()
	var hp_owner := host.actor_state(hero)
	var hostile := _wait_for_enemy(game)
	assert_false(hostile.is_none())
	if hostile.is_none():
		return
	# Use the actual scheduled foe and auto-cast. Isolate its motion only
	# so the lethal contact and defeat can share one known logical tick.
	var sources: Array[IntentSource] = host.get("_sources")
	for source: IntentSource in sources.duplicate():
		if source is EnemyChaseSource:
			sources.erase(source)
	var bodies: Dictionary = host.get("_combatants")
	var opposing: Combatant = bodies[hostile.actor_id]
	var player: Combatant = bodies[hero.actor_id]
	opposing.position = player.position + Vector2(95, 0)
	var launch: SimEvent
	for i in 30:
		var step := game.step()
		for event: SimEvent in step.events:
			if event.type == SimEvent.PROJECTILE_RELEASED and event.actor.equals(hero):
				launch = event
		if launch != null:
			break
	assert_not_null(launch)
	if launch == null:
		return
	var contact := launch.tick + 18
	assert_eq(launch.trajectory["arrival_tick"], contact + 1)
	while host.tick() < contact:
		game.step()
	assert_eq(host.actor_state(hostile).hp(), 40, "The moving bolt has not yet entered contact radius.")
	var lethal := DamageRequest.create_v101(hostile, hero, StatBlock.create(1, 10000, 0), DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_true(hp_owner.apply_damage(lethal).killed)
	var resolved := game.step()
	var deaths: Array[int] = []
	var found_contact := false
	for event: SimEvent in resolved.events:
		if event.type == SimEvent.ACTOR_DIED:
			deaths.append(event.actor.actor_id)
		if event.type == SimEvent.ATTACK_HIT and event.action_sequence == launch.action_sequence:
			found_contact = event.tick == contact and event.killed and event.origin_family_id == &"wand"
	assert_true(found_contact, "Detached Wand contact survives its caster's same-tick death.")
	assert_eq(deaths, [hero.actor_id, hostile.actor_id])
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_false(hp_owner.is_alive())
	assert_eq(hp_owner.level(), 1, "Do not reconcile stats onto a corpse.")
	assert_eq(runtime.selected_row()["level"], 2)
	assert_eq(runtime.selected_row()["mastery_by_family"], {"wand": 10})
	assert_eq(runtime.selected_row()["reward_claim_ids"], [], "Terminal cleanup may retire the receipt, not the simultaneous award.")
	assert_eq(store.load_snapshot().snapshot.duplicate_data(), runtime.snapshot())


func test_real_base_reward_accepts_other_rank_with_bound_skill_catalog() -> void:
	var skills := V101SkillCatalog.save_projection()
	var catalog := V101W1BattleContent.item_catalog()
	var store := _store(skills)
	var seed := V101ProfileRuntime.create(store, catalog, ValidationResult.new())
	assert_true(seed.initialize(123).has_profile())
	var before := seed.snapshot()
	var rank := V101ProfileSaveCodec.new_character("char_2", 915)
	# V101-D50/D51: an authored id, learned with the point earned at Lv.31.
	rank.merge({"class_id": "warrior", "rank_id": "rank_1", "level": 31,
		"earned_attribute_points": 152, "unspent_attribute_points": 152, "skill_points": 0,
		"learned_skills": {"warrior_war_cry": 1}, "skill_loadout": ["warrior_war_cry"]}, true)
	before["characters"]["char_2"] = rank
	before["next_character_counter"] = 3
	assert_true(store.save_snapshot(SaveSnapshot.create(before)).succeeded())

	var main := _open(store, _pilot())
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.equip("item_1", runtime.revision()).accepted)
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	var earned := false
	for tick: int in 1400:
		for event: SimEvent in game.step().events:
			earned = earned or (event.killed and event.origin_family_id == &"sword")
		if earned:
			break
	assert_true(earned, "Real selected Base has killed the enemy.")
	assert_eq(runtime.selected_row()["exp"], 100)
	assert_eq(runtime.selected_row()["mastery_by_family"], {"sword": 10})
	assert_eq(runtime.selected_row()["reward_claim_ids"].size(), 1)
	assert_eq(runtime.snapshot()["characters"]["char_2"], rank)
	assert_true(game.request_focus_checkpoint().succeeded())
	assert_eq(store.load_snapshot().snapshot.duplicate_data(), runtime.snapshot())
	assert_true(game.stop_run().accepted)
	await get_tree().process_frame


func test_real_completed_typed_conquest_farms_without_wave_regression_or_wrong_loot_table() -> void:
	var store := _store()
	var seed := V101ProfileRuntime.create(store, V101W1BattleContent.item_catalog(), ValidationResult.new())
	assert_true(seed.initialize(123).has_profile())
	var profile := seed.snapshot()
	profile["characters"]["char_1"]["world_progress"]["areas"]["area_01"]["next_wave"] = 30
	assert_true(store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	var pilot := _pilot(true)
	var main := _open(store, pilot)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var rewards: Array[Dictionary] = []
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.type == "enemy_reward":
			rewards.append(event))
	assert_true(game.equip("item_1", runtime.revision()).accepted)
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	assert_eq(game.get_read_model()["run_mode"], "CONQUEST")
	assert_eq(game.get_read_model()["wave"], 30)
	var before_unlock: Array[Dictionary] = []
	var facade: WeakRef = weakref(game)
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.type == String(ConquestEvent.CONQUEST_COMPLETED):
			var hashes := _hashes()
			var focus := (facade.get_ref() as MvpGame).request_focus_checkpoint()
			assert_false(focus.succeeded())
			assert_true(focus.diagnostics.has_code(&"checkpoint_busy"))
			assert_eq(_hashes(), hashes, "The external focus request cannot write an uncommitted boss frontier.")
			before_unlock.append(runtime.selected_row()))
	var boss := ActorRef.none()
	for tick: int in 30:
		game.step()
		for entry: CombatantSnapshot in game.snapshot().actors:
			if entry.actor.definition_id == WaveFixture.BOSS_PROFILE:
				boss = entry.actor.actor
		if not boss.is_none():
			break
	assert_false(boss.is_none())
	if boss.is_none():
		return
	assert_true(_fixture_lethal(game, boss), "Controlled boss kill through the existing HP owner.")
	game.step()
	assert_eq(rewards.size(), 1)
	if not rewards.is_empty():
		assert_eq(rewards[0].loot_template_id, "w1_starter_sword")
	assert_eq(before_unlock.size(), 1)
	if before_unlock.size() == 1:
		assert_false(before_unlock[0]["world_progress"]["conquest_complete"])
		assert_eq(before_unlock[0]["reward_claim_ids"].size(), 1, "No boss trim before committed unlock.")
	assert_eq(runtime.selected_row()["reward_claim_ids"], [])
	var uncredited: Dictionary = V2Shape.cleared_world()
	uncredited["foundation_complete"] = false # EXT-05: a Warden clear gives no promotion credit.
	var expected_world := {"next_wave": 30, "conquest_complete": true, "area_unlocks": ["area_01", "area_02"]}
	assert_eq(runtime.selected_row()["world_progress"], expected_world)
	assert_eq(store.load_snapshot().snapshot.duplicate_data()["characters"]["char_1"]["world_progress"], uncredited)
	assert_eq(game.get_read_model()["area_unlocks"], expected_world.area_unlocks)

	for tick: int in 3300:
		if game.director.run.farm:
			for entry: CombatantSnapshot in game.snapshot().actors:
				if entry.team == Combatant.Team.ENEMY:
					_fixture_lethal(game, entry.actor.actor)
		if game.step() == null or (game.director.run.farm and
				game.director.run.phase == ConquestRun.Phase.INTERMISSION):
			break
	assert_eq(game.get_read_model()["run_mode"], "FARM")
	assert_eq(game.get_read_model()["wave"], WaveFixture.FARM_WAVE)
	assert_eq(game.director.run.phase, ConquestRun.Phase.INTERMISSION)
	assert_gt(rewards.size(), 1)
	if rewards.size() > 1:
		assert_eq(rewards[1].loot_template_id, "w1_starter_wand", "Farm uses the Tier 3 fixture, not wave-20 Tier 2.")
	assert_eq(runtime.selected_row()["world_progress"], expected_world)
	assert_eq(store.load_snapshot().snapshot.duplicate_data()["characters"]["char_1"]["world_progress"], uncredited)
	assert_true(game.stop_run().accepted)
	main.queue_free()
	await get_tree().process_frame

	var reopened := _open(_store(), pilot)
	await get_tree().process_frame
	var loaded: MvpGame = reopened.get("_game")
	var loaded_runtime: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_true(loaded.start_run(loaded_runtime.revision()).accepted)
	loaded.clock().set_process(false)
	assert_eq(loaded.get_read_model()["run_mode"], "FARM")
	assert_eq(loaded.get_read_model()["wave"], WaveFixture.FARM_WAVE)
	assert_eq(loaded.director.run.cycle, 1)
	assert_eq(loaded_runtime.selected_row()["world_progress"], expected_world)
	assert_true(loaded.stop_run().accepted)
	await get_tree().process_frame


func test_farm_receipts_bound_by_retired_scope_with_failed_checkpoint_and_late_replay() -> void:
	var store := _store()
	var pilot := _pilot()
	var seed := V101ProfileRuntime.create(store, V101W1BattleContent.item_catalog(), ValidationResult.new())
	assert_true(seed.initialize(123).has_profile())
	var profile := seed.snapshot()
	profile["characters"]["char_1"]["world_progress"] = V2Shape.cleared_world()
	assert_true(store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	var main := _open(store, pilot)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.equip("item_1", runtime.revision()).accepted)
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	var rng: RandomNumberGenerator = game.get("_loot_rng")
	var current_deaths: Array[StepResult] = []
	game.session.phase5_pre_spawn.connect(func(step: StepResult) -> void:
		if step.events.any(func(event: SimEvent) -> bool:
			return event.type == SimEvent.ACTOR_DIED and not event.actor.equals(_hero(game))):
			current_deaths.append(step))
	var first := _kill_farm_enemy(game)
	assert_not_null(first)
	if first == null:
		return
	var committed := runtime.snapshot()
	assert_eq(committed["characters"]["char_1"]["reward_claim_ids"].size(), 1)
	var premature := ConquestEvent.new()
	premature.type = ConquestEvent.WAVE_COMPLETED
	premature.character_id = first.character_id
	premature.attempt_id = first.attempt_id
	premature.session_generation = first.generation
	premature.wave = game.director.run.wave
	premature.cycle = game.director.run.cycle
	runtime.note_retired_reward_scope(premature, game.director)
	assert_true(game.request_focus_checkpoint().succeeded(), "A matching event envelope alone cannot close a live scope.")
	assert_eq(runtime.snapshot(), committed)
	var hashes := _hashes()
	store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	_finish_farm_cycle(game)
	var closed := runtime.snapshot()
	var retired: Array = closed["characters"]["char_1"]["reward_claim_ids"]
	assert_gt(retired.size(), 1)
	assert_eq(_hashes(), hashes)
	assert_eq(store.load_snapshot().snapshot.duplicate_data(), committed, "Crash/reopen before retry sees the last successful graph only.")
	assert_true(game.save_notice.begins_with("Save failed"))
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	# No fake/reset scope: tick through the existing director to the next Farm cycle,
	# where the exact old StepResult still has matching attempt, generation and character.
	var next := _kill_farm_enemy(game)
	assert_not_null(next)
	if next == null:
		return
	assert_eq(game.director.run.cycle, 2)
	var pending := runtime.snapshot()
	var pending_claims: Array = pending["characters"]["char_1"]["reward_claim_ids"]
	assert_eq(pending_claims.size(), retired.size() + 1)
	var rollback_rng := rng.state
	var revision := runtime.revision()
	runtime.note_retired_reward_scope(premature, game.director)
	game._on_phase5_pre_spawn(first)
	game._on_phase5_pre_spawn(next)
	assert_eq(runtime.snapshot(), pending, "Closed-wave and active duplicate delivery cannot re-award or reroll.")
	assert_eq(rng.state, rollback_rng)
	assert_eq(runtime.revision(), revision)
	# Exercise failure after real primary rotation; recoverable backup remains exact.
	store.fault_hook = func(phase: String) -> bool: return phase == "after_primary_to_backup"
	assert_false(game.request_focus_checkpoint().succeeded())
	assert_eq(runtime.snapshot(), pending, "Failed compaction retains full in-memory receipts/items.")
	assert_false(FileAccess.file_exists(DIRECTORY + ProfileSaveStore.FILE_NAME))
	assert_eq(FileAccess.get_sha256(DIRECTORY + ProfileSaveStore.BACKUP_NAME), hashes[ProfileSaveStore.FILE_NAME])
	var recovered := V101ProfileRuntime.create(_store(), V101W1BattleContent.item_catalog(), ValidationResult.new(), pilot)
	assert_true(recovered.initialize(991).has_profile())
	assert_eq(recovered.snapshot(), committed)
	store.fault_hook = Callable()
	assert_true(game.request_focus_checkpoint().succeeded())
	pending["characters"]["char_1"]["reward_claim_ids"] = [pending_claims[-1]]
	assert_eq(runtime.snapshot(), pending, "Only closed prefix may disappear; newly earned receipt/EXP/items/rolls stay.")
	assert_eq(store.load_snapshot().snapshot.duplicate_data(), pending)
	assert_eq(runtime.revision(), revision, "Internal bookkeeping must not stale an otherwise current UI.")
	assert_eq(rng.state, rollback_rng)
	game._on_phase5_pre_spawn(first)
	game._on_phase5_pre_spawn(next)
	assert_eq(runtime.snapshot(), pending)
	assert_eq(rng.state, rollback_rng)
	# Actual authored Farm cycles, step/phase boundaries and existing save store.
	# First closes cycle 2, then 8 more genuine cycles on the same attempt.
	for cycle: int in range(2, 11):
		if cycle != 2:
			assert_not_null(_kill_farm_enemy(game))
		assert_eq(game.director.run.cycle, cycle)
		assert_eq(runtime.selected_row()["reward_claim_ids"].size(), 1)
		_finish_farm_cycle(game)
		assert_eq(runtime.selected_row()["reward_claim_ids"], [])
		assert_eq(store.load_snapshot().snapshot.duplicate_data(), runtime.snapshot())
	assert_gt(current_deaths.size(), 200)
	assert_gt(int(runtime.selected_row()["level"]), 1)
	assert_true(runtime.selected_row()["world_progress"]["conquest_complete"])
	assert_eq(game.session.attempt_id(), 1)
	assert_true(game.stop_run().accepted)
	var exact := runtime.snapshot()
	main.queue_free()
	await get_tree().process_frame
	var reopened := _open(_store(), pilot)
	await get_tree().process_frame
	var resumed: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_eq(resumed.snapshot(), exact, "Exact progressed and rolled graph survives reopen.")


func test_attempt_retirement_needs_both_copies_and_only_touches_selected_history() -> void:
	var store := _store()
	var pilot := _pilot()
	var catalog := V101W1BattleContent.item_catalog()
	var seed := V101ProfileRuntime.create(store, catalog, ValidationResult.new())
	assert_true(seed.initialize(123).has_profile())
	var profile := seed.snapshot()
	var first: Dictionary = profile["characters"]["char_1"]
	first["attempt_counter"] = 5
	first["reward_claim_ids"] = ["char_1|3|historical_reward", "char_1|5|active_at_stop"]
	var second := V101ProfileSaveCodec.new_character("char_2", 915)
	second["attempt_counter"] = 7
	second["reward_claim_ids"] = ["char_2|7|keep_until_this_character_reserves"]
	profile["characters"]["char_2"] = second
	profile["next_character_counter"] = 3
	assert_true(store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	var main := _open(store, pilot)
	await get_tree().process_frame
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var game: MvpGame = main.get("_game")
	assert_true(game.equip("item_1", runtime.revision()).accepted)
	var primaries: Array[int] = []
	store.fault_hook = func(phase: String) -> bool:
		if phase == "after_temp_verify":
			primaries.append(1)
			return primaries.size() == 2
		return false
	assert_false(game.start_run(runtime.revision()).accepted)
	assert_false(game.session.is_running())
	var consumed := runtime.snapshot()
	var row: Dictionary = consumed["characters"]["char_1"]
	assert_eq(row["attempt_counter"], 6)
	assert_eq(row["reward_claim_ids"], first["reward_claim_ids"])
	assert_eq(store.load_snapshot().snapshot.duplicate_data(), consumed)
	assert_eq(_saved_copy(ProfileSaveStore.BACKUP_NAME)["characters"]["char_1"]["attempt_counter"], 5)
	assert_eq(consumed["characters"]["char_2"], second)
	store.fault_hook = Callable()
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	assert_eq(game.session.attempt_id(), 7, "Failed reservation high-water is consumed, never reused.")
	var compact := runtime.snapshot()
	consumed["characters"]["char_1"]["attempt_counter"] = 7
	consumed["characters"]["char_1"]["reward_claim_ids"] = []
	assert_eq(compact, consumed)
	assert_eq(store.load_snapshot().snapshot.duplicate_data(), compact)
	var backup := _saved_copy(ProfileSaveStore.BACKUP_NAME)
	assert_eq(backup["characters"]["char_1"]["attempt_counter"], 7)
	assert_eq(backup["characters"]["char_1"]["reward_claim_ids"], first["reward_claim_ids"], "The first copy still preserves prior receipts.")
	assert_eq(backup["characters"]["char_2"], second)
	assert_true(game.request_focus_checkpoint().succeeded())
	assert_eq(_saved_copy(ProfileSaveStore.BACKUP_NAME), compact)
	assert_true(game.stop_run().accepted)
	assert_true(runtime.select_character(&"char_2", runtime.revision(), true, ValidationResult.new()))
	assert_true(runtime.checkpoint_current().succeeded())
	# EXT-60: compare the stored v4 row; selected_row() derives the W2 world view.
	assert_eq(runtime.snapshot()["characters"]["char_2"], second, "A prior character's frontier cannot affect a newly selected row.")


func _saved_copy(file: String) -> Dictionary:
	var decoded := V101ProfileSaveCodec.decode(FileAccess.get_file_as_string(DIRECTORY + file),
		V101W1BattleContent.item_catalog())
	assert_true(decoded.diagnostics.is_valid(), decoded.diagnostics.summary())
	return decoded.data


func _kill_farm_enemy(game: MvpGame) -> StepResult:
	for tick: int in 3200:
		var enemy := _enemy(game)
		if not enemy.is_none():
			assert_true(_fixture_lethal(game, enemy))
			return game.step()
		if game.step() == null:
			break
	fail_test("No enemy in the expected live Farm cycle.")
	return null


func _finish_farm_cycle(game: MvpGame) -> void:
	for tick: int in 3200:
		for entry: CombatantSnapshot in game.snapshot().actors:
			if entry.team == Combatant.Team.ENEMY and not _fixture_lethal(game, entry.actor.actor):
				fail_test("Controlled Farm kill did not use the live HP owner.")
				return
		if game.step() == null or game.director.run.phase == ConquestRun.Phase.INTERMISSION:
			break
	assert_eq(game.director.run.phase, ConquestRun.Phase.INTERMISSION)
	assert_true(game.session.spawner().is_last_retired_scope(
		SpawnService.scope_rank_for_wave(game.director.run.wave, game.director.run.cycle)))


func _fixture_lethal(game: MvpGame, target: ActorRef) -> bool:
	var request := DamageRequest.create_v101(_hero(game), target, StatBlock.create(1, 10000, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	return game.session.host().actor_state(target).apply_damage(request).killed


func test_owner_exact_w1_awards_apply_same_cents_at_every_wave_and_preserve_cap() -> void:
	var store := _store()
	var catalog := V101W1BattleContent.item_catalog()
	var diag := ValidationResult.new()
	var pilot := _pilot()
	var runtime := V101ProfileRuntime.create(store, catalog, diag, pilot)
	assert_true(runtime.initialize(123).has_profile())
	assert_true(runtime.menu_loadout(&"equip", &"item_1", runtime.revision(), true, diag))
	assert_eq(runtime.reserve_attempt(runtime.revision(), true, diag), 1)
	var profile := runtime.snapshot()
	var items := V101ItemWireCodec.decode(profile, catalog, diag)
	var game := MvpGame.new(store, null, null, Callable(), runtime)
	var table := game.leveling_table
	assert_eq(table.exp_to_next(1), 2400)
	assert_eq(table.max_level, 30)
	var stock := ExpFixtureData.table()
	assert_eq(stock.exp_to_next(1), 24)
	assert_eq(LevelingService.exp_for_kill(stock, &"grunt", 1, diag), 6)
	assert_eq(LevelingService.exp_for_kill(stock, &"grunt", 20, diag), 10)
	assert_eq(LevelingService.exp_for_kill(stock, &"hollow_warden", 30, diag), 500)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ids: Array[StringName] = [&"grunt", &"grunt", &"swarmer", &"brute", &"swarmer", &"brute", &"hollow_warden"]
	for wave: int in [1, 12, 20, 30]:
		var claims: Array[Dictionary] = []
		for i: int in ids.size():
			claims.append(_owner_claim(i, ids[i], wave, "sword" if i < 4 else "wand"))
		var sword := V101ConquestRewards.stage(profile, items, claims.slice(0, 4), table, pilot, rng, diag)
		assert_false(sword.is_empty(), diag.summary())
		if sword.is_empty():
			continue
		var row: Dictionary = sword.profile["characters"]["char_1"]
		assert_eq(row.exp, 450)
		assert_eq(row.mastery_by_family, {"sword": 45})
		var both := V101ConquestRewards.stage(profile, items, claims, table, pilot, rng, diag)
		assert_false(both.is_empty(), diag.summary())
		if both.is_empty():
			continue
		var values: Array = both.events.map(func(e: Dictionary) -> int: return e.exp)
		assert_eq(values, [100, 100, 100, 150, 100, 150, 400])
		row = both.profile["characters"]["char_1"]
		assert_eq(row.exp, 1100)
		assert_eq(row.exp - 450, 650)
		assert_eq(row.mastery_by_family, {"sword": 45, "wand": 65})

	var no_origin: Array[Dictionary] = [_owner_claim(0, &"hollow_warden", 30, "")]
	var unattributed := V101ConquestRewards.stage(profile, items, no_origin, table, pilot, rng, diag)
	assert_false(unattributed.is_empty(), diag.summary())
	if not unattributed.is_empty():
		assert_eq(unattributed.profile["characters"]["char_1"]["exp"], 400)
		assert_eq(unattributed.profile["characters"]["char_1"]["mastery_by_family"], {})

	var cap := profile.duplicate(true)
	cap["characters"]["char_1"].merge({"level": 30, "earned_attribute_points": 145,
		"unspent_attribute_points": 145}, true)
	var heavy: Array[Dictionary] = [_owner_claim(0, &"brute", 20, "wand"),
		_owner_claim(1, &"brute", 20, "wand")]
	var capped := V101ConquestRewards.stage(cap, items, heavy, table, pilot, rng, diag)
	assert_false(capped.is_empty(), diag.summary())
	if not capped.is_empty():
		var row: Dictionary = capped.profile["characters"]["char_1"]
		assert_eq(row.exp, 0)
		assert_eq(row.exp_reserve, 300)
		assert_eq(row.mastery_by_family, {"wand": 30})
		var progression_only := ProgressionRecord.create(1, 0)
		assert_true(LevelingService.apply_exp(progression_only, table, row.exp_reserve).accepted)
		assert_eq(progression_only.exp_points, 300)
		assert_eq(row.mastery_by_family, {"wand": 30}, "Plain EXP application has no mastery/reward entitlement.")
	var at_threshold := ProgressionRecord.create(1, 2250)
	assert_true(LevelingService.apply_exp(at_threshold, table, 149).accepted)
	assert_eq(at_threshold.level, 1)
	assert_eq(at_threshold.exp_points, 2399)
	assert_true(LevelingService.apply_exp(at_threshold, table, 1).accepted)
	assert_eq(at_threshold.level, 2)
	assert_eq(at_threshold.exp_points, 0)
	game.session.dispose()


func test_existing_hud_formats_typed_cents_without_altering_v1_text() -> void:
	var hud := preload("res://game/presentation/hud/combat_hud.gd")
	assert_eq(hud._exp_text({"exp": 150, "exp_to_next": 2400, "exp_scale": 100}), "1.5 / 24")
	assert_eq(hud._exp_text({"exp": 1100, "exp_to_next": 2400, "exp_scale": 100}), "11 / 24")
	assert_eq(hud._exp_text({"exp": 15, "exp_to_next": 2400, "exp_scale": 100}), "0.15 / 24")
	assert_eq(hud._exp_text({"exp": 5, "exp_to_next": 24}), "5 / 24")
	assert_almost_eq(hud._exp_fraction({"exp": 150, "exp_to_next": 2400, "exp_scale": 100}), 0.0625, 0.000001)


func test_real_menu_and_brute_reward_toast_show_fractional_points_without_rescaling_bar() -> void:
	var store := _store()
	var seed := V101ProfileRuntime.create(store, V101W1BattleContent.item_catalog(), ValidationResult.new())
	assert_true(seed.initialize(123).has_profile())
	var profile := seed.snapshot()
	var selected: Dictionary = profile["characters"]["char_1"]
	selected["exp"] = 150
	selected["world_progress"] = V2Shape.cleared_world()
	assert_true(store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	var main := _open(store, _pilot())
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var labels := main.find_children("*", "Label", true, false)
	assert_true(labels.any(func(node: Label) -> bool: return node.text == "1.5 / 24"),
		"Check the existing normal main-menu content, not a reconstructed string.")
	var arena: ArenaView = main.get("_arena_view")
	var brute_toasts: Array[String] = []
	var floating_xp: Array[String] = []
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.type == "enemy_reward" and event.get("exp", 0) == 150:
			assert_eq(event.get("exp_scale", 1), 100)
			brute_toasts.append(String(main.get("_feedback")))
			for effect: Dictionary in arena.fx_layer().live_effects():
				if effect.kind == FxEffect.Kind.TEXT and String(effect.text).ends_with(" EXP"):
					floating_xp.append(String(effect.text)))
	assert_true(game.equip("item_1", runtime.revision()).accepted)
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	for tick: int in 2000:
		for entry: CombatantSnapshot in game.snapshot().actors:
			if entry.team == Combatant.Team.ENEMY:
				_fixture_lethal(game, entry.actor.actor)
		if game.step() == null or not brute_toasts.is_empty():
			break
	assert_false(brute_toasts.is_empty(), "An actual scheduled Brute death must reach the existing toast.")
	if not brute_toasts.is_empty():
		assert_true(brute_toasts[0].begins_with("EXP +1.5  "),
			"Display one and a half points, not raw 150 or an integer floor.")
	assert_has(floating_xp, "+1.5 EXP", "Existing pooled combat text: " + str(floating_xp))
	assert_false(floating_xp.has("+150 EXP"), "No raw-cent label in the arena.")
	assert_true(game.stop_run().accepted)


func _owner_claim(i: int, enemy: StringName, wave: int, family: String) -> Dictionary:
	return {"actor_id": i + 2, "character_id": "char_1", "attempt_id": 1,
		"spawn_id": "owner_xp_%d" % i, "profile_id": enemy, "scale_wave": wave, "origin_family": family}


func test_representative_w1_loot_keeps_logical_routes_chances_and_rng_walk() -> void:
	var content := V101W1BattleContent.representative_loot()
	var stock := LootContent.fixture()
	var catalog := V101W1BattleContent.item_catalog()
	var ids := [&"w1_starter_sword", &"w1_starter_wand"]
	var roller := LootRoller.create(content)
	assert_eq(content.drop_pct_by_enemy, {&"grunt": 12, &"swarmer": 6, &"brute": 30})
	assert_eq(content.drop_pct_by_enemy, stock.drop_pct_by_enemy)
	assert_eq(content.tier1_max_wave, 10)
	assert_eq(content.tier2_max_wave, 20)
	assert_true(content.validate(null).is_valid())
	assert_eq(content.tables.size(), 4)
	for table_id: StringName in [LootContent.TABLE_TIER1, LootContent.TABLE_TIER2,
			LootContent.TABLE_TIER3, LootContent.TABLE_BOSS]:
		assert_eq(content.tables[table_id]["ids"], ids)
		assert_eq(content.tables[table_id]["weights"], [1, 1])
		assert_eq(roller.template_for_roll(table_id, 1), ids[0])
		assert_eq(roller.template_for_roll(table_id, 2), ids[1])
		assert_eq(roller.template_for_roll(table_id, 0), &"")
		assert_eq(roller.template_for_roll(table_id, 3), &"")
	for id: StringName in ids:
		var template: V101ItemTemplate = catalog[id]
		assert_eq(template.tier, 1)
		assert_eq(template.allowed_quality_ids, [&"bronze"])
	assert_eq(stock.tables[LootContent.TABLE_BOSS]["ids"], [&"warden_edge", &"hollow_plate", &"void_shard"])
	# Mutating one caller's pool cannot affect another logical table, a new
	# factory call, or the old stock fixture.
	content.tables[LootContent.TABLE_TIER1]["weights"][0] = 9
	assert_eq(content.tables[LootContent.TABLE_TIER2]["weights"], [1, 1])
	content = V101W1BattleContent.representative_loot()
	roller = LootRoller.create(content)
	assert_eq(content.tables[LootContent.TABLE_TIER1]["weights"], [1, 1])
	for witness: Array in [[10, false, LootContent.TABLE_TIER1], [11, false, LootContent.TABLE_TIER2],
			[20, false, LootContent.TABLE_TIER2], [21, false, LootContent.TABLE_TIER3],
			[1, true, LootContent.TABLE_TIER3], [20, true, LootContent.TABLE_TIER3]]:
		assert_eq(roller.table_for_wave(witness[0], witness[1]), witness[2])
		for enemy: StringName in content.drop_pct_by_enemy:
			var threshold: int = content.drop_pct_by_enemy[enemy]
			for drop_roll: int in [threshold, threshold + 1]:
				var seed := _seed_for_exact_drop(drop_roll)
				assert_gte(seed, 0)
				if seed < 0:
					continue
				var rng := RandomNumberGenerator.new()
				rng.seed = seed
				var reference := RandomNumberGenerator.new()
				reference.seed = seed
				assert_eq(reference.randi_range(1, 100), drop_roll)
				var expected_pick := reference.randi_range(1, 2) if drop_roll == threshold else 0
				var actual := roller.roll_normal(enemy, witness[0], witness[1], false, rng)
				assert_true(actual.is_ok())
				assert_eq(actual.source, LootRollResult.SOURCE_NORMAL)
				assert_eq(actual.table_id, witness[2])
				assert_eq(actual.drop_roll, drop_roll)
				assert_eq(actual.pick_roll, expected_pick)
				assert_eq(actual.draws_consumed, 2 if expected_pick > 0 else 1)
				assert_eq(actual.template_id, ids[expected_pick - 1] if expected_pick > 0 else &"")
				assert_eq(rng.state, reference.state)
	var boss_rng := RandomNumberGenerator.new()
	boss_rng.seed = 123
	var boss_reference := RandomNumberGenerator.new()
	boss_reference.seed = 123
	var boss_pick := boss_reference.randi_range(1, 2)
	var boss := roller.roll_boss(boss_rng)
	assert_eq(boss.source, LootRollResult.SOURCE_BOSS)
	assert_eq(boss.table_id, LootContent.TABLE_BOSS)
	assert_eq(boss.drop_roll, 0)
	assert_eq(boss.pick_roll, boss_pick)
	assert_eq(boss.draws_consumed, 1)
	assert_eq(boss.template_id, ids[boss_pick - 1])
	assert_eq(boss_rng.state, boss_reference.state)


func test_representative_pilot_real_warden_then_farm_matches_rng_and_keeps_existing_rolls_on_reopen() -> void:
	var store := _store()
	var catalog := V101W1BattleContent.item_catalog()
	var diag := ValidationResult.new()
	var seed := V101ProfileRuntime.create(store, catalog, diag)
	assert_true(seed.initialize(123).has_profile())
	var profile := seed.snapshot()
	var prior_owner := V101ItemWireCodec.decode(profile, catalog, diag)
	prior_owner = prior_owner.stage_admit(&"char_1", &"w1_starter_wand", &"bronze",
		V101W1BattleContent.starter_main_rolls(&"wand"), V101W1BattleContent.starter_affix_rolls(), diag)
	assert_not_null(prior_owner, diag.summary())
	if prior_owner == null:
		return
	profile.merge(V101ItemWireCodec.encode_item_fields(prior_owner, diag), true)
	profile["characters"]["char_1"].merge(V101ItemWireCodec.encode_location(prior_owner, &"char_1"), true)
	profile["characters"]["char_1"]["world_progress"]["areas"]["area_01"]["next_wave"] = 30
	assert_true(store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	var prior_rows: Dictionary = profile["item_instances"]
	assert_eq(prior_rows.size(), 3, "This profile has a previously accepted rolled item, not only the starters.")
	var pilot := _representative_first_pilot(catalog, diag)
	assert_not_null(pilot, diag.summary())
	var main := _open(store, pilot)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var actual: Array[Dictionary] = []
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.type == "enemy_reward":
			actual.append(event))
	assert_true(game.equip("item_1", runtime.revision()).accepted)
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	var rng: RandomNumberGenerator = game.get("_loot_rng")
	var reference := RandomNumberGenerator.new()
	reference.seed = hash("123|1|loot")
	assert_eq(rng.state, reference.state)
	var ids := ["w1_starter_sword", "w1_starter_wand"]
	var expected_boss: String = ids[reference.randi_range(1, 2) - 1]
	var boss := ActorRef.none()
	for tick: int in 30:
		game.step()
		for entry: CombatantSnapshot in game.snapshot().actors:
			if entry.actor.definition_id == WaveFixture.BOSS_PROFILE:
				boss = entry.actor.actor
		if not boss.is_none():
			break
	assert_false(boss.is_none())
	if boss.is_none():
		return
	assert_true(_fixture_lethal(game, boss))
	game.step()
	assert_eq(actual.size(), 1, "Real Warden yields exactly one award, never a second starter pick.")
	if actual.size() != 1:
		return
	assert_eq(actual[0].loot_template_id, expected_boss)
	assert_eq(actual[0].loot_status, LootDelivery.STATUS_ADMITTED)
	assert_eq(actual[0].exp, 400)
	assert_eq(runtime.selected_row().get("first_loot_state"), "consumed", "The first Warden award also spends the starter.")
	assert_eq(rng.state, reference.state)
	assert_eq(runtime.item(&"item_4").template_id(), StringName(expected_boss))
	var expected: Array[Dictionary] = []
	var chances := {&"grunt": 12, &"swarmer": 6, &"brute": 30}
	var xp := {&"grunt": 100, &"swarmer": 100, &"brute": 150}
	var drops := 0
	var misses := 0
	for tick: int in 3300:
		if game.director.run.farm:
			var victims: Array[CombatantSnapshot] = []
			for entry: CombatantSnapshot in game.snapshot().actors:
				if entry.team == Combatant.Team.ENEMY:
					victims.append(entry)
			victims.sort_custom(func(a: CombatantSnapshot, b: CombatantSnapshot) -> bool:
				return a.actor.actor.actor_id < b.actor.actor.actor_id)
			for entry: CombatantSnapshot in victims:
				var enemy := entry.actor.definition_id
				var dropped := reference.randi_range(1, 100) <= int(chances[enemy])
				if dropped:
					drops += 1
				else:
					misses += 1
				expected.append({"spawn_id": String(game.session.spawner().spawn_id_of(entry.actor.actor)),
					"exp": xp[enemy], "status": LootDelivery.STATUS_ADMITTED if dropped else LootDelivery.STATUS_NO_DROP,
					"template": ids[reference.randi_range(1, 2) - 1] if dropped else ""})
				assert_true(_fixture_lethal(game, entry.actor.actor))
		if game.step() == null or (game.director.run.farm and game.director.run.phase == ConquestRun.Phase.INTERMISSION):
			break
	assert_eq(game.director.run.cycle, 1, "Use the real automatic Farm transition.")
	assert_gt(drops, 0)
	assert_gt(misses, 0)
	var observed: Array[Dictionary] = []
	for award: Dictionary in actual.slice(1):
		observed.append({"spawn_id": award.spawn_id, "exp": award.exp,
			"status": award.loot_status, "template": award.loot_template_id})
	assert_eq(observed, expected)
	assert_eq(rng.state, reference.state, "Normal failed/successful draws and boss pick advance the service stream exactly.")
	var keep := runtime.snapshot()
	assert_eq(keep["item_instances"].size(), prior_rows.size() + 1 + drops)
	for id: String in prior_rows:
		assert_eq(keep["item_instances"][id], prior_rows[id])
	assert_true(game.stop_run().accepted)
	main.queue_free()
	await get_tree().process_frame
	var reopened := _open(_store(), pilot)
	await get_tree().process_frame
	var restored: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_eq(restored.snapshot(), keep, "Open a fresh scene and store; all item IDs/rolls and progression remain exact.")


func _seed_for_exact_drop(roll: int) -> int:
	var probe := RandomNumberGenerator.new()
	for seed: int in 5000:
		probe.seed = seed
		if probe.randi_range(1, 100) == roll:
			return seed
	return -1


func test_actual_first_valid_normal_is_durable_independent_and_not_redrawn() -> void:
	var store := _store()
	var catalog := V101W1BattleContent.item_catalog()
	var diag := ValidationResult.new()
	var seed := V101ProfileRuntime.create(store, catalog, diag)
	assert_true(seed.initialize(123).has_profile())
	var profile := seed.snapshot()
	profile["next_character_counter"] = 3
	profile["characters"]["char_2"] = V101ProfileSaveCodec.new_character("char_2", 456)
	var owner := V101ItemWireCodec.decode(profile, catalog, diag)
	owner = owner.stage_admit(&"char_2", &"w1_starter_sword", &"bronze",
		V101W1BattleContent.starter_main_rolls(&"sword"), V101W1BattleContent.starter_affix_rolls(), diag)
	assert_not_null(owner, diag.summary())
	if owner == null:
		return
	_publish_fixture_items(profile, owner, &"char_2", diag)
	assert_true(store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	var pilot := _representative_first_pilot(catalog, diag)
	var main := _open(store, pilot)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_eq(runtime.selected_row().get("first_loot_state"), "eligible")
	assert_true(game.equip("item_1", runtime.revision()).accepted)
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	var rng: RandomNumberGenerator = game.get("_loot_rng")
	var seed_for_miss := _seed_for_exact_drop(13)
	rng.seed = seed_for_miss
	var reference := RandomNumberGenerator.new()
	reference.seed = seed_for_miss
	var expected := ["w1_starter_sword", "w1_starter_wand"][reference.randi_range(1, 2) - 1] as String
	var rewards: Array[Dictionary] = []
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.type == "enemy_reward":
			rewards.append(event))
	var first_enemy := _wait_for_enemy(game)
	assert_false(first_enemy.is_none())
	if first_enemy.is_none():
		return
	var sample_hp := game.session.host().actor_state(first_enemy)
	var weak := DamageRequest.create_v101(_hero(game), first_enemy, StatBlock.create(1, 1, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_false(sample_hp.apply_damage(weak).killed)
	game.step()
	assert_true(rewards.is_empty(), "A nonlethal hit cannot spend the first valid kill.")
	assert_eq(runtime.selected_row().get("first_loot_state"), "eligible")
	var deaths: Array[StepResult] = []
	game.session.phase5_pre_spawn.connect(func(step: StepResult) -> void:
		if step.events.any(func(event: SimEvent) -> bool:
			return event.type == SimEvent.ACTOR_DIED and event.actor.equals(first_enemy)):
			deaths.append(step))
	assert_true(_fixture_lethal(game, first_enemy))
	game.step()
	assert_eq(rewards.size(), 1)
	assert_eq(deaths.size(), 1)
	if rewards.is_empty() or deaths.is_empty():
		return
	assert_eq(rewards[0].exp, 100)
	assert_eq(rewards[0].loot_status, LootDelivery.STATUS_ADMITTED)
	assert_eq(rewards[0].loot_template_id, expected, "Seed's next normal roll would miss (13 > 12); starter picks once.")
	assert_eq(rng.state, reference.state)
	assert_eq(runtime.selected_row().get("first_loot_state"), "consumed")
	var issued := runtime.snapshot()
	assert_eq(issued["characters"]["char_2"].get("first_loot_state"), "eligible")
	var hashes := _hashes()
	store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	assert_false(game.request_focus_checkpoint().succeeded())
	assert_eq(_hashes(), hashes)
	assert_eq(store.load_snapshot().snapshot.duplicate_data()["characters"]["char_1"].get("first_loot_state"), "eligible")
	game._on_phase5_pre_spawn(deaths[0])
	assert_eq(runtime.snapshot(), issued, "Current entitlement replay cannot reissue the consumed first pick.")
	assert_eq(rng.state, reference.state)
	assert_eq(rewards.size(), 1)
	store.fault_hook = Callable()
	assert_true(game.request_focus_checkpoint().succeeded())
	assert_eq(store.load_snapshot().snapshot.duplicate_data(), issued)
	_finish_farm_cycle(game)
	assert_eq(runtime.selected_row()["reward_claim_ids"], [])
	for tick: int in 240:
		game.step()
		if game.director.run.wave == 2:
			break
	assert_eq(game.director.run.wave, 2)
	var after_advance := runtime.snapshot()
	var advanced_rng := rng.state
	game._on_phase5_pre_spawn(deaths[0])
	assert_eq(runtime.snapshot(), after_advance, "Stale prior wave is not made eligible by compacted receipts.")
	assert_eq(rng.state, advanced_rng)
	assert_true(game.stop_run().accepted)
	var persisted := runtime.snapshot()
	main.queue_free()
	await get_tree().process_frame
	var reopened := _open(_store(), pilot)
	await get_tree().process_frame
	var reopened_game: MvpGame = reopened.get("_game")
	var restored: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_eq(restored.snapshot(), persisted)
	assert_true(reopened_game.select_character_id(&"char_2", restored.revision()).accepted)
	assert_eq(restored.selected_row().get("first_loot_state"), "eligible")
	assert_true(reopened_game.equip("item_3", restored.revision()).accepted)
	assert_true(reopened_game.start_run(restored.revision()).accepted)
	reopened_game.clock().set_process(false)
	var second_reward: Array[Dictionary] = []
	reopened_game.event_published.connect(func(event: Dictionary) -> void:
		if event.type == "enemy_reward":
			second_reward.append(event))
	var second_rng: RandomNumberGenerator = reopened_game.get("_loot_rng")
	second_rng.seed = seed_for_miss
	var second_enemy := _wait_for_enemy(reopened_game)
	assert_false(second_enemy.is_none())
	if second_enemy.is_none():
		return
	assert_true(_fixture_lethal(reopened_game, second_enemy))
	reopened_game.step()
	assert_eq(second_reward.size(), 1)
	if not second_reward.is_empty():
		assert_eq(second_reward[0].character_id, "char_2")
		assert_eq(second_reward[0].loot_status, LootDelivery.STATUS_ADMITTED)
		assert_eq(second_reward[0].loot_template_id, expected)
	assert_eq(restored.selected_row().get("first_loot_state"), "consumed")
	assert_eq(restored.snapshot()["characters"]["char_1"], persisted["characters"]["char_1"])
	assert_true(reopened_game.stop_run().accepted)


func test_first_loot_order_full_pack_and_previous_policy_state_keep_rng_exact() -> void:
	var store := _store()
	var catalog := V101W1BattleContent.item_catalog()
	var diag := ValidationResult.new()
	var pilot := _representative_first_pilot(catalog, diag)
	var runtime := V101ProfileRuntime.create(store, catalog, diag, pilot)
	assert_true(runtime.initialize(123).has_profile())
	assert_true(runtime.menu_loadout(&"equip", &"item_1", runtime.revision(), true, diag))
	assert_eq(runtime.reserve_attempt(runtime.revision(), true, diag), 1)
	var profile := runtime.snapshot()
	var owner := V101ItemWireCodec.decode(profile, catalog, diag)
	var table := ExpFixtureData.w1_table()
	var rng := RandomNumberGenerator.new()
	var reference := RandomNumberGenerator.new()
	var test_seed := _seed_for_exact_drop(13)
	var ids := ["w1_starter_sword", "w1_starter_wand"]
	for first: StringName in [&"grunt", &"hollow_warden"]:
		var second := &"hollow_warden" if first == &"grunt" else &"grunt"
		rng.seed = test_seed
		reference.seed = test_seed
		var expected_picks := [ids[reference.randi_range(1, 2) - 1], ""]
		if second == &"hollow_warden" or reference.randi_range(1, 100) <= 12:
			expected_picks[1] = ids[reference.randi_range(1, 2) - 1]
		var claims: Array[Dictionary] = [_owner_claim(0, first, 30, "sword"), _owner_claim(1, second, 30, "wand")]
		var staged := V101ConquestRewards.stage(profile, owner, claims, table, pilot, rng, diag)
		assert_false(staged.is_empty(), diag.summary())
		if staged.is_empty():
			continue
		assert_eq(staged.events.map(func(row: Dictionary) -> String: return row.loot_template_id), expected_picks)
		assert_eq(staged.profile["characters"]["char_1"].get("first_loot_state"), "consumed")
		assert_eq(staged.rng_state, reference.state)
	var before_full := profile.duplicate(true)
	while owner.inventory(&"char_1").size() < V101ProfileItems.PACK_CAPACITY:
		owner = owner.stage_admit(&"char_1", &"w1_starter_sword", &"bronze",
			V101W1BattleContent.starter_main_rolls(&"sword"), V101W1BattleContent.starter_affix_rolls(), diag)
		if owner == null:
			fail_test(diag.summary())
			return
	_publish_fixture_items(before_full, owner, &"char_1", diag)
	rng.seed = test_seed
	reference.seed = test_seed
	var expected_loss: String = ids[reference.randi_range(1, 2) - 1]
	var first_claim: Array[Dictionary] = [_owner_claim(0, &"grunt", 1, "sword")]
	var full := V101ConquestRewards.stage(before_full, owner, first_claim, table, pilot, rng, diag)
	assert_false(full.is_empty(), diag.summary())
	if full.is_empty():
		return
	assert_eq(full.events[0].loot_template_id, expected_loss)
	assert_eq(full.events[0].loot_status, LootDelivery.STATUS_REJECTED, "A guaranteed roll does not bypass a full pack.")
	assert_eq(full.events[0].exp, 100)
	assert_eq(full.profile["characters"]["char_1"].get("first_loot_state"), "consumed")
	assert_eq(full.profile["item_instances"], before_full["item_instances"])
	assert_eq(full.profile["next_item_counter"], before_full["next_item_counter"])
	assert_eq(full.rng_state, reference.state)
	assert_true(store.save_snapshot(SaveSnapshot.create(full.profile)).succeeded())
	var reopened := _store().load_snapshot()
	assert_true(reopened.has_profile())
	if not reopened.has_profile():
		return
	var durable := reopened.snapshot.duplicate_data()
	assert_eq(durable, full.profile)
	rng.state = int(full.rng_state)
	assert_true(V101ConquestRewards.stage(durable, owner, first_claim, table, pilot, rng, diag).is_empty())
	assert_eq(rng.state, reference.state)
	var freed := owner.stage_transfer(&"char_1", &"item_2", true, true, diag)
	assert_not_null(freed, diag.summary())
	if freed == null:
		return
	_publish_fixture_items(durable, freed, &"char_1", diag)
	var next_ordinary: Array[Dictionary] = [_owner_claim(1, &"grunt", 1, "sword")]
	var normally_expected_rng := RandomNumberGenerator.new()
	normally_expected_rng.seed = test_seed
	assert_eq(normally_expected_rng.randi_range(1, 100), 13)
	for previous_state: String in ["consumed", "legacy_unknown"]:
		durable["characters"]["char_1"]["first_loot_state"] = previous_state
		rng.seed = test_seed
		var ordinary := V101ConquestRewards.stage(durable, freed, next_ordinary, table, pilot, rng, diag)
		assert_false(ordinary.is_empty(), diag.summary())
		if not ordinary.is_empty():
			assert_eq(ordinary.events[0].loot_status, LootDelivery.STATUS_NO_DROP)
			assert_eq(ordinary.rng_state, normally_expected_rng.state)
			assert_eq(ordinary.profile["characters"]["char_1"].get("first_loot_state"), previous_state)
			assert_eq(ordinary.profile["item_instances"], durable["item_instances"])


func _representative_first_pilot(catalog: Dictionary, diag: ValidationResult) -> V101ConquestRewards.Pilot:
	var pilot := V101ConquestRewards.create_representative_pilot(catalog, diag)
	assert_not_null(pilot, diag.summary())
	return pilot


func _wait_for_enemy(game: MvpGame) -> ActorRef:
	for tick: int in 120:
		var seen := _enemy(game)
		if not seen.is_none():
			return seen
		if game.step() == null:
			break
	return ActorRef.none()


func _publish_fixture_items(profile: Dictionary, owner: V101ProfileItems,
		character_id: StringName, diag: ValidationResult) -> void:
	profile.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	profile["characters"][String(character_id)].merge(V101ItemWireCodec.encode_location(owner, character_id), true)


func test_base_regen_counts_applied_wave_ticks_across_families_farm_and_speed() -> void:
	var reference: Array[int] = []
	for farm: bool in [false, true]:
		for scale: int in [1, 4]:
			for item_id: String in ["item_1", "item_2"]:
				var store := _store()
				var diag := ValidationResult.new()
				var seed := V101ProfileRuntime.create(store, V101W1BattleContent.item_catalog(), diag)
				assert_true(seed.initialize(123).has_profile(), diag.summary())
				if farm:
					var completed := seed.snapshot()
					completed["characters"]["char_1"]["world_progress"] = V2Shape.cleared_world()
					assert_true(store.save_snapshot(SaveSnapshot.create(completed)).succeeded())
				# Conquest has no reward Pilot. Farm has one, but no contact/death.
				var main := _open(store, _pilot() if farm else null)
				await get_tree().process_frame
				var game: MvpGame = main.get("_game")
				var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
				_hold_regen_fixture_player(game)
				assert_true(game.equip(item_id, runtime.revision()).accepted)
				assert_true(game.start_run(runtime.revision()).accepted)
				game.clock().set_process(false)
				# A headless DisplayServer can report its window as minimized.
				game.clock().process_window_frame(0.0, false)
				assert_false(game.clock().is_paused())
				assert_eq(game.get_read_model()["run_mode"], "FARM" if farm else "CONQUEST")
				assert_true(game.set_time_scale(scale).accepted)
				var hero := _hero(game)
				var hp_owner := game.session.host().actor_state(hero)
				assert_not_null(hp_owner)
				if hp_owner == null:
					return
				_injure_for_regen(hero, hp_owner, 3)
				var start_profile := runtime.snapshot()
				var start_hashes := _hashes()
				var samples: Array[int] = []
				var activity: Array[StringName] = []
				game.session.stepped.connect(func(step: StepResult) -> void:
					samples.append(hp_owner.max_hp() - hp_owner.hp())
					for event: SimEvent in step.events:
						if event.type in [SimEvent.ATTACK_HIT, SimEvent.ACTOR_DIED]:
							activity.append(event.type))
				@warning_ignore("integer_division")
				for frame: int in range(120 / scale):
					if game.director.run.wave_tick == 56:
						assert_true(game.set_paused(true).accepted)
						for paused_frame: int in 16:
							assert_eq(game.clock().advance_frame(0.25), 0)
						assert_eq(game.director.run.wave_tick, 56)
						assert_eq(hp_owner.max_hp() - hp_owner.hp(), 3)
						assert_null(game.step())
						assert_true(game.set_paused(false).accepted)
					assert_eq(game.clock().advance_frame(CombatConstants.DT), scale)
				assert_eq(game.director.run.wave_tick, 120)
				assert_eq(samples.size(), 120)
				if samples.size() == 120:
					assert_eq(_sample_regen_deficits(samples), [3, 1, 1, 1, 0],
						"Deficit at ticks 59/60/61/119/120. Pulse +2, then only +1 at cap.")
				if reference.is_empty():
					reference = samples.duplicate()
				else:
					assert_eq(samples, reference, "Same logical HP trace at 1x/4x, both modes and weapon families.")
				assert_true(activity.is_empty(), "No hit, enemy death, reward, or level-up accounts for the changed HP.")
				assert_eq(runtime.snapshot(), start_profile)
				assert_eq(_hashes(), start_hashes, "A periodic hit-point update does not save the profile.")
				assert_true(game.stop_run().accepted)
				main.queue_free()
				await get_tree().process_frame
				_clear_fixture()


func test_base_regen_does_not_cross_intermission_and_wave_clear_heal_stays_distinct() -> void:
	var main := _open(_store(), null)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	_hold_regen_fixture_player(game)
	assert_true(game.equip("item_1", runtime.revision()).accepted)
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	var hero := _hero(game)
	var hp_owner := game.session.host().actor_state(hero)
	if hp_owner == null:
		fail_test("No authoritative Base HP owner.")
		return
	_injure_for_regen(hero, hp_owner, 100)
	for tick: int in 45:
		assert_not_null(game.step())
	assert_eq(game.director.run.wave_tick, 45)
	assert_eq(game.session.spawner().pending_count(), 0)
	var victims := 0
	for entry: CombatantSnapshot in game.snapshot().actors:
		if entry.team == Combatant.Team.ENEMY:
			assert_true(_fixture_lethal(game, entry.actor.actor))
			victims += 1
	assert_eq(victims, 3)
	var before_clear := hp_owner.hp()
	assert_not_null(game.step())
	assert_eq(game.director.run.phase, ConquestRun.Phase.INTERMISSION)
	assert_eq(game.director.run.wave_tick, 46)
	@warning_ignore("integer_division")
	var percent_heal := hp_owner.max_hp() * 30 / 100
	assert_eq(hp_owner.hp(), before_clear + percent_heal, "Keep the existing independent 30% wave-clear heal.")
	var after_clear := hp_owner.hp()
	for tick: int in WaveFixture.INTERMISSION_TICKS:
		assert_not_null(game.step())
		assert_eq(hp_owner.hp(), after_clear, "No periodic heal on off-wave ticks or the opening transition.")
	assert_eq(game.director.run.wave, 2)
	assert_eq(game.director.run.wave_tick, 0)
	for tick: int in 59:
		assert_not_null(game.step())
	assert_eq(hp_owner.hp(), after_clear)
	assert_not_null(game.step())
	assert_eq(game.director.run.wave_tick, 60)
	assert_eq(hp_owner.hp(), after_clear + 2, "Count the new Wave's own ticks, not the total simulation ticks.")
	assert_true(game.stop_run().accepted)


func test_due_regen_tick_cannot_revive_base_but_launched_wand_still_rewards() -> void:
	var store := _store()
	var seed := V101ProfileRuntime.create(store, V101W1BattleContent.item_catalog(), ValidationResult.new())
	assert_true(seed.initialize(123).has_profile())
	var profile := seed.snapshot()
	profile["characters"]["char_1"]["exp"] = 2300
	assert_true(store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	var main := _open(store, _pilot())
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	_hold_regen_fixture_player(game)
	assert_true(game.equip("item_2", runtime.revision()).accepted)
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	var hero := _hero(game)
	var host := game.session.host()
	var hp_owner := host.actor_state(hero)
	if hp_owner == null:
		fail_test("No authoritative Base HP owner.")
		return
	# Pin controllers and spatial fixture only. The real spawner, intent,
	# scheduler, projectile, damage, deaths and rewards still run normally.
	var sources: Array[IntentSource] = host.get("_sources")
	sources.clear()
	var enemy := _wait_for_enemy(game)
	assert_false(enemy.is_none())
	if enemy.is_none():
		return
	var bodies: Dictionary = host.get("_combatants")
	var target: Combatant = bodies[enemy.actor_id]
	target.position = Vector2(30.0, 0.0)
	while host.tick() < 42:
		assert_not_null(game.step())
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, enemy)), &"")
	var authored_arrival := -1
	while host.tick() < 59:
		var step := game.step()
		assert_not_null(step)
		if step == null:
			return
		for event: SimEvent in step.events:
			if event.type == SimEvent.PROJECTILE_RELEASED and event.actor.equals(hero):
				authored_arrival = int(event.trajectory["arrival_tick"])
	assert_eq(authored_arrival, 60, "The endpoint prediction is one tick after real swept contact.")
	assert_eq(game.director.run.wave_tick, 59)
	var lethal := DamageRequest.create_v101(enemy, hero, StatBlock.create(1, 10000, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_true(hp_owner.apply_damage(lethal).killed)
	var resolved := game.step()
	var deaths: Array[int] = []
	for event: SimEvent in resolved.events:
		if event.type == SimEvent.ACTOR_DIED:
			deaths.append(event.actor.actor_id)
		if event.type == SimEvent.ATTACK_HIT and event.origin_family_id == &"wand":
			assert_true(event.killed and event.other_actor.equals(enemy))
	assert_eq(resolved.tick, 59, "Zero-indexed host tick 59 is active Wave tick 60.")
	assert_eq(deaths, [hero.actor_id, enemy.actor_id])
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_eq(hp_owner.hp(), 0)
	assert_eq(hp_owner.level(), 1, "Neither periodic heal nor reward level reconciliation can revive the old body.")
	assert_eq(runtime.selected_row()["level"], 2)
	assert_eq(runtime.selected_row()["mastery_by_family"], {"wand": 10})
	assert_eq(store.load_snapshot().snapshot.duplicate_data(), runtime.snapshot())


func test_stock_scene_regen_keeps_warrior_four_and_mage_fifty_two() -> void:
	var path := "user://saves/w1_regen_stock_test/"
	DirAccess.make_dir_recursive_absolute(path)
	for name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + name)
	var main := MAIN.instantiate() as Control
	main.set_script(W1SceneFixture)
	assert_true(main.call("inject_fixture", ProfileSaveStore.create(path), null))
	add_child_autofree(main)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	_hold_regen_fixture_player(game)
	for choice: Array in [[&"warrior", 4], [&"mage", 52]]:
		assert_true(game.select_character(choice[0]).accepted)
		assert_true(game.start_run().accepted)
		game.clock().set_process(false)
		var hero := _hero(game)
		var hp_owner := game.session.host().actor_state(hero)
		assert_not_null(hp_owner)
		if hp_owner == null:
			break
		var inflicted := DamageRequest.create(hero, hero, 70 + hp_owner.final_stats().physical_def)
		assert_eq(hp_owner.apply_damage(inflicted).applied, 70)
		var before := hp_owner.hp()
		for tick: int in 59:
			assert_not_null(game.step())
		assert_eq(hp_owner.hp(), before)
		assert_not_null(game.step())
		assert_eq(hp_owner.hp() - before, choice[1])
		assert_true(game.stop_run().accepted)
	main.queue_free()
	await get_tree().process_frame
	for name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + name)
	DirAccess.remove_absolute(path)


func _hold_regen_fixture_player(game: MvpGame) -> void:
	game.set("_player_source_factory", func(_policy: StringName, _actor: ActorRef,
			_diag: ValidationResult) -> IntentSource: return IntentSource.new())


func _injure_for_regen(hero: ActorRef, state: ActorCombatState, missing: int) -> void:
	var hit := DamageRequest.create_v101(hero, hero, StatBlock.create(1, missing + state.final_stats().physical_def, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_eq(state.apply_damage(hit).applied, missing)


func _sample_regen_deficits(samples: Array[int]) -> Array[int]:
	return [samples[58], samples[59], samples[60], samples[118], samples[119]]
