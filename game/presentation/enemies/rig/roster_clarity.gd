extends RefCounted
## Paint the dressed rig in place. The same joints, clips, light, flash and phase
## blend drive both looks. A family skeleton alone never selects a design.
const ORIGINAL := &"_roster_original_paint"
enum Layer { FAR, BODY, NEAR, TRIM, SIGNAL }
const PALETTES := {
	# Furnace: split iron, luminous spore, ember pot, cowl, crown and molten seams.
	&"splitter": [Color("422332"), Color("743648"), Color("ad5349"), Color("db8957"), Color("ffda79")],
	&"splitter_child": [Color("542037"), Color("9f3940"), Color("e07549"), Color("ffae59"), Color("fff1a4")],
	&"cinder_bomber": [Color("3c202b"), Color("682f38"), Color("9e5150"), Color("df5729"), Color("ffe18b")],
	&"ash_caller": [Color("3c2737"), Color("67404c"), Color("a17070"), Color("ce6741"), Color("ffcd69")],
	&"coal_warden": [Color("302331"), Color("59313b"), Color("87515a"), Color("de6a37"), Color("ffd471")],
	&"ember_khan": [Color("482433"), Color("703537"), Color("b3593b"), Color("f88e36"), Color("ffe493")],
	# Abbey: jade stone, sea glass and polished bell metal.
	&"totem": [Color("14263e"), Color("195b66"), Color("3da697"), Color("e4bd70"), Color("b0ffea")],
	&"bell_ringer": [Color("132c39"), Color("24535a"), Color("478587"), Color("e5af5e"), Color("ffefaf")],
	&"undertow": [Color("142d47"), Color("19596b"), Color("409598"), Color("6cd8c7"), Color("b4ffed")],
	&"drowned_prior": [Color("122339"), Color("1e4b61"), Color("448083"), Color("dfb05f"), Color("ffedac")],
	&"abbess_of_tides": [Color("16223f"), Color("205065"), Color("48a09e"), Color("f2d18a"), Color("baffed")],
	# Foundry: recess, cast steel, moving steel, copper and slot light.
	&"charger": [Color("1d2431"), Color("384959"), Color("78828c"), Color("d77b42"), Color("ffcf90")],
	&"riveter": [Color("222837"), Color("425565"), Color("738f96"), Color("eb8846"), Color("ffe39c")],
	&"vent_keeper": [Color("1d2936"), Color("35505d"), Color("688e97"), Color("cf7140"), Color("a2ffee")],
	&"turret": [Color("202935"), Color("46596a"), Color("8798a7"), Color("e28348"), Color("b8ffea")],
	&"iron_bailiff": [Color("222737"), Color("3c495a"), Color("798899"), Color("be603c"), Color("ffd08e")],
	&"gearwright": [Color("1d2131"), Color("34475c"), Color("788798"), Color("e2854d"), Color("bcfff2")],
	# Canopy: bark, rosewood and ivory.
	&"caster": [Color("342032"), Color("633d50"), Color("97666c"), Color("d5a581"), Color("fff1ba")],
	&"briar_hart": [Color("402339"), Color("663349"), Color("a35060"), Color("d98168"), Color("ffddac")],
	&"weeping_stag": [Color("352033"), Color("593446"), Color("8a5c69"), Color("dca383"), Color("fff0cd")],
	# Void: violet crystal, lilac facets and two distinct portal intensities.
	&"phaser": [Color("281939"), Color("4e326b"), Color("8562ad"), Color("b086e7"), Color("e8daff")],
	&"rift_keeper": [Color("211b38"), Color("48345e"), Color("7b5a9a"), Color("af83de"), Color("eed5ff")],
	&"lesson_rift": [Color("29203d"), Color("493471"), Color("8564b7"), Color("b48cea"), Color("e6cfff")],
	&"herald_of_the_void": [Color("211830"), Color("46255e"), Color("8150a1"), Color("c082e4"), Color("fff0ff")],
	&"encounter_rift": [Color("231133"), Color("592874"), Color("a04cce"), Color("d68aff"), Color("fff2ff")],
}


static func supports(id: StringName) -> bool:
	return PALETTES.has(id)


