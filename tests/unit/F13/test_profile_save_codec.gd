extends GutTest

const CHAR_ID := "warrior_1"
const TEMPLATES := {"rust_blade": "weapon", "oak_blade": "weapon"}

func _profile() -> Dictionary:
	return {
		"save_version": 1,
		"last_character_id": CHAR_ID,
		"characters": {
			CHAR_ID: {
				"class_id": "warrior", "level": 4, "exp": 12, "next_wave": 7,
				"conquest_complete": false, "area_unlocks": ["area_01"],
				"inventory": [{"item_instance_id": "warrior_1#1", "template_id": "rust_blade"}],
				"equipment": {"weapon": {"item_instance_id": "warrior_1#2", "template_id": "oak_blade"}},
				"item_counter": 2, "attempt_counter": 9, "run_seed": 734
			}
		}
	}

func test_profile_v1_roundtrips_detached_whole_character_records() -> void:
	var source := _profile()
	var snapshot := SaveSnapshot.create(source)
	source["characters"][CHAR_ID]["level"] = 99
	var parsed: Dictionary = ProfileSaveCodec.decode(ProfileSaveCodec.encode(snapshot), TEMPLATES)
	assert_true(parsed["diagnostics"].is_valid(), parsed["diagnostics"].summary())
	assert_eq(parsed["data"]["characters"][CHAR_ID]["level"], 4)
	assert_eq(parsed["data"]["characters"][CHAR_ID]["equipment"]["weapon"]["template_id"], "oak_blade")
	assert_false(parsed["data"]["characters"][CHAR_ID].has("mid_wave"))

func test_empty_missing_save_profile_is_valid_and_has_no_selected_character() -> void:
	var empty := ProfileSaveCodec.new_profile()
	assert_true(ProfileSaveCodec.validate(empty).is_valid())
	assert_eq(empty["last_character_id"], "")
	assert_true(empty["characters"].is_empty())

func test_rejects_unknown_version_and_wrong_character_selection() -> void:
	var profile := _profile()
	profile["save_version"] = 2
	assert_false(ProfileSaveCodec.validate(profile, TEMPLATES).is_valid())
	profile = _profile()
	profile["last_character_id"] = "mage_1"
	assert_true(ProfileSaveCodec.validate(profile, TEMPLATES).has_issue(ValidationResult.CODE_UNKNOWN_KIND, "last_character_id"))

func test_rejects_mixed_or_repeated_inventory_equipment_ownership() -> void:
	var profile := _profile()
	profile["characters"][CHAR_ID]["equipment"]["weapon"]["item_instance_id"] = "warrior_1#1"
	var result := ProfileSaveCodec.validate(profile, TEMPLATES)
	assert_true(result.has_code(ValidationResult.CODE_DUPLICATE_ID))
	profile = _profile()
	profile["characters"][CHAR_ID]["equipment"]["helmet"] = {"item_instance_id": "warrior_1#2", "template_id": "oak_blade"}
	assert_true(ProfileSaveCodec.validate(profile, TEMPLATES).has_code(ValidationResult.CODE_UNKNOWN_KIND))

func test_load_drops_invalid_equipment_entry_with_notice_and_keeps_other_character_state() -> void:
	var profile := _profile()
	profile["characters"][CHAR_ID]["equipment"]["helmet"] = {"item_instance_id": "warrior_1#3", "template_id": "hat"}
	var encoded := JSON.stringify(profile)
	var decoded: Dictionary = ProfileSaveCodec.decode(encoded, {"rust_blade": "weapon", "oak_blade": "weapon", "hat": "armor"})
	assert_true(decoded["diagnostics"].is_valid(), decoded["diagnostics"].summary())
	assert_false(decoded["data"]["characters"][CHAR_ID]["equipment"].has("helmet"))
	assert_eq(decoded["data"]["characters"][CHAR_ID]["level"], 4)
	assert_eq(decoded["notices"].size(), 1)

func test_rejects_bad_progression_inventory_counter_area_and_truncation() -> void:
	var profile := _profile()
	profile["characters"][CHAR_ID]["next_wave"] = 31
	profile["characters"][CHAR_ID]["item_counter"] = 0
	profile["characters"][CHAR_ID]["area_unlocks"] = ["unknown"]
	assert_false(ProfileSaveCodec.validate(profile, TEMPLATES).is_valid())
	var decoded: Dictionary = ProfileSaveCodec.decode("{ \"save_version\":")
	assert_false(decoded["diagnostics"].is_valid())

