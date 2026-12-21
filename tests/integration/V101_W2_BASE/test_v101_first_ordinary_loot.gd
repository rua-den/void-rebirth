extends GutTest
## Owner W2 lock: a boss never consumes the first ordinary Bronze offer.

const CAP: int = SaveWireNumbers.MAX_SAFE_INTEGER


func _fixture(fill_pack: bool = false,
		marker: String = V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE) -> Dictionary:
	var catalog := V101W1BattleContent.item_catalog()
	var diag := ValidationResult.new()
	var profile := V101ProfileSaveCodec.new_profile()
	var row := V101ProfileSaveCodec.new_character("char_1", 71)
	row["wallet"] = {"gold": str(CAP - 1), "cogs": "0"}
	row["attempt_counter"] = 1
	row["first_loot_state"] = marker
	profile["characters"]["char_1"] = row
	profile["last_character_id"] = "char_1"
	profile["next_character_counter"] = 2
	var items := V101ItemWireCodec.decode(profile, catalog, diag)
	if fill_pack:
		for index: int in V101ProfileItems.PACK_CAPACITY:
			items = items.stage_admit(&"char_1", &"w1_starter_sword", &"bronze",
				V101W1BattleContent.starter_main_rolls(&"sword"),
				V101W1BattleContent.starter_affix_rolls(), diag)
		profile.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
		row.merge(V101ItemWireCodec.encode_location(items, &"char_1"), true)
	assert_true(diag.is_valid(), diag.summary())
	return {"profile": profile, "items": items, "catalog": catalog}


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 102
	return rng


func _batch() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var profiles := ["hollow_warden", "grunt", "swarmer", "brute"]
	for index: int in profiles.size():
		var spawn := "w30c0boss" if index == 0 else "w30c0s%d" % (index - 1)
		out.append({"actor_id": index + 2, "character_id": "char_1", "attempt_id": 1,
			"spawn_id": spawn, "profile_id": profiles[index], "scale_wave": 30,
			"origin_family": "sword"})
	return out


func _stage(snapshot: Dictionary, claims: Array[Dictionary], rng: RandomNumberGenerator,
		w2: bool = true) -> Dictionary:
	var diag := ValidationResult.new()
	var catalog: Dictionary = snapshot.get("catalog", V101W1BattleContent.item_catalog())
	var pilot := V101ConquestRewards.create_w2_pilot(catalog, diag) if w2 else (
		V101ConquestRewards.create_representative_pilot(catalog, diag))
	var staged := V101ConquestRewards.stage(snapshot.profile, snapshot.items, claims,
		ExpFixtureData.w1_table(), pilot, rng, diag)
	assert_true(diag.is_valid(), diag.summary())
	return staged


