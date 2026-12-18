extends "res://game/presentation/characters/runtime/rig/original_rig.gd"
## Equipment-only extension of the reviewed rig. Legacy 8 slots / 15 bones
## unchanged. New mounts follow existing bone transforms.
const BODY_PRIMARY := Color("17171c")
const BODY_DEPTH := Color("29292f")
# V0.9.4 owner-authorized silhouette candidate. Shared by production
# equipment, live arena/menu/HUD, and weapon/gauntlet audition rigs.
# Drawing only: never scale the Skeleton2D, solved pose or mount transforms.
const BODY_WIDTH_SCALE: float = 1.075
var _mounts: Dictionary = {}
var _armor_parts: Array[Node2D] = []
var _shield: Node2D
var _bow: Node2D
var _string: Line2D
var _gloves: Array[Node2D] = []
var _loadout := "none"
var _armor := false
var _hidden := false

func _ready() -> void:
    super._ready()
    _mounts = _slots.duplicate()
    _mount("chest","torso",Vector2(43,0))
    _mount("waist","pelvis",Vector2.ZERO)
    _mount("helmet_center","head",Vector2(41,0))
    for s: String in ["r","l"]:
        _mount("forearm_"+s,"forearm_"+s,Vector2(32,0))
        _mount("leg_"+s,"thigh_"+s,Vector2(36,0))
        _mount("boot_"+s,"foot_"+s,Vector2.ZERO)
    _shield = _part("Shield","off_hand")
    _poly(_shield,[Vector2(-23,-34),Vector2(18,-34),Vector2(29,-12),Vector2(21,23),Vector2(0,39),Vector2(-22,23),Vector2(-29,-12)],Color("39394b"))
    _poly(_shield,[Vector2(-18,-29),Vector2(14,-29),Vector2(22,-11),Vector2(16,19),Vector2(0,32),Vector2(-17,19),Vector2(-22,-11)],Color("786aa0"))
    _poly(_shield,[Vector2(0,-24),Vector2(12,0),Vector2(0,24),Vector2(-12,0)],Color("d1b4ff"))
    _bow = _part("Bow","off_hand")
    _line(_bow,[Vector2(-24,-61),Vector2(-3,-47),Vector2(10,-25),Vector2(0,0),Vector2(10,25),Vector2(-3,47),Vector2(-24,61)],8.0,Color("695135"))
    _line(_bow,[Vector2(-24,-61),Vector2(-3,-47),Vector2(10,-25),Vector2(0,0),Vector2(10,25),Vector2(-3,47),Vector2(-24,61)],3.0,Color("d6ad72"))
    _poly(_bow,[Vector2(-6,-12),Vector2(6,-12),Vector2(6,12),Vector2(-6,12)],Color("45404a"))
    # Dark, slightly thicker string reads at native 0.32x. No nock shift.
    _string = _line(_bow,[Vector2(-24,-61),Vector2(-24,0),Vector2(-24,61)],3.5,Color("594b36"))
    for slot: String in ["main_hand","off_hand"]:
        var glove := _part("Gauntlet",slot)
        _poly(glove,[Vector2(-18,-9),Vector2(5,-13),Vector2(13,-7),Vector2(13,7),Vector2(5,13),Vector2(-18,9)],Color("584777"))
        _poly(glove,[Vector2(-2,-10),Vector2(8,-8),Vector2(8,8),Vector2(-2,10)],Color("d1b4ff"))
        _gloves.append(glove)
    # Optional armor fit proxies, not final art. Long axis follows its bone.
    _armor_poly("Chestplate","chest",[Vector2(-30,-15),Vector2(25,-23),Vector2(35,-12),Vector2(35,12),Vector2(25,23),Vector2(-30,15)],Color("4c4d61"))
    _armor_poly("Belt","waist",[Vector2(-15,-5),Vector2(15,-5),Vector2(15,5),Vector2(-15,5)],Color("987ac5"))
    _armor_poly("Helmet","helmet_center",[Vector2(-33,-30),Vector2(12,-43),Vector2(34,-25),Vector2(38,0),Vector2(34,25),Vector2(12,43),Vector2(-33,30)],Color("56566b"))
    for s: String in ["r","l"]:
        _armor_poly("Bracer","forearm_"+s,[Vector2(-13,-7),Vector2(12,-8),Vector2(12,8),Vector2(-13,7)],Color("786a9b"))
        _armor_poly("Leg armor","leg_"+s,[Vector2(-22,-8),Vector2(25,-8),Vector2(25,8),Vector2(-22,8)],Color("56566b"))
        # A separate neutral boot shell; no decorative purple bar baked into the foot.
        _armor_poly("Boot","boot_"+s,[Vector2(-10,-5),Vector2(8,-6),Vector2(16,-3),Vector2(16,5),Vector2(-10,5)],Color("35313f"))
        _armor_poly("Shoulder","shoulder_"+s,[Vector2(-8,-13),Vector2(17,-11),Vector2(17,11),Vector2(-8,13)],Color("67617c"))
    _set_visibility()

