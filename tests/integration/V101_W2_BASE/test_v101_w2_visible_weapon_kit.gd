extends GutTest
## Actual Godot nodes/textures and one solved fixture body; no combat or native claims.

const Looks = preload("res://game/presentation/characters/gear/v101_w2_weapon_visuals.gd")
const Kit = preload("res://tests/integration/V101_W2_BASE/visible_kit/w2_weapon_visible_test_kit.tscn")
const LiveRig = preload("res://game/presentation/characters/live/live_player_rig.gd")
const Classes = preload("res://game/presentation/screens/classes/class_picker.gd")
const FAMILIES: Array[StringName] = [&"sword", &"slingshot", &"wand", &"gloves", &"dagger"]
const _LOOK_NAMES := {
	&"sword": "Sunedge R03", &"slingshot": "Wooden Slingshot R02", &"wand": "Emberwood R03",
	&"gloves": "Emberguard R04", &"dagger": "Shadow Dagger R03",
}
const _ATLAS_PATHS := {
	&"sword": "res://assets/characters/equipment/w2_refresh/sunedge_r03_atlas.png",
	&"slingshot": "res://assets/characters/equipment/w2_refresh/wooden_slingshot_r02_atlas.png",
	&"wand": "res://assets/characters/equipment/w2_refresh/emberwood_r03_atlas.png",
	&"gloves": "res://assets/characters/equipment/w2_refresh/emberguard_gauntlets_r04_atlas.png",
	&"dagger": "res://assets/characters/equipment/w2_refresh/shadow_dagger_r03_atlas.png",
}
const _ATLAS_HASHES := {
	&"sword": "9a113d13f960c87b07d7189789989f3baeb24e3ef7312c155b9698c66e02290a",
	&"slingshot": "033daecd282f4fafb97541d14cdae3e5905d9c67a165e211ab708db2bf8acaf5",
	&"wand": "cf0588dcaf09e1e0d2278c152524e49e20c96a4ac5a569fdc7f27d98cea4fba7",
	&"gloves": "2137d967d0370666191ce32e2a201794ad181b302d19b084b2927fd07db37a50",
	&"dagger": "bc1d6c1ec7eba278a22b0be63229c3bae1d2bbcb32bc9279a9501fd2a045ba0d",
}
const _ICON_PATHS := {
	&"sword": "res://assets/characters/equipment/w2_refresh/sunedge_r03_icon.png",
	&"slingshot": "res://assets/characters/equipment/w2_refresh/wooden_slingshot_r02_icon.png",
	&"wand": "res://assets/characters/equipment/w2_refresh/emberwood_r03_icon.png",
	&"gloves": "res://assets/characters/equipment/w2_refresh/emberguard_gauntlets_r04_icon.png",
	&"dagger": "res://assets/characters/equipment/w2_refresh/shadow_dagger_r03_icon.png",
}
const _ICON_HASHES := {
	&"sword": "54c63f359d656d655370232464133bd2d96b66a78d63229daba4449d1fdd5179",
	&"slingshot": "3b839d1e620ba59b117fdd92541c415ff1756c313d2b83cf36cec223bf066881",
	&"wand": "645c0d2e1050f21a7d6ef5b068a2929009d53fab98cd4969d0c50122f2657dd9",
	&"gloves": "114df87c5fb909fb3331678088e9e3dbc4d8d722a4e8a3d4aefea6f27d15e787",
	&"dagger": "561b629163d162e6fde22ed8e453a8bd00d3c1879e0d0cf5f0aa3b04b31e8fae",
}


func _at(size_px: Vector2i) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = size_px
	add_child_autofree(viewport)
	var kit := Kit.instantiate() as V101W2VisibleWeaponKit
	viewport.add_child(kit)
	return {"viewport": viewport, "kit": kit}


func _inside(canvas: Control, content: Rect2) -> bool:
	return canvas.get_global_rect().grow(0.1).encloses(content)


func _right_and_left_tool_positions(kit: V101W2VisibleWeaponKit, parts: Array[Sprite2D]) -> void:
	var world_right: Array[Vector2] = []
	var origin := kit.fixture_body().global_position
	for part: Sprite2D in parts:
		assert_false(part.flip_h, "Only the existing rig mirrors, not the individual sprite.")
		assert_gt(part.global_transform.determinant(), 0.0)
		world_right.append(part.to_global(Vector2(13, 7)) - origin)
	assert_true(kit.fixture_body().scale.x > 0.0)
	kit.flip_facing()
	for i: int in parts.size():
		var part := parts[i]
		assert_false(part.flip_h)
		assert_lt(part.global_transform.determinant(), 0.0)
		var point := part.to_global(Vector2(13, 7)) - origin
		assert_almost_eq(point.x, -world_right[i].x, 0.025)
		assert_almost_eq(point.y, world_right[i].y, 0.025)
	kit.flip_facing()


func test_exact_identity_map_for_five_families_without_bow_art_or_glove_armor_alias() -> void:
	var ids: Array[StringName] = []
	for family: StringName in FAMILIES:
		var id := Looks.trial_template_id(family)
		ids.append(id)
		var art := Looks.find_look(id, family, &"weapon")
		assert_not_null(art)
		assert_eq(art.template_id, StringName("w2_trial_v2_%s" % family))
		assert_eq(art.family_id, family)
		assert_eq(art.readiness, Looks.Readiness.RUNTIME_W2)
		assert_eq(art.slot_id, &"weapon")
		assert_eq(art.art_name, _LOOK_NAMES[family])
		var registered := Looks.registered_trial(art)
		assert_true(registered.get("refreshed", false))
		for role: String in ["atlas", "icon"]:
			var texture := registered.get(role) as Texture2D
			assert_not_null(texture, String(family) + " " + role)
			if texture == null:
				continue
			assert_eq(texture.resource_path, (_ATLAS_PATHS if role == "atlas" else _ICON_PATHS)[family])
			assert_eq(FileAccess.get_sha256(texture.resource_path),
				(_ATLAS_HASHES if role == "atlas" else _ICON_HASHES)[family])
	assert_eq(ids.size(), 5)
	assert_null(Looks.find_look(&"w2_trial_v2_gloves", &"gloves", &"gloves"))
	assert_null(Looks.find_look(&"w1_starter_sword", &"slingshot", &"weapon"))
	assert_null(Looks.find_look(&"w2_trial_v2_gloves", &"dagger", &"weapon"))
	assert_null(Looks.find_look(&"w2_trial_gloves", &"gloves", &"weapon"))
	assert_null(Looks.find_look(&"w2_trial_v2_bow", &"slingshot", &"weapon"))
	assert_null(Looks.find_look(&"", &"bow", &"weapon"))
	var gloves := Looks.find_look(&"w2_trial_v2_gloves", &"gloves", &"weapon")
	gloves.candidate["mounts"]["glove_r"][0] = "forearm_r"
	assert_eq(Looks.find_look(&"w2_trial_v2_gloves", &"gloves", &"weapon")
		.candidate["mounts"]["glove_r"][0], "main_hand")


func test_incomplete_or_wrong_size_refresh_falls_back_to_the_entire_stock_pair() -> void:
	var wrong_size := ImageTexture.create_from_image(Image.create(3, 2, false, Image.FORMAT_RGBA8))
	var stock_stems := {
		&"sword": "w1_r02/sunedge", &"slingshot": "w2_r01/wooden_slingshot", &"wand": "w1_r02/emberwood",
		&"gloves": "w2_r01/emberguard_gauntlets", &"dagger": "w2_r01/shadow_dagger",
	}
	for family: StringName in FAMILIES:
		var id := Looks.trial_template_id(family)
		var look := Looks.find_trial_look(id, family, &"weapon")
		var preferred: Dictionary = Looks._refresh_cache[family]
		for invalid: Dictionary in [{"atlas": preferred["atlas"]}, {"icon": preferred["icon"]},
				{"atlas": wrong_size, "icon": preferred["icon"]}, {"atlas": preferred["atlas"], "icon": wrong_size}]:
			Looks._refresh_cache[family] = invalid
			var fallback := Looks.registered_trial(look)
			assert_false(fallback.get("refreshed", false))
			for role: String in ["atlas", "icon"]:
				var texture := fallback.get(role) as Texture2D
				assert_not_null(texture)
				if texture != null:
					assert_eq(texture.resource_path,
						"res://assets/characters/equipment/%s_%s.png" % [stock_stems[family], role])
		Looks._refresh_cache[family] = preferred
		var wrong_slot := Looks.Look.new()
		wrong_slot.family_id = family
		wrong_slot.template_id = id
		wrong_slot.slot_id = &"gloves"
		assert_true(Looks.registered_trial(wrong_slot).is_empty(), "An armor slot never takes refreshed weapon art.")
	for family: StringName in [&"sword", &"wand"]:
		var legacy := Looks.find_look(StringName("w1_starter_" + String(family)), family, &"weapon")
		assert_eq(legacy.readiness, Looks.Readiness.SEALED_W1)
		assert_true(Looks.registered_trial(legacy).is_empty(), "A W1 item does not authorize W2 textures.")


