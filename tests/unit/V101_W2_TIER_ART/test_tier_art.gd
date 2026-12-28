extends GutTest
## Owner-approved Tier II/III looks (and the Tier I Bow): every registered row, the live rig,
## the Pack icons and fail-closed fallbacks. These are view fixtures; real campaign pickups
## and their save/equip paths are checked separately by the reward suites.

const TierArt = preload("res://game/presentation/characters/gear/v101_tier_art.gd")
const LiveRig = preload("res://game/presentation/characters/live/live_player_rig.gd")
const Wearables = preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")
const Looks = preload("res://game/presentation/characters/gear/v101_w2_weapon_visuals.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")
const ItemNames = preload("res://game/presentation/ui/shared/item_names.gd")
const PackPopup = preload("res://game/presentation/screens/inventory/pack_popup.gd")
const Slingshot = preload("res://game/presentation/characters/live/slingshot_r01_visual.gd")

const LIVE: Array[StringName] = [&"sword", &"slingshot", &"wand", &"gloves", &"dagger"]


## Replaced sprites are queue_freed; let them go before GUT counts orphans.
func after_each() -> void:
	await wait_process_frames(2)


static func _weapon_row(id: StringName, family: StringName, tier: int, quality := "bronze") -> Dictionary:
	return {"item_instance_id": "item_w", "template_id": String(id), "slot_id": "weapon",
		"weapon_family": String(family), "tier": tier, "quality_id": quality}


static func _wear_row(slot: StringName, tier: int, quality := "bronze") -> Dictionary:
	return {"item_instance_id": "item_" + String(slot), "template_id": "w2_wear_t%d_%s" % [tier, slot],
		"slot_id": String(slot), "weapon_family": "", "tier": tier, "quality_id": quality,
		"main_rolls": [], "affixes": []}


static func _outfit(tier: int) -> Dictionary:
	var out := {}
	for slot: StringName in Wearables.SLOTS:
		out[String(slot)] = _wear_row(slot, tier)
	return out


func _rig(equipment: Dictionary, family: StringName = &"") -> LiveRig:
	var rig := LiveRig.new()
	rig.configure(ActorRef.create(1, 1), &"base")
	rig.set_typed_weapon_family(family)
	rig.apply_equipment(equipment)
	add_child_autofree(rig)
	return rig


func _wear(rig: LiveRig, family: StringName, row: Dictionary) -> void:
	rig.set_typed_weapon_family(family)
	rig.apply_equipment({"weapon": row})


## Every visible registered sprite on the rig as [name, source file].
func _shown(rig: Node) -> Array[Array]:
	var out: Array[Array] = []
	for node: Node in rig.find_children("*", "Sprite2D", true, false):
		var sprite := node as Sprite2D
		if sprite.is_visible_in_tree() and sprite.texture is AtlasTexture:
			out.append([String(sprite.name), (sprite.texture as AtlasTexture).atlas.resource_path])
	return out


func _files(rig: Node) -> Array:
	var seen := {}
	for row: Array in _shown(rig):
		seen[row[1]] = true
	return seen.keys()


func _check_parts(row: Dictionary, mounts: Node, label: String) -> void:
	for part: Dictionary in row["parts"]:
		var region: Rect2 = part["region"]
		assert_true(Rect2(Vector2.ZERO, row["atlas_size"]).encloses(region), label)
		assert_true(Rect2(Vector2.ZERO, region.size).has_point(part["pivot"]), label)
		assert_not_null(mounts.mount_node(part["mount"]), "%s mount %s" % [label, part["mount"]])


