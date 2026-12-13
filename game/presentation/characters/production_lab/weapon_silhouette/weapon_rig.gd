extends "res://game/presentation/characters/production_lab/equipment_v08/equipment_rig.gd"
## Visual-only variant. Reuses the V0.8 body, real wrist markers and draw string.
const GOLD := Color("ffbf35")
const GOLD_LIGHT := Color("ffe49b")
const BLUE := Color("32a9ef")
const ICE := Color("9cecff")
const RED := Color("ec466c")
const DARK := Color("232735")
const STEEL := Color("5b6579")
var _scythe: Node2D

func _ready() -> void:
    super._ready()
    _clear_art(_bow)
    _build_bow()
    for glove: Node2D in _gloves:
        _clear_art(glove)
        _build_glove(glove)
    _scythe = _part("ScythePreview","main_hand")
    _build_scythe()
    _scythe.hide()

func _clear_art(part: Node2D) -> void:
    for child: Node in part.get_children():
        part.remove_child(child)
        child.queue_free()

func _build_glove(part: Node2D) -> void:
    # +X is the hand axis. Cuff extends behind wrist; fist extends ahead.
    _poly(part,[Vector2(-22,-12),Vector2(-11,-15),Vector2(13,-19),Vector2(29,-10),Vector2(29,10),Vector2(13,19),Vector2(-11,15),Vector2(-22,12)],DARK)
    _poly(part,[Vector2(-20,-11),Vector2(-10,-13),Vector2(-10,13),Vector2(-20,11)],STEEL)
    _poly(part,[Vector2(-8,-13),Vector2(13,-17),Vector2(26,-9),Vector2(26,9),Vector2(13,17),Vector2(-8,13)],GOLD)
    _poly(part,[Vector2(-5,-9),Vector2(10,-12),Vector2(18,0),Vector2(10,12),Vector2(-5,9)],DARK)
    _poly(part,[Vector2(2,-7),Vector2(12,0),Vector2(2,7),Vector2(-3,0)],GOLD_LIGHT)
    _line(part,[Vector2(19,-10),Vector2(19,10)],2.0,DARK)
    _line(part,[Vector2(25,-7),Vector2(25,7)],2.0,GOLD_LIGHT)

func _build_bow() -> void:
    # Same endpoints as V0.8; native draw-hand nock logic remains valid.
    var limb: Array[Vector2] = [Vector2(-24,-61),Vector2(-2,-53),Vector2(13,-34),Vector2(9,-17),Vector2(0,0),Vector2(9,17),Vector2(13,34),Vector2(-2,53),Vector2(-24,61)]
    _line(_bow,limb,12.0,DARK)
    _line(_bow,limb,7.0,BLUE)
    for side: float in [-1.0,1.0]:
        _poly(_bow,[Vector2(-24,61*side),Vector2(-10,43*side),Vector2(4,35*side),Vector2(-2,53*side)],ICE)
        _poly(_bow,[Vector2(3,15*side),Vector2(17,29*side),Vector2(13,39*side),Vector2(5,30*side)],STEEL)
    _poly(_bow,[Vector2(-6,-12),Vector2(6,-12),Vector2(6,12),Vector2(-6,12)],DARK)
    _line(_bow,[Vector2(-5,-6),Vector2(5,-6)],2.0,ICE)
    _line(_bow,[Vector2(-5,6),Vector2(5,6)],2.0,ICE)
    _string = _line(_bow,[Vector2(-24,-61),Vector2(-24,0),Vector2(-24,61)],2.0,ICE)

func _build_scythe() -> void:
    # +X is shaft axis; curved blade extends toward -X on one side.
    _line(_scythe,[Vector2(-78,0),Vector2(102,0)],9.0,DARK)
    _line(_scythe,[Vector2(-73,0),Vector2(97,0)],4.0,STEEL)
    _line(_scythe,[Vector2(-66,0),Vector2(-15,0)],2.0,RED)
    _poly(_scythe,[Vector2(-87,0),Vector2(-76,-9),Vector2(-66,0),Vector2(-76,9)],RED)
    _poly(_scythe,[Vector2(-81,0),Vector2(-76,-4),Vector2(-71,0),Vector2(-76,4)],Color("ffc0cf"))
    _poly(_scythe,[Vector2(83,-8),Vector2(102,-14),Vector2(115,-7),Vector2(112,12),Vector2(94,32),Vector2(73,48),Vector2(46,60),Vector2(18,65),Vector2(36,50),Vector2(58,36),Vector2(75,18),Vector2(84,2)],DARK)
    _poly(_scythe,[Vector2(94,-8),Vector2(109,-6),Vector2(106,10),Vector2(90,29),Vector2(70,44),Vector2(45,56),Vector2(23,63),Vector2(48,46),Vector2(69,29),Vector2(86,8)],STEEL)
    _line(_scythe,[Vector2(109,-5),Vector2(106,10),Vector2(90,29),Vector2(70,44),Vector2(45,56),Vector2(23,63)],3.5,RED)
    _poly(_scythe,[Vector2(82,-7),Vector2(97,-7),Vector2(97,7),Vector2(82,7)],RED)
    _line(_scythe,[Vector2(-10,0),Vector2(10,0)],11.0,DARK)
    _line(_scythe,[Vector2(-8,0),Vector2(8,0)],5.0,Color("45404a"))

func sample_equipment(pose: Dictionary,gear: String,draw_weight: float=0.0) -> void:
    if gear=="scythe":
        # Reuse a staff carry pose, but hide that prop and mount scythe instead.
        super.sample_equipment(pose,"staff",0.0)
        _loadout = "scythe"
        _weapon.hide()
        _upright(_scythe)
        _scythe.rotation += deg_to_rad(-60.0)
    else:
        super.sample_equipment(pose,gear,draw_weight)
    _scythe.visible = gear=="scythe" and not _hidden

func set_body_only(value: bool) -> void:
    super.set_body_only(value)
    _scythe.visible = _loadout=="scythe" and not value

func set_facing_left(value: bool) -> void:
    super.set_facing_left(value)
    if is_instance_valid(_scythe) and _loadout=="scythe":
        _upright(_scythe)
        _scythe.rotation += deg_to_rad(-60.0)
