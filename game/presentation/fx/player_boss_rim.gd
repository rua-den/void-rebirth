extends Node2D
## Soft backlight behind the player, shown only while the player stands on a boss: the ground ring
## is covered by the boss body there. Behind the rig, above the enemies.

const Glow = preload("res://game/presentation/ui/shared/ui_glow.gd")
const TINT := Color(0.86, 0.93, 1.0, 0.42)
const EXTENT := Vector2(104.0, 150.0)


func _draw() -> void:
	draw_texture_rect(Glow.radial(TINT, 128, 0.25), Rect2(Vector2(-EXTENT.x * 0.5, -EXTENT.y * 0.85), EXTENT), false)