func _mount(id: String,bone_id: String,pos: Vector2) -> void:
    var bone: Bone2D = _bones[bone_id]
    _mounts[id] = _marker(bone,id,pos)

func _part(id: String,slot: String) -> Node2D:
    var part := Node2D.new()
    part.name = id
    part.z_index = 5
    var anchor: Marker2D = _mounts[slot]
    anchor.add_child(part)
    return part

func _poly(parent: Node2D,points: Array[Vector2],color: Color) -> void:
    var poly := Polygon2D.new()
    poly.polygon = PackedVector2Array(points)
    poly.color = color
    parent.add_child(poly)

func _line(parent: Node2D,points: Array[Vector2],width: float,color: Color) -> Line2D:
    var line := Line2D.new()
    line.points = PackedVector2Array(points)
    line.width = width
    line.default_color = color
    line.joint_mode = Line2D.LINE_JOINT_ROUND
    line.begin_cap_mode = Line2D.LINE_CAP_ROUND
    line.end_cap_mode = Line2D.LINE_CAP_ROUND
    line.antialiased = true
    parent.add_child(line)
    return line

func _armor_poly(id: String,slot: String,points: Array[Vector2],color: Color) -> void:
    var part := _part(id,slot)
    part.z_index = 2
    _poly(part,points,color)
    _armor_parts.append(part)

# Shield and bow are upright in the character's facing space, not locked to
# forearm twist. Local origin remains the real hand marker in either facing.
func _upright(part: Node2D) -> void:
    var parent := part.get_parent() as Node2D
    var anchor := parent.global_position
    var right := _skeleton.global_transform.basis_xform(Vector2.RIGHT)
    part.rotation = (parent.to_local(anchor+right)-parent.to_local(anchor)).angle()

func sample_equipment(pose: Dictionary,gear: String,draw_weight: float=0.0) -> void:
    _loadout = gear
    var base_gear := "none"
    if gear in ["sword_shield","dagger"]:
        # Original armed-hand axes. Only an exact live Dagger registration
        # may show the foreground; stock rig visibility remains unchanged.
        base_gear = "sword"
    elif gear in ["sword","staff"]:
        base_gear = gear
    sample_original(pose,base_gear)
    _upright(_shield)
    _upright(_bow)
    # At full draw string midpoint follows actual dominant wrist. This is
    # visual-only string deformation, no arrow or projectile/hit event.
    var hand: Marker2D = _slots["main_hand"]
    var nock := Vector2(-24,0).lerp(_bow.to_local(hand.global_position),clampf(draw_weight,0.0,1.0))
    _string.points = PackedVector2Array([Vector2(-24,-61),nock,Vector2(-24,61)])
    _set_visibility()

func _set_visibility() -> void:
    _weapon.visible = not _hidden and _loadout in ["sword","staff","sword_shield"]
    _shield.visible = not _hidden and _loadout=="sword_shield"
    _bow.visible = not _hidden and _loadout=="bow"
    for glove: Node2D in _gloves:
        glove.visible = not _hidden and _loadout=="gauntlets"
    for part: Node2D in _armor_parts:
        part.visible = _armor and not _hidden

func set_armor(value: bool) -> void:
    _armor = value
    _set_visibility()

func set_body_only(value: bool) -> void:
    _hidden = value
    _set_visibility()

