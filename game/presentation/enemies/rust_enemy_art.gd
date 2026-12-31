extends "res://game/presentation/enemies/enemy_attachment_art.gd"
## Industrial roles share the original joints, clips, lighting and feedback.
## Dark steel is structure; copper locates moving hardware; pale slots are vents.
const IDS := [&"charger",&"riveter",&"vent_keeper",&"turret",&"iron_bailiff",&"gearwright"]
const IRON := Color("34414b")
const COPPER := Color("b86a43")
const RIM := Color("e1ad79")
const SLOT := Color("a8d6cf")
const DARK := Color("202632")


static func dress(rig: EnemyRig, id: StringName) -> void:
	if id == &"turret":
		# A fixed three-footed mount, not a motionless grunt or an Abbey shrine.
		for old: Node in rig.get_children():
			if old is CanvasItem:
				(old as CanvasItem).hide()
		for old: Node in rig.find_children("*","EnemyPart",true,false):
			(old as EnemyPart).in_silhouette = false
		_poly(rig,[Vector2(-25,1),Vector2(-14,-17),Vector2(13,-17),Vector2(25,1),Vector2(13,0),Vector2(6,-8),Vector2(-7,-8),Vector2(-14,1)],IRON).name = "TurretChassis"
		_poly(rig,[Vector2(-6,-3),Vector2(-3,-22),Vector2(3,-22),Vector2(6,-3)],COPPER).name = "TurretStem"
		_bar(rig,Vector2(-14,-38),Vector2(29,17),IRON).name = "TurretHousing"
		_bar(rig,Vector2(4,-36),Vector2(33,7),COPPER).name = "TurretSleeve"
		_bar(rig,Vector2(30,-38),Vector2(8,11),RIM).name = "TurretCollar"
		_disc(rig,Vector2(-9,-31),7,COPPER).name = "TurretIndicatorRing"
		_disc(rig,Vector2(-9,-31),2.6,SLOT).name = "TurretIndicatorGlass"
		return
	var head := rig.find_child("Head",true,false) as Node2D
	var torso := rig.find_child("Torso",true,false) as Node2D
	for n: Node in rig.find_children("*","EnemyPart",true,false):
		var part := n as EnemyPart
		if part.shape == EnemyPart.Shape.EYE:
			part.color = SLOT
		elif not part.tone_exempt:
			part.color = part.color.lerp(IRON.lightened(part.color.v*0.30),0.75)
	match id:
		&"charger":
			_poly(head,[Vector2(-18,-8),Vector2(1,-22),Vector2(39,-5),Vector2(16,1),Vector2(-15,1)],COPPER).name = "ChargerLance"
			_disc(head,Vector2(4,-9),4,RIM).name = "ChargerCore"
			_piston(torso,Vector2(-18,3),0.8, "ChargerPiston")
		&"riveter":
			var arm := rig.find_child("FrontHand",true,false) as Node2D
			if arm == null: arm = torso
			_bar(arm,Vector2(0,-4),Vector2(28,8),COPPER).name = "RiveterCylinder"
			_disc(arm,Vector2(5,4),8,IRON).name = "RiveterCylinderHousing"
			_disc(arm,Vector2(5,4),3,RIM).name = "RiveterCylinderCore"
			_bar(head,Vector2(-14,-13),Vector2(27,6),RIM).name = "RiveterVisor"
		&"vent_keeper":
			_piston(torso,Vector2(-16,2),1.0, "VentPistonA")
			_piston(torso,Vector2(-30,5),0.8, "VentPistonB")
			_disc(torso,Vector2(-12,0),13,COPPER).name = "VentRing"
			_disc(torso,Vector2(-12,0),7,SLOT).name = "VentGlass"
		&"iron_bailiff":
			_poly(head,[Vector2(-21,-5),Vector2(-15,-22),Vector2(0,-28),Vector2(16,-21),Vector2(23,-6)],COPPER).name = "BailiffCrown"
			_bar(head,Vector2(-23,-10),Vector2(48,7),RIM).name = "BailiffVisor"
			_piston(torso,Vector2(-24,1),1.05, "BailiffPiston")
			_disc(torso,Vector2(17,-4),8,RIM).name = "BailiffCore"
		&"gearwright":
			var frame := rig.find_child("Scaffold",true,false) as Node2D
			if frame != null:
				frame.hide()
				for n: Node in frame.find_children("*","EnemyPart",true,false):
					(n as EnemyPart).in_silhouette = false
			for side: float in [-1.0,1.0]:
				_piston(torso,Vector2(side*36,-2),1.65, "GearPistonBack" if side < 0 else "GearPistonNear")
			_disc(torso,Vector2(0,-9),22,COPPER).name = "GearRing"
			_disc(torso,Vector2(0,-9),15,DARK).name = "GearPlate"
			for j: int in 3:
				_bar(torso,Vector2(-9,-16+j*6),Vector2(18,2.8),SLOT).name = "GearSlot%d" % j
			_poly(head,[Vector2(-24,-4),Vector2(-19,-21),Vector2(-7,-30),Vector2(6,-30),Vector2(21,-18),Vector2(24,-4)],COPPER).name = "GearCrown"
			_bar(head,Vector2(-28,-8),Vector2(56,7),RIM).name = "GearVisor"


static func _bar(joint: Node2D, at: Vector2, size: Vector2, tint: Color) -> EnemyPart:
	var p := _poly(joint,[Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)],tint)
	p.position = at
	return p


static func _piston(joint: Node2D, at: Vector2, unit: float, label: String = "") -> void:
	var p := _bar(joint,at+Vector2(-4,-29)*unit,Vector2(9,32),IRON)
	p.scale = Vector2.ONE*unit
	var cap := _bar(p,Vector2(-3,-6),Vector2(15,8),COPPER)
	var rim := _bar(p,Vector2(-1,8),Vector2(11,4),RIM)
	if not label.is_empty():
		p.name = label
		cap.name = label + "Cap"
		rim.name = label + "Rim"
