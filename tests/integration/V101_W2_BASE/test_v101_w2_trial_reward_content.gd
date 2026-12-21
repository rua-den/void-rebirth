extends GutTest
## Content decoding and deterministic selector checks; no app boot or disk I/O.

const Content = preload("res://game/content/definitions/v101_w2_trial_reward_content.gd")
const Rewards = preload("res://game/domain/rewards/loot/v101_w2_equipment_rewards.gd")
const HERO: StringName = &"char_1"
const FAMILIES: Array[StringName] = [&"sword", &"slingshot", &"wand", &"gloves", &"dagger"]
const QUALITIES: Array[StringName] = [&"bronze", &"silver", &"gold"]
const ATTACK := {&"bronze": [20, 22], &"silver": [23, 25], &"gold": [26, 28]}
const DEFENSE := {
	&"guard": [StatRegistry.PHYSICAL_DEF, 1, 2],
	&"ward": [StatRegistry.MAGIC_DEF, 1, 2],
	&"stamina": [StatRegistry.MAX_HP, 2, 4],
}


func _bind(diag: ValidationResult) -> V101W2PlaytestPolicy:
	var rows: Array[V101W2PlaytestPolicy.StarterRow] = []
	for starter: Content.Starter in Content.compile(diag):
		rows.append(V101W2PlaytestPolicy.StarterRow.create(starter.template, [starter.roll]))
	return V101W2PlaytestPolicy.create(rows, diag)


func _profile() -> Dictionary:
	var profile := V101ProfileSaveCodec.new_profile()
	profile["characters"][String(HERO)] = V101ProfileSaveCodec.new_character(String(HERO), 101)
	profile["next_character_counter"] = 2
	profile["last_character_id"] = String(HERO)
	return profile


func _item_fields(profile: Dictionary, items: V101ProfileItems, diag: ValidationResult) -> Dictionary:
	var encoded := profile.duplicate(true)
	encoded.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	encoded["characters"][String(HERO)].merge(V101ItemWireCodec.encode_location(items, HERO), true)
	return encoded


func _attack_stat(family: StringName) -> StringName:
	return StatRegistry.MAGIC_ATK if family == &"wand" else StatRegistry.PHYSICAL_ATK


func test_owner_packet_has_five_equal_families_and_exact_bounded_authoring() -> void:
	var diag := ValidationResult.new()
	var rows := Content.compile(diag)
	var weights := Content.family_weights()
	assert_eq(rows.size(), FAMILIES.size(), diag.summary())
	assert_eq(weights.size(), FAMILIES.size())
	if rows.size() != FAMILIES.size() or weights.size() != FAMILIES.size():
		return
	for index: int in FAMILIES.size():
		var family: StringName = FAMILIES[index]
		var template: V101ItemTemplate = rows[index].template
		assert_eq(weights[index].family_id, family)
		assert_eq(weights[index].weight, 1)
		assert_eq(template.weapon_family_id, family)
		assert_eq(template.template_id, StringName("w2_trial_v2_%s" % family))
		assert_eq(template.roll_schema_version, 2)
		assert_eq(template.slot_id, &"weapon")
		assert_eq(template.tier, 1)
		assert_eq(template.min_class_rank, &"base")
		assert_eq(template.min_character_level, 1)
		assert_eq(template.allowed_quality_ids, QUALITIES)
		assert_eq(template.main_roll_rules.size(), 3)
		assert_eq(template.affix_rules.size(), 6)
		assert_eq(rows[index].roll.stat_id, _attack_stat(family))
		assert_eq(rows[index].roll.kind, StatRegistry.FLAT)
		assert_eq(rows[index].roll.value, 20)
		for rule: ItemRollRule in template.main_roll_rules:
			assert_eq([rule.minimum, rule.maximum], ATTACK[rule.quality_id])
			assert_eq(rule.stat_id, _attack_stat(family))
			assert_eq(rule.kind, StatRegistry.FLAT)
			assert_eq(rule.affix_id, &"")
		for rule: ItemRollRule in template.affix_rules:
			assert_has([&"silver", &"gold"], rule.quality_id)
			assert_eq([rule.stat_id, rule.minimum, rule.maximum], DEFENSE[rule.affix_id])
			assert_eq(rule.kind, StatRegistry.FLAT)
		for quality: StringName in QUALITIES:
			assert_eq(template.required_affix_count(quality), QUALITIES.find(quality))
		assert_true(template.validate().is_valid())
	var fresh: Array[Content.Starter] = Content.compile(diag)
	rows[0].template.main_roll_rules[0].maximum = 999
	rows[0].roll.value = 999
	weights[0].weight = 99
	assert_eq(fresh[0].template.main_roll_rules[0].maximum, 22)
	assert_eq(fresh[0].roll.value, 20)
	assert_eq(Content.family_weights()[0].weight, 1)
	assert_true(Content.compile(null).is_empty())