func test_version_one_rejects_mid_wave_extra_state_and_inconsistent_unlock_checkpoint() -> void:
	var profile := _profile()
	profile["characters"][CHAR_ID]["active_enemies"] = ["enemy_1"]
	assert_true(ProfileSaveCodec.validate(profile, TEMPLATES).has_code(ValidationResult.CODE_UNKNOWN_KIND))
	profile = _profile()
	profile["characters"][CHAR_ID]["conquest_complete"] = true
	assert_true(ProfileSaveCodec.validate(profile, TEMPLATES).has_issue(ValidationResult.CODE_OUT_OF_RANGE, "characters.warrior_1.area_unlocks"))
	profile = _profile()
	profile["characters"][CHAR_ID]["exp"] = 63
	assert_true(ProfileSaveCodec.validate(profile, TEMPLATES).has_issue(ValidationResult.CODE_OUT_OF_RANGE, "characters.warrior_1.exp"))

func test_all_json_integer_fields_obey_exact_safe_range_including_seed() -> void:
	var profile := _profile()
	profile["characters"][CHAR_ID]["run_seed"] = 9007199254740992
	assert_true(ProfileSaveCodec.validate(profile, TEMPLATES).has_issue(ValidationResult.CODE_OUT_OF_RANGE, "characters.warrior_1.run_seed"))
	profile["characters"][CHAR_ID]["run_seed"] = 9007199254740991
	assert_true(ProfileSaveCodec.validate(profile, TEMPLATES).is_valid())

func test_rejects_area_02_without_required_area_01_and_near_integer_fraction() -> void:
	var profile := _profile()
	profile["characters"][CHAR_ID]["area_unlocks"] = ["area_02"]
	profile["characters"][CHAR_ID]["conquest_complete"] = true
	assert_true(ProfileSaveCodec.validate(profile, TEMPLATES).has_issue(ValidationResult.CODE_OUT_OF_RANGE, "characters.warrior_1.area_unlocks"))
	profile = _profile()
	profile["characters"][CHAR_ID]["level"] = 2.999999
	assert_true(ProfileSaveCodec.validate(profile, TEMPLATES).has_issue(ValidationResult.CODE_OUT_OF_RANGE, "characters.warrior_1.level"))

func test_inventory_template_must_exist_in_validated_catalog() -> void:
	var profile := _profile()
	profile["characters"][CHAR_ID]["inventory"][0]["template_id"] = "missing_template"
	assert_true(ProfileSaveCodec.validate(profile, TEMPLATES).has_issue(ValidationResult.CODE_UNKNOWN_KIND, "characters.warrior_1.inventory[0].template_id"))


func test_malformed_or_missing_integer_fields_return_diagnostics_without_cast_errors() -> void:
	var profile := _profile()
	profile["characters"][CHAR_ID].erase("level")
	var decoded: Dictionary = ProfileSaveCodec.decode(JSON.stringify(profile), TEMPLATES)
	assert_false(decoded["diagnostics"].is_valid())
	assert_true(decoded["diagnostics"].has_issue(ValidationResult.CODE_NULL_VALUE, "characters.warrior_1.level"))

	profile = _profile()
	profile["characters"][CHAR_ID]["level"] = {"bad": 4}
	profile["characters"][CHAR_ID]["item_counter"] = {"bad": 2}
	decoded = ProfileSaveCodec.decode(JSON.stringify(profile), TEMPLATES)
	assert_false(decoded["diagnostics"].is_valid())
	assert_true(decoded["diagnostics"].has_issue(ValidationResult.CODE_OUT_OF_RANGE, "characters.warrior_1.level"))
	assert_true(decoded["diagnostics"].has_issue(ValidationResult.CODE_OUT_OF_RANGE, "characters.warrior_1.item_counter"))

	profile = _profile()
	profile["characters"][CHAR_ID]["run_seed"] = 1e100
	decoded = ProfileSaveCodec.decode(JSON.stringify(profile), TEMPLATES)
	assert_false(decoded["diagnostics"].is_valid(), "unsafe finite JSON numbers must not be converted to integers")