func test_all_five_switch_one_actual_body_and_use_exact_mirrored_registered_mounts() -> void:
	var instance := _at(Vector2i(1280, 720))
	var kit: V101W2VisibleWeaponKit = instance.kit
	await get_tree().process_frame
	await get_tree().process_frame
	var body := kit.fixture_body()
	assert_not_null(body)
	if body == null:
		return
	var instance_id := body.get_instance_id()
	var original_pose: Dictionary = body.get_pose_data()
	assert_eq(body.get_bone_count(), 15)
	var original_count: int = body.get_mount_ids().size()
	assert_eq(original_count, 17)
	var mount := body.mount_node("main_hand") as Node2D
	var off_mount := body.mount_node("off_hand") as Node2D
	var expected_count := {&"sword": 1, &"slingshot": 1, &"wand": 1, &"gloves": 2, &"dagger": 1}
	for family: StringName in FAMILIES:
		assert_true(kit.select_family(family))
		assert_eq(kit.fixture_family(), family)
		assert_eq(kit.fixture_body().get_instance_id(), instance_id)
		assert_eq(body.get_pose_data(), original_pose, "No alternate body/pose was substituted.")
		assert_eq(body.get_mount_ids().size(), original_count)
		var parts := kit.shown_sprites()
		assert_eq(parts.size(), expected_count[family], String(family))
		if parts.size() != expected_count[family]:
			continue
		assert_not_null(kit.shown_icon())
		assert_eq(kit.shown_icon().resource_path, _ICON_PATHS[family])
		assert_eq(kit.shown_icon().get_size(), Vector2(128, 128))
		assert_eq(kit.art_error(), "")
		assert_eq(body.equipped_armor_tier(), 0)
		for part: Sprite2D in parts:
			assert_true(part.texture is AtlasTexture)
			assert_eq((part.texture as AtlasTexture).atlas.resource_path, _ATLAS_PATHS[family])
			assert_true(part.visible)
		if family == &"slingshot":
			assert_eq(kit.shown_part_ids(), ["fork"] as Array[String])
			assert_eq(parts[0].get_parent(), mount)
			assert_eq(parts[0].offset, Vector2(-52, -119))
			assert_eq((parts[0].texture as AtlasTexture).region, Rect2(0, 0, 104, 164))
			assert_false(body.weapon_node().visible, "No stock sword, staff, bow or other registered prop.")
		elif family == &"sword" or family == &"wand":
			var expected := Looks.W1_LOOKS.find_look(&"w1_starter_sword" if family == &"sword" else &"w1_starter_wand")
			assert_true(is_same(body.registered_weapon_sprite(), parts[0]))
			assert_ne((parts[0].texture as AtlasTexture).atlas, expected["atlas"])
			assert_ne(kit.shown_icon(), expected["icon"])
			assert_eq((parts[0].texture as AtlasTexture).region, expected["region"])
			assert_eq(parts[0].offset, -Vector2(expected["pivot"]))
			assert_true(parts[0].global_position.is_equal_approx(mount.global_position))
		elif family == &"gloves":
			assert_eq(kit.shown_part_ids(), ["glove_r", "glove_l"] as Array[String])
			assert_eq(parts[0].get_parent(), mount)
			assert_eq(parts[1].get_parent(), off_mount)
			assert_eq(parts[0].offset, Vector2(-89.0, -69.0))
			assert_eq(parts[1].offset, Vector2(-75.0, -69.0))
			assert_gt(parts[0].z_index, parts[1].z_index)
		else:
			assert_eq(kit.shown_part_ids(), ["dagger"] as Array[String])
			assert_eq(parts[0].get_parent(), body.weapon_node())
			assert_eq(body.weapon_node().get_parent(), mount)
			assert_true(parts[0].offset.is_equal_approx(Vector2(-47.51, -148.41)))
		_right_and_left_tool_positions(kit, parts)
	assert_false(kit.select_family(&"bow"))
	assert_eq(kit.fixture_family(), &"dagger")
	var toolbar := kit.find_child("Toolbar", true, false)
	var sling: Button
	for item: Node in toolbar.get_children():
		if item is Button and item.text == "Ná":
			sling = item
	assert_not_null(sling)
	if sling != null:
		sling.pressed.emit()
	assert_eq(kit.fixture_family(), &"slingshot")
	var flip := kit.find_child("Flip", true, false) as Button
	flip.pressed.emit()
	assert_eq((kit.find_child("Side", true, false) as Label).text, "Quay trái")
	assert_eq(kit.fixture_body().get_instance_id(), instance_id)
	await get_tree().process_frame


func test_editor_kit_fits_two_unscaled_viewports() -> void:
	for size_px: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var instance := _at(size_px)
		var kit: V101W2VisibleWeaponKit = instance.kit
		var viewport: SubViewport = instance.viewport
		var stage := kit.find_child("ActorSpace", true, false) as Control
		var source := kit.find_child("ArtSource", true, false) as Label
		for family: StringName in FAMILIES:
			assert_true(kit.select_family(family))
			await get_tree().process_frame
			await get_tree().process_frame
			assert_eq(viewport.size, size_px)
			assert_true(_inside(kit, stage.get_global_rect()), "%s left stage %s" % [size_px, stage.get_global_rect()])
			assert_true(_inside(kit, source.get_global_rect()))
			assert_gt(stage.size.y, 100.0)
			assert_true(_inside(stage, Rect2(kit.fixture_body().global_position, Vector2.ONE)))
			for sprite: Sprite2D in kit.shown_sprites():
				assert_true(_inside(stage, sprite.global_transform * sprite.get_rect()),
					"%s registered art stays inside %s preview" % [family, size_px])
			assert_true(source.text.contains("Art W2 đang dùng"))
			assert_true(source.text.contains(_LOOK_NAMES[family]))
		print("visible kit viewport=", size_px, " stage=", stage.get_global_rect(),
			" one isolated body, authored copy only")
		await get_tree().process_frame


func _equipment(template: StringName, family: StringName, row_slot: String = "weapon",
		equip_slot: String = "weapon") -> Dictionary:
	return {equip_slot: {"template_id": String(template), "weapon_family": String(family), "slot_id": row_slot}}


func _assert_live_seal(rig: LiveRig, family: StringName, refreshed: bool = true) -> void:
	var body := rig.body_renderer()
	var weapon: Node2D = body.weapon_node()
	var held: Sprite2D = body.registered_weapon_sprite()
	assert_false(body.uses_neutral_w2_weapon())
	assert_not_null(held)
	if held == null:
		return
	assert_true(held.is_visible_in_tree())
	assert_eq(held.get_parent(), weapon)
	assert_eq(weapon.get_parent(), body.mount_node("main_hand"))
	assert_eq(held.get_index(), 0, "Registered sprite layers behind the original grip cap.")
	assert_eq(held.position, Vector2.ZERO)
	assert_false(held.centered)
	assert_false(held.flip_h, "The skeleton, not the sprite, mirrors.")
	var sword := family == &"sword"
	assert_eq(held.offset, -Vector2(65.0, 237.0) if sword else -Vector2(47.03, 232.99))
	assert_eq(held.scale, Vector2(0.32, 0.523) if sword else Vector2(0.35, 0.35))
	assert_almost_eq(held.rotation_degrees, 90.0, 0.001)
	var atlas := held.texture as AtlasTexture
	assert_not_null(atlas)
	if atlas != null:
		assert_true(atlas.filter_clip)
		var legacy_path := "res://assets/characters/equipment/w1_r02/%s_atlas.png" % ("sunedge" if sword else "emberwood")
		assert_eq(atlas.atlas.resource_path, _ATLAS_PATHS[family] if refreshed else legacy_path)
		assert_eq(atlas.region, Rect2(0, 0, 125, 305) if sword else Rect2(0, 0, 96, 320))
	var cap_parent: Node = weapon if sword else weapon.get_node("Staff")
	var cap := cap_parent.get_child(5 if sword else cap_parent.get_child_count() - 1) as CanvasItem
	assert_true(cap.is_visible_in_tree(), "Original front hand cap remains visible.")
	var initially_left := rig.facing_direction() < 0.0
	var initial := held.global_transform
	assert_true(initial.determinant() < 0.0 if initially_left else initial.determinant() > 0.0,
		"Registered prop retains the committed rig facing, including a left-facing live swap.")
	var hand := body.mount_node("main_hand")
	assert_true(held.global_position.is_equal_approx(hand.global_position), "Unmirrored registration at the original grip.")
	body.set_facing_left(not initially_left)
	var opposite := held.global_transform
	assert_true(opposite.determinant() > 0.0 if initially_left else opposite.determinant() < 0.0,
		"Opposite facing genuinely reverses the held transform determinant.")
	assert_true(opposite.x.is_equal_approx(initial.x * Vector2(-1.0, 1.0)), "Mirrored registered X basis, no stretch.")
	assert_true(opposite.y.is_equal_approx(initial.y * Vector2(-1.0, 1.0)), "Mirrored registered Y basis, no stretch.")
	assert_true(held.global_position.is_equal_approx(hand.global_position), "Opposite facing also retains the grip.")
	body.set_facing_left(initially_left)
	assert_true(held.global_transform.is_equal_approx(initial), "Mirror probe leaves the original pose intact.")


