extends GutTest
## Real alternate area template IDs; 35 unique appearances do not erase the
## 100 currently legal item template contracts. No save mutations.
const Wearables := preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")

func test_exact_legal_catalog_and_look_identity() -> void:
	var diag := ValidationResult.new()
	var catalog := V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	assert_true(diag.is_valid())
	var seen := {}
	for family: StringName in V101ItemTemplate.weapon_families():
		if V101ItemTemplate.TRIAL_FAMILIES.has(family):
			_weapon(catalog, seen, V101W2TrialWeaponDefinitions.schema2_template_id(family), family, 1)
		_weapon(catalog, seen, V101CinderEquipmentContent.template_id(family), family, 2)
		_weapon(catalog, seen, V101AbbeyEquipmentContent.template_id(family), family, 2)
		_weapon(catalog, seen, V101RustEquipmentContent.template_id(family, false, 2), family, 2)
		_weapon(catalog, seen, V101RustEquipmentContent.template_id(family, false, 3), family, 3)
	assert_eq(seen.size(), 65)
	for slot: StringName in Wearables.SLOTS:
		var templates := [V101W2WearableContent.template_id(slot),
			V101CinderEquipmentContent.template_id(slot, true), V101AbbeyEquipmentContent.template_id(slot, true),
			V101RustEquipmentContent.template_id(slot, true, 2), V101RustEquipmentContent.template_id(slot, true, 3)]
		for index: int in templates.size():
			var id: StringName = templates[index]
			var tier := 1 if index == 0 else (3 if index == 4 else 2)
			assert_false(seen.has(id), String(id))
			seen[id] = true
			var t: V101ItemTemplate = catalog.get(id)
			assert_not_null(t, String(id))
			if t == null:
				continue
			assert_eq(t.slot_id, slot)
			assert_eq(t.weapon_family_id, &"")
			assert_eq(t.tier, tier)
			assert_true(t.is_eligible(&"base" if tier == 1 else &"warrior", &"base" if tier == 1 else &"rank_1", [0,1,30,55][tier]))
			assert_not_null(Wearables.icon(id, tier, slot), String(id))
			assert_eq(not Wearables.parts(id, tier, slot).is_empty(), Wearables.WORN_SLOTS.has(slot), String(id))
	assert_eq(seen.size(), 100)

func _weapon(catalog: Dictionary, seen: Dictionary, id: StringName, family: StringName, tier: int) -> void:
	assert_false(seen.has(id), String(id))
	seen[id] = true
	var t: V101ItemTemplate = catalog.get(id)
	assert_not_null(t, String(id))
	if t == null:
		return
	assert_eq(t.slot_id, &"weapon")
	assert_eq(t.weapon_family_id, family)
	assert_eq(t.tier, tier)
	var c: StringName = &"base" if tier == 1 else V101ItemTemplate.FAMILY_CLASSES[family]
	assert_true(t.is_eligible(c, &"base" if tier == 1 else &"rank_1", [0,1,30,55][tier]), String(id))
	var look := V101W2WeaponVisuals.find_trial_look(id, family, &"weapon")
	assert_false(V101W2WeaponVisuals.registered_trial(look).is_empty(), String(id))
