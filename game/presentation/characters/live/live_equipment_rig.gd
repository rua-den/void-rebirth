extends "res://game/presentation/characters/production_lab/equipment_v08/equipment_rig.gd"
## The reviewed body/rig remains the only body renderer. This extension
## projects the committed MVP item look onto separate existing fit geometry.
## It does not change the lock, bone lengths, gear stats or item definitions.
# Keep V0.9.2 muted violet, with the owner's bounded +10% underlay width.
# Body mass is shared in equipment_rig; do not scale skeleton or mounts.
const LIVE_RIM := Color("6b6078")
const LIVE_RIM_WIDTH: float = 3.3
# Live equipment only: body strokes and circles already use AA.
const EQUIPMENT_AA_OPT_OUT: String = "--no-player-polygon-aa"
var _original_colors: Dictionary = {}
var _trinkets: Dictionary = {}
var _armor_tier: int = 0
var _trinket_key: StringName = &""

func _ready() -> void:
    super._ready()
    for child: CanvasItem in _sword_parts:
        if child is Polygon2D:
            _original_colors[child] = child.color
    for child: Node in _staff.get_children():
        if child is Polygon2D:
            _original_colors[child] = child.color
    var bone := _part("BoneCharm","waist")
    _poly(bone,[Vector2(-8,2),Vector2(-1,2),Vector2(0,12),Vector2(4,18),Vector2(-2,22),Vector2(-9,18),Vector2(-5,12)],Color.WHITE)
    var ember := _part("EmberSigil","chest")
    _poly(ember,[Vector2(-10,0),Vector2(0,-8),Vector2(10,0),Vector2(0,8)],Color.WHITE)
    _poly(ember,[Vector2(-5,0),Vector2(0,-4),Vector2(5,0),Vector2(0,4)],Color.WHITE)
    var shard := _part("VoidShard","back_slot")
    shard.position = Vector2(22,18)
    _poly(shard,[Vector2(-9,0),Vector2(0,-7),Vector2(12,0),Vector2(0,7)],Color.WHITE)
    _poly(shard,[Vector2(-5,0),Vector2(0,-3),Vector2(7,0),Vector2(0,3)],Color.WHITE)
    _trinkets = {&"trinket_bone":bone,&"trinket_ember":ember,&"trinket_void":shard}
    set_equipment_antialiasing(not OS.get_cmdline_user_args().has(EQUIPMENT_AA_OPT_OUT))
    _set_visibility()

## Set once after construction, including gear hidden until equip.
## No new nodes, per-frame traversal, or global renderer changes.
func set_equipment_antialiasing(enabled: bool) -> void:
    for node: Node in find_children("*","Polygon2D",true,false):
        var poly := node as Polygon2D
        poly.antialiased = enabled

func _recolor(parts: Array,colors: Array[Color]) -> void:
    for i: int in mini(parts.size(),colors.size()):
        var poly := parts[i] as Polygon2D
        if poly != null:
            poly.color = colors[i]

func apply_looks(looks: Dictionary) -> void:
    var weapon: GearDisplay.Entry = looks[GearDisplay.SLOT_WEAPON]
    var armor: GearDisplay.Entry = looks[GearDisplay.SLOT_ARMOR]
    var trinket: GearDisplay.Entry = looks[GearDisplay.SLOT_TRINKET]
    # Keep the tested sword/staff polygon envelope; tier colors follow
    # GearDisplay. Detailed tier silhouettes remain a separate art pass.
    for node: Polygon2D in _original_colors:
        node.color = _original_colors[node]
    if weapon.known and weapon.tier>0:
        _recolor(_sword_parts,[weapon.secondary.darkened(0.45),weapon.secondary,weapon.primary,weapon.accent,BODY_PRIMARY])
        _recolor(_staff.get_children(),[weapon.secondary.darkened(0.25),weapon.accent,weapon.primary,weapon.accent,weapon.secondary.darkened(0.45)])
    _armor_tier = armor.tier if armor.known else 0
    for part: Node2D in _armor_parts:
        var mount := String(part.get_parent().name)
        for child: Node in part.get_children():
            if child is Polygon2D:
                var poly := child as Polygon2D
                poly.color = armor.secondary if mount.begins_with("boot_") or mount=="waist" else armor.primary
    _trinket_key = trinket.icon_key if trinket.known else &""
    for key: StringName in _trinkets:
        var part: Node2D = _trinkets[key]
        for i: int in part.get_child_count():
            var poly := part.get_child(i) as Polygon2D
            if poly != null:
                poly.color = trinket.primary if i==0 else trinket.accent
    set_armor(_armor_tier>0)

func _set_visibility() -> void:
    super._set_visibility()
    # MVP armor is one existing slot, not a newly invented helmet/boot item.
    # Hide the fitting helmet; leather has a light kit, heavier armor has
    # separate leg/boot/shoulder geometry. Bare character remains unpainted.
    for part: Node2D in _armor_parts:
        var mount := String(part.get_parent().name)
        var light_kit := mount=="chest" or mount=="waist" or mount.begins_with("forearm_")
        part.visible = _armor and not _hidden and mount!="helmet_center" and (_armor_tier>=2 or light_kit)
    for key: StringName in _trinkets:
        var part: Node2D = _trinkets[key]
        part.visible = not _hidden and key==_trinket_key

func mount_node(id: String) -> Node2D:
    return _mounts.get(id) as Node2D

func joint_node(id: String) -> Node2D:
    return _joints.get(id) as Node2D

func weapon_node() -> Node2D:
    return _weapon

func equipped_armor_tier() -> int:
    return _armor_tier

func equipped_trinket_key() -> StringName:
    return _trinket_key

# A thin silhouette underlay matched to the shared production fill geometry.
# No light/shader, new body node, boot stripe or changes to solved joints.
func _draw() -> void:
    if _pose.is_empty():
        return
    draw_set_transform(Vector2.ZERO,0.0,Vector2(-1.0 if _left else 1.0,1.0))
    for side: String in ["l","r"]:
        _capsule(_pose["hip"],_pose[side+"_knee"],body_stroke_width(18.0)+LIVE_RIM_WIDTH,LIVE_RIM)
        _capsule(_pose[side+"_knee"],bare_draw_tip(side),body_stroke_width(16.0)+LIVE_RIM_WIDTH,LIVE_RIM)
        _capsule(_pose["shoulder"],_pose[side+"_elbow"],body_stroke_width(15.0)+LIVE_RIM_WIDTH,LIVE_RIM)
        _capsule(_pose[side+"_elbow"],_pose[side+"_wrist"],body_stroke_width(14.0)+LIVE_RIM_WIDTH,LIVE_RIM)
        draw_circle(_pose[side+"_wrist"],9.0+LIVE_RIM_WIDTH*0.5,LIVE_RIM,true,-1.0,true)
    _capsule(_pose["hip"],_pose["neck"],body_stroke_width(21.0)+LIVE_RIM_WIDTH,LIVE_RIM)
    _capsule(_pose["neck"],_pose["head"],body_stroke_width(15.0)+LIVE_RIM_WIDTH,LIVE_RIM)
    draw_circle(_pose["head"],Motion.HEAD_RADIUS+LIVE_RIM_WIDTH*0.5,LIVE_RIM,true,-1.0,true)
    draw_set_transform(Vector2.ZERO)
    super._draw()