func _assert_sling_on_live_body(rig: LiveRig) -> void:
	var body := rig.body_renderer()
	assert_false(body.uses_neutral_w2_weapon())
	assert_false(body.weapon_node().is_visible_in_tree(), "No borrowed sword, staff or previous sprite.")
	var fork := body.slingshot_fork()
	assert_not_null(fork)
	if fork != null:
		assert_true(fork.is_visible_in_tree())
		assert_eq(fork.get_parent(), body.mount_node("main_hand"))
		assert_true(fork.global_position.is_equal_approx(body.mount_node("main_hand").global_position))
		assert_false(fork.flip_h)
		assert_eq(FileAccess.get_sha256((fork.texture as AtlasTexture).atlas.resource_path),
			_ATLAS_HASHES[&"slingshot"])
	var sprite: Sprite2D = body.registered_weapon_sprite()
	assert_true(sprite == null or (sprite.texture == null and not sprite.is_visible_in_tree()))


func test_exact_w2_weapon_equipment_updates_the_existing_live_body_without_cross_family_props() -> void:
	var rig := LiveRig.new()
	rig.configure(ActorRef.create(1, 1), &"base")
	rig.set_typed_weapon_family(&"sword")
	rig.apply_equipment(_equipment(Looks.trial_template_id(&"sword"), &"sword"))
	add_child_autofree(rig)
	_assert_live_seal(rig, &"sword")
	var body := rig.body_renderer()
	var first_sprite := body.registered_weapon_sprite()

	# Stagger the two arena setters to check neither transitional frame can borrow a prop.
	rig.apply_equipment(_equipment(Looks.trial_template_id(&"wand"), &"wand"))
	assert_false(body.weapon_node().is_visible_in_tree(), "While the old pose holds, the new weapon waits.")
	rig.set_typed_weapon_family(&"wand")
	_assert_live_seal(rig, &"wand")
	assert_same(body.registered_weapon_sprite(), first_sprite)

	rig.set_typed_weapon_family(&"dagger")
	assert_false(body.weapon_node().is_visible_in_tree(), "A stale Wand never becomes a Dagger.")
	rig.apply_equipment(_equipment(Looks.trial_template_id(&"dagger"), &"dagger"))
	_assert_live_dagger(rig)
	assert_same(body.registered_weapon_sprite(), first_sprite)

	rig.apply_equipment(_equipment(Looks.trial_template_id(&"gloves"), &"gloves"))
	assert_false(body.weapon_node().is_visible_in_tree(), "Neither old Dagger nor mismatched Sword may show.")
	rig.set_typed_weapon_family(&"gloves")
	_assert_glove_pair(rig)
	await get_tree().process_frame
	_assert_glove_pair(rig)
	assert_same(rig.body_renderer(), body)
	assert_eq(body.get_bone_count(), 15)
	assert_eq(body.get_mount_ids().size(), 17)

	rig.apply_equipment(_equipment(Looks.trial_template_id(&"sword"), &"sword"))
	assert_false(body.weapon_node().is_visible_in_tree(), "Incoming Sword waits for the matching family setter.")
	for cuff: Sprite2D in body.registered_glove_sprites():
		assert_false(cuff.is_visible_in_tree(), "Old Gloves sleeves never leak into a Sword transition.")
	rig.set_typed_weapon_family(&"sword")
	_assert_live_seal(rig, &"sword")

	rig.set_typed_weapon_family(&"slingshot")
	rig.apply_equipment(_equipment(Looks.trial_template_id(&"slingshot"), &"slingshot"))
	_assert_sling_on_live_body(rig)
	for part: Sprite2D in body.registered_glove_sprites():
		assert_false(part.is_visible_in_tree(), "Switched family must not show Emberguard cuffs.")
	await get_tree().process_frame
	_assert_sling_on_live_body(rig)

	rig.set_typed_weapon_family(&"sword")
	rig.apply_equipment(_equipment(Looks.trial_template_id(&"sword"), &"sword"))
	_assert_live_seal(rig, &"sword")
	assert_same(body.registered_weapon_sprite(), first_sprite)

	# Invalid identity must not opt into the W2 look or neutral rule. W1 and legacy stay unchanged.
	for rejected: Dictionary in [
		_equipment(Looks.trial_template_id(&"sword"), &"wand"),
		_equipment(Looks.trial_template_id(&"wand"), &"wand", "gloves"),
		_equipment(Looks.trial_template_id(&"gloves"), &"gloves", "weapon", "gloves"),
		_equipment(&"w2_trial_sword", &"sword"),
		{"weapon": {"template_id": String(Looks.trial_template_id(&"sword"))}},
		_equipment(&"rusted_blade", &""),
		_equipment(&"not_an_item", &""),
	]:
		rig.apply_equipment(rejected)
		assert_false(body.uses_neutral_w2_weapon())
		assert_true(body.weapon_node().is_visible_in_tree(), "The existing default/legacy preview stays available.")
		assert_null(first_sprite.texture)
	rig.apply_equipment({"weapon": {"template_id": "w1_starter_sword"}})
	_assert_live_seal(rig, &"sword", false)


func test_selected_base_menu_preview_uses_the_same_live_weapon_resolution() -> void:
	var prior: bool = ClassPreview.force_live
	ClassPreview.force_live = true
	for family: StringName in FAMILIES:
		var model := {"weapon_family": String(family),
			"equipment": _equipment(Looks.trial_template_id(family), family)}
		var preview: ClassPreview = Classes.make_preview("base", model, 160.0, true, true)
		add_child_autofree(preview)
		var rig := preview.rig as LiveRig
		assert_not_null(rig)
		if rig == null:
			continue
		if family in [&"sword", &"wand"]:
			_assert_live_seal(rig, family)
		elif family == &"dagger":
			_assert_live_dagger(rig)
			preview.play_action()
			assert_eq(rig.rendered_motion_id(), "combat_idle", "Only actual Dagger receipts authorize strikes.")
		elif family == &"gloves":
			_assert_glove_pair(rig)
			preview.play_action()
			assert_false(rig.rendered_motion_id().begins_with("slash"), "No borrowed Sword swing in the Gloves portrait.")
		else:
			# The existing non-Base menu path is unchanged pending the UI art binding.
			var body := rig.body_renderer()
			assert_true(body.uses_neutral_w2_weapon())
			assert_false(body.weapon_node().is_visible_in_tree())
			assert_false(body.slingshot_fork().is_visible_in_tree())
			preview.play_action()
			assert_eq(rig.rendered_motion_id(), "combat_idle", "Do not preview a false Sword strike.")
	var unselected := Classes.make_preview("base",
		{"weapon_family": "dagger", "equipment": _equipment(Looks.trial_template_id(&"dagger"), &"dagger")},
		160.0, false) as ClassPreview
	add_child_autofree(unselected)
	var stock := unselected.rig as LiveRig
	assert_not_null(stock)
	if stock != null:
		assert_false(stock.body_renderer().uses_neutral_w2_weapon())
		assert_true(stock.body_renderer().weapon_node().is_visible_in_tree())
	for pair: Array in [[&"gloves", &"dagger"], [&"dagger", &"gloves"]]:
		var preview := Classes.make_preview("base", {
			"weapon_family": String(pair[0]), "equipment": _equipment(Looks.trial_template_id(pair[1]), pair[1]),
		}, 160.0, true) as ClassPreview
		add_child_autofree(preview)
		assert_eq(preview.class_id, &"warrior", "Wrong outer family must not enable a different selected prop.")
		var wrong_body := (preview.rig as LiveRig).body_renderer()
		for cuff: Sprite2D in wrong_body.registered_glove_sprites():
			assert_false(cuff.is_visible_in_tree())
		assert_false(wrong_body.weapon_node().is_visible_in_tree())
	ClassPreview.force_live = prior


func _assert_glove_pair(rig: LiveRig) -> void:
	var body := rig.body_renderer()
	var cuffs := body.registered_glove_sprites()
	assert_eq(cuffs.size(), 2, "Matched Gloves weapon has exactly its original anatomical pair.")
	assert_false(body.uses_neutral_w2_weapon())
	assert_false(body.weapon_node().is_visible_in_tree())
	if cuffs.size() != 2:
		return
	var initial_left := rig.facing_direction() < 0.0
	for i: int in 2:
		var cuff := cuffs[i]
		var mount := body.mount_node("main_hand" if i == 0 else "off_hand")
		assert_eq(cuff.get_parent(), mount)
		assert_true(cuff.is_visible_in_tree())
		assert_eq(cuff.z_index, 5 if i == 0 else -1)
		assert_eq(cuff.offset, -Vector2(89 if i == 0 else 75, 69))
		assert_eq(cuff.scale, Vector2(0.17, 0.17))
		assert_almost_eq(cuff.rotation_degrees, -90.0, 0.001)
		assert_false(cuff.flip_h, "Only the original rig reflects.")
		var cell := cuff.texture as AtlasTexture
		assert_not_null(cell)
		if cell != null:
			assert_eq(cell.region, Rect2(i * 165, 0, 165, 213))
			assert_true(cell.filter_clip)
			assert_eq(FileAccess.get_sha256(cell.atlas.resource_path),
				_ATLAS_HASHES[&"gloves"])
		assert_true(cuff.global_position.is_equal_approx(mount.global_position))
		assert_true((cuff.global_transform.determinant() < 0.0) == initial_left)
		body.set_facing_left(not initial_left)
		assert_true(cuff.global_position.is_equal_approx(mount.global_position))
		assert_true((cuff.global_transform.determinant() < 0.0) != initial_left)
		body.set_facing_left(initial_left)


