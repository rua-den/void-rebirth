extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"
## Diagnostic, not a regression speed gate. Prepare an attainable character, then use MvpGame
## from the selection command through a natural first clear or death. No injected combat,
## rewards, upgrades during the attempt, or wave skips. One guarded fresh profile per invocation.

const PRIMARY := {"warrior": "str", "brawler": "str", "archer": "agi", "assassin": "agi", "wizard": "int"}
const MAX_TICKS := 120000
const PRIOR_ATTEMPTS := 32 # Fixed synthetic history across cells; next run is attempt 33.
var receipts := {}
var duplicate_receipts := 0
var earned_xp := 0
var admitted := 0
var offered := 0
var named_admitted := {}
var drops := {}
var reward_errors := 0
var paid_by_wave := {}
var xp_by_wave := {}
var offered_templates_by_wave := {}
var admitted_templates_by_wave := {}


func _receipt(event: Dictionary) -> void:
	if event.get("type") != "enemy_reward":
		return
	var key := "%s|%s|%s" % [event.attempt_id, event.get("character_id", ""), event.spawn_id]
	if receipts.has(key):
		duplicate_receipts += 1
	receipts[key] = true
	earned_xp += int(event.exp)
	# Stable scheduled spawn IDs encode the actual authored wave (including paid
	# children). Do not use the director's post-step frontier, which may advance.
	var wave_id := String(event.spawn_id).get_slice("c", 0).trim_prefix("w")
	paid_by_wave[wave_id] = 1 + int(paid_by_wave.get(wave_id, 0))
	xp_by_wave[wave_id] = int(xp_by_wave.get(wave_id, 0)) + int(event.exp)
	var template := str(event.get("loot_template_id", ""))
	if not template.is_empty():
		offered += 1
		drops[template] = 1 + int(drops.get(template, 0))
		var wave_offers: Dictionary = offered_templates_by_wave.get(wave_id, {})
		wave_offers[template] = 1 + int(wave_offers.get(template, 0))
		offered_templates_by_wave[wave_id] = wave_offers
	if event.has("loot_item_instance_id"):
		admitted += 1
		named_admitted[template] = 1 + int(named_admitted.get(template, 0))
		var wave_admitted: Dictionary = admitted_templates_by_wave.get(wave_id, {})
		wave_admitted[template] = 1 + int(wave_admitted.get(template, 0))
		admitted_templates_by_wave[wave_id] = wave_admitted
	if event.has("loot_error"):
		reward_errors += 1


func _gear_set(area: int, level: int, variant: StringName) -> StringName:
	# Hold equipment constant across both late areas using obtainable prior gear.
	if area in [7, 8]:
		return &"rust_t3"
	# Preserve A03–A05 comparisons. Area 06 entry has attained Abbey T2.
	# Tier III can only be worn from Lv55, via prior ordinary Wave10+ drops.
	if area == 6:
		if variant == &"abbey" or level < 55:
			return &"abbey"
		if level >= 60:
			return &"rust_t3"
		return &"abbey_rust_t3_offense"
	if area == 5 and variant != &"cinder":
		if level >= 50:
			return &"abbey"
		if level > 40:
			return &"cinder_abbey_defense"
	if area == 4 and level == 35:
		return &"t1_cinder_mixed"
	if level >= 40:
		return &"cinder"
	return &"t1"


func _described_gear(game: MvpGame) -> Dictionary:
	var result := {}
	for slot: StringName in game._v101.equipped_items():
		var item := game._v101.item(game._v101.equipped_items()[slot])
		var rolls := []
		for value: ItemRolledValue in item.main_stats() + item.affixes():
			rolls.append({"stat": String(value.stat_id), "kind": String(value.kind), "value": value.value,
				"affix": String(value.affix_id)})
		result[String(slot)] = {"template": String(item.template_id()), "quality": String(item.quality_id()), "rolls": rolls}
	return result


func _described_stats(game: MvpGame) -> Dictionary:
	var hero := _live(game)
	var stats := hero.final_stats()
	return {"max_hp": stats.max_hp, "patk": stats.physical_atk, "matk": stats.magic_atk,
		"pdef": stats.physical_def, "mdef": stats.magic_def, "attack_speed": stats.attack_speed,
		"cast_speed": stats.cast_speed, "cdr": stats.cooldown_reduction, "projectile_speed": stats.projectile_speed}


