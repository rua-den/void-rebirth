extends GutTest
## Authoring and transaction proof only: these are synthetic stat ranges and
## nonuniform fixture weights, never production pools or automatic opt-ins.

const E = preload("res://game/domain/rewards/loot/v101_w2_equipment_rewards.gd")
const Q: Array[StringName] = [&"bronze", &"silver", &"gold"]
const MAX_WALLET: int = SaveWireNumbers.MAX_SAFE_INTEGER
const DIRECTORY := "user://saves_v101/w2_equipment_foundation_test/"


func _fixture_catalog() -> Dictionary:
	var catalog := V101W1BattleContent.item_catalog()
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var main: Array[ItemRollRule] = []
		var affixes: Array[ItemRollRule] = []
		for i: int in Q.size():
			var quality: StringName = Q[i]
			var low := (1 + V101ItemTemplate.TRIAL_FAMILIES.find(family)) * 10 + i * 3
			main.append(ItemRollRule.create(quality, &"", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, low, low + 6))
			main.append(ItemRollRule.create(quality, &"", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, -6, -2))
			if i > 0:
				affixes.append(ItemRollRule.create(quality, &"focus", StatRegistry.MAGIC_ATK, StatRegistry.FLAT, 1, 4))
				affixes.append(ItemRollRule.create(quality, &"guard", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 5, 7))
				affixes.append(ItemRollRule.create(quality, &"stamina", StatRegistry.MAX_HP, StatRegistry.FLAT, 6, 10))
		var diag := ValidationResult.new()
		var definition := V101W2TrialWeaponDefinitions.compile_schema2_item(family, Q.duplicate(), main, affixes, diag)
		assert_true(diag.is_valid(), diag.summary())
		assert_not_null(definition)
		if definition != null:
			catalog[definition.template_id] = definition
	return catalog


func _weights() -> Array[E.FamilyWeight]:
	return [E.FamilyWeight.create(&"dagger", 37), E.FamilyWeight.create(&"wand", 11),
		E.FamilyWeight.create(&"sword", 2), E.FamilyWeight.create(&"slingshot", 23), E.FamilyWeight.create(&"gloves", 7)]


