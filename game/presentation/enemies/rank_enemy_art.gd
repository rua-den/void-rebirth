extends RefCounted
## Rank I reuses authored skeletons and clips. Attachments follow the animated
## joints and participate in the same light, hit, silhouette and death passes.
const BASE := {
	&"splitter": &"brute", &"splitter_child": &"swarmer", &"cinder_bomber": &"grunt",
	&"ash_caller": &"spitter", &"coal_warden": &"shieldbearer", &"ember_khan": &"quarry_colossus",
}


static func dress(rig: EnemyRig, id: StringName) -> void:
	if not BASE.has(id):
		return
	rig.enemy_id = id
	if id == &"ember_khan":
		var scaffold := rig.find_child("Scaffold", true, false) as Node2D
		scaffold.hide()
		for beam: Node in scaffold.find_children("*", "EnemyPart", true, false):
			(beam as EnemyPart).in_silhouette = false
	var head := rig.find_child("Head", true, false) as Node2D
	var torso := rig.find_child("Torso", true, false) as Node2D
	var heat := Color("ffb346")
	var iron := Color("512533")
	for part: Node in rig.find_children("*", "EnemyPart", true, false):
		var plate := part as EnemyPart
		if plate.shape == EnemyPart.Shape.EYE:
			plate.color = heat
		elif not plate.tone_exempt:
			plate.color = plate.color.lerp(iron.lightened(plate.color.v * 0.28), 0.80)
	match id:
		&"splitter", &"splitter_child":
			var k := 0.44 if id == &"splitter_child" else 1.0
			for side: float in [-1.0, 1.0]:
				var spur := _poly(torso, [Vector2(-6, -4), Vector2(-27, -29), Vector2(-21, -5), Vector2(-10, 3)], iron)
				spur.scale = Vector2(k * side, k)
				_disc(spur, Vector2(-15, -10), 3, heat)
		&"cinder_bomber":
			_disc(torso, Vector2(-11, -6), 12, Color("a83d24"))
			_disc(torso, Vector2(-11, -6), 7, heat)
			_poly(torso, [Vector2(-16, -16), Vector2(-21, -34), Vector2(-9, -20), Vector2(-10, -15)], heat)
		&"ash_caller":
			_poly(head, [Vector2(-16, -1), Vector2(-6, -26), Vector2(13, -6), Vector2(9, 3)], iron)
			for i: int in 3:
				_disc(head, Vector2(-12 + i * 9, -23 - 6 * (i % 2)), 3, heat)
		&"coal_warden", &"ember_khan":
			var k := 1.6 if id == &"ember_khan" else 0.92
			var crown := _poly(head, [Vector2(-13, -5), Vector2(-20, -28), Vector2(-6, -16),
				Vector2(0, -34), Vector2(6, -16), Vector2(20, -28), Vector2(13, -5)], Color("cc6230"))
			crown.scale = Vector2.ONE * k
			_disc(crown, Vector2(0, -14), 5, heat)
			for side: float in [-1.0, 1.0]:
				var fin := _poly(torso, [Vector2(8, 1), Vector2(15, -12), Vector2(37, -18), Vector2(27, 3)], iron)
				fin.scale = Vector2(k * side, k)
				_disc(fin, Vector2(23, -7), 4, heat)


static func _poly(joint: Node2D, vertices: PackedVector2Array, tint: Color) -> EnemyPart:
	var part := EnemyPart.new()
	part.shape = EnemyPart.Shape.POLY
	part.points = vertices
	part.color = tint
	joint.add_child(part)
	return part


static func _disc(joint: Node2D, at: Vector2, radius: float, tint: Color) -> void:
	var part := EnemyPart.new()
	part.shape = EnemyPart.Shape.DISC
	part.position = at
	part.radius = radius
	part.color = tint
	joint.add_child(part)
