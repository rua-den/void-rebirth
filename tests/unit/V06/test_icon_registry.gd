extends GutTest
## V06: one registry maps semantic ids to icons. Real art dropped into assets/ui/icons wins without
## code changes, and every unknown id still shows a placeholder.

const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")
const PackPopup = preload("res://game/presentation/screens/inventory/pack_popup.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")


func _exists_only(paths: Array[String]) -> Callable:
	return func(path: String) -> bool: return paths.has(path)


func test_chain_for_a_skill_goes_family_glyph_then_role_then_generic() -> void:
	assert_eq(Registry.chain("skill_sword_active"),
		PackedStringArray(["skill_sword_active", "weapon_sword", "role_active", "generic"]))
	assert_eq(Registry.chain("skill_slingshot_normal"),
		PackedStringArray(["skill_slingshot_normal", "weapon_slingshot", "role_normal", "generic"]))
	assert_eq(Registry.chain("stat_max_hp"), PackedStringArray(["stat_max_hp", "max_hp", "hp", "generic"]))
	assert_eq(Registry.chain("never_heard_of_it"), PackedStringArray(["never_heard_of_it", "generic"]))
	assert_eq(Registry.chain(""), PackedStringArray(["generic"]))


func test_exact_id_art_outranks_the_placeholder_and_png_outranks_svg() -> void:
	var dir := Registry.ICON_DIR
	var exists := _exists_only([dir + "/icon_weapon_dagger.svg", dir + "/skill_dagger_active.svg"])
	assert_eq(Registry.resolve_path("skill_dagger_active", exists), dir + "/skill_dagger_active.svg",
		"an exact-id file replaces the placeholder with no code change")
	exists = _exists_only([dir + "/icon_weapon_dagger.svg", dir + "/skill_dagger_active.svg", dir + "/skill_dagger_active.png"])
	assert_eq(Registry.resolve_path("skill_dagger_active", exists), dir + "/skill_dagger_active.png")
	exists = _exists_only([dir + "/icon_skill_dagger_active.png", dir + "/icon_skill_dagger_active.svg"])
	assert_eq(Registry.resolve_path("skill_dagger_active", exists), dir + "/icon_skill_dagger_active.png",
		"the icon_ prefix convention works too")


func test_missing_exact_art_falls_back_to_the_family_glyph_then_the_role_then_generic() -> void:
	var dir := Registry.ICON_DIR
	assert_eq(Registry.resolve_path("skill_wand_passive", _exists_only([dir + "/icon_weapon_wand.svg", dir + "/icon_role_passive.svg", dir + "/icon_generic.svg"])),
		dir + "/icon_weapon_wand.svg")
	assert_eq(Registry.resolve_path("skill_wand_passive", _exists_only([dir + "/icon_role_passive.svg", dir + "/icon_generic.svg"])),
		dir + "/icon_role_passive.svg")
	assert_eq(Registry.resolve_path("skill_wand_passive", _exists_only([dir + "/icon_generic.svg"])), dir + "/icon_generic.svg")
	assert_eq(Registry.resolve_path("skill_wand_passive", _exists_only([])), "", "no files at all is reported, not invented")


func test_shipped_placeholders_exist_for_every_icon_the_hud_and_menu_ask_for() -> void:
	var ids: Array[String] = ["hp", "exp", "enemy", "boss", "wave", "chest", "pack", "leave", "return_to_menu", "retry", "play", "pause",
		"speed", "lock", "points", "warning", "item", "generic", "currency_gold", "currency_cogs",
		"attr_str", "attr_agi", "attr_vit", "attr_int", "role_normal", "role_active", "role_passive",
		"stat_max_hp", "stat_physical_atk", "stat_magic_atk", "stat_physical_def", "stat_magic_def"]
	for family: String in Registry.FAMILIES:
		ids.append(Registry.weapon_id(StringName(family)))
		for role: String in Registry.ROLES:
			ids.append(Registry.skill_id(StringName(family), StringName(role)))
	for id: String in ids:
		assert_ne(Registry.resolve_path(id), "", "placeholder for " + id)
		assert_not_null(Registry.texture(id), "texture for " + id)


func test_unknown_id_still_returns_the_generic_placeholder_texture() -> void:
	var unknown := Registry.texture("definitely_not_an_icon")
	assert_not_null(unknown)
	assert_same(unknown, Registry.texture("generic"))
	assert_same(Widgets.icon("definitely_not_an_icon"), unknown, "Widgets.icon goes through the registry")


