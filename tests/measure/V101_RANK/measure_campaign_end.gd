extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"
## Diagnostic, not a regression speed gate. Prepare an attainable character, then use MvpGame
## from the selection command through a natural first clear or death. No injected combat,
## rewards, upgrades during the attempt, or wave skips. One guarded fresh profile per invocation.

const PRIMARY := {"warrior": "str", "brawler": "str", "archer": "agi", "assassin": "agi", "wizard": "int"}
const MAX_TICKS := 120000
var receipts := {}
var duplicate_receipts := 0
var earned_xp := 0
var admitted := 0
var offered := 0
var named_admitted := {}
var drops := {}
var reward_errors := 0


func _receipt(event: Dictionary) -> void:
	if event.get("type") != "enemy_reward":
		return
	var key := "%s|%s|%s" % [event.attempt_id, event.get("character_id", ""), event.spawn_id]
	if receipts.has(key):
		duplicate_receipts += 1
	receipts[key] = true
	earned_xp += int(event.exp)
	var template := str(event.get("loot_template_id", ""))
	if not template.is_empty():
		offered += 1
		drops[template] = 1 + int(drops.get(template, 0))
	if event.has("loot_item_instance_id"):
		admitted += 1
		named_admitted[template] = 1 + int(named_admitted.get(template, 0))
	if event.has("loot_error"):
		reward_errors += 1


