extends GutTest
## W2_WEARABLE_VERTICAL_SLICE "Product appearance": the five worn pieces on the
## real live rig, against registration.json mounts, pivots, rotation and scale.

const LiveRig = preload("res://game/presentation/characters/live/live_player_rig.gd")
const Wearables = preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")
const WeaponLooks = preload("res://game/presentation/characters/gear/v101_w2_weapon_visuals.gd")

## Draw-order probes: they only record what the body pass paints, in order.
class VectorProbe extends "res://game/presentation/characters/live/live_equipment_rig.gd":
	var painted: Array[String] = []

	func _draw() -> void:
		painted.clear()
		super._draw()

	func _capsule(a: Vector2, b: Vector2, width: float, color: Color) -> void:
		if color == BODY_DEPTH and a == _pose["l_elbow"]:
			painted.append("far_forearm")
		elif color == BODY_PRIMARY and a == _pose["hip"] and b == _pose["neck"]:
			painted.append("torso")
		super._capsule(a, b, width, color)

	func _draw_far_cuff() -> void:
		painted.append("far_cuff")
		super._draw_far_cuff()


class AtlasProbe extends "res://game/presentation/characters/live/live_atlas_body.gd":
	var painted: Array[String] = []

	func _draw() -> void:
		painted.clear()
		super._draw()

	func _paint(id: String, start: Vector2, end: Vector2, color: Color, rim: bool) -> void:
		if not rim and id in ["forearm_l", "torso"]:
			painted.append("far_forearm" if id == "forearm_l" else "torso")
		super._paint(id, start, end, color, rim)

	func _draw_far_cuff() -> void:
		painted.append("far_cuff")
		super._draw_far_cuff()


class ProbedRig extends "res://game/presentation/characters/live/live_player_rig.gd":
	var atlas := false

	func _build_body_renderer() -> Body:
		if atlas:
			return AtlasProbe.new()
		return VectorProbe.new()


## slot: [mount, pivot, rotation degrees, scale, z, cell]
const EXPECTED := {
	"helmet_cap": ["helmet_center", Vector2(64, 94), 90.0, 0.7115384615384616, 2, 0],
	"chest_shell": ["chest", Vector2(64, 64), 90.0, 0.625, 2, 0],
	"waist_band": ["waist", Vector2(64, 64), 0.0, 0.28846153846153844, 2, 0],
	"cuisse_l": ["leg_l", Vector2(64, 64), -90.0, 0.3137254901960784, 1, 1],
	"cuisse_r": ["leg_r", Vector2(64, 64), -90.0, 0.3137254901960784, 3, 2],
	"bracer_l": ["forearm_l", Vector2(64, 64), -90.0, 0.2222222222222222, 1, 0],
	"bracer_r": ["forearm_r", Vector2(64, 64), -90.0, 0.2222222222222222, 3, 1],
	"boot_l": ["boot_l", Vector2(52, 68), 0.0, 0.22448979591836735, 1, 0],
	"boot_r": ["boot_r", Vector2(52, 68), 0.0, 0.22448979591836735, 3, 1],
}


static func _row(slot: String) -> Dictionary:
	return {"item_instance_id": "item_" + slot, "template_id": "w2_wear_t1_" + slot, "slot_id": slot,
		"weapon_family": "", "tier": 1, "quality_id": "gold", "main_rolls": [], "affixes": []}


static func _full() -> Dictionary:
	var out := {}
	for slot: StringName in Wearables.SLOTS:
		out[String(slot)] = _row(String(slot))
	return out


static func _weapon(family: StringName) -> Dictionary:
	return {"item_instance_id": "item_w", "template_id": String(WeaponLooks.trial_template_id(family)),
		"slot_id": "weapon", "weapon_family": String(family), "tier": 1}


func after_each() -> void:
	ClassPreview.force_live = false


