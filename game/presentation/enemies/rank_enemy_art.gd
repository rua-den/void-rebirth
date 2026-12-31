extends "res://game/presentation/enemies/enemy_attachment_art.gd"
const FrontierArt := preload("res://game/presentation/enemies/frontier_enemy_art.gd")
const RustArt := preload("res://game/presentation/enemies/rust_enemy_art.gd")
## Rank I reuses authored skeletons and clips. Attachments follow the animated
## joints and participate in the same light, hit, silhouette and death passes.
const BASE := {
	&"charger": &"brute", &"riveter": &"grunt", &"vent_keeper": &"spitter",
	&"turret": &"grunt", &"iron_bailiff": &"shieldbearer", &"gearwright": &"quarry_colossus",
	&"splitter": &"brute", &"splitter_child": &"swarmer", &"cinder_bomber": &"grunt",
	&"totem": &"grunt", &"bell_ringer": &"grunt", &"undertow": &"spitter",
	&"drowned_prior": &"shieldbearer", &"abbess_of_tides": &"hollow_warden",
	&"ash_caller": &"spitter", &"coal_warden": &"shieldbearer", &"ember_khan": &"quarry_colossus",
}


static func base_id(id: StringName) -> StringName:
	return FrontierArt.BASE.get(id, BASE.get(id, id))


static func dress(rig: EnemyRig, id: StringName) -> void:
	if id in FrontierArt.BASE:
		rig.enemy_id = id
		FrontierArt.dress(rig, id)
		return
	if not BASE.has(id):
		return
	rig.enemy_id = id
	if id in RustArt.IDS:
		RustArt.dress(rig,id)
		return
	if id in [&"totem", &"bell_ringer", &"undertow", &"drowned_prior", &"abbess_of_tides"]:
		_abbey(rig, id)
		return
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
				var core := _disc(spur, Vector2(-15, -10), 3, heat)
				spur.name = "BackSplitterSpur" if side < 0 else "FrontSplitterSpur"
				core.name = String(spur.name) + "Core"
		&"cinder_bomber":
			var vessel := _disc(torso, Vector2(-11, -6), 12, Color("a83d24"))
			var core := _disc(torso, Vector2(-11, -6), 7, heat)
			var flue := _poly(torso,
				[Vector2(-16, -16), Vector2(-21, -34), Vector2(-9, -20), Vector2(-10, -15)], heat)
			vessel.name = "CinderVessel"
			core.name = "CinderVesselCore"
			flue.name = "CinderFlue"
		&"ash_caller":
			var cowl := _poly(head, [Vector2(-16, -1), Vector2(-6, -26), Vector2(13, -6), Vector2(9, 3)], iron)
			cowl.name = "AshCowl"
			for i: int in 3:
				var vent := _disc(head, Vector2(-12 + i * 9, -23 - 6 * (i % 2)), 3, heat)
				vent.name = "AshVent%d" % i
		&"coal_warden", &"ember_khan":
			var k := 1.6 if id == &"ember_khan" else 0.92
			var prefix := "Khan" if id == &"ember_khan" else "Coal"
			var crown := _poly(head, [Vector2(-13, -5), Vector2(-20, -28), Vector2(-6, -16),
				Vector2(0, -34), Vector2(6, -16), Vector2(20, -28), Vector2(13, -5)], Color("cc6230"))
			crown.scale = Vector2.ONE * k
			var crown_core := _disc(crown, Vector2(0, -14), 5, heat)
			crown.name = prefix + "Crown"
			crown_core.name = prefix + "CrownCore"
			for side: float in [-1.0, 1.0]:
				var fin := _poly(torso, [Vector2(8, 1), Vector2(15, -12), Vector2(37, -18), Vector2(27, 3)], iron)
				fin.scale = Vector2(k * side, k)
				var fin_core := _disc(fin, Vector2(23, -7), 4, heat)
				fin.name = prefix + ("BackFin" if side < 0 else "NearFin")
				fin_core.name = String(fin.name) + "Core"