func _prepare(job: StringName, level: int, area: int, run_seed: int, naked: bool) -> MvpGame:
	var before_promotion := area == 3
	var rank := AttributeAllocation.BASE if before_promotion else AttributeAllocation.RANK_1
	var profession := &"base" if before_promotion else job
	var game := _open() if before_promotion else _promote(job)
	var profile := game._v101.snapshot()
	var row: Dictionary = profile["characters"][String(HERO)]
	row.level = level
	row.exp = 0
	row.run_seed = run_seed
	if before_promotion:
		row.world_progress.area_unlocks = ["area_01", "area_02", "area_03"]
		row.world_progress.areas.area_01 = {"next_wave": 30, "cleared": true, "boss_clears": 1}
		row.world_progress.areas.area_02 = {"next_wave": 21, "cleared": true, "boss_clears": 1}
		row.world_progress.areas.area_03 = {"next_wave": 1, "cleared": false, "boss_clears": 0}
	var previous := []
	for i: int in range(4, area):
		var id := "area_%02d" % i
		previous.append(id)
		row.world_progress.areas[id] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
		if not row.world_progress.area_unlocks.has(id):
			row.world_progress.area_unlocks.append(id)
	var earned := AttributeAllocation.earned_for(level, rank)
	row.earned_attribute_points = earned
	row.unspent_attribute_points = earned
	row.skill_points = SkillPointLedger.earned_for(level, rank, previous)
	if not naked:
		var primary := floori(earned * 0.5)
		row.attribute_allocations = {"str": 0, "agi": 0, "int": 0, "vit": earned - primary}
		row.attribute_allocations[PRIMARY[job]] = primary
		row.unspent_attribute_points = 0
		var family: StringName = CAREERS[job]
		# Retain only mastery an unboosted single-family character's prior kill XP could supply.
		var prior_xp := 0
		for completed: int in range(1, level):
			prior_xp += 15 + 8 * completed + completed * completed
		row.mastery_by_family = {String(family): prior_xp * ProgressionRecord.POINTS_X100_SCALE}
		var tree := V101SkillCatalog.for_class(profession)
		# The design tree includes reserved skills. Never seed an unavailable skill (e.g.
		# Shadowstep). Prefer the family's live branch; another branch is legal without synergy.
		var branch: StringName = &""
		for base: SkillNodeDef in tree:
			if base.row != 1 or not V101SkillCombatCatalog.has_definition(base.skill_id):
				continue
			if branch == &"" or base.synergy_family_id == family:
				branch = base.branch_id
			if base.synergy_family_id == family:
				break
		for node: SkillNodeDef in tree:
			if not V101SkillCombatCatalog.has_definition(node.skill_id) or node.branch_id != branch:
				continue
			if node.row < 1 or node.row > 3 or level < node.min_character_level:
				continue
			if SkillPointLedger.spent_for(tree, row.learned_skills) < node.min_branch_sp:
				continue
			for rank_value: int in range(node.max_rank, 0, -1):
				var cost := node.cost_to_reach(rank_value)
				if cost > int(row.skill_points):
					continue
				row.learned_skills[String(node.skill_id)] = rank_value
				row.skill_points -= cost
				if node.kind == SkillNodeDef.ACTIVE:
					row.skill_loadout.append(String(node.skill_id))
				break
		var diag := ValidationResult.new()
		var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
		var items := V101ItemWireCodec.decode(profile, catalog, diag)
		# Entry to Area 04 has only the previous areas' Tier I gear. Upper-band profiles can
		# legally farm Area 04's ordinary Tier II Bronze rolls before the first boss clear.
		var tier2 := level >= 40
		var mixed := area == 4 and level == 35
		var ids: Array[StringName] = [V101CinderEquipmentContent.template_id(family) if (tier2 or mixed) else V101W2TrialWeaponDefinitions.schema2_template_id(family)]
		for slot: StringName in V101W2WearableContent.SLOTS:
			var upgraded := tier2 or (mixed and slot in [&"chest", &"pants", &"boots"])
			ids.append(V101CinderEquipmentContent.template_id(slot, true) if upgraded else V101W2WearableContent.template_id(slot))
		for template: StringName in ids:
			var main: Array[ItemRolledValue] = []
			for rule: ItemRollRule in (catalog[template] as V101ItemTemplate).main_roll_rules:
				if rule.quality_id == &"bronze":
					main.append(ItemRolledValue.create(&"", rule.stat_id, rule.kind, floori((rule.minimum + rule.maximum) * 0.5)))
			items = items.stage_admit(HERO, template, &"bronze", main, [], diag)
			assert_not_null(items, diag.summary())
			if items == null:
				return null
			items = items.stage_equip(HERO, items.inventory(HERO).back(), profession, rank, level, true, diag)
			assert_not_null(items, diag.summary())
			if items == null:
				return null
		profile.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
		row.merge(V101ItemWireCodec.encode_location(items, HERO), true)
		assert_true(diag.is_valid(), diag.summary())
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(profile))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	if not saved.succeeded():
		return null
	return _reopen()


