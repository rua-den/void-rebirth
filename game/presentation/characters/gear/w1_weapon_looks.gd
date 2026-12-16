extends RefCounted
## Owner-selected sealed W1 R02 looks for the two Base starter weapons.
## The closed identity map is presentation-only; no save/template/range/rig ownership.

const _LOOKS := {
	&"w1_starter_sword": {
		"loadout": "sword",
		"icon": preload("res://assets/characters/equipment/w1_r02/sunedge_icon.png"),
		"atlas": preload("res://assets/characters/equipment/w1_r02/sunedge_atlas.png"),
		"region": Rect2(0, 0, 125, 305),
		"pivot": Vector2(65, 237), "rotation_degrees": 90.0, "scale": Vector2(0.32, 0.523),
	},
	&"w1_starter_wand": {
		"loadout": "staff",
		"icon": preload("res://assets/characters/equipment/w1_r02/emberwood_icon.png"),
		"atlas": preload("res://assets/characters/equipment/w1_r02/emberwood_atlas.png"),
		"region": Rect2(0, 0, 96, 320),
		"pivot": Vector2(47.03, 232.99), "rotation_degrees": 90.0, "scale": Vector2(0.35, 0.35),
	},
}


static func find_look(template_id: StringName) -> Dictionary:
	var look: Dictionary = _LOOKS.get(template_id, {})
	if look.is_empty():
		return {}
	var pixels: Texture2D = look["atlas"]
	var icon: Texture2D = look["icon"]
	var region: Rect2 = look["region"]
	var pivot: Vector2 = look["pivot"]
	var scale: Vector2 = look["scale"]
	if (pixels == null or icon == null or icon.get_size() != Vector2(128, 128)
			or not Rect2(Vector2.ZERO, pixels.get_size()).encloses(region)
			or not Rect2(Vector2.ZERO, region.size).has_point(pivot)
			or not scale.is_finite() or scale.x <= 0.0 or scale.y <= 0.0):
		return {}
	return look.duplicate()