func _assert_live_dagger(rig: LiveRig) -> void:
	var body := rig.body_renderer()
	var held := body.registered_weapon_sprite()
	assert_false(body.uses_neutral_w2_weapon())
	assert_not_null(held)
	if held == null:
		return
	var hand := body.mount_node("main_hand")
	var foreground := body.weapon_node()
	assert_eq(held.get_parent(), foreground)
	assert_eq(foreground.get_parent(), hand)
	assert_eq(held.get_index(), 0, "Retain the original foreground hand cap above this sprite.")
	assert_true(held.is_visible_in_tree())
	assert_eq(held.offset, -Vector2(47.51, 148.41))
	assert_eq(held.scale, Vector2(0.58, 0.58))
	assert_almost_eq(held.rotation_degrees, 90.0, 0.001)
	assert_false(held.flip_h)
	var atlas := held.texture as AtlasTexture
	assert_not_null(atlas)
	if atlas != null:
		assert_eq(atlas.region, Rect2(0, 0, 96, 192))
		assert_eq(atlas.atlas.resource_path, _ATLAS_PATHS[&"dagger"])
		assert_eq(FileAccess.get_sha256(atlas.atlas.resource_path),
			_ATLAS_HASHES[&"dagger"])
	var cap := foreground.get_child(5) as CanvasItem
	assert_true(cap.is_visible_in_tree(), "The locked hand cap stays above the Dagger grip.")
	for index: int in range(1, 5):
		assert_false((foreground.get_child(index) as CanvasItem).is_visible_in_tree(), "No Sword geometry.")
	assert_true(held.global_transform.determinant() > 0.0)
	body.set_facing_left(true)
	assert_true(held.global_transform.determinant() < 0.0)
	assert_true(held.global_position.is_equal_approx(hand.global_position))
	body.set_facing_left(false)

func test_live_dagger_normal_and_active_follow_real_arena_receipts() -> void:
	var normal := _witness_dagger_arena(false, false, false, 1.0)
	assert_eq(normal.get("ordinals", []), [0], "One real Dagger normal key.")
	var active := _witness_dagger_arena(true, false, true, -1.0)
	assert_eq(active.get("ordinals", []), [0, 1, 2], "Three real left-facing scaled Dagger keys.")
	var axes: Array = active.get("axes", [])
	assert_eq(axes.size(), 3, "An observed blade axis for each real contact.")
	if axes.size() == 3:
		assert_gt(absf((axes[0] as Vector2).angle_to(axes[2])), 0.9, "Short crossing vs. committed downward finish.")


func test_live_dagger_original_loss_recovers_without_a_fake_beat_or_retarget() -> void:
	var witness := _witness_dagger_arena(true, true, false, 1.0)
	assert_eq(witness.get("ordinals", []), [0])
	assert_eq(witness.get("missed", []), [1])


func _witness_dagger_arena(active: bool, lose_target: bool, scaled: bool, facing: float) -> Dictionary:
	var context := "Dagger Arena active=%s loss=%s scaled=%s facing=%+.0f" % [active, lose_target, scaled, facing]
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	assert_not_null(policy, diag.summary())
	if policy == null:
		return {}
	var allocation := AttributeAllocation.new()
	assert_true(allocation.grant_levels(1, 2, AttributeAllocation.BASE), context + ": grant levels")
	assert_true(allocation.allocate(AttributeAllocation.AGI, 5), context + ": allocate AGI")
	var boost: Array[TypedStatContribution] = []
	if scaled:
		boost.append(TypedStatContribution.create(&"dagger_cue_fixture_as", StatRegistry.ATTACK_SPEED, StatRegistry.FLAT, 2500))
	var loadout := policy.compile_loadout(&"dagger", 2, allocation, boost, [], [], diag)
	assert_not_null(loadout, diag.summary())
	if loadout == null:
		return {}
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 61, &"char_1", true), context + ": start host")
	var player := host.register_actor(loadout.player_spawn(&"char_1", 2, Vector2.ZERO), diag)
	var target := host.register_actor(_dagger_test_foe(Vector2(24.0 * facing, 0.0)), diag)
	var decoy := host.register_actor(_dagger_test_foe(Vector2(21.0 * facing, 0.0)), diag)
	assert_true(diag.is_valid() and not player.is_none() and not target.is_none() and not decoy.is_none(), diag.summary())
	if player.is_none() or target.is_none() or decoy.is_none():
		host.stop()
		return {}
	var view := ArenaView.new()
	add_child_autofree(view)
	view.set_typed_player_family(&"dagger")
	view.set_player_equipment(_equipment(Looks.trial_template_id(&"dagger"), &"dagger"))
	var model := {"v101": true, "app_state": "RUNNING", "generation": 1, "attempt_id": 61, "selected_character_id": "char_1"}
	var project := CombatVisualProjection.new()
	var initial := host.snapshot()
	view.render(initial, true)
	project.prime(initial)
	var rig := view.get_node_or_null("PlayerStickmanRig") as LiveRig
	assert_not_null(rig, context + ": actual Arena LiveRig")
	if rig == null:
		host.stop()
		return {}
	var action := loadout.actions[1 if active else 0]
	var fx := view.fx_layer()
	assert_eq(host.submit_attack(AttackIntent.create(1, player, target, action.action_id)), &"", context + ": admit attack")
	var ordinals: Array[int] = []
	var landed_ticks: Array[int] = []
	var missing_indices: Array[int] = []
	var axes: Array[Vector2] = []
	var plan: Array[int] = []
	var removed := false
	var elapsed_start := -1
	for i: int in 45:
		var step := host.step()
		var frame := host.snapshot()
		view.render(frame, true)
		assert_eq(rig.dagger_contact_index(), -1, "A planned tick alone cannot authorize a contact.")
		var rows := project.prepare(step, false, frame)
		var effect_count := fx.live_count()
		var hit: Dictionary = {}
		var miss: Dictionary = {}
		for row: Dictionary in rows:
			if row.get("action_def_id") != action.action_id:
				continue
			match row.type:
				SimEvent.ACTION_STARTED:
					elapsed_start = step.tick
					if active:
						plan.assign(row.get("planned_impact_ticks", []))
						assert_eq(plan.size(), 3, context + ": three scheduler impacts")
						if plan.size() == 3:
							assert_eq(plan[0], row.release_tick, context + ": first frozen plan tick equals release")
							assert_true(row.planned_impact_ticks.is_read_only(), context + ": deep read-only plan")
					else:
						assert_false(row.has("planned_impact_ticks"), "Single-impact events keep their existing contract.")
				SimEvent.ATTACK_HIT:
					hit = row
				SimEvent.ACTION_MISSED:
					miss = row
		if not hit.is_empty():
			var incorrect := hit.duplicate()
			incorrect["target_id"] = decoy.actor_id
			incorrect.make_read_only()
			assert_false(rig.apply_typed_action_event(incorrect), "Another victim cannot authorize the Dagger key.")
		CombatPresentationBridge.apply_resolved(view, rows, model)
		if not hit.is_empty():
			var receipt := "%s tick=%d index=%d" % [context, step.tick, hit.impact_index]
			assert_eq(hit.target_id, target.actor_id, receipt + ": original target")
			assert_gt(int(hit.applied_damage), 0, receipt + ": applied HP reduction")
			assert_eq(rig.dagger_contact_index(), hit.impact_index, receipt + ": matching live contact")
			assert_eq(rig.facing_direction(), facing, receipt + ": aim-facing sign")
			assert_eq(rig.rendered_motion_id(), "dagger_active" if active else "dagger_normal", receipt + ": exact live motion")
			var expected_phase: float = [0.165, 0.55, 0.92][hit.impact_index] if active else 0.38
			assert_almost_eq(rig.resolved_action_pose_time(), expected_phase, 0.00001, receipt + ": exact motion key phase")
			ordinals.append(hit.impact_index)
			landed_ticks.append(step.tick)
			axes.append(rig.rendered_pose()["sword"])
			assert_eq(fx.count_kind(FxEffect.Kind.SLASH), 0, receipt + ": no borrowed Sword arc")
			assert_eq(fx.live_count(), effect_count + 3, "Victim spark, flash and number, no borrowed Sword effect.")
			assert_false(rig.apply_typed_action_event(hit), "A replay cannot authorize the same index twice.")
			CombatPresentationBridge.apply_resolved(view, rows, model)
			assert_eq(fx.live_count(), effect_count + 3, "Shared FX admission deduplicates the same event.")
		if not miss.is_empty():
			missing_indices.append(miss.impact_index)
			assert_eq(miss.miss_reason, IntentRejection.TARGET_MISSING, context + ": true original target loss")
			assert_eq(rig.dagger_contact_index(), -1, context + ": no live key on miss")
			assert_eq(rig.rendered_motion_id(), "dagger_recovery", context + ": cancel remainder into recovery")
			assert_eq(fx.live_count(), effect_count, "A missed contact creates no damage feedback.")
		if lose_target and not removed and ordinals.size() == 1:
			removed = host.remove_actor(target)
			assert_true(removed, context + ": remove original target only")
	assert_eq(host.actor_state(decoy).hp(), 500, "Same original target only.")
	assert_eq(rig.rendered_motion_id(), "combat_idle", "Original recovery end settles the still-held Dagger.")
	if active and scaled and not lose_target:
		assert_eq(landed_ticks, plan, "Only the real scheduler plan can predict exact ordinal ticks.")
		var offsets := landed_ticks.map(func(tick: int) -> int: return tick - elapsed_start)
		assert_ne(offsets, [8, 13, 18], "%s: scaled offsets=%s plan=%s" % [context, offsets, plan])
	view.set_typed_player_family(&"sword")
	view.set_player_equipment(_equipment(Looks.trial_template_id(&"sword"), &"sword"))
	assert_eq(rig.dagger_contact_index(), -1, context + ": swap drops a Dagger contact")
	_assert_live_seal(rig, &"sword")
	host.stop()
	return {"ordinals": ordinals, "axes": axes, "missed": missing_indices}


