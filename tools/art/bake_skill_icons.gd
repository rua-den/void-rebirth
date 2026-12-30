extends SceneTree
## Use Godot's PNG decoder and resampler for deterministic, independently mipmapped slots.
## Default mode verifies only. Pass -- --write to rebuild reviewed runtime files.
const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")
const SRC := "res://docs/art/skills/"
const DEST := "res://assets/ui/skills/"
const SIDE := 112
const PAD := 8
const COLORS := {&"core": "82fac4", &"active": "53e0f4", &"passive": "ffca65", &"capstone": "d7a3ff", &"mastery": "ff9856"}
const ROLES := {"normal": &"core", "active": &"active", "passive": &"passive", "mastery": &"mastery"}


func _initialize() -> void:
	quit(0 if _run() else 1)


func _run() -> bool:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args != PackedStringArray(["--write"]):
		push_error("Expected --write or no arguments")
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SRC + "slots.json"))
	if not data is Dictionary:
		push_error("Invalid skill sheet manifest")
		return false
	var slots: Dictionary = data
	var icons := {}
	var seen := {}
	for sheet: String in slots:
		var atlas := Image.load_from_file(SRC + "sheets/" + sheet + ".png")
		if not _square(atlas, 768) or slots[sheet].size() > 16:
			push_error("Invalid 4x4 sheet: " + sheet)
			return false
		var pitch := atlas.get_width() / 4.0
		for index: int in slots[sheet].size():
			var id: String = slots[sheet][index]
			if not id.is_valid_ascii_identifier() or icons.has(id):
				push_error("Invalid/duplicate icon: " + id)
				return false
			var kind := _kind(id)
			if not COLORS.has(kind):
				push_error("Unknown skill: " + id)
				return false
			var path := SRC + "overrides/" + id + ".png"
			var source: Image
			if FileAccess.file_exists(path):
				source = Image.load_from_file(path)
			else:
				var x := index % 4
				var y := floori(index / 4.0)
				source = atlas.get_region(Rect2i(roundi(x*pitch), roundi(y*pitch), floori(pitch), floori(pitch)))
			if not _square(source, 192) or source.is_invisible():
				push_error("Expected square art for " + id)
				return false
			var tile := _tile(source, Color(COLORS[kind]))
			var pixels := tile.get_data()
			if seen.has(pixels):
				push_error("Duplicate illustration: " + id)
				return false
			seen[pixels] = true
			icons[id] = tile
	for family in Registry.FAMILIES:
		for role in ROLES:
			if not icons.has("skill_%s_%s" % [family, role]):
				push_error("Missing weapon art for %s %s" % [family, role])
				return false
	for profession in V101SkillCatalog.class_ids():
		for skill in V101SkillCatalog.for_class(profession):
			if not icons.has(String(skill.skill_id)):
				push_error("Missing class art for " + String(skill.skill_id))
				return false
	if icons.size() != 125:
		push_error("Expected 65 class, 45 weapon and 15 mastery icons")
		return false
	for id: String in icons:
		var path := DEST + id + ".png"
		var tile: Image = icons[id]
		if args.has("--write"):
			if tile.save_png(path) != OK:
				push_error("Cannot write " + path)
				return false
		elif not FileAccess.file_exists(path) or FileAccess.get_file_as_bytes(path) != tile.save_png_to_buffer():
			push_error("Missing or stale: " + path)
			return false
	print("Skill art PASS ", icons.size(), " icons, write=", args.has("--write"))
	return true


func _square(image: Image, minimum: int) -> bool:
	return image != null and image.get_width() == image.get_height() and image.get_width() >= minimum


func _kind(id: String) -> StringName:
	if id.begins_with("skill_"):
		return ROLES.get(id.get_slice("_", id.get_slice_count("_") - 1), &"")
	var node := V101SkillCatalog.find(StringName(id))
	return node.kind if node != null else &""


func _tile(source: Image, accent: Color) -> Image:
	source.convert(Image.FORMAT_RGBA8)
	source.resize(SIDE - 10, SIDE - 10, Image.INTERPOLATE_LANCZOS)
	var result := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	# Strip the near-black sheet matte. Preserve artist-supplied alpha.
	if source.detect_alpha() == Image.ALPHA_NONE:
		for y in source.get_height():
			for x in source.get_width():
				var c := source.get_pixel(x, y)
				c.a = smoothstep(0.068, 0.16, c.v)
				source.set_pixel(x, y, c)
	result.blend_rect(source, Rect2i(Vector2i.ZERO, source.get_size()), Vector2i(5, 5))
	# Cut corners and a thin bevel. The role colour remains visible below 40px.
	for y in SIDE:
		for x in SIDE:
			var u := mini(x, SIDE-1-x)
			var v := mini(y, SIDE-1-y)
			var edge := mini(mini(u,v), u+v-11)
			if edge < 0:
				result.set_pixel(x,y,Color.TRANSPARENT)
			elif edge < 4:
				var bright := 0.95 if u+v < 25 or y < 4 else 0.48
				result.set_pixel(x,y,accent.darkened(1.0-bright))
	var padded := Image.create(SIDE + PAD * 2, SIDE + PAD * 2, false, Image.FORMAT_RGBA8)
	padded.blit_rect(result, Rect2i(Vector2i.ZERO, result.get_size()), Vector2i(PAD, PAD))
	return padded
