extends RefCounted
## Hollow Warden: the folded purple mantle recedes behind a cold plated
## shoulder/helm rhythm. Preserve the authored blade, crown, bone and enrage FX.
const ORIGINAL := &"_warden_original_paint"
const PALETTE := {
	&"BackThigh": Color("312943"), &"BackCalf": Color("3b304c"), &"BackFoot": Color("3b3449"),
	&"FrontThigh": Color("514662"), &"FrontCalf": Color("5f5171"), &"FrontFoot": Color("504761"),
	&"Torso": Color("49415f"), &"Cape": Color("58416f"),
	&"CapeFoldA": Color("2e2344"), &"CapeFoldB": Color("9276aa"),
	&"BackArm": Color("302940"), &"BackFore": Color("3e344f"), &"BackFist": Color("393149"),
	&"BackPauldron": Color("4b405d"), &"BackPauldronTrim": Color("7d719a"),
	&"NearArm": Color("564866"), &"NearFore": Color("6a597f"), &"NearFist": Color("7b6685"),
	&"FrontPauldron": Color("7a6489"), &"FrontPauldronTrim": Color("d2b5d7"),
	&"Neck": Color("373047"), &"Helm": Color("8e83a4"), &"Face": Color("222036"),
	&"Mouth": Color("d5cbbd"), &"CrownBand": Color("78658b"), &"Cavity": Color("252239"),
	&"Rib0": Color("c4b8ad"), &"Rib1": Color("b4a89f"), &"Rib2": Color("a79b97"), &"Rib3": Color("9b8e90"),
	&"Spine": Color("97899e"), &"Belt": Color("373047"), &"ThighPlate": Color("645474"),
}
const RIMS := {
	&"BackThigh": Color("9283b390"), &"BackCalf": Color("9283b390"), &"BackFoot": Color("9283b390"),
	&"BackArm": Color("9181b180"), &"BackFore": Color("9181b180"), &"BackFist": Color("9181b180"),
	&"FrontThigh": Color("c0abd4"), &"FrontCalf": Color("c0abd4"), &"FrontFoot": Color("a795c0"),
	&"NearArm": Color("b9a7cc"), &"NearFore": Color("c9b4d8"), &"NearFist": Color("d8c4dc"),
	&"Helm": Color("dbd3e7"), &"ThighPlate": Color("c1a9d0"),
}


static func set_enabled(rig: EnemyRig, enabled: bool) -> void:
	if rig == null or rig.enemy_id != &"hollow_warden" or enabled == rig.has_meta(ORIGINAL):
		return
	if not enabled:
		var saved: Dictionary = rig.get_meta(ORIGINAL)
		for part: EnemyPart in saved:
			var paint: Array = saved[part]
			part.color = paint[0]
			part.rim = paint[1]
			part.width = paint[2]
		rig.remove_meta(ORIGINAL)
		return

	var original := {}
	for part: EnemyPart in rig.parts():
		if not PALETTE.has(part.name):
			continue
		original[part] = [part.color, part.rim, part.width]
		part.color = PALETTE[part.name]
		if RIMS.has(part.name):
			part.rim = RIMS[part.name]
		match part.name:
			&"CapeFoldA", &"CapeFoldB":
				part.width = 3.4
			&"FrontPauldronTrim":
				part.width = 2.8
			&"BackPauldronTrim":
				part.width = 2.0
	rig.set_meta(ORIGINAL, original)