func test_every_row_loads_and_matches_its_recorded_digest() -> void:
	var body: Node = _rig({}).body_renderer()
	assert_eq(TierArt.WEAPONS.size(), 31, "fifteen families at two tiers and the Tier I Bow")
	assert_eq(TierArt.WEARABLES.size(), 14)
	assert_eq(TierArt.EFFECTS.size(), 30)
	for family: StringName in V101ItemTemplate.FAMILY_CLASSES:
		for tier: int in [2, 3]:
			assert_false(TierArt.weapon(TierArt.weapon_id(family, tier)).is_empty(), "%s %d" % [family, tier])
			assert_false(TierArt.effect(family, tier).is_empty(), "%s %d effect" % [family, tier])
	var rows: Dictionary = TierArt.WEAPONS.merged(TierArt.WEARABLES)
	for id: StringName in rows:
		var row: Dictionary = rows[id]
		var stem: String = TierArt.EQUIPMENT_DIR + String(row["stem"])
		assert_eq(FileAccess.get_sha256(stem + "_icon.png"), row["icon_sha256"], String(id))
		assert_not_null(TierArt.icon(row), String(id))
		if (row["parts"] as Array).is_empty():
			assert_null(TierArt.atlas(row), String(id))
			continue
		assert_eq(FileAccess.get_sha256(stem + "_atlas.png"), row["atlas_sha256"], String(id))
		assert_not_null(TierArt.atlas(row), String(id))
		_check_parts(row, body, String(id))
	for key: StringName in TierArt.EFFECTS:
		var sheet: Dictionary = TierArt.EFFECTS[key]
		assert_eq(FileAccess.get_sha256(TierArt.EFFECT_DIR + String(sheet["stem"]) + ".png"), sheet["sha256"], String(key))
		assert_not_null(TierArt.effect_texture(sheet["family"], sheet["tier"]), String(key))
		for cue: Array in sheet["cues"].values():
			var size: Vector2 = sheet["size"]
			assert_true(cue[0] + 128 * (cue[3] as Array).size() <= size.x and size.y == 128.0, String(key))


func test_live_families_render_on_the_rig_in_both_facings() -> void:
	for family: StringName in LIVE:
		for tier: int in [2, 3]:
			var id := TierArt.weapon_id(family, tier)
			var rig := _rig({"weapon": _weapon_row(id, family, tier)}, family)
			var expected: String = TierArt.EQUIPMENT_DIR + String(TierArt.weapon(id)["stem"]) + "_atlas.png"
			for left: bool in [false, true]:
				rig.body_renderer().set_facing_left(left)
				var shown := _shown(rig)
				assert_eq(shown.size(), 2 if family == &"gloves" else 1, "%s %d" % [family, tier])
				for row: Array in shown:
					assert_eq(row[1], expected, "%s %d" % [family, tier])
			var expected_loadout := "staff" if family == &"wand" else String(family)
			assert_eq(rig.body_renderer().get_loadout(), expected_loadout)


func test_tier_swaps_rebuild_without_stale_or_duplicate_sprites() -> void:
	for family: StringName in LIVE:
		var rig := _rig({}, family)
		for tier: int in [1, 2, 3, 2, 1]:
			var id := Looks.trial_template_id(family) if tier == 1 else TierArt.weapon_id(family, tier)
			_wear(rig, family, _weapon_row(id, family, tier))
			var files := _files(rig)
			assert_eq(files.size(), 1, "%s T%d %s" % [family, tier, files])
			assert_eq(String(files[0]).contains("w2_tier"), tier > 1, "%s T%d" % [family, tier])
			var count := _shown(rig).size()
			assert_eq(count, 2 if family == &"gloves" else 1, "%s T%d" % [family, tier])


func test_full_outfits_render_and_swap_with_tier_one() -> void:
	var rig := _rig({})
	for tier: int in [1, 2, 3, 1, 3]:
		rig.apply_equipment(_outfit(tier))
		var shown := _shown(rig)
		assert_eq(shown.size(), 10 if tier == 3 else 9, "T%d; Tier III adds the near shoulder" % tier)
		for row: Array in shown:
			assert_eq(String(row[1]).contains("gear_shared_t%d_" % tier), tier > 1, str(row))
		for left: bool in [false, true]:
			rig.body_renderer().set_facing_left(left)
			assert_eq(_shown(rig).size(), shown.size())
	for slot: StringName in Wearables.WORN_SLOTS:
		for tier: int in [2, 3]:
			var row := _wear_row(slot, tier)
			var parts := Wearables.parts(StringName(row["template_id"]), tier, slot)
			assert_false(parts.is_empty(), "%s %d" % [slot, tier])
			var alone := _rig({String(slot): row})
			assert_eq(_shown(alone).size(), parts.size())
	rig.apply_equipment({})
	assert_true(_shown(rig).is_empty())


func test_far_cuff_still_yields_to_higher_tier_gauntlets() -> void:
	var equipment := _outfit(3)
	equipment["weapon"] = _weapon_row(TierArt.weapon_id(&"gloves", 2), &"gloves", 2)
	var rig := _rig(equipment, &"gloves")
	var names: Array = _shown(rig).map(func(row: Array) -> String: return row[0])
	assert_does_not_have(names, "Wearable_bracer_l")
	assert_has(names, "Wearable_bracer_r")


