extends Node2D
## Original low-cost vector art. Local origin is the real wrist; +X is fist.
## One CanvasItem per hand, no textures, lights, shaders or particle emitters.
const INK := Color("181d29")
const STEEL := Color("354456")
const STEEL_LIGHT := Color("687b8d")
const GOLD := Color("ffbc25")
const GOLD_LIT := Color("ffe480")
const AMBER := Color("be7215")
const ORANGE := Color("ef8025")
const CYAN := Color("39d1ee")
const WHITE := Color("fff3bc")
var _heated := false

func set_heat(value: bool) -> void:
    if _heated != value:
        _heated = value
        queue_redraw()

func _plate(points: Array[Vector2], fill: Color, edge: bool = true) -> void:
    var polygon := PackedVector2Array(points)
    draw_colored_polygon(polygon,fill)
    if edge:
        polygon.append(polygon[0])
        draw_polyline(polygon,INK,1.8,true)

func _edge(points: Array[Vector2], color: Color, width: float = 2.0) -> void:
    draw_polyline(PackedVector2Array(points),color,width,true)

func _draw() -> void:
    # Heat tongues are authored local polygons, behind the steel cuff.
    if _heated:
        _plate([Vector2(-29,-17),Vector2(-47,-24),Vector2(-45,-13),Vector2(-71,-22),Vector2(-60,-5),Vector2(-78,0),Vector2(-53,8),Vector2(-60,20),Vector2(-42,16),Vector2(-29,11)],Color("e85c19"),false)
        _plate([Vector2(-29,-12),Vector2(-52,-14),Vector2(-45,-4),Vector2(-65,0),Vector2(-42,8),Vector2(-48,13),Vector2(-29,7)],GOLD,false)
        _plate([Vector2(-30,-5),Vector2(-50,0),Vector2(-30,5)],WHITE,false)
    # Cuff: wide blue-gray forged steel, with a bright cyan energy band.
    _plate([Vector2(-35,-17),Vector2(-24,-23),Vector2(-9,-20),Vector2(-4,-11),Vector2(-4,11),Vector2(-9,20),Vector2(-24,23),Vector2(-35,17)],STEEL)
    _plate([Vector2(-34,-15),Vector2(-27,-19),Vector2(-27,19),Vector2(-34,15)],STEEL_LIGHT)
    _plate([Vector2(-24,-20),Vector2(-17,-19),Vector2(-17,19),Vector2(-24,20)],INK,false)
    _plate([Vector2(-23,-17),Vector2(-19,-17),Vector2(-19,17),Vector2(-23,17)],CYAN,false)
    # Dark structural fist and oversized gold armor perimeter.
    _plate([Vector2(-14,-16),Vector2(2,-28),Vector2(27,-30),Vector2(40,-20),Vector2(47,-9),Vector2(47,15),Vector2(35,25),Vector2(6,29),Vector2(-12,19)],INK)
    _plate([Vector2(-12,-15),Vector2(2,-26),Vector2(26,-28),Vector2(39,-18),Vector2(43,-8),Vector2(35,-7),Vector2(26,-16),Vector2(3,-16),Vector2(-4,-8),Vector2(-4,11),Vector2(7,22),Vector2(30,19),Vector2(36,12),Vector2(43,15),Vector2(34,24),Vector2(6,27),Vector2(-11,18)],GOLD)
    _plate([Vector2(-10,-14),Vector2(3,-24),Vector2(24,-26),Vector2(31,-21),Vector2(4,-20),Vector2(-6,-11)],GOLD_LIT,false)
    _plate([Vector2(-10,14),Vector2(6,25),Vector2(33,22),Vector2(38,16),Vector2(30,18),Vector2(7,21)],AMBER,false)
    # Raised central diamond, orange faceted crystal with cyan socket.
    _plate([Vector2(0,-11),Vector2(17,-18),Vector2(31,-6),Vector2(27,13),Vector2(11,19),Vector2(-2,8)],STEEL)
    _plate([Vector2(4,-10),Vector2(17,-15),Vector2(28,-5),Vector2(24,11),Vector2(11,15),Vector2(1,6)],CYAN)
    _plate([Vector2(5,-8),Vector2(17,-12),Vector2(25,-4),Vector2(21,9),Vector2(11,12),Vector2(4,5)],ORANGE)
    _plate([Vector2(5,-8),Vector2(17,-12),Vector2(15,0),Vector2(4,5)],Color("ffba58"),false)
    _plate([Vector2(17,-12),Vector2(25,-4),Vector2(21,9),Vector2(15,0)],AMBER,false)
    _plate([Vector2(15,0),Vector2(21,9),Vector2(11,12)],Color("f99333"),false)
    _edge([Vector2(6,-7),Vector2(16,-10)],WHITE,1.4)
    # Three separate impact knuckles. Jagged tip silhouettes are visible at game scale.
    _plate([Vector2(29,-25),Vector2(40,-24),Vector2(51,-16),Vector2(43,-11),Vector2(34,-13)],GOLD)
    _plate([Vector2(33,-23),Vector2(40,-22),Vector2(47,-17),Vector2(40,-15)],GOLD_LIT,false)
    _plate([Vector2(35,-10),Vector2(47,-9),Vector2(54,-2),Vector2(46,6),Vector2(35,4)],GOLD)
    _plate([Vector2(38,-8),Vector2(47,-7),Vector2(50,-2),Vector2(42,0)],GOLD_LIT,false)
    _plate([Vector2(34,7),Vector2(46,9),Vector2(50,17),Vector2(41,23),Vector2(31,20)],GOLD)
    _plate([Vector2(34,16),Vector2(42,21),Vector2(48,17),Vector2(41,15)],AMBER,false)
    # Thumb armor and a small mechanical hinge, below the main silhouette.
    _plate([Vector2(-9,13),Vector2(2,14),Vector2(13,23),Vector2(8,33),Vector2(-4,31),Vector2(-15,22)],STEEL)
    _plate([Vector2(-8,16),Vector2(2,17),Vector2(10,24),Vector2(6,30),Vector2(-3,28),Vector2(-11,22)],GOLD)
    _edge([Vector2(-7,18),Vector2(1,19),Vector2(7,24)],GOLD_LIT,2.0)
    draw_circle(Vector2(-9,-4),2.4,STEEL_LIGHT,true,-1.0,true)
    draw_circle(Vector2(-9,-4),1.1,INK,true,-1.0,true)