func _dagger_test_foe(at: Vector2) -> ActorSpawn:
	var target := V101W1BattleContent.enemy_spawn(&"grunt", at, 1)
	target.radius = 1.0
	target.profile.base.max_hp = 500
	return target


func test_emberguard_uses_only_the_two_original_f6_control_clips() -> void:
	var lab_path := "res://game/presentation/characters/production_lab/equipment_v08/equipment_clips.json"
	var runtime_path := "res://game/presentation/characters/runtime/data/emberguard_fists.json"
	assert_eq(FileAccess.get_sha256(lab_path), "9799982faa1fcb4ef1df5dc067e1d294919051305f41afd54ccfe28803211d29")
	var original: Variant = JSON.parse_string(FileAccess.get_file_as_string(lab_path))
	var shipped: Variant = JSON.parse_string(FileAccess.get_file_as_string(runtime_path))
	assert_true(original is Dictionary and shipped is Dictionary)
	if not original is Dictionary or not shipped is Dictionary:
		return
	assert_eq(shipped.controls, original.controls)
	assert_eq(shipped.clips.size(), 2)
	assert_eq(shipped.clips.fists_ready, original.clips.fists_ready)
	assert_eq(shipped.clips.fist_punch, original.clips.fist_punch)
	assert_true(shipped.drills.is_empty())


func test_real_gloves_normal_and_active_drive_one_forward_key_in_opposite_facings() -> void:
	assert_eq(_witness_gloves_arena(false, false, 1.0), [1, 0], "Normal right: one authored contact.")
	assert_eq(_witness_gloves_arena(true, false, -1.0), [1, 0], "Active left: one authored contact.")


func test_real_gloves_miss_recovers_without_a_punch_contact_or_victim_fx() -> void:
	assert_eq(_witness_gloves_arena(true, true, -1.0), [0, 1], "Removed original receives no active contact.")


func _witness_gloves_arena(active: bool, lose_target: bool, facing: float) -> Array[int]:
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	if policy == null:
		assert_true(false, diag.summary())
		return []
	var allocation := AttributeAllocation.new()
	assert_true(allocation.grant_levels(1, 2, AttributeAllocation.BASE))
	assert_true(allocation.allocate(AttributeAllocation.STR, 5))
	var lift := policy.compile_loadout(&"gloves", 2, allocation, [], [], [], diag)
	if lift == null:
		assert_true(false, diag.summary())
		return []
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 88, &"char_1", true), diag.summary())
	var player := host.register_actor(lift.player_spawn(&"char_1", 2, Vector2.ZERO), diag)
	var target := host.register_actor(_dagger_test_foe(Vector2(24.0 * facing, 0.0)), diag)
	var decoy := host.register_actor(_dagger_test_foe(Vector2(23.0 * facing, 0.0)), diag)
	assert_true(diag.is_valid() and not player.is_none() and not target.is_none() and not decoy.is_none(), diag.summary())
	if player.is_none() or target.is_none() or decoy.is_none():
		host.stop()
		return []
	var view := ArenaView.new()
	add_child_autofree(view)
	view.set_typed_player_family(&"gloves")
	view.set_player_equipment(_equipment(Looks.trial_template_id(&"gloves"), &"gloves"))
	var model := {"v101": true, "app_state": "RUNNING", "generation": 1, "attempt_id": 88, "selected_character_id": "char_1"}
	var projection := CombatVisualProjection.new()
	var initial := host.snapshot()
	view.render(initial, true)
	projection.prime(initial)
	var rig := view.get_node_or_null("PlayerStickmanRig") as LiveRig
	assert_not_null(rig)
	if rig == null:
		host.stop()
		return []
	_assert_glove_pair(rig)
	var chosen := lift.actions[1 if active else 0]
	assert_eq(host.submit_attack(AttackIntent.create(1, player, target, chosen.action_id)), &"", "Admit real Gloves action.")
	var start := -1
	var release := -1
	var hits := 0
	var misses := 0
	var checked_hurt := false
	for _index: int in 50:
		var step := host.step()
		var current := host.snapshot()
		view.render(current, true)
		assert_false(rig.gloves_contact_now(), "A sampled tick alone never confirms contact.")
		if not active and hits == 1 and step.tick == release + 1:
			assert_eq(rig.rendered_motion_id(), "hit", "After release, the legitimate flinch is no longer hidden.")
			checked_hurt = true
			rig._process(0.6) # Advance the cosmetic flinch only; authoritative host ticks stay unchanged.
		var rows := projection.prepare(step, false, current)
		var fx := view.fx_layer()
		var effect_count := fx.live_count()
		var receipt: Dictionary = {}
		for row: Dictionary in rows:
			if row.get("action_def_id") != chosen.action_id:
				continue
			if row.get("type") == SimEvent.ACTION_STARTED:
				start = step.tick
				release = int(row.release_tick)
			elif row.get("type") in [SimEvent.ATTACK_HIT, SimEvent.ACTION_MISSED] and not row.get("mastery_secondary", false):
				receipt = row
		if not receipt.is_empty():
			var other := receipt.duplicate()
			other["target_id"] = decoy.actor_id
			other.make_read_only()
			assert_false(rig.apply_typed_action_event(other), "Never authorize another victim's Gloves key.")
		CombatPresentationBridge.apply_resolved(view, rows, model)
		if not receipt.is_empty():
			assert_eq(receipt.target_id, target.actor_id, "Original target only.")
			assert_eq(step.tick, release, "Authoritative release, not a presentation clock.")
			if receipt.type == SimEvent.ATTACK_HIT:
				hits += 1
				assert_true(rig.gloves_contact_now())
				assert_eq(rig.facing_direction(), facing)
				assert_eq(rig.rendered_motion_id(), "gloves_active" if active else "gloves_normal")
				assert_almost_eq(rig.resolved_action_pose_time(), 0.18, 0.00001, "Original forward punch key.")
				assert_eq(fx.count_kind(FxEffect.Kind.SLASH), 0)
				assert_eq(fx.live_count(), effect_count + 3, "Victim spark+flash+number only.")
				assert_eq(host.actor_state(target).hp(), 500 - int(receipt.applied_damage))
				assert_false(rig.apply_typed_action_event(receipt), "Replay cannot add another marker.")
				if not active:
					assert_true(rig.play_hurt(player), "Observe the existing flinch arbitration without changing HP.")
					view.render(current, true)
					assert_eq(rig.rendered_motion_id(), "gloves_normal", "Same-frame admitted punch keeps its contact key.")
					assert_true(rig.gloves_contact_now())
			else:
				misses += 1
				assert_false(rig.gloves_contact_now())
				assert_eq(rig.rendered_motion_id(), "gloves_recovery")
				assert_eq(fx.live_count(), effect_count, "No effects from a missed punch.")
				assert_true(rig.play_hurt(player), "Existing incoming flinch may show during a missed Gloves release.")
				view.render(current, true)
				assert_eq(rig.rendered_motion_id(), "hit", "Miss + hurt must not fall into generic Sword.")
				assert_false(rig.gloves_contact_now())
				rig._process(0.6)
		if lose_target and start == step.tick:
			assert_true(host.remove_actor(target), "Remove only the original during anticipation.")
	assert_eq(release - start, 12 if active else 10)
	if not active:
		assert_true(checked_hurt, "Actually observed the first post-release flinch.")
	assert_eq(host.actor_state(decoy).hp(), 500)
	assert_false(rig.gloves_contact_now())
	assert_eq(rig.rendered_motion_id(), "combat_idle", "Settled two-cuff stance after the original recovery.")
	view.set_typed_player_family(&"sword")
	view.set_player_equipment(_equipment(Looks.trial_template_id(&"sword"), &"sword"))
	assert_false(rig.gloves_contact_now())
	_assert_live_seal(rig, &"sword")
	for cuff: Sprite2D in rig.body_renderer().registered_glove_sprites():
		assert_false(cuff.is_visible_in_tree(), "Committed Sword swap removes both weapon cuffs.")
	host.stop()
	return [hits, misses]

func test_slingshot_own_start_turns_both_ways_and_preserves_real_first_body_contact() -> void:
	_exercise_both_sling_starts(-1.0)


func test_slingshot_normal_right_and_active_left_also_own_their_starts() -> void:
	_exercise_both_sling_starts(1.0)


func test_slingshot_active_release_freezes_heading_after_real_target_crossing() -> void:
	_exercise_slingshot_crossing(-1.0, 1, false)


func test_slingshot_rendered_release_faces_actual_trajectory_after_pre_release_crossing() -> void:
	for side: float in [-1.0, 1.0]:
		for action_index: int in [0, 1]:
			_exercise_slingshot_crossing(side, action_index, true)


