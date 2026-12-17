extends GutTest
## Deliberately synthetic +20 rows in test fixtures only. They are not owner
## tuning, an owner save, production loot, or a fallback playtest catalog.

const CHARACTER: StringName = &"char_1"


func _fixture_rows() -> Array[V101W2PlaytestPolicy.StarterRow]:
	var out: Array[V101W2PlaytestPolicy.StarterRow] = []
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var diag := ValidationResult.new()
		var stat := StatRegistry.MAGIC_ATK if family == &"wand" else StatRegistry.PHYSICAL_ATK
		var template := V101W2TrialWeaponDefinitions.compile_schema2_item(family, [&"bronze"],
			[ItemRollRule.create(&"bronze", &"", stat, StatRegistry.FLAT, 20, 20)], [], diag)
		assert_true(diag.is_valid(), diag.summary())
		assert_not_null(template)
		out.append(V101W2PlaytestPolicy.StarterRow.create(
			template, [ItemRolledValue.create(&"", stat, StatRegistry.FLAT, 20)]))
	return out


func _fresh(catalog: Dictionary, diag: ValidationResult) -> V101ProfileItems:
	var profile := V101ProfileSaveCodec.new_profile()
	profile["characters"][String(CHARACTER)] = V101ProfileSaveCodec.new_character(String(CHARACTER), 287)
	profile["next_character_counter"] = 2
	profile["last_character_id"] = String(CHARACTER)
	return V101ItemWireCodec.decode(profile, catalog, diag)


func test_only_a_single_exact_user_option_selects_w2_and_malformed_options_refuse() -> void:
	var diag := ValidationResult.new()
	assert_eq(V101W2PlaytestPolicy.launch_mode([], diag), V101W2PlaytestPolicy.Launch.W1_DEFAULT)
	assert_eq(V101W2PlaytestPolicy.launch_mode(["--other"], diag), V101W2PlaytestPolicy.Launch.W1_DEFAULT)
	assert_eq(V101W2PlaytestPolicy.launch_mode(["--other", "--w2-playtest"], diag), V101W2PlaytestPolicy.Launch.W2_OPT_IN)
	assert_true(diag.is_valid())
	for args: Array in [["--w2-playtest=1"], ["--w2-playtest-alt"], ["--w2-playtest", "--w2-playtest"]]:
		diag = ValidationResult.new()
		assert_eq(V101W2PlaytestPolicy.launch_mode(PackedStringArray(args), diag), V101W2PlaytestPolicy.Launch.INVALID)
		assert_false(diag.is_valid())


func test_missing_wrong_or_noncanonical_starters_never_bind_a_save_namespace() -> void:
	var diag := ValidationResult.new()
	assert_null(V101W2PlaytestPolicy.create([], diag))
	assert_false(diag.is_valid())
	diag = ValidationResult.new()
	assert_null(V101W2PlaytestPolicy.new().create_store(diag))
	var duplicate := _fixture_rows()
	duplicate[4] = duplicate[0]
	diag = ValidationResult.new()
	assert_null(V101W2PlaytestPolicy.create(duplicate, diag))
	var bogus := _fixture_rows()
	bogus[0].main_rolls[0].value = 21
	diag = ValidationResult.new()
	assert_null(V101W2PlaytestPolicy.create(bogus, diag))
	var unavailable := _fixture_rows()
	unavailable[0].template.min_character_level = 2
	diag = ValidationResult.new()
	assert_null(V101W2PlaytestPolicy.create(unavailable, diag))
	var wrong_schema := _fixture_rows()
	wrong_schema[1].template.template_id = V101W2TrialWeaponDefinitions.template_id(&"slingshot")
	wrong_schema[1].template.roll_schema_version = V101ItemTemplate.ROLL_SCHEMA_V1
	diag = ValidationResult.new()
	assert_null(V101W2PlaytestPolicy.create(wrong_schema, diag))


func test_fixture_starter_tables_are_detached_isolated_and_stage_once_in_canonical_order() -> void:
	var supplied := _fixture_rows()
	supplied.reverse()
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create(supplied, diag)
	assert_not_null(policy, diag.summary())
	if policy == null:
		return
	supplied[0].main_rolls[0].value = 99
	supplied[0].template.weapon_family_id = &"invalid"
	var catalog := policy.catalog(diag)
	assert_true(diag.is_valid(), diag.summary())
	var store := policy.create_store(diag)
	assert_not_null(store, diag.summary())
	if store == null:
		return
	assert_eq(store.save_directory, "user://saves_v101/w2_playtest/")
	assert_eq(store.wire_version(), V101ProfileSaveCodec.SAVE_VERSION)
	var fresh := _fresh(catalog, diag)
	assert_not_null(fresh, diag.summary())
	var staged := policy.stage_new_starters(fresh, CHARACTER, diag)
	assert_not_null(staged, diag.summary())
	if staged == null:
		return
	assert_eq(fresh.next_item_counter(), 1, "No modification of the incoming owner.")
	assert_true(fresh.item_ids().is_empty())
	assert_true(staged.equipment(CHARACTER).is_empty())
	assert_eq(staged.inventory(CHARACTER).size(), 5)
	for index: int in range(5):
		var id := StringName("item_%d" % (index + 1))
		var instance := staged.item(id)
		assert_eq(staged.inventory(CHARACTER)[index], id)
		assert_not_null(instance)
		if instance != null:
			assert_eq(instance.template_id(), V101W2TrialWeaponDefinitions.schema2_template_id(V101ItemTemplate.TRIAL_FAMILIES[index]))
			assert_eq(instance.roll_schema_version(), V101ItemTemplate.ROLL_SCHEMA_V2)
			assert_eq(instance.quality_id(), &"bronze")
			assert_eq(instance.main_stats()[0].value, 20)
			assert_true(instance.affixes().is_empty())
	assert_eq(staged.next_item_counter(), 6)
	assert_null(policy.stage_new_starters(staged, CHARACTER, ValidationResult.new()))
	assert_eq(staged.next_item_counter(), 6)
	assert_eq(staged.inventory(CHARACTER).size(), 5)


func test_an_unavailable_fifth_template_leaves_the_original_owner_untouched() -> void:
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create(_fixture_rows(), diag)
	assert_not_null(policy, diag.summary())
	if policy == null:
		return
	var mismatched_catalog := policy.catalog(diag).duplicate()
	mismatched_catalog.erase(V101W2TrialWeaponDefinitions.schema2_template_id(&"dagger"))
	var fresh := _fresh(mismatched_catalog, diag)
	assert_not_null(fresh, diag.summary())
	if fresh == null:
		return
	assert_null(policy.stage_new_starters(fresh, CHARACTER, diag))
	assert_false(diag.is_valid())
	assert_eq(fresh.next_item_counter(), 1)
	assert_true(fresh.inventory(CHARACTER).is_empty())
	assert_true(fresh.item_ids().is_empty())