func _rig(equipment: Dictionary, family: StringName = &"") -> LiveRig:
	var rig := LiveRig.new()
	rig.configure(ActorRef.create(1, 1), &"base")
	rig.set_typed_weapon_family(family)
	rig.apply_equipment(equipment)
	add_child_autofree(rig)
	return rig


func _visible_names(rig: LiveRig) -> Array[String]:
	var names: Array[String] = []
	for slot: StringName in Wearables.SLOTS:
		for sprite: Sprite2D in rig.body_renderer().wearable_sprites(slot):
			if sprite.is_visible_in_tree():
				names.append(String(sprite.name).trim_prefix("Wearable_"))
	return names


func _legacy_visible(rig: LiveRig) -> Array[String]:
	var mounts: Array[String] = []
	for part: Node2D in rig.body_renderer().get("_armor_parts"):
		if part.visible:
			mounts.append(String(part.get_parent().name))
	return mounts


func test_each_piece_alone_uses_its_registration() -> void:
	for slot: StringName in Wearables.WORN_SLOTS:
		var rig := _rig({String(slot): _row(String(slot))})
		var sprites: Array[Sprite2D] = rig.body_renderer().wearable_sprites(slot)
		assert_eq(sprites.size(), Wearables.parts(Wearables.template_id(slot), 1, slot).size())
		assert_eq(_visible_names(rig).size(), sprites.size(), "Only the worn slot is drawn.")
		for sprite: Sprite2D in sprites:
			var want: Array = EXPECTED[String(sprite.name).trim_prefix("Wearable_")]
			assert_same(sprite.get_parent(), rig.body_renderer().mount_node(want[0]))
			assert_eq(sprite.offset, -want[1])
			assert_almost_eq(sprite.rotation_degrees, float(want[2]), 0.001)
			assert_almost_eq(sprite.scale.x, float(want[3]), 0.00001)
			assert_eq(sprite.scale.x, sprite.scale.y)
			assert_eq(sprite.z_index, want[4])
			var cell := sprite.texture as AtlasTexture
			assert_eq(cell.region, Rect2(128 * int(want[5]), 0, 128, 128))
			assert_eq(cell.atlas.resource_path, Wearables.DIR + String(slot) + "_atlas.png")


func test_equip_swap_unequip_and_fallback_clear_the_overlay() -> void:
	var rig := _rig({})
	assert_true(_visible_names(rig).is_empty())
	rig.apply_equipment(_full())
	assert_eq(_visible_names(rig).size(), 9, "Five worn slots; necklace and ring are icon only.")
	assert_true(rig.body_renderer().wearable_sprites(&"necklace").is_empty())
	assert_true(rig.body_renderer().wearable_sprites(&"ring").is_empty())
	var bad := _full()
	bad["helmet"]["tier"] = 2
	bad["chest"]["template_id"] = "w2_unknown"
	bad.erase("pants")
	rig.apply_equipment(bad)
	assert_eq(_visible_names(rig), ["bracer_l", "bracer_r", "boot_l", "boot_r"] as Array[String])
	rig.apply_equipment(_full())
	assert_eq(_visible_names(rig).size(), 9)
	assert_eq(rig.body_renderer().wearable_sprites(&"helmet").size(), 1, "No duplicate sprites.")
	rig.apply_equipment({})
	assert_true(_visible_names(rig).is_empty())


