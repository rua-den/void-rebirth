extends GutTest
## Pure projection from the menu read model to skill-tree preview nodes.

const Model = preload("res://game/presentation/screens/skill_tree/skill_tree_model.gd")
const Rules = preload("res://game/domain/progression/mastery/v101_weapon_mastery_rules.gd")


func _read(level: int = 12, family: String = "sword", extra: Dictionary = {}) -> Dictionary:
	var model := {"level": level, "class_id": "base", "rank_id": "base", "weapon_family": family}
	model.merge(extra, true)
	return model


func _profession(projection: Dictionary, id: StringName) -> Dictionary:
	for row: Dictionary in projection["professions"]:
		if row["id"] == id:
			return row
	return {}


func _node(row: Dictionary, id: StringName) -> Dictionary:
	for node: Dictionary in row["nodes"]:
		if node["id"] == id:
			return node
	return {}


func test_five_professions_use_code_ids_and_family_pairing() -> void:
	var projection := Model.project(_read())
	var ids: Array = []
	for row: Dictionary in projection["professions"]:
		ids.append(row["id"])
		assert_eq(V101ItemTemplate.FAMILY_CLASSES[row["family"]], row["id"], "pairing for %s" % row["id"])
		assert_true(V101ItemTemplate.TRIAL_FAMILIES.has(row["family"]))
	assert_eq(ids, [&"warrior", &"archer", &"wizard", &"brawler", &"assassin"])
	assert_eq(ids.size(), V101ItemTemplate.CLASSES.size() - 1, "every non-base class")


func test_tree_shape_two_actives_and_mastery_milestones_from_rules() -> void:
	var row := _profession(Model.project(_read()), &"warrior")
	var kinds: Dictionary = {}
	for node: Dictionary in row["nodes"]:
		kinds[node["kind"]] = int(kinds.get(node["kind"], 0)) + 1
	assert_eq(kinds[&"active"], 2, "SKILL_HANDOFF: two class-active slots")
	assert_eq(kinds[&"passive"], 2)
	assert_eq(kinds[&"mastery"], 2)
	assert_eq(_node(row, &"mastery_atk")["number"], str(Rules.ATTACK_MILESTONE_LEVEL))
	assert_eq(_node(row, &"mastery_splash")["number"], str(Rules.SPLASH_MILESTONE_LEVEL))
	assert_true(String(_node(row, &"mastery_atk")["tip"]).contains("10%"))
	for edge: Array in row["edges"]:
		assert_false(_node(row, edge[0]).is_empty(), "edge start exists")
		assert_false(_node(row, edge[1]).is_empty(), "edge end exists")


func test_locked_nodes_show_gate_and_no_numbers() -> void:
	var digits := RegEx.create_from_string("[0-9]")
	for row: Dictionary in Model.project(_read())["professions"]:
		for node: Dictionary in row["nodes"]:
			if node["state"] != Model.State.LOCKED:
				continue
			assert_eq(node["number"], "", "no value on a locked node")
			assert_eq(node["sub"], Model.LOCK_LABEL)
			assert_true(String(node["tip"]).contains(Model.GATE_TEXT))
			assert_null(digits.search(String(node["title"])))
			var skill := V101SkillCatalog.find(node.skill_id)
			assert_not_null(skill)
			assert_string_contains(node.tip, "Lv %d" % skill.min_character_level)


func test_gate_flags_from_read_model() -> void:
	var low: Dictionary = Model.project(_read(12))["gate"]
	assert_false(low["level_met"])
	assert_false(low["met"])
	assert_eq(low["foundation"], &"unknown")
	var level_only: Dictionary = Model.project(_read(30))["gate"]
	assert_true(level_only["level_met"])
	assert_false(level_only["met"], "level alone is not the gate")
	var real := {"foundation_state": "durable_clear", "rank1_gate_met": true}
	assert_true(Model.project(_read(30, "sword", real))["gate"]["met"])
	assert_false(Model.project(_read(30, "sword", {"foundation_state": "durable_clear", "rank1_gate_met": false}))["gate"]["met"],
		"the real status can refuse (recovery_only, unverified primary)")
	assert_false(Model.project(_read(30, "sword", {"foundation_state": "pending_save", "rank1_gate_met": false}))["gate"]["met"])
	assert_eq(Model.project(_read(30, "sword", {"foundation_state": "pending_save"}))["gate"]["foundation"], &"pending")
	assert_eq(Model.project(_read(30, "sword", {"foundation_state": "not_cleared"}))["gate"]["foundation"], &"not_cleared")
	var promoted := Model.project({"level": 31, "class_id": "archer", "rank_id": "rank_1", "weapon_family": "slingshot"})
	assert_true(promoted["gate"]["met"])


