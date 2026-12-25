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


func test_real_drop_refit_after_defeat() -> void:
	if not _guard():
		return
	var job := &"warrior"
	var area := &"area_04"
	var run_seed := int(OS.get_environment("CAMPAIGN_SEED"))
	var game := _prepare(job,30,4,run_seed,false)
	if game == null:
		return
	var prior_inventory := game._v101.inventory_ids()
	assert_true(game.select_area(area).accepted)
	if not _start(game):
		return
	var first_attempt := game.director.run.attempt_id
	var original := _to_terminal(game)
	print("REFIT_ORIGINAL " + JSON.stringify(original))
	assert_true(String(original.outcome) in ["clear", "death"])
	if original.outcome == "clear":
		print("REFIT_RESULT " + JSON.stringify({"seed": run_seed, "status":"not_needed_already_clear", "first":original}))
		return
	assert_true(game.return_to_menu().accepted, game.last_message)
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	var chosen := {}
	var score := {}
	for id: StringName in game._v101.inventory_ids():
		if prior_inventory.has(id):
			continue
		var item := game._v101.item(id)
		var template: V101ItemTemplate = catalog[item.template_id()]
		if template.tier != 2 or not template.is_eligible(job, &"rank_1", int(game._v101.selected_row().level)):
			continue
		if template.slot_id == &"weapon" and template.weapon_family_id != CAREERS[job]:
			continue
		var slot := template.slot_id
		var ranking := int({"bronze":0,"silver":100000,"gold":200000}.get(String(item.quality_id()),0))
		for stat: ItemRolledValue in item.main_stats():
			ranking += stat.value
		if score.has(slot) and ranking <= int(score[slot]):
			continue
		score[slot] = ranking
		chosen[slot] = id
	var worn := {}
	for slot: StringName in chosen:
		var id := StringName(chosen[slot])
		var template := game._v101.item(id).template_id()
		assert_true(game.equip(id, game._v101.revision()).accepted, game.last_message)
		assert_eq(game._v101.equipped_items().get(slot),id)
		worn[String(slot)] = {"id":String(id),"template":String(template)}
	if worn.is_empty():
		print("REFIT_RESULT " + JSON.stringify({"seed": run_seed, "status":"no_legal_drop", "first":original}))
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
	var post := _to_terminal(game)
	assert_true(String(post.outcome) in ["clear", "death"])
	print("REFIT_RESULT " + JSON.stringify({"seed":run_seed,"status":"refit_played","attempt_before":first_attempt,"attempt_after":game.director.run.attempt_id,"first":original,"worn_from_first":worn,"second":post}))