func test_quality_never_changes_the_art_and_pack_shows_every_family() -> void:
	for id: StringName in TierArt.WEAPONS:
		var row: Dictionary = TierArt.WEAPONS[id]
		var family: StringName = row["family"]
		var seen: Array = []
		for quality: String in ["bronze", "silver", "gold"]:
			var entry := PackPopup.View._typed_look(_weapon_row(id, family, row["tier"], quality), "weapon")
			var node: Control = autofree(GearIcon.create(entry, 40.0))
			var icon: Texture2D = node.call("registered_icon_texture")
			assert_not_null(icon, String(id))
			seen.append(icon.resource_path)
		assert_eq(seen.count(seen[0]), 3, String(id))
		assert_eq(seen[0], TierArt.EQUIPMENT_DIR + String(row["stem"]) + "_icon.png")
		assert_eq(ItemNames.of(String(id)), String(family).capitalize())
	for id: StringName in TierArt.WEARABLES:
		var row: Dictionary = TierArt.WEARABLES[id]
		var entry := PackPopup.View._typed_look(_wear_row(row["slot"], row["tier"], "gold"), String(row["slot"]))
		var node: Control = autofree(GearIcon.create(entry, 40.0))
		assert_eq((node.call("registered_icon_texture") as Texture2D).resource_path,
			TierArt.EQUIPMENT_DIR + String(row["stem"]) + "_icon.png")
		assert_eq(entry.display_name, Wearables.NAMES[row["slot"]])


func test_families_without_combat_get_no_held_prop_or_motion() -> void:
	var candidates := V101ItemTemplate.FAMILY_CLASSES.keys()
	candidates.append(&"unknown_weapon")
	for family: StringName in candidates:
		if family in LIVE or family in V101ItemTemplate.RANK_I_WEAPON_FAMILIES:
			continue
		var id := TierArt.weapon_id(family, 2)
		assert_null(Looks.find_look(id, family, &"weapon"), String(family))
		var rig := _rig({"weapon": _weapon_row(id, family, 2)}, family)
		assert_true(_shown(rig).is_empty(), String(family))
		assert_eq(rig.body_renderer().get_loadout(), "sword", "stock fallback")


func test_unknown_or_mismatched_rows_keep_the_fallback() -> void:
	var id := TierArt.weapon_id(&"sword", 2)
	assert_null(Looks.find_trial_look(id, &"wand", &"weapon"), "wrong family")
	assert_null(Looks.find_trial_look(id, &"sword", &"helmet"), "wrong slot")
	assert_null(Looks.find_trial_look(&"weapon_warrior_t4_sword", &"sword", &"weapon"))
	for bad: Dictionary in [_weapon_row(id, &"sword", 3), _weapon_row(&"weapon_warrior_t4_sword", &"sword", 4),
			_weapon_row(&"w2_unknown", &"sword", 1)]:
		var rig := _rig({"weapon": bad}, &"sword")
		assert_true(_shown(rig).is_empty(), str(bad))
	var wrong_tier := PackPopup.View._typed_look(_weapon_row(id, &"sword", 3), "weapon")
	var node: Control = autofree(GearIcon.create(wrong_tier, 40.0))
	assert_null(node.call("registered_icon_texture"))
	assert_null(Wearables.icon(&"w2_wear_t2_helmet", 3, &"helmet"))
	assert_null(Wearables.icon(&"w2_wear_t4_helmet", 4, &"helmet"))
	assert_true(Wearables.parts(&"w2_wear_t3_chest", 3, &"helmet").is_empty())
	assert_true(TierArt.effect(&"sword", 1).is_empty(), "Tier I effects stay with the live table.")


func test_tier_one_looks_are_untouched() -> void:
	for family: StringName in LIVE:
		var rig := _rig({"weapon": _weapon_row(Looks.trial_template_id(family), family, 1)}, family)
		for row: Array in _shown(rig):
			assert_false(String(row[1]).contains("w2_tier"), str(row))
		assert_false(_shown(rig).is_empty(), String(family))


func test_higher_tier_slingshot_draws_with_its_own_band_and_pouch() -> void:
	var rig := _rig({}, &"slingshot")
	for tier: int in [2, 3, 2]:
		var id := TierArt.weapon_id(&"slingshot", tier)
		_wear(rig, &"slingshot", _weapon_row(id, &"slingshot", tier))
		rig.body_renderer().get("_slingshot_visual").show_pose(true, true)
		var shown := _shown(rig)
		assert_eq(shown.size(), 4, "fork, pouch and two bands")
		for row: Array in shown:
			assert_eq(row[1], TierArt.EQUIPMENT_DIR + String(TierArt.weapon(id)["stem"]) + "_atlas.png")


