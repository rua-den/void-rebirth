extends RefCounted
## Lazy, atomic loading and joint binding for one exact enemy's Part Atlas.
## Each profile owns its source, required joints and superseded stock paint.

const AtlasManifest := preload("res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd")

var _profile: StringName
var _scene: String
var _texture_path: String
var _manifest_path: String
var _required: Array
var _stock_paint: Array
var _loaded := false
var _texture: Texture2D
var _cells: Dictionary


func _init(profile: StringName, scene: String, texture_path: String, manifest_path: String,
		required: Array, stock_paint: Array) -> void:
	_profile = profile
	_scene = scene
	_texture_path = texture_path
	_manifest_path = manifest_path
	_required = required
	_stock_paint = stock_paint


func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	if rig == null or rig.enemy_id != _profile:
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
		elif active and name in _stock_paint:
			part.set_part_atlas(null, Rect2(), Rect2(), true)
		elif part.has_part_atlas():
			part.set_part_atlas(null)
	return active


func _load_atlas() -> void:
	if _loaded:
		return
	_loaded = true
	var manifest: AtlasManifest = load(_manifest_path) as AtlasManifest \
		if ResourceLoader.exists(_manifest_path) else null
	var texture: Texture2D = load(_texture_path) as Texture2D \
		if ResourceLoader.exists(_texture_path, "Texture2D") else null
	if manifest == null or texture == null or manifest.version != 1 or manifest.source_scene != _scene \
			or Vector2(manifest.atlas_size) != texture.get_size():
		return
	for name: String in _required:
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
