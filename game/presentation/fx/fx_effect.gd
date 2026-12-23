class_name FxEffect
extends RefCounted
## One pooled cosmetic effect record. Pure presentation data: never read by simulation code.

const ActiveSkillArt = preload("res://game/presentation/fx/active_skill_art.gd")

enum Kind {
	NONE,
	SLASH,
	CLAW,
	SPARK,
	HIT_FLASH,
	CAST,
	BOLT,
	ARCANE_IMPACT,
	DEATH_BURST,
	NUMBER,
	TEXT,
	LEVEL_RING,
	ENRAGE_WAVE,
	SKILL_CAST,
}

var kind: Kind = Kind.NONE
var active: bool = false
var age: float = 0.0
var ttl: float = 0.0
var pos: Vector2 = Vector2.ZERO
## Second anchor (target chest for slash/bolt) or a unit direction for sparks.
var to: Vector2 = Vector2.ZERO
var color: Color = Color.WHITE
var accent: Color = Color.WHITE
var text: String = ""
var seed_value: int = 0
var size: float = 1.0
var actor_id: int = -1
var intensity: float = 1.0
var tier: int = 1
var serial: int = 0
var variant: int = 0
## Distance from `pos` down to the actor's feet, where burst debris comes to rest.
var floor_drop: float = 0.0
## Optional raster representation of one admitted cue; no independent playback node.
var raster: ActiveSkillArt.Cue
var raster_forward: Vector2 = Vector2.RIGHT
var raster_action_id: int = 0
var raster_impact_index: int = -1
var raster_event_tick: int = -1
## Optional typed flight observation. Legacy BOLT remains wall-time driven.
var flight_action_id: int = 0
var flight_impact_index: int = -1
var flight_launch_tick: int = -1
var flight_arrival_tick: int = -1
var flight_expiry_tick: int = -1
var flight_origin: Vector2 = Vector2.ZERO
var flight_endpoint: Vector2 = Vector2.ZERO
var flight_guided: bool = false
var flight_first_body: bool = false
var flight_previous: Vector2 = Vector2.ZERO
var flight_current: Vector2 = Vector2.ZERO
var flight_start_lift: Vector2 = Vector2.ZERO
var flight_end_lift: Vector2 = Vector2.ZERO


func progress() -> float:
	return 1.0 if ttl <= 0.0 else clampf(age / ttl, 0.0, 1.0)


func reset() -> void:
	kind = Kind.NONE
	active = false
	age = 0.0
	ttl = 0.0
	pos = Vector2.ZERO
	to = Vector2.ZERO
	color = Color.WHITE
	accent = Color.WHITE
	text = ""
	seed_value = 0
	size = 1.0
	actor_id = -1
	intensity = 1.0
	tier = 1
	serial = 0
	variant = 0
	floor_drop = 0.0
	raster = null
	raster_forward = Vector2.RIGHT
	raster_action_id = 0
	raster_impact_index = -1
	raster_event_tick = -1
	flight_action_id = 0
	flight_impact_index = -1
	flight_launch_tick = -1
	flight_arrival_tick = -1
	flight_expiry_tick = -1
	flight_origin = Vector2.ZERO
	flight_endpoint = Vector2.ZERO
	flight_guided = false
	flight_first_body = false
	flight_previous = Vector2.ZERO
	flight_current = Vector2.ZERO
	flight_start_lift = Vector2.ZERO
	flight_end_lift = Vector2.ZERO
