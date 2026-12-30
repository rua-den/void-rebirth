extends RefCounted
## Shared by the tree, build, tactics and combat HUD. See docs/art/README.md.
## The baked PNG includes its role trim. Godot generates mipmaps at import.
const DIRECTORY := "res://assets/ui/skills/"
static var _cache: Dictionary[StringName, Texture2D] = {}


static func weapon_texture(id: String) -> Texture2D:
	if not id.begins_with("skill_") or not id.is_valid_ascii_identifier():
		return null
	return _load_icon(StringName(id))


static func texture(skill_id: StringName) -> Texture2D:
	if not _cache.has(skill_id) and V101SkillCatalog.find(skill_id) == null:
		return null
	if String(skill_id).begins_with("skill_"):
		return null
	return _load_icon(skill_id)


static func _load_icon(id: StringName) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var path := DIRECTORY + String(id) + ".png"
	if not ResourceLoader.exists(path):
		return null
	var icon := load(path) as Texture2D
	if icon != null:
		_cache[id] = icon
	return icon
