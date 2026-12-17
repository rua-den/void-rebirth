extends GutTest
## Real scene fixture for the dormant memory bridge. Its starter stats, drop
## results and XP context are test input only, never owner balance/loot policy.

const MAIN = preload("res://game/presentation/mvp/mvp_main.tscn")
const W2 = V101W2PlaytestPolicy.SAVE_DIRECTORY
const W1 = ProfileSaveStore.V101_DIRECTORY
var _view: SubViewport
var _owns: bool = false


class FixtureMain extends "res://game/presentation/mvp/mvp_main.gd":
	var fixture_policy: V101W2PlaytestPolicy

	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray([V101W2PlaytestPolicy.LAUNCH_FLAG])

	func _bind_owner_w2_starters(_diag: ValidationResult) -> V101W2PlaytestPolicy:
		return fixture_policy


class AwardFixture extends V101ProfileRuntime.MemoryRewardStager:
	var calls: int = 0
	var picked: int = 0
	var rewrite_tactics: bool = false

	func stage(profile: Dictionary, owner: V101ProfileItems, claims: Array[Dictionary],
			table: LevelingTable, draws: RandomNumberGenerator, diag: ValidationResult) -> V101ProfileRuntime.MemoryRewardBatch:
		calls += 1
		var selected := StringName(profile["last_character_id"])
		var row: Dictionary = profile.characters[String(selected)]
		var progress := ProgressionRecord.from_dict(row, table, diag)
		var allocation := AttributeAllocation.restore(int(row.level), &"base", int(row.earned_attribute_points),
			row.attribute_allocations, int(row.unspent_attribute_points), diag)
		if progress == null or allocation == null:
			return null
		var start := progress.level
		var out := V101ProfileRuntime.MemoryRewardBatch.new()
		for claim: Dictionary in claims:
			var amount := LevelingService.exp_for_kill(table, claim.profile_id, int(claim.scale_wave), diag)
			var award := LevelingService.apply_exp(progress, table, amount)
			diag.merge(award.diagnostics)
			if not award.accepted:
				return null
			row["exp_reserve"] += award.discarded
			var id := V101W2TrialWeaponDefinitions.schema2_template_id(&"slingshot")
			picked = draws.randi_range(20, 25)
			var full := owner.inventory(selected).size() >= V101ProfileItems.PACK_CAPACITY
			var item := ""
			if not full:
				owner = owner.stage_admit(selected, id, &"bronze",
					[ItemRolledValue.create(&"", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, picked)], [], diag)
				if owner == null:
					return null
				item = String(owner.inventory(selected).back())
			var key := RewardEntitlementKey.create(selected, claim.attempt_id, claim.spawn_id)
			row.reward_claim_ids.append(key.to_string_key())
			row.first_loot_state = V101ProfileSaveCodec.FIRST_LOOT_CONSUMED
			row.wallet.gold = str(int(row.wallet.gold) + 7)
			row.wallet.cogs = str(int(row.wallet.cogs) + 2)
			out.receipts.append({"spawn_id": String(claim.spawn_id), "origin_family": String(claim.origin_family),
				"exp": amount, "loot_status": LootDelivery.STATUS_REJECTED if full else LootDelivery.STATUS_ADMITTED,
				"loot_template_id": String(id),
				"loot_item_instance_id": item, "wallet_credit": {"gold": 7, "cogs": 2}})
		if progress.level != start and not allocation.grant_levels(start, progress.level, &"base"):
			return null
		row["level"] = progress.level
		row["exp"] = progress.exp_points
		row["earned_attribute_points"] = allocation.earned()
		row["unspent_attribute_points"] = allocation.unspent()
		profile.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
		row.merge(V101ItemWireCodec.encode_location(owner, selected), true)
		if rewrite_tactics:
			row.tactical_rules.preference = "aggressive"
		out.profile = profile
		return out


func _guard() -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().replace("\\", "/").trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().replace("\\", "/").trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and suffix.length() == 12 \
		and suffix.is_valid_hex_number() and expected.is_absolute_path() \
		and actual == expected and actual.get_file() == name
	assert_true(safe, "Expected exact disposable bootstrap namespace before all save I/O.")
	if not safe:
		return false
	for directory: String in [W1, W2, "user://saves/"]:
		var clean := not DirAccess.dir_exists_absolute(directory) or DirAccess.get_files_at(directory).is_empty()
		assert_true(clean, "Existing namespace refused: " + directory)
		if not clean:
			return false
	_owns = true
	_view = SubViewport.new()
	_view.size = Vector2i(1920, 1080)
	add_child(_view)
	return true


