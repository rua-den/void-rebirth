class_name ArenaDefinition
extends RefCounted
## Authored arena shell for area_01 (D08 fixture arena): flat, wall-free, centered on (0,0),
## logical half-extents 600 x 330 (+X right, +Y down). Edge ids: 0 top, 1 right, 2 bottom,
## 3 left; `t` in [0,1) runs left-to-right on top/bottom and top-to-bottom on left/right.
## Enemies spawn on the edge and are not clamped (D15-d). TEMPORARY BALANCE/fixture values.

const EDGE_TOP: int = 0
const EDGE_RIGHT: int = 1
const EDGE_BOTTOM: int = 2
const EDGE_LEFT: int = 3
const EDGE_COUNT: int = 4

var half_extents: Vector2 = Vector2(600.0, 330.0)
var player_start: Vector2 = Vector2.ZERO
var spawn_interval_ticks: int = 20
var enemy_cap: int = 10


static func fixture() -> ArenaDefinition:
	return ArenaDefinition.new()


func duplicate_definition() -> ArenaDefinition:
	var copy := ArenaDefinition.new()
	copy.half_extents = half_extents
	copy.player_start = player_start
	copy.spawn_interval_ticks = spawn_interval_ticks
	copy.enemy_cap = enemy_cap
	return copy


func is_valid_edge(edge: int) -> bool:
	return edge >= 0 and edge < EDGE_COUNT


func is_valid_t(t: float) -> bool:
	return is_finite(t) and t >= 0.0 and t < 1.0


## Position on the given edge. Callers validate edge/t first (returns the center otherwise).
func edge_position(edge: int, t: float) -> Vector2:
	var w: float = half_extents.x
	var h: float = half_extents.y
	match edge:
		EDGE_TOP:
			return Vector2(-w + 2.0 * w * t, -h)
		EDGE_RIGHT:
			return Vector2(w, -h + 2.0 * h * t)
		EDGE_BOTTOM:
			return Vector2(-w + 2.0 * w * t, h)
		EDGE_LEFT:
			return Vector2(-w, -h + 2.0 * h * t)
	return Vector2.ZERO


## True when a disc lies fully inside the arena (used to check the Warrior patrol/leash discs).
func contains_disc(center: Vector2, radius: float) -> bool:
	return absf(center.x) + radius <= half_extents.x and absf(center.y) + radius <= half_extents.y


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if not half_extents.is_finite() or half_extents.x <= 0.0 or half_extents.y <= 0.0:
		result.add(ValidationResult.CODE_NOT_POSITIVE, "arena", "half_extents", "Half-extents must be finite and positive.")
	if spawn_interval_ticks < 1:
		result.add(ValidationResult.CODE_NOT_POSITIVE, "arena", "spawn_interval_ticks", "Must be >= 1.")
	if enemy_cap < 1:
		result.add(ValidationResult.CODE_NOT_POSITIVE, "arena", "enemy_cap", "Must be >= 1.")
	return result