func _domain() -> E.Policy:
	var diag := ValidationResult.new()
	var policy := E.create_policy(_weights(), _fixture_catalog(), diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(policy)
	return policy


func _key(spawn: StringName = &"w1c0s0", attempt: int = 1, character: StringName = &"char_1") -> RewardEntitlementKey:
	return RewardEntitlementKey.create(character, attempt, spawn)


func _rng(seed: int = 102) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return rng


func _profile(seed: int = 71, marker: String = V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE) -> Dictionary:
	var profile := V101ProfileSaveCodec.new_profile()
	var hero := V101ProfileSaveCodec.new_character("char_1", seed)
	hero["attempt_counter"] = 1
	hero["first_loot_state"] = marker
	hero["mastery_by_family"] = {"sword": 15, "wand": 12}
	var other := V101ProfileSaveCodec.new_character("char_2", 916)
	other["wallet"] = {"gold": "13", "cogs": "17"}
	profile["characters"] = {"char_1": hero, "char_2": other}
	profile["last_character_id"] = "char_1"
	profile["next_character_counter"] = 3
	return profile


func _full(profile: Dictionary, catalog: Dictionary) -> Dictionary:
	var diag := ValidationResult.new()
	var items := V101ItemWireCodec.decode(profile, catalog, diag)
	if items == null:
		fail_test(diag.summary())
		return {}
	for index: int in V101ProfileItems.PACK_CAPACITY:
		items = items.stage_admit(&"char_1", &"w1_starter_sword", &"bronze",
			V101W1BattleContent.starter_main_rolls(&"sword"), V101W1BattleContent.starter_affix_rolls(), diag)
		if items == null:
			fail_test(diag.summary())
			return {}
	var full := profile.duplicate(true)
	full.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	full["characters"]["char_1"].merge(V101ItemWireCodec.encode_location(items, &"char_1"), true)
	assert_true(diag.is_valid(), diag.summary())
	return full


func _claim(id: int, enemy: String, spawn: String, wave: int = 30, owner: String = "char_1",
		attempt: int = 1) -> Dictionary:
	return {"actor_id": id, "character_id": owner, "attempt_id": attempt, "spawn_id": spawn,
		"profile_id": enemy, "scale_wave": wave, "origin_family": "sword"}


func _batch() -> Array[Dictionary]:
	return [_claim(2, "hollow_warden", "w30c0boss"), _claim(3, "grunt", "w30c0s0"),
		_claim(4, "swarmer", "w30c0s1"), _claim(5, "brute", "w30c0s2")]


func _stage(profile: Dictionary, catalog: Dictionary, claims: Array[Dictionary],
		rng: RandomNumberGenerator, diag: ValidationResult, mode: int = 2) -> Dictionary:
	var items := V101ItemWireCodec.decode(profile, catalog, diag)
	var pilot: V101ConquestRewards.Pilot
	match mode:
		0: pilot = V101ConquestRewards.create_representative_pilot(catalog, diag)
		1: pilot = V101ConquestRewards.create_w2_pilot(catalog, diag)
		_: pilot = V101ConquestRewards.create_w2_equipment_pilot(catalog, _weights(), diag)
	return V101ConquestRewards.stage(profile, items, claims, ExpFixtureData.w1_table(), pilot, rng, diag)


func _rolls(rows: Array[ItemRolledValue]) -> Array:
	return rows.map(func(row: ItemRolledValue) -> Array: return [row.affix_id, row.stat_id, row.kind, row.value])


func _offer_key(offer: E.Offer) -> Array:
	return [offer.template_id, offer.quality_id, _rolls(offer.main), _rolls(offer.affixes)]


func test_owner_chances_and_normalized_quality_ticket_boundaries() -> void:
	for group: StringName in [E.SMALL, E.MEDIUM, E.LARGE, E.BOSS]:
		var chance: int = {E.SMALL: 4500, E.MEDIUM: 3500, E.LARGE: 3500, E.BOSS: 10000}[group]
		assert_eq(E.drop_chance_bps(group), chance)
		assert_false(E.passes_gate(group, 0))
		assert_true(E.passes_gate(group, 1))
		assert_true(E.passes_gate(group, chance))
		assert_false(E.passes_gate(group, chance + 1))
		assert_eq(E.quality_for_ticket(group, 30), E.BRONZE)
		assert_eq(E.quality_for_ticket(group, 0), &"")
	assert_eq(E.quality_for_ticket(E.SMALL, 31), &"")
	for group: StringName in [E.MEDIUM, E.LARGE]:
		assert_eq(E.quality_for_ticket(group, 31), E.SILVER)
		assert_eq(E.quality_for_ticket(group, 45), E.SILVER)
		assert_eq(E.quality_for_ticket(group, 46), &"")
	assert_eq(E.quality_for_ticket(E.BOSS, 31), E.SILVER)
	assert_eq(E.quality_for_ticket(E.BOSS, 50), E.SILVER)
	assert_eq(E.quality_for_ticket(E.BOSS, 51), E.GOLD)
	assert_eq(E.quality_for_ticket(E.BOSS, 55), E.GOLD)
	assert_eq(E.quality_for_ticket(E.BOSS, 56), &"")
	assert_eq(E.group_for_enemy(&"grunt"), E.SMALL)
	assert_eq(E.group_for_enemy(&"swarmer"), E.SMALL)
	assert_eq(E.group_for_enemy(&"brute"), E.LARGE)
	assert_eq(E.group_for_enemy(&"hollow_warden"), E.BOSS)
	assert_eq(E.group_for_enemy(&"not_authored"), &"")


func test_exact_entropy_stream_endpoints_and_signed_rolls() -> void:
	var policy := _domain()
	if policy == null:
		return
	# Independent Python hashlib / little-endian 53-bit ticket oracle.
	for row: Array in [[E.SMALL, 3431, 4500, true], [E.SMALL, 2481, 4501, false],
			[E.MEDIUM, 14623, 3500, true], [E.LARGE, 7587, 3501, false]]:
		var offer := policy.roll(row[0], row[1], _key(), false)
		assert_eq(offer.error, &"")
		assert_eq(offer.gate_ticket, row[2])
		assert_eq(offer.dropped(), row[3])
		if not offer.dropped():
			assert_eq(offer.quality_ticket, 0)
			assert_eq(offer.family_ticket, 0)
	var gold := policy.roll(E.BOSS, 99, _key(&"w30c0boss"), true)
	assert_false(gold.first_ordinary)
	assert_eq(gold.gate_ticket, 9543)
	assert_eq(gold.quality_ticket, 51)
	assert_eq(gold.family_ticket, 23)
	assert_eq(_offer_key(gold), [&"w2_trial_v2_dagger", E.GOLD,
		[[&"", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 57], [&"", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, -2]],
		[[&"stamina", StatRegistry.MAX_HP, StatRegistry.FLAT, 8], [&"guard", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 7]]])
	var silver := policy.roll(E.BOSS, 77, _key(&"w30c0boss"), false)
	assert_eq(silver.quality_ticket, 31)
	assert_eq(_rolls(silver.affixes), [[&"guard", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 6]])
	assert_eq(silver.quality_id, E.SILVER)
	var ordinary := policy.roll(E.SMALL, 71, _key(&"w30c0s0"), true)
	assert_true(ordinary.first_ordinary)
	assert_eq(ordinary.gate_ticket, 0)
	assert_eq(ordinary.quality_ticket, 0)
	assert_eq(ordinary.family_ticket, 21)
	assert_eq(_rolls(ordinary.main)[0][-1], 56)
	assert_eq(ordinary.quality_id, E.BRONZE)
	assert_true(ordinary.affixes.is_empty())
	assert_eq(policy.roll(&"not_authored", 71, _key(), false).error, E.ERROR_UNKNOWN_GROUP)
	assert_eq(policy.roll(E.BOSS, -1, _key(), false).error, E.ERROR_INVALID_CLAIM)
	assert_eq(policy.roll(E.BOSS, 71, null, false).error, E.ERROR_INVALID_CLAIM)
	assert_eq(policy.roll(E.BOSS, 71, _key(&"un|safe"), false).error, E.ERROR_INVALID_CLAIM)


func test_detached_ordered_authored_pool_and_unique_affixes() -> void:
	var diag := ValidationResult.new()
	var catalog := _fixture_catalog()
	var weights := _weights()
	var policy := E.create_policy(weights, catalog, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(policy)
	if policy == null:
		return
	var known := policy.roll(E.BOSS, 24, _key(&"w30c0boss"), false)
	assert_eq(known.family_id, &"slingshot")
	assert_eq(known.quality_id, E.GOLD)
	assert_eq(_rolls(known.affixes), [
		[&"stamina", StatRegistry.MAX_HP, StatRegistry.FLAT, 10], [&"focus", StatRegistry.MAGIC_ATK, StatRegistry.FLAT, 4]])
	var minimal := _offer_key(known)
	weights[0].weight = 1
	weights.reverse()
	catalog[&"w2_trial_v2_slingshot"].main_roll_rules[4].maximum = 9000
	catalog[&"w2_trial_v2_slingshot"].affix_rules.clear()
	catalog.clear()
	known.main[0].value = 0
	known.affixes.clear()
	assert_eq(_offer_key(policy.roll(E.BOSS, 24, _key(&"w30c0boss"), false)), minimal)
	assert_ne(_offer_key(policy.roll(E.BOSS, 24, _key(&"w30c0boss", 2), false)), minimal)
	assert_ne(_offer_key(policy.roll(E.BOSS, 24, _key(&"w30c0boss", 1, &"char_2"), false)), minimal)
	var families: Dictionary = {}
	for n: int in 128:
		for group: StringName in [E.SMALL, E.MEDIUM, E.LARGE, E.BOSS]:
			var offer := policy.roll(group, n, _key(&"w30c0boss"), false)
			assert_eq(offer.error, &"")
			if not offer.dropped():
				continue
			families[offer.family_id] = true
			assert_eq(offer.affixes.size(), Q.find(offer.quality_id))
			assert_true(offer.quality_id != E.GOLD or group == E.BOSS)
			if offer.affixes.size() == 2:
				assert_ne(offer.affixes[0].affix_id, offer.affixes[1].affix_id)
	assert_eq(families.size(), 5)


func test_rejects_incomplete_untyped_or_wrong_schema_policy_before_binding() -> void:
	var catalog := _fixture_catalog()
	var bad_rows: Array = [[], [null], [E.FamilyWeight.create(&"sword", 0)], [E.FamilyWeight.create(&"bow", 1)],
		[E.FamilyWeight.create(&"sword", 1), E.FamilyWeight.create(&"sword", 2)],
		[E.FamilyWeight.create(&"sword", V101EquipmentQualityRoll.MAX_WEIGHT_TOTAL), E.FamilyWeight.create(&"wand", 1)]]
	for input: Array in bad_rows:
		var typed: Array[E.FamilyWeight] = []
		typed.assign(input)
		var diag := ValidationResult.new()
		assert_null(V101ConquestRewards.create_w2_equipment_pilot(catalog, typed, diag))
		assert_true(diag.has_code(E.CODE_POLICY), diag.summary())
	var id := &"w2_trial_v2_dagger"
	var original: V101ItemTemplate = catalog[id]
	for mutation: String in ["missing", "non_template", "schema1", "quality_missing", "rules_missing", "wrong_identity", "negative_rule"]:
		var altered := catalog.duplicate()
		var bad := original.duplicate_template()
		match mutation:
			"missing": altered.erase(id)
			"non_template": altered[id] = {"quality": "gold"}
			"schema1": bad.roll_schema_version = V101ItemTemplate.ROLL_SCHEMA_V1
			"quality_missing": bad.allowed_quality_ids.pop_back()
			"rules_missing": bad.affix_rules = bad.affix_rules.slice(0, 4)
			"wrong_identity": bad.template_id = &"w2_trial_v2_gloves"
			"negative_rule": bad.main_roll_rules[0].maximum = -1
		if mutation not in ["missing", "non_template"]:
			altered[id] = bad
		var diag := ValidationResult.new()
		assert_null(E.create_policy(_weights(), altered, diag), mutation)
		assert_false(diag.is_valid(), mutation)


func test_actual_reward_adapter_boss_then_ordinary_and_split_whole_replay_parity() -> void:
	var catalog := _fixture_catalog()
	var source := _profile()
	source["characters"]["char_1"]["wallet"] = {"gold": str(MAX_WALLET - 1), "cogs": "0"}
	var original := source.duplicate(true)
	var batch := _batch()
	var rng := _rng()
	var initial_rng := rng.state
	var diag := ValidationResult.new()
	var boss := _stage(source, catalog, [batch[0]], rng, diag)
	var whole := _stage(source, catalog, batch, rng, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(boss.is_empty() or whole.is_empty())
	if boss.is_empty() or whole.is_empty():
		return
	var rest := _stage(boss.profile, catalog, batch.slice(1), rng, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(rest.is_empty())
	if rest.is_empty():
		return
	assert_eq(boss.profile.characters.char_1.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE)
	assert_false(boss.events[0].loot_first_ordinary_offer)
	assert_eq(boss.events[0].wallet_credit, {"gold": 1, "cogs": 30, "capped_gold": 106, "capped_cogs": 0})
	assert_eq(whole.profile, rest.profile)
	assert_eq(whole.events.slice(1), rest.events)
	var first: Dictionary = rest.events[0]
	assert_true(first.loot_first_ordinary_offer)
	assert_eq(first.loot_quality_id, "bronze")
	assert_eq(first.loot_family_id, "dagger")
	assert_eq(first.loot_template_id, "w2_trial_v2_dagger")
	assert_eq(first.loot_status, LootDelivery.STATUS_ADMITTED)
	assert_eq(whole.profile.characters.char_1.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
	assert_eq(source, original)
	assert_eq(rest.profile.characters.char_1.mastery_by_family, source.characters.char_1.mastery_by_family)
	assert_eq(rest.profile.characters.char_2, source.characters.char_2)
	assert_eq(rest.rng_state, initial_rng)
	assert_eq(whole.rng_state, initial_rng)
	assert_eq(rng.state, initial_rng)
	assert_true(_stage(whole.profile, catalog, batch, rng, diag).is_empty())
	assert_true(diag.is_valid(), diag.summary())


func test_full_pack_consumes_offer_but_not_item_id_or_currency_and_retains_legacy_marker() -> void:
	var catalog := _fixture_catalog()
	var source := _profile()
	var full := _full(source, catalog)
	var rng := _rng()
	var diag := ValidationResult.new()
	var batch := _batch()
	var boss := _stage(full, catalog, [batch[0]], rng, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(boss.is_empty())
	if boss.is_empty():
		return
	assert_eq(boss.profile.characters.char_1.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE)
	var ordinary := _stage(boss.profile, catalog, [batch[1]], rng, diag)
	var room := _stage(source, catalog, [batch[0], batch[1]], rng, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(ordinary.is_empty() or room.is_empty())
	if ordinary.is_empty() or room.is_empty():
		return
	var lost: Dictionary = ordinary.events[0]
	assert_true(lost.loot_first_ordinary_offer)
	assert_eq(lost.loot_status, LootDelivery.STATUS_REJECTED)
	assert_eq(lost.loot_rejection_reason, "inventory_full")
	assert_eq(lost.loot_template_id, room.events[1].loot_template_id)
	assert_eq(lost.loot_quality_id, room.events[1].loot_quality_id)
	assert_eq(lost.wallet_credit, room.events[1].wallet_credit)
	assert_eq(lost.exp, room.events[1].exp)
	assert_false(lost.has("loot_item_instance_id"))
	assert_eq(ordinary.profile.item_instances, full.item_instances)
	assert_eq(ordinary.profile.next_item_counter, full.next_item_counter)
	assert_eq(ordinary.profile.shared_stash, full.shared_stash)
	assert_eq(ordinary.profile.characters.char_1.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
	assert_eq(ordinary.profile.characters.char_1.reward_claim_ids, room.profile.characters.char_1.reward_claim_ids)
	assert_true(_stage(ordinary.profile, catalog, [batch[1]], rng, diag).is_empty())
	for marker: String in [V101ProfileSaveCodec.FIRST_LOOT_CONSUMED, V101ProfileSaveCodec.FIRST_LOOT_LEGACY_UNKNOWN]:
		var already := _stage(_profile(71, marker), catalog, [batch[1]], rng, diag)
		assert_false(already.is_empty())
		if not already.is_empty():
			assert_eq(already.profile.characters.char_1.first_loot_state, marker)
			assert_eq(already.events[0].loot_status, LootDelivery.STATUS_NO_DROP)
			assert_false(already.events[0].loot_first_ordinary_offer)


func test_wallet_cap_or_invalid_currency_id_and_v1_rng_never_drive_equipment() -> void:
	var catalog := _fixture_catalog()
	var source := _profile(99)
	var capped := source.duplicate(true)
	capped["characters"]["char_1"]["wallet"] = {"gold": str(MAX_WALLET - 1), "cogs": str(MAX_WALLET)}
	var diag := ValidationResult.new()
	var boss := _batch()[0]
	var one := _stage(source, catalog, [boss], _rng(102), diag)
	var two := _stage(capped, catalog, [boss], _rng(84), diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(one.is_empty() or two.is_empty())
	if one.is_empty() or two.is_empty():
		return
	assert_eq(one.profile.item_instances, two.profile.item_instances)
	assert_eq(one.events[0].loot_quality_id, "gold")
	assert_ne(one.events[0].wallet_credit, two.events[0].wallet_credit)
	var long_spawn := "a".repeat(129)
	var invalid_currency := _stage(source, catalog, [_claim(2, "grunt", long_spawn, 1)], _rng(), diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(invalid_currency.is_empty())
	if not invalid_currency.is_empty():
		assert_eq(invalid_currency.events[0].wallet_credit.error, String(V101CurrencyRoll.ERROR_INVALID_CLAIM))
		assert_eq(invalid_currency.events[0].loot_status, LootDelivery.STATUS_ADMITTED)
		assert_eq(invalid_currency.events[0].exp, 100)
		assert_eq(invalid_currency.profile.characters.char_1.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
		assert_eq(invalid_currency.profile.characters.char_1.wallet, source.characters.char_1.wallet)
		assert_true(V101ProfileSaveCodec.validate(invalid_currency.profile, catalog).is_valid())


func test_w1_and_historical_wallet_factory_keep_their_existing_trace_and_mastery() -> void:
	var catalog := _fixture_catalog()
	var source := _profile()
	var diag := ValidationResult.new()
	var claims := _batch()
	var rng := _rng()
	var input_rng := rng.state
	var legacy := _stage(source, catalog, claims, rng, diag, 0)
	var historical := _stage(source, catalog, claims, rng, diag, 1)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(legacy.is_empty() or historical.is_empty())
	if legacy.is_empty() or historical.is_empty():
		return
	var w1 := _stage(source, V101W1BattleContent.item_catalog(), claims, rng, diag, 0)
	assert_eq(w1.profile, legacy.profile)
	assert_eq(w1.events, legacy.events)
	assert_eq(w1.rng_state, legacy.rng_state)
	assert_ne(legacy.rng_state, input_rng)
	assert_eq(rng.state, input_rng)
	assert_eq(legacy.events[1].loot_status, LootDelivery.STATUS_NO_DROP)
	assert_eq(legacy.profile.characters.char_1.mastery_by_family.sword, 90)
	assert_eq(legacy.profile.characters.char_1.mastery_by_family, historical.profile.characters.char_1.mastery_by_family)
	for mode: Dictionary in [legacy, historical]:
		assert_true(String(mode.events[0].loot_template_id).begins_with("w1_"))
		assert_false(mode.events[0].has("loot_quality_id"))
		assert_false(mode.events[0].has("loot_first_ordinary_offer"))


func test_out_of_scope_or_unapproved_enemy_batch_fails_closed_without_mutating_inputs() -> void:
	var catalog := _fixture_catalog()
	var original := _profile()
	var before := original.duplicate(true)
	for invalid: Dictionary in [_claim(3, "grunt", "w1c0s1", 1, "char_2"),
			_claim(3, "brute", "w1c0s1", 1, "char_1", 2),
			_claim(3, "future_unbound_medium", "w1c0s1", 1)]:
		var diag := ValidationResult.new()
		var rng := _rng()
		var state := rng.state
		assert_true(_stage(original, catalog, [_batch()[0], invalid], rng, diag).is_empty())
		assert_false(diag.is_valid())
		assert_eq(rng.state, state)
		assert_eq(original, before)


	# A future profile may be XP-authored before it is explicitly authorized
	# for equipment drops; the W2 adapter must not guess a size from the XP row.
	var live_table := ExpFixtureData.w1_table()
	live_table.base_exp[&"future_unbound_medium"] = 150
	var diag := ValidationResult.new()
	var items := V101ItemWireCodec.decode(original, catalog, diag)
	var pilot := V101ConquestRewards.create_w2_equipment_pilot(catalog, _weights(), diag)
	var unbound := _claim(2, "future_unbound_medium", "w1c0s0", 1)
	assert_true(V101ConquestRewards.stage(original, items, [unbound], live_table, pilot, _rng(), diag).is_empty())
	assert_true(diag.summary().contains("bound enemy group"), diag.summary())
	assert_eq(original, before)


func test_exhausted_counter_rejects_gear_not_the_trusted_kill() -> void:
	var catalog := _fixture_catalog()
	var original := _profile()
	original["next_item_counter"] = V101ProfileItems.MAX_SAFE_COUNTER
	var diag := ValidationResult.new()
	var claims: Array[Dictionary] = [_claim(2, "grunt", "w1c0s0", 1)]
	var staged := _stage(original, catalog, claims, _rng(), diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(staged.is_empty())
	if staged.is_empty():
		return
	assert_eq(staged.profile.next_item_counter, original.next_item_counter)
	assert_eq(staged.profile.item_instances, original.item_instances)
	assert_eq(staged.profile.characters.char_1.exp, 100)
	assert_eq(staged.profile.characters.char_1.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
	var receipt: Dictionary = staged.events[0]
	assert_eq(receipt.loot_status, LootDelivery.STATUS_REJECTED)
	assert_eq(receipt.loot_rejection_reason, "item_counter_exhausted")
	assert_eq(receipt.loot_quality_id, "bronze")
	assert_false(receipt.has("loot_item_instance_id"))
	assert_true(receipt.has("wallet_credit"))
	assert_true(_stage(staged.profile, catalog, claims, _rng(), diag).is_empty())


func test_durable_schema2_rolls_reopen_and_replay_does_not_write_more_items() -> void:
	var catalog := _fixture_catalog()
	var source := _profile(99)
	var diag := ValidationResult.new()
	var candidate := _stage(source, catalog, [_batch()[0]], _rng(), diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(candidate.is_empty())
	if candidate.is_empty():
		return
	var store := ProfileSaveStore.create_v101(catalog, diag, DIRECTORY)
	assert_not_null(store, diag.summary())
	if store == null:
		return
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	for file: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + file)
	assert_true(store.save_snapshot(SaveSnapshot.create(source)).succeeded())
	assert_true(store.save_snapshot(SaveSnapshot.create(candidate.profile)).succeeded())
	var primary := FileAccess.get_sha256(DIRECTORY + ProfileSaveStore.FILE_NAME)
	var backup := FileAccess.get_sha256(DIRECTORY + ProfileSaveStore.BACKUP_NAME)
	assert_eq(primary.length(), 64)
	assert_eq(backup.length(), 64)
	var reopened := store.load_snapshot()
	assert_true(reopened.has_profile())
	if reopened.has_profile():
		var durable := reopened.snapshot.duplicate_data()
		assert_eq(durable, candidate.profile)
		assert_true(_stage(durable, catalog, [_batch()[0]], _rng(1), diag).is_empty())
		var restored := V101ItemWireCodec.decode(durable, catalog, diag)
		var id := StringName(candidate.events[0].loot_item_instance_id)
		var item := restored.item(id) if restored != null else null
		assert_not_null(item)
		if item != null:
			assert_eq(item.roll_schema_version(), 2)
			assert_eq(item.quality_id(), E.GOLD)
			assert_eq(_rolls(item.main_stats()), _rolls(candidate.items.item(id).main_stats()))
			assert_eq(_rolls(item.affixes()), _rolls(candidate.items.item(id).affixes()))
	assert_eq(FileAccess.get_sha256(DIRECTORY + ProfileSaveStore.FILE_NAME), primary)
	assert_eq(FileAccess.get_sha256(DIRECTORY + ProfileSaveStore.BACKUP_NAME), backup)
	assert_true(diag.is_valid(), diag.summary())
	for file: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + file)
	DirAccess.remove_absolute(DIRECTORY)


func test_opt_in_filter_reserves_one_id_and_pays_once_even_at_capacity() -> void:
	var diag := ValidationResult.new()
	var catalog := _fixture_catalog()
	var source := _full(_profile(1, V101ProfileSaveCodec.FIRST_LOOT_CONSUMED), catalog)
	var items := V101ItemWireCodec.decode(source, catalog, diag)
	var character := &"char_1"
	items = items.stage_equip(character, &"item_1", &"base", &"base", 1, true, diag)
	var template := V101W2TrialWeaponDefinitions.schema2_template_id(&"dagger")
	var rolls: Array[ItemRolledValue] = [ItemRolledValue.create(&"", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 56),
		ItemRolledValue.create(&"", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, -2)]
	items = items.stage_admit(character, template, &"bronze", rolls, [], diag)
	var id := items.inventory(character).back() as StringName
	items = items.stage_equip(character, id, &"base", &"base", 1, true, diag)
	assert_null(items.stage_filtered(character, template, rolls, []), "protect a tie")
	var hero: Dictionary = source.characters.char_1
	hero.merge(V101ItemWireCodec.encode_location(items, character), true)
	source.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	assert_eq(hero.inventory.size(), V101ProfileItems.PACK_CAPACITY)
	hero.economy.filter = true
	var claim := _batch()[0]
	for seed: int in 300:
		hero.run_seed = seed
		var control := _stage(source, catalog, [claim], _rng(), diag)
		assert_true(diag.is_valid(), diag.summary())
		if control.is_empty():
			return
		var event: Dictionary = control.events[0]
		if event.loot_template_id != String(template) or event.loot_quality_id != "bronze":
			continue
		assert_eq(event.loot_status, LootDelivery.STATUS_REJECTED, "protect unknown templates")
		V101ProfileSaveCodec.Codex.observe(hero.economy, items.item(id))
		var filtered := _stage(source, catalog, [claim], _rng(), diag)
		if filtered.events[0].loot_status != &"filtered":
			hero.economy.gear.clear()
			continue
		assert_eq(filtered.profile.next_item_counter, source.next_item_counter + 1)
		assert_eq(filtered.profile.item_instances, source.item_instances)
		assert_eq(filtered.profile.characters.char_1.inventory, hero.inventory)
		for coin: String in ["gold", "cogs"]:
			assert_eq(int(filtered.profile.characters.char_1.wallet[coin]),
				int(control.profile.characters.char_1.wallet[coin]) + 1)
		assert_eq(_stage(source, catalog, [claim], _rng(), diag).profile, filtered.profile)
		return
	fail_test("No eligible Bronze found")
