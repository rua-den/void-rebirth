extends "res://game/presentation/characters/production_lab/motion_v05/stickman.gd"
## Reuse our 15 bones and eight sockets. The new staff is original procedural
## geometry; weapon layers remain independent of the character body.
var _equipment := "none"
var _sword_parts: Array[CanvasItem] = []
var _staff: Node2D

func _ready() -> void:
    super._ready()
    for child: Node in _weapon.get_children():
        if child is CanvasItem:
            _sword_parts.append(child)
    _staff = Node2D.new()
    _staff.name = "Staff"
    _weapon.add_child(_staff)
    _staff_poly([Vector2(-64,-4),Vector2(98,-4),Vector2(104,0),Vector2(98,4),Vector2(-64,4)],Color("625074"))
    _staff_poly([Vector2(-62,-1),Vector2(99,-1),Vector2(99,1),Vector2(-62,1)],Color("b59dcc"))
    _staff_poly([Vector2(92,-9),Vector2(110,-10),Vector2(120,0),Vector2(110,10),Vector2(92,9),Vector2(99,0)],Color("7743b1"))
    _staff_poly([Vector2(100,0),Vector2(110,-8),Vector2(118,0),Vector2(110,8)],Color("dec0ff"))
    _staff_poly([Vector2(-9,-6),Vector2(9,-6),Vector2(9,6),Vector2(-9,6)],Color("372a46"))
    _staff.visible = false

func _staff_poly(points: Array[Vector2],color: Color) -> void:
    var poly := Polygon2D.new()
    poly.polygon = PackedVector2Array(points)
    poly.color = color
    _staff.add_child(poly)

func sample_original(pose: Dictionary,gear: String) -> void:
    _equipment = gear
    for child: CanvasItem in _sword_parts:
        child.visible = gear=="sword"
    _staff.visible = gear=="staff"
    _apply(pose,gear!="none")

func get_equipment() -> String:
    return _equipment

func get_weapon_tip() -> Vector2:
    return to_local(_weapon.to_global(Vector2(120.0 if _equipment=="staff" else 124.0,0.0)))

func visible_weapon_floor_y() -> float:
    if not is_armed():
        return -INF
    var maximum := -INF
    var parts: Array[Node] = _staff.get_children() if _equipment=="staff" else _weapon.get_children()
    for child: Node in parts:
        if child is Polygon2D:
            var poly := child as Polygon2D
            for point: Vector2 in poly.polygon:
                maximum = maxf(maximum,to_local(poly.to_global(point)).y)
    return maximum
