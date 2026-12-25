extends "res://tests/measure/V101_RANK/campaign_case.gd"
## Optional comparison only: play until actual loss, wear legal drops through real menu,
## reopen on the ordinary prior frontier; never set monster HP, frontier, inventory or level.

func _to_terminal(game: MvpGame) -> Dictionary:
	var count := 0
	var boss_at := -1
	var lowest := 100
	var reason := "limit"
	for ignored: int in MAX_TICKS:
		var frame := game.step()
		if frame == null:
			reason = "unexpected_stop"
			break
		count += 1
		if boss_at < 0 and game.director.boss_driver.is_active():
			boss_at = count
		var hero := _live(game)
		if hero != null and hero.max_hp() > 0:
			lowest = mini(lowest, floori(100.0 * hero.hp() / hero.max_hp()))
		if game.director.run.conquered():
			reason = "clear"
			break
		if game.director.is_failed():
			reason = "death"
			lowest = 0
			break
	return {"outcome": reason, "wave": game.director.run.wave, "ticks": count, "min_hp": lowest, "boss_at": boss_at}


# Refit a same-tier or stronger-tier item only on a deterministic, stated heuristic;
# actual changes to hero stats are recorded after starting the next attempt. A score
# increase is not a universal claim that the item is better for every build.
func _item_score(item: V101ItemInstance, job: StringName, area: int) -> float:
	var total := 0.0
	for stat: ItemRolledValue in item.main_stats() + item.affixes():
		var amount := float(stat.value)
		# Speed and percentage rolls in basis points must not dominate flat stats.
		if stat.kind == StatRegistry.PERCENT_BPS or stat.stat_id in [StatRegistry.ATTACK_SPEED,
				StatRegistry.CAST_SPEED, StatRegistry.COOLDOWN_REDUCTION, StatRegistry.PROJECTILE_SPEED]:
			amount /= 100.0
		match stat.stat_id:
			StatRegistry.MAX_HP: total += amount * 0.1
			StatRegistry.MAGIC_DEF: total += amount * (3.0 if area == 5 else 1.0)
			StatRegistry.PHYSICAL_DEF: total += amount * (3.0 if area == 6 else 2.0)
			StatRegistry.PHYSICAL_ATK: total += amount * (3.0 if job != &"wizard" else 0.0)
			StatRegistry.MAGIC_ATK: total += amount * (3.0 if job == &"wizard" else 0.0)
			_: total += amount
	return total


func test_real_drop_refit_after_defeat() -> void:
	if not _guard():
		return
	var area_index := int(OS.get_environment("CAMPAIGN_AREA"))
	if area_index == 0:
		area_index = 4
	var job := StringName(OS.get_environment("CAMPAIGN_JOB"))
	if job == &"":
		job = &"warrior"
	var level := int(OS.get_environment("CAMPAIGN_LEVEL"))
	if level == 0:
		level = 30 + (area_index - 4) * 10
	var area := StringName("area_%02d" % area_index)
	var run_seed := int(OS.get_environment("CAMPAIGN_SEED"))
	var game := _prepare(job, level, area_index, run_seed, false)
	if game == null:
		return
	var prior_inventory := game._v101.inventory_ids()
	assert_true(game.select_area(area).accepted)
	if not _start(game):
		return
	var first_attempt := game.director.run.attempt_id
	var first_stats := _described_stats(game)
	var first_gear := _described_gear(game)
	var fixture := {"area": area_index, "job": String(job), "entry_level": level, "seed": run_seed}
	var original := _to_terminal(game)
	print("REFIT_ORIGINAL " + JSON.stringify(original))
	assert_true(String(original.outcome) in ["clear", "death"])
	if original.outcome == "clear":
		print("REFIT_RESULT " + JSON.stringify(fixture.merged({"status":"not_needed_already_clear", "first":original, "first_stats":first_stats})))
		return
	assert_true(game.return_to_menu().accepted, game.last_message)
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	var chosen := {}
	var score := {}
	var replaced_score := {}
	for id: StringName in game._v101.inventory_ids():
		if prior_inventory.has(id):
			continue
		var item := game._v101.item(id)
		var template: V101ItemTemplate = catalog[item.template_id()]
		if template.tier < 2 or not template.is_eligible(job, &"rank_1", int(game._v101.selected_row().level)):
			continue
		if template.slot_id == &"weapon" and template.weapon_family_id != CAREERS[job]:
			continue
		var slot := template.slot_id
		var ranking := _item_score(item, job, area_index)
		var current := game._v101.item(game._v101.equipped_items().get(slot, &""))
		# Refitting from same-tier Cinder cannot call any new legal Abbey item an upgrade.
		# Select only strict score increases over the currently equipped item.
		var old_score := 0.0 if current == null else _item_score(current, job, area_index)
		if ranking <= old_score or (score.has(slot) and ranking <= float(score[slot])):
			continue
		score[slot] = ranking
		replaced_score[slot] = old_score
		chosen[slot] = id
	var worn := {}
	for slot: StringName in chosen:
		var id := StringName(chosen[slot])
		var template := game._v101.item(id).template_id()
		assert_true(game.equip(id, game._v101.revision()).accepted, game.last_message)
		assert_eq(game._v101.equipped_items().get(slot),id)
		worn[String(slot)] = {"id":String(id),"template":String(template),"score":score[slot],
			"replaced":first_gear.get(String(slot), {}),"replaced_score":replaced_score[slot]}
	if worn.is_empty():
		print("REFIT_RESULT " + JSON.stringify(fixture.merged({"status":"no_legal_drop", "first":original, "first_stats":first_stats})))
		return
	game = _reopen()
	assert_eq(game.selected_area_id,area)
	for slot: String in worn:
		assert_eq(String(game._v101.equipped_items().get(slot)),worn[slot].id)
	if not _start(game):
		return
	assert_eq(game.director.run.area_id,area)
	assert_eq(game.director.run.wave, original.wave)
	assert_gt(game.director.run.attempt_id, first_attempt)
	var second_stats := _described_stats(game)
	var second_gear := _described_gear(game)
	var post := _to_terminal(game)
	assert_true(String(post.outcome) in ["clear", "death"])
	print("REFIT_RESULT " + JSON.stringify(fixture.merged({"status":"refit_played","attempt_before":first_attempt,
		"attempt_after":game.director.run.attempt_id,"first":original,"worn_from_first":worn,"second":post,
		"first_stats":first_stats,"second_stats":second_stats,"second_gear":second_gear})))
