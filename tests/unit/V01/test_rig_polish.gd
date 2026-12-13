extends GutTest
## Rig polish round 2: the dead weapon settles on the floor, far limbs stay visible on stone,
## the bone charm is not hidden behind the leg and the tier-3 halo is calmer.

const Support = preload("res://tests/unit/V01/rig_support.gd")


func _tip_y(rig: PlayerRig) -> float:
	return rig.rig_local(rig.anchor(&"WeaponAnchor"), rig._weapon.tip_offset()).y


func test_dead_weapon_never_sinks_through_the_floor_and_comes_to_rest() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var rig: PlayerRig = Support.make(class_id)
		add_child_autofree(rig)
		rig._dead = true
		var lowest: float = -INF
		var t: float = 0.45
		while t <= RigPoseSolver.DEATH_DURATION + 0.001:
			rig._death_t = t
			rig._apply_pose(rig._compose_values())
			lowest = maxf(lowest, _tip_y(rig))
			t += 0.025
		assert_lt(lowest, 1.0, "%s weapon tip stays above the floor while collapsing" % class_id)
		rig._death_t = RigPoseSolver.DEATH_DURATION
		rig._apply_pose(rig._compose_values())
		assert_between(_tip_y(rig), -1.5, 0.5, "%s weapon rests with its tip on the floor" % class_id)


func test_dead_weapon_lies_flat_and_is_stable_over_the_hold() -> void:
	var rig: PlayerRig = Support.make(&"warrior")
	add_child_autofree(rig)
	rig._dead = true
	rig._death_t = RigPoseSolver.DEATH_DURATION
	rig._apply_pose(rig._compose_values())
	var hilt: Vector2 = rig.rig_local(rig.anchor(&"WeaponAnchor"))
	var tip: Vector2 = rig.rig_local(rig.anchor(&"WeaponAnchor"), rig._weapon.tip_offset())
	assert_lt(absf(tip.y - hilt.y), 2.0, "blade is horizontal")
	rig._death_t = RigPoseSolver.DEATH_DURATION + 3.0
	rig._apply_pose(rig._compose_values())
	assert_almost_eq(rig.rig_local(rig.anchor(&"WeaponAnchor"), rig._weapon.tip_offset()).y, tip.y, 0.001, "no drift while held")


func _luminance(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


func test_far_limbs_are_distinguishable_from_the_stone_floor() -> void:
	var floor_tone: float = _luminance(VoidTokens.STONE_FLOOR)
	assert_gt(_luminance(RigGlyph.LIMB_FAR) - floor_tone, 0.04, "far fill is lighter than the floor")
	assert_gt(_luminance(RigGlyph.LIMB_FAR_RIM) - floor_tone, 0.3, "rim light stands out from the floor")
	assert_gt(_luminance(RigGlyph.LIMB_FAR), _luminance(RigGlyph.LIMB), "far limb is not darker than the near one")


func test_far_leg_node_uses_the_far_tone() -> void:
	var rig: PlayerRig = Support.make(&"warrior")
	add_child_autofree(rig)
	var back_calf: RigLimbGlyph = rig.find_child("BackCalfLink", true, false) as RigLimbGlyph
	assert_not_null(back_calf)
	assert_true(back_calf.far_side, "back calf link is a far-side limb")


func test_trinket_draws_above_the_front_leg() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var rig: PlayerRig = Support.make(class_id)
		add_child_autofree(rig)
		var trinket: Node2D = rig.find_child("TrinketGear", true, false) as Node2D
		assert_not_null(trinket)
		assert_gt(trinket.z_index, RigSpec.Z_FRONT_LEG, "%s charm is not hidden behind the leg" % class_id)
		assert_lt(trinket.z_index, RigSpec.Z_FRONT_ARM)


func test_tier3_staff_halo_is_calmer_than_tier2() -> void:
	var weak := RigWeaponGlyph.new()
	weak.class_id = &"mage"
	weak.look = GearDisplay.describe(&"warden_edge")
	assert_eq(weak.look.tier, 3)
	assert_lt(weak.halo_scale(), 0.7)
	weak.look = GearDisplay.describe(&"iron_falchion")
	assert_almost_eq(weak.halo_scale(), 1.0, 0.001)
	weak.free()
