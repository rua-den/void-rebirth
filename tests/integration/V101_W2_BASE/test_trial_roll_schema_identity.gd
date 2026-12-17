extends GutTest
## Durable identity regression for the previously dormant schema-1 trial compiler.
## Schema-2 fixture data below is not a production drop or starter catalog.

const Trial = preload("res://game/content/definitions/v101_w2_trial_weapon_definitions.gd")
const LegacyFixture = preload("res://tests/unit/V101_W2_BASE/weapon_definitions/trial_weapon_fixture.gd")
const DIR := "user://saves_v101/w2_trial_identity_test/"
const HERO := &"char_1"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_clear()


func after_each() -> void:
	_clear()
	DirAccess.remove_absolute(DIR)


func _clear() -> void:
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + file)


func _new_item(family: StringName, diag: ValidationResult) -> V101ItemTemplate:
	return Trial.compile_schema2_item(family, [&"bronze", &"silver"],
		LegacyFixture.main_rules(), LegacyFixture.affix_rules(), diag)


func _main() -> Array[ItemRolledValue]:
	return [ItemRolledValue.create(&"", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 2)]


func _old_affixes() -> Array[ItemRolledValue]:
	return [ItemRolledValue.create(&"qa_hp", StatRegistry.MAX_HP, StatRegistry.FLAT, 2)]


func _encode(profile: Dictionary, owner: V101ProfileItems, diag: ValidationResult) -> Dictionary:
	var copy := profile.duplicate(true)
	copy.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	copy.characters.char_1.merge(V101ItemWireCodec.encode_location(owner, HERO), true)
	return copy


