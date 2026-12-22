extends GutTest
## W2_WEARABLE_VERTICAL_SLICE: authored Tier I templates and the opt-in mixed
## slot policy. Pure domain checks; no app boot or disk I/O.

const Content = preload("res://game/content/definitions/v101_w2_wearable_content.gd")
const E = preload("res://game/domain/rewards/loot/v101_w2_equipment_rewards.gd")
const SLOTS: Array[StringName] = [&"helmet", &"chest", &"pants", &"gloves", &"boots", &"necklace", &"ring"]
const Q: Array[StringName] = [&"bronze", &"silver", &"gold"]
const GROUPS: Array[StringName] = [&"small", &"medium", &"large", &"boss"]
const HP := StatRegistry.MAX_HP
const PDEF := StatRegistry.PHYSICAL_DEF
const MDEF := StatRegistry.MAGIC_DEF
const PATK := StatRegistry.PHYSICAL_ATK
const MATK := StatRegistry.MAGIC_ATK
## Independent oracle from SKILLS_AND_WEAPONS 1.1: stat -> [bronze, silver, gold] ranges.
const RANGES := {
	&"helmet": {PDEF: [[2, 3], [3, 4], [4, 5]], MDEF: [[2, 3], [3, 4], [4, 5]]},
	&"chest": {HP: [[20, 24], [25, 29], [30, 34]], PDEF: [[3, 4], [4, 5], [5, 6]]},
	&"pants": {PDEF: [[2, 3], [3, 4], [4, 5]], HP: [[10, 12], [13, 15], [16, 18]]},
	&"gloves": {PDEF: [[2, 3], [3, 4], [4, 5]], MDEF: [[1, 2], [2, 3], [3, 4]]},
	&"boots": {PDEF: [[2, 3], [3, 4], [4, 5]], MDEF: [[1, 2], [2, 3], [3, 4]]},
	&"necklace": {HP: [[12, 15], [16, 19], [20, 23]], MDEF: [[3, 4], [4, 5], [5, 6]]},
	&"ring": {PATK: [[3, 4], [4, 5], [5, 6]], MATK: [[3, 4], [4, 5], [5, 6]]},
}
const DEFENSE := {&"guard": [PDEF, 1, 2], &"ward": [MDEF, 1, 2], &"stamina": [HP, 2, 4]}
const RING := {&"stamina": [HP, 2, 4], &"might": [PATK, 1, 3], &"sorcery": [MATK, 1, 3]}
const WEIGHTS := {&"weapon": 30, &"helmet": 10, &"chest": 12, &"pants": 10, &"gloves": 10,
	&"boots": 10, &"necklace": 9, &"ring": 9}


func _catalog(diag: ValidationResult) -> Dictionary:
	return V101W2PlaytestPolicy.create_reward_kit(diag).catalog(diag)


func _policy(mixed: bool) -> E.Policy:
	var diag := ValidationResult.new()
	var slots: Array[E.SlotWeight] = []
	if mixed:
		slots = Content.slot_weights()
	var policy := E.create_policy(V101W2TrialRewardContent.family_weights(), _catalog(diag), diag, slots)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(policy)
	return policy


func _key(spawn: String = "w1c0s0", attempt: int = 1) -> RewardEntitlementKey:
	return RewardEntitlementKey.create(&"char_1", attempt, StringName(spawn))


func _rows(rows: Array[ItemRolledValue]) -> Array:
	return rows.map(func(r: ItemRolledValue) -> Array: return [r.affix_id, r.stat_id, r.kind, r.value])


func _full_offer(o: E.Offer) -> Array:
	return [o.error, o.slot_id, o.family_id, o.template_id, o.quality_id, o.first_ordinary,
		o.gate_ticket, o.quality_ticket, o.family_ticket, o.slot_ticket, _rows(o.main), _rows(o.affixes)]