func _exercise_slingshot_crossing(start_side: float, action_index: int, before_first_release: bool) -> void:
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	assert_not_null(policy, diag.summary())
	if policy == null:
		return
	var loadout := policy.compile_loadout(&"slingshot", 1, AttributeAllocation.new(), [], [], [], diag)
	assert_not_null(loadout, diag.summary())
	if loadout == null:
		return
	var action_id := loadout.actions[action_index].action_id
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 63, &"char_1", true), diag.summary())
	var player := host.register_actor(loadout.player_spawn(&"char_1", 1, Vector2.ZERO), diag)
	var target := host.register_actor(_dagger_test_foe(Vector2(0.1 * start_side, 0)), diag)
	assert_true(diag.is_valid() and not player.is_none() and not target.is_none(), diag.summary())
	if player.is_none() or target.is_none():
		host.stop()
		return
	var view := ArenaView.new()
	add_child_autofree(view)
	view.set_typed_player_family(&"slingshot")
	view.set_player_equipment(_equipment(Looks.trial_template_id(&"slingshot"), &"slingshot"))
	var model := {"v101": true, "app_state": "RUNNING", "generation": 1, "attempt_id": 63, "selected_character_id": "char_1"}
	var projection := CombatVisualProjection.new()
	projection.prime(host.snapshot())
	CombatPresentationBridge.observe_snapshot(view, host.snapshot())
	var rig := view.get_node_or_null("PlayerStickmanRig") as LiveRig
	assert_not_null(rig)
	if rig == null:
		host.stop()
		return
	assert_eq(host.submit_attack(AttackIntent.create(1, player, target, action_id)), &"")
	var start: Dictionary = {}
	var releases: Array[int] = []
	var crossed := false
	var first_release := -1
	var coalesced := false
	var launch_face := -start_side if before_first_release else start_side
	for i: int in 85:
		var step := host.step()
		var snapshot := host.snapshot()
		var rows := projection.prepare(step, false, snapshot)
		CombatPresentationBridge.observe_snapshot(view, snapshot)
		var release_seen := false
		var target_x := snapshot.find(target).actor.position.x
		crossed = crossed or signf(target_x) == -start_side
		for row: Dictionary in rows:
			if row.get("action_def_id") != action_id:
				continue
			if row.get("type") == SimEvent.ACTION_STARTED:
				start = row
				assert_eq(row.target_id, target.actor_id)
				assert_eq(rig.facing_direction(), 1.0, "No turn before the actual START receipt.")
				if before_first_release:
					assert_eq(host.submit_move(MoveIntent.toward_point(2, target, Vector2(-4.0 * start_side, 0), 0.0)), &"")
			elif row.get("type") == SimEvent.PROJECTILE_RELEASED:
				var flight: Dictionary = row.trajectory
				var delta: Vector2 = flight.endpoint - flight.origin
				var impact := int(row.get("impact_index", 0))
				releases.append(impact)
				release_seen = true
				assert_eq(signf(delta.x), launch_face, "The authoritative flight does not change with the art.")
				if impact == 0:
					first_release = step.tick
					assert_eq(crossed, before_first_release, "Distinguish a crossing before first release from one after it.")
					if not before_first_release:
						assert_eq(host.submit_move(MoveIntent.toward_point(2, target, Vector2(-4.0 * start_side, 0), 0.0)), &"")
				else:
					assert_true(crossed, "The target has crossed before a subsequent arrow.")
		CombatPresentationBridge.apply_resolved(view, rows, model)
		var fork := rig.body_renderer().slingshot_fork()
		if not start.is_empty() and step.tick < int(start.end_tick):
			assert_eq(rig.facing_direction(), start_side, "Logical START direction is unchanged throughout the action.")
			assert_eq(signf(fork.global_transform.determinant()), start_side if releases.is_empty() else launch_face,
				"Actor art stays at START before release and the admitted launch side afterward.")
		if release_seen:
			assert_eq(rig.rendered_motion_id(), "slingshot_recoil")
			_assert_sling_draw_geometry(rig, launch_face, true)
		elif first_release >= 0 and step.tick == first_release + 1:
			assert_eq(rig.rendered_motion_id(), "slingshot_recoil", "A second simulation tick alone cannot consume the recoil.")
			rig._process(0.0)
			assert_eq(rig.rendered_motion_id(), "slingshot_recoil")
			_assert_sling_draw_geometry(rig, launch_face, true)
			coalesced = true
		else:
			rig._process(0.0)
	assert_false(start.is_empty(), "Real SimulationHost emitted its START.")
	assert_eq(releases, [0] if action_index == 0 else [0, 1, 2], "Observe every authoritative release.")
	assert_true(crossed and coalesced)
	assert_eq(signf(rig.body_renderer().slingshot_fork().global_transform.determinant()), start_side,
		"The shot-only mirror does not leak into the idle body after the action.")
	host.stop()