func test_leather_lining_follows_only_tier_one_registered_sprites() -> void:
	var rig := _rig(_full())
	var body := rig.body_renderer()
	var upgraded := _full()
	for slot: StringName in [&"boots", &"gloves"]:
		upgraded[String(slot)].merge({"tier": 2, "template_id": "w2_wear_t2_" + String(slot)}, true)
		var sprites := body.wearable_sprites(slot)
		for sprite: Sprite2D in sprites:
			if sprite.name == &"Wearable_bracer_l":
				assert_eq(sprite.get_child_count(), 0, "Far cuff is painted by the body pass.")
				continue
			var lining := sprite.get_child(0) as Wearables.LeatherLining
			assert_not_null(lining)
			assert_true(lining.show_behind_parent)
			assert_eq(lining.boot, slot == &"boots")
			rig.apply_equipment(_full())
			assert_eq(sprite.get_child_count(), 1)
			assert_same(sprite.get_child(0), lining)
			body.set_body_only(true)
			assert_false(lining.is_visible_in_tree())
			body.set_body_only(false)
			assert_true(lining.is_visible_in_tree())
	rig.apply_equipment(upgraded)
	for slot: StringName in [&"boots", &"gloves"]:
		for sprite: Sprite2D in body.wearable_sprites(slot):
			assert_eq(sprite.get_child_count(), 0, "Higher tiers retain their own art.")


func test_hide_reset_and_mirroring_follow_the_rig() -> void:
	var rig := _rig(_full())
	rig.body_renderer().set_body_only(true)
	assert_true(_visible_names(rig).is_empty())
	rig.body_renderer().set_body_only(false)
	assert_eq(_visible_names(rig).size(), 9)
	var sprite: Sprite2D = rig.body_renderer().wearable_sprites(&"helmet")[0]
	var right := sprite.global_transform
	rig.body_renderer().set_facing_left(true)
	var left := sprite.global_transform
	assert_lt(left.determinant() * right.determinant(), 0.0, "Mirrored exactly once by the rig.")


func test_legacy_armor_never_draws_under_a_wearable_and_returns() -> void:
	var armor := {"armor": {"template_id": "hollow_plate"}}
	var rig := _rig(armor)
	var before := _legacy_visible(rig)
	assert_true(before.has("chest") and before.has("forearm_r") and before.has("boot_l"))
	var both := armor.duplicate()
	both.merge({"chest": _row("chest"), "gloves": _row("gloves")})
	rig.apply_equipment(both)
	var during := _legacy_visible(rig)
	for mount: String in ["chest", "shoulder_l", "shoulder_r", "forearm_l", "forearm_r"]:
		assert_false(during.has(mount), mount)
	assert_true(during.has("boot_l") and during.has("waist"), "Uncovered places keep the legacy look.")
	rig.apply_equipment(armor)
	assert_eq(_legacy_visible(rig), before)


func test_armor_gloves_layer_with_emberguard_and_slingshot() -> void:
	for family: StringName in [&"gloves", &"slingshot", &"sword"]:
		var equipment := _full()
		equipment["weapon"] = _weapon(family)
		var rig := _rig(equipment, family)
		var body := rig.body_renderer()
		assert_eq(body.get_loadout(), String(family))
		# The far cuff yields to the Emberguard pair; all other pieces stay.
		assert_eq(_visible_names(rig).size(), 8 if family == &"gloves" else 9, String(family))
		assert_eq(_visible_names(rig).has("bracer_l"), family != &"gloves")
		assert_true(_visible_names(rig).has("bracer_r"))
		var bracers := body.wearable_sprites(&"gloves")
		for bracer: Sprite2D in bracers:
			assert_true(String(bracer.get_parent().name).begins_with("forearm_"), "Never a hand mount.")
		if family == &"gloves":
			var fists: Array[Sprite2D] = body.registered_glove_sprites()
			assert_eq(fists.size(), 2)
			for fist: Sprite2D in fists:
				assert_true(fist.visible)
			assert_gt(fists[0].z_index, bracers[1].z_index, "Near gauntlet covers the near cuff.")
		elif family == &"slingshot":
			assert_gt(body.slingshot_fork().z_index, bracers[1].z_index)
		else:
			assert_gt(body.weapon_node().z_index, bracers[1].z_index)


