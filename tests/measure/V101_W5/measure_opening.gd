extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"
## Diagnostic only. One real Rank I skill per run, at its first rank, in Area 03.
## Prerequisite ranks are learned but unslotted. Run from a disposable bootstrap project.

const CHOICES := {
	"warrior": ["warrior_rending_slash", "warrior_earthsplitter"],
	"brawler": ["brawler_rising_dragon", "brawler_rend"],
	"wizard": ["wizard_arcane_barrage", "wizard_fireball", "wizard_glyph_of_binding",
		"wizard_arcane_nova", "wizard_frost_nova", "wizard_tome_storm"],
	"archer": ["archer_volley", "archer_heavy_bolt", "archer_piercing_shot", "archer_rain_of_arrows", "archer_trap"],
	"assassin": ["assassin_crescent_flurry", "assassin_fan_of_knives", "assassin_death_lotus"]
}


func test_area_03_opening() -> void:
	if not _guard():
		return
	var job := OS.get_environment("W5_JOB")
	var level := int(OS.get_environment("W5_LEVEL"))
	var id := OS.get_environment("W5_SKILL")
	var run_seed := int(OS.get_environment("W5_SEED"))
	assert_true(CHOICES.has(job) and id in CHOICES[job])
	if not CHOICES.has(job) or id not in CHOICES[job]:
		return
	var node := V101SkillCatalog.find(id)
	assert_gte(level, node.min_character_level)
	var learned := {id: 1}
	if node.min_branch_sp > 0:
		for first: SkillNodeDef in V101SkillCatalog.for_class(job):
			if first.branch_id == node.branch_id and first.min_character_level == 31:
				learned[String(first.skill_id)] = 5
	var game := _edit(_promote(job), func(row: Dictionary) -> void:
		row["run_seed"] = run_seed
		row["level"] = level
		row["exp"] = 0
		row["earned_attribute_points"] = AttributeAllocation.earned_for(level, AttributeAllocation.RANK_1)
		row["unspent_attribute_points"] = row["earned_attribute_points"]
		row["learned_skills"] = learned
		row["skill_loadout"] = [id]
		row["skill_points"] = level - 30 - SkillPointLedger.spent_for(V101SkillCatalog.for_class(job), learned))
	game.async_boundary_checkpoint = false
	assert_true(game.select_area(&"area_03").accepted, game.last_message)
	if not _start(game):
		return
	var casts := {}
	var hits := {}
	var damage := 0
	var ticks := 0
	for n in 2400:
		var result := game.step()
		if result == null:
			break
		ticks += 1
		for event: SimEvent in result.events:
			if event.action_def_id != StringName(id) or not event.actor.equals(game.director.player):
				continue
			if event.type == SimEvent.ACTION_STARTED:
				casts[event.action_sequence] = true
			elif event.type == SimEvent.ATTACK_HIT and not event.mastery_secondary:
				hits[event.action_sequence] = true
				damage += event.applied_damage
	print("W5|%s|%d|%d|%s|%d|%d|%d|%d|%d" % [job, level, run_seed, id, ticks, casts.size(),
		hits.size(), damage, node.resource_cost])
