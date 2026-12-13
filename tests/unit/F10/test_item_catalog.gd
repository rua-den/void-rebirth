extends GutTest
## D08 item table and D09 modifier shape.


func _mods(id: StringName) -> Array:
	var out: Array = []
	for m: ItemModifier in ItemCatalog.fixture().find_template(id).modifiers:
		out.append([m.stat, m.kind, m.value])
	return out


func test_nine_templates_match_d08() -> void:
	var catalog: ItemCatalog = ItemCatalog.fixture()
	assert_eq(catalog.templates.size(), 9)
	assert_true(catalog.validate().is_valid())
	assert_eq(_mods(&"rusted_blade"), [[&"attack", &"flat", 5]])
	assert_eq(_mods(&"patched_hide"), [[&"max_hp", &"flat", 30], [&"defense", &"flat", 1]])
	assert_eq(_mods(&"bone_charm"), [[&"max_hp", &"pct", 5]])
	assert_eq(_mods(&"iron_falchion"), [[&"attack", &"flat", 12]])
	assert_eq(_mods(&"ironbound_mail"), [[&"max_hp", &"flat", 70], [&"defense", &"flat", 3]])
	assert_eq(_mods(&"ember_sigil"), [[&"attack", &"pct", 8]])
	assert_eq(_mods(&"warden_edge"), [[&"attack", &"flat", 22], [&"attack", &"pct", 10]])
	assert_eq(_mods(&"hollow_plate"), [[&"max_hp", &"flat", 130], [&"defense", &"flat", 6], [&"max_hp", &"pct", 10]])
	assert_eq(_mods(&"void_shard"), [[&"attack", &"pct", 12], [&"max_hp", &"pct", 8]])


func test_slots_and_tiers() -> void:
	var catalog: ItemCatalog = ItemCatalog.fixture()
	var expected: Dictionary = {
		&"rusted_blade": [&"weapon", 1], &"patched_hide": [&"armor", 1], &"bone_charm": [&"trinket", 1],
		&"iron_falchion": [&"weapon", 2], &"ironbound_mail": [&"armor", 2], &"ember_sigil": [&"trinket", 2],
		&"warden_edge": [&"weapon", 3], &"hollow_plate": [&"armor", 3], &"void_shard": [&"trinket", 3],
	}
	for id: StringName in expected.keys():
		var template: ItemTemplate = catalog.find_template(id)
		assert_eq([template.slot, template.tier], expected[id], String(id))


func test_validation_reports_without_repair() -> void:
	var catalog := ItemCatalog.fixture()
	catalog.templates[0].slot = &"helm"
	catalog.templates[1].modifiers[0].kind = &"mult"
	catalog.templates[2].modifiers[0].value = 0
	catalog.templates[3].template_id = catalog.templates[4].template_id
	var result: ValidationResult = catalog.validate()
	assert_true(result.has_issue(ValidationResult.CODE_UNKNOWN_KIND, "templates[0].slot"))
	assert_true(result.has_issue(ValidationResult.CODE_UNKNOWN_KIND, "templates[1].modifiers[0].kind"))
	assert_true(result.has_issue(ValidationResult.CODE_NOT_POSITIVE, "templates[2].modifiers[0].value"))
	assert_true(result.has_issue(ValidationResult.CODE_DUPLICATE_ID, "templates[4].template_id"))
	assert_eq(catalog.templates[0].slot, &"helm")


func test_unknown_template_lookup() -> void:
	assert_null(ItemCatalog.fixture().find_template(&"nope"))
	assert_false(ItemCatalog.fixture().has_template(&""))
