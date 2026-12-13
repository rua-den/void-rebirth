extends GutTest
## Long running D08 observation. Uses ordinary facade commands and authored fixture content.

func test_warrior_seed_1_canonical_progression() -> void:
	_run_canonical_bot(&"warrior", 1)


func test_mage_seed_1_canonical_progression() -> void:
	_run_canonical_bot(&"mage", 1)


func _run_canonical_bot(class_id: StringName, seed: int) -> void:
	var save_dir: String = "user://f15_bot_%s_%d_%d" % [class_id, seed, Time.get_ticks_usec()]
	var game := MvpGame.new(ProfileSaveStore.create(save_dir))
	assert_eq(game.initialize().status, SaveLoadResult.STATUS_NEW_PROFILE)
	assert_true(game.select_character(class_id).accepted)
	game._character_record(class_id)["run_seed"] = seed
	game._checkpoint("bot_seed")
	var attempts_by_wave: Dictionary = {}
	var total_steps: int = 0
	var total_attempts: int = 0
	var max_steps: int = 300000
	assert_true(game.start_run().accepted)
	total_attempts += 1
	var inventory_seen: int = -1
	while total_steps < max_steps:
		if game.app_state == MvpGame.AppState.FAILED:
			var failed_wave: int = game.director.run.wave
			attempts_by_wave[failed_wave] = int(attempts_by_wave.get(failed_wave, 0)) + 1
			if int(attempts_by_wave[failed_wave]) >= 5:
				break
			var next_start: Dictionary = game.retry()
			assert_true(next_start.accepted, "retry failed at wave %d: %s" % [failed_wave, next_start])
			total_attempts += 1
			_equip_best_actual_items(game)
			inventory_seen = game._inventory.size()
			continue
		if bool(game._character_record(class_id).get("conquest_complete", false)):
			break
		var step: StepResult = game.step()
		if not step.ran:
			assert_true(game.app_state == MvpGame.AppState.FAILED, "step rejected unexpectedly: %s" % step.reason)
			total_steps += 1
			continue
		total_steps += 1
		if game._inventory.size() != inventory_seen:
			inventory_seen = game._inventory.size()
			_equip_best_actual_items(game)
	if game.app_state == MvpGame.AppState.FAILED:
		game.stop_run()
		_equip_best_actual_items(game)
	var row: Dictionary = game._character_record(class_id)
	_assert_best_available_is_equipped(game)
	print("D08 BOT class=%s seed=%d complete=%s next_wave=%d level=%d exp=%d equipment=%s steps=%d attempts=%d per_wave=%s" % [class_id, seed, bool(row.get("conquest_complete", false)), int(row.get("next_wave", 0)), int(row.get("level", 0)), int(row.get("exp", 0)), game._equipment.snapshot().equipment, total_steps, total_attempts, attempts_by_wave])
	assert_true(bool(row.get("conquest_complete", false)), "did not clear 30 waves; wave=%d failed=%s attempts=%s steps=%d" % [game.director.run.wave, game.director.is_failed(), attempts_by_wave, total_steps])
	game.session.dispose()


func _equip_best_actual_items(game: MvpGame) -> void:
	for slot: StringName in ItemTemplate.KNOWN_SLOTS:
		var best_id: String = ""
		var best_tier: int = -1
		for item_id: String in game._inventory.item_ids():
			var template: ItemTemplate = game.item_catalog.find_template(game._inventory.template_of(item_id))
			if template != null and template.slot == slot and template.tier > best_tier:
				best_id = item_id
				best_tier = template.tier
		if best_id.is_empty():
			continue
		var equipped_template: ItemTemplate = game.item_catalog.find_template(game._equipment.template_in(slot))
		if equipped_template != null and equipped_template.tier >= best_tier:
			continue
		var result: Dictionary = game.equip(best_id)
		if not result.accepted:
			assert_true(game.app_state == MvpGame.AppState.RUNNING or game.app_state == MvpGame.AppState.PAUSED)


func _assert_best_available_is_equipped(game: MvpGame) -> void:
	for slot: StringName in ItemTemplate.KNOWN_SLOTS:
		var best_tier: int = 0
		for item_id: String in game._inventory.item_ids():
			var template: ItemTemplate = game.item_catalog.find_template(game._inventory.template_of(item_id))
			if template != null and template.slot == slot:
				best_tier = maxi(best_tier, template.tier)
		var equipped: ItemTemplate = game.item_catalog.find_template(game._equipment.template_in(slot))
		assert_true(equipped == null and best_tier == 0 or equipped != null and equipped.tier >= best_tier, "best available %s gear must be equipped" % slot)