func _snapshots() -> Dictionary:
	var diag := ValidationResult.new()
	var fixture := LegacyFixture.profile(&"slingshot", diag)
	var old := fixture.item_template()
	var fresh := _new_item(&"slingshot", diag)
	var legacy_catalog: Dictionary = {old.template_id: old}
	var combined := legacy_catalog.duplicate()
	combined[fresh.template_id] = fresh
	# On the former colliding ID, don't run a graph that would silently shadow the old template.
	assert_eq(combined.size(), 2, "A mixed catalog must own two distinct authored IDs.")
	if combined.size() != 2:
		return {}
	var p := V101ProfileSaveCodec.new_profile()
	p["characters"]["char_1"] = V101ProfileSaveCodec.new_character(String(HERO), 153)
	p.last_character_id = String(HERO)
	p.next_character_counter = 2
	var first := V101ItemWireCodec.decode(p, combined, diag)
	assert_not_null(first, diag.summary())
	if first == null:
		return {}
	first = first.stage_admit(HERO, old.template_id, &"bronze", _main(), _old_affixes(), diag)
	assert_not_null(first, diag.summary())
	if first == null:
		return {}
	var pre_w2 := _encode(p, first, diag)
	var next := first.stage_admit(HERO, fresh.template_id, &"bronze", _main(), [], diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(next)
	if next == null:
		return {}
	return {"old": pre_w2, "mixed": _encode(p, next, diag), "legacy_catalog": legacy_catalog, "full_catalog": combined}


func _store(catalog: Dictionary) -> ProfileSaveStore:
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101(catalog, diag, DIR)
	assert_not_null(store, diag.summary())
	return store


func _write(path: String, bytes: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	if file != null:
		file.store_string(bytes)
		file.close()


func _hashes() -> Array[String]:
	return [FileAccess.get_sha256(DIR + ProfileSaveStore.FILE_NAME),
		FileAccess.get_sha256(DIR + ProfileSaveStore.BACKUP_NAME)]


func test_old_fixture_names_stay_stable_and_no_new_family_can_reuse_one() -> void:
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var diag := ValidationResult.new()
		var fresh := _new_item(family, diag)
		assert_not_null(fresh, diag.summary())
		if fresh == null:
			continue
		assert_eq(fresh.template_id, StringName("w2_trial_v2_%s" % family))
		assert_eq(fresh.roll_schema_version, 2)
		if Trial.FAMILIES.has(family):
			var old := LegacyFixture.profile(family, diag).item_template()
			assert_eq(old.template_id, StringName("w2_trial_%s" % family))
			assert_eq(old.roll_schema_version, 1)
			assert_ne(fresh.template_id, old.template_id, "One key cannot denote two durable roll schemas.")
		else:
			assert_eq(Trial.template_id(family), &"")
	assert_eq(V101W1BattleContent.starter_id(&"sword"), &"w1_starter_sword")
	assert_eq(V101W1BattleContent.starter_id(&"wand"), &"w1_starter_wand")


func test_both_reserved_id_directions_reject_forged_templates_and_wire_rows() -> void:
	var diag := ValidationResult.new()
	var legacy := LegacyFixture.profile(&"slingshot", diag).item_template()
	var fresh := _new_item(&"slingshot", diag)
	var forged := fresh.duplicate_template()
	forged.template_id = legacy.template_id
	assert_false(forged.validate().is_valid(), "Schema 2 must not bind a legacy trial ID even through a manual catalog.")
	forged = legacy.duplicate_template()
	forged.template_id = fresh.template_id
	assert_false(forged.validate().is_valid(), "A schema-1 producer cannot claim the schema-2 identity.")
	var snapshots := _snapshots()
	if snapshots.is_empty():
		return
	for index: int in [1, 2]:
		var tampered: Dictionary = snapshots.mixed.duplicate(true)
		var item: Dictionary = tampered.item_instances["item_%d" % index]
		item.roll_schema_version = 3 - index
		item.affixes = [] if index == 1 else snapshots.mixed.item_instances.item_1.affixes.duplicate(true)
		var rejected := ValidationResult.new()
		assert_null(V101ItemWireCodec.decode(tampered, snapshots.full_catalog, rejected))
		assert_false(rejected.is_valid())


func test_mixed_cold_save_retains_exact_fixture_item_identity_and_rolls() -> void:
	var snapshots := _snapshots()
	if snapshots.is_empty():
		return
	var writer := _store(snapshots.full_catalog)
	assert_true(writer.save_snapshot(SaveSnapshot.create(snapshots.old)).succeeded())
	assert_true(writer.save_snapshot(SaveSnapshot.create(snapshots.mixed)).succeeded())
	var both := _hashes()
	var loaded := _store(snapshots.full_catalog).load_snapshot()
	assert_true(loaded.has_profile(), loaded.diagnostics.summary())
	if loaded.has_profile():
		var profile := loaded.snapshot.duplicate_data()
		assert_eq(profile, snapshots.mixed)
		assert_eq(profile.item_instances.item_1, snapshots.old.item_instances.item_1)
		assert_eq(profile.item_instances.item_1.template_id, "w2_trial_slingshot")
		assert_eq(profile.item_instances.item_2.template_id, "w2_trial_v2_slingshot")
		assert_eq(profile.characters.char_1.inventory, ["item_1", "item_2"])
	assert_eq(_hashes(), both, "Opening a mixed save leaves both copies byte-identical.")


func test_legacy_binding_opens_legacy_then_refuses_new_id_in_either_copy_without_overwrite() -> void:
	var snapshots := _snapshots()
	if snapshots.is_empty():
		return
	var old := _store(snapshots.legacy_catalog)
	var legacy := SaveSnapshot.create(snapshots.old)
	assert_true(old.save_snapshot(legacy).succeeded())
	var before := _hashes()
	assert_eq(_store(snapshots.legacy_catalog).load_snapshot().snapshot.duplicate_data(), snapshots.old)
	assert_eq(_hashes(), before)
	var writer := _store(snapshots.full_catalog)
	assert_true(writer.save_snapshot(SaveSnapshot.create(snapshots.mixed)).succeeded())
	for reverse: bool in [false, true]:
		if reverse:
			var first := DIR + ProfileSaveStore.FILE_NAME
			var second := DIR + ProfileSaveStore.BACKUP_NAME
			var new_bytes := FileAccess.get_file_as_string(first)
			var old_bytes := FileAccess.get_file_as_string(second)
			_write(first, old_bytes)
			_write(second, new_bytes)
		var blocked_hashes := _hashes()
		var result := old.load_snapshot()
		assert_false(result.has_profile(), "One unsupported catalog must block either direction, not fall back.")
		assert_true(result.diagnostics.has_code(V101ItemWireCodec.CODE_MISSING_TEMPLATE))
		assert_false(old.save_snapshot(legacy).succeeded())
		assert_eq(_hashes(), blocked_hashes)
		assert_eq(DirAccess.get_files_at(DIR).size(), 2)
