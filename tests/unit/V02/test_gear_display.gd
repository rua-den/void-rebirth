extends GutTest
## V02 display mapping (pure) and rig gear application: nine templates, defaults, fallbacks,
## swap/unequip without stale layers, mounts retained through poses.

const Support = preload("res://tests/unit/V01/rig_support.gd")
const WEAPONS: Array[StringName] = [&"rusted_blade", &"iron_falchion", &"warden_edge"]
const ARMORS: Array[StringName] = [&"patched_hide", &"ironbound_mail", &"hollow_plate"]
const TRINKETS: Array[StringName] = [&"bone_charm", &"ember_sigil", &"void_shard"]


func _equipment(id: StringName, slot: StringName) -> Dictionary:
	return {String(slot): {"item_instance_id": "i_0001", "template_id": String(id)}}


func test_all_nine_catalog_ids_map_to_distinct_original_displays() -> void:
	var catalog: ItemCatalog = ItemCatalog.fixture()
	var names: Dictionary = {}
	var icons: Dictionary = {}
	assert_eq(GearDisplay.known_ids().size(), 9)
	for template: ItemTemplate in catalog.templates:
		assert_true(GearDisplay.is_known(template.template_id), "%s is mapped" % template.template_id)
		var entry: GearDisplay.Entry = GearDisplay.describe(template.template_id)
		assert_true(entry.known)
		assert_eq(entry.template_id, template.template_id)
		assert_eq(entry.slot, template.slot, "%s display slot matches the catalog slot" % template.template_id)
		assert_eq(entry.tier, template.tier, "%s display tier matches the catalog tier" % template.template_id)
		assert_ne(entry.display_name, "")
		assert_ne(entry.description, "")
		assert_ne(entry.icon_key, &"")
		assert_false(names.has(entry.display_name), "names are unique")
		assert_false(icons.has(entry.icon_key), "icon keys are unique")
		names[entry.display_name] = true
		icons[entry.icon_key] = true
	assert_eq(names.size(), 9)


func test_display_names_follow_the_template_ids_without_renaming_items() -> void:
	assert_eq(GearDisplay.describe(&"rusted_blade").display_name, "Rusted Blade")
	assert_eq(GearDisplay.describe(&"warden_edge").display_name, "Warden Edge")
	assert_eq(GearDisplay.describe(&"hollow_plate").display_name, "Hollow Plate")
	assert_eq(GearDisplay.describe(&"void_shard").display_name, "Void Shard")


func test_weapon_forms_differ_per_class_so_mages_keep_staves() -> void:
	for id: StringName in WEAPONS:
		var entry: GearDisplay.Entry = GearDisplay.describe(id)
		assert_ne(entry.form_for(&"warrior"), entry.form_for(&"mage"), "%s has distinct Warrior and Mage forms" % id)
		assert_string_contains(entry.form_for(&"mage"), "staff")


func test_tier_progression_is_ordered_per_slot() -> void:
	for group: Array[StringName] in [WEAPONS, ARMORS, TRINKETS]:
		for i: int in group.size():
			assert_eq(GearDisplay.describe(group[i]).tier, i + 1)
	assert_eq(GearDisplay.default_for(GearDisplay.SLOT_WEAPON).tier, 0)


func test_empty_unknown_and_malformed_equipment_fall_back_to_defaults() -> void:
	var cases: Array[Dictionary] = [
		{},
		{"weapon": {"template_id": "does_not_exist"}},
		{"weapon": {}},
		{"weapon": "rusted_blade"},
		{"weapon": null},
		{"armor": {"template_id": 42}},
		{"weapon": {"template_id": "hollow_plate"}},
		{"shield": {"template_id": "warden_edge"}},
	]
	for equipment: Dictionary in cases:
		var result: Dictionary[StringName, GearDisplay.Entry] = GearDisplay.from_equipment(equipment)
		assert_eq(result.size(), 3, "every slot is always resolved")
		for slot: StringName in GearDisplay.SLOTS:
			assert_eq(result[slot].tier, 0, "%s falls back to the default look for %s" % [equipment, slot])
			assert_false(result[slot].known)
			assert_eq(result[slot].slot, slot)


func test_unknown_id_is_reported_as_unknown_with_the_slot_default() -> void:
	var entry: GearDisplay.Entry = GearDisplay.describe(&"mystery", GearDisplay.SLOT_ARMOR)
	assert_false(entry.known)
	assert_eq(entry.slot, GearDisplay.SLOT_ARMOR)
	assert_eq(entry.template_id, &"mystery")
	assert_true(entry.is_default())


func test_from_equipment_does_not_mutate_its_input_and_accepts_both_key_types() -> void:
	var equipment: Dictionary = {&"weapon": {"template_id": &"warden_edge"}, "armor": {"template_id": "ironbound_mail"}}
	var copy: Dictionary = equipment.duplicate(true)
	var result: Dictionary[StringName, GearDisplay.Entry] = GearDisplay.from_equipment(equipment)
	assert_eq(equipment, copy)
	assert_eq(result[&"weapon"].template_id, &"warden_edge")
	assert_eq(result[&"armor"].template_id, &"ironbound_mail")
	assert_eq(result[&"trinket"].tier, 0)


