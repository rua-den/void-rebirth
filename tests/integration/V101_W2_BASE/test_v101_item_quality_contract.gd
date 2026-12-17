extends GutTest
## Fixture-only dual-schema item facts. No drop rules, production catalog or runtime activation.

const DIRECTORY := "user://saves_v101/w2_item_quality_contract/"
const TEMPLATE := &"w2_fixture_sword"
const LEGACY := &"w1_starter_sword"
const LEGACY_SILVER := &"fixture_legacy_silver_sword"
const HERO := &"char_1"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	_clear_fixture()


func after_each() -> void:
	_clear_fixture()
	DirAccess.remove_absolute(DIRECTORY)


func _clear_fixture() -> void:
	for file: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + file)


func _template() -> V101ItemTemplate:
	var template := V101ItemTemplate.new()
	template.template_id = TEMPLATE
	template.slot_id = &"weapon"
	template.weapon_family_id = &"sword"
	template.class_eligibility = [&"base", &"warrior"]
	template.roll_schema_version = 2
	template.allowed_quality_ids = [&"bronze", &"silver", &"gold"]
	template.affix_pool_id = &"w2_fixture_pool"
	for quality: StringName in template.allowed_quality_ids:
		template.main_roll_rules.append(ItemRollRule.create(quality, &"", &"physical_atk", &"flat", 21, 23))
		if quality != &"bronze":
			template.affix_rules.append(ItemRollRule.create(quality, &"fixture_hp", &"max_hp", &"flat", 2, 4))
		if quality == &"gold":
			template.affix_rules.append(ItemRollRule.create(quality, &"fixture_def", &"physical_def", &"flat", 1, 2))
	return template


func _main(value: int = 22) -> Array[ItemRolledValue]:
	return [ItemRolledValue.create(&"", &"physical_atk", &"flat", value)]


func _affixes(count: int) -> Array[ItemRolledValue]:
	var affixes: Array[ItemRolledValue] = []
	if count >= 1:
		affixes.append(ItemRolledValue.create(&"fixture_hp", &"max_hp", &"flat", 3))
	if count >= 2:
		affixes.append(ItemRolledValue.create(&"fixture_def", &"physical_def", &"flat", 2))
	return affixes


func _catalog(add_w2: bool) -> Dictionary:
	var catalog := V101W1BattleContent.item_catalog()
	var silver := V101ItemTemplate.new()
	silver.template_id = LEGACY_SILVER
	silver.slot_id = &"weapon"
	silver.weapon_family_id = &"sword"
	silver.class_eligibility = [&"base", &"warrior"]
	silver.allowed_quality_ids = [&"silver"]
	silver.affix_pool_id = &"fixture_legacy_pool"
	silver.main_roll_rules = [ItemRollRule.create(&"silver", &"", &"physical_atk", &"flat", 21, 23)]
	silver.affix_rules = [
		ItemRollRule.create(&"silver", &"fixture_hp", &"max_hp", &"flat", 2, 4),
		ItemRollRule.create(&"silver", &"fixture_def", &"physical_def", &"flat", 1, 2)]
	catalog[LEGACY_SILVER] = silver
	if add_w2:
		catalog[TEMPLATE] = _template()
	return catalog


func _profile() -> Dictionary:
	var profile := V101ProfileSaveCodec.new_profile()
	profile["characters"]["char_1"] = V101ProfileSaveCodec.new_character("char_1", 11)
	profile["characters"]["char_2"] = V101ProfileSaveCodec.new_character("char_2", 42)
	profile["last_character_id"] = "char_1"
	profile["next_character_counter"] = 3
	return profile


func _encode(owner: V101ProfileItems, profile: Dictionary, diag: ValidationResult) -> Dictionary:
	var out := profile.duplicate(true)
	out.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	for id: StringName in owner.character_ids():
		out["characters"][String(id)].merge(V101ItemWireCodec.encode_location(owner, id), true)
	return out


