extends GutTest
## Owner-approved Tier II/III looks (and the Tier I Bow): every registered row, the live rig,
## the Pack icons and the fail-closed fallbacks. Fixture rows only; no item or drop exists.

const TierArt = preload("res://game/presentation/characters/gear/v101_tier_art.gd")
const LiveRig = preload("res://game/presentation/characters/live/live_player_rig.gd")
const Wearables = preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")
const Looks = preload("res://game/presentation/characters/gear/v101_w2_weapon_visuals.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")
const ItemNames = preload("res://game/presentation/ui/shared/item_names.gd")
const PackPopup = preload("res://game/presentation/screens/inventory/pack_popup.gd")

const LIVE: Array[StringName] = [&"sword", &"slingshot", &"wand", &"gloves", &"dagger"]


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
	for family: StringName in V101ItemTemplate.FAMILY_CLASSES:
		if family in LIVE:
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