func _prepare(job: StringName, level: int, area: int, run_seed: int, naked: bool,
		gear_variant: StringName = &"default", family_override: StringName = &"",
		capstone_trial: bool = false) -> MvpGame:
	var before_promotion := area == 3
	var rank := AttributeAllocation.BASE if before_promotion else AttributeAllocation.RANK_1
	var profession := &"base" if before_promotion else job
	var game := _open() if before_promotion else _promote(job)
	var profile := game._v101.snapshot()
	var row: Dictionary = profile["characters"][String(HERO)]
	row.level = level
	row.exp = 0
	row.run_seed = run_seed
	# Any character who finished previous campaign areas must already have spent the first
	# ordinary offer. Keep this consumed even if that original offer was lost to a full pack.
	row.first_loot_state = V101ProfileSaveCodec.FIRST_LOOT_CONSUMED
	row.attempt_counter = PRIOR_ATTEMPTS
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
	if capstone_trial:
		previous.append("area_06")
		if not row.world_progress.area_unlocks.has("area_06"):
			row.world_progress.area_unlocks.append("area_06")
		row.world_progress.areas.area_06 = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	var earned := AttributeAllocation.earned_for(level, rank)
	row.earned_attribute_points = earned
	row.unspent_attribute_points = earned
	row.skill_points = SkillPointLedger.earned_for(level, rank, previous)
	# Midpoint A05 vs A06 enters with the same lawful skill budget. A06 has one
	# additional first-clear SP; leave it unspent, not invented on the A05 hero.
	# Other bands and historical A03–A05 fixture allocations are unchanged.
	var reserve_for_comparison := 3 if capstone_trial else (1 if area == 6 and level == 55 else 0)
	if not naked:
		var primary := floori(earned * 0.5)
		row.attribute_allocations = {"str": 0, "agi": 0, "int": 0, "vit": earned - primary}
		var attribute: String = OS.get_environment("W9_PRIMARY")
		if attribute == "":
			attribute = PRIMARY[job]
		assert_true(attribute in ["str", "agi", "int"], "W9_PRIMARY selects STR, AGI or INT.")
		row.attribute_allocations[attribute] = primary
		row.unspent_attribute_points = 0
		var family: StringName = CAREERS[job] if family_override == &"" else family_override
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
			if branch == &"" or base.synergy_family_id == CAREERS[job]:
				branch = base.branch_id
			if base.synergy_family_id == CAREERS[job]:
				break
		var test_branch := OS.get_environment("W10_BRANCH")
		if not test_branch.is_empty():
			assert_true(job == &"archer" and test_branch in ["ranger", "arbalist"] and not capstone_trial)
			branch = StringName(test_branch)
		if capstone_trial:
			var upgrade := _capstone(profession)
			if upgrade == null:
				return null
			branch = upgrade.branch_id
		for node: SkillNodeDef in tree:
			if not V101SkillCombatCatalog.has_definition(node.skill_id) or node.branch_id != branch:
				continue
			if node.row < 1 or node.row > 3 or level < node.min_character_level:
				continue
			if SkillPointLedger.spent_for(tree, row.learned_skills) < node.min_branch_sp:
				continue
			for rank_value: int in range(node.max_rank, 0, -1):
				var cost := node.cost_to_reach(rank_value)
				if cost > int(row.skill_points) - reserve_for_comparison:
					continue
				row.learned_skills[String(node.skill_id)] = rank_value
				row.skill_points -= cost
				if node.kind == SkillNodeDef.ACTIVE and row.skill_loadout.size() < SkillLoadoutRules.slot_count(rank):
					row.skill_loadout.append(String(node.skill_id))
				break
		var diag := ValidationResult.new()
		var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
		var items := V101ItemWireCodec.decode(profile, catalog, diag)
		# Legal synthetic prior equipment. W7 midband moves only the favored Abbey
		# helmet and necklace; upper band wears the Abbey pool (still T2, no artificial
		# attack increase). Current-area gear can come from previous ordinary attempts.
		# W8 uses tier III only when level-qualified; midpoint replaces just weapon
		# and favored ring while upper band uses every T3 slot. This is not a
		# measured acquisition history or pre-clear Farm mode.
		var set_id := _gear_set(area, level, gear_variant)
		var weapon := V101W2TrialWeaponDefinitions.schema2_template_id(family)
		if set_id in [&"rust_t3", &"abbey_rust_t3_offense"]:
			weapon = V101RustEquipmentContent.template_id(family, false, 3)
		elif set_id == &"abbey":
			weapon = V101AbbeyEquipmentContent.template_id(family)
		elif set_id != &"t1":
			weapon = V101CinderEquipmentContent.template_id(family)
		var ids: Array[StringName] = [weapon]
		for slot: StringName in V101W2WearableContent.SLOTS:
			var item_id := V101W2WearableContent.template_id(slot)
			if set_id in [&"cinder", &"cinder_abbey_defense"] or (set_id == &"t1_cinder_mixed" and slot in [&"chest", &"pants", &"boots"]):
				item_id = V101CinderEquipmentContent.template_id(slot, true)
			if set_id in [&"abbey", &"abbey_rust_t3_offense"] or (set_id == &"cinder_abbey_defense" and slot in V101AbbeyEquipmentContent.FAVORED_SLOTS):
				item_id = V101AbbeyEquipmentContent.template_id(slot, true)
			if set_id == &"rust_t3" or (set_id == &"abbey_rust_t3_offense" and slot == &"ring"):
				item_id = V101RustEquipmentContent.template_id(slot, true, 3)
			ids.append(item_id)
		for template: StringName in ids:
			assert_true(catalog.has(template), "Compiled gear template must exist: " + String(template))
			if not catalog.has(template):
				return null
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


func _capstone(profession: StringName) -> SkillNodeDef:
	for node: SkillNodeDef in V101SkillCatalog.for_class(profession):
		if V101SkillCombatCatalog.is_live_capstone(node):
			return node
	fail_test("A capstone rematch requires a live capstone in " + String(profession))
	return null