static func set_enabled(rig: EnemyRig, id: StringName, enabled: bool) -> void:
	if rig == null or rig.enemy_id != id or not supports(id) or enabled == rig.has_meta(ORIGINAL):
		return
	if not enabled:
		var saved: Dictionary = rig.get_meta(ORIGINAL)
		for part: EnemyPart in saved:
			var paint: Array = saved[part]
			part.color = paint[0]
			part.rim = paint[1]
			if paint.size() == 3:
				part.points = paint[2]
		rig.remove_meta(ORIGINAL)
		return

	var palette: Array = PALETTES[id]
	var original := {}
	for part: EnemyPart in rig.parts():
		if not part.in_silhouette or part.tone_exempt or part.enrage_only:
			continue
		var attachment := part.owner == null
		var layer := _attachment_layer(part) if attachment else _body_layer(part.name)
		if layer < 0:
			continue
		original[part] = [part.color, part.rim]
		var pigment: Color = palette[layer]
		part.color = Color(pigment, part.color.a)
		if part.rim.a > 0:
			part.rim = Color(pigment.lightened(0.56), 0.5 if layer == Layer.FAR else 0.95)
		if attachment and part.shape == EnemyPart.Shape.POLY:
			var contour := _contour(id, part)
			if not contour.is_empty():
				original[part].append(part.points)
				part.points = contour
	rig.set_meta(ORIGINAL, original)


static func _body_layer(joint: StringName) -> int:
	match joint:
		&"BackThigh", &"BackCalf", &"BackFoot", &"BackArm", &"BackFore", &"BackFist", \
		&"BackPauldron", &"BackClaw", &"BackWing", &"Neck", &"Slit", &"Mouth", &"Cavity", &"Belt":
			return Layer.FAR
		&"Torso", &"ChestPlate", &"ChestBlock", &"Hips", &"Slab", &"Cape", &"Hump", \
		&"BackSpikeA", &"BackSpikeB", &"Tail1", &"Tail2", &"Tabard", &"Handle", &"Haft":
			return Layer.BODY
		&"FrontThigh", &"FrontCalf", &"FrontFoot", &"FrontArm", &"FrontFore", &"FrontWing", \
		&"NearArm", &"NearFore", &"NearFist", &"NearPauldron", &"ShieldArm", &"Pauldron", \
		&"Head", &"Helm", &"Skull", &"Snout", &"Belly", &"NeckSeg", &"Face", &"ShoulderRock":
			return Layer.NEAR
		&"Brow", &"Crest", &"Gland", &"Frill", &"Blade", &"MaulHead", &"BandA", &"BandB", \
		&"NearKnuckle0", &"NearKnuckle1", &"NearKnuckle2", &"NearSpikeA", &"NearSpikeB", \
		&"ShoulderShard", &"FrontPauldron", &"CapeFoldB", &"CrownBand", &"JawBone", &"WingBone":
			return Layer.TRIM
		&"ChestSeam", &"Edge", &"Boss", &"Stinger", &"Fangs", &"FrontClaw", &"FrontPauldronTrim", \
		&"CrackA", &"CrackB", &"NearSeam0", &"NearSeam1", &"NearSeam2", &"GlandSpotA", &"GlandSpotB":
			return Layer.SIGNAL
	return -1


## RankArt builds unnamed pieces after scene instantiation. Read the authored
## material instead of relying on generated node names or sibling indices.
static func _attachment_layer(part: EnemyPart) -> int:
	match part.color:
		Color("182b40"), Color("202632"):
			return Layer.FAR
		Color("34414b"):
			return Layer.BODY
		Color("1b464f"), Color("512533"):
			return Layer.NEAR
		Color("c9ad78"), Color("b79964"), Color("cc6230"), Color("a83d24"), Color("b86a43"), Color("6bbabe"):
			return Layer.TRIM
		Color("8966c0"), Color("93f6df"), Color("ffb346"), Color("e0ce9c"), Color("e1ad79"), \
		Color("a8d6cf"), Color("ede0bf"):
			return Layer.SIGNAL
	if part.color.is_equal_approx(Color("c5a4ee")):
		return Layer.TRIM if part.points.size() == 8 else Layer.SIGNAL
	# Stepped values on the phaser and herald shards recede along the spine.
	if part.color.v < 0.65:
		return Layer.BODY
	return Layer.NEAR if part.color.v < 0.8 else Layer.TRIM


