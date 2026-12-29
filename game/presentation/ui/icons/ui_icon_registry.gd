extends RefCounted
## One place that turns a semantic icon id into a texture.
##
## Every HUD and menu icon asks for an id such as `skill_sword_active`, `currency_gold` or `chest`.
## To replace a placeholder, drop a PNG (or WebP/SVG) named after the id into `assets/ui/icons/`
## (`skill_sword_active.png`, or `icon_skill_sword_active.png`) and reopen the project. No code
## change is needed: an exact-id file always wins over the shipped placeholder `icon_<id>.svg`.
##
## When nothing matches, the id falls back along a fixed chain (for example
## `skill_sword_active` -> `weapon_sword` -> `role_active`) and ends at the generic placeholder, so a
## missing icon is visible and never a hole or an error. Presentation only; no gameplay state.

const SkillGlyphs = preload("res://game/presentation/ui/icons/skill_glyphs.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")

const ICON_DIR: String = "res://assets/ui/icons"
const GENERIC_ID: String = "generic"
## Real art outranks vector placeholders.
const EXTENSIONS: PackedStringArray = ["png", "webp", "svg"]
const FAMILIES: PackedStringArray = ["sword", "slingshot", "wand", "gloves", "dagger", "saber", "hammer", "claws", "knuckle_dusters", "crossbow", "bow", "dual_blades", "rod", "spellbook", "curved_sword"]
const ROLES: PackedStringArray = ["normal", "active", "passive"]
const _MAX_CHAIN: int = 8

## Explicit semantic aliases: stat motifs are intentionally not weapon-family icons.
const ALIASES: Dictionary = {
	"max_hp": "hp",
	"physical_atk": "sword",
	"magic_atk": "staff",
	"physical_def": "shield_physical",
	"magic_def": "shield_magic",
	"attack_speed": "speed",
	"pack": "chest",
	"start": "play",
	"return_to_menu": "leave",
	"exp_bar": "exp",
}

static var _cache: Dictionary = {}


## Semantic id of one weapon-family skill icon, for example `skill_dagger_active`.
static func skill_id(family: StringName, role: StringName) -> String:
	return "skill_%s_%s" % [family, role]


## Semantic id of the weapon glyph for a family.
static func weapon_id(family: StringName) -> String:
	return "weapon_%s" % family


## The weapon family a template id refers to, or an empty string for non-weapon gear.
static func family_of_template(template_id: String) -> String:
	# Armor Gloves (w2_wear_t1_gloves) is never the weapon family.
	if template_id.begins_with("w2_wear_"):
		return ""
	for family: String in FAMILIES:
		if template_id == family or template_id.ends_with("_" + family):
			return family
	return ""


## Ordered ids to try, most specific first, always ending with the generic placeholder.
static func chain(id: String) -> PackedStringArray:
	var out := PackedStringArray()
	_collect(id, out, 0)
	if not out.has(GENERIC_ID):
		out.append(GENERIC_ID)
	return out


static func _collect(id: String, out: PackedStringArray, depth: int) -> void:
	if id.is_empty() or out.has(id) or depth >= _MAX_CHAIN:
		return
	out.append(id)
	for next_id: String in _next_ids(id):
		_collect(next_id, out, depth + 1)


static func _next_ids(id: String) -> PackedStringArray:
	if ALIASES.has(id):
		return PackedStringArray([String(ALIASES[id])])
	if id.begins_with("skill_"):
		var tail := id.trim_prefix("skill_")
		for family: String in FAMILIES:
			if tail.begins_with(family + "_"):
				return PackedStringArray([weapon_id(StringName(family)), "role_" + tail.trim_prefix(family + "_")])
		return PackedStringArray()
	if id.begins_with("item_"):
		var item := id.trim_prefix("item_")
		return PackedStringArray([weapon_id(StringName(item))]) if FAMILIES.has(item) else PackedStringArray(["item"])
	if id.begins_with("stat_"):
		return PackedStringArray([id.trim_prefix("stat_")])
	return PackedStringArray()


## First existing resource path for the id, or an empty string. `exists` can be injected by tests.
static func resolve_path(id: String, exists: Callable = Callable()) -> String:
	for candidate: String in chain(id):
		for extension: String in EXTENSIONS:
			for stem: String in [candidate, "icon_" + candidate]:
				# Exact PNG/WebP and an explicit bare SVG can still replace a weapon glyph.
				# The shipped icon_weapon_*.svg placeholders only win if no typed art exists.
				if extension == "svg" and stem.begins_with("icon_weapon_"):
					var family := StringName(candidate.trim_prefix("weapon_"))
					var art := V101TierArt.icon(V101TierArt.weapon(V101TierArt.weapon_id(family, 2))) \
						if family in V101ItemTemplate.RANK_I_WEAPON_FAMILIES else GearIcon.trial_family_icon(family)
					if art != null and _has_path(art.resource_path, exists):
						return art.resource_path
				var path := "%s/%s.%s" % [ICON_DIR, stem, extension]
				if _has_path(path, exists):
					return path
	return ""


static func _has_path(path: String, exists: Callable) -> bool:
	return exists.call(path) if exists.is_valid() else ResourceLoader.exists(path)


## Never returns an error texture; may return null only if even the generic placeholder is missing.
static func texture(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id] as Texture2D
	# The same semantic IDs are used by HUD and menu. Shipped PNGs and
	# family portraits remain a fallback when no skill artwork is registered.
	var loaded := SkillGlyphs.weapon_texture(id)
	if loaded == null:
		var path := resolve_path(id)
		loaded = load(path) as Texture2D if not path.is_empty() else null
	if loaded != null:
		_cache[id] = loaded
	return loaded


static func clear_cache() -> void:
	_cache.clear()
