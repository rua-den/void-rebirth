extends RefCounted
## Shared attachment primitives for the stock articulated rigs.

static func _poly(joint: Node2D, vertices: PackedVector2Array, tint: Color) -> EnemyPart:
	var part := EnemyPart.new()
	part.shape = EnemyPart.Shape.POLY
	part.points = vertices
	part.color = tint
	joint.add_child(part)
	return part


static func _disc(joint: Node2D, at: Vector2, radius: float, tint: Color) -> EnemyPart:
	var part := EnemyPart.new()
	part.shape = EnemyPart.Shape.DISC
	part.position = at
	part.radius = radius
	part.color = tint
	joint.add_child(part)
	return part
