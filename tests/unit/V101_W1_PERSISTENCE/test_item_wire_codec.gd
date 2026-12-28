extends GutTest
## C04/C11 wire adapter. Real storage/checkpoint/relaunch belongs to the enclosing codec/store.

func _catalog() -> Dictionary:
	var t := V101ItemTemplate.new()
	t.template_id = &"fixture_sword"
	t.slot_id = &"weapon"
	t.weapon_family_id = &"sword"
	t.class_eligibility = [&"base", &"warrior"]
	t.allowed_quality_ids = [&"bronze"]
	t.affix_pool_id = &"fixture_pool"
	t.main_roll_rules = [ItemRollRule.create(&"bronze", &"", &"physical_atk", &"flat", 10, 30)]
	t.affix_rules = [ItemRollRule.create(&"bronze", &"fixture_hp", &"max_hp", &"flat", 1, 5)]
	return {t.template_id: t}


func _profile() -> Dictionary:
	return {"save_version": 2, "next_item_counter": 2, "shared_stash": ["item_1"],
		"characters": {
			"char_1": {"class_id": "base", "rank_id": "base", "level": 1, "inventory": [], "equipment": {}},
			"char_2": {"class_id": "base", "rank_id": "base", "level": 2, "inventory": [], "equipment": {}},
		},
		"item_instances": {"item_1": {"instance_id": "item_1", "template_id": "fixture_sword",
			"quality_id": "bronze", "roll_schema_version": 1,
			"main_stats": [{"stat_id": "physical_atk", "kind": "flat", "value": 23}],
			"affixes": [{"affix_id": "fixture_hp", "stat_id": "max_hp", "kind": "flat", "value": 4}]}}}


func _decode(profile: Dictionary, diag: ValidationResult) -> V101ProfileItems:
	return V101ItemWireCodec.decode(profile, _catalog(), diag)


func _assert_rejected(profile: Dictionary) -> void:
	var diag := ValidationResult.new()
	var before := profile.duplicate(true)
	assert_null(_decode(profile, diag))
	assert_false(diag.is_valid())
	assert_eq(profile, before, "Decode must not sanitize or mutate rejected input.")


func test_json_roundtrip_and_stash_transfer_preserve_exact_rolls() -> void:
	var diag := ValidationResult.new()
	var profile := _profile()
	var owner := _decode(profile, diag)
	assert_not_null(owner)
	assert_true(diag.is_valid(), diag.summary())
	var received := owner.stage_transfer(&"char_2", &"item_1", false, true, diag)
	assert_not_null(received)
	var fields := V101ItemWireCodec.encode_item_fields(received, diag)
	profile.merge(fields, true)
	profile["save_version"] = V101ProfileSaveCodec.SAVE_VERSION
	profile["characters"]["char_2"].merge(V101ItemWireCodec.encode_location(received, &"char_2"), true)
	var parser := JSON.new()
	assert_eq(parser.parse(JSON.stringify(profile)), OK)
	var restored := _decode(parser.data, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(restored)
	assert_eq(restored.inventory(&"char_2"), [&"item_1"] as Array[StringName])
	assert_eq(restored.shared_stash().size(), 0)
	assert_eq(restored.next_item_counter(), 2)
	assert_eq(restored.item(&"item_1").main_stats()[0].value, 23)
	assert_eq(restored.item(&"item_1").affixes()[0].value, 4)
	assert_eq(owner.shared_stash(), [&"item_1"] as Array[StringName])


func test_full_stash_wire_roundtrip_and_detached_output() -> void:
	var diag := ValidationResult.new()
	var profile := _profile()
	var owner := _decode(profile, diag)
	for index: int in 23:
		var main: Array[ItemRolledValue] = [ItemRolledValue.create(&"", &"physical_atk", &"flat", 20)]
		var affixes: Array[ItemRolledValue] = [ItemRolledValue.create(&"fixture_hp", &"max_hp", &"flat", 2)]
		var id := StringName("item_%d" % owner.next_item_counter())
		owner = owner.stage_admit(&"char_1", &"fixture_sword", &"bronze", main, affixes, diag)
		owner = owner.stage_transfer(&"char_1", id, true, true, diag)
	var fields := V101ItemWireCodec.encode_item_fields(owner, diag)
	profile.merge(fields, true)
	profile["save_version"] = V101ProfileSaveCodec.SAVE_VERSION
	var restored := _decode(profile, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(restored.shared_stash().size(), 24)
	assert_eq(restored.next_item_counter(), 25)
	fields["item_instances"]["item_1"]["main_stats"][0]["value"] = 10
	assert_eq(restored.item(&"item_1").main_stats()[0].value, 23)
	assert_eq(owner.item(&"item_1").main_stats()[0].value, 23)


func test_reject_duplicate_dangling_or_unowned_instance_and_counter() -> void:
	var p := _profile()
	p["characters"]["char_1"]["inventory"] = ["item_1"]
	_assert_rejected(p)
	p = _profile()
	p["shared_stash"] = ["item_99"]
	_assert_rejected(p)
	p = _profile()
	p["shared_stash"] = []
	_assert_rejected(p)
	p = _profile()
	p["next_item_counter"] = 1
	_assert_rejected(p)


func test_reject_corrupt_item_rows_and_unsupported_schema() -> void:
	var p := _profile()
	p["item_instances"]["item_1"]["main_stats"][0]["value"] = 23.5
	_assert_rejected(p)
	p = _profile()
	p["item_instances"]["item_1"]["main_stats"][0]["value"] = 31
	_assert_rejected(p)
	p = _profile()
	p["item_instances"]["item_1"]["main_stats"][0]["stat_id"] = "crit"
	_assert_rejected(p)
	p = _profile()
	p["item_instances"]["item_1"]["affixes"][0]["extra"] = 0
	_assert_rejected(p)
	p = _profile()
	p["item_instances"]["item_1"]["roll_schema_version"] = 2
	_assert_rejected(p)
	p = _profile()
	p["item_instances"]["item_1"]["template_id"] = "missing"
	_assert_rejected(p)


func test_reject_wrong_slot_or_ineligible_character() -> void:
	var p := _profile()
	p["shared_stash"] = []
	p["characters"]["char_1"]["equipment"] = {"ring": "item_1"}
	_assert_rejected(p)
	p["characters"]["char_1"]["equipment"] = {"weapon": "item_1"}
	p["characters"]["char_1"]["class_id"] = "wizard"
	p["characters"]["char_1"]["rank_id"] = "rank_1"
	p["characters"]["char_1"]["level"] = 30
	_assert_rejected(p)
	p = _profile()
	p["characters"]["char_1"]["rank_id"] = "rank_2"
	_assert_rejected(p)


func test_reject_legacy_version_non_string_ids_and_unsafe_numbers() -> void:
	var p := _profile()
	p["save_version"] = 1
	_assert_rejected(p)
	p["save_version"] = 3
	_assert_rejected(p)
	p = _profile()
	p["shared_stash"] = [1]
	_assert_rejected(p)
	p = _profile()
	p["next_item_counter"] = 9007199254740992
	_assert_rejected(p)
	p = _profile()
	p["characters"]["char_1"]["level"] = true
	_assert_rejected(p)