func get_mount_ids() -> Array[String]:
    var ids: Array[String] = []
    for id: String in _mounts:
        ids.append(id)
    return ids

func get_mount(id: String) -> Vector2:
    var marker: Marker2D = _mounts[id]
    return to_local(marker.global_position)

func get_loadout() -> String:
    return _loadout

func get_nock() -> Vector2:
    return to_local(_bow.to_global(_string.points[1]))

func visible_extra_floor_y() -> float:
    var maximum := -INF
    var props: Array[Node2D] = [_shield,_bow]
    props.append_array(_gloves)
    for part: Node2D in props:
        if not part.is_visible_in_tree():
            continue
        for child: Node in part.get_children():
            if child is Polygon2D:
                for point: Vector2 in child.polygon:
                    maximum = maxf(maximum,to_local(child.to_global(point)).y)
            elif child is Line2D:
                for point: Vector2 in child.points:
                    maximum = maxf(maximum,to_local(child.to_global(point)).y+child.width*0.5)
    return maximum

## V0.8.1 visual identity only. Hidden heel/toe controls and every bone,
## ankle, socket and prop transform still follow the original solved pose.
func get_body_palette() -> Dictionary:
    return {"primary":BODY_PRIMARY,"far_limb":BODY_DEPTH}

func bare_tip(side: String) -> Vector2:
    var ankle: Vector2 = _pose[side+"_ankle"]
    var heel: Vector2 = _pose[side+"_heel"]
    var toe: Vector2 = _pose[side+"_toe"]
    # Continuous round leg end reaches the old sole floor envelope, without
    # drawing the horizontal shoe bar. X contact appearance may differ
    # from the hidden physical heel/toe pivot; verify native gait visually.
    return Vector2(ankle.x,maxf(ankle.y,maxf(heel.y,toe.y)))

## Widths are nominal V0.8.1 capsule diameters, not lengths.
func body_stroke_width(nominal: float) -> float:
    return nominal*BODY_WIDTH_SCALE

## Retain the solved bare_tip() contact and rounded end. Compensate only the
## visible shin cap centre for its increased radius, so the lowest fill pixel
## has the same geometric Y envelope as the original 8 px radius.
func bare_draw_tip(side: String) -> Vector2:
    return bare_tip(side)-Vector2(0.0,(body_stroke_width(16.0)-16.0)*0.5)

func _leg_draw(side: String,color: Color) -> void:
    _capsule(_pose["hip"],_pose[side+"_knee"],body_stroke_width(18.0),color)
    _capsule(_pose[side+"_knee"],bare_draw_tip(side),body_stroke_width(16.0),color)

func _arm_draw(side: String,color: Color) -> void:
    _capsule(_pose["shoulder"],_pose[side+"_elbow"],body_stroke_width(15.0),color)
    _capsule(_pose[side+"_elbow"],_pose[side+"_wrist"],body_stroke_width(14.0),color)
    # Keep the grip silhouette and hand radius at the original 9 px.
    draw_circle(_pose[side+"_wrist"],9.0,color,true,-1.0,true)

func _draw() -> void:
    if _pose.is_empty():
        return
    draw_set_transform(Vector2.ZERO,0.0,Vector2(-1.0 if _left else 1.0,1.0))
    _leg_draw("l",BODY_DEPTH)
    _arm_draw("l",BODY_DEPTH)
    _capsule(_pose["hip"],_pose["neck"],body_stroke_width(21.0),BODY_PRIMARY)
    _capsule(_pose["neck"],_pose["head"],body_stroke_width(15.0),BODY_PRIMARY)
    _leg_draw("r",BODY_PRIMARY)
    _arm_draw("r",BODY_PRIMARY)
    draw_circle(_pose["head"],Motion.HEAD_RADIUS,BODY_PRIMARY,true,-1.0,true)
    if _debug:
        for id: String in ["hip","neck","head","shoulder","r_elbow","l_elbow","r_wrist","l_wrist","r_knee","l_knee","r_ankle","l_ankle"]:
            draw_circle(_pose[id],4.0,Color("45b2cf"),false,1.5,true)
    draw_set_transform(Vector2.ZERO)