func test_campaign_endpoint() -> void:
	if not _guard():
		return
	var area := int(OS.get_environment("CAMPAIGN_AREA"))
	var job := StringName(OS.get_environment("CAMPAIGN_JOB"))
	var level := int(OS.get_environment("CAMPAIGN_LEVEL"))
	var run_seed := int(OS.get_environment("CAMPAIGN_SEED"))
	var naked := OS.get_environment("CAMPAIGN_NAKED") == "1"
	var target := StringName("area_%02d" % area)
	var game := _prepare(job, level, area, run_seed, naked)
	if game == null:
		return
	game.async_boundary_checkpoint = false
	assert_true(game.select_area(target).accepted, game.last_message)
	if not _start(game):
		return
	assert_eq(game.director.run.area_id, target)
	assert_eq(game._v101.weapon_family(), CAREERS[job])
	var initial := game._v101.selected_row()
	assert_eq(initial.class_id, "base" if area == 3 else String(job))
	assert_eq(initial.rank_id, "base" if area == 3 else "rank_1")
	assert_eq(initial.run_seed, run_seed)
	assert_eq(initial.level, level)
	assert_eq(game.director.run.wave, 1)
	if not naked:
		assert_eq(game._v101.equipped_items().size(), 8)
	var start_skills: Array = initial.skill_loadout.duplicate()
	var class_actions := {}
	var weapon_actions := {}
	var boss_phases := {}
	var miniboss_at := -1
	game.event_published.connect(_receipt)
	var ticks := 0
	var boss_at := -1
	var deaths := 0
	var min_hp := 100
	var outcome := "tick_limit"
	var wave := 1
	for index: int in MAX_TICKS:
		var frame := game.step()
		if frame == null:
			outcome = "unexpected_stop"
			break
		ticks += 1
		wave = game.director.run.wave
		if wave == 10 and miniboss_at < 0:
			miniboss_at = ticks
		for event: SimEvent in frame.events:
			if event.type == SimEvent.ACTION_STARTED and event.actor.equals(game.director.player):
				if event.action_category == ActionDef.CLASS_ACTIVE:
					class_actions[String(event.action_def_id)] = 1 + int(class_actions.get(String(event.action_def_id), 0))
				elif event.action_category == ActionDef.WEAPON_ACTIVE:
					weapon_actions[String(event.action_def_id)] = 1 + int(weapon_actions.get(String(event.action_def_id), 0))
			if event.type == SimEvent.ACTOR_DIED and not event.actor.equals(game.director.player):
				deaths += 1
		if game.director.boss_driver.is_active():
			if boss_at < 0:
				boss_at = ticks
			var phase := str(game.director.boss_driver.phase())
			if not boss_phases.has(phase):
				boss_phases[phase] = ticks
		var actor := _live(game)
		if actor != null and actor.max_hp() > 0:
			min_hp = mini(min_hp, floori(100.0 * actor.hp() / actor.max_hp()))
		if game.director.run.conquered():
			outcome = "clear"
			break
		if game.app_state == MvpGame.AppState.FAILED or game.director.is_failed():
			outcome = "death"
			min_hp = 0
			break
	var row := game._v101.selected_row()
	var result := {"area": area, "job": String(job), "entry_level": level, "seed": run_seed, "naked": naked, "outcome": outcome,
		"wave": wave, "ticks": ticks, "min_hp_pct": min_hp, "nonplayer_deaths": deaths, "kills_per_sim_min": snappedf(deaths * 3600.0 / maxi(ticks, 1), 0.01),
		"paid_kills": receipts.size(), "duplicate_receipts": duplicate_receipts, "boss_ticks": (ticks - boss_at if boss_at >= 0 else -1),
		"earned_xp": earned_xp, "end_level": row.level, "end_exp": row.exp, "item_offers": offered, "admitted": admitted,
		"exp_reserve_x100": row.exp_reserve, "boss_start_tick": boss_at, "boss_phase_first_ticks": boss_phases,
		"wave10_start_tick": miniboss_at, "starting_class": initial.class_id, "starting_rank": initial.rank_id, "start_skill_loadout": start_skills, "career_family": String(CAREERS[job]),
		"class_casts": class_actions, "weapon_casts": weapon_actions,
		"admitted_templates": named_admitted, "offers_by_template": drops, "loot_errors": reward_errors}
	assert_false(weapon_actions.is_empty(), "Equipped family must actually cast its weapon action")
	if not start_skills.is_empty():
		assert_false(class_actions.is_empty(), "Upper-band slotted skills must actually cast")
	assert_eq(duplicate_receipts, 0)
	assert_eq(reward_errors, 0)
	assert_true(outcome in ["clear", "death"], str(result))
	assert_gt(earned_xp, 0)
	if outcome == "clear":
		assert_eq(wave, 21)
		assert_true(game._v101.loop_world().areas[String(target)].cleared)
	elif outcome == "death":
		var attempt := game.director.run.attempt_id
		assert_true(game.retry().accepted, game.last_message)
		assert_eq(game.director.run.area_id, target)
		assert_eq(game.director.run.wave, wave)
		assert_gt(game.director.run.attempt_id, attempt)
	print("CAMPAIGN_END " + JSON.stringify(result))
