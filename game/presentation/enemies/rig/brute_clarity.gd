extends RefCounted
## Cold plums recede; the hammered shoulder, brass fist and amber eye lead the
## charge. All paint rides the stock joints. No new shapes are drawn per part.
const ORIGINAL := &"_brute_original_paint"
const PALETTE := {
	&"Torso": Color("533d5a"), &"ChestPlate": Color("826170"), &"ChestSeam": Color("ecc198"),
	&"Belt": Color("362d41"), &"Neck": Color("714f62"), &"Head": Color("a8757f"),
	&"Brow": Color("4e3743"), &"Jaw": Color("805563"), &"Horn1": Color("bca5a3"),
	&"Horn2": Color("efcfab"), &"Tusk1": Color("ffe0af"), &"Tusk2": Color("d2ae94"),
	&"NearArm": Color("946977"), &"NearFore": Color("b78a85"), &"NearFist": Color("ac754e"),
	&"NearPauldron": Color("af8e91"), &"NearSpikeA": Color("cca988"), &"NearSpikeB": Color("ffe0a2"),
	&"NearKnuckle0": Color("cc9769"), &"NearKnuckle1": Color("f6ca8d"), &"NearKnuckle2": Color("ddb281"),
	&"BackArm": Color("4b3d52"), &"BackFore": Color("605064"), &"BackFist": Color("634a46"),
	&"BackPauldron": Color("6b5868"), &"BackKnuckle0": Color("9c7770"),
	&"BackKnuckle1": Color("aa8780"), &"BackKnuckle2": Color("8f6b64"),
	&"FrontThigh": Color("846572"), &"FrontCalf": Color("9d7985"), &"FrontFoot": Color("674f5e"),
	&"BackThigh": Color("463745"), &"BackCalf": Color("5e4958"), &"BackFoot": Color("413341"),
}

static func set_enabled(rig: EnemyRig, enabled: bool) -> void:
	if rig == null or rig.enemy_id != &"brute" or enabled == rig.has_meta(ORIGINAL):
		return
	if not enabled:
		var saved: Dictionary = rig.get_meta(ORIGINAL)
		for part: EnemyPart in saved:
			var paint: Array = saved[part]
			part.color = paint[0]
			part.shape = paint[1]
			part.points = paint[2]
			part.width = paint[3]
			part.radius = paint[4]
		rig.remove_meta(ORIGINAL)
		return

	var original := {}
	for part: EnemyPart in rig.parts():
		if not PALETTE.has(part.name) and part.name != &"Eye":
			continue
		original[part] = [part.color, part.shape, part.points, part.width, part.radius]
		if PALETTE.has(part.name):
			part.color = PALETTE[part.name]
		match part.name:
			&"NearFist", &"BackFist":
				# Flat striking face, clipped corners and tight wrist above it.
				part.shape = EnemyPart.Shape.POLY
				part.points = PackedVector2Array([
					Vector2(-8,-12), Vector2(4,-14), Vector2(11,-9), Vector2(14,-3),
					Vector2(13,7), Vector2(8,12), Vector2(-8,12), Vector2(-14,6), Vector2(-13,-5)])
			&"NearPauldron":
				# Lapped spaulder, hanging slightly lower on the outer shoulder.
				part.shape = EnemyPart.Shape.POLY
				part.points = PackedVector2Array([
					Vector2(-12,-4), Vector2(-6,-11), Vector2(4,-12), Vector2(11,-7),
					Vector2(12,2), Vector2(7,9), Vector2(-1,7), Vector2(-8,12), Vector2(-12,6)])
			&"ChestPlate":
				part.points = PackedVector2Array([
					Vector2(-17,-32), Vector2(-8,-43), Vector2(3,-39), Vector2(12,-45),
					Vector2(25,-35), Vector2(23,-18), Vector2(13,-16), Vector2(6,-6),
					Vector2(-9,-13), Vector2(-10,-20), Vector2(-15,-20)])
			&"ChestSeam":
				part.points = PackedVector2Array([
					Vector2(-10,-33), Vector2(3,-26), Vector2(17,-34),
					Vector2(8,-24), Vector2(5,-15)])
				part.width = 2.7
			&"Eye":
				part.radius = 4.4
	rig.set_meta(ORIGINAL, original)