func after_each() -> void:
	if is_instance_valid(_view):
		_view.free()
	_view = null
	if not _owns:
		return
	for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME, ProfileSaveStore.TEMP_NAME]:
		if FileAccess.file_exists(W2 + name):
			DirAccess.remove_absolute(W2 + name)
	_owns = false


func _fixture_policy() -> V101W2PlaytestPolicy:
	var diag := ValidationResult.new()
	var rows: Array[V101W2PlaytestPolicy.StarterRow] = []
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var stat := StatRegistry.MAGIC_ATK if family == &"wand" else StatRegistry.PHYSICAL_ATK
		var template := V101W2TrialWeaponDefinitions.compile_schema2_item(family, [&"bronze"],
			[ItemRollRule.create(&"bronze", &"", stat, StatRegistry.FLAT, 20, 25)], [], diag)
		assert_not_null(template, diag.summary())
		rows.append(V101W2PlaytestPolicy.StarterRow.create(
			template, [ItemRolledValue.create(&"", stat, StatRegistry.FLAT, 20)]))
	var policy := V101W2PlaytestPolicy.create(rows, diag)
	assert_not_null(policy, diag.summary())
	return policy


func _open(policy: V101W2PlaytestPolicy) -> Control:
	var main := MAIN.instantiate() as Control
	main.set_script(FixtureMain)
	main.set("fixture_policy", policy)
	_view.add_child(main)
	return main


func _pointer(main: Control, button_id: String) -> void:
	var button := main.find_child(button_id, true, false) as Button
	assert_not_null(button, button_id)
	if button == null:
		return
	assert_false(button.disabled, button_id + " is enabled")
	var position := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	_view.push_input(motion, true)
	await get_tree().process_frame
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.global_position = position
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		_view.push_input(event, true)
		await get_tree().process_frame
	await get_tree().process_frame


func _hashes() -> Array[String]:
	var result: Array[String] = []
	for part: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
		var path := W2 + part
		result.append(FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "")
	return result


func _start(fixture: AwardFixture, full_pack: bool = false, starter_id: String = "item_4") -> Dictionary:
	var policy := _fixture_policy()
	var primer := _open(policy)
	await get_tree().process_frame
	var first: MvpGame = primer.get("_game")
	var storage: V101ProfileRuntime = primer.get("v101_profile_runtime")
	assert_not_null(first)
	if first == null or storage == null:
		return {}
	assert_true(first.equip(starter_id, storage.revision()).accepted)
	var seeded := storage.snapshot()
	seeded.characters.char_1.exp = ExpFixtureData.w1_table().exp_to_next(1) - 100
	if full_pack:
		var setup_diag := ValidationResult.new()
		var owner := V101ItemWireCodec.decode(seeded, policy.catalog(setup_diag), setup_diag)
		assert_not_null(owner, setup_diag.summary())
		if owner == null:
			return {}
		while owner.inventory(&"char_1").size() < V101ProfileItems.PACK_CAPACITY:
			owner = owner.stage_admit(&"char_1", V101W2TrialWeaponDefinitions.schema2_template_id(&"slingshot"), &"bronze",
				[ItemRolledValue.create(&"", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 20)], [], setup_diag)
			assert_not_null(owner, setup_diag.summary())
			if owner == null:
				return {}
		seeded.merge(V101ItemWireCodec.encode_item_fields(owner, setup_diag), true)
		seeded.characters.char_1.merge(V101ItemWireCodec.encode_location(owner, &"char_1"), true)
		assert_true(setup_diag.is_valid(), setup_diag.summary())
	assert_true(first.profile_store.save_snapshot(SaveSnapshot.create(seeded)).succeeded())
	primer.set("_quit_checkpointed", true)
	primer.queue_free()
	await get_tree().process_frame

	var main := _open(policy)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_not_null(game)
	if game == null or runtime == null:
		return {}
	assert_false(runtime.has_reward_pilot(), "Normal isolated launch has no implicit memory or fixture producer.")
	var diag := ValidationResult.new()
	assert_true(runtime.bind_playtest_memory_rewards(fixture, diag), diag.summary())
	assert_false(runtime.bind_playtest_memory_rewards(AwardFixture.new(), ValidationResult.new()))
	await _pointer(main, "StartRun")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	if game.app_state != MvpGame.AppState.RUNNING:
		return {}
	var foe := _park_real_foe(game)
	assert_false(foe.is_none(), "Use the scheduled actor with real spawn/reward metadata.")
	if foe.is_none():
		return {}
	return {"policy": policy, "main": main, "game": game, "runtime": runtime, "foe": foe}