func test_seed_71_rng_102_boss_preserves_w2_guarantee_but_does_not_change_legacy() -> void:
	var fixture := _fixture()
	var original: Dictionary = fixture.profile.duplicate(true)
	var batch := _batch()
	var rng := _rng()
	var initial_rng := rng.state
	var boss := _stage(fixture, [batch[0]], rng)
	var legacy_boss := _stage(fixture, [batch[0]], rng, false)
	assert_false(boss.is_empty() or legacy_boss.is_empty())
	if boss.is_empty() or legacy_boss.is_empty():
		return
	assert_eq(boss.profile.characters.char_1.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE)
	assert_eq(legacy_boss.profile.characters.char_1.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
	var w1_boss_receipt: Dictionary = boss.events[0].duplicate()
	assert_eq(w1_boss_receipt["wallet_credit"],
		{"gold": 1, "cogs": 30, "capped_gold": 106, "capped_cogs": 0})
	w1_boss_receipt.erase("wallet_credit")
	assert_eq(w1_boss_receipt, legacy_boss.events[0], "Same authored boss drop, EXP, and item ID.")
	assert_eq(boss.rng_state, legacy_boss.rng_state, "Boss does not take a different loot draw.")
	assert_eq(rng.state, initial_rng)
	assert_eq(fixture.profile, original)

	# The same authored boss/escort/lethal sequence is independent of how
	# authoritative receipts are partitioned across fixed simulation ticks.
	var whole := _stage(fixture, batch, rng)
	var legacy := _stage(fixture, batch, rng, false)
	rng.state = boss.rng_state
	var rest := _stage(boss, batch.slice(1), rng)
	assert_false(whole.is_empty() or rest.is_empty() or legacy.is_empty())
	if whole.is_empty() or rest.is_empty() or legacy.is_empty():
		return
	assert_eq(legacy.events[1].loot_status, LootDelivery.STATUS_NO_DROP, "Original W1 seed 102 oracle.")
	assert_eq(rest.events[0].loot_status, LootDelivery.STATUS_ADMITTED)
	assert_eq(whole.events[1], rest.events[0])
	assert_eq(whole.profile, rest.profile)
	assert_eq(whole.rng_state, rest.rng_state)
	assert_eq(whole.profile.characters.char_1.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
	var offered: V101ItemInstance = whole.items.item(StringName(rest.events[0].get("loot_item_instance_id", "")))
	assert_not_null(offered)
	if offered != null:
		assert_eq(offered.quality_id(), &"bronze")
	rng.state = rest.rng_state
	assert_true(_stage(rest, batch, rng).is_empty(), "Replays mint neither gear, EXP nor wallet.")
	assert_eq(rng.state, rest.rng_state)


func test_full_pack_spends_only_the_ordinary_offer_without_minting_or_changing_roll() -> void:
	var fixture := _fixture(true)
	var batch := _batch()
	var rng := _rng()
	var boss := _stage(fixture, [batch[0]], rng)
	assert_false(boss.is_empty())
	if boss.is_empty():
		return
	assert_eq(boss.profile.characters.char_1.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE)
	assert_eq(boss.events[0].loot_status, LootDelivery.STATUS_REJECTED)
	rng.state = boss.rng_state
	var ordinary := _stage(boss, [batch[1]], rng)
	var room := _stage(_fixture(), [batch[0], batch[1]], _rng())
	assert_false(ordinary.is_empty() or room.is_empty())
	if ordinary.is_empty() or room.is_empty():
		return
	assert_eq(ordinary.profile.characters.char_1.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
	assert_eq(ordinary.events[0].loot_status, LootDelivery.STATUS_REJECTED)
	assert_eq(ordinary.events[0].loot_template_id, room.events[1].loot_template_id)
	assert_false(ordinary.events[0].loot_template_id.is_empty())
	assert_false(ordinary.events[0].has("loot_item_instance_id"))
	assert_eq(ordinary.profile.next_item_counter, fixture.profile.next_item_counter)
	assert_eq(ordinary.profile.item_instances, fixture.profile.item_instances)
	assert_eq(ordinary.profile.shared_stash, fixture.profile.shared_stash)
	assert_eq(ordinary.profile.characters.char_1.wallet, room.profile.characters.char_1.wallet)
	assert_eq(ordinary.profile.characters.char_1.exp, room.profile.characters.char_1.exp)
	assert_eq(ordinary.profile.characters.char_1.reward_claim_ids, room.profile.characters.char_1.reward_claim_ids)
	assert_eq(ordinary.rng_state, room.rng_state)
	rng.state = ordinary.rng_state
	assert_true(_stage(ordinary, [batch[1]], rng).is_empty())


func test_consumed_and_legacy_unknown_do_not_rearm_guarantee() -> void:
	var batch := _batch()
	for marker: String in [V101ProfileSaveCodec.FIRST_LOOT_CONSUMED, V101ProfileSaveCodec.FIRST_LOOT_LEGACY_UNKNOWN]:
		var fixture := _fixture(false, marker)
		var next := _stage(fixture, [batch[0], batch[1]], _rng())
		assert_false(next.is_empty())
		if not next.is_empty():
			assert_eq(next.profile.characters.char_1.first_loot_state, marker)
			assert_eq(next.events[1].loot_status, LootDelivery.STATUS_NO_DROP)
