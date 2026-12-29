extends RefCounted
## Quarry Colossus: near stone planes and an articulated chest fissure read
## as a coherent mass before the masked core glow. Do not touch the scaffold,
## guard arc, exposed timer, eye colours or any animated joint.
const ORIGINAL := &"_colossus_original_paint"
const PALETTE := {
	&"BackThigh": Color("514d48"), &"BackCalf": Color("5d5750"), &"BackFoot": Color("47433f"),
	&"FrontThigh": Color("8e8577"), &"FrontCalf": Color("a19784"), &"FrontFoot": Color("746d61"),
	&"Hips": Color("564f48"), &"Torso": Color("756c61"),
	&"BackArm": Color("554e46"), &"BackFore": Color("655b50"), &"BackFist": Color("796a5b"),
	&"BackSeam0": Color("453e38"), &"BackSeam1": Color("453e38"), &"BackSeam2": Color("453e38"),
	&"ChestBlock": Color("a79a81"), &"CrackA": Color("ffe0a1"), &"CrackB": Color("d6a25f"),
	&"Head": Color("b1a68f"), &"Brow": Color("55493c"), &"Jaw": Color("91826f"),
	&"ShoulderRock": Color("8d8170"), &"ShoulderShard": Color("c0b39b"),
	&"NearArm": Color("9b8a76"), &"NearFore": Color("a18f78"), &"NearFist": Color("baa88c"),
	&"NearSeam0": Color("685747"), &"NearSeam1": Color("685747"), &"NearSeam2": Color("685747"),
}
const RIMS := {
	&"BackThigh": Color("9e948380"), &"BackCalf": Color("9e948380"), &"BackFoot": Color("9e948380"),
	&"FrontThigh": Color("d2c3a6"), &"FrontCalf": Color("d2c3a6"), &"FrontFoot": Color("bcaf99"),
	&"Hips": Color("958674"), &"Torso": Color("bcaa8e"),
	&"BackArm": Color("a5998580"), &"BackFore": Color("a5998580"), &"BackFist": Color("b3a08a"),
	&"ChestBlock": Color("eadbc0"), &"Head": Color("eee0c7"), &"Jaw": Color("c7b799"),
	&"ShoulderRock": Color("d4c4a5"), &"ShoulderShard": Color("eee1c3"),
	&"NearArm": Color("d3c2a4"), &"NearFore": Color("e1caab"), &"NearFist": Color("ead7b5"),
}


static func set_enabled(rig: EnemyRig, enabled: bool) -> void:
	if rig == null or rig.enemy_id != &"quarry_colossus" or enabled == rig.has_meta(ORIGINAL):
		return
	if not enabled:
		var saved: Dictionary = rig.get_meta(ORIGINAL)
		for part: EnemyPart in saved:
			var paint: Array = saved[part]
			part.color = paint[0]
			part.rim = paint[1]
			part.points = paint[2]
			part.width = paint[3]
		rig.remove_meta(ORIGINAL)
		return

	var original := {}
	for part: EnemyPart in rig.parts():
		if not PALETTE.has(part.name):
			continue
		original[part] = [part.color, part.rim, part.points, part.width]
		part.color = PALETTE[part.name]
		if RIMS.has(part.name):
			part.rim = RIMS[part.name]
		match part.name:
			&"CrackA":
				# An inset angular vein, not a second glow or new phase state.
				part.points = PackedVector2Array([
					Vector2(-4, -78), Vector2(0, -70), Vector2(2, -62), Vector2(-9, -54),
					Vector2(-5, -47), Vector2(4, -38), Vector2(0, -26)])
				part.width = 4.3
			&"CrackB":
				part.points = PackedVector2Array([
					Vector2(2, -62), Vector2(15, -58), Vector2(18, -50), Vector2(24, -44)])
				part.width = 3.3
			&"NearSeam0", &"NearSeam1", &"NearSeam2":
				part.width = 3.3
	rig.set_meta(ORIGINAL, original)
