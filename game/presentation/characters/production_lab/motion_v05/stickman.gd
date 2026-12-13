extends Node2D
## Actual articulated Skeleton2D plus procedural rounded segments.
## Body and equipment share the solved pose; no generated body images.
const Motion = preload("res://game/presentation/characters/production_lab/motion_v05/motion.gd")
const NEAR := Color("17171c")
const FAR := Color("47474f")
var _skeleton: Skeleton2D
var _bones: Dictionary = {}
var _slots: Dictionary = {}
var _joints: Dictionary = {}
var _pose: Dictionary = {}
var _weapon: Node2D
var _left := false
var _debug := false
var _armed := false

func _ready() -> void:
    _skeleton = Skeleton2D.new()
    _skeleton.name = "Skeleton"
    add_child(_skeleton)
    var pelvis := _bone(_skeleton, "pelvis", 12.0)
    var torso := _bone(pelvis, "torso", Motion.TORSO)
    var head := _bone(torso, "head", Motion.NECK_HEAD)
    _joints["hip"] = pelvis
    _joints["neck"] = head
    _joints["head"] = _marker(head, "head_center", Vector2(Motion.NECK_HEAD, 0.0))
    for s: String in ["r", "l"]:
        var upper := _bone(torso, "upper_arm_"+s, Motion.UPPER_ARM)
        var lower := _bone(upper, "forearm_"+s, Motion.FOREARM)
        var hand := _bone(lower, "hand_"+s, 10.0)
        var thigh := _bone(pelvis, "thigh_"+s, Motion.LEG)
        var shin := _bone(thigh, "shin_"+s, Motion.LEG)
        var foot := _bone(shin, "foot_"+s, 18.0)
        _joints[s+"_shoulder"] = upper
        _joints[s+"_elbow"] = lower
        _joints[s+"_wrist"] = hand
        _joints[s+"_knee"] = shin
        _joints[s+"_ankle"] = foot
        _slot("shoulder_"+s, upper, Vector2.ZERO)
    _slot("main_hand", _bones["hand_r"], Vector2.ZERO)
    _slot("off_hand", _bones["hand_l"], Vector2.ZERO)
    _slot("head_slot", head, Vector2(Motion.NECK_HEAD + Motion.HEAD_RADIUS, 0.0))
    _slot("back_slot", torso, Vector2(46.0, 0.0))
    _slot("vfx_body", torso, Vector2(40.0, 0.0))
    _slot("vfx_feet", self, Vector2.ZERO)
    _weapon = Node2D.new()
    _weapon.name = "WeaponForeground"
    _weapon.z_index = 5
    var grip: Marker2D = _slots["main_hand"]
    grip.add_child(_weapon)
    _build_sword()
    sample_run(0.0, false)
    for bone: Bone2D in _bones.values():
        bone.rest = bone.transform

func _bone(parent: Node2D, id: String, length: float) -> Bone2D:
    var bone := Bone2D.new()
    bone.name = id
    bone.set_autocalculate_length_and_angle(false)
    bone.set_length(length)
    bone.set_bone_angle(0.0)
    parent.add_child(bone)
    bone.rest = bone.transform
    _bones[id] = bone
    return bone

func _marker(parent: Node2D, id: String, pos: Vector2) -> Marker2D:
    var marker := Marker2D.new()
    marker.name = id
    marker.position = pos
    parent.add_child(marker)
    return marker

func _slot(id: String, parent: Node2D, pos: Vector2) -> void:
    _slots[id] = _marker(parent, id, pos)

func _polygon(points: Array[Vector2], color: Color) -> void:
    var poly := Polygon2D.new()
    poly.polygon = PackedVector2Array(points)
    poly.color = color
    _weapon.add_child(poly)

func _build_sword() -> void:
    # +X is blade axis. Origin is center of the HANDLE, not the guard.
    # Guard/blade draw above the body; small dark hand cap covers the grip.
    _polygon([Vector2(-15,-5),Vector2(18,-5),Vector2(18,5),Vector2(-15,5)],Color("403447"))
    _polygon([Vector2(12,-14),Vector2(19,-14),Vector2(23,0),Vector2(19,14),Vector2(12,14)],Color("7246a5"))
    _polygon([Vector2(19,-9),Vector2(102,-9),Vector2(124,0),Vector2(102,9),Vector2(19,9)],Color("a88ad0"))
    _polygon([Vector2(22,-2),Vector2(118,0),Vector2(22,4)],Color("f0e4ff"))
    _polygon([Vector2(-6,-5),Vector2(7,-5),Vector2(7,5),Vector2(-6,5)],NEAR)