func _exercise_both_sling_starts(normal_facing: float) -> void:
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	assert_not_null(policy, diag.summary())
	if policy == null:
		return
	var loadout := policy.compile_loadout(&"slingshot", 1, AttributeAllocation.new(), [], [], [], diag)
	assert_not_null(loadout, diag.summary())
	if loadout == null:
		return
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 61, &"char_1", true), diag.summary())
	var player := host.register_actor(loadout.player_spawn(&"char_1", 1, Vector2.ZERO), diag)
	var normal_aim := host.register_actor(_dagger_test_foe(Vector2(105 * normal_facing, 0)), diag)
	var first_body := host.register_actor(_dagger_test_foe(Vector2(45 * normal_facing, 0)), diag)
	var active_aim := host.register_actor(_dagger_test_foe(Vector2(-105 * normal_facing, 0)), diag)
	assert_true(diag.is_valid() and not player.is_none() and not normal_aim.is_none()
		and not first_body.is_none() and not active_aim.is_none(), diag.summary())
	if player.is_none() or normal_aim.is_none() or first_body.is_none() or active_aim.is_none():
		host.stop()
		return
	var view := ArenaView.new()
	add_child_autofree(view)
	var sling_row := _equipment(Looks.trial_template_id(&"slingshot"), &"slingshot")
	view.set_typed_player_family(&"slingshot")
	view.set_player_equipment(sling_row)
	var model := {"v101": true, "app_state": "RUNNING", "generation": 1, "attempt_id": 61, "selected_character_id": "char_1"}
	var projection := CombatVisualProjection.new()
	projection.prime(host.snapshot())
	CombatPresentationBridge.observe_snapshot(view, host.snapshot())
	var rig := view.get_node_or_null("PlayerStickmanRig") as LiveRig
	assert_not_null(rig)
	if rig == null:
		host.stop()
		return
	_assert_sling_on_live_body(rig)
	assert_false(view.play_combat_action(player, Vector2(-105, 0)), "The legacy attack path cannot turn or swing typed Sling.")
	assert_eq(rig.facing_direction(), 1.0)
	if normal_facing > 0.0:
		# Real ordinary locomotion supplies the opposite initial pose, never a borrowed action.
		assert_eq(host.submit_move(MoveIntent.toward_point(1, player, Vector2(-8, 0), 0.0)), &"")
		var move := host.step()
		var moved := host.snapshot()
		CombatPresentationBridge.observe_snapshot(view, moved)
		CombatPresentationBridge.apply_resolved(view, projection.prepare(move, false, moved), model)
		assert_lt(moved.find(player).actor.position.x, 0.0)
	var stationary := host.snapshot().find(player).actor.position
	var grip := rig.body_renderer().mount_node("main_hand")
	for shot: int in 2:
		var facing := normal_facing if shot == 0 else -normal_facing
		var requested := normal_aim if shot == 0 else active_aim
		var contact := first_body if shot == 0 else active_aim
		var action := loadout.actions[shot]
		var hp_before: int = host.actor_state(contact).hp()
		assert_eq(rig.facing_direction(), -facing, "The prior stance is genuinely opposite, without Wand setup.")
		assert_eq(host.submit_attack(AttackIntent.create(shot + 2, player, requested, action.action_id)), &"")
		var start: Dictionary = {}
		var releases: Array[int] = []
		var hits: Array[int] = []
		var applied := 0
		var displaced := false
		var move_restored := false
		for i: int in 85:
			var step := host.step()
			var snapshot := host.snapshot()
			var rows := projection.prepare(step, false, snapshot)
			if (not start.is_empty() and ((shot == 0 and step.tick == int(start.start_tick) + 1)
				or (shot == 1 and step.tick == int(start.release_tick) + 1)) and step.tick <= int(start.end_tick)):
				# Controlled opposite displacement of Arena's detached view only.
				# Projection and the actual combat actor still use the unaltered host snapshot.
				var view_snapshot := host.snapshot()
				view_snapshot.find(player).actor.position += Vector2(-4 * facing, 0)
				CombatPresentationBridge.observe_snapshot(view, view_snapshot)
				assert_eq(host.snapshot().find(player).actor.position, stationary)
				assert_eq(rig.facing_direction(), facing, "Opposite movement cannot undo START inside the action, including after the first active release.")
				displaced = true
			elif shot == 1 and not start.is_empty() and step.tick == int(start.end_tick) + 1:
				var view_snapshot := host.snapshot()
				view_snapshot.find(player).actor.position += Vector2(-4 * facing, 0)
				CombatPresentationBridge.observe_snapshot(view, view_snapshot)
				assert_eq(rig.facing_direction(), -facing, "Ordinary locomotion can turn again after the authored end.")
				move_restored = true
			else:
				CombatPresentationBridge.observe_snapshot(view, snapshot)
			for row: Dictionary in rows:
				if row.get("type") == SimEvent.ACTION_STARTED and row.get("action_def_id") == action.action_id:
					assert_true(start.is_empty())
					start = row
					assert_eq(row.target_id, requested.actor_id)
					assert_eq(rig.facing_direction(), -facing, "Snapshot alone does not turn a stationary Sling.")
					_check_rejected_slingshot_starts(view, rig, row, model, -facing)
					if shot == 0:
						view.set_player_equipment(_equipment(Looks.trial_template_id(&"sword"), &"sword"))
						CombatPresentationBridge.apply_resolved(view, [row], model)
						assert_eq(rig.facing_direction(), -facing, "An outer Sling family cannot override the wrong committed row.")
						view.set_player_equipment(sling_row)
			CombatPresentationBridge.apply_resolved(view, rows, model)
			assert_eq(rig.resolved_action_pose_time(), -1.0, "Sling START never activates the stock Sword pose sampler.")
			if not start.is_empty() and step.tick == int(start.start_tick) + 6:
				_assert_sling_draw_geometry(rig, facing, false)
			if not start.is_empty() and step.tick == int(start.release_tick) + 1:
				# One more simulation tick arrived before any presentation callback.
				assert_eq(rig.rendered_motion_id(), "slingshot_recoil", "Recoil survives a coalesced tick.")
				rig._process(0.0)
				assert_eq(rig.rendered_motion_id(), "slingshot_recoil", "The first presentation frame shows recoil.")
				rig._process(0.0)
				assert_eq(rig.rendered_motion_id(), "slingshot_draw", "A receipt triggers recoil once, not once per tick.")
			assert_ne(rig.rendered_motion_id(), "slash_1")
			assert_eq(view.fx_layer().count_kind(FxEffect.Kind.SLASH), 0)
			for row: Dictionary in rows:
				if row.get("action_def_id") != action.action_id:
					continue
				assert_false(start.is_empty())
				if start.is_empty():
					continue
				assert_eq(row.action_instance_id, start.action_instance_id)
				match row.type:
					SimEvent.ACTION_STARTED:
						assert_eq(rig.facing_direction(), facing, "Own real START turns before release.")
						assert_eq(rig.rendered_motion_id(), "slingshot_draw")
						_assert_sling_draw_geometry(rig, facing, true)
						assert_eq(signf(grip.global_transform.determinant()), facing, "Original skeleton mirrors exactly once.")
						var duplicate := row.duplicate()
						duplicate["target_position"] = -row.target_position
						duplicate.make_read_only()
						CombatPresentationBridge.apply_resolved(view, [duplicate], model)
						assert_eq(rig.facing_direction(), facing, "A replay with different aim cannot turn the rig.")
					SimEvent.PROJECTILE_RELEASED:
						assert_eq(rig.rendered_motion_id(), "slingshot_recoil")
						_assert_sling_draw_geometry(rig, facing, true)
						assert_false(rig.apply_typed_action_event(row), "Duplicate receipt cannot restart recoil.")
						var flight: Dictionary = row.trajectory
						var delta: Vector2 = flight.endpoint - flight.origin
						assert_eq(signf(delta.x), facing, "Independent actual flight heading matches START in this fixture.")
						assert_eq(flight.contact_policy, ActionDef.FIRST_ELIGIBLE_CONTACT)
						assert_eq(rig.facing_direction(), facing)
						if releases.is_empty():
							assert_eq(step.tick, start.release_tick)
						releases.append(int(row.get("impact_index", 0)))
					SimEvent.ATTACK_HIT:
						assert_eq(row.target_id, contact.actor_id, "Actual first body, not the authored aim ID.")
						assert_gt(int(row.applied_damage), 0)
						applied += int(row.applied_damage)
						hits.append(int(row.impact_index))
		assert_false(start.is_empty(), "Bounded real arena delivered the tagged START.")
		var wanted: Array[int] = [0]
		if shot == 1:
			wanted.append(1)
			wanted.append(2)
		assert_eq(releases, wanted, "Real normal then real three-child opposite-facing active release.")
		assert_eq(hits, wanted, "Same action and ordinal for every actual primary contact.")
		assert_eq(host.actor_state(contact).hp(), hp_before - applied, "Single combat owner still resolves HP.")
		assert_eq(host.actor_state(normal_aim).hp(), 500, "The normal\u0027s aimed enemy never receives the intercepted shot.")
		assert_eq(view.get_node_or_null("PlayerStickmanRig"), rig, "No rig replacement or manual facing.")
		assert_true(displaced, "The real START movement fence was exercised for both actions.")
		if shot == 1:
			assert_true(move_restored, "Ownership ends with the action, not the latest projectile contact.")
	host.stop()


func _assert_sling_draw_geometry(rig: LiveRig, facing: float, relaxed: bool) -> void:
	var body := rig.body_renderer()
	var fork := body.slingshot_fork()
	var pouch := body.find_child("SlingshotPouchR01", true, false) as Sprite2D
	assert_not_null(pouch)
	if pouch == null:
		return
	assert_true(pouch.is_visible_in_tree())
	assert_eq(pouch.get_parent(), body.mount_node("off_hand"))
	assert_eq(signf(fork.global_transform.determinant()), facing)
	assert_eq(signf(pouch.global_transform.determinant()), facing)
	var max_span := 0.0
	var tips := [Vector2(21, 27), Vector2(83, 27)]
	for i: int in 2:
		var band := body.find_child(["SlingshotElasticNear", "SlingshotElasticFar"][i], true, false) as Sprite2D
		assert_true(band.is_visible_in_tree())
		assert_true(band.to_global(Vector2.ZERO).is_equal_approx(fork.to_global(tips[i] + fork.offset)))
		assert_true(band.to_global(Vector2(56, 0)).is_equal_approx(pouch.global_position))
		max_span = maxf(max_span, band.scale.x * 56.0)
	if relaxed:
		assert_almost_eq(max_span, 56.0 * 0.38, 0.006)
	else:
		assert_gt(max_span, 56.0 * 0.38 + 1.0, "Late pull lengthens the elastic, not the original bones.")


func _check_rejected_slingshot_starts(view: ArenaView, rig: LiveRig, start: Dictionary, model: Dictionary, facing: float) -> void:
	CombatPresentationBridge.apply_resolved(view, [start.duplicate()], model)
	assert_eq(rig.facing_direction(), facing, "A mutable row cannot claim facing even with copied scope.")
	var changed := {
		"attempt_id": 62, "character_id": &"char_other", "generation": 2, "actor_id": start.target_id,
		"tick": int(start.tick) - 1, "start_tick": int(start.tick) - 1, "target_id": start.actor_id,
		"origin_family_id": &"wand", "action_def_id": &"w1_wand_normal", "delivery_kind": ActionDef.MELEE,
		"actor_position_source": &"last_known_snapshot", "target_position_source": &"last_known_snapshot",
		"target_position": Vector2.INF,
	}
	for key: String in changed:
		var row := start.duplicate()
		row[key] = changed[key]
		row.make_read_only()
		CombatPresentationBridge.apply_resolved(view, [row], model)
		assert_eq(rig.facing_direction(), facing, "Rejected start field: " + key)
	for event: StringName in [SimEvent.PROJECTILE_RELEASED, SimEvent.ATTACK_HIT]:
		var row := start.duplicate()
		row["type"] = event
		row.make_read_only()
		assert_false(rig.apply_typed_action_event(row), "A non-START cannot masquerade as a new facing.")
		assert_eq(rig.facing_direction(), facing)


func test_typed_sword_and_wand_still_turn_and_sample_their_original_attacks() -> void:
	for family: StringName in [&"sword", &"wand"]:
		var diag := ValidationResult.new()
		var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
		assert_not_null(policy, diag.summary())
		if policy == null:
			return
		var loadout := policy.compile_loadout(family, 1, AttributeAllocation.new(), [], [], [], diag)
		assert_not_null(loadout, diag.summary())
		if loadout == null:
			return
		var host := SimulationHost.new()
		assert_true(host.start(1, diag, 61, &"char_1", true), diag.summary())
		var player := host.register_actor(loadout.player_spawn(&"char_1", 1, Vector2.ZERO), diag)
		var target := host.register_actor(_dagger_test_foe(Vector2(-20, 0)), diag)
		assert_true(diag.is_valid() and not player.is_none() and not target.is_none(), diag.summary())
		var view := ArenaView.new()
		add_child_autofree(view)
		view.set_typed_player_family(family)
		view.set_player_equipment(_equipment(Looks.trial_template_id(family), family))
		var model := {"v101": true, "app_state": "RUNNING", "generation": 1, "attempt_id": 61, "selected_character_id": "char_1"}
		CombatPresentationBridge.observe_snapshot(view, host.snapshot())
		var rig := view.get_node_or_null("PlayerStickmanRig") as LiveRig
		assert_not_null(rig)
		if rig != null:
			assert_eq(host.submit_attack(AttackIntent.create(1, player, target, loadout.actions[0].action_id)), &"")
			var step := host.step()
			var snapshot := host.snapshot()
			CombatPresentationBridge.observe_snapshot(view, snapshot)
			var rows := CombatVisualProjection.resolved_events(step, CombatVisualProjection.actor_positions(snapshot))
			CombatPresentationBridge.apply_resolved(view, rows, model)
			assert_eq(rig.facing_direction(), -1.0, "%s still turns on its genuine start." % family)
			assert_eq(rig.rendered_motion_id(), "slash_1" if family == &"sword" else "cast")
			_assert_live_seal(rig, family)
		host.stop()