func test_rig_maps_every_template_for_both_classes() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var rig: PlayerRig = autofree(Support.make(class_id))
		for group: Array[StringName] in [WEAPONS, ARMORS, TRINKETS]:
			for id: StringName in group:
				var slot: StringName = GearDisplay.describe(id).slot
				rig.apply_equipment(_equipment(id, slot))
				assert_eq(rig.gear_entry(slot).template_id, id, "%s shows %s" % [class_id, id])
				for other: StringName in GearDisplay.SLOTS:
					if other != slot:
						assert_eq(rig.gear_entry(other).tier, 0, "only the %s slot changed" % slot)
		var weapon: Node2D = rig.find_child("WeaponGear", true, false)
		rig.apply_equipment({"weapon": {"template_id": "rusted_blade"}})
		var short: float = weapon.tip_length()
		rig.apply_equipment({"weapon": {"template_id": "warden_edge"}})
		assert_gt(weapon.tip_length(), short, "%s: the top-tier weapon is visibly larger" % class_id)


func test_tiers_change_the_actual_glyph_look_not_only_a_label() -> void:
	var rig: PlayerRig = autofree(Support.make(&"warrior"))
	var seen: Dictionary = {}
	for id: StringName in ARMORS:
		rig.apply_equipment(_equipment(id, GearDisplay.SLOT_ARMOR))
		for part_name: StringName in [&"BodyGear", &"FrontShoulderGear", &"FrontArmGear", &"FrontLegGear"]:
			var glyph: Node = rig.find_child(String(part_name), true, false)
			assert_eq(glyph.look.template_id, id, "%s receives %s" % [part_name, id])
		var palette: Color = rig.find_child("BodyGear", true, false).look.primary
		assert_false(seen.has(palette), "armor palettes are distinct")
		seen[palette] = true
	assert_eq(rig.find_child("BackFoot", true, false).look.template_id, &"hollow_plate", "boots follow the armor set")


func test_swap_and_unequip_leave_no_stale_layer() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var rig: PlayerRig = autofree(Support.make(class_id))
		var node_count: int = rig.find_children("*", "", true, false).size()
		var full: Dictionary = {
			"weapon": {"template_id": "warden_edge"},
			"armor": {"template_id": "hollow_plate"},
			"trinket": {"template_id": "void_shard"},
		}
		rig.apply_equipment(full)
		assert_eq(rig.gear_entry(&"trinket").template_id, &"void_shard")
		rig.apply_equipment({"weapon": {"template_id": "rusted_blade"}, "armor": {"template_id": "hollow_plate"}})
		assert_eq(rig.gear_entry(&"weapon").template_id, &"rusted_blade", "swap replaces the weapon")
		assert_eq(rig.gear_entry(&"trinket").tier, 0, "the missing trinket slot is unequipped, not remembered")
		assert_eq(rig.gear_entry(&"armor").template_id, &"hollow_plate")
		rig.apply_equipment({})
		for slot: StringName in GearDisplay.SLOTS:
			assert_eq(rig.gear_entry(slot).tier, 0)
		for glyph: Node in rig.find_children("*", "Node2D", true, false):
			if "look" in glyph and glyph.look != null:
				assert_eq(glyph.look.tier, 0, "%s shows the default look after unequip" % glyph.name)
		assert_eq(rig.find_children("*", "", true, false).size(), node_count, "applying gear never adds or leaks nodes")
		for i: int in 30:
			rig.apply_equipment(full if i % 2 == 0 else {})
		assert_eq(rig.find_children("*", "", true, false).size(), node_count)


func test_gear_stays_attached_to_named_anchors_through_every_pose_and_facing() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var rig: PlayerRig = autofree(Support.make(class_id))
		rig.apply_equipment({
			"weapon": {"template_id": "iron_falchion"},
			"armor": {"template_id": "ironbound_mail"},
			"trinket": {"template_id": "ember_sigil"},
		})
		var mounts: Dictionary = {
			&"WeaponGear": &"WeaponAnchor", &"HelmetGear": &"HeadAnchor", &"TrinketGear": &"TrinketAnchor",
		}
		for pose_name: StringName in [&"idle", &"run", &"attack", &"cast", &"hurt", &"dash", &"death"]:
			rig.preview_pose(pose_name)
			Support.frames(rig, 0.3)
			Support.tick(rig, Vector2(0, 0))
			Support.tick(rig, Vector2(-2.5, 0))
			for gear: StringName in mounts:
				var node: Node = rig.find_child(String(gear), true, false)
				assert_eq(node.get_parent(), rig.anchor(mounts[gear]), "%s stays on %s during %s" % [gear, mounts[gear], pose_name])
			assert_eq(rig.find_child("BodyGear", true, false).get_parent().name, &"Torso")
			assert_eq(rig.find_child("FrontArmGear", true, false).get_parent().name, &"FrontForearm")
			assert_eq(rig.find_child("BackLegGear", true, false).get_parent().name, &"BackCalf")


func test_equipment_before_configure_does_not_crash_and_defaults_apply_on_configure() -> void:
	var rig: PlayerRig = autofree(PlayerRig.new())
	rig.apply_equipment({"weapon": {"template_id": "warden_edge"}})
	assert_eq(rig.gear_entry(&"weapon").template_id, &"warden_edge", "the mapping is stored even before the rig is built")
	rig.configure(ActorRef.create(1, 1), &"warrior")
	assert_eq(rig.gear_entry(&"weapon").tier, 0, "configure starts every actor from the default class look")


func test_gear_does_not_change_the_neutral_height_or_anchors() -> void:
	var plain: PlayerRig = autofree(Support.make(&"warrior"))
	var geared: PlayerRig = autofree(Support.make(&"warrior"))
	geared.apply_equipment({"armor": {"template_id": "hollow_plate"}, "weapon": {"template_id": "warden_edge"}})
	assert_almost_eq(geared.body_height(), plain.body_height(), 0.001, "gear is cosmetic: no reach, radius or height change")
	for anchor_name: StringName in RigSpec.ANCHORS:
		assert_eq(geared.anchor(anchor_name).position, plain.anchor(anchor_name).position)