func _aim(id: String, start: Vector2, end: Vector2) -> void:
    var bone: Bone2D = _bones[id]
    var parent := bone.get_parent() as Node2D
    var a := parent.to_local(_skeleton.to_global(start))
    var b := parent.to_local(_skeleton.to_global(end))
    bone.position = a
    bone.rotation = (b-a).angle()

func _apply(p: Dictionary, armed: bool) -> void:
    _pose = p
    _armed = armed
    var hip: Vector2 = p["hip"]
    var neck: Vector2 = p["neck"]
    var head: Vector2 = p["head"]
    var shoulder: Vector2 = p["shoulder"]
    var pelvis: Bone2D = _bones["pelvis"]
    pelvis.position = hip
    pelvis.rotation = 0.0
    _aim("torso", hip, neck)
    _aim("head", neck, head)
    for s: String in ["r","l"]:
        var elbow: Vector2 = p[s+"_elbow"]
        var wrist: Vector2 = p[s+"_wrist"]
        var knee: Vector2 = p[s+"_knee"]
        var ankle: Vector2 = p[s+"_ankle"]
        var toe: Vector2 = p[s+"_toe"]
        var hand_dir: Vector2 = p["sword"] if s == "r" and armed else (wrist-elbow).normalized()
        _aim("upper_arm_"+s, shoulder, elbow)
        _aim("forearm_"+s, elbow, wrist)
        _aim("hand_"+s, wrist, wrist+hand_dir*10.0)
        _aim("thigh_"+s, hip, knee)
        _aim("shin_"+s, knee, ankle)
        _aim("foot_"+s, ankle, toe)
    _weapon.visible = armed
    queue_redraw()

func sample_run(t: float, armed: bool = false) -> void:
    _apply(Motion.solve(Motion.run(t, armed)), armed)

func sample_sequence(t: float) -> void:
    _apply(Motion.solve(Motion.sequence(t)), true)

func set_facing_left(value: bool) -> void:
    _left = value
    _skeleton.scale = Vector2(-1.0 if value else 1.0, 1.0)
    queue_redraw()

func set_debug(value: bool) -> void:
    _debug = value
    queue_redraw()

func get_pose_data() -> Dictionary:
    return _pose.duplicate()

func get_joint(id: String) -> Vector2:
    var joint: Node2D = _joints[id]
    return to_local(joint.global_position)

func get_slot(id: String) -> Vector2:
    var marker: Marker2D = _slots[id]
    return to_local(marker.global_position)

func get_slot_count() -> int:
    return _slots.size()

func get_bone_count() -> int:
    return _bones.size()

func is_armed() -> bool:
    return _weapon.visible

func get_weapon_tip() -> Vector2:
    return to_local(_weapon.to_global(Vector2(124.0, 0.0)))

func _capsule(a: Vector2, b: Vector2, width: float, color: Color) -> void:
    draw_line(a,b,color,width,true)
    draw_circle(a,width*0.5,color,true,-1.0,true)
    draw_circle(b,width*0.5,color,true,-1.0,true)

func _leg_draw(s: String, color: Color) -> void:
    _capsule(_pose["hip"],_pose[s+"_knee"],18.0,color)
    _capsule(_pose[s+"_knee"],_pose[s+"_ankle"],16.0,color)
    _capsule(_pose[s+"_heel"],_pose[s+"_toe"],Motion.FOOT_RADIUS*2.0,color)

func _arm_draw(s: String, color: Color) -> void:
    _capsule(_pose["shoulder"],_pose[s+"_elbow"],15.0,color)
    _capsule(_pose[s+"_elbow"],_pose[s+"_wrist"],14.0,color)
    draw_circle(_pose[s+"_wrist"],9.0,color,true,-1.0,true)

func _draw() -> void:
    if _pose.is_empty():
        return
    draw_set_transform(Vector2.ZERO,0.0,Vector2(-1.0 if _left else 1.0,1.0))
    _leg_draw("l",FAR)
    _arm_draw("l",FAR)
    _capsule(_pose["hip"],_pose["neck"],21.0,NEAR)
    _capsule(_pose["neck"],_pose["head"],15.0,NEAR)
    _leg_draw("r",NEAR)
    _arm_draw("r",NEAR)
    draw_circle(_pose["head"],Motion.HEAD_RADIUS,NEAR,true,-1.0,true)
    if _debug:
        var debug := Color("45b2cf")
        for id: String in ["hip","neck","head","shoulder","r_elbow","l_elbow","r_wrist","l_wrist","r_knee","l_knee","r_ankle","l_ankle"]:
            draw_circle(_pose[id],4.0,debug,false,1.5,true)
    draw_set_transform(Vector2.ZERO)
