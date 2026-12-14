@tool
class_name RigGlyph
extends Node2D
## Drawn rig part (see RigSpec for axes). Top-level script so it can be saved in the rig .tscn.

const LIMB := Color("1c222e")
const LIMB_RIM := Color("8294ad")
## Far-side limbs stay one step lighter than the stone floor (1b212c) so the back leg never melts
## into it; the rim light is the depth cue instead of a darker fill.
const LIMB_FAR := Color("2a3550")
const LIMB_FAR_RIM := Color("6f82a6")
const STEEL := Color("8e9bb0")
const SILVER := Color("d8e0e8")
const BOOT := Color("262b37")
const CLOTH_BLUE := Color("2a3a78")
const CLOTH_BLUE_DEEP := Color("1b264f")
const HAIR := Color("f1f3f8")
const OUTLINE_W: float = 1.0

@export var class_id: StringName = &"warrior"

func plate(points: PackedVector2Array, fill: Color, width: float = 1.0) -> void:
	draw_colored_polygon(points, fill)
	var ring := points.duplicate()
	ring.append(points[0])
	draw_polyline(ring, VoidTokens.OUTLINE, width, true)

func glow(center: Vector2, radius: float, color: Color, strength: float = 1.0) -> void:
	for i: int in 3:
		var k: float = float(3 - i) / 3.0
		draw_circle(center, radius * (0.45 + 0.55 * k), Color(color.r, color.g, color.b, 0.16 * strength), true, -1.0, true)

func capsule(a: Vector2, b: Vector2, w0: float, w1: float, fill: Color, rim: bool = true, rim_color: Color = LIMB_RIM, rim_alpha: float = 0.82) -> void:
	var o: float = OUTLINE_W
	var dir: Vector2 = (b - a).normalized()
	var n: Vector2 = Vector2(-dir.y, dir.x)
	_capsule_pass(a, b, n, w0 + o * 2.0, w1 + o * 2.0, VoidTokens.OUTLINE)
	_capsule_pass(a, b, n, w0, w1, fill)
	if rim:
		var side: float = 1.0 if n.x >= 0.0 else -1.0
		var off: float = 0.24 * side
		draw_line(a + n * w0 * off + dir * 0.8, b + n * w1 * off - dir * 0.8, Color(rim_color.r, rim_color.g, rim_color.b, rim_alpha), 0.8, true)

func _capsule_pass(a: Vector2, b: Vector2, n: Vector2, w0: float, w1: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([a + n * w0 * 0.5, b + n * w1 * 0.5, b - n * w1 * 0.5, a - n * w0 * 0.5]), color)
	draw_circle(a, w0 * 0.5, color, true, -1.0, true)
	draw_circle(b, w1 * 0.5, color, true, -1.0, true)
