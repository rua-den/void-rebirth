extends Node2D
## Flat ring under the player's feet so the dark rig reads on a dark floor. Drawn once; the arena
## view only moves it. It sits under the telegraphs and never touches the rig's body or motion.

const RADIUS: float = 34.0
const SQUASH: float = 0.36
const RING := Color(0.86, 0.94, 1.0, 0.98)
const FILL := Color(0.62, 0.80, 1.0, 0.22)
const WIDTH: float = 6.0


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, SQUASH))
	draw_circle(Vector2.ZERO, RADIUS, FILL)
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 40, RING, WIDTH, true)
