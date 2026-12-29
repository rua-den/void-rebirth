extends RefCounted
## Make the swollen rear tank and aimed muzzle legible as two different masses.
## Paint and existing small overlays ride the original joints and pulse tracks.
## Neither the emission glow nor the eye's kind accent is changed.
const ORIGINAL := &"_spitter_original_paint"
const PALETTE := {
	&"BackThigh": Color("1c3e46"), &"BackCalf": Color("284951"), &"BackFoot": Color("24404a"),
	&"FrontThigh": Color("456f72"), &"FrontCalf": Color("51817c"), &"FrontFoot": Color("395b5d"),
	&"Torso": Color("3a6466"), &"Belly": Color("84a19a"),
	&"Gland": Color("a8b945"), &"GlandSpotA": Color("e4dc85"),
	&"GlandSpotB": Color("708934"), &"GlandSpotC": Color("5c793a"),
	&"Quill0": Color("314e50"), &"Quill1": Color("3b6061"), &"Quill2": Color("477173"),
	&"NeckSeg": Color("446f6b"), &"Head": Color("70958e"),
	&"Frill": Color("637f52"), &"Snout": Color("508d83"), &"Mouth": Color("dceea0"),
	&"FrontArm": Color("45696a"), &"FrontFore": Color("477e75"),
}
const RIMS := {
	&"BackThigh": Color("66848680"), &"BackCalf": Color("66848680"), &"BackFoot": Color("66848680"),
	&"FrontThigh": Color("a1bfb2"), &"FrontCalf": Color("a1bfb2"), &"FrontFoot": Color("70968b"),
	&"Torso": Color("89a69e"), &"Belly": Color("bcd4ae"), &"Gland": Color("e9e4a3"),
	&"Quill0": Color("789d94"), &"Quill1": Color("89a79a"), &"Quill2": Color("a6bfa7"),
	&"NeckSeg": Color("8ca99b"), &"Head": Color("a9cfbb"), &"Frill": Color("a9bb82"),
	&"Snout": Color("b6d5b2"), &"FrontArm": Color("8aa59a"), &"FrontFore": Color("8eaea1"),
}


static func set_enabled(rig: EnemyRig, enabled: bool) -> void:
	if rig == null or rig.enemy_id != &"spitter" or enabled == rig.has_meta(ORIGINAL):
		return
	if not enabled:
		var saved: Dictionary = rig.get_meta(ORIGINAL)
		for part: EnemyPart in saved:
			var paint: Array = saved[part]
			part.color = paint[0]
			part.rim = paint[1]
			part.shape = paint[2]
			part.points = paint[3]
		rig.remove_meta(ORIGINAL)
		return

	var original := {}
	for part: EnemyPart in rig.parts():
		if not PALETTE.has(part.name):
			continue
		original[part] = [part.color, part.rim, part.shape, part.points]
		part.color = PALETTE[part.name]
		if RIMS.has(part.name):
			part.rim = RIMS[part.name]
		match part.name:
			&"GlandSpotA":
				# Pale upper sac plane, not a second eye or a new emitter.
				part.shape = EnemyPart.Shape.POLY
				part.points = PackedVector2Array([
					Vector2(-4, -2), Vector2(0, -5), Vector2(6, -3),
					Vector2(2, 0), Vector2(-2, 4)])
			&"GlandSpotB":
				# Two dark pockets taper with the sac rather than competing
				# with the forward-facing mouth during the charge pulse.
				part.shape = EnemyPart.Shape.POLY
				part.points = PackedVector2Array([
					Vector2(-2, -4), Vector2(3, -1), Vector2(2, 4), Vector2(-3, 2)])
			&"GlandSpotC":
				part.shape = EnemyPart.Shape.POLY
				part.points = PackedVector2Array([
					Vector2(-3, -1), Vector2(0, -3), Vector2(3, -1), Vector2(1, 3)])
	rig.set_meta(ORIGINAL, original)
