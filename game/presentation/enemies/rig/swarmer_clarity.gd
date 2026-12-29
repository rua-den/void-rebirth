extends RefCounted
## Alternate paint on the existing Swarmer joints. No added canvas items,
## textures, transforms or animation tracks. Store originals on this rig only.
const ORIGINAL := &"_swarmer_original_paint"
const PALETTE := {
	&"BackWing": Color("4d2768"), &"FrontWing": Color("a147b5"),
	&"WingBone": Color("ffcaea"), &"Torso": Color("69349a"),
	&"Head": Color("a053ce"), &"Belly": Color("f2b2ed"),
	&"EarBack": Color("74309a"), &"EarFront": Color("dc83f5"),
	&"Snout": Color("c16bca"), &"Jaw": Color("421d56"),
	&"Fangs": Color("fff5d9"), &"Tail1": Color("9c58c4"),
	&"Tail2": Color("c582e2"), &"Stinger": Color("ffdd99"),
	&"FrontArm": Color("af68e0"), &"FrontFore": Color("c28ae7"),
	&"FrontClaw": Color("fff1c8"), &"FrontThigh": Color("ae60d8"),
	&"FrontCalf": Color("c885e2"), &"FrontFoot": Color("fff0d9"),
}


static func set_enabled(rig: EnemyRig, enabled: bool) -> void:
	if rig == null or rig.enemy_id != &"swarmer" or enabled == rig.has_meta(ORIGINAL):
		return
	if not enabled:
		var saved: Dictionary = rig.get_meta(ORIGINAL)
		for part: EnemyPart in saved:
			var initial: Array = saved[part]
			part.color = initial[0]
			part.points = initial[1]
			part.width = initial[2]
			part.radius = initial[3]
		rig.remove_meta(ORIGINAL)
		return

	var original := {}
	for part: EnemyPart in rig.parts():
		if not PALETTE.has(part.name) and part.name != &"Eye":
			continue
		original[part] = [part.color, part.points, part.width, part.radius]
		if PALETTE.has(part.name):
			part.color = PALETTE[part.name]
		match part.name:
			&"FrontWing":
				# Three swept vanes, with the outer point at the stock reach.
				part.points = PackedVector2Array([
					Vector2(0, 0), Vector2(-9, -8), Vector2(-22, -11),
					Vector2(-38, -11), Vector2(-30, -5), Vector2(-36, 1),
					Vector2(-23, -1), Vector2(-26, 7), Vector2(-15, 3), Vector2(-8, 6)])
			&"WingBone":
				# One continuous highlight follows the leading edge into a spar.
				part.points = PackedVector2Array([
					Vector2(-34, -10), Vector2(-21, -9), Vector2(-11, -6),
					Vector2(-2, 0), Vector2(-13, -3), Vector2(-23, 4)])
				part.width = 2.1
			&"Eye":
				part.radius = 6.3
			&"Fangs":
				part.points = PackedVector2Array([
					Vector2(8, 3), Vector2(10, 9), Vector2(12, 5),
					Vector2(14, 8), Vector2(16, 3)])
			&"Stinger":
				part.points = PackedVector2Array([
					Vector2(0, -1), Vector2(-4, 2), Vector2(-1, 3),
					Vector2(1, 9), Vector2(4, 1)])
	rig.set_meta(ORIGINAL, original)