func test_a_loaded_tier_texture_stays_alive_without_an_owner() -> void:
	var rows: Array = [TierArt.weapon(TierArt.weapon_id(&"claws", 3)), TierArt.wearable(&"w2_wear_t3_ring"),
		TierArt.weapon(TierArt.weapon_id(&"rod", 2))]
	for row: Dictionary in rows:
		# Only a weak reference survives this statement, as after a CanvasItem draw call.
		var weak: WeakRef = weakref(TierArt.icon(row))
		assert_not_null(weak.get_ref(), "%s icon was freed" % row["stem"])
		assert_same(TierArt.icon(row), weak.get_ref(), "no reload per redraw")
	var sheet: WeakRef = weakref(TierArt.effect_texture(&"saber", 3))
	assert_not_null(sheet.get_ref(), "effect sheet was freed")


func test_non_numeric_tier_falls_back_without_an_error() -> void:
	var id := TierArt.weapon_id(&"sword", 2)
	for bad: Variant in ["2", null, [2], {"tier": 2}]:
		var row := _weapon_row(id, &"sword", 2)
		row["tier"] = bad
		var entry: GearDisplay.Entry = GearDisplay.from_equipment({"weapon": row})[&"weapon"]
		assert_eq(entry.template_id, &"", "default look for tier %s" % [bad])
		assert_true(_shown(_rig({"weapon": row}, &"sword")).is_empty(), str(bad))
	var exact: GearDisplay.Entry = GearDisplay.from_equipment({"weapon": _weapon_row(id, &"sword", 2)})[&"weapon"]
	assert_eq(exact.template_id, id)


func test_near_match_ids_bind_nothing() -> void:
	for bad: StringName in [&"weapon_warrior_t2_sword_r01", &"Weapon_warrior_t2_sword", &"weapon_warrior_t2_Sword",
			&"weapon_warrior_t2_sword ", &"weapon_warrior_t2_swor"]:
		assert_true(TierArt.weapon(bad).is_empty(), String(bad))
		assert_null(Looks.find_look(bad, &"sword", &"weapon"), String(bad))
		assert_true(_shown(_rig({"weapon": _weapon_row(bad, &"sword", 2)}, &"sword")).is_empty(), String(bad))
		var node: Control = autofree(GearIcon.create(PackPopup.View._typed_look(_weapon_row(bad, &"sword", 2), "weapon"), 40.0))
		assert_null(node.call("registered_icon_texture"), String(bad))
	for bad: StringName in [&"w2_wear_t2_helmets", &"W2_wear_t2_helmet", &"w2_wear_t2_Helmet",
			&"w2_wear_t2_helmet_r03", &"gear_shared_t2_helmet"]:
		assert_eq(Wearables.slot_of(bad), &"", String(bad))
		assert_null(Wearables.icon(bad, 2, &"helmet"), String(bad))
		var row := _wear_row(&"helmet", 2)
		row["template_id"] = String(bad)
		assert_true(_shown(_rig({"helmet": row})).is_empty(), String(bad))