func _park_real_foe(game: MvpGame) -> ActorRef:
	var host := game.session.host()
	for ignored: int in 40:
		var combatants: Dictionary = host.get("_combatants")
		var sources: Array[IntentSource] = host.get("_sources")
		for source: IntentSource in sources.duplicate():
			if source is EnemyChaseSource:
				sources.erase(source)
		for snap: CombatantSnapshot in host.snapshot().actors:
			if snap.team == Combatant.Team.ENEMY:
				var owner: Combatant = combatants[game.director.player.actor_id]
				var foe: Combatant = combatants[snap.actor.actor.actor_id]
				foe.position = owner.position + Vector2(24, 0)
				return snap.actor.actor
		game.step()
	return ActorRef.none()


func _finish_kill(game: MvpGame, foe: ActorRef) -> bool:
	for ignored: int in 300:
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if event.type == SimEvent.ATTACK_HIT and event.killed and event.other_actor.equals(foe):
				return event.origin_family_id == &"gloves"
	return false


func test_real_memory_award_never_writes_per_kill_and_failed_return_keeps_exact_accepted_batch() -> void:
	if not _guard():
		return
	var fixture := AwardFixture.new()
	var c := await _start(fixture)
	if c.is_empty():
		return
	var game: MvpGame = c.game
	var runtime: V101ProfileRuntime = c.runtime
	var rng: RandomNumberGenerator = game.get("_loot_rng")
	var host := game.session.host()
	var player: ActorRef = game.director.player
	var live := host.actor_state(player)
	var hp := live.hp()
	var maximum := live.max_hp()
	var files := _hashes()
	assert_ne(files[0], "")
	assert_ne(files[1], "")
	var start_revision := runtime.revision()
	var random_before := rng.state
	var saves: Array[int] = [0]
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase != "after_temp_verify":
			return false
		saves[0] += 1
		return true

	var events: Array[Dictionary] = []
	game.event_published.connect(func(data: Dictionary) -> void:
		if data.type == "enemy_reward":
			events.append(data.duplicate(true))
	)
	var duplicated: Array[bool] = []
	game.session.phase5_pre_spawn.connect(func(packet: StepResult) -> void:
		if duplicated.size() > 0 or not packet.events.any(func(event: SimEvent) -> bool:
			return event.type == SimEvent.ACTOR_DIED and event.actor.equals(c.foe)):
			return
		assert_eq(fixture.calls, 1, "Production callback staged this real death before the replay probe.")
		var ready_rng := rng.state
		var off_scope := StepResult.new()
		off_scope.ran = true
		off_scope.tick = packet.tick
		off_scope.generation = packet.generation
		off_scope.character_id = packet.character_id
		off_scope.attempt_id = packet.attempt_id + 1
		off_scope.events = packet.events.duplicate()
		var invalid := ValidationResult.new()
		assert_true(runtime.apply_conquest_rewards(off_scope, game.director, player,
			game.leveling_table, rng, invalid).is_empty())
		assert_true(invalid.has_issue(V101LoadoutTransaction.CODE_SCOPE, "reward_attempt"))
		var repeated := ValidationResult.new()
		assert_true(runtime.apply_conquest_rewards(packet, game.director, player,
			game.leveling_table, rng, repeated).is_empty())
		assert_true(repeated.is_valid(), repeated.summary())
		assert_eq(rng.state, ready_rng)
		assert_eq(fixture.calls, 1)
		duplicated.append(true)
	)
	assert_true(_finish_kill(game, c.foe))
	assert_eq(duplicated, [true])
	assert_eq(events.size(), 1)
	assert_eq(fixture.calls, 1)
	assert_eq(saves[0], 0, "Exactly zero disk attempts in a real phase-5 reward callback.")
	assert_eq(_hashes(), files)
	assert_eq(runtime.revision(), start_revision + 1)
	assert_eq(runtime.durable_revision(), start_revision)
	assert_true(runtime.has_checkpoint_changes())
	assert_ne(rng.state, random_before)
	var accepted_rng := rng.state
	var accepted := runtime.snapshot()
	assert_eq(accepted.characters.char_1.level, 2)
	assert_eq(accepted.characters.char_1.exp, 0)
	assert_eq(live.level(), 2)
	assert_eq(live.hp() - hp, live.max_hp() - maximum)
	assert_eq(live.effective_primary_snapshot().family_id(), &"gloves")
	assert_eq(accepted.characters.char_1.wallet, {"gold": "7", "cogs": "2"})
	assert_eq(accepted.characters.char_1.reward_claim_ids.size(), 1)
	assert_eq(accepted.characters.char_1.inventory.back(), "item_6")
	assert_eq(accepted.next_item_counter, 7)
	assert_eq(runtime.item(&"item_6").main_stats()[0].value, fixture.picked)
	assert_eq(runtime.weapon_family(), &"gloves")

	await _pointer(c.main, "ReturnToMenu")
	assert_eq(saves[0], 1, "Failure is the normal Return checkpoint, not entitlement acceptance.")
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(runtime.snapshot(), accepted)
	assert_eq(_hashes(), files)
	assert_eq(rng.state, accepted_rng)
	assert_eq(runtime.durable_revision(), start_revision)
	assert_eq(fixture.calls, 1)
	game.profile_store.fault_hook = Callable()
	await _pointer(c.main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_false(runtime.has_checkpoint_changes())
	assert_eq(runtime.snapshot(), accepted)
	assert_eq(game.profile_store.load_snapshot().snapshot.duplicate_data(), accepted)
	assert_eq(fixture.calls, 1, "Return retries the same bytes; it never calls the reward stager.")
	assert_eq(rng.state, accepted_rng)
	var main: Control = c.main
	main.queue_free()
	await get_tree().process_frame
	var reopened := _open(c.policy)
	await get_tree().process_frame
	var loaded: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_not_null(loaded)
	if loaded != null:
		assert_eq(loaded.snapshot(), accepted)
		assert_false(loaded.has_reward_pilot(), "A test dependency is not resurrected from save data.")


func test_wrong_current_family_rejects_before_staging_real_death() -> void:
	if not _guard():
		return
	var fixture := AwardFixture.new()
	var c := await _start(fixture)
	if c.is_empty():
		return
	var game: MvpGame = c.game
	var runtime: V101ProfileRuntime = c.runtime
	var host := game.session.host()
	var live := host.actor_state(game.director.player)
	var pair := runtime.playtest_binding(ValidationResult.new())
	assert_not_null(pair)
	if pair == null:
		return
	var diag := ValidationResult.new()
	var forged := EffectivePrimarySnapshot.from_allocation(AttributeAllocation.new(), &"dagger", &"dagger", [], diag)
	assert_true(live.change_stat_inputs_v101(live.level(), pair.rows, forged).accepted)
	var before := runtime.snapshot()
	var files := _hashes()
	var rng: RandomNumberGenerator = game.get("_loot_rng")
	var old_rng := rng.state
	assert_true(_finish_kill(game, c.foe))
	assert_eq(fixture.calls, 0, "A wrong installed typed-primary family never gets to the stager.")
	assert_eq(runtime.snapshot(), before)
	assert_eq(_hashes(), files)
	assert_eq(rng.state, old_rng)
	assert_true(game.last_message.contains("reward_bridge"))


func test_valid_wire_but_unrelated_rewrite_is_refused_before_any_publish() -> void:
	if not _guard():
		return
	var fixture := AwardFixture.new()
	fixture.rewrite_tactics = true
	var c := await _start(fixture)
	if c.is_empty():
		return
	var game: MvpGame = c.game
	var runtime: V101ProfileRuntime = c.runtime
	var rng: RandomNumberGenerator = game.get("_loot_rng")
	var old_rng := rng.state
	var before := runtime.snapshot()
	var files := _hashes()
	var revision := runtime.revision()
	var seen: Array[Dictionary] = []
	game.event_published.connect(func(data: Dictionary) -> void:
		if data.type == "enemy_reward":
			seen.append(data.duplicate(true))
	)
	assert_true(_finish_kill(game, c.foe))
	assert_eq(fixture.calls, 1)
	assert_eq(runtime.snapshot(), before)
	assert_eq(_hashes(), files)
	assert_eq(rng.state, old_rng)
	assert_eq(runtime.revision(), revision)
	assert_true(seen.is_empty())
	assert_true(game.last_message.contains("tactical_rules"))

func test_already_accepted_reward_survives_later_player_death_and_checkpoint_failure() -> void:
	if not _guard():
		return
	var fixture := AwardFixture.new()
	var c := await _start(fixture)
	if c.is_empty():
		return
	var game: MvpGame = c.game
	var runtime: V101ProfileRuntime = c.runtime
	var files := _hashes()
	assert_true(_finish_kill(game, c.foe))
	assert_eq(fixture.calls, 1)
	assert_eq(_hashes(), files)
	var accepted := runtime.snapshot()
	var writes: Array[int] = [0]
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase != "after_temp_verify":
			return false
		writes[0] += 1
		return true
	var player: ActorRef = game.director.player
	var host := game.session.host()
	var actor := host.actor_state(player)
	var incoming := StatBlock.create(1, actor.hp() + actor.final_stats().physical_def, 0)
	var killed := actor.apply_damage(DamageRequest.create_v101(
		player, player, incoming, DamageRequest.PHYSICAL, StatRegistry.BPS))
	assert_true(killed.killed, "A test injury causes the real host to dispatch player's death next tick.")
	var step := game.step()
	assert_not_null(step)
	if step == null:
		return
	assert_true(step.events.any(func(event: SimEvent) -> bool:
		return event.type == SimEvent.ACTOR_DIED and event.actor.equals(player)))
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_null(host.actor_state(player), "No revive or level reconciliation of the retired actor.")
	assert_eq(writes[0], 1, "The existing death boundary, not the earlier kill, attempted a checkpoint.")
	assert_eq(runtime.snapshot(), accepted)
	assert_eq(_hashes(), files)
	assert_eq(fixture.calls, 1)
	assert_true(runtime.has_checkpoint_changes())
	game.profile_store.fault_hook = Callable()
	await get_tree().process_frame
	await _pointer(c.main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_eq(fixture.calls, 1)
	var actual := runtime.snapshot()
	assert_eq(actual.item_instances, accepted.item_instances)
	assert_eq(actual.next_item_counter, accepted.next_item_counter)
	assert_eq(actual.characters.char_1.wallet, accepted.characters.char_1.wallet)
	assert_eq(actual.characters.char_1.level, accepted.characters.char_1.level)
	assert_eq(actual.characters.char_1.exp, accepted.characters.char_1.exp)
	assert_eq(actual.characters.char_1.inventory, accepted.characters.char_1.inventory)
	assert_eq(game.profile_store.load_snapshot().snapshot.duplicate_data(), actual)
	assert_false(runtime.has_checkpoint_changes())


class ExtraReceiptFixture extends AwardFixture:
	func stage(profile: Dictionary, owner: V101ProfileItems, claims: Array[Dictionary],
			table: LevelingTable, draws: RandomNumberGenerator, diag: ValidationResult) -> V101ProfileRuntime.MemoryRewardBatch:
		var staged := super.stage(profile, owner, claims, table, draws, diag)
		if staged == null:
			return null
		for event: Dictionary in staged.receipts:
			# These are invented fixture values, not a profile read or PII.
			event["opaque_fixture_profile_fields"] = {"synthetic": true, "seed_marker": 493}
			event["selected_profile"] = {"fixture_selected": "must_not_leave_stage"}
			event["other_profile"] = [{"fixture_other": "must_not_leave_stage"}, RefCounted.new()]
			event["wallet_credit"]["nested_profile"] = {"fixture_private_wallet": 53}
			event["wallet_credit"]["object"] = RefCounted.new()
			event["loot_family_id"] = "slingshot"
			event["loot_quality_id"] = "bronze"
			event["loot_first_ordinary_offer"] = true
			if event["loot_status"] == LootDelivery.STATUS_REJECTED:
				event["loot_rejection_reason"] = "inventory_full"
				event["wallet_credit"]["capped_gold"] = []
				event["wallet_credit"]["capped_cogs"] = 0
			else:
				event["wallet_credit"]["gold"] = SaveWireNumbers.MAX_SAFE_INTEGER + 9
				event["wallet_credit"]["capped_gold"] = -7
				event["wallet_credit"]["capped_cogs"] = SaveWireNumbers.MAX_SAFE_INTEGER + 31
				event["wallet_credit"]["error"] = "synthetic_unknown_not_public"
		return staged


func _reward_palette_scene(full_pack: bool) -> void:
	if not _guard():
		return
	var fixture := ExtraReceiptFixture.new()
	var scope := await _start(fixture, full_pack)
	if scope.is_empty():
		return
	var game: MvpGame = scope.game
	var runtime: V101ProfileRuntime = scope.runtime
	var original := runtime.snapshot()
	var files := _hashes()
	var events: Array[Dictionary] = []
	game.event_published.connect(func(data: Dictionary) -> void:
		if data.type == "enemy_reward":
			events.append(data.duplicate())
	)
	assert_true(_finish_kill(game, scope.foe))
	assert_eq(fixture.calls, 1)
	assert_eq(events.size(), 1)
	if events.is_empty():
		return
	var event := events[0]
	var public_keys: Array[String] = ["type", "attempt_id", "session_generation", "character_id", "exp_scale",
		"spawn_id", "exp", "origin_family", "loot_status", "loot_template_id", "loot_family_id",
		"loot_quality_id", "loot_first_ordinary_offer", "wallet_credit"]
	public_keys.append("loot_rejection_reason" if full_pack else "loot_item_instance_id")
	var actual_keys: Array[String] = []
	actual_keys.assign(event.keys())
	actual_keys.sort()
	public_keys.sort()
	assert_eq(actual_keys, public_keys, "The actual published event must have only the scalar wire palette plus wallet.")
	assert_false(event.has("opaque_fixture_profile_fields"))
	assert_false(event.has("selected_profile"))
	assert_false(event.has("other_profile"))
	assert_eq(event["origin_family"], "gloves")
	assert_eq(event["exp"], 100)
	assert_eq(event["loot_family_id"], "slingshot")
	assert_eq(event["loot_quality_id"], "bronze")
	assert_true(bool(event["loot_first_ordinary_offer"]))
	var expected_wallet := {"gold": 7, "cogs": 2, "capped_gold": 0,
		"capped_cogs": 0 if full_pack else SaveWireNumbers.MAX_SAFE_INTEGER}
	assert_eq(event["wallet_credit"], expected_wallet,
		"Only bounded exact integers; visible paid amount cannot exceed the accepted wallet.")
	var result := runtime.snapshot()
	assert_eq(result.characters.char_1.wallet, {"gold": "7", "cogs": "2"},
		"Presentation uses typed numbers; the durable profile remains decimal-string exact.")
	assert_eq(result.characters.char_1.level, 2)
	assert_eq(result.characters.char_1.reward_claim_ids.size(), 1)
	assert_eq(_hashes(), files, "This is still memory-only before the normal checkpoint.")
	if full_pack:
		assert_false(event.has("loot_item_instance_id"))
		assert_eq(event["loot_status"], LootDelivery.STATUS_REJECTED)
		assert_eq(event["loot_rejection_reason"], "inventory_full")
		assert_eq(result.next_item_counter, original.next_item_counter)
		assert_eq(result.item_instances, original.item_instances)
		assert_eq(result.characters.char_1.inventory.size(), V101ProfileItems.PACK_CAPACITY)
		assert_true(String(scope.main.get("_feedback")).contains("INVENTORY FULL"))
	else:
		assert_eq(event["loot_status"], LootDelivery.STATUS_ADMITTED)
		assert_eq(event["loot_item_instance_id"], "item_6")
		assert_eq(result.next_item_counter, 7)
		assert_eq(runtime.item(&"item_6").main_stats()[0].value, fixture.picked)
		assert_eq(String(scope.main.get("_new_pack_item")), "item_6")


func test_memory_palette_never_broadcasts_arbitrary_receipt_metadata() -> void:
	await _reward_palette_scene(false)


func test_memory_palette_preserves_actual_full_pack_notice_and_wallet_without_extra_fields() -> void:
	await _reward_palette_scene(true)


func _arm_same_tick_wand_ko(scope: Dictionary) -> ActorCombatState:
	var game: MvpGame = scope.game
	var host := game.session.host()
	var hero := game.director.player
	var foe: ActorRef = scope.foe
	var player_state := host.actor_state(hero)
	assert_not_null(player_state)
	if player_state == null:
		return null
	# Deterministic positioning and controller isolation only. The ordinary
	# scheduled enemy, authored normal, projectile and deaths are still real.
	var sources: Array[IntentSource] = host.get("_sources")
	sources.clear()
	var bodies: Dictionary = host.get("_combatants")
	var target: Combatant = bodies[foe.actor_id]
	var player_body: Combatant = bodies[hero.actor_id]
	target.position = player_body.position + Vector2(30, 0)
	while host.tick() < 42:
		assert_not_null(game.step())
	var prior_intents: Dictionary = host.get("_last_sequence")
	var next := int(prior_intents.get(hero.actor_id, 0)) + 1
	assert_eq(host.submit_attack(AttackIntent.create(next, hero, foe)), &"")
	var arrival := -1
	while host.tick() < 59:
		var packet := game.step()
		assert_not_null(packet)
		if packet == null:
			return null
		for event: SimEvent in packet.events:
			if event.type == SimEvent.PROJECTILE_RELEASED and event.actor.equals(hero):
				assert_eq(event.origin_family_id, &"wand")
				arrival = int(event.trajectory["arrival_tick"])
	assert_eq(arrival, 60, "Actual contact will occur on the previous tick.")
	assert_eq(game.director.run.wave_tick, 59)
	return player_state


func _same_tick_deaths(step: StepResult, hero: ActorRef, foe: ActorRef) -> void:
	assert_not_null(step)
	if step == null:
		return
	assert_eq(step.tick, 59)
	var deaths: Array[int] = []
	var hit := false
	for event: SimEvent in step.events:
		if event.type == SimEvent.ACTOR_DIED:
			deaths.append(event.actor.actor_id)
		if event.type == SimEvent.ATTACK_HIT and event.killed and event.other_actor.equals(foe):
			hit = event.origin_family_id == &"wand"
	assert_eq(deaths, [hero.actor_id, foe.actor_id],
		"Both typed actors must really retire from the same step, in existing host order.")
	assert_true(hit, "The already-admitted authored Wand flight caused the other death.")


func test_first_simultaneous_w2_ko_accepts_posthumous_wand_award_on_actual_witness_and_retries_checkpoint() -> void:
	if not _guard():
		return
	var fixture := AwardFixture.new()
	var c := await _start(fixture, false, "item_3")
	if c.is_empty():
		return
	var game: MvpGame = c.game
	var runtime: V101ProfileRuntime = c.runtime
	var host := game.session.host()
	var hero := game.director.player
	var foe: ActorRef = c.foe
	var dead := _arm_same_tick_wand_ko(c)
	if dead == null:
		return
	var files := _hashes()
	var tries: Array[int] = [0]
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase != "after_temp_verify":
			return false
		tries[0] += 1
		return true
	var reward_events: Array[Dictionary] = []
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.type == "enemy_reward":
			reward_events.append(event.duplicate(true))
	)
	var witness_seen: Array[int] = []
	game.session.phase5_pre_spawn.connect(func(packet: StepResult) -> void:
		if packet.tick != 59:
			return
		assert_null(host.actor_state(hero), "The player is erased before the reward-facing callback.")
		var retired := host.retired_w2_player_for_step(packet, hero)
		assert_not_null(retired)
		if retired == null:
			return
		assert_eq(retired.family_id(), &"wand")
		assert_eq(retired.level(), 1)
		assert_true(retired.death_event_id() > 0)
		var copied := StepResult.new()
		copied.ran = true
		copied.tick = packet.tick
		copied.generation = packet.generation
		copied.attempt_id = packet.attempt_id
		copied.character_id = packet.character_id
		copied.events = packet.events.duplicate()
		assert_null(host.retired_w2_player_for_step(copied, hero), "Same data is not the exact host packet.")
		assert_null(host.retired_w2_player_for_step(packet, foe), "Enemy is not a retired selected player.")
		assert_null(host.retired_w2_player_for_step(packet, ActorRef.create(hero.generation + 1, hero.actor_id)),
			"Another generation cannot claim the same actor integer.")
		# Test data only: mutating an exported detached hint must not touch Host.
		retired.set("_family", &"sword")
		var fresh := host.retired_w2_player_for_step(packet, hero)
		assert_not_null(fresh)
		if fresh != null:
			assert_eq(fresh.family_id(), &"wand")
		witness_seen.append(retired.death_event_id())
		var rng: RandomNumberGenerator = game.get("_loot_rng")
		var accepted_rng := rng.state
		var replay_diag := ValidationResult.new()
		assert_true(runtime.apply_conquest_rewards(packet, game.director, hero,
			game.leveling_table, rng, replay_diag).is_empty())
		assert_true(replay_diag.is_valid() or replay_diag.has_issue(V101LoadoutTransaction.CODE_SCOPE, "reward_attempt"),
			replay_diag.summary())  # Director may already close WAVE before this late observer.
		assert_eq(fixture.calls, 1, "The same live callback cannot re-stage the accepted retired claim.")
		assert_eq(rng.state, accepted_rng)
	)
	var incoming := DamageRequest.create_v101(foe, hero, StatBlock.create(1, 10000, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_true(dead.apply_damage(incoming).killed)
	var simultaneous := game.step()
	_same_tick_deaths(simultaneous, hero, foe)
	assert_eq(witness_seen.size(), 1)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_eq(tries[0], 1, "The normal defeat save fails after memory acceptance; no per-kill write.")
	assert_eq(_hashes(), files)
	assert_eq(dead.hp(), 0)
	assert_eq(dead.level(), 1)
	assert_null(host.actor_state(hero))
	assert_null(host.retired_w2_player_for_step(simultaneous, hero), "Witness immediately expires on signal return.")
	assert_eq(fixture.calls, 1)
	assert_eq(reward_events.size(), 1)
	if not reward_events.is_empty():
		assert_eq(reward_events[0].origin_family, "wand")
	var earned := runtime.snapshot()
	assert_eq(earned.characters.char_1.level, 2)
	assert_eq(earned.characters.char_1.exp, 0)
	assert_eq(earned.characters.char_1.wallet, {"gold": "7", "cogs": "2"})
	assert_eq(earned.characters.char_1.inventory.back(), "item_6")
	assert_eq(earned.characters.char_1.reward_claim_ids.size(), 1)
	assert_eq(earned.next_item_counter, 7)
	assert_true(runtime.has_checkpoint_changes())
	assert_eq(earned.characters.char_1.world_progress.next_wave, 1, "Death does not promote conquest progress.")

	await get_tree().process_frame
	await _pointer(c.main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_eq(tries[0], 2)
	assert_eq(runtime.snapshot(), earned)
	assert_eq(_hashes(), files)
	assert_eq(fixture.calls, 1)

	game.profile_store.fault_hook = Callable()
	await _pointer(c.main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_false(runtime.has_checkpoint_changes())
	var saved := runtime.snapshot()
	assert_eq(game.profile_store.load_snapshot().snapshot.duplicate_data(), saved)
	assert_eq(saved.characters.char_1.wallet, earned.characters.char_1.wallet)
	assert_eq(saved.item_instances, earned.item_instances)
	assert_eq(saved.next_item_counter, earned.next_item_counter)
	await _pointer(c.main, "StartRun")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	var new_hero := game.director.player
	var respawned := game.session.host().actor_state(new_hero)
	assert_not_null(respawned)
	if respawned != null:
		assert_eq(respawned.level(), 2)
		assert_eq(respawned.hp(), respawned.max_hp(), "Only a fresh generation spawns a live body.")
	assert_false(new_hero.equals(hero))
	assert_eq(fixture.calls, 1, "Repeated persistence and new life never reroll the old death.")
	assert_null(host.retired_w2_player_for_step(simultaneous, hero))


func test_first_simultaneous_ko_with_wrong_typed_family_cannot_mint_reward_provenance() -> void:
	if not _guard():
		return
	var fixture := AwardFixture.new()
	var c := await _start(fixture, false, "item_3")
	if c.is_empty():
		return
	var game: MvpGame = c.game
	var runtime: V101ProfileRuntime = c.runtime
	var host := game.session.host()
	var hero := game.director.player
	var foe: ActorRef = c.foe
	var dead := _arm_same_tick_wand_ko(c)
	if dead == null:
		return
	var pair := runtime.playtest_binding(ValidationResult.new())
	assert_not_null(pair)
	if pair == null:
		return
	var bad := EffectivePrimarySnapshot.from_allocation(AttributeAllocation.new(), &"gloves", &"gloves", [], ValidationResult.new())
	assert_true(dead.change_stat_inputs_v101(dead.level(), pair.rows, bad).accepted,
		"Test fixture corrupts only the typed snapshot, after the real projectile has launched.")
	var watched: Array[bool] = []
	game.session.phase5_pre_spawn.connect(func(packet: StepResult) -> void:
		if packet.tick == 59:
			watched.append(true)
			assert_null(host.retired_w2_player_for_step(packet, hero))
	)
	var before := runtime.snapshot()
	var files := _hashes()
	game.profile_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	var lethal := DamageRequest.create_v101(foe, hero, StatBlock.create(1, 10000, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_true(dead.apply_damage(lethal).killed)
	_same_tick_deaths(game.step(), hero, foe)
	assert_eq(watched, [true])
	assert_eq(fixture.calls, 0)
	assert_eq(runtime.snapshot(), before)
	assert_eq(_hashes(), files)
	assert_eq(dead.hp(), 0)
	assert_eq(dead.level(), 1)
	game.profile_store.fault_hook = Callable()
