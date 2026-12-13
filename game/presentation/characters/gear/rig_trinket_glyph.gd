@tool
class_name RigTrinketGlyph
extends RigGlyph
## Drawn rig part (see RigSpec for axes). Top-level script so it can be saved in the rig .tscn.

var look: GearDisplay.Entry
var phase: float = 0.0
var sway: float = 0.0

func _draw() -> void:
	if look == null or look.tier == 0:
		return
	match look.icon_key:
		&"trinket_bone":
			_draw_bone()
		&"trinket_ember":
			_draw_ember()
		&"trinket_void":
			_draw_shard()

func _draw_bone() -> void:
	# Drawn 1.5x so the charm reads at gameplay scale; the cord is anchored at the belt.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.5, 1.5))
	_bone_shape()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _bone_shape() -> void:
	draw_line(Vector2(-4.4, -3.0), Vector2(-5.0 - sway * 2.0, 1.4), VoidTokens.OUTLINE, 2.0, true)
	draw_line(Vector2(-4.4, -3.0), Vector2(-5.0 - sway * 2.0, 1.4), Color("c9b48a"), 0.8, true)
	var c: Vector2 = Vector2(-5.4 - sway * 3.0, 5.6)
	plate(PackedVector2Array([c + Vector2(-1.6, -3.4), c + Vector2(1.6, -3.4), c + Vector2(1.2, 0.4), c + Vector2(2.2, 3.4), c + Vector2(0.0, 2.6), c + Vector2(-2.2, 3.4), c + Vector2(-1.2, 0.4)]), look.primary, 0.9)
	draw_line(c + Vector2(0.0, -2.6), c + Vector2(0.0, 1.6), look.secondary, 0.7, true)

func _draw_ember() -> void:
	var p: float = 0.75 + 0.25 * sin(phase * 3.0)
	var c: Vector2 = Vector2(2.6, -12.4)
	glow(c, 11.0, look.accent, 1.3 * p)
	plate(PackedVector2Array([c + Vector2(0.0, -4.6), c + Vector2(3.8, 0.0), c + Vector2(0.0, 4.6), c + Vector2(-3.8, 0.0)]), look.primary, 0.9)
	draw_line(c + Vector2(0.0, -2.6), c + Vector2(0.0, 2.6), look.accent.lightened(0.5), 1.2, true)
	draw_line(c + Vector2(-2.2, 0.0), c + Vector2(2.2, 0.0), look.accent.lightened(0.5), 1.2, true)

func _draw_shard() -> void:
	var c: Vector2 = Vector2(-9.0, -21.0 + sin(phase * 2.4) * 1.6)
	glow(c, 9.0, look.accent, 1.1)
	plate(PackedVector2Array([c + Vector2(0.0, -5.4), c + Vector2(2.6, -1.0), c + Vector2(1.4, 4.4), c + Vector2(-1.8, 2.6), c + Vector2(-2.4, -1.6)]), look.primary, 1.0)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0.0, -4.0), c + Vector2(1.4, -1.0), c + Vector2(-0.6, 0.6)]), look.accent)
	for i: int in 2:
		var a: float = phase * 1.6 + float(i) * PI
		draw_circle(c + Vector2(cos(a) * 6.0, sin(a) * 2.2), 0.9, look.accent, true, -1.0, true)