func test_far_cuff_is_painted_between_the_far_arm_and_the_torso() -> void:
	for atlas: bool in [false, true]:
		for tier: int in [1, 2, 3]:
			var row := _row("gloves")
			row["template_id"] = "w2_wear_t%d_gloves" % tier
			row["tier"] = tier
			var rig := ProbedRig.new()
			rig.atlas = atlas
			rig.configure(ActorRef.create(1, 1), &"base")
			rig.apply_equipment({"gloves": row})
			add_child_autofree(rig)
			await wait_process_frames(2)
			var body := rig.body_renderer()
			var note := "atlas=%s tier=%d" % [atlas, tier]
			assert_eq(body.get("painted"), ["far_forearm", "far_cuff", "torso"] as Array[String], note)
			var cuffs := body.wearable_sprites(&"gloves")
			assert_eq(cuffs.size(), 2, note)
			assert_eq(cuffs[0].visibility_layer, 0, "The far sprite never paints over the body. " + note)
			assert_ne(cuffs[1].visibility_layer, 0, "The near cuff still paints itself. " + note)
			assert_true(cuffs[0].is_visible_in_tree(), note)
			# The body pass uses the mounted registration, mirrored once, in both facings.
			for left: bool in [false, true]:
				body.set_facing_left(left)
				var mounted: Transform2D = body.get_global_transform().affine_inverse() * cuffs[0].global_transform
				var drawn: Transform2D = body.far_cuff_transform()
				assert_true(drawn.is_equal_approx(mounted), "%s left=%s" % [note, left])
				assert_eq(drawn.determinant() < 0.0, left, note)


func test_preview_rig_shows_the_same_wearables() -> void:
	ClassPreview.force_live = true
	var preview: ClassPreview = add_child_autofree(ClassPreview.create(&"base", _full(), 200.0, false, true))
	await wait_process_frames(2)
	assert_eq(_visible_names(preview.rig as LiveRig).size(), 9)


func test_far_cuff_returns_when_the_emberguard_pair_leaves() -> void:
	var equipment := _full()
	equipment["weapon"] = _weapon(&"gloves")
	var rig := _rig(equipment, &"gloves")
	assert_false(_visible_names(rig).has("bracer_l"))
	rig.set_typed_weapon_family(&"sword")
	rig.apply_equipment(_full())
	assert_true(_visible_names(rig).has("bracer_l"))
	rig.apply_equipment({})
	assert_true(_visible_names(rig).is_empty())


func test_floating_loot_cue_uses_the_readable_wearable_name() -> void:
	var arena := ArenaView.new()
	add_child_autofree(arena)
	var event := {"type": "enemy_reward", "attempt_id": 1, "session_generation": 1, "character_id": "char_1",
		"spawn_id": "w1c0s0", "exp": 0, "loot_status": "admitted", "loot_template_id": "w2_wear_t1_chest"}
	# No combat snapshot here: give the cue layer a ground anchor to spawn on.
	arena.get("_fx_layer").get("_anchors")[-1] = Vector2(100, 100)
	arena.apply_published_event(event)
	var texts: Array = arena.get("_fx_layer").call("live_effects").map(func(row: Dictionary) -> String: return row["text"])
	assert_has(texts, "Chest Armor")
	assert_eq(event["loot_template_id"], "w2_wear_t1_chest", "The published row is not mutated.")


func _pointer_tap(view: SubViewport, target: Control) -> void:
	var point := target.get_global_rect().get_center()
	assert_true(target.is_visible_in_tree() and view.get_visible_rect().has_point(point))
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	view.push_input(motion, true)
	await wait_process_frames(1)
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		click.pressed = down
		click.position = point
		click.global_position = point
		view.push_input(click, true)
		await wait_process_frames(1)


