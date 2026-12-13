@tool
class_name RigFxGlyph
extends RigGlyph
## Drawn rig part (see RigSpec for axes). Top-level script so it can be saved in the rig .tscn.

var slash: PackedVector2Array = PackedVector2Array()
var slash_alpha: float = 0.0
var burst_center: Vector2 = Vector2.ZERO
var burst_radius: float = 0.0
var burst_alpha: float = 0.0

func _draw() -> void:
	if slash_alpha > 0.01 and slash.size() >= 2:
		var n: int = slash.size()
		for i: int in range(1, n):
			var k: float = float(i) / float(n - 1)
			var a: float = slash_alpha * k
			draw_line(slash[i - 1], slash[i], Color(0.91, 0.42, 0.14, a * 0.35), 4.6 * k + 0.6, true)
			draw_line(slash[i - 1], slash[i], Color(1.0, 0.86, 0.55, a), 1.6 * k + 0.4, true)
	if burst_alpha > 0.01:
		draw_circle(burst_center, burst_radius, Color(0.35, 0.58, 1.0, burst_alpha * 0.2), true, -1.0, true)
		draw_arc(burst_center, burst_radius, -1.6, 3.4, 18, Color(0.61, 0.91, 1.0, burst_alpha), 1.2, true)
		draw_arc(burst_center, burst_radius * 0.55, 0.0, TAU, 14, Color(1.0, 1.0, 1.0, burst_alpha * 0.8), 0.9, true)
