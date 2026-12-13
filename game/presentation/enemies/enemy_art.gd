extends RefCounted
## Enemy texture selection and drawing only. Caller supplies a snapshot and enrage state.
const _TEX_PATHS: Dictionary = {
	&"grunt": "res://assets/enemies/grunt/grunt_idle_00.svg",
	&"swarmer": "res://assets/enemies/swarmer/swarmer_idle_00.svg",
	&"brute": "res://assets/enemies/brute/brute_idle_00.svg",
	&"hollow_warden": "res://assets/enemies/hollow_warden/hollow_warden_idle_00.svg",
}
const _ART_SCALE: float = 1.15
var _textures: Dictionary = {}


func load_textures() -> void:
	for id: StringName in _TEX_PATHS:
		var path: String = _TEX_PATHS[id]
		if ResourceLoader.exists(path):
			_textures[id] = load(path) as Texture2D


func draw(canvas: CanvasItem, entry: CombatantSnapshot, boss_enraged: bool) -> float:
	var pos: Vector2 = entry.actor.position
	var id: StringName = entry.actor.definition_id
	var texture: Texture2D = _textures.get(id)
	var size: Vector2
	if texture != null:
		size = texture.get_size() * _ART_SCALE
		# Enemy positions are ground points; preserve their original SVG aspect and baseline.
		var sprite_rect := Rect2(Vector2(pos.x - size.x * 0.5, pos.y - size.y), size)
		var tint := Color(1.0, 0.68, 0.68) if id == &"hollow_warden" and boss_enraged else Color.WHITE
		canvas.draw_texture_rect(texture, sprite_rect, false, tint)
	else:
		size = Vector2.ONE * entry.radius * 2.0
		var tint := Color("4aa3df") if entry.team == Combatant.Team.PLAYER else Color("b3413b")
		canvas.draw_circle(pos - Vector2(0.0, entry.radius), entry.radius, tint)
	return size.y