func test_equipped_family_and_selected_profession() -> void:
	var projection := Model.project(_read(12, "wand"))
	assert_eq(projection["selected"], &"wizard")
	assert_true(_profession(projection, &"wizard")["equipped"])
	assert_false(_profession(projection, &"warrior")["equipped"])
	assert_eq(Model.project(_read(12, ""))["selected"], &"warrior", "no weapon falls back to the first")
	var rank_one := Model.project({"level": 40, "class_id": "assassin", "rank_id": "rank_1", "weapon_family": "dagger"})
	assert_eq(rank_one["selected"], &"assassin")
	assert_true(_profession(rank_one, &"assassin")["own_class"])


func test_mastery_progress_read_from_bank() -> void:
	var unknown := _profession(Model.project(_read()), &"warrior")
	assert_false(unknown["mastery"]["known"])
	assert_eq(_node(unknown, &"mastery_atk")["state"], Model.State.UNKNOWN)
	var level5_bank: int = Rules.threshold_x100(5)
	var projection := Model.project(_read(12, "sword", {"mastery_by_family": {"sword": level5_bank}}))
	var warrior := _profession(projection, &"warrior")
	assert_true(warrior["mastery"]["known"])
	assert_eq(warrior["mastery"]["level"], 5)
	assert_eq(_node(warrior, &"mastery_atk")["state"], Model.State.REACHED)
	assert_eq(_node(warrior, &"mastery_splash")["state"], Model.State.IN_PROGRESS)
	var other := _profession(projection, &"archer")
	assert_eq(other["mastery"]["level"], 0, "other families keep their own bank")


func test_projection_does_not_mutate_read_model() -> void:
	var model := _read(30, "gloves", {"foundation_state": "durable_clear", "rank1_gate_met": true,
		"mastery_by_family": {"gloves": 12345}, "inventory": [{"id": "x"}]})
	var before := model.duplicate(true)
	Model.project(model)
	assert_eq(model, before)
	var first := Model.project(model)
	first["professions"][0]["nodes"].clear()
	assert_eq(Model.project(model)["professions"][0]["nodes"].size(), 7, "fresh detached rows each call")


func test_attack_milestone_has_unique_art_for_each_family() -> void:
	var seen := {}
	for family: String in Model.Registry.FAMILIES:
		var projection := Model.project(_read(12, family))
		var row := _profession(projection, V101ItemTemplate.FAMILY_CLASSES[StringName(family)])
		var icon: String = _node(row, &"mastery_atk")["icon"]
		assert_eq(icon, "skill_%s_mastery" % family)
		assert_eq(Model.Registry.texture(icon).resource_path, "res://assets/ui/skills/%s.png" % icon)
		assert_eq(_node(row, &"mastery_splash")["icon"], "skill_%s_normal" % family)
		seen[icon] = true
	assert_eq(seen.size(), 15)


func test_each_preview_uses_four_distinct_catalog_skills() -> void:
	for row: Dictionary in Model.project(_read())["professions"]:
		var seen := {}
		for id: StringName in [&"active_0", &"active_1", &"passive_0", &"passive_1"]:
			var node := _node(row, id)
			assert_eq(V101SkillCatalog.find(node.skill_id).class_id, row.id)
			seen[node.skill_id] = true
		assert_eq(seen.size(), 4)


func test_equipped_rank_i_mastery_does_not_replace_default_family() -> void:
	for family: StringName in V101ItemTemplate.RANK_I_WEAPON_FAMILIES:
		var job: StringName = V101ItemTemplate.FAMILY_CLASSES[family]
		var row := _profession(Model.project(_read(60, String(family), {"class_id": job, "rank_id": "rank_1"})), job)
		assert_eq(row["family"], family)
		assert_true(row["equipped"])
		assert_true(_profession(Model.project(_read()), job)["family"] in V101ItemTemplate.TRIAL_FAMILIES)


func test_free_core_previews_show_real_effects_without_charging_points() -> void:
	var projection := Model.project(_read(21, "wand", {"foundation_state": "durable_clear"}))
	for row: Dictionary in projection["professions"]:
		var core := _node(row, &"passive_0")
		assert_eq(core["skill_id"], V101ClassCatalog.core_passive_id(row["id"]))
		var tip := String(core["tip"])
		assert_true(tip.begins_with("Free at Rank I\n+"), tip)
		assert_false(tip.contains("branch SP"))
		if row["id"] == &"wizard":
			assert_true(tip.contains("+5% Magic ATK"))
		if row["id"] == &"assassin":
			assert_true(tip.contains("+5% Agility"))
