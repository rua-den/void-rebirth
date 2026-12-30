extends RefCounted
## R01 paint mounted on the existing Quarry bones. A missing or incomplete
## resource leaves the entire procedural body available as one fallback.

const ROOT := "res://assets/characters/colossus_part_atlas/"
const SOURCE_SCENE := "res://game/presentation/enemies/scenes/colossus.tscn"
const AtlasManifest := preload("res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd")
const REQUIRED := [
	"BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"Hips", "Torso", "Head", "BackArm", "BackFore", "BackFist", "NearArm", "NearFore", "NearFist",
]
const STOCK_PAINT := [
	"Beam0", "Beam1", "Beam2", "Beam3", "ChestBlock", "CrackA", "CrackB",
	"Brow", "Jaw", "Eye", "EyeB", "ShoulderRock", "ShoulderShard",
	"BackSeam0", "BackSeam1", "BackSeam2", "NearSeam0", "NearSeam1", "NearSeam2",
]

static var _loaded := false
static var _texture: Texture2D
static var _cells: Dictionary


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	if rig == null or rig.enemy_id != &"quarry_colossus":
		return false
	if enabled:
		_load_atlas()
	var active := enabled and _texture != null
	if active:
		var drawn: Dictionary = {}
		for part: EnemyPart in rig.parts():
			if part.shape != EnemyPart.Shape.NONE:
				drawn[String(part.name)] = true
		for name: String in _cells:
			if not drawn.has(name):
				active = false
				break
	for part: EnemyPart in rig.parts():
		var name := String(part.name)
		if active and _cells.has(name):
			var cell: Array = _cells[name]
			part.set_part_atlas(_texture, cell[0], cell[1])
		elif active and name in STOCK_PAINT:
			part.set_part_atlas(null, Rect2(), Rect2(), true)
		elif part.has_part_atlas():
			part.set_part_atlas(null)
	return active


static func _load_atlas() -> void:
	if _loaded:
		return
	_loaded = true
	var manifest: AtlasManifest = load(ROOT + "manifest.tres") as AtlasManifest \
		if ResourceLoader.exists(ROOT + "manifest.tres") else null
	var texture: Texture2D = load(ROOT + "colossus_parts.png") as Texture2D \
		if ResourceLoader.exists(ROOT + "colossus_parts.png", "Texture2D") else null
	if manifest == null or texture == null or manifest.version != 1 or manifest.source_scene != SOURCE_SCENE \
			or Vector2(manifest.atlas_size) != texture.get_size():
		return
	for name: String in REQUIRED:
		if not manifest.parts.has(name):
			return
	var cells := {}
	var atlas := Rect2(Vector2.ZERO, texture.get_size())
	for name: Variant in manifest.parts:
		var cell: Variant = manifest.parts[name]
		if not name is String or not cell is Array or cell.size() != 8:
			return
		for value: Variant in cell:
			if (not (value is int or value is float)) or not is_finite(float(value)):
				return
		var source := Rect2(cell[0], cell[1], cell[2], cell[3])
		var bounds := Rect2(cell[4], cell[5], cell[6], cell[7])
		if not source.has_area() or not bounds.has_area() or not atlas.encloses(source):
			return
		cells[name] = [source, bounds]
	_cells = cells
	_texture = texture
