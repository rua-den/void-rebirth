extends RefCounted
## Mire Matron: one continuous dark moss hump behind clearly separated sacs
## and a recognizable pale muzzle. Reuse the stock sac pulse and jaw joint.
const ORIGINAL := &"_matron_original_paint"
const PALETTE := {
	&"BackThigh": Color("344e4a"), &"BackCalf": Color("34544d"), &"BackFoot": Color("2c443f"),
	&"FrontThigh": Color("557c63"), &"FrontCalf": Color("63876b"), &"FrontFoot": Color("496953"),
	&"Torso": Color("476554"), &"Hump": Color("2d514a"), &"Belly": Color("a7a67a"),
	&"Fold0": Color("667b56"), &"Fold1": Color("667b56"), &"Fold2": Color("667b56"),
	&"Sac0": Color("b7c759"), &"Sac1": Color("c2c96b"), &"Sac2": Color("b9bd60"),
	&"Sac3": Color("9eae56"), &"Sac4": Color("aebc65"),
	&"Skull": Color("729278"), &"JawBone": Color("375f51"),
	&"Reed0": Color("93865e"), &"Reed1": Color("bead79"), &"Reed2": Color("b1a36c"),
	&"Reed3": Color("dac898"), &"Reed4": Color("ab9f70"),
	&"Tooth0": Color("e5ddbd"), &"Tooth1": Color("f5ebcb"), &"Tooth2": Color("f5ebcb"), &"Tooth3": Color("dedcbb"),
	&"Fang0": Color("ccb99c"), &"Fang1": Color("e9ddbc"), &"Fang2": Color("f7ebcc"), &"Fang3": Color("e9ddbc"),
}
const RIMS := {
	&"BackThigh": Color("8fa89680"), &"BackCalf": Color("8fa89680"), &"BackFoot": Color("8fa89680"),
	&"FrontThigh": Color("b4d0ac"), &"FrontCalf": Color("b4d0ac"), &"FrontFoot": Color("a8ba9b"),
	&"Torso": Color("a9c5a6"), &"Hump": Color("8cae98"), &"Belly": Color("d0ce9f"),
	&"Skull": Color("c0d9b0"), &"JawBone": Color("8eb6a0"),
}


static func set_enabled(rig: EnemyRig, enabled: bool) -> void:
	if rig == null or rig.enemy_id != &"mire_matron" or enabled == rig.has_meta(ORIGINAL):
		return
	if not enabled:
		var saved: Dictionary = rig.get_meta(ORIGINAL)
		for part: EnemyPart in saved:
			var paint: Array = saved[part]
			part.color = paint[0]
			part.rim = paint[1]
			part.shape = paint[2]
			part.points = paint[3]
			part.width = paint[4]
		rig.remove_meta(ORIGINAL)
		return

	var original := {}
	for part: EnemyPart in rig.parts():
		var key := String(part.name)
		var shine := key.begins_with("Sac") and key.ends_with("Shine")
		var embryo := key.begins_with("Sac") and key.ends_with("Embryo")
		if not PALETTE.has(part.name) and not shine and not embryo:
			continue
		original[part] = [part.color, part.rim, part.shape, part.points, part.width]
		if PALETTE.has(part.name):
			part.color = PALETTE[part.name]
		if RIMS.has(part.name):
			part.rim = RIMS[part.name]
		if shine:
			# Broad pale liquid plane follows each differently sized stock sac.
			var r := part.radius
			part.color = Color("ede4a6")
			part.shape = EnemyPart.Shape.POLY
			part.points = PackedVector2Array([
				Vector2(-0.8 * r, -0.2 * r), Vector2(0.0, -0.8 * r),
				Vector2(r, -0.4 * r), Vector2(0.4 * r, 0.2 * r), Vector2(-0.6 * r, 0.7 * r)])
		elif embryo:
			part.color = Color("75894f")
		match part.name:
			&"Fold0", &"Fold1", &"Fold2":
				part.width = 3.0
	rig.set_meta(ORIGINAL, original)
