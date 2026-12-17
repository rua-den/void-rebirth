extends GutTest
## Actual Godot nodes/textures and one solved fixture body; no combat or native claims.

const Looks = preload("res://game/presentation/characters/gear/v101_w2_weapon_visuals.gd")
const Kit = preload("res://tests/integration/V101_W2_BASE/visible_kit/w2_weapon_visible_test_kit.tscn")
const Model = preload("res://game/presentation/mvp/skills/v101_weapon_skill_panel_model.gd")
const FAMILIES: Array[StringName] = [&"sword", &"slingshot", &"wand", &"gloves", &"dagger"]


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
	var expected := {
		&"sword": Looks.Readiness.SEALED_W1,
		&"slingshot": Looks.Readiness.UNAVAILABLE,
		&"wand": Looks.Readiness.SEALED_W1,
		&"gloves": Looks.Readiness.REVIEW_ONLY,
		&"dagger": Looks.Readiness.REVIEW_ONLY,
	}
	var ids: Array[StringName] = []
	for family: StringName in FAMILIES:
		var id := Looks.trial_template_id(family)
		ids.append(id)
		var art := Looks.find_look(id, family, &"weapon")
		assert_not_null(art)
		assert_eq(art.template_id, StringName("w2_trial_v2_%s" % family))
		assert_eq(art.family_id, family)
		assert_eq(art.readiness, expected[family])
		assert_eq(art.slot_id, &"weapon")
		if family == &"slingshot":
			assert_true(art.candidate.is_empty())
			assert_eq(art.art_name, "")
			assert_eq(art.sealed_template_id, &"")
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
	var expected_count := {&"sword": 1, &"slingshot": 0, &"wand": 1, &"gloves": 2, &"dagger": 1}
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
		if family == &"slingshot":
			assert_null(kit.shown_icon())
			assert_eq(body.get_equipment(), "none")
			assert_false(body.weapon_node().visible)
			var prior := body.registered_weapon_sprite()
			assert_true(prior == null or not prior.visible)
			assert_true(kit.art_error().contains("không dùng mẫu Cung"))
			continue
		assert_not_null(kit.shown_icon())
		assert_eq(kit.shown_icon().get_size(), Vector2(128, 128))
		assert_eq(kit.art_error(), "")
		assert_eq(body.equipped_armor_tier(), 0)
		for part: Sprite2D in parts:
			assert_true(part.texture is AtlasTexture)
			assert_true(part.visible)
		if family == &"sword" or family == &"wand":
			var expected := Looks.W1_LOOKS.find_look(&"w1_starter_sword" if family == &"sword" else &"w1_starter_wand")
			assert_true(is_same(body.registered_weapon_sprite(), parts[0]))
			assert_eq((parts[0].texture as AtlasTexture).atlas, expected["atlas"])
			assert_eq(kit.shown_icon(), expected["icon"])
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
			assert_eq(parts[0].get_parent(), mount)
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


func test_editor_kit_fits_two_unscaled_viewports_and_never_claims_live_cooldown() -> void:
	for size_px: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var instance := _at(size_px)
		var kit: V101W2VisibleWeaponKit = instance.kit
		var viewport: SubViewport = instance.viewport
		var skill_panel := kit.find_child("Skills", true, false) as V101WeaponSkillPanel
		var stage := kit.find_child("ActorSpace", true, false) as Control
		var source := kit.find_child("ArtSource", true, false) as Label
		for family: StringName in FAMILIES:
			assert_true(kit.select_family(family))
			await get_tree().process_frame
			await get_tree().process_frame
			assert_eq(viewport.size, size_px)
			assert_true(_inside(kit, stage.get_global_rect()), "%s left stage %s" % [size_px, stage.get_global_rect()])
			assert_true(_inside(kit, skill_panel.get_global_rect()), "%s skills %s" % [size_px, skill_panel.get_global_rect()])
			assert_lt(stage.get_global_rect().end.x, skill_panel.get_global_rect().position.x)
			assert_true(_inside(kit, source.get_global_rect()))
			assert_gt(stage.size.y, 100.0)
			assert_true(_inside(stage, Rect2(kit.fixture_body().global_position, Vector2.ONE)))
			for sprite: Sprite2D in kit.shown_sprites():
				assert_true(_inside(stage, sprite.global_transform * sprite.get_rect()),
					"%s registered art stays inside %s preview" % [family, size_px])
			var row := skill_panel.find_child("Family_" + String(family), true, false)
			var state := row.find_child("LiveCooldown", true, false) as Label
			var base := row.find_child("BaseCooldown", true, false) as Label
			assert_eq(state.text, "Chưa có dữ liệu hồi chiêu")
			if family == &"sword":
				assert_eq(base.text, "Hồi chiêu gốc · " + Model.seconds_vi(180))
			elif family == &"wand":
				assert_eq(base.text, "Hồi chiêu gốc · " + Model.seconds_vi(150))
			else:
				assert_eq(base.text, "Hồi chiêu gốc · Chưa có dữ liệu")
			if family == &"slingshot":
				assert_true(source.text.contains("Chưa có art đúng dòng"))
			elif family in [&"gloves", &"dagger"]:
				assert_true(source.text.contains("chưa duyệt lắp"))
			else:
				assert_true(source.text.contains("Art W1 đã duyệt"))
		print("visible kit viewport=", size_px, " stage=", stage.get_global_rect(),
			" skills=", skill_panel.get_global_rect(), " one isolated body, authored copy only")
		await get_tree().process_frame
