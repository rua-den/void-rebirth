extends GutTest
## W2_WEARABLE_VERTICAL_SLICE "Product appearance": exact id/tier/slot art
## binding, byte-exact assets, names, icons, compare and drop feedback.

const Wearables = preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")
const PackPopup = preload("res://game/presentation/screens/inventory/pack_popup.gd")
const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")
const Chips = preload("res://game/presentation/hud/toast_chips.gd")
const Strip = preload("res://game/presentation/hud/toast_strip.gd")
const MenuScreen = preload("res://game/presentation/screens/menu/menu_screen.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")

const HASHES := {
	"helmet_atlas": "2de9ac9152760c23118b221dcc99e36cb9a979b3fcf5322de2b0c8a2f93d709b",
	"helmet_icon": "5b475afd50e2151f236d7f24ac2fb1a1ba81852df1e3ca9b71b535617cf793c0",
	"chest_atlas": "67267c48e116a3dddd8e0340ffe79ac3cd027624c42e4daafc5c558ab9d5ab76",
	"chest_icon": "4f3d082c44a150dcef4460e1f9e44171b368d07824e66fdc5baf6fb39295c712",
	"pants_atlas": "4e69c24cc4c14c3bdee7936e89a6c78bceadbcdbb9837e700e59d82240655fb7",
	"pants_icon": "30a08098b8db8229e874a622d63e4ea7cd7880dd3847904244336882a14ee413",
	"gloves_atlas": "a0e8bb4636632b5ef0097a8c6dffd465f5512205287a981a18911c6619f63d17",
	"gloves_icon": "6f6d4437b9af508d2aa42327a10ab9b0a78eb4d66eb93d6b50e85e0d74327bc8",
	"boots_atlas": "c67146e74648cd942180503b75f825506d59e8115ed469ec6efdc84d6a659eab",
	"boots_icon": "4539b85fd69a36c88fbc0b761303371557ec3cee93c69eeaf810d7f9811f597b",
	"necklace_icon": "ff36848ca8e312fd99c76ecd85d49414ccb1128b81ba350c97d83cb6b032bfca",
	"ring_icon": "47a7f89058acfe5ae950a98b5886d8578c693506c286df6a66c5f538f8338ab5",
}


static func _row(slot: String, value: int = 5, quality: String = "silver", id: String = "item_7") -> Dictionary:
	return {"item_instance_id": id, "template_id": "w2_wear_t1_" + slot, "slot_id": slot,
		"weapon_family": "", "tier": 1, "quality_id": quality, "affixes": [],
		"main_rolls": [{"stat_id": "max_hp", "kind": "flat", "value": value, "affix_id": ""}]}


func test_asset_bytes_match_the_reviewed_revisions() -> void:
	for stem: String in HASHES:
		assert_eq(FileAccess.get_sha256(Wearables.DIR + stem + ".png"), HASHES[stem], stem)


func test_every_slot_binds_its_own_icon_and_name() -> void:
	var names: Array[String] = []
	for slot: StringName in Wearables.SLOTS:
		var id := Wearables.template_id(slot)
		assert_eq(String(id), "w2_wear_t1_" + String(slot))
		var icon := Wearables.icon(id, 1, slot)
		assert_eq(icon.resource_path, Wearables.DIR + String(slot) + "_icon.png")
		assert_eq(icon.get_size(), Vector2(128, 128))
		var entry := PackPopup.View._typed_look(_row(String(slot)), String(slot))
		assert_eq(entry.display_name, Wearables.NAMES[slot])
		assert_eq(PackPopup.View._typed_name(id), Wearables.NAMES[slot])
		var node: Control = autofree(GearIcon.create(entry, 40.0))
		assert_same(node.call("registered_icon_texture"), icon)
		assert_eq(node.call("placeholder_text"), "")
		assert_eq(node.call("plate_edge"), GearIcon.QUALITY_TINTS["silver"])
		names.append(entry.display_name)
	assert_eq(names, ["Helmet", "Chest Armor", "Pants", "Armor Gloves", "Boots", "Necklace", "Ring"] as Array[String])


func test_mismatched_id_tier_or_slot_never_binds_art() -> void:
	for slot: StringName in Wearables.SLOTS:
		var id := Wearables.template_id(slot)
		var other: StringName = &"ring" if slot != &"ring" else &"helmet"
		assert_null(Wearables.icon(id, 2, slot), "tier 2")
		assert_null(Wearables.icon(id, 0, slot))
		assert_null(Wearables.icon(id, 1, other), "wrong slot")
		assert_null(Wearables.icon(id, 1, &"weapon"))
		assert_true(Wearables.parts(id, 2, slot).is_empty())
		assert_true(Wearables.parts(id, 1, other).is_empty())
	for bad: StringName in [&"", &"w2_wear_t2_helmet", &"w2_wear_helmet", &"w1_helmet", &"Helmet",
			&"w2_wear_t1_helmet_gold"]:
		assert_null(Wearables.icon(bad, 1, &"helmet"), String(bad))
		assert_true(Wearables.parts(bad, 1, &"helmet").is_empty())
	var row := _row("helmet")
	assert_true(Wearables.matches_row(row, &"helmet"))
	for change: Array in [["tier", 2], ["tier", "1"], ["slot_id", "chest"], ["weapon_family", "gloves"],
			["template_id", "w2_wear_t1_chest"]]:
		var bad_row := row.duplicate()
		bad_row[change[0]] = change[1]
		assert_false(Wearables.matches_row(bad_row, &"helmet"), str(change))
		assert_false(GearDisplay.from_equipment({"helmet": bad_row}).has(&"helmet"), str(change))
	assert_false(Wearables.matches_row("w2_wear_t1_helmet", &"helmet"))
	var looks := GearDisplay.from_equipment({"helmet": row})
	assert_eq(looks[&"helmet"].template_id, &"w2_wear_t1_helmet")
	assert_eq(GearDisplay.from_equipment({}).size(), 3, "No wearable entry without a row.")