## Every drawn cell equals its registered part, on its socket, mirrored once with the rig.
func _check_drawn(rig: LiveRig, row: Dictionary, label: String) -> void:
	var file: String = TierArt.EQUIPMENT_DIR + String(row["stem"]) + "_atlas.png"
	var rights := {}
	var checked := 0
	for left: bool in [false, true]:
		rig.body_renderer().set_facing_left(left)
		for node: Node in rig.find_children("*", "Sprite2D", true, false):
			var sprite := node as Sprite2D
			if not sprite.is_visible_in_tree() or not sprite.texture is AtlasTexture \
					or (sprite.texture as AtlasTexture).atlas.resource_path != file:
				continue
			var region: Rect2 = (sprite.texture as AtlasTexture).region
			var matching: Array = (row["parts"] as Array).filter(func(part: Dictionary) -> bool: return part["region"] == region)
			assert_eq(matching.size(), 1, "%s %s draws an unregistered cell %s" % [label, sprite.name, region])
			if matching.size() != 1:
				continue
			var part: Dictionary = matching[0]
			var at := "%s %s left=%s" % [label, part["part_id"], left]
			# Single held weapons hang on the existing weapon node of the main hand.
			var single: bool = String(sprite.name) == "RegisteredWeapon"
			var socket: Node2D = rig.body_renderer().weapon_node() if single else rig.body_renderer().mount_node(part["mount"])
			assert_same(sprite.get_parent(), socket, at)
			assert_eq(sprite.offset, -(part["pivot"] as Vector2), at)
			var scale: Vector2 = part["scale"]
			var elastic: bool = String(part["part_id"]) == "elastic"
			if elastic:
				# The band stretches along its length from the fork tip to the pouch.
				var fork: Sprite2D = rig.body_renderer().slingshot_fork()
				var tips: Array = (row["parts"] as Array)[0]["endpoints"]
				var ends: Array = part["endpoints"]
				var start := sprite.global_position
				assert_true(tips.any(func(tip: Vector2) -> bool: return start.distance_to(fork.to_global(tip + fork.offset)) < 0.05), at)
				assert_almost_eq(sprite.scale.y, scale.y, 0.00001, at)
				assert_lt(sprite.to_global(ends[1] + sprite.offset).distance_to(
					rig.body_renderer().mount_node("off_hand").global_position), 40.0, at)
			else:
				assert_almost_eq(sprite.rotation_degrees, float(part["rotation_degrees"]), 0.001, at)
				assert_almost_eq(sprite.scale.x, scale.x, 0.00001, at)
				assert_almost_eq(sprite.scale.y, scale.y, 0.00001, at)
				var expected := socket.global_transform * Transform2D(deg_to_rad(part["rotation_degrees"]), scale, 0.0, Vector2.ZERO)
				assert_true(sprite.global_transform.is_equal_approx(expected), at)
				var key := String(part["part_id"])
				if not left:
					rights[key] = sprite.global_transform
				else:
					var right: Transform2D = rights[key]
					var mirrored := sprite.global_transform
					assert_lt(mirrored.determinant() * right.determinant(), 0.0, at + " mirrored once")
					assert_almost_eq(mirrored.origin.x - rig.global_position.x, rig.global_position.x - right.origin.x, 0.05, at)
					assert_almost_eq(mirrored.origin.y, right.origin.y, 0.05, at)
			checked += 1
	assert_gt(checked, 0, label)


func test_drawn_sockets_match_the_registered_rows_in_both_facings() -> void:
	for family: StringName in LIVE:
		for tier: int in [2, 3]:
			var id := TierArt.weapon_id(family, tier)
			var rig := _rig({"weapon": _weapon_row(id, family, tier)}, family)
			if family == &"slingshot":
				rig.body_renderer().get("_slingshot_visual").show_pose(true, true)
			_check_drawn(rig, TierArt.weapon(id), "%s T%d" % [family, tier])
	for tier: int in [2, 3]:
		for slot: StringName in Wearables.WORN_SLOTS:
			var row := _wear_row(slot, tier)
			_check_drawn(_rig({String(slot): row}), TierArt.wearable(StringName(row["template_id"])), "%s T%d" % [slot, tier])


## The draw pose is solved from constants; a row that disagrees would leave the band off the hands.
func test_slingshot_rows_agree_with_the_draw_pose_constants() -> void:
	for tier: int in [2, 3]:
		var parts: Array = TierArt.weapon(TierArt.weapon_id(&"slingshot", tier))["parts"]
		assert_eq(parts[0]["endpoints"], Slingshot.FORK_TIPS)
		assert_eq(parts[0]["pivot"], Slingshot.FORK_PIVOT)
		assert_eq(parts[1]["endpoints"], [Slingshot.BAND_START, Slingshot.BAND_END])
		for part: Dictionary in parts:
			assert_eq(part["scale"], Vector2.ONE * Slingshot.PART_SCALE)


func test_cinder_names_and_tier_two_mounts_distinguish_both_glove_slots() -> void:
	for family: StringName in LIVE:
		var id := V101CinderEquipmentContent.template_id(family)
		assert_eq(TierArt.weapon(id), TierArt.weapon(TierArt.weapon_id(family, 2)))
		assert_true(TierArt.wearable(id).is_empty())
		assert_true(ItemNames.of(id).begins_with("Cinderforged "))
	for slot: StringName in V101W2WearableContent.SLOTS:
		var id := V101CinderEquipmentContent.template_id(slot, true)
		assert_true(Wearables.matches(id, 2, slot))
		assert_true(TierArt.weapon(id).is_empty())
		assert_eq(ItemNames.of(id), V101CinderEquipmentContent.display_name(id))
	assert_eq(ItemNames.of("w2_cinder_t2_chest"), "Cinderforged Plate")
	assert_true(TierArt.wearable(&"w2_cinder_t2_unknown").is_empty())

