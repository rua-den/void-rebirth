extends RefCounted
## Opt-in V0.9.8 Grunt pilot. One shared texture, with the original per-part
## pivot, authored palette, and left/right lighting. No new nodes on the rig.

const ROOT := "res://assets/characters/grunt_part_atlas/"
const Manifest := preload("res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd")
static var _selection: int = -1
static var _texture: Texture2D
static var _entries: Dictionary = {}

static func try_load() -> bool:
	if _selection != -1:
		return _selection == 1
	_selection = 0
	if Engine.is_editor_hint() or not OS.get_cmdline_user_args().has("--grunt-part-atlas"):
		return false
	var data: Manifest = load(ROOT + "manifest.tres") as Manifest if ResourceLoader.exists(ROOT + "manifest.tres") else null
	if data == null or data.version != 1 or data.parts.is_empty():
		push_warning("Grunt atlas manifest missing or invalid; using the original painter.")
		return false
	if not ResourceLoader.exists(ROOT + "grunt_parts.png", "Texture2D"):
		push_warning("Grunt atlas texture not imported; using the original painter.")
		return false
	_texture = load(ROOT + "grunt_parts.png") as Texture2D
	if _texture == null:
		return false
	_entries = data.parts
	_selection = 1
	return true

static func key(path: String, tone: float, hue: float, side: int) -> String:
	return "%s|%d|%d|%d" % [path, roundi(tone * 1000.0), roundi(hue * 1000.0),side]

static func draw_part(part: Node2D, entry_key: String) -> bool:
	if not _entries.has(entry_key):
		return false
	var cell: Array = _entries[entry_key]
	var region := Rect2(float(cell[0]),float(cell[1]),float(cell[2]),float(cell[3]))
	var local := Rect2(float(cell[4]),float(cell[5]),float(cell[6]),float(cell[7]))
	part.draw_texture_rect_region(_texture,local,region,Color.WHITE,false,true)
	return true
