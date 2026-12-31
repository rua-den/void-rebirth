extends "res://game/presentation/enemies/enemy_attachment_art.gd"
## Distinct frontier silhouettes attached to the existing animated rigs.

const BASE := {
	&"caster": &"spitter",
	&"briar_hart": &"mire_matron",
	&"weeping_stag": &"hollow_warden",
	&"phaser": &"grunt",
	&"rift_keeper": &"shieldbearer",
	&"herald_of_the_void": &"quarry_colossus",
	&"encounter_rift": &"grunt",
	&"lesson_rift": &"grunt",
}


static func dress(rig: EnemyRig, id: StringName) -> void:
	var head := rig.find_child("Head", true, false) as Node2D
	var torso := rig.find_child("Torso", true, false) as Node2D
	var canopy := id in [&"caster", &"briar_hart", &"weeping_stag"]
	var outline := Color("4b3040") if canopy else Color("332242")
	var light := Color("ede0bf") if canopy else Color("c5a4ee")
	for node: Node in rig.find_children("*", "EnemyPart", true, false):
		var part := node as EnemyPart
		if id in [&"encounter_rift", &"lesson_rift"]:
			part.hide()
			part.in_silhouette = false
		elif part.shape == EnemyPart.Shape.EYE:
			part.color = light
		elif not part.tone_exempt:
			part.color = part.color.lerp(outline.lightened(part.color.v * 0.4), 0.8)
	match id:
		&"caster":
			_rune(head, Vector2(7, -23), 0.9, light, "Caster")
		&"briar_hart", &"weeping_stag":
			_crown(head, id == &"weeping_stag", light)
		&"phaser":
			for i in 3:
				_poly(torso, _shard(Vector2(-7 - i * 7, -10 - i * 3), 16.0 - i), light.darkened(i * 0.21)).name = "PhaserShard%d" % i
		&"rift_keeper":
			_arch(head, Vector2(0, -19), 0.72, light, "RiftKeeper")
		&"herald_of_the_void":
			var scaffold := rig.find_child("Scaffold", true, false) as Node2D
			scaffold.hide()
			for beam in scaffold.find_children("*", "EnemyPart", true, false):
				(beam as EnemyPart).in_silhouette = false
			for i in 4:
				var at := Vector2(-46 + i * 20, -35 - 12 * (i % 2))
				_poly(torso, _shard(at, 42.0 - i * 4), light.darkened(i * 0.13)).name = "HeraldShard%d" % i
			_rune(head, Vector2(3, -22), 1.2, light, "Herald")
		&"encounter_rift", &"lesson_rift":
			var prefix := "EncounterRift" if id == &"encounter_rift" else "LessonRift"
			_arch(rig, Vector2(0, -1), 1.48 if id == &"encounter_rift" else 1.15, light, prefix)
			_poly(rig, _shard(Vector2(0, -40), 21.0), Color("8966c0")).name = prefix + "Shard"


static func _shard(at: Vector2, reach: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(-reach * 0.23, reach * 0.57),
		at + Vector2(-reach * 0.42, -reach * 0.12), at + Vector2(reach * 0.13, -reach),
		at + Vector2(reach * 0.34, -reach * 0.26)])


static func _rune(joint: Node2D, at: Vector2, size: float, tint: Color, prefix: String) -> void:
	var glyph := Node2D.new()
	glyph.name = prefix + "Rune"
	glyph.position = at
	glyph.scale = Vector2.ONE * size
	joint.add_child(glyph)
	for side: float in [-1.0, 1.0]:
		var half := _poly(glyph, PackedVector2Array([Vector2(3, -19), Vector2(15, -7),
			Vector2(15, 9), Vector2(3, 2), Vector2(9, -7), Vector2(3, -12)]), tint)
		half.scale.x = side
		half.name = prefix + ("RuneLeft" if side < 0 else "RuneRight")


static func _crown(joint: Node2D, boss: bool, tint: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var horn := _poly(joint, PackedVector2Array([Vector2(2, -5), Vector2(13, -17),
			Vector2(9, -30), Vector2(17, -22), Vector2(26, -28), Vector2(33, -47),
			Vector2(35, -29), Vector2(45, -37), Vector2(42, -21), Vector2(20, -12),
			Vector2(9, 0)]), tint)
		horn.scale = Vector2(side * (1.18 if boss else 0.73), 1.16 if boss else 0.64)
		var prefix := "WeepingStag" if boss else "BriarHart"
		horn.name = prefix + ("HornLeft" if side < 0 else "HornRight")


static func _arch(joint: Node2D, at: Vector2, size: float, tint: Color, prefix: String) -> void:
	var arch := Node2D.new()
	arch.name = prefix + "Arch"
	arch.position = at
	arch.scale = Vector2.ONE * size
	joint.add_child(arch)
	for side: float in [-1.0, 1.0]:
		var pillar := _poly(arch, PackedVector2Array([Vector2(15, 0), Vector2(23, -21), Vector2(21, -43),
			Vector2(5, -60), Vector2(9, -45), Vector2(15, -39), Vector2(16, -22), Vector2(9, 0)]), tint)
		pillar.scale.x = side
		pillar.name = prefix + ("PillarLeft" if side < 0 else "PillarRight")