func test_canonical_starter_wire_values_match_the_mechanics_fixture_and_accept_reward_rolls() -> void:
	var diag := ValidationResult.new()
	var old := V101W2PlaytestPolicy.create_owner_kit(diag)
	var trial := _bind(diag)
	assert_not_null(old, diag.summary())
	assert_not_null(trial, diag.summary())
	if old == null or trial == null:
		return
	var old_catalog := old.catalog(diag)
	var catalog := trial.catalog(diag)
	var profile := _profile()
	var old_starters := old.stage_new_starters(V101ItemWireCodec.decode(profile, old_catalog, diag), HERO, diag)
	var new_starters := trial.stage_new_starters(V101ItemWireCodec.decode(profile, catalog, diag), HERO, diag)
	assert_not_null(old_starters, diag.summary())
	assert_not_null(new_starters, diag.summary())
	if old_starters == null or new_starters == null:
		return
	var original := _item_fields(profile, old_starters, diag)
	# Compare canonical item data only. Directory and profile-lane policy are
	# outside this codec fixture; these matching rows do not authorize a move.
	assert_eq(_item_fields(profile, new_starters, diag), original, "All five starter wire rows and ownership stay exact.")
	var restored := V101ItemWireCodec.decode(original, catalog, diag)
	assert_not_null(restored, diag.summary())
	if restored == null:
		return
	assert_eq(_item_fields(original, restored, diag), original)
	var policy := Rewards.create_policy(Content.family_weights(), catalog, diag)
	assert_not_null(policy, diag.summary())
	assert_not_null(V101ConquestRewards.create_w2_equipment_pilot(catalog, Content.family_weights(), diag))
	if policy == null:
		return
	var claim := RewardEntitlementKey.create(HERO, 1, &"w30c0boss")
	var offer := policy.roll(Rewards.BOSS, 99, claim, true)
	assert_true(offer.dropped())
	assert_eq(offer.quality_id, Rewards.GOLD)
	assert_eq(offer.family_id, &"wand")
	assert_false(offer.first_ordinary)
	assert_eq(offer.main[0].stat_id, StatRegistry.MAGIC_ATK)
	assert_eq(offer.main[0].value, 28)
	assert_eq(_values(offer.affixes), [[&"stamina", StatRegistry.MAX_HP, 3], [&"ward", StatRegistry.MAGIC_DEF, 2]])
	var staged := restored.stage_admit(HERO, offer.template_id, offer.quality_id, offer.main, offer.affixes, diag)
	assert_not_null(staged, diag.summary())
	if staged == null:
		return
	var mixed := _item_fields(original, staged, diag)
	var reopened := V101ItemWireCodec.decode(mixed, catalog, diag)
	assert_not_null(reopened, diag.summary())
	if reopened != null:
		assert_eq(_item_fields(mixed, reopened, diag), mixed)
		assert_eq(reopened.next_item_counter(), 7)
		assert_eq(reopened.inventory(HERO)[-1], &"item_6")
	for key: String in original["item_instances"]:
		assert_eq(mixed["item_instances"][key], original["item_instances"][key])
	var old_diag := ValidationResult.new()
	assert_null(V101ItemWireCodec.decode(mixed, old_catalog, old_diag),
		"The old narrow catalog cannot read earned Gold; no shared save namespace rollback is implied.")
	assert_false(old_diag.is_valid())
	assert_true(diag.is_valid(), diag.summary())


