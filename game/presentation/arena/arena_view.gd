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
## Retain the original SVG proportions and enlarge them slightly for the 0.78 DEMO1 view scale.
const _ART_SCALE: float = 1.15
const _BAR_GAP: float = 4.0

var arena: ArenaDefinition = ArenaDefinition.fixture()
var _snapshot: SimulationSnapshot = SimulationSnapshot.new()
var _textures: Dictionary = {}
var _floor: Texture2D
var _boss_enraged: bool = false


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


## Presentation-only D15-j mood for the Hollow Warden.
func set_boss_enraged(enraged: bool) -> void:
	if _boss_enraged == enraged:
		return
	_boss_enraged = enraged
	queue_redraw()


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
	var texture: Texture2D = _textures.get(id)
	var size: Vector2
	if texture != null:
		size = texture.get_size() * _ART_SCALE
		# Actor positions are ground points; preserve each original SVG's aspect and baseline.
		var sprite_rect := Rect2(Vector2(pos.x - size.x * 0.5, pos.y - size.y), size)
		var tint := Color(1.0, 0.68, 0.68) if id == &"hollow_warden" and _boss_enraged else Color.WHITE
		draw_texture_rect(texture, sprite_rect, false, tint)
	else:
		size = Vector2.ONE * entry.radius * 2.0
		var tint := Color("4aa3df") if entry.team == Combatant.Team.PLAYER else Color("b3413b")
		draw_circle(pos - Vector2(0.0, entry.radius), entry.radius, tint)
	var bar_w: float = maxf(24.0, entry.radius * 1.7)
	var bar_pos := Vector2(pos.x - bar_w * 0.5, pos.y - size.y - _BAR_GAP)
	var fraction: float = 0.0 if entry.actor.max_hp <= 0 else clampf(float(entry.actor.hp) / float(entry.actor.max_hp), 0.0, 1.0)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, 3.0)), Color(0.0, 0.0, 0.0, 0.7))
	draw_rect(Rect2(bar_pos, Vector2(bar_w * fraction, 3.0)), Color("4fd16a") if entry.team == Combatant.Team.PLAYER else Color("ff5a4f"))