func test_icon_only_slots_have_no_overlay_and_name_never_selects_art() -> void:
	for slot: StringName in [&"necklace", &"ring"]:
		assert_true(Wearables.parts(Wearables.template_id(slot), 1, slot).is_empty())
	var named := {"template_id": "w2_other", "slot_id": "helmet", "tier": 1, "name": "Helmet",
		"quality_id": "gold"}
	var entry := PackPopup.View._typed_look(named, "helmet")
	var node: Control = autofree(GearIcon.create(entry, 40.0))
	assert_null(node.call("registered_icon_texture"))


func test_armor_gloves_are_never_the_weapon_family() -> void:
	assert_eq(Registry.family_of_template("w2_wear_t1_gloves"), "")
	assert_eq(Registry.family_of_template("w2_trial_v2_gloves"), "gloves")
	var menu: Control = autofree(MenuScreen._gear_tile(Widgets.new(), "gloves", _row("gloves")))
	assert_eq(menu.tooltip_text, "Gloves: Armor Gloves (Silver)")
	var icons := menu.find_children("*", "Control", true, false).filter(
		func(node: Node) -> bool: return node.has_method("registered_icon_texture"))
	assert_eq(icons.size(), 1)
	assert_same(icons[0].call("registered_icon_texture"), Wearables.icon(&"w2_wear_t1_gloves", 1, &"gloves"))


func test_upgrade_cue_needs_same_slot_and_no_lower_stat() -> void:
	var worn := _row("helmet", 5, "bronze", "item_1")
	assert_true(PackPopup.is_upgrade(_row("helmet", 6), worn))
	assert_false(PackPopup.is_upgrade(_row("helmet", 5), worn), "equal")
	assert_false(PackPopup.is_upgrade(_row("helmet", 4), worn))
	assert_false(PackPopup.is_upgrade(_row("chest", 99), worn), "other slot")
	assert_false(PackPopup.is_upgrade(_row("helmet", 99), {}), "nothing equipped")
	var traded := _row("helmet", 9)
	traded["main_rolls"] = [{"stat_id": "physical_def", "kind": "flat", "value": 9, "affix_id": ""}]
	assert_false(PackPopup.is_upgrade(traded, worn), "trade-off")


func test_drop_chip_uses_exact_art_quality_and_readable_name() -> void:
	var model := Chips.new()
	var art := Wearables.icon(&"w2_wear_t1_boots", 1, &"boots")
	model.push_reward(0, 100, 100, {"id": "item_9", "family": "", "name": "Boots", "worn": true, "icon": art}, 0, 0)
	var before := model.revision()
	model.resolve_qualities([{"item_instance_id": "item_8", "quality_id": "gold"}])
	assert_eq(model.revision(), before, "another item teaches nothing")
	model.resolve_qualities([{"item_instance_id": "item_9", "quality_id": "gold"}])
	assert_eq(model.revision(), before + 1)
	var chip: Dictionary = model.view(1)["item0"]
	assert_same(chip["texture"], art)
	assert_eq(chip["frame"], GearIcon.QUALITY_TINTS["gold"])
	assert_string_contains(model.plain_text(), "Found Boots (Gold)")
	var strip: Control = add_child_autofree(Strip.new())
	strip.call("show_chips", model.view(1), model.plain_text(), 1.0)
	var panel: PanelContainer = strip.call("slot_node", "item0")
	assert_true(panel.has_theme_stylebox_override(&"panel"))
	assert_true(panel.find_children("*", "TextureRect", true, false)[0].texture == art)
	assert_lte(panel.get_combined_minimum_size().y, Strip.CHIP_HEIGHT, "The tinted chip is not clipped.")
	model.clear()
	model.push_reward(10000, 100, 100, {"id": "item_10", "family": "sword", "name": "Sword"}, 0, 0)
	strip.call("show_chips", model.view(10001), model.plain_text(), 1.0)
	var plain := panel.get_theme_stylebox(&"panel") as StyleBoxFlat
	assert_not_null(plain)
	if plain != null:
		assert_eq(plain.get_border_width_min(), 0, "stale tint is cleared: a chip has no frame of its own")


func test_legacy_row_without_quality_does_not_restart_the_toast() -> void:
	var model := Chips.new()
	model.push_reward(0, 100, 100, {"id": "item_9", "family": "sword", "name": "Sword"}, 0, 0)
	var before := model.revision()
	model.resolve_qualities([{"item_instance_id": "item_9"}])
	model.resolve_qualities([{"item_instance_id": "item_9", "quality_id": ""}])
	assert_eq(model.revision(), before)
	assert_false(model.view(1)["item0"].has("frame"))


func test_weapon_icons_carry_the_quality_frame_in_pack_and_menu() -> void:
	var id := String(V101W2WeaponVisuals.trial_template_id(&"sword"))
	var row := {"item_instance_id": "item_2", "template_id": id, "slot_id": "weapon", "weapon_family": "sword",
		"tier": 1, "quality_id": "gold"}
	var pack: Control = autofree(GearIcon.create(PackPopup.View._typed_look(row, "weapon"), 40.0))
	assert_eq(pack.call("plate_edge"), GearIcon.QUALITY_TINTS["gold"])
	var menu: Control = autofree(MenuScreen._gear_tile(Widgets.new(), "weapon", row))
	var icons := menu.find_children("*", "Control", true, false).filter(
		func(node: Node) -> bool: return node.has_method("plate_edge"))
	assert_eq(icons[0].call("plate_edge"), GearIcon.QUALITY_TINTS["gold"])