func test_seven_templates_have_exact_identity_ranges_and_affix_pools() -> void:
	var diag := ValidationResult.new()
	var rows := Content.compile(diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(rows.size(), 7)
	for index: int in rows.size():
		var t := rows[index]
		var slot: StringName = SLOTS[index]
		assert_eq(t.template_id, StringName("w2_wear_t1_%s" % slot))
		assert_eq([t.category, t.slot_id, t.weapon_family_id], [&"equipment", slot, &""])
		assert_eq([t.tier, t.min_character_level, t.min_class_rank, t.roll_schema_version], [1, 1, &"base", 2])
		assert_eq(t.class_eligibility, V101ItemTemplate.CLASSES)
		assert_eq(t.allowed_quality_ids, Q)
		assert_eq(t.main_roll_rules.size(), 6, "Both mains of a slot exist at every quality.")
		var pool: Dictionary = RING if slot == &"ring" else DEFENSE
		assert_eq(t.affix_rules.size(), pool.size() * 2)
		for q: int in Q.size():
			var stats: Array = []
			for rule: ItemRollRule in t.main_roll_rules:
				if rule.quality_id != Q[q]:
					continue
				stats.append(rule.stat_id)
				assert_eq([rule.minimum, rule.maximum], RANGES[slot][rule.stat_id][q], "%s %s" % [slot, Q[q]])
				assert_eq([rule.kind, rule.affix_id], [StatRegistry.FLAT, &""])
			assert_eq(stats, RANGES[slot].keys())
			assert_eq(t.required_affix_count(Q[q]), q)
		for rule: ItemRollRule in t.affix_rules:
			assert_ne(rule.quality_id, &"bronze")
			assert_eq([rule.stat_id, rule.minimum, rule.maximum], pool[rule.affix_id])
			assert_eq(rule.kind, StatRegistry.FLAT)
	var total := 0
	for row: E.SlotWeight in Content.slot_weights():
		assert_eq(row.weight, WEIGHTS[row.slot_id])
		total += row.weight
	assert_eq([Content.slot_weights().size(), total], [8, 100])


func test_mixed_policy_keeps_weapon_tickets_and_values_bit_identical() -> void:
	var old := _policy(false)
	var mixed := _policy(true)
	var weapons := 0
	var wearables := 0
	for n: int in 1500:
		for group: StringName in GROUPS:
			for first: bool in [false, true]:
				var a := old.roll(group, n, _key(), first)
				var b := mixed.roll(group, n, _key(), first)
				assert_eq(b.error, &"")
				if [a.gate_ticket, a.quality_ticket, a.quality_id, a.dropped(), a.first_ordinary] \
						!= [b.gate_ticket, b.quality_ticket, b.quality_id, b.dropped(), b.first_ordinary]:
					fail_test("Gate/quality/drop changed for %s %d" % [group, n])
					return
				if not a.dropped():
					continue
				assert_eq(a.slot_id, &"weapon")
				if b.slot_id == &"weapon":
					weapons += 1
					if [a.family_id, a.family_ticket, a.template_id, _rows(a.main), _rows(a.affixes)] \
							!= [b.family_id, b.family_ticket, b.template_id, _rows(b.main), _rows(b.affixes)]:
						fail_test("Weapon offer changed for %s %d" % [group, n])
						return
				else:
					wearables += 1
	assert_gt(weapons, 500)
	assert_gt(wearables, 1000)


func test_twenty_thousand_offers_follow_slot_weights_qualities_and_ranges() -> void:
	var mixed := _policy(true)
	var counts: Dictionary = {}
	var total := 0
	var bad: Array = []
	var seen_two: Dictionary = {}
	for n: int in 20000:
		var o := mixed.roll(&"boss", n, _key("w30c0boss"), false)
		if not o.dropped():
			bad.append(["no drop", n])
			continue
		total += 1
		counts[o.slot_id] = int(counts.get(o.slot_id, 0)) + 1
		if o.affixes.size() != Q.find(o.quality_id):
			bad.append(["affix count", n])
		if o.slot_id == &"weapon":
			continue
		if o.template_id != Content.template_id(o.slot_id) or o.family_id != &"" or o.family_ticket != 0:
			bad.append(["identity", n])
		var q := Q.find(o.quality_id)
		var stats: Array = []
		for row: ItemRolledValue in o.main:
			stats.append(row.stat_id)
			var bounds: Array = RANGES[o.slot_id][row.stat_id][q]
			if row.value < bounds[0] or row.value > bounds[1]:
				bad.append(["main range", n])
		if stats != RANGES[o.slot_id].keys():
			bad.append(["both mains", n])
		var pool: Dictionary = RING if o.slot_id == &"ring" else DEFENSE
		var ids: Array = []
		for row: ItemRolledValue in o.affixes:
			if not pool.has(row.affix_id) or ids.has(row.affix_id) or row.stat_id != pool[row.affix_id][0] \
					or row.value < pool[row.affix_id][1] or row.value > pool[row.affix_id][2]:
				bad.append(["affix", n, o.slot_id, row.affix_id])
			ids.append(row.affix_id)
		if ids.size() == 2:
			seen_two[o.slot_id] = true
	assert_eq(bad.slice(0, 5), [], "Every offer is inside its authored contract.")
	assert_eq(total, 20000)
	for slot: StringName in WEIGHTS:
		assert_almost_eq(100.0 * int(counts.get(slot, 0)) / total, float(WEIGHTS[slot]), 1.2, String(slot))
	assert_eq(seen_two.size(), 7)


func test_first_ordinary_is_bronze_weapon_gold_is_boss_only_and_rolls_are_deterministic() -> void:
	var mixed := _policy(true)
	var again := _policy(true)
	var golds := 0
	for n: int in 600:
		for group: StringName in GROUPS:
			var offer := mixed.roll(group, n, _key(), false)
			assert_eq(_full_offer(again.roll(group, n, _key(), false)), _full_offer(offer))
			if offer.quality_id == &"gold":
				golds += 1
				assert_eq(group, &"boss")
			if group != &"boss":
				var first := mixed.roll(group, n, _key(), true)
				if first.slot_id != &"weapon" or first.quality_id != &"bronze" or not first.first_ordinary \
						or first.slot_ticket != 0 or first.family_id == &"":
					fail_test("First ordinary must stay a Bronze weapon (%s %d)." % [group, n])
					return
	assert_gt(golds, 0)


func test_weapon_only_policy_never_offers_a_wearable() -> void:
	var old := _policy(false)
	assert_false(old.is_mixed())
	for n: int in 500:
		var o := old.roll(&"boss", n, _key("w30c0boss"), false)
		assert_eq([o.slot_id, o.slot_ticket], [&"weapon", 0])
		assert_true(V101ItemTemplate.TRIAL_FAMILIES.has(o.family_id))


func test_malformed_wearable_templates_and_slot_tables_are_rejected() -> void:
	var diag := ValidationResult.new()
	var catalog := _catalog(diag)
	var id := &"w2_wear_t1_helmet"
	for mutation: String in ["missing", "non_template", "slot", "family", "tier", "level", "rank", "schema",
			"classes", "quality_missing", "rules_missing", "identity"]:
		var altered := catalog.duplicate()
		var bad: V101ItemTemplate = (catalog[id] as V101ItemTemplate).duplicate_template()
		match mutation:
			"missing": altered.erase(id)
			"non_template": altered[id] = {}
			"slot": bad.slot_id = &"chest"
			"family": bad.weapon_family_id = &"sword"
			"tier": bad.tier = 2
			"level": bad.min_character_level = 2
			"rank": bad.min_class_rank = &"rank_1"
			"schema": bad.roll_schema_version = 1
			"classes": bad.class_eligibility = [&"base"]
			"quality_missing": bad.allowed_quality_ids.pop_back()
			"rules_missing": bad.main_roll_rules.clear()
			"identity": bad.template_id = &"w2_wear_t1_chest"
		if mutation not in ["missing", "non_template"]:
			altered[id] = bad
		var issues := ValidationResult.new()
		assert_null(E.create_policy(V101W2TrialRewardContent.family_weights(), altered, issues,
			Content.slot_weights()), mutation)
		assert_false(issues.is_valid(), mutation)
	for mutation: String in ["no_weapon", "missing_slot", "duplicate", "zero", "unknown", "null"]:
		var slots: Array[E.SlotWeight] = Content.slot_weights()
		match mutation:
			"no_weapon": slots.remove_at(0)
			"missing_slot": slots.pop_back()
			"duplicate": slots[7] = E.SlotWeight.create(&"helmet", 9)
			"zero": slots[3].weight = 0
			"unknown": slots[2] = E.SlotWeight.create(&"cape", 9)
			"null": slots[2] = null
		var issues := ValidationResult.new()
		assert_null(E.create_policy(V101W2TrialRewardContent.family_weights(), catalog, issues, slots), mutation)
		assert_true(issues.has_code(E.CODE_POLICY), mutation)
