extends RefCounted
## The broad shield is the forward read; the maul is the darker rear weight.
## Bevels/heraldic bands reuse the existing shield-local paint children.
## Preserve every mount, animation, outline perimeter and guard telegraph.
const ORIGINAL := &"_shieldbearer_original_paint"
const PALETTE := {
	&"BackThigh": Color("303b50"), &"BackCalf": Color("38465a"), &"BackFoot": Color("283344"),
	&"FrontThigh": Color("576f83"), &"FrontCalf": Color("647d91"), &"FrontFoot": Color("435b70"),
	&"Torso": Color("53677d"), &"Tabard": Color("423343"),
	&"BackArm": Color("374459"), &"BackFore": Color("425267"),
	&"Haft": Color("75594e"), &"MaulHead": Color("48566a"), &"Pauldron": Color("6b8399"),
	&"Head": Color("8da6b7"), &"Slit": Color("19283a"), &"Crest": Color("b78b50"),
	&"ShieldArm": Color("627d91"), &"Slab": Color("324c62"), &"Face": Color("82adbf"),
	&"Edge": Color("e5bf80"), &"BandA": Color("bc975c"), &"BandB": Color("ae8956"),
	&"Boss": Color("f1cf87"),
}
const RIMS := {
	&"BackThigh": Color("70869990"), &"BackCalf": Color("70869990"), &"BackFoot": Color("70869990"),
	&"FrontThigh": Color("aec8d4"), &"FrontCalf": Color("aec8d4"), &"FrontFoot": Color("a1bacb"),
	&"Torso": Color("a0bfd0"), &"BackArm": Color("7891a4a0"), &"BackFore": Color("7891a4a0"),
	&"Haft": Color("bd9275"), &"MaulHead": Color("899eac"), &"Pauldron": Color("b5d0dc"),
	&"Head": Color("dce9e9"), &"Crest": Color("f0d29e"), &"ShieldArm": Color("b2cbd7"),
	&"Slab": Color("a7c6d9"), &"Boss": Color("fff0b5"),
}


static func set_enabled(rig: EnemyRig, enabled: bool) -> void:
	if rig == null or rig.enemy_id != &"shieldbearer" or enabled == rig.has_meta(ORIGINAL):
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
		if not PALETTE.has(part.name):
			continue
		original[part] = [part.color, part.rim, part.shape, part.points, part.width]
		part.color = PALETTE[part.name]
		if RIMS.has(part.name):
			part.rim = RIMS[part.name]
		match part.name:
			&"Face":
				# The inset steel plane follows the original outer slab, with
				# two cut-ins at the dark frame instead of a second silhouette.
				part.points = PackedVector2Array([
					Vector2(-3, -29), Vector2(4, -32), Vector2(12, -28),
					Vector2(12, -15), Vector2(10, -11), Vector2(13, 17),
					Vector2(5, 28), Vector2(-3, 20), Vector2(-1, 8), Vector2(-3, -2)])
			&"BandA":
				part.points = PackedVector2Array([Vector2(-6, -16), Vector2(5, -10), Vector2(15, -13)])
				part.width = 3.4
			&"BandB":
				part.points = PackedVector2Array([Vector2(-6, 8), Vector2(5, 3), Vector2(15, 11)])
				part.width = 3.4
			&"Boss":
				# A compact angular rivet in the same interior mount. It is
				# not an eye, projectile, new effect or an exposed-state cue.
				part.shape = EnemyPart.Shape.POLY
				part.points = PackedVector2Array([
					Vector2(0, -6), Vector2(5, -3), Vector2(5, 2),
					Vector2(0, 6), Vector2(-5, 2), Vector2(-5, -3)])
	rig.set_meta(ORIGINAL, original)
