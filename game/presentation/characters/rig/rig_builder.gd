class_name RigBuilder
extends RefCounted
## Builds the editable node hierarchy of a rig (named joints, anchors, glyph nodes) for one class.
## Only the scene baker (tools/visual/bake_rig_scene.gd) uses this; the game instances the saved
## .tscn files. Z-order follows the art bible (see RigSpec.Z_*).

var _class_id: StringName = &"warrior"
var _pelvis: Node2D
var _torso: Node2D


func build(p_class_id: StringName) -> PlayerRig:
	_class_id = p_class_id
	var root := PlayerRig.new()
	root.name = "MageRig" if p_class_id == &"mage" else "WarriorRig"
	root.class_id = p_class_id
	_pelvis = _node(root, "Pelvis", Vector2(0.0, -RigSpec.STAND_HIP_H))
	_node(_pelvis, "HipAnchor", Vector2.ZERO)
	_build_leg("Back", RigSpec.Z_BACK_LEG)
	_torso = _node(_pelvis, "Torso", Vector2.ZERO)
	_glyph(_torso, RigTorsoGlyph.new(), "TorsoLink", RigSpec.Z_TORSO)
	_node(_torso, "BodyAnchor", Vector2(0.0, -9.0))
	var trinket_anchor: Node2D = _node(_torso, "TrinketAnchor", Vector2.ZERO)
	var mantle: Node2D = _glyph(_torso, RigCapeGlyph.new(), "Mantle", RigSpec.Z_CAPE)
	mantle.position = Vector2(-3.2, RigSpec.SHOULDER_Y + 0.5)
	_armor(_torso, "BodyGear", &"body", RigSpec.Z_GEAR)
	_glyph(trinket_anchor, RigTrinketGlyph.new(), "TrinketGear", RigSpec.Z_GEAR)
	_build_arm("Back", RigSpec.Z_BACK_ARM, -RigSpec.SHOULDER_DEPTH)
	_build_leg("Front", RigSpec.Z_FRONT_LEG)
	var neck: Node2D = _node(_torso, "NeckAnchor", Vector2(0.0, -RigSpec.TORSO))
	var head_anchor: Node2D = _node(neck, "HeadAnchor", RigSpec.HEAD_OFFSET)
	_glyph(head_anchor, RigHeadGlyph.new(), "Head", RigSpec.Z_HEAD)
	_glyph(head_anchor, RigHelmetGlyph.new(), "HelmetGear", RigSpec.Z_HELMET)
	_build_arm("Front", RigSpec.Z_FRONT_ARM, RigSpec.SHOULDER_DEPTH)
	var hand: Node2D = root.find_child("FrontHand", true, false)
	var weapon_anchor: Node2D = _node(hand, "WeaponAnchor", Vector2.ZERO)
	_glyph(weapon_anchor, RigWeaponGlyph.new(), "WeaponGear", RigSpec.Z_WEAPON)
	_glyph(root, RigFxGlyph.new(), "Fx", RigSpec.Z_FX)
	return root


func _node(parent: Node, node_name: String, at: Vector2) -> Node2D:
	var node := Node2D.new()
	node.name = node_name
	node.position = at
	parent.add_child(node)
	return node


func _glyph(parent: Node, glyph: RigGlyph, node_name: String, z: int) -> RigGlyph:
	glyph.name = node_name
	glyph.class_id = _class_id
	glyph.z_index = z
	parent.add_child(glyph)
	return glyph


func _link(parent: Node, link_name: String, length: float, w0: float, w1: float, z: int, far_side: bool) -> void:
	var glyph := RigLimbGlyph.new()
	glyph.length = length
	glyph.w_start = w0
	glyph.w_end = w1
	glyph.far_side = far_side
	_glyph(parent, glyph, link_name, z)


func _armor(parent: Node, node_name: String, part: StringName, z: int) -> void:
	var glyph := RigArmorGlyph.new()
	glyph.part = part
	_glyph(parent, glyph, node_name, z)


func _build_leg(s: String, z: int) -> void:
	var far: bool = s == "Back"
	var thigh: Node2D = _node(_pelvis, s + "Thigh", Vector2.ZERO)
	_link(thigh, s + "ThighLink", RigSpec.THIGH, 7.0, 5.8, z, far)
	var knee: Node2D = _node(thigh, s + "KneeAnchor", Vector2(0.0, RigSpec.THIGH))
	var calf: Node2D = _node(knee, s + "Calf", Vector2.ZERO)
	_link(calf, s + "CalfLink", RigSpec.SHIN, 5.8, 4.6, z, far)
	_armor(calf, s + "LegGear", &"leg", z)
	var ankle: Node2D = _node(calf, s + "AnkleAnchor", Vector2(0.0, RigSpec.SHIN))
	var foot := RigFootGlyph.new()
	foot.far_side = far
	_glyph(ankle, foot, s + "Foot", z)


func _build_arm(s: String, z: int, depth: float) -> void:
	var far: bool = s == "Back"
	var shoulder: Node2D = _node(_torso, s + "ShoulderAnchor", Vector2(depth, RigSpec.SHOULDER_Y))
	var upper: Node2D = _node(shoulder, s + "UpperArm", Vector2.ZERO)
	_link(upper, s + "UpperArmLink", RigSpec.UPPER_ARM, 5.4, 4.6, z, far)
	_armor(upper, s + "ShoulderGear", &"shoulder", z)
	var elbow: Node2D = _node(upper, s + "ElbowAnchor", Vector2(0.0, RigSpec.UPPER_ARM))
	var fore: Node2D = _node(elbow, s + "Forearm", Vector2.ZERO)
	_link(fore, s + "ForearmLink", RigSpec.FOREARM, 4.6, 4.0, z, far)
	_armor(fore, s + "ArmGear", &"arm", z)
	_node(fore, s + "Hand", Vector2(0.0, RigSpec.FOREARM))