func test_slingshot_owned_facing_releases_only_on_scoped_cancel_swap_or_death() -> void:
	for mode: StringName in [&"cancel", &"swap", &"death"]:
		_witness_slingshot_lifecycle(mode)


func _witness_slingshot_lifecycle(mode: StringName) -> void:
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	assert_not_null(policy, diag.summary())
	if policy == null:
		return
	var allocation := AttributeAllocation.new()
	var sling := policy.compile_loadout(&"slingshot", 1, allocation, [], [], [], diag)
	var sword := policy.compile_loadout(&"sword", 1, allocation, [], [], [], diag)
	assert_true(sling != null and sword != null, diag.summary())
	if sling == null or sword == null:
		return
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 61, &"char_1", true), diag.summary())
	var spawn := sling.player_spawn(&"char_1", 1, Vector2.ZERO)
	if mode == &"cancel":
		assert_true(spawn.action_definitions[0].cancel_windows.is_empty())
		# Stock Sling has no permitted cancel window. Here only a detached
		# fixture admits one so the real scheduler emits its ordinary receipt.
		var cancel_fixture := spawn.action_definitions[0].duplicate_def()
		cancel_fixture.cancel_windows.assign([Vector2i(2, 4)])
		cancel_fixture.cancel_successors.assign([ActionDef.NO_SUCCESSOR])
		spawn.action_definitions[0] = cancel_fixture
	var player := host.register_actor(spawn, diag)
	var target := host.register_actor(_dagger_test_foe(Vector2(-260, 0)), diag)
	var attacker: ActorRef
	if mode == &"death":
		var lethal_fixture := _dagger_test_foe(Vector2(12, 0))
		lethal_fixture.profile.base.physical_atk = 1000
		attacker = host.register_actor(lethal_fixture, diag)
	assert_true(diag.is_valid() and player != null and target != null, diag.summary())
	if player == null or target == null or (mode == &"death" and attacker == null):
		host.stop()
		return
	var view := ArenaView.new()
	add_child_autofree(view)
	view.set_typed_player_family(&"slingshot")
	view.set_player_equipment(_equipment(Looks.trial_template_id(&"slingshot"), &"slingshot"))
	var model := {"v101": true, "app_state": "RUNNING", "generation": 1, "attempt_id": 61, "selected_character_id": "char_1"}
	var projection := CombatVisualProjection.new()
	projection.prime(host.snapshot())
	CombatPresentationBridge.observe_snapshot(view, host.snapshot())
	var rig := view.get_node("PlayerStickmanRig") as LiveRig
	assert_eq(host.submit_attack(AttackIntent.create(1, player, target, sling.actions[0].action_id)), &"")
	var step := host.step()
	var snapshot := host.snapshot()
	CombatPresentationBridge.observe_snapshot(view, snapshot)
	var rows := projection.prepare(step, false, snapshot)
	CombatPresentationBridge.apply_resolved(view, rows, model)
	assert_eq(rows.size(), 1, "One admitted Sling start before each lifecycle boundary.")
	if rows.size() != 1 or rig == null:
		host.stop()
		return
	var start: Dictionary = rows[0]
	var seq := int(start.action_instance_id)
	assert_eq(start.type, SimEvent.ACTION_STARTED)
	assert_eq(rig.facing_direction(), -1.0)
	assert_ne(host.cancel_action(player), &"", "Stock policy (and the test-only window before its opening) refuses cancel.")
	# Premature rebind is a genuine host rejection, not a forced product equip.
	var refused := {"checked": false, "allowed": true}
	assert_eq(host.queue_boundary_action(player, 2, func() -> void:
		refused.checked = true
		refused.allowed = host.can_prepare_weapon_rebind(player)
	), &"")
	step = host.step()
	snapshot = host.snapshot()
	CombatPresentationBridge.observe_snapshot(view, snapshot)
	CombatPresentationBridge.apply_resolved(view, projection.prepare(step, false, snapshot), model)
	assert_true(refused.checked and not refused.allowed)
	var cancel_count := 0
	var death_count := 0
	var release_count := 0
	var late_hit := false
	var rebind := {"accepted": false}
	var probe_rejoined := false
	if mode == &"cancel":
		var foreign_cancel := start.duplicate()
		foreign_cancel["type"] = SimEvent.ACTION_CANCELLED
		foreign_cancel["tick"] = step.tick
		foreign_cancel["action_instance_id"] = seq + 1
		foreign_cancel.make_read_only()
		CombatPresentationBridge.apply_resolved(view, [foreign_cancel], model)
		assert_eq(host.cancel_action(player), &"", "Actual fixture-defined cancel accepted at the host.")
	elif mode == &"death":
		assert_eq(host.submit_attack(AttackIntent.create(1, attacker, player)), &"")
	for i: int in 65:
		if mode == &"swap" and host.tick() == int(start.end_tick):
			assert_eq(host.queue_boundary_action(player, 3, func() -> void:
				var token := host.prepare_weapon_rebind(player, sword.actions, sword.actions[0].action_id,
					false, sword.primary, sword.final_stats, sword.mastery)
				if token != null and host.actor_state(player).change_stat_inputs_v101(1, sword.rows, sword.primary, sword.mastery).accepted:
					rebind.accepted = host.commit_weapon_rebind(player, token)
			), &"")
		step = host.step()
		snapshot = host.snapshot()
		var this_death := mode == &"death" and snapshot.find(player) == null and death_count == 0
		rows = projection.prepare(step, this_death, snapshot)
		if this_death:
			view.retain_terminal_presentation()
			# Match the terminal app's retained-Arena shape using its detached snapshot.
			snapshot.running = false
			model["app_state"] = "FAILED"
		if mode == &"swap" and step.tick == int(start.end_tick):
			assert_true(rebind.accepted, "Visible rebind follows a legally committed phase-zero host token.")
			if rebind.accepted:
				view.set_typed_player_family(&"sword")
				view.set_player_equipment(_equipment(Looks.trial_template_id(&"sword"), &"sword"))
				snapshot.find(player).actor.position += Vector2(4, 0)
		elif mode == &"cancel" and step.tick in [int(start.start_tick) + 2, int(start.start_tick) + 3]:
			snapshot.find(player).actor.position += Vector2(4.0 * float(step.tick), 0)
		# Do not replace the retained terminal rig with an intentionally running empty snapshot.
		if death_count == 0:
			CombatPresentationBridge.observe_snapshot(view, snapshot)
		if mode == &"cancel" and step.tick == int(start.start_tick) + 2:
			assert_eq(rig.facing_direction(), -1.0, "Wrong sequence did not release the movement latch.")
		if mode == &"cancel" and step.tick == int(start.start_tick) + 3:
			assert_eq(rig.facing_direction(), 1.0, "Movement resumes after the actual exact cancel receipt.")
			probe_rejoined = true
		if mode == &"swap" and step.tick == int(start.end_tick):
			assert_eq(rig.facing_direction(), 1.0, "Committed rebind clears Sling facing, even on the inclusive end tick.")
			assert_eq(view.get_node_or_null("PlayerStickmanRig"), rig)
			_assert_live_seal(rig, &"sword")
			probe_rejoined = true
		var facing_before_feedback := rig.facing_direction()
		CombatPresentationBridge.apply_resolved(view, rows, model)
		for row: Dictionary in rows:
			if row.get("type") == SimEvent.ACTOR_DIED and row.actor_id == player.actor_id:
				death_count += 1
				assert_true(rig.is_dead(), "The scoped terminal Arena path retires the originally latched rig.")
				assert_eq(rig.rendered_motion_id(), "death")
				assert_false(rig.apply_typed_action_event(start), "A stale start cannot revive or turn a dead Sling.")
			if row.get("actor_id") != player.actor_id or int(row.get("action_instance_id", 0)) != seq:
				continue
			match row.type:
				SimEvent.ACTION_CANCELLED:
					cancel_count += 1
					assert_eq(row.start_tick, start.start_tick)
				SimEvent.PROJECTILE_RELEASED:
					release_count += 1
				SimEvent.ATTACK_HIT:
					late_hit = rebind.accepted and step.tick > int(start.end_tick)
					assert_gt(int(row.applied_damage), 0)
					assert_eq(rig.facing_direction(), facing_before_feedback, "Detached old flight feedback cannot turn the new Sword.")
					assert_ne(rig.rendered_motion_id(), "slash_1", "An already released Sling shot cannot animate the new Sword.")
					assert_eq(view.fx_layer().count_kind(FxEffect.Kind.SLASH), 0)
	assert_eq(cancel_count, 1 if mode == &"cancel" else 0, String(mode))
	assert_eq(death_count, 1 if mode == &"death" else 0, String(mode))
	assert_eq(release_count, 1 if mode == &"swap" else 0, "Cancel/death cannot fabricate a later flight.")
	assert_eq(late_hit, mode == &"swap", "Only the real in-flight projectile survives the new committed family.")
	if mode != &"death":
		assert_true(probe_rejoined, "The lifecycle movement check actually ran.")
	host.stop()