func test_skill_and_template_helpers() -> void:
	assert_eq(Registry.skill_id(&"dagger", &"active"), "skill_dagger_active")
	assert_eq(Registry.weapon_id(&"gloves"), "weapon_gloves")
	assert_eq(Registry.family_of_template("w2_trial_v2_slingshot"), "slingshot")
	assert_eq(Registry.family_of_template("sword"), "sword")
	assert_eq(Registry.family_of_template("patched_hide"), "")


func test_each_family_has_a_distinct_weapon_glyph() -> void:
	var seen := {}
	for family: String in Registry.FAMILIES:
		var path := Registry.resolve_path(Registry.weapon_id(StringName(family)))
		assert_false(seen.has(path), "%s has its own glyph" % family)
		seen[path] = true

func test_runtime_icon_paths_cover_preferred_icons_and_rank_i_atlas() -> void:
	var ids := ["attr_str", "attr_agi", "attr_vit", "attr_int", "points", "hp", "exp", "sword",
		"staff", "speed", "enemy", "boss", "warning", "role_normal", "role_active", "role_passive",
		"bag", "equip", "discard", "play", "pause", "retry", "leave", "lock", "currency_gold", "currency_cogs"]
	for slot: StringName in V101ItemTemplate.SLOT_ORDER:
		ids.append("slot_" + String(slot))
	for family: String in Registry.FAMILIES:
		for role: String in Registry.ROLES:
			ids.append(Registry.skill_id(StringName(family), StringName(role)))
	assert_eq(ids.size(), 79)
	for id: String in ids:
		var family := StringName(id.trim_prefix("skill_").rsplit("_", true, 1)[0])
		if id.begins_with("skill_") and family in V101ItemTemplate.RANK_I_WEAPON_FAMILIES:
			assert_eq(Registry.resolve_path(id), V101TierArt.icon(V101TierArt.weapon(V101TierArt.weapon_id(family, 2))).resource_path)
		else:
			assert_eq(Registry.resolve_path(id), "%s/%s.png" % [Registry.ICON_DIR, id])
		assert_not_null(Registry.texture(id), id)


func test_weapon_family_glyph_is_exact_pack_texture_not_a_stat_motif() -> void:
	for family: String in Registry.FAMILIES:
		var id := StringName(family)
		var tier := 2 if id in V101ItemTemplate.RANK_I_WEAPON_FAMILIES else 1
		var template := V101RustEquipmentContent.template_id(id, false, tier) if tier == 2 else V101W2WeaponVisuals.trial_template_id(id)
		var entry := PackPopup.View._typed_look({"template_id": template, "tier": tier}, "weapon")
		var gear: Control = GearIcon.create(entry, 32.0)
		add_child_autofree(gear)
		var pack_texture: Texture2D = gear.registered_icon_texture()
		assert_not_null(pack_texture, family)
		assert_same(Registry.texture(Registry.weapon_id(id)), pack_texture)
	assert_ne(Registry.texture("stat_physical_atk"), Registry.texture("weapon_sword"))
	assert_ne(Registry.texture("stat_magic_atk"), Registry.texture("weapon_wand"))


func test_weapon_hud_uses_distinct_role_art_for_all_fifteen_families() -> void:
	var seen := {}
	for family: String in Registry.FAMILIES:
		for role: String in Registry.ROLES:
			var id := Registry.skill_id(StringName(family), StringName(role))
			var image := Registry.texture(id)
			assert_true(image is CompressedTexture2D, id)
			assert_same(image, Registry.texture(id))
			assert_ne(image, Registry.texture(Registry.weapon_id(StringName(family))))
			assert_false(seen.has(image.get_rid()), id)
			seen[image.get_rid()] = true
	assert_eq(seen.size(), 45)


func test_all_weapon_skills_have_distinct_production_art() -> void:
	var pixels := {}
	for family in Registry.FAMILIES:
		for role in Registry.ROLES:
			var id := "skill_%s_%s" % [family, role]
			var texture := Registry.texture(id)
			assert_not_null(texture, id)
			if texture == null:
				continue
			assert_eq(texture.resource_path, "res://assets/ui/skills/%s.png" % id)
			assert_same(texture, Registry.texture(id))
			var image := texture.get_image()
			assert_true(image.has_mipmaps(), id)
			assert_false(pixels.has(image.get_data()), id)
			pixels[image.get_data()] = true
	assert_eq(pixels.size(), 45)
	assert_null(Registry.SkillGlyphs.weapon_texture("skill_../invalid"))