## Abbey members reuse the stock articulated rigs except the stationary shrine, which
## reuses the grunt's hit/death lifetime with its old body hidden. No imported actor pack.
static func _abbey(rig: EnemyRig, id: StringName) -> void:
	var sea := Color("1b464f")
	var slate := Color("182b40")
	var edge := Color("6bbabe")
	var gold := Color("c9ad78")
	if id == &"totem":
		for body: Node in rig.get_children():
			if body is CanvasItem:
				(body as CanvasItem).hide()
		for original: Node in rig.find_children("*", "EnemyPart", true, false):
			(original as EnemyPart).in_silhouette = false
		var plinth := _poly(rig, [Vector2(-18,1),Vector2(-13,-8),Vector2(14,-8),Vector2(19,1)], slate)
		plinth.name = "TotemPlinth"
		var monolith := _poly(rig, [Vector2(-11,-6),Vector2(-10,-38),Vector2(0,-54),Vector2(10,-38),Vector2(11,-6)], sea)
		monolith.name = "TotemMonolith"
		for side: float in [-1.0,1.0]:
			var prong := _poly(rig,[Vector2(4,-29),Vector2(14,-51),Vector2(17,-47),Vector2(11,-21)],gold)
			prong.name = "TotemProngLeft" if side < 0 else "TotemProngRight"
			prong.scale.x = side
		var ward := _disc(rig,Vector2(0,-40),6,Color("93f6df"))
		ward.name = "TotemWard"
		var inlay := _poly(rig,[Vector2(-6,-16),Vector2(0,-25),Vector2(6,-16),Vector2(0,-20)],edge)
		inlay.name = "TotemInlay"
		return
	var head := rig.find_child("Head",true,false) as Node2D
	var torso := rig.find_child("Torso",true,false) as Node2D
	for n: Node in rig.find_children("*","EnemyPart",true,false):
		var part := n as EnemyPart
		if part.shape == EnemyPart.Shape.EYE:
			part.color = Color("acffed")
		elif not part.tone_exempt:
			part.color = part.color.lerp(sea.lightened(part.color.v*0.39),0.80)
	match id:
		&"bell_ringer":
			var arm := rig.find_child("FrontHand",true,false) as Node2D
			_bell(arm if arm != null else torso, Vector2(8,3), 0.83, "BellRinger")
			var hood := _poly(head,[Vector2(-12,-4),Vector2(-10,-21),Vector2(11,-12),Vector2(12,-4)],slate)
			hood.name = "BellRingerHood"
		&"undertow":
			var crest := _poly(head,[Vector2(-22,-9),Vector2(-40,-26),Vector2(-20,-20),Vector2(-2,-13),Vector2(10,-6)],edge)
			crest.name = "UndertowCrest"
			var tail := _poly(torso,[Vector2(-21,2),Vector2(-46,10),Vector2(-30,-2),Vector2(-48,-8),Vector2(-12,-11)],sea)
			tail.name = "UndertowTail"
		&"drowned_prior":
			var mitre := _poly(head,[Vector2(-16,-4),Vector2(-13,-24),Vector2(0,-37),Vector2(13,-23),Vector2(14,-4)],gold)
			mitre.name = "DrownedPriorMitre"
			var inset := _poly(head,[Vector2(-10,-8),Vector2(0,-30),Vector2(9,-8)],slate)
			inset.name = "DrownedPriorMitreInset"
			_bell(torso, Vector2(26,0), 1.05, "DrownedPrior")
		&"abbess_of_tides":
			for side: float in [-1.0,1.0]:
				var placement := "Back" if side < 0.0 else "Front"
				var veil := _poly(head,[Vector2(-9,-11),Vector2(-23,-20),Vector2(-36,-15),Vector2(-41,28),Vector2(-33,49),Vector2(-24,19),Vector2(-19,27),Vector2(-17,-2)],sea)
				veil.scale.x = side
				veil.name = "Abbess" + placement + "Veil"
				var branch := _poly(head,[Vector2(-14,-9),Vector2(-25,-31),Vector2(-23,-44),Vector2(-17,-32),Vector2(-6,-21)],gold)
				branch.scale.x = side
				branch.name = "Abbess" + placement + "Branch"
			var crown := _poly(head,[Vector2(-12,-11),Vector2(0,-47),Vector2(12,-11)],slate)
			crown.name = "AbbessCrown"
			var stone := _disc(head,Vector2(0,-23),5,edge)
			stone.name = "AbbessCrownStone"
			var mantle := _poly(torso,[Vector2(-13,-38),Vector2(9,-41),Vector2(18,32),Vector2(0,22),Vector2(-14,35)],slate)
			mantle.name = "AbbessMantle"
			_bell(torso, Vector2(5, -4), 0.62, "Abbess")


static func _bell(parent: Node2D, location: Vector2, unit: float, name_prefix: String = "") -> void:
	var body := _poly(parent,[Vector2(-5,-13),Vector2(5,-13),Vector2(9,-7),Vector2(10,2),Vector2(16,8),Vector2(16,11),Vector2(-16,11),Vector2(-16,8),Vector2(-10,2),Vector2(-9,-7)],Color("b79964"))
	body.position = location
	body.scale = Vector2.ONE * unit
	var clapper := _disc(body,Vector2(0,12),3.7,Color("e0ce9c"))
	if not name_prefix.is_empty():
		body.name = name_prefix + "Bell"
		clapper.name = name_prefix + "Clapper"