func test_pack_try_on_changes_only_the_private_portrait_and_restores_on_selection() -> void:
	const Pack = preload("res://game/presentation/screens/inventory/pack_popup.gd")
	const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
	ClassPreview.force_live = true
	var chest := _row("chest")
	var helmet := _row("helmet")
	var gloves := _row("gloves")
	var swap := _row("helmet")
	swap.merge({"template_id":"w2_wear_t2_helmet", "tier":2, "item_instance_id":"item_new_helmet"}, true)
	var invalid := _row("boots")
	invalid["tier"] = 3
	var model := {"app_state": "MENU", "selected_character_id": "char_1",
		"pack_layout_path": "user://try-on-test.json",
		"equipment": {"helmet": helmet}, "inventory": [chest, _row("ring"), invalid, swap],
		"stash": [gloves]}
	var before := model.duplicate(true)
	var commands: Array[String] = []
	var built := Pack.build(model, true, Widgets.new(), {
		"equip": func(id: String): commands.append(id),
		"transfer_stash": func(id: String, _deposit: bool): commands.append(id)})
	var popup: Control = built["root"]
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	add_child_autofree(viewport)
	viewport.add_child(popup)
	await wait_process_frames(3)
	var portrait := popup.find_child("EquippedKane", true, false) as ClassPreview
	var rig := portrait.rig as LiveRig
	var button := popup.find_child("PackTryOn", true, false) as Button
	var marker := popup.find_child("Slot_chest", true, false).get_node("PreviewMarker") as Control
	var helmet_marker := popup.find_child("Slot_helmet", true, false).get_node("PreviewMarker") as Control
	assert_false(marker.visible)
	assert_eq(marker.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_false(popup.find_child("Slot_ring", true, false).has_node("PreviewMarker"))
	var inspect: Callable = built["inspect"]
	assert_false(button.visible)
	await _pointer_tap(viewport, popup.find_child("Item_item_chest", true, false))
	assert_eq(Pack.focus_anchor(popup)["pinned_id"], "item_chest")
	assert_true(button.visible)
	assert_eq(_visible_names(rig), ["helmet_cap"])
	await _pointer_tap(viewport, button)
	assert_eq(Pack.focus_anchor(popup)["pinned_id"], "item_chest")
	assert_eq(_visible_names(rig), ["helmet_cap", "chest_shell"])
	assert_true(marker.visible)
	assert_false(helmet_marker.visible)
	assert_eq(portrait.viewport.render_target_update_mode, SubViewport.UPDATE_ONCE)
	assert_eq(Pack.selection(popup)["equipped"], {})
	assert_eq((popup.find_child("Slot_chest", true, false) as Button).get_meta("item_id"), "")
	await _pointer_tap(viewport, button)
	assert_eq(_visible_names(rig), ["helmet_cap"])
	assert_false(marker.visible)
	inspect.call({"selected": swap, "equipped": helmet})
	button.pressed.emit()
	assert_true(helmet_marker.visible)
	assert_eq(rig.gear_entry(&"helmet").tier, 2)
	assert_eq(Pack.selection(popup)["equipped"], helmet)
	assert_eq((popup.find_child("Slot_helmet", true, false) as Button).get_meta("item_id"), "item_helmet")
	inspect.call({"selected": gloves})
	assert_false(helmet_marker.visible)
	assert_eq(rig.gear_entry(&"helmet").tier, 1)
	assert_true(button.visible)
	button.pressed.emit()
	assert_has(_visible_names(rig), "bracer_r")
	for row: Dictionary in [_row("ring"), invalid, helmet]:
		inspect.call({"selected": row})
		assert_false(button.visible)
		assert_eq(_visible_names(rig), ["helmet_cap"])
	inspect.call({"selected": chest})
	button.pressed.emit()
	inspect.call({})
	assert_false(button.visible)
	assert_eq(_visible_names(rig), ["helmet_cap"])
	assert_eq(model, before)
	assert_true(commands.is_empty())
	inspect.call({"selected": chest})
	button.pressed.emit()
	(popup.find_child("Equip_item_chest", true, false) as Button).pressed.emit()
	assert_eq(commands, ["item_chest"])
	await get_tree().process_frame