func _fixture_graph() -> Dictionary:
	var catalog := _catalog(true)
	var profile := _profile()
	var diag := ValidationResult.new()
	var owner := V101ItemWireCodec.decode(profile, catalog, diag)
	owner = owner.stage_admit(HERO, LEGACY, &"bronze", V101W1BattleContent.starter_main_rolls(&"sword"),
		V101W1BattleContent.starter_affix_rolls(), diag)
	owner = owner.stage_admit(HERO, LEGACY_SILVER, &"silver", _main(23), _affixes(2), diag)
	var legacy := _encode(owner, profile, diag)
	for quality: StringName in [&"bronze", &"silver", &"gold"]:
		var template: V101ItemTemplate = catalog[TEMPLATE]
		owner = owner.stage_admit(HERO, TEMPLATE, quality, _main(),
			_affixes(template.required_affix_count(quality)), diag)
	assert_true(diag.is_valid(), diag.summary())
	return {"catalog": catalog, "legacy": legacy, "mixed": _encode(owner, profile, diag)}


func _store(catalog: Dictionary) -> ProfileSaveStore:
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101(catalog, diag, DIRECTORY)
	assert_not_null(store, diag.summary())
	return store


func _write(path: String, raw: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	if file != null:
		file.store_string(raw)
		file.close()


func _hashes() -> Array[String]:
	return [FileAccess.get_sha256(DIRECTORY + ProfileSaveStore.FILE_NAME),
		FileAccess.get_sha256(DIRECTORY + ProfileSaveStore.BACKUP_NAME)]


func test_explicit_schema_supports_only_the_owner_locked_secondary_counts() -> void:
	var template := _template()
	var diag := template.validate()
	assert_true(diag.is_valid(), diag.summary())
	var counts := {&"bronze": 0, &"silver": 1, &"gold": 2}
	for quality: StringName in counts:
		var item := V101ItemInstance.create(&"item_1", template, quality, 2, _main(),
			_affixes(counts[quality]), diag)
		assert_not_null(item, diag.summary())
		if item != null:
			assert_eq(item.affixes().size(), counts[quality])
			assert_eq(item.roll_schema_version(), 2)
			assert_eq(item.template_id(), TEMPLATE)
		for wrong: int in range(3):
			if wrong != counts[quality]:
				var bad := ValidationResult.new()
				assert_null(V101ItemInstance.create(&"item_1", template, quality, 2,
					_main(), _affixes(wrong), bad))
				assert_false(bad.is_valid())
	var legacy: V101ItemTemplate = _catalog(false)[LEGACY]
	assert_eq(legacy.roll_schema_version, 1)
	assert_eq(legacy.required_affix_count(&"bronze"), 1)
	assert_eq(legacy.required_affix_count(&"silver"), 2)
	assert_eq(legacy.required_affix_count(&"gold"), -1)


func test_wrong_markers_unknown_quality_and_invalid_rolls_fail_closed() -> void:
	var template := _template()
	var legacy: V101ItemTemplate = _catalog(false)[LEGACY]
	var gold := _affixes(2)
	var bad := ValidationResult.new()
	assert_null(V101ItemInstance.create(&"item_1", template, &"gold", 1, _main(), gold, bad))
	assert_null(V101ItemInstance.create(&"item_1", template, &"gold", 3, _main(), gold, bad))
	assert_null(V101ItemInstance.create(&"item_1", template, &"purple", 2, _main(), gold, bad))
	assert_null(V101ItemInstance.create(&"item_1", legacy, &"bronze", 2,
		V101W1BattleContent.starter_main_rolls(&"sword"), [], bad))
	assert_null(V101ItemInstance.create(&"item_1", template, &"gold", 2, _main(24), gold, bad))
	gold[1] = gold[0].duplicate_value()
	assert_null(V101ItemInstance.create(&"item_1", template, &"gold", 2, _main(), gold, bad))
	assert_true(bad.has_code(ValidationResult.CODE_DUPLICATE_ID))
	template.affix_rules.pop_back()
	assert_false(template.validate().is_valid(), "Gold needs two distinct eligible authored rules.")
	template = _template()
	template.template_id = LEGACY
	assert_false(template.validate().is_valid(), "The schema cannot reinterpret an older catalog ID.")
	template = _template()
	template.roll_schema_version = 42
	assert_false(template.validate().is_valid())


func test_mixed_graph_cold_reopen_and_transfer_keep_legacy_and_w2_bytes() -> void:
	var fixture := _fixture_graph()
	var store := _store(fixture.catalog)
	assert_true(store.save_snapshot(SaveSnapshot.create(fixture.legacy)).succeeded())
	assert_true(store.save_snapshot(SaveSnapshot.create(fixture.mixed)).succeeded())
	var hashes := _hashes()
	var reopen := _store(fixture.catalog).load_snapshot()
	assert_true(reopen.has_profile(), reopen.diagnostics.summary())
	if not reopen.has_profile():
		return
	assert_eq(reopen.snapshot.duplicate_data(), fixture.mixed)
	assert_eq(hashes, _hashes(), "Cold read must not rewrite either copy.")
	assert_eq(fixture.mixed.item_instances.item_1, fixture.legacy.item_instances.item_1)
	assert_eq(fixture.mixed.item_instances.item_2, fixture.legacy.item_instances.item_2)
	var diag := ValidationResult.new()
	var owner := V101ItemWireCodec.decode(reopen.snapshot.duplicate_data(), fixture.catalog, diag)
	assert_eq(owner.item(&"item_2").roll_schema_version(), 1)
	assert_eq(owner.item(&"item_2").affixes().size(), 2)
	var gold := owner.item(&"item_5")
	assert_eq(gold.roll_schema_version(), 2)
	assert_eq(gold.affixes().size(), 2)
	gold.affixes()[0].value = 999
	var deposited := owner.stage_transfer(HERO, &"item_5", true, true, diag)
	var received := deposited.stage_transfer(&"char_2", &"item_5", false, true, diag)
	assert_true(diag.is_valid(), diag.summary())
	var received_wire := _encode(received, fixture.mixed, diag)
	assert_eq(received_wire.item_instances, fixture.mixed.item_instances)
	assert_eq(received_wire.next_item_counter, fixture.mixed.next_item_counter)
	assert_eq(received_wire.characters.char_2.inventory, ["item_5"])
	assert_eq(received_wire.shared_stash, [])
	assert_eq(owner.inventory(HERO), [&"item_1", &"item_2", &"item_3", &"item_4", &"item_5"] as Array[StringName])
	assert_true(store.save_snapshot(SaveSnapshot.create(received_wire)).succeeded())
	assert_eq(_store(fixture.catalog).load_snapshot().snapshot.duplicate_data(), received_wire)


func test_legacy_catalog_preserves_both_files_on_either_order_and_never_falls_back() -> void:
	var fixture := _fixture_graph()
	var store := _store(fixture.catalog)
	assert_true(store.save_snapshot(SaveSnapshot.create(fixture.legacy)).succeeded())
	assert_true(store.save_snapshot(SaveSnapshot.create(fixture.mixed)).succeeded())
	var old := _store(_catalog(false))
	for alternate: bool in [false, true]:
		if alternate:
			var primary := DIRECTORY + ProfileSaveStore.FILE_NAME
			var backup := DIRECTORY + ProfileSaveStore.BACKUP_NAME
			var mixed_text := FileAccess.get_file_as_string(primary)
			var legacy_text := FileAccess.get_file_as_string(backup)
			_write(primary, legacy_text)
			_write(backup, mixed_text)
		var hashes := _hashes()
		var rejected := old.load_snapshot()
		assert_false(rejected.has_profile())
		assert_true(rejected.diagnostics.has_code(V101ItemWireCodec.CODE_MISSING_TEMPLATE))
		assert_false(old.save_snapshot(SaveSnapshot.create(fixture.legacy)).succeeded())
		assert_eq(_hashes(), hashes, "Neither layout permits fallback, quarantine or overwrite.")
		assert_eq(DirAccess.get_files_at(DIRECTORY).size(), 2)
