extends RefCounted
## One live piece of a skill effect: a row of SkillFxTable placed on the ground at a tick.

var spec: Dictionary = {}
var sequence: int = 0
var action_id: StringName = &""
var start: float = 0.0
var end: float = 0.0
## Feet of the actor it belongs to.
var ground: Vector2 = Vector2.ZERO
var angle: float = 0.0
var body: float = 150.0
var reach: float = 0.0
var line: bool = false
var endpoint: Vector2 = Vector2.ZERO
var pulse_ticks: int = 0
var mirrored: bool = false
var seed_value: int = 0
var follows: bool = false
var aura: bool = false
## Ticks per 1/60 s of effect time: above 1 the effect lives longer, so 4x stays readable.
var stretch: float = 1.0
var color_core: Color = Color.WHITE
var color_edge: Color = Color.WHITE
var quad: Node2D


func progress(now: float) -> float:
	return clampf((now - start) / maxf(end - start, 0.001), 0.0, 1.0)


## Seconds of effect time since the start.
func clock(now: float) -> float:
	return maxf(now - start, 0.0) / 60.0 / stretch


func facing() -> Vector2:
	return Vector2.from_angle(angle) if spec.get("turn", false) or line else Vector2(signf(cos(angle) + 0.001), 0.0)


## Drawn size in pixels.
func extent() -> Vector2:
	if spec.has("fit") and reach > 0.0:
		if line:
			return Vector2(reach * float(spec["fit"]), float(spec.get("wide", 60.0)))
		var side: float = reach * 2.0 * float(spec["fit"])
		return Vector2(side, side * float(spec.get("squash", 1.0)))
	var size: Vector2 = spec.get("size", Vector2(200, 200))
	return size * (body / 150.0) if aura else size


## Point the piece is centred on, before a standing quad is lifted by half its height.
func anchor() -> Vector2:
	return ground + facing() * float(spec.get("off", 0.0)) - Vector2(0.0, body * float(spec.get("up", 0.0)))
