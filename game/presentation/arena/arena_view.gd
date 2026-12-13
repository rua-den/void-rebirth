class_name ArenaView
extends Node2D
## Minimal arena presentation. Mirrors SimulationSnapshot values only (never reads node state
## back, never moves an actor): render(snapshot) stores a copy and redraws. Placeholder v0 SVGs
## from assets/ by definition id; colored circles when a texture is missing.

const _TEX_PATHS: Dictionary = {
	&"warrior": "res://assets/characters/warrior/warrior_idle_00.svg",
	&"mage": "res://assets/characters/mage/mage_idle_00.svg",
	&"grunt": "res://assets/enemies/grunt/grunt_idle_00.svg",
	&"swarmer": "res://assets/enemies/swarmer/swarmer_idle_00.svg",
	&"brute": "res://assets/enemies/brute/brute_idle_00.svg",
	&"hollow_warden": "res://assets/enemies/hollow_warden/hollow_warden_idle_00.svg",
}
const _FLOOR_PATH: String = "res://assets/tiles/arena_floor/arena_floor.svg"
## Art is drawn 32 px per 12 world-unit radius (grunt art is 32x32 at radius 12).
const _ART_PER_RADIUS: float = 32.0 / 12.0

var arena: ArenaDefinition = ArenaDefinition.fixture()
var _snapshot: SimulationSnapshot = SimulationSnapshot.new()
var _textures: Dictionary = {}
var _floor: Texture2D


func _ready() -> void:
	for id: StringName in _TEX_PATHS:
		var path: String = _TEX_PATHS[id]
		if ResourceLoader.exists(path):
			_textures[id] = load(path) as Texture2D
	if ResourceLoader.exists(_FLOOR_PATH):
		_floor = load(_FLOOR_PATH) as Texture2D


## Stores the host's value snapshot (already an independent copy) and requests a redraw.
func render(snapshot: SimulationSnapshot) -> void:
	_snapshot = snapshot
	queue_redraw()


func drawn_actor_count() -> int:
	return _snapshot.actors.size()


func _draw() -> void:
	var rect := Rect2(-arena.half_extents, arena.half_extents * 2.0)
	if _floor != null:
		draw_texture_rect(_floor, rect, true)
	else:
		draw_rect(rect, Color("1d212b"))
	draw_rect(rect, Color("c9a227"), false, 3.0)
	for entry: CombatantSnapshot in _snapshot.actors:
		_draw_actor(entry)


func _draw_actor(entry: CombatantSnapshot) -> void:
	var pos: Vector2 = entry.actor.position
	var id: StringName = entry.actor.definition_id
	var size: float = entry.radius * _ART_PER_RADIUS
	if _textures.has(id):
		draw_texture_rect(_textures[id], Rect2(pos - Vector2(size, size) * 0.5, Vector2(size, size)), false)
	else:
		var tint := Color("4aa3df") if entry.team == Combatant.Team.PLAYER else Color("b3413b")
		draw_circle(pos, entry.radius, tint)
	var bar_w: float = maxf(24.0, entry.radius * 2.0)
	var bar_pos := Vector2(pos.x - bar_w * 0.5, pos.y - size * 0.5 - 8.0)
	var fraction: float = 0.0 if entry.actor.max_hp <= 0 else clampf(float(entry.actor.hp) / float(entry.actor.max_hp), 0.0, 1.0)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, 4.0)), Color(0.0, 0.0, 0.0, 0.7))
	draw_rect(Rect2(bar_pos, Vector2(bar_w * fraction, 4.0)), Color("4fd16a") if entry.team == Combatant.Team.PLAYER else Color("ff5a4f"))