## Cut the signature plate in the original joint's local space. Each key is
## the first authored vertex of a specific attachment (or the bar's mount).
## Mirrored pieces use the same contour through their existing joint scales.
static func _contour(id: StringName, part: EnemyPart) -> PackedVector2Array:
	var start := part.points[0]
	match id:
		&"splitter":
			if start == Vector2(-6, -4):
				return PackedVector2Array([Vector2(-6,-4), Vector2(-15,-24), Vector2(-17,-17),
					Vector2(-27,-29), Vector2(-24,-11), Vector2(-19,-3), Vector2(-10,3)])
		&"splitter_child":
			if start == Vector2(-6, -4):
				return PackedVector2Array([Vector2(-6,-4), Vector2(-12,-19), Vector2(-27,-29),
					Vector2(-24,-9), Vector2(-17,1), Vector2(-10,3)])
		&"cinder_bomber":
			if start == Vector2(-16,-16):
				return PackedVector2Array([Vector2(-16,-16), Vector2(-21,-25), Vector2(-16,-23),
					Vector2(-19,-34), Vector2(-9,-24), Vector2(-8,-15)])
		&"ash_caller":
			if start == Vector2(-16,-1):
				return PackedVector2Array([Vector2(-16,-1), Vector2(-13,-18), Vector2(-6,-26),
					Vector2(-1,-17), Vector2(6,-19), Vector2(13,-6), Vector2(9,3)])
		&"coal_warden", &"ember_khan":
			if start == Vector2(-13,-5):
				var step := 8 if id == &"coal_warden" else 4
				return PackedVector2Array([Vector2(-13,-5), Vector2(-20,-28), Vector2(-step,-16),
					Vector2(0,-34), Vector2(step,-16), Vector2(20,-28), Vector2(13,-5), Vector2(0,-1)])
		&"totem":
			if start == Vector2(-11,-6):
				return PackedVector2Array([Vector2(-11,-6), Vector2(-7,-25), Vector2(-11,-38),
					Vector2(0,-54), Vector2(11,-38), Vector2(7,-25), Vector2(11,-6)])
		&"bell_ringer", &"drowned_prior", &"abbess_of_tides":
			if start == Vector2(-5,-13):
				return PackedVector2Array([Vector2(-5,-13), Vector2(5,-13), Vector2(10,-6), Vector2(10,2),
					Vector2(16,7), Vector2(16,11), Vector2(0,8), Vector2(-16,11), Vector2(-16,7),
					Vector2(-10,2), Vector2(-10,-6)])
		&"undertow":
			if start == Vector2(-22,-9):
				return PackedVector2Array([Vector2(-22,-9), Vector2(-40,-26), Vector2(-22,-20),
					Vector2(-22,-25), Vector2(-2,-13), Vector2(10,-6)])
		&"charger":
			if start == Vector2(-18,-8):
				return PackedVector2Array([Vector2(-18,-8), Vector2(-13,-18), Vector2(1,-22),
					Vector2(39,-5), Vector2(21,-5), Vector2(16,1), Vector2(-15,1)])
		&"riveter":
			if part.position == Vector2(0,-4):
				return PackedVector2Array([Vector2.ZERO, Vector2(20,0), Vector2(28,3),
					Vector2(28,5), Vector2(20,8), Vector2(0,8)])
		&"vent_keeper":
			if part.position == Vector2(-3,-6):
				return PackedVector2Array([Vector2(0,3), Vector2(3,0), Vector2(12,0),
					Vector2(15,3), Vector2(15,8), Vector2(0,8)])
		&"turret":
			if part.position == Vector2(-14,-38):
				return PackedVector2Array([Vector2(0,5), Vector2(5,0), Vector2(29,0),
					Vector2(29,12), Vector2(22,17), Vector2(0,17)])
		&"iron_bailiff":
			if start == Vector2(-21,-5):
				return PackedVector2Array([Vector2(-21,-5), Vector2(-15,-22), Vector2(-6,-21),
					Vector2(0,-28), Vector2(6,-21), Vector2(16,-21), Vector2(23,-6)])
		&"gearwright":
			if start == Vector2(-24,-4):
				return PackedVector2Array([Vector2(-24,-4), Vector2(-19,-21), Vector2(-12,-21),
					Vector2(-7,-30), Vector2(6,-30), Vector2(11,-21), Vector2(21,-18), Vector2(24,-4)])
		&"caster", &"herald_of_the_void":
			if start == Vector2(3,-19):
				return PackedVector2Array([Vector2(3,-19), Vector2(15,-10), Vector2(12,-3),
					Vector2(15,9), Vector2(3,2), Vector2(8,-7), Vector2(3,-12)])
		&"briar_hart", &"weeping_stag":
			if start == Vector2(2,-5):
				return PackedVector2Array([Vector2(2,-5), Vector2(13,-17), Vector2(9,-30),
					Vector2(18,-22), Vector2(26,-28), Vector2(33,-47), Vector2(34,-29),
					Vector2(45,-37), Vector2(42,-21), Vector2(32,-20), Vector2(26,-12),
					Vector2(20,-12), Vector2(9,0)])
		&"phaser":
			if start.is_equal_approx(Vector2(-10.68,-0.88)):
				return PackedVector2Array([Vector2(-11,-1), Vector2(-14,-12),
					Vector2(-5,-26), Vector2(-6,-16), Vector2(-2,-14)])
		&"rift_keeper", &"lesson_rift", &"encounter_rift":
			if start == Vector2(15,0):
				var spur := 16 if id == &"lesson_rift" else 11
				return PackedVector2Array([Vector2(15,0), Vector2(23,-21), Vector2(19,-31),
					Vector2(21,-43), Vector2(5,-60), Vector2(9,-45), Vector2(15,-39),
					Vector2(spur,-28), Vector2(16,-22), Vector2(9,0)])
	return PackedVector2Array()