func test_reward_catalog_rejects_known_schema1_only_template_ids() -> void:
	var diag := ValidationResult.new()
	var trial := _bind(diag)
	assert_not_null(trial, diag.summary())
	if trial == null:
		return
	var catalog := trial.catalog(diag)
	var profile := _profile()
	var starter_items := trial.stage_new_starters(V101ItemWireCodec.decode(profile, catalog, diag), HERO, diag)
	assert_not_null(starter_items, diag.summary())
	if starter_items == null:
		return
	var starter_wire := _item_fields(profile, starter_items, diag)
	for old_id: String in ["w1_starter_sword", "w1_starter_wand", "w2_trial_slingshot",
			"w2_trial_gloves", "w2_trial_dagger"]:
		assert_false(catalog.has(StringName(old_id)))
		var wire := starter_wire.duplicate(true)
		wire["item_instances"]["item_1"]["template_id"] = old_id
		wire["item_instances"]["item_1"]["roll_schema_version"] = 1
		var rejected := ValidationResult.new()
		assert_null(V101ItemWireCodec.decode(wire, catalog, rejected), old_id)
		assert_true(rejected.has_code(V101ItemWireCodec.CODE_MISSING_TEMPLATE), rejected.summary())


func _values(rolls: Array[ItemRolledValue]) -> Array:
	var out: Array = []
	for roll: ItemRolledValue in rolls:
		out.append([roll.affix_id, roll.stat_id, roll.value])
	return out


func test_bounded_seeded_rolls_cover_every_family_quality_and_never_award_ordinary_gold() -> void:
	var diag := ValidationResult.new()
	var kit := _bind(diag)
	assert_not_null(kit, diag.summary())
	if kit == null:
		return
	var policy := Rewards.create_policy(Content.family_weights(), kit.catalog(diag), diag)
	assert_not_null(policy, diag.summary())
	if policy == null:
		return
	var seen: Dictionary = {}
	for group: StringName in [Rewards.SMALL, Rewards.MEDIUM, Rewards.LARGE, Rewards.BOSS]:
		var spawn: StringName = &"w30c0boss" if group == Rewards.BOSS else &"w1c0s0"
		var claim := RewardEntitlementKey.create(HERO, 1, spawn)
		for run_seed: int in range(1, 513):
			var offer := policy.roll(group, run_seed, claim, false)
			assert_eq(offer.error, &"")
			if not offer.dropped():
				assert_ne(group, Rewards.BOSS)
				continue
			assert_eq(offer.family_id, FAMILIES[offer.family_ticket - 1])
			assert_eq(offer.template_id, StringName("w2_trial_v2_%s" % offer.family_id))
			assert_has(QUALITIES, offer.quality_id)
			assert_true(group == Rewards.BOSS or offer.quality_id != Rewards.GOLD)
			assert_true(group != Rewards.SMALL or offer.quality_id == Rewards.BRONZE)
			assert_eq(offer.main.size(), 1)
			assert_eq(offer.main[0].stat_id, _attack_stat(offer.family_id))
			var main_range: Array = ATTACK[offer.quality_id]
			assert_between(offer.main[0].value, main_range[0], main_range[1])
			assert_eq(offer.affixes.size(), QUALITIES.find(offer.quality_id))
			var picked: Array[StringName] = []
			for roll: ItemRolledValue in offer.affixes:
				assert_false(picked.has(roll.affix_id))
				picked.append(roll.affix_id)
				var rule: Array = DEFENSE[roll.affix_id]
				assert_eq(roll.stat_id, rule[0])
				assert_between(roll.value, rule[1], rule[2])
			seen[[offer.family_id, offer.quality_id]] = true
	assert_eq(seen.size(), 15)
	var first := policy.roll(Rewards.SMALL, 2, RewardEntitlementKey.create(HERO, 1, &"w1c0s0"), true)
	assert_true(first.first_ordinary)
	assert_eq([first.family_id, first.quality_id, first.gate_ticket, first.quality_ticket],
		[&"wand", &"bronze", 0, 0])
	assert_eq(_values(first.main), [[&"", StatRegistry.MAGIC_ATK, 21]])
	assert_true(first.affixes.is_empty())


func test_approved_xp_values_are_existing_fixture_values_not_a_new_curve() -> void:
	var table := ExpFixtureData.w1_table()
	assert_true(table.validate().is_valid())
	assert_eq(table.max_level, 30)
	var diag := ValidationResult.new()
	for wave: int in [1, 15, 30]:
		assert_eq(LevelingService.exp_for_kill(table, &"grunt", wave, diag), 100)
		assert_eq(LevelingService.exp_for_kill(table, &"swarmer", wave, diag), 100)
		assert_eq(LevelingService.exp_for_kill(table, &"brute", wave, diag), 150)
		assert_eq(LevelingService.exp_for_kill(table, &"hollow_warden", wave, diag), 400)
	assert_true(diag.is_valid(), diag.summary())