func test_abbey_drop_names_use_real_tier_two_icons_and_mounts() -> void:
	for family: StringName in LIVE:
		var id := V101AbbeyEquipmentContent.template_id(family)
		assert_eq(TierArt.weapon(id), TierArt.weapon(TierArt.weapon_id(family, 2)))
		assert_true(TierArt.wearable(id).is_empty())
		assert_true(ItemNames.of(id).begins_with("Tideward "))
	for slot: StringName in V101W2WearableContent.SLOTS:
		var id := V101AbbeyEquipmentContent.template_id(slot, true)
		assert_true(Wearables.matches(id, 2, slot))
		assert_true(TierArt.weapon(id).is_empty())
		assert_eq(ItemNames.of(id), V101AbbeyEquipmentContent.display_name(id))
	assert_eq(ItemNames.of("w2_abbey_t2_helmet"), "Tideward Helm")
	assert_eq(ItemNames.of("w2_abbey_t2_necklace"), "Drowned Rosary")


func test_rust_names_and_existing_gear_mounts_select_actual_tier_not_just_family() -> void:
	for tier: int in [2,3]:
		for family: StringName in LIVE:
			var id := V101RustEquipmentContent.template_id(family,false,tier)
			var row := TierArt.weapon(id)
			assert_eq(row,TierArt.weapon(TierArt.weapon_id(family,tier)))
			assert_not_null(TierArt.icon(row))
			assert_true(TierArt.wearable(id).is_empty())
			assert_eq(ItemNames.of(id),V101RustEquipmentContent.display_name(id))
		for slot: StringName in V101W2WearableContent.SLOTS:
			var id := V101RustEquipmentContent.template_id(slot,true,tier)
			assert_true(Wearables.matches(id,tier,slot))
			assert_not_null(TierArt.icon(TierArt.wearable(id)))
			assert_true(TierArt.weapon(id).is_empty())
			assert_eq(ItemNames.of(id),V101RustEquipmentContent.display_name(id))
	assert_eq(ItemNames.of("w2_rust_t2_ring"),"Ironheart Ring")
	assert_eq(ItemNames.of("w2_rust_t3_ring"),"Forgeheart Ring")
	assert_true(TierArt.weapon(&"w2_rust_t3_unknown_bow").is_empty())


func test_rank_i_equipment_and_contact_atlas_follow_the_held_tier() -> void:
	var art := preload("res://game/presentation/fx/active_skill_art.gd").new()
	var rig := _rig({})
	for family: StringName in [&"saber", &"hammer", &"claws", &"knuckle_dusters", &"crossbow", &"bow", &"dual_blades", &"rod", &"spellbook", &"curved_sword"]:
		for tier: int in [2, 3, 2]:
			var id := TierArt.weapon_id(family, tier)
			_wear(rig, family, _weapon_row(id, family, tier))
			var expected: String = TierArt.EQUIPMENT_DIR + String(TierArt.weapon(id)["stem"]) + "_atlas.png"
			for left: bool in [false, true]:
				rig.body_renderer().set_facing_left(left)
				var shown := _shown(rig)
				assert_eq(shown.size(), 2 if family in [&"claws", &"knuckle_dusters", &"dual_blades"] else 1, "%s T%d" % [family, tier])
				for row: Array in shown:
					assert_eq(row[1], expected)
			art.weapon_tier = tier
			var hit := {"type": SimEvent.ATTACK_HIT, "actor_id": 1, "typed": true, "applied_damage": 1,
				"origin_family_id": family, "action_def_id": V101W2TrialWeaponDefinitions.active_id(family),
				"action_instance_id": 1, "delivery_kind": ActionDef.MELEE if family in [&"claws", &"dual_blades"] else ActionDef.INSTANT}
			if family == &"spellbook":
				hit["impact_index"] = 8
			if family == &"rod":
				hit["impact_index"] = 3
			if family == &"dual_blades":
				hit["impact_index"] = 5
			if family in [&"bow", &"crossbow"]:
				hit["delivery_kind"] = ActionDef.PROJECTILE
				hit["impact_index"] = 2 if family == &"crossbow" else 0
			var cue := art.cue_for(hit, art.Phase.CONTACT, 1)
			assert_not_null(cue, String(id))
			if cue != null:
				assert_same(cue.atlas, TierArt.effect_texture(family, tier))
			hit["action_def_id"] = V101W2TrialWeaponDefinitions.normal_id(family)
			assert_null(art.cue_for(hit, art.Phase.CONTACT, 1))
